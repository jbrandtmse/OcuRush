// DW-15: the page on a tablet viewport (Chromium emulating 820 by 1180 with touch): a new game, the first day played
// option by option to its board, all by touch, and the page never scrolls sideways at any step.
import { test, expect, R1 } from './support.js';
import { clearSeat } from '../contract/stack.js';

// The stack is left with no seat and no place (the content gate answers 423 on a stack with a seat held).
test.afterEach(() => clearSeat());

test('a day is played by touch and the page never scrolls sideways', async ({ page }) => {
  // The test's own start: nobody is seated, so the page's own join takes the seat and opens a game at day 0.
  clearSeat();

  const sideways = () => page.evaluate(() => Math.max(document.documentElement.scrollWidth, document.body.scrollWidth) - document.documentElement.clientWidth);
  const step = async () => expect(await sideways()).toBeLessThanOrEqual(0);

  await page.goto('/ocurush/');
  const nextDay = page.locator('#game button[data-key="next-day"]');
  await expect(nextDay).toBeVisible();
  await step();

  const started = page.waitForResponse((r) => r.request().method() === 'POST' && new URL(r.url()).pathname === '/ocurush/api/game');
  await page.locator('#new-game').tap();
  expect((await started).status()).toBe(200);
  await expect(page.locator('[data-key="line:day-zero"]')).toBeVisible();
  await step();

  const advanced = page.waitForResponse((r) => r.request().method() === 'POST' && new URL(r.url()).pathname === '/ocurush/api/day/advance');
  await nextDay.tap();
  expect((await advanced).status()).toBe(200);
  const firstOption = page.locator('#game button[data-option]').first();
  await expect(firstOption).toBeVisible({ timeout: 30000 });
  await step();

  // The "What is real here" panel of the first scene, open at this width and left open for the rest of the day: the page never scrolls sideways, and
  // the calls' tables fit the panel, so none has to scroll inside itself.
  const toggle = page.locator('#game button[data-key="real-toggle"]').first();
  await toggle.tap();
  await expect(toggle).toHaveAttribute('aria-expanded', 'true');
  await expect(page.locator('#game [data-key="real-panel"]').first()).toBeVisible();
  await expect(page.locator('#game [data-key="real-panel"] td[data-key="path"]').first()).toBeVisible();
  await step();
  const inside = await page.evaluate(() => Array.from(document.querySelectorAll('#game [data-key="real-panel"] [data-key="scroll"]')).map((el) => el.scrollWidth - el.clientWidth));
  expect(inside.length, 'the panel holds the calls tables').toBeGreaterThan(0);
  expect(Math.max(...inside), 'no table scrolls inside itself at this width').toBeLessThanOrEqual(0);

  const sceneId = await firstOption.getAttribute('data-scene');
  await firstOption.tap();
  const section = page.locator(`[data-key="scene:${sceneId}"]`);
  await expect(section.locator('[data-key="outcome"]')).toBeVisible({ timeout: 30000 });
  await expect(section.locator('[data-key="chosen"]')).toContainText(R1.chosen);
  await expect(section.locator('[data-key="product-status"]')).toBeVisible();
  await step();

  // the rest of the day by touch, to the day's board
  const enabled = page.locator('#game button[data-option]:not([aria-disabled="true"])');
  while (await enabled.count()) {
    const next = enabled.first();
    const id = await next.getAttribute('data-scene');
    await next.tap();
    await expect(page.locator(`[data-key="scene:${id}"] [data-key="outcome"]`)).toBeVisible({ timeout: 30000 });
    await step();
  }
  await expect(page.locator('[data-key="board"] dd').first()).toBeVisible({ timeout: 30000 });
  await expect(nextDay).toBeVisible();
  await step();
});
