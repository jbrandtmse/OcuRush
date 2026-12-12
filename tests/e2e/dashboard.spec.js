// The dashboard link and the matching figures (Story 7.1, AD-14), on a stack installed with the local profile: Rush Week is played to the result
// screen, the result's link is opened (in a tab of its own, so the result and the seat stay), the viewer signs in on /csp/sc's login form with the password the README
// gives, and the dashboard's score, supplier on-time share, on-time count and delivered count are compared with the board's. ci/gate.sh's browser suite runs this file on a
// stack of the local profile; on any other stack both tests skip. One browser context, so one session, and the session is ended at the end (a Community
// Edition license has few units). This spec uses Playwright's own test and not the guarded one of support.js, because the
// dashboard is served by /csp/sc and the guard only lets the page's own files and the game's routes through. Failure messages hold counts and codes only.
import fs from 'node:fs';
import path from 'node:path';
import { test, expect } from '@playwright/test';
import { advanceUntilNotBusy, enabledOptions, newGameButton, nextDay, R1 } from './support.js';
import { clearSeat, stackExec } from '../contract/stack.js';

const ROOT = path.join(import.meta.dirname, '..', '..');
const VIEWER = 'ocurushviewer';

// The viewer's password as a reader finds it: the one in backticks after the word password in the README's dashboard section.
const readmePassword = () => {
  const section = fs.readFileSync(path.join(ROOT, 'README.md'), 'utf8').split('## The warehouse dashboard')[1] ?? '';
  return /password `([^`]+)`/.exec(section)?.[1] ?? '';
};

// The numbers of one scorecard: the texts of the widget's frame are its column headers, then its values in the same order. Returns
// { header: text } for the headers listed, or null while the frame does not show them all with their values.
const card = (texts, headers) => {
  const first = texts.indexOf(headers[0]);
  if (first < 0 || texts.length < first + 2 * headers.length) return null;
  if (headers.some((h, i) => texts[first + i] !== h)) return null;
  return Object.fromEntries(headers.map((h, i) => [h, texts[first + headers.length + i]]));
};

const number = (widget, header, shown) => {
  const text = (shown ?? '').replace(/,/g, '');
  if (text === '' || Number.isNaN(Number(text))) throw new Error(`the widget ${widget} has no value for ${header}`);
  return Number(text);
};

test.afterEach(() => clearSeat());

// The widgets of the dashboard, each a scorecard in a frame of its own: the first list of a widget is its column headers, the second the headers whose value must not be empty.
const WIDGETS = {
  score: [['Score', 'Starting score', 'Ledger total'], ['Score', 'Starting score', 'Ledger total']],
  supplier: [['On time (percent)', 'On-time shipments', 'Delivered shipments', 'Note'], ['On time (percent)', 'On-time shipments', 'Delivered shipments']],
  expiring: [['Expiring (percent)', 'Units expiring', 'Units on hand', 'Game date', 'Note'], ['Expiring (percent)', 'Units expiring', 'Units on hand', 'Game date', 'Note']],
  lateOrders: [['Delivered or due over a day after the requested date', 'Orders'], ['Delivered or due over a day after the requested date', 'Orders']],
  humidity: [['Peak (percent)', 'Reading', 'Damp-air line (percent)', 'Humidity issue'], ['Peak (percent)', 'Reading', 'Damp-air line (percent)', 'Humidity issue']],
  revenue: [['Product', 'Revenue'], ['Product', 'Revenue']],
};

// The units on hand the product holds now, summed over the lots with some quantity from the product's own lot list (the data API), the reference the stock widget is compared with.
function unitsOnHand() {
  const out = stackExec('Do ##class(OcuRush.Product.Dataset).ListRecords("productinventories", .rows, 1000) Set it = rows.%GetIterator(), sum = 0 While it.%GetNext(, .lot) { If +lot.quantity > 0 Set sum = sum + lot.quantity } Write "units-on-hand:", sum, !');
  const units = Number(/units-on-hand:([0-9]+)/.exec(out)?.[1]);
  if (!Number.isInteger(units) || units <= 0) throw new Error('the units on hand of the stack were not read');
  return units;
}

// The number of scene processes still at work on a choice: processes the product has not ended whose scene has a decision (one that waits for a choice has none), read from the stack. A process
// can outlive its choice's productStatus confirmed by about 20 s, and a reset cannot delete one that is at work (DW-230), so the status alone does not say that a reset can begin.
function scenesAtWork() {
  const out = stackExec('Set rs = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Production.SceneProcess WHERE %IsCompleted = 0 AND SceneId IN (SELECT SceneId FROM OcuRush_Store.Decision)") Do rs.%Next() Write "at-work:", rs.%GetData(1), !');
  const count = Number(/at-work:([0-9]+)/.exec(out)?.[1]);
  if (!Number.isInteger(count)) throw new Error('the scene processes of the stack were not counted');
  return count;
}

// Skips the test on a stack that was not installed with the local profile. A run that asks for a local stack (OCR_STACK_PROFILE=local) never skips, so it cannot pass with nothing run.
function onlyOnALocalStack() {
  const profile = /profile:([a-z]*)/.exec(stackExec('Write "profile:",##class(OcuRush.Engine.Config).Profile(),!'))?.[1];
  test.skip(profile !== 'local' && process.env.OCR_STACK_PROFILE !== 'local', `the dashboard link and the viewer exist only on a stack installed with the local profile; this one is ${profile}`);
}

// Waits until no scene process is at work on a choice, so that the next reset finds nothing it cannot delete.
async function scenesSettled() {
  await expect.poll(() => scenesAtWork(), { timeout: 90000, intervals: [2000], message: 'the scene process of every choice ended' }).toBe(0);
}

// Records the page's state answers; latest(pred) is the newest answer with a game that pred accepts.
function watchState(page) {
  const answers = [];
  page.on('response', async (res) => {
    const url = new URL(res.url());
    if (res.request().method() !== 'GET' || url.pathname !== '/ocurush/api/state') return;
    try {
      answers.push(await res.json());
    } catch {
      // an answer without a JSON body is not recorded
    }
  });
  return { answers, latest: (pred) => answers.findLast((a) => a && a.game && pred(a)) };
}

// Plays the game of the page from its day 0 to the result screen: every day is advanced and every scene gets its first option. Returns the board's figures at the season's end, as the result keeps them.
async function playToSeasonEnd(page, { latest }) {
  let days = 0;
  for (;;) {
    await advanceUntilNotBusy(page);
    days += 1;
    await expect.poll(() => latest((a) => a.game.day === days && a.game.phase !== 'dayStart') !== undefined, { timeout: 60000 }).toBe(true);
    // A day in the phase scenes has a scene to answer until the state leaves the phase; its options can be drawn a moment after the answer that carries them.
    while (latest((a) => a.game.day === days).game.phase === 'scenes') {
      await expect.poll(async () => latest((a) => a.game.day === days).game.phase !== 'scenes' || (await enabledOptions(page).count()) > 0, { timeout: 60000, message: 'the day has an option to choose, or its scenes are done' }).toBe(true);
      if ((await enabledOptions(page).count()) === 0) break;
      const option = enabledOptions(page).first();
      const sceneId = await option.getAttribute('data-scene');
      const applied = page.waitForResponse(async (r) => {
        if (r.request().method() !== 'GET' || new URL(r.url()).pathname !== '/ocurush/api/state') return false;
        try {
          return (await r.json()).scenes.some((s) => s.id === sceneId && s.decision.status === 'applied');
        } catch {
          return false;
        }
      });
      await option.click();
      await applied;
      // The page draws the answer a moment after it: the next option is read once this scene offers none.
      await expect(enabledOptions(page).and(page.locator(`[data-scene="${sceneId}"]`))).toHaveCount(0);
    }
    await expect.poll(() => latest((a) => a.game.day === days && a.board !== null && a.game.phase !== 'scenes') !== undefined, { timeout: 60000 }).toBe(true);
    if (latest((a) => a.game.day === days && a.board !== null).game.phase === 'seasonEnd') break;
    expect(days, 'the season ended').toBeLessThan(30);
  }
  await expect.poll(() => latest((a) => a.game.phase === 'seasonEnd' && a.result !== null) !== undefined, { timeout: 30000 }).toBe(true);
  const final = latest((a) => a.game.phase === 'seasonEnd' && a.result !== null);
  const figure = (slot) => final.result.figures.find((f) => f.slot === slot).value;
  const board = { score: figure('score'), share: figure('share'), onTime: figure('onTime'), delivered: figure('delivered') };
  for (const [slot, value] of Object.entries(board)) expect(typeof value, `the board's ${slot} is a number`).toBe('number');
  // The scene process of a choice works on for some seconds after the choice is applied. The game is left only when none does, so that the next reset can begin.
  await scenesSettled();
  return board;
}

