// The read loop and the actions. The page only renders what GET /state answers and sends the
// player's three actions and its seat requests (api.js); which controls show follows the reply's fields (see view.js).
import { readState, newGame, advance, choose, join, token } from './api.js';
import { WORDS, build, patch, focusTarget, errorMessage } from './view.js';

const statusEl = document.getElementById('status');
const gameEl = document.getElementById('game');
const newGameEl = document.getElementById('new-game');

const FAST = 250;
const SOON = 1000;
const SLOW = 5000;

const ui = { busy: new Set() };
let reply = null; // the last state the server answered
let noGame = false;
let answered = false; // a first answer arrived
let readNotice = ''; // the text of the last failed read, until a read succeeds
let actionNotice = ''; // the text of the last failed action, until the next action or day
let lastKey = null; // phase and day of the last render
let rendered = false;
let reading = false;
let readsStarted = 0;
let justActed = false;
let timer = null;
let timerDue = 0;
const releaseAt = new Map(); // busy key -> the number of the first read that may release it

function setText(el, text) {
  if (el.textContent !== text) el.textContent = text;
}

function stateKey() {
  const game = reply && reply.game;
  return game ? `${game.phase}|${game.day}` : 'none';
}

function render() {
  const before = document.activeElement;
  const hadFocus = before instanceof HTMLElement && before !== document.body;
  const key = stateKey();
  if (key !== lastKey) actionNotice = '';
  patch(gameEl, reply ? build(reply, ui) : []);
  const newGameBusy = ui.busy.has('new-game');
  if ((newGameEl.getAttribute('aria-disabled') === 'true') !== newGameBusy) {
    if (newGameBusy) newGameEl.setAttribute('aria-disabled', 'true');
    else newGameEl.removeAttribute('aria-disabled');
  }
  let line = readNotice || actionNotice;
  if (!line && !answered) line = WORDS.loading;
  setText(statusEl, line);

  const changed = rendered && key !== lastKey;
  const lost = hadFocus && !document.body.contains(before);
  if (answered && (changed || lost || (!rendered && noGame))) focusTarget(gameEl, newGameEl).focus();
  if (answered) rendered = true;
  lastKey = key;
}

function schedule(delay) {
  if (delay === null) return;
  const due = Date.now() + delay;
  if (timer !== null) {
    if (timerDue <= due) return;
    clearTimeout(timer);
  }
  timerDue = due;
  timer = setTimeout(() => {
    timer = null;
    readOnce();
  }, delay);
}

// The wait before the next read after an answered one, or null when the page does not read.
function delayFor(outcome, fast) {
  if (outcome === 'busy') return SOON;
  if (outcome === 'network' || outcome === 'error') return SLOW;
  if (outcome === 'nogame') return fast ? FAST : null;
  const game = reply && reply.game;
  const phase = game ? game.phase : null;
  const waits = [];
  if (fast) waits.push(FAST);
  if (phase === 'dayStart') {
    if (game.day !== 0) waits.push(FAST);
  } else if (phase === 'outcome') {
    if (!reply.board) waits.push(SLOW);
  } else if (phase === 'seasonEnd') {
    if (!reply.result) waits.push(SLOW);
  } else if (phase !== 'scenes' && phase !== 'resetting') {
    waits.push(SLOW);
  }
  const scenes = reply && Array.isArray(reply.scenes) ? reply.scenes : [];
  const decisions = scenes.map((s) => (s && typeof s.decision === 'object' && s.decision !== null ? s.decision : {}));
  if (decisions.some((d) => d.status === 'pending')) waits.push(FAST);
  if (decisions.some((d) => d.productStatus === 'awaiting')) waits.push(SOON);
  return waits.length ? Math.min(...waits) : null;
}

function handle(r) {
  if (r.network) {
    readNotice = WORDS.networkRead;
    return 'network';
  }
  const code = r.body && r.body.error ? r.body.error.code : '';
  if (r.status === 409 && code === 'busy') {
    readNotice = '';
    return 'busy';
  }
  answered = true;
  if (r.status === 409 && code === 'no-game') {
    reply = null;
    noGame = true;
    readNotice = errorMessage(r.body) || WORDS.waiting;
    return 'nogame';
  }
  if (!r.ok || typeof r.body !== 'object' || r.body === null) {
    readNotice = errorMessage(r.body) || WORDS.networkRead;
    return 'error';
  }
  reply = r.body;
  noGame = false;
  readNotice = '';
  return 'ok';
}

async function readOnce() {
  if (reading) return;
  reading = true;
  const number = ++readsStarted;
  let outcome;
  try {
    outcome = handle(await readState());
  } catch {
    readNotice = WORDS.networkRead;
    outcome = 'network';
  }
  reading = false;
  for (const [key, from] of releaseAt) {
    if (from <= number && (outcome === 'ok' || outcome === 'nogame' || outcome === 'error')) {
      releaseAt.delete(key);
      ui.busy.delete(key);
    }
  }
  const fast = justActed;
  justActed = false;
  render();
  schedule(delayFor(outcome, fast));
}

// Sends one action. Its control stays aria-disabled until the answer and, when the answer is good,
// until a read that began after it, so a repeat cannot be sent in between.
async function act(key, call) {
  if (ui.busy.has(key)) return;
  ui.busy.add(key);
  actionNotice = '';
  render();
  let r;
  try {
    r = await call();
  } catch {
    r = { network: true };
  }
  if (r.network) actionNotice = WORDS.networkAction;
  else if (!r.ok) actionNotice = errorMessage(r.body) || WORDS.networkAction;
  if (r.network || !r.ok) {
    ui.busy.delete(key);
  } else {
    releaseAt.set(key, readsStarted + 1);
  }
  justActed = true;
  render();
  if (!reading) schedule(FAST);
}

document.addEventListener('click', (event) => {
  const button = event.target instanceof Element ? event.target.closest('button') : null;
  if (!button || button.getAttribute('aria-disabled') === 'true') return;
  const key = button.getAttribute('data-key') || '';
  if (key === 'new-game') {
    act('new-game', newGame);
  } else if (key === 'next-day') {
    act('next-day', advance);
  } else if (key.startsWith('option:')) {
    const sceneId = button.getAttribute('data-scene');
    const optionId = button.getAttribute('data-option');
    if (sceneId && optionId) act(`scene:${sceneId}`, () => choose(sceneId, optionId));
  }
});

// A tab with no seat token asks for a seat first, so that its first read carries one.
async function start() {
  if (!token()) {
    try {
      await join();
    } catch {
      // The read that follows shows what the server says, or the network line.
    }
  }
  readOnce();
}

setText(newGameEl, WORDS.newGame);
render();
start();
