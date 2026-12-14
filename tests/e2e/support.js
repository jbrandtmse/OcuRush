// Shared by the browser specs, and by the contract specs for sleep and clone: the network guard (an automatic fixture), serveFixtures,
// routeUndrawn for the art placeholder, open, the locators of the game, advanceUntilNotBusy and openOnScene for the live specs.
import fs from 'node:fs';
import path from 'node:path';
import { test as base, expect } from '@playwright/test';

export { expect };

const FIXTURES = path.join(import.meta.dirname, 'fixtures');

// The parsed fixture tests/e2e/fixtures/<name>.json (a fresh copy on every call).
export const fixture = (name) => JSON.parse(fs.readFileSync(path.join(FIXTURES, `${name}.json`), 'utf8'));

// The seat token serveFixtures gives to POST /seat: 43 characters of the token alphabet, an obviously fake value that no server ever issued.
export const TEST_SEAT_TOKEN = 'fake-test-token-xxxxxxxxxxxxxxxxxxxxxxxxxxx';

// The route a request to /ocurush/api names: 'seat' (POST /seat), 'leave' (DELETE /seat), 'state', 'game', 'advance' or 'choice',
// else null.
export function apiRoute(method, pathname) {
  const rest = pathname.startsWith('/ocurush/api/') ? pathname.slice('/ocurush/api'.length) : '';
  if (method === 'POST' && rest === '/seat') return 'seat';
  if (method === 'DELETE' && rest === '/seat') return 'leave';
  if (method === 'GET' && rest === '/state') return 'state';
  if (method === 'POST' && rest === '/game') return 'game';
  if (method === 'POST' && rest === '/day/advance') return 'advance';
  if (method === 'POST' && /^\/scenes\/[^/]+\/choice$/.test(rest)) return 'choice';
  return null;
}

// The route a request names when it is one of the six routes on <origin> with no query, else null.
function ownRoute(origin, method, href) {
  const url = new URL(href);
  if (url.origin !== origin || url.search !== '') return null;
  return apiRoute(method, url.pathname);
}

// True when a page may request the URL: a page file under /ocurush/ (not the API) by GET, or one of the six routes.
function allowed(origin, method, href) {
  const url = new URL(href);
  if (url.origin !== origin || url.search !== '') return false;
  if (url.pathname.startsWith('/ocurush/api/')) return apiRoute(method, url.pathname) !== null;
  return method === 'GET' && url.pathname.startsWith('/ocurush/');
}

// The guard's list of violations for each page, so that serveFixtures can add the requests it refuses.
const violationsOf = new WeakMap();

export const test = base.extend({
  // Every request of the page that is not a page file or one of the six routes is aborted and recorded, and so is
  // a request serveFixtures has no answer for; the test fails after it ends when any was recorded.
  guard: [
    async ({ page, baseURL }, use) => {
      const origin = new URL(baseURL).origin;
      const violations = [];
      violationsOf.set(page, violations);
      await page.route('**/*', (route) => {
        const request = route.request();
        if (allowed(origin, request.method(), request.url())) return route.continue();
        const url = new URL(request.url());
        violations.push(`${request.method()} ${url.origin === origin ? url.pathname : 'outside-origin'}`);
        return route.abort('blockedbyclient');
      });
      await use(undefined);
      expect(violations).toEqual([]);
    },
    { auto: true },
  ],
});

const STATUS_OF_FIXTURE = (name) => (name.startsWith('error-') ? 409 : 200);

