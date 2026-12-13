// The page's seat, live: two browser contexts over real HTTP as the unauthenticated web user (AD-10). The first player gives up and the
// queued one is admitted to a fresh game; a 423 and a 503 show the server's words. Each test clears the stack's seat before and after.
// Failure messages hold counts and codes only: a seat token is read with page.evaluate and never printed.
import { test, expect, fixture, R1, openOnScene, sleep, enabledOptions, advanceUntilNotBusy } from './support.js';
import { clearSeat, joinSeat, seatHeader, runNumber } from '../contract/stack.js';

// The stack is left with no seat and no place (the content gate answers 423 on a stack with a seat held).
test.afterEach(() => clearSeat());

const heldToken = (page) => page.evaluate(() => sessionStorage.getItem('ocurush.seat'));

test('Give up hands the seat to the queued visitor, who is admitted to a fresh game at day 0', async ({ page, browser, baseURL }) => {
  clearSeat();
  const other = await browser.newContext({ baseURL });
  try {
    const a = page;
    const b = await other.newPage();

    // A takes the seat, presses Next day and has an open scene.
    await openOnScene(a);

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

// The newest GET /state answer the page received, as JSON: latest() is null until one came.
function watchState(page) {
  let last = null;
  page.on('response', async (res) => {
    if (res.request().method() !== 'GET' || new URL(res.url()).pathname !== '/ocurush/api/state') return;
    try {
      const body = await res.json();
      if (body && Array.isArray(body.scenes)) last = body;
    } catch {
      // an answer without a JSON body is not recorded
    }
  });
  return { latest: () => last };
}

// The call rows of a table of a scene's panel, as the page shows them: method, path, status and milliseconds, each a string.
const callCells = (calls) => calls.flatMap((c) => [c.method, c.path, String(c.status), String(c.ms)]);

test('a handover with the panel open: the panel equals the live reply, and the next visitor gets a clean day 1 whose panel shows nothing of the old game', async ({ page, browser, baseURL }) => {
  clearSeat();
  const other = await browser.newContext({ baseURL });
  try {
    const a = page;
    const b = await other.newPage();
    const seenA = watchState(a);
    const seenB = watchState(b);
    await openOnScene(a);

    // A chooses the first option of its day and opens the panel of that scene: what the panel shows is what the live reply holds.
    const sceneId = await enabledOptions(a).first().getAttribute('data-scene');
    await enabledOptions(a).first().click();
    const section = a.locator(`#game [data-key="scene:${sceneId}"]`);
    await expect(section.locator('[data-key="outcome"]')).toBeVisible({ timeout: 30000 });
    const toggle = section.locator('button[data-key="real-toggle"]');
    await toggle.click();
    await expect(toggle).toHaveAttribute('aria-expanded', 'true');
    const panel = section.locator('[data-key="real-panel"]');
    await expect(async () => {
      const real = seenA.latest().scenes.find((s) => s.id === sceneId).real;
      await expect(panel.locator('> [data-key="issue"] [data-key="uid"] dd')).toHaveText(real.issue.uid, { timeout: 1000 });
      await expect(panel.locator('> [data-key="issue"] [data-key="status"] dd')).toHaveText(real.issue.status ?? R1.realNoStatus, { timeout: 1000 });
      await expect(panel.locator('> [data-key="rules"] li')).toHaveText(real.rules.map((r) => `${R1.realRule} ${r.text}`), { timeout: 1000 });
      await expect(panel.locator('> [data-key="calls"] tbody td')).toHaveText(callCells(real.calls), { timeout: 1000 });
      await expect(panel.locator('> [data-key="day-calls"] tbody td')).toHaveText(callCells(real.dayCalls), { timeout: 1000 });
    }).toPass({ timeout: 20000 });
    const old = seenA.latest();
    const oldReal = old.scenes.find((s) => s.id === sceneId).real;
    expect(oldReal.calls.length, 'the old game made calls for the scene the panel shows').toBeGreaterThan(0);
    const oldIds = [...old.scenes.map((s) => s.id), ...old.scenes.map((s) => s.real.issue.uid)];
    expect(oldIds.every((id) => typeof id === 'string' && id.length > 0), 'the old game has scene ids and issue uids to look for').toBe(true);

    // B is queued; A gives up with the panel open; B is seated at day 0 in a fresh game and the leaving page holds no game.
    await b.goto('/ocurush/');
    await expect(b.locator('#seat [data-key="seat:line"]')).toHaveText(`${R1.queued} 1`);
    const before = runNumber();
    await a.getByRole('button', { name: R1.giveUp }).click();
    await expect(a.locator('#seat [data-key="seat:line"]')).toHaveText(R1.gaveUp, { timeout: 40000 });
    await expect(a.locator('#game')).toBeEmpty();
    await expect(b.locator('[data-key="line:day-zero"]')).toBeVisible({ timeout: 40000 });
    expect(runNumber()).toBe(before + 1);

    // B plays on to day 1: nothing of A's game is in its reply or its page, and its own panel equals its own reply.
    await advanceUntilNotBusy(b);
    await expect(enabledOptions(b).first()).toBeVisible({ timeout: 30000 });
    const bSceneId = await enabledOptions(b).first().getAttribute('data-scene');
    const sectionB = b.locator(`#game [data-key="scene:${bSceneId}"]`);
    await sectionB.locator('button[data-key="real-toggle"]').click();
    const panelB = sectionB.locator('[data-key="real-panel"]');
    await expect(panelB).toBeVisible();
    await expect(async () => {
      const reply = seenB.latest();
      const real = reply.scenes.find((s) => s.id === bSceneId).real;
      await expect(panelB.locator('> [data-key="issue"] [data-key="uid"] dd')).toHaveText(real.issue.uid, { timeout: 1000 });
      await expect(panelB.locator('> [data-key="calls"] tbody td')).toHaveText(callCells(real.calls), { timeout: 1000 });
      await expect(panelB.locator('> [data-key="day-calls"] tbody td')).toHaveText(callCells(real.dayCalls), { timeout: 1000 });
    }).toPass({ timeout: 20000 });
    const fresh = seenB.latest();
    expect(fresh.scenes.every((s) => s.decision.status === null), 'no scene of the fresh game holds a choice').toBe(true);
    const everything = JSON.stringify(fresh) + (await b.locator('#game').innerText());
    for (const id of oldIds) expect(everything.includes(id), 'the next visitor holds a text of the old game').toBe(false);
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
  const fresh = await heldToken(page);
  expect(typeof fresh === 'string' && fresh !== old).toBe(true);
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
