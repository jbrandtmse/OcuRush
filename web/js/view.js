// Pure DOM building from a state (or an error body): build() makes a list of nodes from
// the reply, and patch() brings a container's children to that list, keyed by data-key,
// touching only what differs. All text goes in through textContent; no markup is parsed.

// Every word the page shows that the server does not send.
export const WORDS = Object.freeze({
  loading: 'Loading the game.',
  networkRead: 'The game could not be reached. The page keeps trying.',
  networkAction: 'The game could not be reached. Try again.',
  newGame: 'New game',
  nextDay: 'Next day',
  dayZero: 'The season starts with the next day.',
  raising: "Getting the day's scenes ready.",
  overnight: 'Overnight',
  overnightEmpty: 'Nothing came back from earlier choices overnight.',
  weather: 'Weather:',
  kindSupplier: 'Supplier',
  kindExpiry: 'Expiring stock',
  kindHumidity: 'Humidity',
  kindOther: 'Scene',
  options: 'Choose one',
  pending: 'Carrying out your choice.',
  chosen: 'Your choice:',
  notInTime: 'Your choice was not carried out in time. Choose again.',
  sceneFailed: 'This scene could not be played.',
  productAwaiting: 'Waiting for the warehouse system to confirm.',
  productConfirmed: 'Confirmed by the warehouse system.',
  productActionError: 'Not confirmed by the warehouse system yet. It is checked again when the next day starts.',
  productRepaired: 'Confirmed by the warehouse system on a later check.',
  board: "The day's board",
  boardMissing: "The day's board could not be loaded, but you can still go on to the next day.",
  lastDayNoResult: "The season's result could not be loaded. You can start a new game.",
  result: "The season's result",
  dashboard: 'Open the warehouse dashboard',
  resetting: 'The last reset did not finish. Start a new game to go on.',
  waiting: 'Waiting for the game.',
  joining: 'Asking for a seat at the game.',
  seated: 'You have the seat.',
  giveUp: 'Give up the seat',
  queued: 'You are waiting for the seat. Your place in the queue:',
  queueWait: 'The game opens here when your turn comes. Keep this page open.',
  leaveQueue: 'Leave the queue',
  seatEnded: 'Your seat has ended.',
  placeEnded: 'Your place in the queue has ended.',
  gaveUp: 'You gave up the seat.',
  leftQueue: 'You left the queue.',
  join: 'Join the game',
});

// The art ids of the day's board and of the season's result: the state names an art id only on a scene.
const BOARD_ART = 'packing-line';
const RESULT_ART = 'season-result';

const KIND_WORDS = { supplier: WORDS.kindSupplier, expiry: WORDS.kindExpiry, humidity: WORDS.kindHumidity };
const PRODUCT_WORDS = {
  awaiting: WORDS.productAwaiting,
  confirmed: WORDS.productConfirmed,
  actionError: WORDS.productActionError,
  repaired: WORDS.productRepaired,
};
const KNOWN_PHASES = ['queue', 'dayStart', 'scenes', 'outcome', 'seasonEnd'];

const isObject = (v) => v !== null && typeof v === 'object' && !Array.isArray(v);
const isText = (v) => typeof v === 'string' && v !== '';
// The dashboard link the server sends: a path on this origin (one slash, then neither another slash nor a backslash, which a browser reads as a
// host, and no control character), never an address of another site.
const isDashboardLink = (v) => isText(v) && /^\/(?![/\\])[^\\\u0000-\u001f\u007f]*$/.test(v);

// A node: { tag, key, text } for a leaf, { tag, key, children } for a parent; attrs is optional. An opaque node is
// { tag, key, attrs, opaque: true }: patch() sets its attributes only and never reads, writes or removes its children,
// because another module (js/art.js) fills it.
const node = (tag, key, text, attrs) => ({ tag, key, text, attrs });
const parent = (tag, key, children, attrs) => ({ tag, key, children, attrs });
const slot = (tag, key, attrs) => ({ tag, key, attrs, opaque: true });

// The picture slot for an art id: js/art.js draws into it.
const artSlot = (id) => slot('figure', 'art', { 'data-art': id });

// The date as "Monday, December 14", or '' when it does not parse.
export function dayLine(date) {
  if (typeof date !== 'string' || !/^[0-9]{4}-[0-9]{2}-[0-9]{2}$/.test(date)) return '';
  const d = new Date(`${date}T00:00:00Z`);
  if (Number.isNaN(d.getTime())) return '';
  return new Intl.DateTimeFormat('en-US', { weekday: 'long', month: 'long', day: 'numeric', timeZone: 'UTC' }).format(d);
}

// The server's message of an error answer's body, or ''.
export function errorMessage(body) {
  return isObject(body) && isObject(body.error) && isText(body.error.message) ? body.error.message : '';
}

