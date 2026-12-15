// The read loop and the actions. The page only renders what GET /state answers and sends the
// player's three actions and its seat requests (api.js); which controls show follows the reply's fields (see view.js). A scene's "What is real here"
// panel opens and closes from what the last answer holds, and sends no request.
// The seat status is the seat object of the last answer the page accepted, plus how it ended; only a seated
// page shows New game and the game, reads while its tab is visible (a heartbeat when nothing else is due), and
// sends nothing while its tab is hidden.
import { readState, newGame, advance, choose, join, leave, token, lastCallAt } from './api.js';
import { WORDS, build, patch, focusTarget, errorMessage, seatNodes } from './view.js';

const statusEl = document.getElementById('status');
const gameEl = document.getElementById('game');
const newGameEl = document.getElementById('new-game');
const seatEl = document.getElementById('seat');
const loadedTitle = document.title; // restored when a tab that was seated while hidden becomes visible

const FAST = 250;
const SOON = 1000;
const SLOW = 5000;
const HEARTBEAT = 30000;

const ui = { busy: new Set(), open: new Set() }; // open: the ids of the scenes whose "What is real here" panel is open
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
const seat = { status: 'unknown', position: null, idleNotice: null, teaser: '' }; // see seatNodes in view.js for the statuses; idleNotice is the seconds until the seat passes, while its notice runs
let seatNotice = ''; // the server's message of a refused join or a 423, until the next action, join or leave
let seatEpoch = 0; // counts the starts and ends of a join or leave, so that a read begun before one cannot change the status
let again = false; // a read was asked for while one was on its way
const releaseAt = new Map(); // busy key -> the number of the first read that may release it

function setText(el, text) {
  if (el.textContent !== text) el.textContent = text;
}

function stateKey() {
  const game = reply && reply.game;
  return `${game ? `${game.phase}|${game.day}` : 'none'}|${seat.status}`;
}

const isObject = (v) => v !== null && typeof v === 'object' && !Array.isArray(v);
// The statuses in which the page reads: a status that ended, a refused join and a join on its way read nothing. Nor does a page
// whose Give up is on its way: the answer to it, not a read, ends the seat on the page.
const reads = () => !ui.busy.has('give-up') && !['seatEnded', 'placeEnded', 'gaveUp', 'leftQueue', 'refused', 'joining'].includes(seat.status);
const hiddenSeated = () => seat.status === 'seated' && document.visibilityState === 'hidden';

// True when a reply is the season's result: the one game view a page keeps after its seat has ended.
const showsResult = (r) => isObject(r) && isObject(r.game) && r.game.phase === 'seasonEnd';

function clearTimer() {
  if (timer !== null) clearTimeout(timer);
  timer = null;
}

// Takes the seat object of an accepted answer. Returns 'stale' when it says none and the page has seen no
// status yet (a token the server no longer knows), else ''.
function takeSeat(s) {
  if (s.status === 'seated' || s.status === 'queued') {
    // A hidden tab that is seated gets a cue in its title; a visible tab's title never changes.
    if (s.status === 'seated' && seat.status !== 'seated' && document.visibilityState === 'hidden') document.title = WORDS.seatedTitle;
    seat.status = s.status;
    seat.position = typeof s.position === 'number' ? s.position : null;
    seat.idleNotice = s.status === 'seated' && isObject(s.idleNotice) && typeof s.idleNotice.passesIn === 'number' ? s.idleNotice.passesIn : null;
  } else if (s.status === 'none') {
    if (seat.status === 'unknown') return 'stale';
    if (seat.status === 'seated') seat.status = 'seatEnded';
    else if (seat.status === 'queued') seat.status = 'placeEnded';
    else return '';
    seat.position = null;
    seat.idleNotice = null;
    clearTimer();
  }
  return '';
}

