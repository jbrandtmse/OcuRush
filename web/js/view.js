// Pure DOM building from a state (or an error body): build() makes a list of nodes from
// the reply, and patch() brings a container's children to that list, keyed by data-key,
// touching only what differs. All text goes in through textContent; no markup is parsed.

// Every word the page shows that the server does not send.
export const WORDS = Object.freeze({
  loading: 'Loading the game.',
  networkRead: 'The game could not be reached. The page keeps trying.',
  networkAction: 'The game could not be reached. Try again.',
  newGame: 'New game',
  newGameWait: 'Setting up a new game. Keep this page open.',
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
  giveUpWait: 'Giving up the seat. Keep this page open.',
  queued: 'You are waiting for the seat. Your place in the queue:',
  queueWait: 'The game opens here when your turn comes. Keep this page open.',
  idleNotice: 'Someone is waiting for the seat. To keep it, choose an option, press Next day or press New game within one minute.',
  leaveQueue: 'Leave the queue',
  seatEnded: 'Your seat has ended.',
  placeEnded: 'Your place in the queue has ended.',
  gaveUp: 'You gave up the seat.',
  leftQueue: 'You left the queue.',
  join: 'Join the game',
  real: 'What is real here',
  realAbout: "OcuRush runs on InterSystems Supply Chain Orchestrator. This panel shows what the product holds for this scene, and which rules are the game's own.",
  realIssue: "The product's issue",
  realIssueUid: 'Issue',
  realIssueStatus: 'Status',
  realNoIssue: 'The product has no issue for this scene.',
  realNoStatus: 'No status to show.',
  realKpi: 'The KPI that raised it',
  realKpiName: 'KPI',
  realKpiValue: 'Value',
  realWatching: 'Watching threshold',
  realWarning: 'Warning threshold',
  realNoKpi: 'No KPI to show.',
  realNoValue: 'No value',
  realAsOf: 'computed by the product as of',
  realFigures: 'The figures and where each one came from',
  realNoFigures: 'No figures yet.',
  realField: 'field',
  realReads: 'Reads:',
  realRules: 'Game rules used',
  realRule: 'Game rule:',
  realWeather: 'The forecast behind this scene',
  realMode: 'Mode',
  realFetched: 'Fetched',
  realForecast: 'Forecast',
  realPeakAt: 'Hour of the peak',
  realFallback: 'Why a recorded forecast was used',
  realCalls: 'Calls to the product for this scene',
  realDayCalls: 'Calls to the product for the whole day',
  realNoCalls: 'None.',
  realMethod: 'Method',
  realPath: 'Path',
  realHttp: 'HTTP status',
  realMs: 'Milliseconds',
  realBusy: 'A busy day takes a second or two longer, because the product starts one issue analysis per second.',
  motionPause: 'Pause the snow and lights',
  motionPlay: 'Play the snow and lights',
  seatedTitle: 'Your turn: OcuRush',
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

// The words of the teaser link in the queue view: the video's length is its own, not a figure of the game, so they stand outside WORDS, which holds no digit.
export const TEASER = Object.freeze({ link: 'Teaser (30 s)', note: ': made by the author with Google Gemini (Veo), AI-generated.' });

// A node: { tag, key, text } for a leaf, { tag, key, children } for a parent; attrs is optional. An opaque node is
// { tag, key, attrs, opaque: true }: patch() sets its attributes only and never reads, writes or removes its children,
// because another module (js/art.js) fills it.
const node = (tag, key, text, attrs) => ({ tag, key, text, attrs });
// An address the page may link to: https, no spaces or quotes.
const isHttpsLink = (v) => typeof v === 'string' && /^https:\/\/[^\s"'<>]+$/.test(v);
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

// ---- "What is real here": the reply's real block of a scene, shown as it is. Nothing is computed, rounded, sorted or reworded; a member that is missing or malformed is left out. ----

const isNumber = (v) => typeof v === 'number' && Number.isFinite(v);

// A key and value row of a list of facts.
const fact = (key, label, value) => parent('div', key, [node('dt', 'label', label), node('dd', 'value', value)]);

// A section of the panel: a heading and its parts.
const panelSection = (key, heading, parts) => parent('section', key, [node('h3', 'heading', heading), ...parts]);

function issuePart(issue) {
  if (!isObject(issue) || !isText(issue.uid)) return panelSection('issue', WORDS.realIssue, [node('p', 'none', WORDS.realNoIssue)]);
  const status = isText(issue.status) ? issue.status : WORDS.realNoStatus;
  return panelSection('issue', WORDS.realIssue, [parent('dl', 'facts', [fact('uid', WORDS.realIssueUid, issue.uid), fact('status', WORDS.realIssueStatus, status)])]);
}

function kpiPart(kpi) {
  if (!isObject(kpi) || !isText(kpi.name)) return panelSection('kpi', WORDS.realKpi, [node('p', 'none', WORDS.realNoKpi)]);
  const rows = [fact('name', WORDS.realKpiName, kpi.name), fact('value', WORDS.realKpiValue, isNumber(kpi.value) ? String(kpi.value) : WORDS.realNoValue)];
  if (isNumber(kpi.watchingThreshold)) rows.push(fact('watching', WORDS.realWatching, String(kpi.watchingThreshold)));
  if (isNumber(kpi.warningThreshold)) rows.push(fact('warning', WORDS.realWarning, String(kpi.warningThreshold)));
  const parts = [parent('dl', 'facts', rows)];
  if (isText(kpi.asOf)) parts.push(node('p', 'as-of', `${WORDS.realAsOf} ${kpi.asOf}`));
  return panelSection('kpi', WORDS.realKpi, parts);
}

// Where a figure comes from: a product read ("GET path, field name") or a rule of the game ("Game rule: ..." and the paths it reads).
function sourceNodes(source) {
  if (!isObject(source)) return [];
  if (isText(source.method) && isText(source.path)) {
    return [node('p', 'source', isText(source.field) ? `${source.method} ${source.path}, ${WORDS.realField} ${source.field}` : `${source.method} ${source.path}`)];
  }
  if (isText(source.rule)) {
    const nodes = [node('p', 'source', `${WORDS.realRule} ${source.rule}`)];
    const reads = Array.isArray(source.from) ? source.from.filter(isText) : [];
    if (reads.length) nodes.push(node('p', 'reads', `${WORDS.realReads} ${reads.join(', ')}`));
    return nodes;
  }
  return [];
}

function figuresPart(figures) {
  const items = [];
  (Array.isArray(figures) ? figures : []).forEach((f, i) => {
    if (!isObject(f) || !isText(f.slot) || typeof f.text !== 'string') return;
    const parts = [node('p', 'label', isText(f.label) ? f.label : f.slot), node('p', 'value', f.text)];
    if (isText(f.asOf)) parts.push(node('p', 'as-of', `${WORDS.realAsOf} ${f.asOf}`));
    items.push(parent('li', `figure:${i}`, [...parts, ...sourceNodes(f.source)]));
  });
  return panelSection('figures', WORDS.realFigures, [items.length ? parent('ul', 'list', items) : node('p', 'none', WORDS.realNoFigures)]);
}

function rulesPart(rules) {
  const items = [];
  (Array.isArray(rules) ? rules : []).forEach((r, i) => {
    if (isObject(r) && isText(r.text)) items.push(node('li', `rule:${i}`, `${WORDS.realRule} ${r.text}`));
  });
  return items.length ? panelSection('rules', WORDS.realRules, [parent('ul', 'list', items)]) : null;
}

function weatherPart(weather) {
  if (!isObject(weather)) return null;
  const rows = [];
  if (isText(weather.mode)) rows.push(fact('mode', WORDS.realMode, weather.mode));
  if (isText(weather.fetchedAt)) rows.push(fact('fetched', WORDS.realFetched, weather.fetchedAt));
  if (isText(weather.source)) rows.push(fact('forecast', WORDS.realForecast, weather.source));
  if (isText(weather.peakAt)) rows.push(fact('peak', WORDS.realPeakAt, weather.peakAt));
  if (isText(weather.fallback)) rows.push(fact('fallback', WORDS.realFallback, weather.fallback));
  return rows.length ? panelSection('weather', WORDS.realWeather, [parent('dl', 'facts', rows)]) : null;
}

// A table of calls with headers, in a region of its own that scrolls inside itself when the window is too narrow.
function callsPart(key, heading, calls, tail = []) {
  const rows = [];
  (Array.isArray(calls) ? calls : []).forEach((c, i) => {
    if (!isObject(c) || !isText(c.method) || !isText(c.path) || !isNumber(c.status) || !isNumber(c.ms)) return;
    rows.push(parent('tr', `call:${i}`, [node('td', 'method', c.method), node('td', 'path', c.path), node('td', 'status', String(c.status)), node('td', 'ms', String(c.ms))]));
  });
  const head = parent('thead', 'head', [
    parent('tr', 'row', [
      node('th', 'method', WORDS.realMethod, { scope: 'col' }),
      node('th', 'path', WORDS.realPath, { scope: 'col' }),
      node('th', 'status', WORDS.realHttp, { scope: 'col' }),
      node('th', 'ms', WORDS.realMs, { scope: 'col' }),
    ]),
  ]);
  const table = rows.length
    ? parent('div', 'scroll', [parent('table', 'table', [head, parent('tbody', 'body', rows)])], { tabindex: '0', role: 'region', 'aria-label': heading })
    : node('p', 'none', WORDS.realNoCalls);
  return panelSection(key, heading, [table, ...tail]);
}

// The button that opens and closes the panel of a scene, and the panel while it is open (id is the scene's id).
function realNodes(scene, id, open) {
  const attrs = { type: 'button', 'data-real': id, 'aria-expanded': open ? 'true' : 'false', 'aria-controls': `real-panel-${id}` };
  const nodes = [node('button', 'real-toggle', WORDS.real, attrs)];
  if (!open) return nodes;
  const real = isObject(scene.real) ? scene.real : {};
  const parts = [node('p', 'about', WORDS.realAbout), issuePart(real.issue), kpiPart(real.kpi), figuresPart(real.figures)];
  for (const part of [rulesPart(real.rules), weatherPart(real.weather)]) if (part) parts.push(part);
  parts.push(callsPart('calls', WORDS.realCalls, real.calls));
  parts.push(callsPart('day-calls', WORDS.realDayCalls, real.dayCalls, [node('p', 'busy', WORDS.realBusy)]));
  nodes.push(parent('section', 'real-panel', parts, { id: `real-panel-${id}` }));
  return nodes;
}

function sceneNode(scene, busy, open) {
  const id = String(scene.id);
  const kids = [node('h2', 'kind', KIND_WORDS[scene.kind] ?? WORDS.kindOther)];
  if (scene.status === 'failed') {
    kids.push(node('p', 'failed', isText(scene.message) ? scene.message : WORDS.sceneFailed));
    kids.push(...realNodes(scene, id, open.has(id)));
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
  kids.push(...realNodes(scene, id, open.has(id)));
  return parent('section', `scene:${id}`, kids);
}

// The nodes of the page for a state. ui.busy is the set of action keys whose control is busy: sent and not yet answered, or
// accepted and waiting for a good read ("new-game", "next-day", "scene:<id>"); ui.open is the set of the ids of the scenes whose
// "What is real here" panel is open.
export function build(state, ui = {}) {
  const busy = ui.busy ?? new Set();
  const open = ui.open ?? new Set();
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
      if (isObject(s) && isText(s.id)) nodes.push(sceneNode(s, busy, open));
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
    const nodes = [node('p', 'seat:line', `${WORDS.queued}${place}`), node('p', 'seat:wait', WORDS.queueWait)];
    // The teaser is a link to the video's page, opened in a tab of its own; the page never embeds it.
    if (typeof seat.teaser === 'string' && isHttpsLink(seat.teaser)) {
      nodes.push(parent('p', 'seat:teaser', [node('a', 'seat:teaser-link', TEASER.link, { href: seat.teaser, target: '_blank', rel: 'noopener noreferrer' }), node('span', 'seat:teaser-note', TEASER.note)]));
    }
    nodes.push(button('leave-queue', WORDS.leaveQueue));
    return nodes;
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