// Answers the page's six routes from fixtures. plan has one list for each of seat (POST /seat), leave (DELETE /seat), state, game,
// advance and choice; every request of that route takes the next entry of its list, and the last entry stays. The seat list is, unless
// the plan gives one, one answer that seats the visitor with TEST_SEAT_TOKEN, and the leave list is, unless the plan gives one, one
// answer 200 that says the visitor has no seat. An entry is:
//   'state-scenes'                      a fixture (an error-* fixture answers 409, any other 200)
//   { status, file | body, delayMs }    an answer of that status (after delayMs, and after the promise `until` is settled, when given)
//   { status, raw, contentType }        an answer whose body is the text `raw`, sent as it is (a proxy's refusal is not JSON)
//   'network'                           a request that fails the way a lost connection does
// A request that is not one of the six routes on the stack's origin goes on to the network guard, which records it.
// A route the plan has no entry for is aborted, never sent to the stack, listed in serve.unplanned and recorded by the
// guard. serve.dispose() removes the plan's route (the guard stays).
// serve.set(route, entries) replaces a list (the next request takes its first entry); serve.log holds
// { route, at, body, headers, path } for every request that was answered, in order, headers as the browser sent them
// (cookies included); serve.count(route) counts them.
export async function serveFixtures(page, plan = {}) {
  const origin = new URL(process.env.OCR_BASE_URL).origin;
  const seated = { status: 200, body: { token: TEST_SEAT_TOKEN, seat: { status: 'seated', position: null } } };
  const left = { status: 200, body: { seat: { status: 'none', position: null } } };
  const lists = { seat: [seated], leave: [left], state: [], game: [], advance: [], choice: [], ...plan };
  const positions = { seat: 0, leave: 0, state: 0, game: 0, advance: 0, choice: 0 };
  const log = [];
  const unplanned = [];
  const pattern = '**/ocurush/api/**';
  const handler = async (route) => {
    const request = route.request();
    const name = ownRoute(origin, request.method(), request.url());
    if (name === null) return route.fallback();
    const list = lists[name];
    if (!list || list.length === 0) {
      unplanned.push(name);
      violationsOf.get(page)?.push(`unplanned ${name}`);
      return route.abort('blockedbyclient');
    }
    const entry = list[Math.min(positions[name], list.length - 1)];
    positions[name] += 1;
    log.push({ route: name, at: Date.now(), body: request.postData(), headers: await request.allHeaders(), path: new URL(request.url()).pathname });
    if (entry === 'network') return route.abort('connectionfailed');
    const spec = typeof entry === 'string' ? { file: entry, status: STATUS_OF_FIXTURE(entry) } : entry;
    if (spec.delayMs) await sleep(spec.delayMs);
    if (spec.until) await spec.until;
    if (spec.raw !== undefined) return route.fulfill({ status: spec.status ?? 200, contentType: spec.contentType ?? 'text/plain', body: spec.raw });
    const body = spec.body ?? fixture(spec.file);
    return route.fulfill({ status: spec.status ?? 200, contentType: 'application/json', body: JSON.stringify(body) });
  };
  await page.route(pattern, handler);
  return {
    log,
    // the routes the page called that the plan has no entry for: aborted, never sent to the stack
    unplanned,
    // removes only this plan's route, so the network guard stays in place
    dispose: () => page.unroute(pattern, handler),
    count: (name) => log.filter((e) => e.route === name).length,
    set(name, entries) {
      lists[name] = entries;
      positions[name] = 0;
    },
  };
}

export const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

// A deep copy of a JSON value.
export const clone = (v) => JSON.parse(JSON.stringify(v));

// The locators the specs of the page share.
export const game = (page) => page.locator('#game');
export const status = (page) => page.locator('#status');
export const newGameButton = (page) => page.locator('#new-game');
export const nextDay = (page) => page.locator('#game button[data-key="next-day"]');
export const options = (page) => page.locator('#game button[data-option]');
export const enabledOptions = (page) => page.locator('#game button[data-option]:not([aria-disabled="true"])');
export const bodyText = (page) => page.locator('body').innerText();

// Opens the page on <plan> (see serveFixtures). Each id of <undrawn> has its drawing module answered as an undrawn picture, so the slot
// shows its alt text in the placeholder. The returned dispose also removes those routes.
export async function open(page, plan, undrawn = []) {
  const drawAgain = await routeUndrawn(page, undrawn);
  const serve = await serveFixtures(page, plan);
  await page.goto('/ocurush/');
  return {
    ...serve,
    dispose: async () => {
      await serve.dispose();
      await drawAgain();
    },
  };
}

const isAdvance = (r) => r.request().method() === 'POST' && new URL(r.url()).pathname === '/ocurush/api/day/advance';