function render() {
  const before = document.activeElement;
  const hadFocus = before instanceof HTMLElement && before !== document.body;
  const key = stateKey();
  if (key !== lastKey) actionNotice = '';
  const seated = seat.status === 'seated';
  patch(seatEl, seatNodes(seat, ui.busy));
  if (newGameEl.hidden === seated) newGameEl.hidden = !seated;
  patch(gameEl, reply && (seated || seat.status === 'unknown' || (seat.status === 'seatEnded' && showsResult(reply))) ? build(reply, ui) : []);
  const newGameBusy = ui.busy.has('new-game');
  if ((newGameEl.getAttribute('aria-disabled') === 'true') !== newGameBusy) {
    if (newGameBusy) newGameEl.setAttribute('aria-disabled', 'true');
    else newGameEl.removeAttribute('aria-disabled');
  }
  let line = seated && seat.idleNotice !== null ? WORDS.idleNotice : readNotice || actionNotice || seatNotice;
  // A new game or a give-up on its way waits for the reset behind it: the line says what is happening until it is done.
  // The new-game line shows only while the page is seated.
  if (!line && seated && ui.busy.has('new-game')) line = WORDS.newGameWait;
  else if (!line && ui.busy.has('give-up')) line = WORDS.giveUpWait;
  if (!line && !answered) line = WORDS.loading;
  setText(statusEl, line);

  const changed = rendered && key !== lastKey;
  const lost = hadFocus && !document.body.contains(before);
  if (answered && (changed || lost || (!rendered && noGame))) {
    const target = focusTarget(gameEl, newGameEl, seatEl);
    if (target) target.focus();
  }
  if (answered) rendered = true;
  lastKey = key;
}