function figuresList(key, figures) {
  const rows = [];
  figures.forEach((f, i) => {
    if (!isObject(f) || !isText(f.label) || typeof f.text !== 'string') return;
    rows.push(parent('div', `${key}:${i}`, [node('dt', 'label', f.label), node('dd', 'text', f.text)]));
  });
  return parent('dl', key, rows);
}

function overnightSection(overnight) {
  if (!isObject(overnight) || !Array.isArray(overnight.consequences)) return null;
  const items = [];
  overnight.consequences.forEach((c, i) => {
    if (isObject(c) && isText(c.text)) items.push(node('li', `consequence:${i}`, c.text));
  });
  const body = items.length ? parent('ul', 'consequences', items) : node('p', 'overnight-empty', WORDS.overnightEmpty);
  return parent('section', 'overnight', [node('h2', 'overnight-heading', WORDS.overnight), body]);
}

function optionNodes(options, id, disabled) {
  const buttons = [node('legend', 'legend', WORDS.options)];
  options.forEach((o) => {
    if (!isObject(o) || !isText(o.id) || !isText(o.letter) || typeof o.label !== 'string') return;
    const attrs = { type: 'button', 'data-scene': id, 'data-option': o.id };
    if (disabled) attrs['aria-disabled'] = 'true';
    buttons.push(node('button', `option:${id}:${o.id}`, `${o.letter}. ${o.label}`, attrs));
  });
  return parent('fieldset', `options:${id}`, buttons);
}

function sceneNode(scene, busy) {
  const id = String(scene.id);
  const kids = [node('h2', 'kind', KIND_WORDS[scene.kind] ?? WORDS.kindOther)];
  if (scene.status === 'failed') {
    kids.push(node('p', 'failed', isText(scene.message) ? scene.message : WORDS.sceneFailed));
    return parent('section', `scene:${id}`, kids);
  }
  if (isText(scene.art)) kids.push(artSlot(scene.art));
  if (isObject(scene.text)) {
    for (const part of ['situation', 'stakes', 'recommendation']) {
      if (isText(scene.text[part])) kids.push(node('p', `text:${part}`, scene.text[part]));
    }
  }
  const decision = isObject(scene.decision) ? scene.decision : {};
  const options = Array.isArray(scene.options) ? scene.options : [];
  if (decision.status === 'applied') {
    const picked = isObject(decision.option) ? decision.option : {};
    const found = options.find((o) => isObject(o) && o.id === picked.id);
    const letter = isText(picked.letter) ? picked.letter : isObject(found) ? found.letter : '';
    const label = isObject(found) && typeof found.label === 'string' ? found.label : '';
    kids.push(node('p', 'chosen', label ? `${WORDS.chosen} ${letter}. ${label}` : `${WORDS.chosen} ${letter}`));
    if (isText(decision.outcome)) kids.push(node('p', 'outcome', decision.outcome));
    if (PRODUCT_WORDS[decision.productStatus]) kids.push(node('p', 'product-status', PRODUCT_WORDS[decision.productStatus]));
  } else if (scene.status === 'ready' && options.length) {
    const pending = decision.status === 'pending';
    if (pending) kids.push(node('p', 'pending', WORDS.pending));
    if (decision.status === 'failed') kids.push(node('p', 'not-in-time', WORDS.notInTime));
    kids.push(optionNodes(options, id, pending || busy.has(`scene:${id}`)));
  }
  return parent('section', `scene:${id}`, kids);
}

// The nodes of the page for a state. ui.busy is the set of action keys sent and not yet answered
// ("new-game", "next-day", "scene:<id>").
export function build(state, ui = {}) {
  const busy = ui.busy ?? new Set();
  const game = isObject(state) ? state.game : null;
  if (!isObject(game)) return [node('p', 'line:waiting', WORDS.waiting)];
  const phase = game.phase;
  if (phase === 'queue') return [];
  if (phase === 'resetting') return [node('p', 'line:resetting', WORDS.resetting)];
  if (!KNOWN_PHASES.includes(phase)) return [node('p', 'line:waiting', WORDS.waiting)];

  const nodes = [];
  const when = dayLine(game.date);
  if (when) nodes.push(node('p', 'day', when));
  if (isObject(state.weather) && isText(state.weather.text)) {
    nodes.push(node('p', 'weather', `${WORDS.weather} ${state.weather.text}`));
  }
  const dayZero = phase === 'dayStart' && game.day === 0;
  if (dayZero) nodes.push(node('p', 'line:day-zero', WORDS.dayZero));
  const overnight = overnightSection(state.overnight);
  if (overnight) nodes.push(overnight);
  if (phase === 'dayStart' && !dayZero) nodes.push(node('p', 'line:raising', WORDS.raising));

  if (phase !== 'dayStart') {
    const scenes = Array.isArray(state.scenes) ? state.scenes : [];
    scenes.forEach((s) => {
      if (isObject(s) && isText(s.id)) nodes.push(sceneNode(s, busy));
    });
  }
  if (phase === 'outcome' || phase === 'seasonEnd') {
    if (isObject(state.board) && Array.isArray(state.board.figures)) {
      nodes.push(parent('section', 'board', [node('h2', 'heading', WORDS.board), artSlot(BOARD_ART), figuresList('figures', state.board.figures)]));
    } else if (phase === 'outcome') {
      nodes.push(node('p', 'line:board-missing', WORDS.boardMissing));
    }
  }
  if (phase === 'seasonEnd') {
    if (isObject(state.result) && Array.isArray(state.result.lines)) {
      const lines = [];
      state.result.lines.forEach((l, i) => {
        if (isObject(l) && isText(l.text)) lines.push(node('li', `line:${i}`, l.text));
      });
      const parts = [node('h2', 'heading', WORDS.result), artSlot(RESULT_ART), parent('ul', 'lines', lines)];
      // A tab of its own: leaving this page at the season's end gives up the seat (js/main.js), and the result would be gone on the way back.
      if (isDashboardLink(state.dashboard)) parts.push(node('a', 'dashboard', WORDS.dashboard, { href: state.dashboard, target: '_blank', rel: 'noopener' }));
      nodes.push(parent('section', 'result', parts));
    } else {
      nodes.push(node('p', 'line:last-day', WORDS.lastDayNoResult));
    }
  }
  if (dayZero || phase === 'outcome') {
    const attrs = { type: 'button' };
    if (busy.has('next-day')) attrs['aria-disabled'] = 'true';
    nodes.push(parent('div', 'actions', [node('button', 'next-day', WORDS.nextDay, attrs)]));
  }
  return nodes;
}

