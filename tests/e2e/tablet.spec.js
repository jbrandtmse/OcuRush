// DW-15: the page on a tablet viewport (Chromium emulating 820 by 1180 with touch): a new game, the first day, one
// option and its outcome, all by touch, and the page never scrolls sideways at any step.
import { test, expect, R1 } from './support.js';

test('a day is played by touch and the page never scrolls sideways', async ({ page, request }) => {
  // The test's own start: a game at day 0.
  expect((await request.post('/ocurush/api/game')).status()).toBe(200);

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

  const sceneId = await firstOption.getAttribute('data-scene');
  await firstOption.tap();
  const section = page.locator(`[data-key="scene:${sceneId}"]`);
  await expect(section.locator('[data-key="outcome"]')).toBeVisible({ timeout: 30000 });
  await expect(section.locator('[data-key="chosen"]')).toContainText(R1.chosen);
  await expect(section.locator('[data-key="product-status"]')).toBeVisible();
  await step();
});
