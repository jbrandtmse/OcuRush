// The page's seat, from fixtures (no live game): the seat line, the queue, the heartbeat and the pagehide leave, rendered on a paused clock. The
// page files come from the stack; the six routes are answered by serveFixtures. The live seat is e2e/seat.spec.js. Failure messages hold counts and codes only.
import { test, expect, fixture, R1, TEASER, TEST_SEAT_TOKEN, emulateVisibility, setVisibility, recordFetchInit, hold, sleep, open, status, newGameButton, nextDay, enabledOptions, options, game, bodyText } from './support.js';

// The seat, the queue and the heartbeat, from fixtures on a paused clock (the clock is installed and paused before the page
// loads, so a timer fires only when runFor moves it). Each test answers the six routes itself and calls no live game.
test.describe('the page shows the seat and keeps it', () => {
  const settle = () => sleep(300);
  const token = (page) => page.evaluate(() => sessionStorage.getItem('ocurush.seat'));
  const seatLine = (page) => page.locator('#seat [data-key="seat:line"]');
  // The waiting line shows only once a queued answer is rendered, which is when the queued page arms its next read (the seat line
  // already shows while the page joins).
  const queueWait = (page) => page.locator('#seat [data-key="seat:wait"]');
  const seatButtons = (page) => page.locator('#seat button');
  const joinAnswer = (name) => ({ status: 200, body: { token: TEST_SEAT_TOKEN, ...fixture(name) } });
  const isStateRead = (r) => r.request().method() === 'GET' && new URL(r.url()).pathname === '/ocurush/api/state';
  // Lets a held state answer go and waits until the page has received it and had time to act on it.
  async function release(page, gate) {
    const received = page.waitForResponse(isStateRead);
    gate.release();
    await received;
    await settle();
  }

  // Opens the page on a paused clock and waits for <rendered>; hidden-capable when <visibility> is set.
  async function openClock(page, plan, rendered, visibility = false) {
    if (visibility) await emulateVisibility(page);
    await page.clock.install({ time: 1000000 });
    await page.clock.pauseAt(1001000);
    const serve = await open(page, plan);
    await expect(rendered).toBeVisible();
    return serve;
  }
  const scenesShown = (page) => enabledOptions(page).first();

  test('a seated quiet page sends no read at 29.9 s, a heartbeat at 30 s with its token, and the next one 30 s later', async ({ page }) => {
    const serve = await openClock(page, { state: ['state-scenes'] }, scenesShown(page));
    expect(serve.count('state')).toBe(1);
    await page.clock.runFor(29900);
    await settle();
    expect(serve.count('state')).toBe(1);
    await page.clock.runFor(100);
    await expect.poll(() => serve.count('state')).toBe(2);
    expect(serve.log.filter((e) => e.route === 'state')[1].headers['x-ocurush-seat']).toBe(TEST_SEAT_TOKEN);
    await page.clock.runFor(29900);
    await settle();
    expect(serve.count('state')).toBe(2);
    await page.clock.runFor(100);
    await expect.poll(() => serve.count('state')).toBe(3);
    expect(serve.unplanned).toEqual([]);
  });

  test('a hidden seated tab sends no request for five minutes, and one read at once when it is visible', async ({ page }) => {
    const serve = await openClock(page, { state: ['state-scenes'] }, scenesShown(page), true);
    await setVisibility(page, 'hidden');
    const before = serve.log.length;
    await page.clock.runFor(300000);
    await settle();
    expect(serve.log.length).toBe(before);
    await setVisibility(page, 'visible');
    await expect.poll(() => serve.count('state')).toBe(2);
    await settle();
    expect(serve.count('state')).toBe(2);
  });

  test('a hidden seated tab with a choice pending stops its 250 ms polls, and reads at once when it is visible', async ({ page }) => {
    const serve = await openClock(page, { state: ['state-pending'] }, page.locator('[data-key="pending"]'), true);
    await page.clock.runFor(250);
    await expect.poll(() => serve.count('state')).toBe(2);
    await setVisibility(page, 'hidden');
    await settle();
    const before = serve.log.length;
    await page.clock.runFor(300000);
    await settle();
    expect(serve.log.length).toBe(before);
    await setVisibility(page, 'visible');
    await expect.poll(() => serve.count('state')).toBe(before - serve.count('seat') + 1);
    await settle();
    expect(serve.count('state')).toBe(before - serve.count('seat') + 1);
    expect(serve.unplanned).toEqual([]);
  });

  test('a read on its way when the tab is hidden does not start the next one', async ({ page }) => {
    const gate = hold();
    const serve = await openClock(page, { state: ['state-pending', { file: 'state-pending', until: gate.until }] }, page.locator('[data-key="pending"]'), true);
    await page.clock.runFor(250);
    await expect.poll(() => serve.log.length).toBe(3);
    await setVisibility(page, 'hidden');
    await release(page, gate);
    await page.clock.runFor(300000);
    await settle();
    expect(serve.log.length).toBe(3);
    await setVisibility(page, 'visible');
    await expect.poll(() => serve.log.length).toBe(4);
  });

  test('a queued page reads every 5 s, also while its tab is hidden', async ({ page }) => {
    const serve = await openClock(page, { state: ['state-queue'] }, queueWait(page), true);
    await page.clock.runFor(4900);
    await settle();
    expect(serve.count('state')).toBe(1);
    await page.clock.runFor(100);
    await expect.poll(() => serve.count('state')).toBe(2);
    await setVisibility(page, 'hidden');
    await page.clock.runFor(4900);
    await settle();
    expect(serve.count('state')).toBe(2);
    await page.clock.runFor(100);
    await expect.poll(() => serve.count('state')).toBe(3);
  });

  test('a queued tab that is hidden when a read seats it gets the cue in its title, and the title is back when the tab is visible', async ({ page }) => {
    const serve = await openClock(page, { state: ['state-queue', 'state-scenes'] }, queueWait(page), true);
    await expect(page).toHaveTitle('OcuRush');
    await setVisibility(page, 'hidden');
    await page.clock.runFor(5000);
    await expect.poll(() => serve.count('state')).toBe(2);
    await expect(page).toHaveTitle(R1.seatedTitle);
    await setVisibility(page, 'visible');
    await expect(page).toHaveTitle('OcuRush');
    await expect(scenesShown(page)).toBeVisible();
  });

  test('a queued tab that is visible when a read seats it keeps its title', async ({ page }) => {
    const serve = await openClock(page, { state: ['state-queue', 'state-scenes'] }, queueWait(page), true);
    await page.clock.runFor(5000);
    await expect.poll(() => serve.count('state')).toBe(2);
    await expect(scenesShown(page)).toBeVisible();
    await expect(page).toHaveTitle('OcuRush');
  });

  test('a tab opened hidden that is seated by its join gets the cue in its title, and the title is back when the tab is visible', async ({ page }) => {
    await emulateVisibility(page);
    await page.addInitScript(() => {
      window.__ocrVisibility = 'hidden';
    });
    await open(page, { state: ['state-scenes'] });
    await expect(page).toHaveTitle(R1.seatedTitle);
    await setVisibility(page, 'visible');
    await expect(page).toHaveTitle('OcuRush');
    await expect(scenesShown(page)).toBeVisible();
  });

  test('the queued view: the place as the server sent it, the waiting line, Leave the queue, no game and no New game', async ({ page }) => {
    for (const position of [3, 17]) {
      const state = fixture('state-queue');
      state.seat.position = position;
      const serve = await open(page, { seat: [joinAnswer('seat-queued')], state: [{ body: state }] });
      await expect(seatLine(page)).toHaveText(`${R1.queued} ${position}`);
      await expect(page.locator('#seat [data-key="seat:wait"]')).toHaveText(R1.queueWait);
      await expect(seatButtons(page)).toHaveText([R1.leaveQueue]);
      await expect(game(page)).toBeEmpty();
      await expect(newGameButton(page)).toBeHidden();
      await expect(status(page)).toHaveText('');
      await page.keyboard.press('Tab');
      await expect(page.locator('#seat button')).toBeFocused();
      expect(serve.count('seat')).toBe(1);
      await serve.dispose();
      await page.evaluate(() => sessionStorage.clear());
    }
  });

  test('the idle notice shows while the seat carries it, and the page reads again half a second after the seat is due to pass', async ({ page }) => {
    const noticed = fixture('state-scenes');
    noticed.seat.idleNotice = { passesIn: 20 };
    const serve = await openClock(page, { state: [{ body: noticed }, 'state-scenes'] }, scenesShown(page));
    await expect(status(page)).toHaveText(R1.idleNotice);
    expect(serve.count('state')).toBe(1);
    await page.clock.runFor(20400);
    await settle();
    expect(serve.count('state')).toBe(1);
    await page.clock.runFor(100);
    await expect.poll(() => serve.count('state')).toBe(2);
    await expect(status(page)).toHaveText('');
    expect(serve.unplanned).toEqual([]);
  });

  test('a seat with no notice shows no notice words', async ({ page }) => {
    await open(page, { state: ['state-scenes'] });
    await expect(seatLine(page)).toHaveText(R1.seated);
    await expect(status(page)).not.toHaveText(R1.idleNotice);
  });

  test('the queued view shows the teaser link only when the answer has one: a new tab, no embed, its note after it', async ({ page }) => {
    const withTeaser = fixture('state-queue');
    withTeaser.teaser = 'https://www.youtube.com/watch?v=Ejkxns9Mv6c';
    await open(page, { seat: [joinAnswer('seat-queued')], state: [{ body: withTeaser }] });
    await expect(queueWait(page)).toBeVisible();
    const link = page.locator('#seat [data-key="seat:teaser-link"]');
    await expect(link).toHaveText(TEASER.link);
    await expect(link).toHaveAttribute('href', 'https://www.youtube.com/watch?v=Ejkxns9Mv6c');
    await expect(link).toHaveAttribute('target', '_blank');
    await expect(link).toHaveAttribute('rel', 'noopener noreferrer');
    await expect(page.locator('#seat [data-key="seat:teaser-note"]')).toHaveText(TEASER.note);
    await expect(page.locator('#seat iframe, #seat video, #seat embed, #seat object')).toHaveCount(0);
  });

  test('the queued view shows no teaser when the answer has none', async ({ page }) => {
    await open(page, { seat: [joinAnswer('seat-queued')], state: ['state-queue'] });
    await expect(queueWait(page)).toBeVisible();
    await expect(page.locator('#seat [data-key="seat:teaser-link"]')).toHaveCount(0);
    await expect(page.locator('#seat [data-key="seat:teaser-note"]')).toHaveCount(0);
  });

  test('the seated line and Give up the seat show with New game and the game', async ({ page }) => {
    await open(page, { state: ['state-scenes'] });
    await expect(seatLine(page)).toHaveText(R1.seated);
    await expect(seatButtons(page)).toHaveText([R1.giveUp]);
    await expect(newGameButton(page)).toBeVisible();
    await expect(enabledOptions(page)).toHaveCount(5);
  });

  test('a join on its way shows the joining line and no control, and nothing is read before its answer', async ({ page }) => {
    const gate = hold();
    const serve = await open(page, { seat: [{ ...joinAnswer('seat-seated'), until: gate.until }], state: ['state-scenes'] });
    await expect(seatLine(page)).toHaveText(R1.joining);
    await expect.poll(() => serve.count('seat')).toBe(1);
    await expect(seatButtons(page)).toHaveCount(0);
    await expect(newGameButton(page)).toBeHidden();
    await expect(game(page)).toBeEmpty();
    expect(serve.count('state')).toBe(0);
    gate.release();
    await expect(seatLine(page)).toHaveText(R1.seated);
    await expect(enabledOptions(page)).toHaveCount(5);
  });

  test('Give up sends DELETE /seat with the header, then shows the gave-up line and Join; Join asks again, shows no game until its read answers, and reads', async ({ page }) => {
    const gate = hold();
    const serve = await openClock(page, { state: ['state-scenes', { file: 'state-day0', until: gate.until }] }, scenesShown(page));
    expect(await token(page)).toBe(TEST_SEAT_TOKEN);
    await page.getByRole('button', { name: R1.giveUp }).click();
    await expect(seatLine(page)).toHaveText(R1.gaveUp);
    await expect(seatButtons(page)).toHaveText([R1.join]);
    expect(serve.count('leave')).toBe(1);
    const sent = serve.log.find((e) => e.route === 'leave');
    expect(sent.headers['x-ocurush-seat']).toBe(TEST_SEAT_TOKEN);
    expect(await token(page)).toBeNull();
    await expect(newGameButton(page)).toBeHidden();
    await expect(game(page)).toBeEmpty();
    await expect(seatButtons(page).first()).toBeFocused();
    await page.clock.runFor(60000);
    await settle();
    expect(serve.count('state')).toBe(1);
    await page.getByRole('button', { name: R1.join }).click();
    await expect(seatLine(page)).toHaveText(R1.seated);
    await expect.poll(() => serve.count('state')).toBe(2);
    // the read after the join is held: the game given up is not shown again meanwhile
    await expect(options(page)).toHaveCount(0);
    await expect(game(page)).toBeEmpty();
    await release(page, gate);
    expect(serve.count('seat')).toBe(2);
    expect(await token(page)).toBe(TEST_SEAT_TOKEN);
    await expect(newGameButton(page)).toBeVisible();
    await expect(page.locator('[data-key="line:day-zero"]')).toHaveText(R1.dayZero);
    await expect(nextDay(page)).toBeFocused();
  });

  test('Leave the queue sends DELETE /seat, shows the left-queue line and Join, and reads nothing more', async ({ page }) => {
    const serve = await openClock(page, { state: ['state-queue'] }, queueWait(page));
    await page.getByRole('button', { name: R1.leaveQueue }).click();
    await expect(seatLine(page)).toHaveText(R1.leftQueue);
    await expect(seatButtons(page)).toHaveText([R1.join]);
    expect(serve.count('leave')).toBe(1);
    expect(await token(page)).toBeNull();
    await expect(page.locator('#seat [data-key="seat:wait"]')).toHaveCount(0);
    await page.clock.runFor(60000);
    await settle();
    expect(serve.count('state')).toBe(1);
  });

  test('a seat that ended shows its line and Join, and neither joins nor reads again', async ({ page }) => {
    const serve = await openClock(page, { state: ['state-scenes', 'state-none'] }, scenesShown(page));
    await page.clock.runFor(30000);
    await expect(seatLine(page)).toHaveText(R1.seatEnded);
    await expect(seatButtons(page)).toHaveText([R1.join]);
    await expect(newGameButton(page)).toBeHidden();
    await expect(game(page)).toBeEmpty();
    await page.clock.runFor(120000);
    await settle();
    expect(serve.count('state')).toBe(2);
    expect(serve.count('seat')).toBe(1);
  });

  test('a seat that ended on the season result keeps the result, shows its line and Join, and neither joins nor reads again', async ({ page }) => {
    const serve = await openClock(page, { state: ['state-season-end', 'state-none'] }, page.locator('[data-key="result"]'));
    await page.clock.runFor(30000);
    await expect(seatLine(page)).toHaveText(R1.seatEnded);
    await expect(page.locator('[data-key="result"]')).toBeVisible();
    await expect(seatButtons(page)).toHaveText([R1.join]);
    await expect(newGameButton(page)).toBeHidden();
    await page.clock.runFor(120000);
    await settle();
    expect(serve.count('state')).toBe(2);
    expect(serve.count('seat')).toBe(1);
    expect(serve.count('leave')).toBe(0);
    expect(serve.unplanned).toEqual([]);
  });

  test('a place that ended shows its line and Join, takes focus to Join, and neither joins nor reads again', async ({ page }) => {
    const serve = await openClock(page, { state: ['state-queue', 'state-none'] }, queueWait(page));
    await page.clock.runFor(5000);
    await expect(seatLine(page)).toHaveText(R1.placeEnded);
    await expect(seatButtons(page)).toHaveText([R1.join]);
    await expect(seatButtons(page).first()).toBeFocused();
    await page.clock.runFor(120000);
    await settle();
    expect(serve.count('state')).toBe(2);
    expect(serve.count('seat')).toBe(1);
  });

  test('a token the server no longer knows joins once at load, then reads', async ({ page }) => {
    const stale = `stale-${TEST_SEAT_TOKEN.slice(6)}`;
    await page.addInitScript((value) => sessionStorage.setItem('ocurush.seat', value), stale);
    const serve = await open(page, { state: ['state-none', 'state-scenes'] });
    await expect(enabledOptions(page)).toHaveCount(5);
    expect(serve.log.map((e) => e.route)).toEqual(['state', 'seat', 'state']);
    expect(serve.log[0].headers['x-ocurush-seat']).toBe(stale);
    expect(serve.log[2].headers['x-ocurush-seat']).toBe(TEST_SEAT_TOKEN);
    await expect(newGameButton(page)).toBeVisible();
    await expect(seatLine(page)).toHaveText(R1.seated);
  });

  test('a 423 on Next day shows the server message, reads within 100 ms, and the seat line follows the read; queued, it reads again after 5 s and not before', async ({ page }) => {
    const refusal = fixture('error-not-seated');
    const serve = await openClock(page, { state: ['state-day0', 'state-queue'], advance: [{ status: 423, file: 'error-not-seated' }] }, nextDay(page));
    await nextDay(page).click();
    await expect(status(page)).toHaveText(refusal.error.message);
    expect(serve.count('advance')).toBe(1);
    await page.clock.runFor(100);
    await expect.poll(() => serve.count('state')).toBe(2);
    await expect(seatLine(page)).toHaveText(`${R1.queued} 3`);
    await expect(status(page)).toHaveText(refusal.error.message);
    await expect(game(page)).toBeEmpty();
    await expect(newGameButton(page)).toBeHidden();
    // AD-10: a queued page reads at most every 5 s, also right after the read that followed an action
    await page.clock.runFor(4800);
    await settle();
    expect(serve.count('state')).toBe(2);
    await page.clock.runFor(200);
    await expect.poll(() => serve.count('state')).toBe(3);
  });

  test('a 503 at load shows the server message and Join with no read; Join asks again', async ({ page }) => {
    const full = fixture('error-queue-full');
    const serve = await open(page, { seat: [{ status: 503, file: 'error-queue-full' }, joinAnswer('seat-seated')], state: ['state-scenes'] });
    await expect(status(page)).toHaveText(full.error.message);
    await expect(seatButtons(page)).toHaveText([R1.join]);
    await expect(newGameButton(page)).toBeHidden();
    await sleep(900);
    expect(serve.count('state')).toBe(0);
    await page.getByRole('button', { name: R1.join }).click();
    await expect(enabledOptions(page)).toHaveCount(5);
    expect(serve.count('seat')).toBe(2);
    expect(serve.count('state')).toBe(1);
    await expect(status(page)).toHaveText('');
    await expect(seatLine(page)).toHaveText(R1.seated);
  });

  test('a join that cannot reach the game shows the action line and Join, and reads nothing', async ({ page }) => {
    const serve = await open(page, { seat: ['network'], state: ['state-scenes'] });
    await expect(status(page)).toHaveText(R1.networkAction);
    await expect(seatButtons(page)).toHaveText([R1.join]);
    await sleep(900);
    expect(serve.count('state')).toBe(0);
  });

  // A proxy's 429 is not JSON: the page reads it as no message and shows its own words, and a press later is a new request.
  const refused = { status: 429, raw: '<html><body>429 Too Many Requests</body></html>', contentType: 'text/html' };

  test('a join the proxy refuses with a 429 that is not JSON shows the action line and Join, and the next press seats the visitor', async ({ page }) => {
    const serve = await open(page, { seat: [refused, joinAnswer('seat-seated')], state: ['state-scenes'] });
    await expect(status(page)).toHaveText(R1.networkAction);
    await expect(seatButtons(page)).toHaveText([R1.join]);
    await expect(newGameButton(page)).toBeHidden();
    await sleep(900);
    expect(serve.count('state')).toBe(0);
    await page.getByRole('button', { name: R1.join }).click();
    await expect(seatLine(page)).toHaveText(R1.seated);
    await expect(enabledOptions(page)).toHaveCount(5);
    await expect(status(page)).toHaveText('');
    expect(serve.count('seat')).toBe(2);
    expect(await token(page)).toBe(TEST_SEAT_TOKEN);
  });

  test('a leave the proxy refuses with a 429 that is not JSON keeps the seat and shows the action line, and the next press gives the seat up', async ({ page }) => {
    const serve = await open(page, { state: ['state-scenes'], leave: [refused, { status: 200, body: { seat: { status: 'none', position: null } } }] });
    await expect(enabledOptions(page)).toHaveCount(5);
    await page.getByRole('button', { name: R1.giveUp }).click();
    await expect(status(page)).toHaveText(R1.networkAction);
    await expect(seatLine(page)).toHaveText(R1.seated);
    await expect(seatButtons(page)).toHaveText([R1.giveUp]);
    expect(await token(page)).toBe(TEST_SEAT_TOKEN);
    await page.getByRole('button', { name: R1.giveUp }).click();
    await expect(seatLine(page)).toHaveText(R1.gaveUp);
    await expect(seatButtons(page)).toHaveText([R1.join]);
    expect(serve.count('leave')).toBe(2);
    expect(await token(page)).toBeNull();
  });

  test('a leave that fails keeps the token and the seat and shows the message (network, then 500)', async ({ page }) => {
    const down = { status: 500, body: { error: { code: 'server-error', message: 'The server could not answer.' } } };
    const serve = await open(page, { state: ['state-scenes'], leave: ['network', down] });
    await expect(enabledOptions(page)).toHaveCount(5);
    await page.getByRole('button', { name: R1.giveUp }).click();
    await expect(status(page)).toHaveText(R1.networkAction);
    expect(await token(page)).toBe(TEST_SEAT_TOKEN);
    await expect(seatLine(page)).toHaveText(R1.seated);
    await expect(seatButtons(page)).toHaveText([R1.giveUp]);
    await expect(newGameButton(page)).toBeVisible();
    await page.getByRole('button', { name: R1.giveUp }).click();
    await expect(status(page)).toHaveText(down.body.error.message);
    expect(serve.count('leave')).toBe(2);
    expect(await token(page)).toBe(TEST_SEAT_TOKEN);
    await expect(seatLine(page)).toHaveText(R1.seated);
    await expect(enabledOptions(page)).toHaveCount(5);
  });

  test('a read on its way when Give up is pressed does not bring the seat back, and none follows', async ({ page }) => {
    const gate = hold();
    const serve = await openClock(page, { state: ['state-scenes', { file: 'state-scenes', until: gate.until }] }, scenesShown(page));
    await page.clock.runFor(30000);
    await expect.poll(() => serve.count('state')).toBe(2);
    await page.getByRole('button', { name: R1.giveUp }).click();
    await expect(seatLine(page)).toHaveText(R1.gaveUp);
    await release(page, gate);
    await page.clock.runFor(60000);
    await settle();
    await expect(seatLine(page)).toHaveText(R1.gaveUp);
    await expect(seatButtons(page)).toHaveText([R1.join]);
    await expect(game(page)).toBeEmpty();
    await expect(newGameButton(page)).toBeHidden();
    expect(serve.count('state')).toBe(2);
  });

  test('a read on its way when Join is pressed is dropped, and one read follows it', async ({ page }) => {
    const gate = hold();
    const serve = await openClock(page, { state: ['state-scenes', { file: 'state-queue', until: gate.until }, 'state-scenes'] }, scenesShown(page));
    await page.clock.runFor(30000);
    await expect.poll(() => serve.count('state')).toBe(2);
    await page.getByRole('button', { name: R1.giveUp }).click();
    await expect(seatLine(page)).toHaveText(R1.gaveUp);
    await page.getByRole('button', { name: R1.join }).click();
    await expect(seatLine(page)).toHaveText(R1.seated);
    await release(page, gate);
    await expect(seatLine(page)).toHaveText(R1.seated);
    await page.clock.runFor(10);
    await expect.poll(() => serve.count('state')).toBe(3);
    await expect(enabledOptions(page)).toHaveCount(5);
  });

  test('a queued place that is not a number is shown with no place', async ({ page }) => {
    for (const position of [null, '3']) {
      const state = fixture('state-queue');
      state.seat.position = position;
      const serve = await open(page, { seat: [joinAnswer('seat-queued')], state: [{ body: state }] });
      await expect(seatLine(page)).toHaveText(R1.queued);
      await expect(seatButtons(page)).toHaveText([R1.leaveQueue]);
      expect(serve.count('state')).toBe(1);
      await serve.dispose();
      await page.evaluate(() => sessionStorage.clear());
    }
  });

  test('a Join the server refuses again shows its new message and Join, and reads nothing', async ({ page }) => {
    const again = { status: 503, body: { error: { code: 'queue-full', message: 'A second refusal, in the server words.' } } };
    const serve = await open(page, { seat: [{ status: 503, file: 'error-queue-full' }, again, joinAnswer('seat-seated')], state: ['state-scenes'] });
    await expect(status(page)).toHaveText(fixture('error-queue-full').error.message);
    await page.getByRole('button', { name: R1.join }).click();
    await expect(status(page)).toHaveText(again.body.error.message);
    await expect(seatButtons(page)).toHaveText([R1.join]);
    await expect(newGameButton(page)).toBeHidden();
    await sleep(900);
    expect(serve.count('seat')).toBe(2);
    expect(serve.count('state')).toBe(0);
    await page.getByRole('button', { name: R1.join }).click();
    await expect(seatLine(page)).toHaveText(R1.seated);
    await expect(status(page)).toHaveText('');
  });

  test('the 423 message stays through the read that follows and goes with the next action', async ({ page }) => {
    const refusal = fixture('error-not-seated');
    const done = { status: 200, body: { run: 4, game: fixture('state-raising').game, events: [] } };
    const serve = await open(page, { state: ['state-day0'], advance: [{ status: 423, file: 'error-not-seated' }, done] });
    await nextDay(page).click();
    await expect(status(page)).toHaveText(refusal.error.message);
    await expect.poll(() => serve.count('state')).toBe(2);
    await settle();
    await expect(status(page)).toHaveText(refusal.error.message);
    await expect(seatLine(page)).toHaveText(R1.seated);
    await nextDay(page).click();
    await expect.poll(() => serve.count('advance')).toBe(2);
    await expect(status(page)).toHaveText('');
  });

  test('the 423 message goes when the queued player leaves the queue', async ({ page }) => {
    const refusal = fixture('error-not-seated');
    const serve = await open(page, { state: ['state-day0', 'state-queue'], advance: [{ status: 423, file: 'error-not-seated' }] });
    await nextDay(page).click();
    await expect(seatLine(page)).toHaveText(`${R1.queued} 3`);
    await expect(status(page)).toHaveText(refusal.error.message);
    await page.getByRole('button', { name: R1.leaveQueue }).click();
    await expect(seatLine(page)).toHaveText(R1.leftQueue);
    await expect(status(page)).toHaveText('');
    expect(serve.count('leave')).toBe(1);
  });

  test('Give up is aria-disabled while its request is on its way, and a second press sends nothing', async ({ page }) => {
    const gate = hold();
    const serve = await open(page, {
      state: ['state-scenes'],
      leave: [{ status: 200, body: { seat: { status: 'none', position: null } }, until: gate.until }],
    });
    await expect(enabledOptions(page)).toHaveCount(5);
    const button = page.locator('#seat button[data-key="give-up"]');
    await button.click();
    await expect(button).toHaveAttribute('aria-disabled', 'true');
    await button.dispatchEvent('click');
    await settle();
    expect(serve.count('leave')).toBe(1);
    gate.release();
    await expect(seatLine(page)).toHaveText(R1.gaveUp);
    expect(serve.count('leave')).toBe(1);
  });

  // The words the page writes for a seat that ended or was given up hold no digit (the queued place is the server's number).
  const endings = [
    ['gave up the seat', { state: ['state-scenes'] }, R1.giveUp, R1.gaveUp],
    ['left the queue', { state: ['state-queue'] }, R1.leaveQueue, R1.leftQueue],
  ];
  for (const [name, plan, press, line] of endings) {
    test(`no digit appears after the player ${name}`, async ({ page }) => {
      await open(page, plan);
      await page.getByRole('button', { name: press }).click();
      await expect(seatLine(page)).toHaveText(line);
      expect(/[0-9]/.test(await bodyText(page))).toBe(false);
    });
  }

  test('no digit appears after a queued place ended', async ({ page }) => {
    await openClock(page, { state: ['state-queue', 'state-none'] }, queueWait(page));
    await page.clock.runFor(5000);
    await expect(seatLine(page)).toHaveText(R1.placeEnded);
    expect(/[0-9]/.test(await bodyText(page))).toBe(false);
  });

  // The answer of DELETE /seat that holds: the token is forgotten when the request is sent, not when it is answered.
  const heldLeave = (gate) => ({ status: 200, body: { seat: { status: 'none', position: null } }, until: gate.until });

  test('pagehide at the season end sends one keepalive DELETE /seat with the header, and forgets the token before any answer', async ({ page }) => {
    const fetched = await recordFetchInit(page);
    const gate = hold();
    const serve = await open(page, { state: ['state-season-end'], leave: [heldLeave(gate)] });
    await expect(page.locator('[data-key="result"]')).toBeVisible();
    expect(await token(page)).toBe(TEST_SEAT_TOKEN);
    await page.evaluate(() => window.dispatchEvent(new Event('pagehide')));
    await expect.poll(() => serve.count('leave')).toBe(1);
    expect(serve.log.find((e) => e.route === 'leave').headers['x-ocurush-seat']).toBe(TEST_SEAT_TOKEN);
    expect((await fetched()).filter((f) => f.method === 'DELETE')).toEqual([{ method: 'DELETE', path: '/ocurush/api/seat', keepalive: true }]);
    // the answer is still held: the token is gone before it
    expect(await token(page)).toBeNull();
    gate.release();
  });

  test('a reload at the season end asks for a new seat: its first API request is POST /seat with no seat header', async ({ page }) => {
    const gate = hold();
    const serve = await open(page, { state: ['state-season-end'], leave: [heldLeave(gate)] });
    await expect(page.locator('[data-key="result"]')).toBeVisible();
    expect(await token(page)).toBe(TEST_SEAT_TOKEN);
    const before = serve.log.length;
    await page.reload();
    await expect(seatLine(page)).toHaveText(R1.seated);
    const after = serve.log.slice(before);
    // the reload's own keepalive DELETE is not a request of the reloaded page
    const requests = after.filter((e) => e.route !== 'leave');
    expect(requests[0].route).toBe('seat');
    expect(requests[0].headers['x-ocurush-seat']).toBeUndefined();
    test.info().annotations.push({ type: 'reload-keepalive-delete-routed', description: String(after.length - requests.length) });
    gate.release();
  });

  test('pagehide in any other phase sends nothing', async ({ page }) => {
    const fetched = await recordFetchInit(page);
    // each page is ready once its state answer is rendered: the seat line already shows while the page joins
    const ready = [
      ['state-scenes', (p) => enabledOptions(p).first()],
      ['state-day0', (p) => p.locator('[data-key="line:day-zero"]')],
      ['state-outcome', (p) => p.locator('[data-key="board"]')],
      ['state-queue', (p) => queueWait(p)],
    ];
    for (const [name, rendered] of ready) {
      const serve = await open(page, { state: [name] });
      await expect(rendered(page)).toBeVisible();
      await page.evaluate(() => window.dispatchEvent(new Event('pagehide')));
      await settle();
      expect(serve.count('leave')).toBe(0);
      expect((await fetched()).filter((f) => f.method === 'DELETE')).toEqual([]);
      await serve.dispose();
    }
  });
});
