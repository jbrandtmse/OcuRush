// The dashboard link and the matching figures (Story 7.1, AD-14), on a stack installed with the local profile: Rush Week is played to the result
// screen, the result's link is opened, the viewer signs in on /csp/sc's login form with the password the README gives, and the dashboard's score,
// supplier on-time share, on-time count and delivered count are compared with the board's. One browser context, so one session, and the session is
// ended at the end (a Community Edition license has few units). This spec uses Playwright's own test and not the guarded one of support.js, because the
// dashboard is served by /csp/sc and the guard only lets the page's own files and the game's routes through. Failure messages hold counts and codes only.
import fs from 'node:fs';
import path from 'node:path';
import { test, expect } from '@playwright/test';
import { advanceUntilNotBusy, enabledOptions, nextDay, R1 } from './support.js';
import { clearSeat } from '../contract/stack.js';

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

test('Rush Week is played to the result, its link opens the dashboard, and the viewer sees the board\'s score, share, on-time and delivered counts', async ({ page }) => {
  test.skip(process.env.OCR_STACK_PROFILE !== 'local', 'the dashboard link and the viewer exist only on a stack installed with the local profile (OCR_STACK_PROFILE=local)');
  test.setTimeout(540000);
  const password = readmePassword();
  expect(password.length, 'the README gives the viewer a password').toBeGreaterThan(0);
  clearSeat();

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
  const latest = (pred) => answers.findLast((a) => a && a.game && pred(a));

  // The page's own join takes the seat and starts a game at day 0; every day is advanced, and every scene gets its first option.
  await page.goto('/ocurush/');
  await expect(nextDay(page)).toBeVisible();
  let days = 0;
  for (;;) {
    await advanceUntilNotBusy(page);
    days += 1;
    await expect.poll(() => latest((a) => a.game.day === days && a.game.phase !== 'dayStart') !== undefined, { timeout: 60000 }).toBe(true);
    while ((await enabledOptions(page).count()) > 0) {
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
    }
    await expect.poll(() => latest((a) => a.game.day === days && a.board !== null && a.game.phase !== 'scenes') !== undefined, { timeout: 60000 }).toBe(true);
    if (latest((a) => a.game.day === days && a.board !== null).game.phase === 'seasonEnd') break;
    expect(days, 'the season ended').toBeLessThan(30);
  }

  // The board's figures at the season's end, as the result keeps them.
  await expect.poll(() => latest((a) => a.game.phase === 'seasonEnd' && a.result !== null) !== undefined, { timeout: 30000 }).toBe(true);
  const final = latest((a) => a.game.phase === 'seasonEnd' && a.result !== null);
  const figure = (slot) => final.result.figures.find((f) => f.slot === slot).value;
  const board = { score: figure('score'), share: figure('share'), onTime: figure('onTime'), delivered: figure('delivered') };
  for (const [slot, value] of Object.entries(board)) expect(typeof value, `the board's ${slot} is a number`).toBe('number');

  // The result's link opens the dashboard; the login form is /csp/sc's own.
  const link = page.locator('[data-key="result"] a[data-key="dashboard"]');
  await expect(link).toHaveText(R1.dashboard);
  await link.click();
  await page.waitForURL(/\/csp\/sc\//);
  await page.locator('input[name="IRISUsername"]').fill(VIEWER);
  await page.locator('input[name="IRISPassword"]').fill(password);
  await Promise.all([page.waitForNavigation({ waitUntil: 'load' }), page.locator('input[type="submit"]').first().click()]);
  await expect(page).toHaveURL(/DASHBOARD=OcuRush\/Warehouse\.dashboard/);

  // Each widget is a scorecard in a frame of its own; the values are the frame's texts after its column headers. The first list of a widget is its headers, the second the
  // headers whose value must not be empty.
  const WIDGETS = {
    score: [['Score', 'Starting score', 'Ledger total'], ['Score', 'Starting score', 'Ledger total']],
    supplier: [['On time (percent)', 'On-time shipments', 'Delivered shipments', 'Note'], ['On time (percent)', 'On-time shipments', 'Delivered shipments']],
    expiring: [['Expiring (percent of units on hand)', 'Units expiring', 'Units on hand', 'Game date', 'Note'], ['Expiring (percent of units on hand)', 'Units expiring', 'Units on hand', 'Game date', 'Note']],
    lateOrders: [['Status', 'Late sales orders'], ['Status', 'Late sales orders']],
    humidity: [['Peak humidity today (percent)', 'Reading', 'Damp-air line (a game rule, percent)', 'Humidity issue'], ['Peak humidity today (percent)', 'Reading', 'Damp-air line (a game rule, percent)', 'Humidity issue']],
    revenue: [['Product', 'Revenue'], ['Product', 'Revenue']],
  };
  const shown = {};
  const missing = () => Object.keys(WIDGETS).filter((w) => !shown[w] || WIDGETS[w][1].some((h) => (shown[w][h] ?? '') === ''));
  await expect
    .poll(
      async () => {
        for (const frame of page.frames()) {
          const texts = await frame.evaluate(() => Array.from(document.querySelectorAll('text')).map((e) => e.textContent)).catch(() => []);
          for (const [widget, [headers]] of Object.entries(WIDGETS)) {
            const found = card(texts, headers);
            if (found && (!shown[widget] || WIDGETS[widget][1].some((h) => (shown[widget][h] ?? '') === ''))) shown[widget] = found;
          }
        }
        return missing().join(',');
      },
      { timeout: 90000, message: 'every widget of the dashboard shows its values; the widgets named here do not' },
    )
    .toBe('');
  const dashboard = {
    score: number('Score', 'Score', shown.score.Score),
    share: number('Supplier on-time', 'On time (percent)', shown.supplier['On time (percent)']),
    onTime: number('Supplier on-time', 'On-time shipments', shown.supplier['On-time shipments']),
    delivered: number('Supplier on-time', 'Delivered shipments', shown.supplier['Delivered shipments']),
  };
  expect(number('Late sales orders', 'Late sales orders', shown.lateOrders['Late sales orders']), 'the product counts late sales orders').toBeGreaterThan(0);
  expect(number('Stock expiring', 'Units on hand', shown.expiring['Units on hand']), 'the stock figure counts units on hand').toBeGreaterThan(0);
  expect(dashboard.score, 'the dashboard score is the board score').toBeCloseTo(board.score, 2);
  expect(dashboard.share, 'the dashboard share is the board share').toBe(board.share);
  expect(dashboard.onTime, 'the dashboard on-time count is the board count').toBe(board.onTime);
  expect(dashboard.delivered, 'the dashboard delivered count is the board count').toBe(board.delivered);

  // The viewer's session ends here, so the license unit goes back.
  await page.goto('/csp/sc/_DeepSee.UserPortal.DashboardViewer.zen?IRISLogout=end');
});
