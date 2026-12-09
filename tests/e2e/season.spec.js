// The live play-through: a fresh fixture-3day game, played by keyboard only, from "New game" to the season's
// result, on a real stack over real HTTP as the unauthenticated web user. Records, for each choice, the time from
// the key press to the outcome being shown (an annotation; no assertion). Failure messages hold counts and codes only.
import { test, expect, R1 } from './support.js';
import { clearSeat, seatHeader } from '../contract/stack.js';

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

const PRODUCT_WORDS = [R1.productConfirmed, R1.productRepaired, R1.productAwaiting, R1.productActionError];
const escape = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const anyProductWord = new RegExp(`^(${PRODUCT_WORDS.map(escape).join('|')})$`);
const confirmedWord = new RegExp(`^(${[R1.productConfirmed, R1.productRepaired].map(escape).join('|')})$`);

// The stack is left with no seat and no place (the content gate answers 423 on a stack with a seat held).
test.afterEach(() => clearSeat());

test('the season is played by keyboard from New game to the result, and leaving the page gives the seat up', async ({ page, request }) => {
  // The test's own start: nobody is seated, so the page's own join takes the seat, and the new game that gives it opens the page on a game at day 0.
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

  const newGame = page.locator('#new-game');
  const nextDay = page.locator('#game button[data-key="next-day"]');
  const enabledOptions = page.locator('#game button[data-option]:not([aria-disabled="true"])');

  await page.goto('/ocurush/');
  await expect(nextDay).toBeVisible();
  await page.evaluate(() => {
    window.__press = {};
    window.__shown = {};
    document.addEventListener(
      'keydown',
      (e) => {
        const scene = e.target instanceof Element ? e.target.getAttribute('data-scene') : null;
        if (e.key === 'Enter' && scene) window.__press[scene] = performance.now();
      },
      true,
    );
    new MutationObserver(() => {
      document.querySelectorAll('#game [data-key="outcome"]').forEach((el) => {
        const key = el.closest('section').getAttribute('data-key');
        window.__shown[key] ??= performance.now();
      });
    }).observe(document.getElementById('game'), { subtree: true, childList: true, characterData: true });
  });

  // New game, by keyboard: Tab reaches it first, Enter starts a game.
  await page.keyboard.press('Tab');
  await expect(newGame).toBeFocused();
  const started = page.waitForResponse((r) => r.request().method() === 'POST' && new URL(r.url()).pathname === '/ocurush/api/game');
  await page.keyboard.press('Enter');
  expect((await started).status()).toBe(200);
  await expect(page.locator('[data-key="line:day-zero"]')).toBeVisible();

  const timings = [];
  let tabbedToB = false;
  let lastScene = null;
  let days = 0;
  for (;;) {
    // the next day: Tab from New game reaches Give up the seat, and the next Tab Next day, at day 0; later it is focused already
    if (days === 0) {
      await page.keyboard.press('Tab');
      await expect(page.locator('#seat button[data-key="give-up"]')).toBeFocused();
      await page.keyboard.press('Tab');
    }
    await expect(nextDay).toBeFocused();
    // The advance right after a day's last choice may be answered busy while the turn is held by the product's confirmation of that
    // choice; nothing changed then, so Enter is pressed again, at most 10 times, 1 second apart.
    let answer = null;
    for (let tries = 0; tries < 10; tries++) {
      const advanced = page.waitForResponse((r) => r.request().method() === 'POST' && new URL(r.url()).pathname === '/ocurush/api/day/advance');
      await page.keyboard.press('Enter');
      answer = await advanced;
      if (answer.status() !== 409 || (await answer.json().catch(() => null))?.error?.code !== 'busy') break;
      await sleep(1000);
      await expect(nextDay).toBeFocused();
    }
    expect(answer.status()).toBe(200);
    days += 1;
    await expect.poll(() => latest((a) => a.game.day === days && a.game.phase !== 'dayStart') !== undefined, { timeout: 30000 }).toBe(true);

    // every open scene: the focused option is chosen with Enter (the page has rendered the day's options first)
    await expect(enabledOptions.first()).toBeVisible();
    while (await enabledOptions.count()) {
      const focused = enabledOptions.first();
      await expect(focused).toBeFocused();
      const sceneId = await focused.getAttribute('data-scene');
      if (!tabbedToB && (await page.locator(`#game button[data-scene="${sceneId}"]`).count()) >= 2) {
        await page.keyboard.press('Tab');
        await expect(page.locator(`#game button[data-scene="${sceneId}"]`).nth(1)).toBeFocused();
        tabbedToB = true;
      }
      const picked = page.locator('#game button[data-option]:focus');
      const optionId = await picked.getAttribute('data-option');
      const applied = page.waitForResponse(async (r) => {
        if (r.request().method() !== 'GET' || new URL(r.url()).pathname !== '/ocurush/api/state') return false;
        try {
          const body = await r.json();
          return body.scenes.some((s) => s.id === sceneId && s.decision.status === 'applied');
        } catch {
          return false;
        }
      });
      await page.keyboard.press('Enter');
      const answer = await (await applied).json();
      const scene = answer.scenes.find((s) => s.id === sceneId);
      expect(scene.decision.option.id).toBe(optionId);
      const section = page.locator(`[data-key="scene:${sceneId}"]`);
      await expect(section.locator('[data-key="outcome"]')).toHaveText(scene.decision.outcome);
      await expect(section.locator('[data-key="product-status"]')).toHaveText(anyProductWord);
      const ms = await page.evaluate((id) => window.__shown[`scene:${id}`] - window.__press[id], sceneId);
      timings.push(Math.round(ms));
      test.info().annotations.push({ type: 'click-to-outcome-ms', description: `${timings.length}: ${Math.round(ms)}` });
      lastScene = sceneId;
    }

    // the day's board, from the page's own answer
    await expect.poll(() => latest((a) => a.game.day === days && a.board !== null && a.game.phase !== 'scenes') !== undefined, { timeout: 30000 }).toBe(true);
    const settled = latest((a) => a.game.day === days && a.board !== null && a.game.phase !== 'scenes');
    await expect(page.locator('[data-key="board"] h2')).toHaveText(R1.board);
    await expect(page.locator('[data-key="board"] dt')).toHaveText(settled.board.figures.map((f) => f.label));
    await expect(page.locator('[data-key="board"] dd')).toHaveText(settled.board.figures.map((f) => f.text));
    if (settled.game.phase === 'seasonEnd') break;
    expect(settled.game.phase).toBe('outcome');
    expect(days).toBeLessThan(10);
  }

  // the season's result, every line, and no way to go to a next day
  await expect.poll(() => latest((a) => a.game.phase === 'seasonEnd' && a.result !== null) !== undefined, { timeout: 30000 }).toBe(true);
  const final = latest((a) => a.game.phase === 'seasonEnd' && a.result !== null);
  await expect(page.locator('[data-key="result"] h2')).toHaveText(R1.result);
  await expect(page.locator('[data-key="result"] li')).toHaveText(final.result.lines.map((l) => l.text));
  await expect(nextDay).toHaveCount(0);
  await expect(newGame).toBeFocused();

  // within 25 s the last choice reads confirmed (or repaired)
  await expect(page.locator(`[data-key="scene:${lastScene}"] [data-key="product-status"]`)).toHaveText(confirmedWord, { timeout: 25000 });
  expect(days).toBeGreaterThanOrEqual(1);
  expect(tabbedToB).toBe(true);
  expect(timings.length).toBeGreaterThanOrEqual(1);

  // Leaving the page at the season's end gives the seat up: the page's pagehide sends a keepalive DELETE /seat. The seat is the page's own token,
  // read here and never printed; a state read with it answers seated before the page goes, and none within 5 s after. The seat being free
  // is the evidence that the keepalive request, header included, was sent and honored (a request that outlives its page is not reported).
  const held = await page.evaluate(() => sessionStorage.getItem('ocurush.seat'));
  expect(typeof held).toBe('string');
  const headers = seatHeader(held);
  const seatOf = async () => (await (await request.get('/ocurush/api/state', { headers })).json())?.seat?.status;
  expect(await seatOf()).toBe('seated');
  await page.goto('about:blank');
  await expect.poll(seatOf, { timeout: 5000 }).toBe('none');
});