function schedule(delay) {
  if (delay === null || hiddenSeated()) return;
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

// The wait before the next read after an answered one, or null when the page does not read. A queued page reads
// every SLOW, whatever the answer. A seated page also reads when HEARTBEAT has passed since its last request,
// whatever the state asks for.
function delayFor(outcome, fast) {
  if (!reads()) return null;
  if (seat.status === 'queued') return SLOW;
  if (outcome === 'busy') return SOON;
  if (outcome === 'network' || outcome === 'error') return SLOW;
  const waits = [];
  if (fast) waits.push(FAST);
  if (seat.status === 'seated') waits.push(Math.max(0, HEARTBEAT - (Date.now() - lastCallAt())));
  // While the idle notice runs, the page reads again half a second after the seat is due to pass, so the answer shows whether it did.
  if (seat.status === 'seated' && seat.idleNotice !== null) waits.push(seat.idleNotice * 1000 + 500);
  if (outcome === 'nogame') return waits.length ? Math.min(...waits) : null;
  const game = reply && reply.game;
  const phase = game ? game.phase : null;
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
  const wasSeated = seat.status === 'seated';
  if (isObject(r.body.seat) && takeSeat(r.body.seat) === 'stale') return 'stale';
  seat.teaser = typeof r.body.teaser === 'string' ? r.body.teaser : '';
  // A seat that ends while the season's result is shown keeps that result on the page: the answer of a seat that has ended holds no game.
  if (!(wasSeated && seat.status === 'seatEnded' && showsResult(reply))) reply = r.body;
  noGame = false;
  readNotice = '';
  return 'ok';
}

async function readOnce() {
  if (reading || hiddenSeated() || !reads()) return;
  reading = true;
  const number = ++readsStarted;
  const epoch = seatEpoch;
  let r;
  try {
    r = await readState();
  } catch {
    r = { network: true };
  }
  reading = false;
  if (epoch !== seatEpoch) {
    // A join or leave began after this read did: its answer is about the seat before it and is dropped.
    if (again) {
      again = false;
      schedule(0);
    } else {
      schedule(delayFor('ok', false));
    }
    return;
  }
  let outcome;
  try {
    outcome = handle(r);
  } catch {
    readNotice = WORDS.networkRead;
    outcome = 'network';
  }
  if (outcome === 'stale') {
    // The token the tab held is not known to the server and the page has seen no seat yet: it asks for one, once.
    await joinSeat();
    return;
  }
  for (const [key, from] of releaseAt) {
    if (from <= number && (outcome === 'ok' || outcome === 'nogame')) {
      releaseAt.delete(key);
      ui.busy.delete(key);
    }
  }
  const fast = justActed;
  justActed = false;
  render();
  schedule(delayFor(outcome, fast));
  if (again) {
    again = false;
    schedule(0);
  }
}

// Asks for a read soon: at once when none is on its way, else right after the one that is.
function readSoon() {
  if (reading) again = true;
  else schedule(0);
}

// Joins the game (a first visit, the Join button, or a token the server no longer knows) and, when the answer
// gives a seat or a place, reads. The last state is forgotten first, so no game shows until that read answers.
// A refused join keeps the server's message and offers Join again.
async function joinSeat() {
  seatEpoch += 1;
  reply = null;
  noGame = false;
  actionNotice = '';
  readNotice = '';
  seatNotice = '';
  clearTimer();
  seat.status = 'joining';
  seat.position = null;
  ui.busy.add('join');
  render();
  let r;
  try {
    r = await join();
  } catch {
    r = { network: true };
  }
  seatEpoch += 1;
  ui.busy.delete('join');
  const given = r.ok && isObject(r.body) && isObject(r.body.seat) ? r.body.seat : null;
  if (given && (given.status === 'seated' || given.status === 'queued')) {
    takeSeat(given);
    render();
    if (reading) again = true;
    else readOnce();
    return;
  }
  seat.status = 'refused';
  seatNotice = r.network ? WORDS.networkAction : errorMessage(r.body) || WORDS.networkAction;
  render();
}

// Gives up the seat or leaves the queue. Only a 200 answer ends it on the page; a failed request keeps the
// status and shows the network line or the server's message.
async function leaveSeat(key) {
  if (ui.busy.has(key)) return;
  ui.busy.add(key);
  actionNotice = '';
  seatNotice = '';
  seatEpoch += 1;
  render();
  let r;
  try {
    r = await leave(false);
  } catch {
    r = { network: true };
  }
  seatEpoch += 1;
  ui.busy.delete(key);
  if (r.ok) {
    seat.status = key === 'give-up' ? 'gaveUp' : 'leftQueue';
    seat.position = null;
    readNotice = '';
    clearTimer();
    render();
    return;
  }
  actionNotice = r.network ? WORDS.networkAction : errorMessage(r.body) || WORDS.networkAction;
  render();
  if (!reading) schedule(delayFor('ok', false));
}

// Sends one action. Its control stays aria-disabled until the answer and, when the answer is good,
// until a good read (an ok or no-game answer) that began after it, so a repeat cannot be sent in between.
// A refused or failed read releases nothing. A 423 keeps the server's message as the seat notice
// and reads at once, so that the seat line follows the read.
async function act(key, call) {
  if (ui.busy.has(key)) return;
  ui.busy.add(key);
  actionNotice = '';
  seatNotice = '';
  render();
  let r;
  try {
    r = await call();
  } catch {
    r = { network: true };
  }
  const notSeated = r.status === 423;
  if (notSeated) seatNotice = errorMessage(r.body) || WORDS.networkAction;
  else if (r.network) actionNotice = WORDS.networkAction;
  else if (!r.ok) actionNotice = errorMessage(r.body) || WORDS.networkAction;
  if (r.network || !r.ok) {
    ui.busy.delete(key);
  } else {
    releaseAt.set(key, readsStarted + 1);
  }
  justActed = true;
  render();
  if (notSeated) readSoon();
  else if (!reading) schedule(FAST);
}

document.addEventListener('click', (event) => {
  const button = event.target instanceof Element ? event.target.closest('button') : null;
  if (!button || button.getAttribute('aria-disabled') === 'true') return;
  const key = button.getAttribute('data-key') || '';
  if (key === 'new-game') {
    act('new-game', newGame);
  } else if (key === 'next-day') {
    act('next-day', advance);
  } else if (key === 'give-up' || key === 'leave-queue') {
    leaveSeat(key);
  } else if (key === 'join') {
    joinSeat();
  } else if (key === 'real-toggle') {
    // Opens or closes the panel of a scene: a render only, no request.
    const sceneId = button.getAttribute('data-real');
    if (sceneId) {
      if (ui.open.has(sceneId)) ui.open.delete(sceneId);
      else ui.open.add(sceneId);
      render();
    }
  } else if (key.startsWith('option:')) {
    const sceneId = button.getAttribute('data-scene');
    const optionId = button.getAttribute('data-option');
    if (sceneId && optionId) act(`scene:${sceneId}`, () => choose(sceneId, optionId));
  }
});

// A seated tab that is hidden sends nothing and has no timer; when it is visible again it reads at once.
document.addEventListener('visibilitychange', () => {
  if (document.visibilityState === 'visible' && document.title !== loadedTitle) document.title = loadedTitle;
  if (seat.status !== 'seated') return;
  if (document.visibilityState === 'hidden') clearTimer();
  else readOnce();
});

// Leaving the page at the season's end gives the seat up, so that the next visitor need not wait for the idle rule.
window.addEventListener('pagehide', () => {
  if (seat.status === 'seated' && reply && reply.game && reply.game.phase === 'seasonEnd') leave(true);
});

// A tab with no seat token asks for a seat first, so that its first read carries one.
function start() {
  if (token()) readOnce();
  else joinSeat();
}

setText(newGameEl, WORDS.newGame);
render();
start();