// Fills /csp/sc's login form with the viewer's name and the password and submits it.
async function signIn(page, password) {
  await page.locator('input[name="IRISUsername"]').fill(VIEWER);
  await page.locator('input[name="IRISPassword"]').fill(password);
  await Promise.all([page.waitForNavigation({ waitUntil: 'load' }), page.locator('input[type="submit"]').first().click()]);
  await expect(page).toHaveURL(/DASHBOARD=OcuRush\/Warehouse\.dashboard/);
}

// Waits until every widget of the dashboard in <page> shows its values and returns them: { widget: { header: text } }. Fails naming the widgets that show none, and naming every text of a
// widget that the edge of its frame cuts (the text element holds all of a text that is drawn only in part). <optional> names, for a widget, the headers whose value may be empty (at day 0
// the humidity widget has no reading, so its Reading column is empty).
async function readWidgets(page, optional = {}) {
  const shown = {};
  const cut = {};
  const required = (w) => WIDGETS[w][1].filter((h) => !(optional[w] ?? []).includes(h));
  const complete = (w) => shown[w] && required(w).every((h) => (shown[w][h] ?? '') !== '');
  await expect
    .poll(
      async () => {
        for (const frame of page.frames()) {
          const drawn = await frame.evaluate(() => Array.from(document.querySelectorAll('text')).map((e) => ({ text: e.textContent, right: e.getBoundingClientRect().right, edge: document.documentElement.clientWidth }))).catch(() => []);
          const texts = drawn.map((d) => d.text);
          for (const [widget, [headers]] of Object.entries(WIDGETS)) {
            const found = card(texts, headers);
            if (!found || complete(widget)) continue;
            shown[widget] = found;
            cut[widget] = drawn.filter((d) => d.right > d.edge).map((d) => d.text);
          }
        }
        return Object.keys(WIDGETS).filter((w) => !complete(w)).join(',');
      },
      { timeout: 90000, message: 'every widget of the dashboard shows its values; the widgets named here do not' },
    )
    .toBe('');
  expect(Object.values(cut).flat(), 'the widgets show all of every text').toEqual([]);
  return shown;
}