// The nodes of the seat area for the page's seat status { status, position }. status is one of seated, queued,
// seatEnded, placeEnded, gaveUp, leftQueue, joining, refused or unknown; busy holds the action keys sent and not
// yet answered ("give-up", "leave-queue", "join"). Each status shows only the controls it allows.
export function seatNodes(seat, busy = new Set()) {
  const status = isObject(seat) ? seat.status : 'unknown';
  const button = (key, text) => {
    const attrs = { type: 'button' };
    if (busy.has(key)) attrs['aria-disabled'] = 'true';
    return node('button', key, text, attrs);
  };
  if (status === 'seated') return [node('p', 'seat:line', WORDS.seated), button('give-up', WORDS.giveUp)];
  if (status === 'queued') {
    const place = typeof seat.position === 'number' ? ` ${String(seat.position)}` : '';
    return [node('p', 'seat:line', `${WORDS.queued}${place}`), node('p', 'seat:wait', WORDS.queueWait), button('leave-queue', WORDS.leaveQueue)];
  }
  const ended = { seatEnded: WORDS.seatEnded, placeEnded: WORDS.placeEnded, gaveUp: WORDS.gaveUp, leftQueue: WORDS.leftQueue };
  if (ended[status]) return [node('p', 'seat:line', ended[status]), button('join', WORDS.join)];
  if (status === 'joining') return [node('p', 'seat:line', WORDS.joining)];
  if (status === 'refused') return [button('join', WORDS.join)];
  return [];
}

function sync(el, v) {
  const want = v.attrs ?? {};
  for (const name of el.getAttributeNames()) {
    if (name !== 'data-key' && !(name in want)) el.removeAttribute(name);
  }
  for (const [name, value] of Object.entries(want)) {
    if (el.getAttribute(name) !== value) el.setAttribute(name, value);
  }
  if (v.opaque) return;
  if (v.children) {
    patch(el, v.children);
  } else {
    const text = v.text ?? '';
    if (el.textContent !== text) el.textContent = text;
  }
}

// Brings the children of <container> to the nodes: matches by data-key, removes what is no longer
// listed, creates what is new, moves an element only when it is out of order, and writes an attribute
// or text only when it differs, so an unchanged state changes no DOM node.
export function patch(container, nodes) {
  const byKey = new Map(nodes.map((v) => [v.key, v]));
  for (const child of Array.from(container.children)) {
    const v = byKey.get(child.getAttribute('data-key'));
    if (!v || v.tag.toUpperCase() !== child.tagName) container.removeChild(child);
  }
  nodes.forEach((v, i) => {
    let el = Array.from(container.children).find((c) => c.getAttribute('data-key') === v.key);
    if (!el) {
      el = document.createElement(v.tag);
      el.setAttribute('data-key', v.key);
    }
    if (container.children[i] !== el) container.insertBefore(el, container.children[i] ?? null);
    sync(el, v);
  });
}

// The control that takes focus after a change: the first enabled option of the first open scene,
// else "Next day", else "New game" when it is shown, else the first button of the seat area (or null).
export function focusTarget(main, newGameButton, seatArea) {
  return (
    main.querySelector('button[data-option]:not([aria-disabled="true"])') ??
    main.querySelector('button[data-key="next-day"]') ??
    (newGameButton.hidden ? (seatArea ? seatArea.querySelector('button') : null) : newGameButton)
  );
}
