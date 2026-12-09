// U-72, live: a settled day whose board the server could not make. No route can make the product fail a board, so
// the page's own answer for GET /state is fetched from the real server and its board is nulled in transit when the
// phase is outcome; the page, its files and every other answer are real. Failure messages hold counts and codes only.
import { test, expect, R1 } from './support.js';
import { clearSeat, joinSeat, seatHeader } from '../contract/stack.js';

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

// The stack is left with no seat and no place (the content gate answers 423 on a stack with a seat held).
test.afterEach(() => clearSeat());

test('a settled day with no board shows the board line, and Next day goes on to the real next day', async ({ page, request }) => {
  // The test's own seat, which the page then uses: it holds the token in its sessionStorage and so sends no join.
  clearSeat();
  const seat = await joinSeat(request);
  expect(seat.status).toBe(200);
  const headers = seatHeader(seat.token);
  await page.addInitScript((token) => sessionStorage.setItem('ocurush.seat', token), seat.token);
  const read = async () => {
    let res = await request.get('/ocurush/api/state', { headers });
    let body = await res.json();
    for (let i = 0; i < 20 && res.status() === 409 && body.error?.code === 'busy'; i++) {
      await sleep(250);
      res = await request.get('/ocurush/api/state', { headers });
      body = await res.json();
    }
    expect(res.status()).toBe(200);
    return body;
  };
  async function until(done) {
    let body = await read();
    for (let i = 0; i < 80 && !done(body); i++) {
      await sleep(250);
      body = await read();
    }
    expect(done(body)).toBe(true);
    return body;
  }

  // the test's own game, brought to the end of day 1 through the API
  expect((await request.post('/ocurush/api/game', { headers })).status()).toBe(200);
  expect((await request.post('/ocurush/api/day/advance', { headers })).status()).toBe(200);
  const day = await until((b) => b.game.phase !== 'dayStart');
  for (const scene of day.scenes.filter((s) => s.status === 'ready')) {
    const chosen = await request.post(`/ocurush/api/scenes/${encodeURIComponent(scene.id)}/choice`, { data: { option: scene.options[0].id }, headers });
    expect(chosen.status()).toBe(202);
  }
  await until((b) => b.game.phase === 'outcome');

  let nulled = 0;
  let reads = 0;
  await page.route('**/ocurush/api/state', async (route) => {
    const response = await route.fetch();
    const body = await response.json().catch(() => null);
    reads += 1;
    // an answer that is not a settled day (busy, say) passes as it came
    if (body?.game?.phase !== 'outcome') return route.fulfill({ response });
    body.board = null;
    nulled += 1;
    await route.fulfill({ response, json: body });
  });

  await page.goto('/ocurush/');
  await expect(page.locator('[data-key="line:board-missing"]')).toHaveText(R1.boardMissing);
  expect((await page.locator('body').innerText()).trim()).not.toBe('');
  await expect(page.locator('[data-key="board"]')).toHaveCount(0);
  const nextDay = page.locator('#game button[data-key="next-day"]');
  await expect(nextDay).toHaveText(R1.nextDay);
  expect(nulled).toBeGreaterThanOrEqual(1);

  // while the board stays null the page reads again every 5 s
  await expect.poll(() => reads, { timeout: 9000 }).toBeGreaterThanOrEqual(2);

  // Enter on the focused Next day shows the next day from the real server
  await nextDay.focus();
  await page.keyboard.press('Enter');
  await expect(page.locator('[data-key="day"]')).toHaveText('Tuesday, December 15');
  await expect(page.locator('[data-key="line:board-missing"]')).toHaveCount(0);
  await expect(page.locator('#game button[data-option]').first()).toBeFocused();
  await expect(page.locator('[data-key^="scene:"]').first()).toBeVisible();
});