// Presses Next day (<press> does it; by default a click) until the advance is not answered busy: a busy answer changed nothing, so the
// press is repeated 1 second later, at most 10 times in all. Expects the answer to be 200 and returns it. Throws 'Next day was always
// answered busy' when every answer was busy.
export async function advanceUntilNotBusy(page, press = () => nextDay(page).click()) {
  for (let tries = 0; tries < 10; tries++) {
    const advanced = page.waitForResponse(isAdvance);
    await press();
    const answer = await advanced;
    if (answer.status() !== 409 || (await answer.json().catch(() => null))?.error?.code !== 'busy') {
      expect(answer.status(), 'the Next day answer').toBe(200);
      return answer;
    }
    if (tries < 9) await sleep(1000);
  }
  throw new Error('Next day was always answered busy');
}

// On a live stack: opens the page (its own join takes the seat when nobody holds it), presses Next day until the advance is not
// answered busy (advanceUntilNotBusy) and waits until an option of the new day can be chosen.
export async function openOnScene(page) {
  await page.goto('/ocurush/');
  await expect(nextDay(page)).toBeVisible();
  await advanceUntilNotBusy(page);
  await expect(enabledOptions(page).first()).toBeVisible({ timeout: 30000 });
}

// Answers the drawing module of each art id in <ids> as a picture that is not drawn (export default null), so that its slot shows the
// alt text in the placeholder. Call it before page.goto. Returns a function that removes those routes.
export async function routeUndrawn(page, ids) {
  const handler = (route) => route.fulfill({ status: 200, contentType: 'text/javascript', body: 'export default null;' });
  const patterns = ids.map((id) => `**/ocurush/art/${id}.js`);
  for (const pattern of patterns) await page.route(pattern, handler);
  return async () => {
    for (const pattern of patterns) await page.unroute(pattern, handler);
  };
}

// A hold for one answer: give the answer's entry `until: hold.until`, and call hold.release() to let it go. It orders a test's steps
// without a real-time delay on a paused page clock.
export function hold() {
  let release;
  const until = new Promise((resolve) => {
    release = resolve;
  });
  return { until, release };
}

// Makes document.visibilityState and document.hidden follow window.__ocrVisibility ('visible' until a test sets it), so that a test
// can hide the tab of a page: call it before page.goto, then setVisibility.
export async function emulateVisibility(page) {
  await page.addInitScript(() => {
    window.__ocrVisibility = 'visible';
    Object.defineProperty(document, 'visibilityState', { configurable: true, get: () => window.__ocrVisibility });
    Object.defineProperty(document, 'hidden', { configurable: true, get: () => window.__ocrVisibility === 'hidden' });
  });
}

// Sets the visibility emulateVisibility installed ('hidden' or 'visible') and dispatches visibilitychange.
export async function setVisibility(page, state) {
  await page.evaluate((value) => {
    window.__ocrVisibility = value;
    document.dispatchEvent(new Event('visibilitychange'));
  }, state);
}

// Records the method, the path and the keepalive flag of every fetch the page makes (no header value, no body), which Playwright's
// request does not show for keepalive. Call it before page.goto; the returned function reads the list: [{ method, path, keepalive }].
export async function recordFetchInit(page) {
  await page.addInitScript(() => {
    window.__ocrFetches = [];
    const original = window.fetch.bind(window);
    window.fetch = (input, init) => {
      const url = new URL(typeof input === 'string' ? input : input.url, location.href);
      window.__ocrFetches.push({ method: (init && init.method) || 'GET', path: url.pathname, keepalive: !!(init && init.keepalive) });
      return original(input, init);
    };
  });
  return () => page.evaluate(() => window.__ocrFetches);
}

// Every word the page shows that the server does not send, byte for byte as the stories' specs set them.
// The words of the teaser link: outside R1, as in the page, because WORDS holds no digit.
export const TEASER = Object.freeze({ link: 'Teaser (30 s)', note: ': made by the author with Google Gemini (Veo), AI-generated.' });

export const R1 = Object.freeze({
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
  noscript: 'This game needs JavaScript to run.',
});