test('Rush Week is played to the result, its link opens the dashboard, and the viewer sees the board\'s score, share, on-time and delivered counts', async ({ page, context }) => {
  onlyOnALocalStack();
  test.setTimeout(540000);
  const password = readmePassword();
  expect(password.length, 'the README gives the viewer a password').toBeGreaterThan(0);
  await scenesSettled();
  clearSeat();

  const watch = watchState(page);

  // The page's own join takes the seat and starts a game at day 0.
  await page.goto('/ocurush/');
  await expect(nextDay(page)).toBeVisible();
  const board = await playToSeasonEnd(page, watch);

  // The result's link opens the dashboard in a tab of its own; the login form is /csp/sc's own.
  const link = page.locator('[data-key="result"] a[data-key="dashboard"]');
  await expect(link).toHaveText(R1.dashboard);
  const leaves = [];
  page.on('request', (r) => {
    if (r.method() === 'DELETE') leaves.push(new URL(r.url()).pathname);
  });
  const [viewer] = await Promise.all([context.waitForEvent('page', { timeout: 30000 }), link.click()]);
  await viewer.waitForURL(/\/csp\/sc\//);
  await signIn(viewer, password);

  const shown = await readWidgets(viewer);
  const dashboard = {
    score: number('Score', 'Score', shown.score.Score),
    share: number('Supplier on-time', 'On time (percent)', shown.supplier['On time (percent)']),
    onTime: number('Supplier on-time', 'On-time shipments', shown.supplier['On-time shipments']),
    delivered: number('Supplier on-time', 'Delivered shipments', shown.supplier['Delivered shipments']),
  };
  expect(number('Late sales orders', 'Orders', shown.lateOrders.Orders), 'the product counts late sales orders').toBeGreaterThan(0);
  expect(number('Stock expiring', 'Units on hand', shown.expiring['Units on hand']), 'the stock figure counts units on hand').toBeGreaterThan(0);
  expect(dashboard.score, 'the dashboard score is the board score').toBeCloseTo(board.score, 2);
  expect(dashboard.share, 'the dashboard share is the board share').toBe(board.share);
  expect(dashboard.onTime, 'the dashboard on-time count is the board count').toBe(board.onTime);
  expect(dashboard.delivered, 'the dashboard delivered count is the board count').toBe(board.delivered);

  // Looking at the dashboard costs the player nothing: the game's page still shows the result and gave up no seat.
  await page.bringToFront();
  await expect(page.locator('[data-key="result"] li')).not.toHaveCount(0);
  expect(leaves, 'opening the dashboard gives up no seat').toEqual([]);

  // The viewer's session ends here, so the license unit goes back.
  await viewer.goto('/csp/sc/_DeepSee.UserPortal.DashboardViewer.zen?IRISLogout=end');
});

test('after a game is played and a new game is started, every widget of the dashboard shows the figures of a new game and nothing of the game before it', async ({ page, context }) => {
  onlyOnALocalStack();
  test.setTimeout(540000);
  const password = readmePassword();
  expect(password.length, 'the README gives the viewer a password').toBeGreaterThan(0);
  await scenesSettled();
  clearSeat();
  const watch = watchState(page);
  await page.goto('/ocurush/');
  await expect(nextDay(page)).toBeVisible();
  await expect.poll(() => watch.latest((a) => typeof a.dashboard === 'string') !== undefined, { timeout: 30000 }).toBe(true);
  const link = watch.latest((a) => typeof a.dashboard === 'string').dashboard;

  // The dashboard has a page of its own in the same context, so the game's page keeps its seat. The viewer signs in once; a new game at day 0 is what every later read must show.
  const dashboard = await context.newPage();
  await dashboard.goto(link);
  await signIn(dashboard, password);
  const dayZero = { humidity: ['Reading'] };
  const fresh = await readWidgets(dashboard, dayZero);
  const unitsAtStart = unitsOnHand();
  expect(number('Stock expiring', 'Units on hand', fresh.expiring['Units on hand']), 'the stock widget at day 0 counts the units the product holds').toBe(unitsAtStart);

  const board = await playToSeasonEnd(page, watch);
  await dashboard.reload();
  const played = await readWidgets(dashboard);
  expect(played.score.Score, 'the played game moved the score, so the comparison below is not between two untouched games').not.toBe(fresh.score.Score);
  expect(played.supplier['Delivered shipments'], 'the played game moved the supplier counts').not.toBe(fresh.supplier['Delivered shipments']);
  expect(Number(played.score.Score.replace(/,/g, '')), 'the dashboard shows the played game\'s score at its end').toBeCloseTo(board.score, 2);
  const unitsAtEnd = unitsOnHand();
  expect(unitsAtEnd, 'the played game changed the stock, so the comparison below is not between two untouched stocks').not.toBe(unitsAtStart);
  expect(number('Stock expiring', 'Units on hand', played.expiring['Units on hand']), 'the stock widget at the season\'s end counts the units the product holds then').toBe(unitsAtEnd);

  const mark = watch.answers.length;
  await newGameButton(page).click();
  await expect.poll(() => watch.answers.slice(mark).some((a) => a && a.game && a.game.day === 0 && a.result === null && a.board === null), { timeout: 60000 }).toBe(true);
  await dashboard.reload();
  const again = await readWidgets(dashboard, dayZero);
  expect(number('Stock expiring', 'Units on hand', again.expiring['Units on hand']), 'the stock widget after a new game counts the units the product holds now, not those of the game before').toBe(unitsAtStart);
  for (const widget of Object.keys(WIDGETS)) expect(again[widget], `the ${widget} widget after a new game is the widget of the first game's day 0`).toEqual(fresh[widget]);

  await dashboard.goto('/csp/sc/_DeepSee.UserPortal.DashboardViewer.zen?IRISLogout=end');
});
