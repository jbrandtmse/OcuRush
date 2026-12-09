// The page's seat, live: two browser contexts over real HTTP as the unauthenticated web user (AD-10). The first player gives up and the
// queued one is admitted to a fresh game; a 423 and a 503 show the server's words. Each test clears the stack's seat before and after.
// Failure messages hold counts and codes only: a seat token is read with page.evaluate and never printed.
import { test, expect, fixture, R1 } from './support.js';
import { clearSeat, joinSeat, seatHeader, stackExec } from '../contract/stack.js';

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

// The stack is left with no seat and no place (the content gate answers 423 on a stack with a seat held).
test.afterEach(() => clearSeat());

const heldToken = (page) => page.evaluate(() => sessionStorage.getItem('ocurush.seat'));
const runNumber = () => Number(/run:([0-9]+)/.exec(stackExec('Write "run:", ##class(OcuRush.Engine.Reset).Run(), !'))?.[1]);

test('Give up hands the seat to the queued visitor, who is admitted to a fresh game at day 0', async ({ page, browser, baseURL }) => {
  clearSeat();
  const other = await browser.newContext({ baseURL });
  try {
    const a = page;
    const b = await other.newPage();
    const nextDay = a.locator('#game button[data-key="next-day"]');

    // A takes the seat, presses Next day and has an open scene.
    await a.goto('/ocurush/');
    await expect(nextDay).toBeVisible();
    for (let tries = 0; tries < 10; tries++) {
      const advanced = a.waitForResponse((r) => r.request().method() === 'POST' && new URL(r.url()).pathname === '/ocurush/api/day/advance');
      await nextDay.click();
      const answer = await advanced;
      if (answer.status() !== 409 || (await answer.json().catch(() => null))?.error?.code !== 'busy') {
        expect(answer.status()).toBe(200);
        break;
      }
      await sleep(1000);
    }
    await expect(a.locator('#game button[data-option]:not([aria-disabled="true"])').first()).toBeVisible({ timeout: 30000 });

    // B is queued: the place, no game and no New game; the two tabs are visible, so the heartbeat rules of the page apply.
    await b.goto('/ocurush/');
    await expect(b.locator('#seat [data-key="seat:line"]')).toHaveText(`${R1.queued} 1`);
    await expect(b.locator('#seat button')).toHaveText([R1.leaveQueue]);
    await expect(b.locator('#game')).toBeEmpty();
    await expect(b.locator('#new-game')).toBeHidden();
    const visibility = [await a.evaluate(() => document.visibilityState), await b.evaluate(() => document.visibilityState)];
    test.info().annotations.push({ type: 'visibility-of-the-two-contexts', description: visibility.join(',') });
    expect(visibility).toEqual(['visible', 'visible']);

    // B's own token is refused on a mutating call, with its place.
    const tokenB = await heldToken(b);
    expect(typeof tokenB).toBe('string');
    const refused = await other.request.post('/ocurush/api/day/advance', { headers: seatHeader(tokenB) });
    expect(refused.status()).toBe(423);
    expect((await refused.json()).error.position).toBe(1);

    // A gives up; B is admitted within 7 s to a fresh game at day 0, one run higher.
    const before = runNumber();
    expect(before).toBeGreaterThanOrEqual(1);
    const gaveUpAt = Date.now();
    await a.getByRole('button', { name: R1.giveUp }).click();
    await expect(a.locator('#seat [data-key="seat:line"]')).toHaveText(R1.gaveUp);
    await expect(a.locator('#seat button')).toHaveText([R1.join]);
    await expect(a.locator('#game')).toBeEmpty();
    await expect(b.locator('[data-key="line:day-zero"]')).toBeVisible({ timeout: 7000 });
    test.info().annotations.push({ type: 'give-up-to-day-zero-ms', description: String(Date.now() - gaveUpAt) });
    await expect(b.locator('#seat [data-key="seat:line"]')).toHaveText(R1.seated);
    await expect(b.locator('#new-game')).toBeVisible();
    expect(runNumber()).toBe(before + 1);
  } finally {
    await other.close();
  }
});

test('a 423 on Next day shows the server message, then the ended seat and Join; Join seats the page again', async ({ page }) => {
  clearSeat();
  const nextDay = page.locator('#game button[data-key="next-day"]');
  await page.goto('/ocurush/');
  await expect(nextDay).toBeVisible();
  await expect(page.locator('#seat [data-key="seat:line"]')).toHaveText(R1.seated);

  // The seat ends under the page, which does not know it.
  clearSeat();
  await nextDay.click();
  await expect(page.locator('#status')).toHaveText(fixture('error-not-seated').error.message);
  await expect(page.locator('#seat [data-key="seat:line"]')).toHaveText(R1.seatEnded);
  await expect(page.locator('#seat button')).toHaveText([R1.join]);
  await expect(page.locator('#new-game')).toBeHidden();
  await expect(page.locator('#game')).toBeEmpty();

  // Join: a new token (the old one names no seat), a new game at day 0.
  const old = await heldToken(page);
  await page.getByRole('button', { name: R1.join }).click();
  await expect(page.locator('#seat [data-key="seat:line"]')).toHaveText(R1.seated);
  await expect(page.locator('#new-game')).toBeVisible();
  await expect(page.locator('[data-key="line:day-zero"]')).toBeVisible();
  await expect(page.locator('#status')).toHaveText('');
  expect(await heldToken(page)).not.toBe(old);
});

test('a full queue shows the 503 words and Join, and the page sends no state read', async ({ page, request }) => {
  clearSeat();
  expect((await joinSeat(request)).status).toBe(200);
  for (let i = 0; i < 20; i++) expect((await joinSeat(request)).status).toBe(200);
  const reads = [];
  page.on('request', (r) => {
    if (r.method() === 'GET' && new URL(r.url()).pathname === '/ocurush/api/state') reads.push(r.url());
  });
  await page.goto('/ocurush/');
  await expect(page.locator('#status')).toHaveText(fixture('error-queue-full').error.message);
  await expect(page.locator('#seat button')).toHaveText([R1.join]);
  await expect(page.locator('#new-game')).toBeHidden();
  await expect(page.locator('#game')).toBeEmpty();
  await sleep(1500);
  expect(reads.length).toBe(0);
});
