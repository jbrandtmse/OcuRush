// Every phase and edge state of the page, rendered from fixtures: no live game. The page files come from the
// stack; the six routes are answered by serveFixtures (POST /seat gives the test token unless a plan says otherwise). Failure messages hold counts and codes only.
import { test, expect, fixture, serveFixtures, R1, TEST_SEAT_TOKEN, emulateVisibility, setVisibility, recordFetchInit, hold } from './support.js';

const clone = (v) => JSON.parse(JSON.stringify(v));
const game = (page) => page.locator('#game');
const status = (page) => page.locator('#status');
const newGameButton = (page) => page.locator('#new-game');
const nextDay = (page) => page.locator('#game button[data-key="next-day"]');
const options = (page) => page.locator('#game button[data-option]');
const enabledOptions = (page) => page.locator('#game button[data-option]:not([aria-disabled="true"])');

async function open(page, plan) {
  const serve = await serveFixtures(page, plan);
  await page.goto('/ocurush/');
  return serve;
}
const bodyText = (page) => page.locator('body').innerText();
// The gaps in milliseconds between the logged state reads from index <from>.
const gaps = (serve, from) => {
  const reads = serve.log.filter((e) => e.route === 'state').slice(from);
  return reads.slice(1).map((e, i) => e.at - reads[i].at);
};
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

const withScene = (state, index, change) => {
  const s = clone(state);
  change(s.scenes[index], s);
  return s;
};
const appliedState = (productStatus) =>
  withScene(fixture('state-pending'), 0, (scene) => {
    scene.status = 'applied';
    scene.decision = {
      status: 'applied',
      productStatus,
      outcome: 'The lot is written off, and its cost is booked today.',
      option: { id: scene.options[0].id, letter: 'A' },
    };
  });

test.describe('the words of the page', () => {
  test('WORDS holds the story table byte for byte, and index.html holds the static words', async ({ page, request }) => {
    await open(page, { state: ['state-day0'] });
    const words = await page.evaluate(async () => (await import('/ocurush/js/view.js')).WORDS);
    const expected = { ...R1 };
    delete expected.noscript;
    expect(words).toEqual(expected);
    const html = await (await request.get('/ocurush/')).text();
    expect(html).toContain('<h1><span>Ocu</span><span>Rush</span></h1>');
    expect(html).toContain(`<noscript><p>${R1.noscript}</p></noscript>`);
    expect(html).toContain(`>${R1.newGame}</button>`);
    expect(html).toContain('<div id="seat" aria-live="polite"></div>');
    expect(html).toContain('<html lang="en-US">');
    expect(html).toContain('<link rel="icon" href="data:,">');
  });

  test('the loading line shows before the first answer, and then goes', async ({ page }) => {
    await open(page, { state: [{ file: 'state-day0', delayMs: 1500 }] });
    await expect(status(page)).toHaveText(R1.loading);
    await expect(page.locator('[data-key="line:day-zero"]')).toBeVisible();
    await expect(status(page)).toHaveText('');
  });
});

test.describe('the rows of the I/O matrix', () => {
  test('no game: the server message, New game focused, no control, no further read', async ({ page }) => {
    const serve = await open(page, { state: ['error-no-game'] });
    await expect(status(page)).toHaveText(fixture('error-no-game').error.message);
    await expect(newGameButton(page)).toBeFocused();
    await expect(page.locator('#game button')).toHaveCount(0);
    await expect(game(page)).toBeEmpty();
    await sleep(900);
    expect(serve.count('state')).toBe(1);
  });

  test('day 0: the day line, the day-0 line and Next day; no read follows', async ({ page }) => {
    const serve = await open(page, { state: ['state-day0'] });
    await expect(page.locator('[data-key="day"]')).toHaveText('Friday, December 11');
    await expect(page.locator('[data-key="line:day-zero"]')).toHaveText(R1.dayZero);
    await expect(nextDay(page)).toHaveText(R1.nextDay);
    await expect(options(page)).toHaveCount(0);
    await sleep(900);
    expect(serve.count('state')).toBe(1);
  });

  for (const date of ['soon', '2026-13-45']) {
    test(`a date that does not parse (${date}) leaves the day line out, and the page goes on reading`, async ({ page }) => {
      const state = fixture('state-pending');
      state.game.date = date;
      const serve = await open(page, { state: [{ body: state }] });
      await expect(page.locator('[data-key="pending"]')).toHaveText(R1.pending);
      await expect(page.locator('[data-key="day"]')).toHaveCount(0);
      serve.set('state', ['state-outcome']);
      await expect(page.locator('[data-key="board"]')).toBeVisible();
      await expect(page.locator('[data-key="day"]')).toHaveText('Tuesday, December 15');
    });
  }

  test('raising: day line, weather, overnight with a consequence, the raising line, and a read every 250 ms', async ({ page }) => {
    const state = fixture('state-raising');
    const serve = await open(page, { state: ['state-raising'] });
    await expect(page.locator('[data-key="day"]')).toHaveText('Monday, December 14');
    await expect(page.locator('[data-key="overnight-heading"]')).toHaveText(R1.overnight);
    await expect(page.locator('[data-key="consequences"] li')).toHaveText([state.overnight.consequences[0].text]);
    await expect(page.locator('[data-key="line:raising"]')).toHaveText(R1.raising);
    await expect(page.locator('[data-key="weather"]')).toHaveCount(0);
    await expect(nextDay(page)).toHaveCount(0);
    await expect(options(page)).toHaveCount(0);
    await expect(page.locator('[data-key^="scene:"]')).toHaveCount(0);
    await expect.poll(() => serve.count('state')).toBeGreaterThanOrEqual(5);
    const g = gaps(serve, 0);
    expect(Math.max(...g)).toBeLessThan(900);
    expect(Math.min(...g)).toBeGreaterThanOrEqual(200);
  });

  test('raising with nothing overnight: the empty line and the weather line', async ({ page }) => {
    const state = fixture('state-raising-empty');
    await open(page, { state: ['state-raising-empty'] });
    await expect(page.locator('[data-key="overnight-empty"]')).toHaveText(R1.overnightEmpty);
    await expect(page.locator('[data-key="weather"]')).toHaveText(`${R1.weather} ${state.weather.text}`);
  });

  test('open scenes: kind headings, the three texts and an option button each, no read follows', async ({ page }) => {
    const state = fixture('state-scenes');
    const serve = await open(page, { state: ['state-scenes'] });
    await expect(page.locator('[data-key^="scene:"] > h2')).toHaveText([R1.kindExpiry, R1.kindSupplier]);
    for (const scene of state.scenes) {
      const section = page.locator(`[data-key="scene:${scene.id}"]`);
      await expect(section.locator('p')).toHaveText([scene.text.situation, scene.text.stakes, scene.text.recommendation]);
      await expect(section.locator('legend')).toHaveText(R1.options);
      await expect(section.locator('button')).toHaveText(scene.options.map((o) => `${o.letter}. ${o.label}`));
    }
    await expect(enabledOptions(page)).toHaveCount(5);
    await expect(nextDay(page)).toHaveCount(0);
    await sleep(900);
    expect(serve.count('state')).toBe(1);
  });

  test('a scene of any other kind is headed Scene, and a humidity scene Humidity', async ({ page }) => {
    const state = withScene(fixture('state-scenes'), 0, (scene) => {
      scene.kind = 'mystery';
    });
    state.scenes[1].kind = 'humidity';
    await open(page, { state: [{ body: state }] });
    await expect(page.locator('[data-key^="scene:"] > h2')).toHaveText([R1.kindOther, R1.kindHumidity]);
  });

  test('choice sent: that scene is aria-disabled, the pending line shows, and the page reads every 250 ms until applied', async ({ page }) => {
    const scenes = fixture('state-scenes');
    const first = scenes.scenes[0];
    const answer = { run: 3, scene: first.id, decision: { status: 'pending', productStatus: 'awaiting', outcome: null, option: { id: first.options[0].id, letter: 'A' } } };
    const serve = await open(page, { state: ['state-scenes', 'state-pending'], choice: [{ status: 202, body: answer }] });
    const sceneOptions = page.locator(`[data-key="scene:${first.id}"] button`);
    await expect(sceneOptions).toHaveCount(2);
    await sceneOptions.first().focus();
    await page.keyboard.press('Enter');
    await expect(sceneOptions.first()).toHaveAttribute('aria-disabled', 'true');
    await expect(sceneOptions.last()).toHaveAttribute('aria-disabled', 'true');
    await expect(page.locator(`[data-key="scene:${first.id}"] [data-key="pending"]`)).toHaveText(R1.pending);
    await expect(page.locator(`[data-key="scene:${scenes.scenes[1].id}"] button[aria-disabled="true"]`)).toHaveCount(0);
    await expect(sceneOptions.first()).toBeFocused();
    expect(serve.log.find((e) => e.route === 'choice').body).toBe(JSON.stringify({ option: first.options[0].id }));
    await expect.poll(() => serve.count('state')).toBeGreaterThanOrEqual(6);
    const g = gaps(serve, 1);
    expect(Math.max(...g)).toBeLessThan(900);

    // applied, the warehouse still to confirm: the options go, the choice and outcome show, and the read slows to 1 s
    serve.set('state', [{ body: appliedState('awaiting') }]);
    const outcome = page.locator(`[data-key="scene:${first.id}"] [data-key="outcome"]`);
    await expect(outcome).toHaveText('The lot is written off, and its cost is booked today.');
    await expect(page.locator(`[data-key="scene:${first.id}"] [data-key="chosen"]`)).toHaveText(`${R1.chosen} A. ${first.options[0].label}`);
    await expect(page.locator(`[data-key="scene:${first.id}"] [data-key="product-status"]`)).toHaveText(R1.productAwaiting);
    await expect(sceneOptions).toHaveCount(0);
    await expect(enabledOptions(page).first()).toBeFocused();
    const from = serve.count('state');
    await expect.poll(() => serve.count('state')).toBeGreaterThanOrEqual(from + 3);
    const slow = gaps(serve, from - 1);
    expect(Math.min(...slow)).toBeGreaterThanOrEqual(800);
    expect(Math.max(...slow)).toBeLessThan(1600);

    // confirmed: the words change and the page stops reading
    serve.set('state', [{ body: appliedState('confirmed') }]);
    await expect(page.locator(`[data-key="scene:${first.id}"] [data-key="product-status"]`)).toHaveText(R1.productConfirmed);
    const settled = serve.count('state');
    await sleep(1500);
    expect(serve.count('state')).toBe(settled);
  });

  test('choice refused (409 and 400): the server message shows and the options are enabled again', async ({ page }) => {
    const first = fixture('state-scenes').scenes[0];
    for (const refusal of [
      { status: 409, body: { error: { code: 'not-ready', message: 'This scene is not open for a choice.' } } },
      { status: 400, body: { error: { code: 'no-such-option', message: 'This scene has no such option.' } } },
    ]) {
      const serve = await open(page, { state: ['state-scenes'], choice: [refusal] });
      const sceneOptions = page.locator(`[data-key="scene:${first.id}"] button`);
      await sceneOptions.first().click();
      await expect(status(page)).toHaveText(refusal.body.error.message);
      await expect(sceneOptions.first()).not.toHaveAttribute('aria-disabled', 'true');
      await expect(enabledOptions(page)).toHaveCount(5);
      expect(serve.unplanned).toEqual([]);
      await serve.dispose();
    }
  });

  test('an action sends the seat header and Content-Type of its own, no credential, and the scene id is encoded in the path', async ({ page, baseURL }) => {
    const state = withScene(fixture('state-scenes'), 0, (scene) => {
      scene.id = 'a b/c';
    });
    // a same-origin cookie the page could send: it must not
    await page.context().addCookies([{ name: 'probe', value: 'x', url: baseURL }]);
    const serve = await open(page, { state: [{ body: state }], choice: [{ body: fixture('state-pending').scenes[0].decision, status: 202 }] });
    await page.locator('[data-key="scene:a b/c"] button').first().click();
    await expect.poll(() => serve.count('choice')).toBe(1);
    const sent = serve.log.find((e) => e.route === 'choice');
    expect(sent.path).toBe('/ocurush/api/scenes/a%20b%2Fc/choice');
    expect(sent.headers['content-type']).toBe('application/json');
    const names = Object.keys(sent.headers);
    expect(names.filter((n) => n === 'authorization' || n === 'cookie' || n.startsWith('x-'))).toEqual(['x-ocurush-seat']);
    expect(sent.headers['x-ocurush-seat']).toBe(TEST_SEAT_TOKEN);
    expect(serve.unplanned).toEqual([]);
  });

  test('a choice that cannot reach the game shows the action line and enables the options again', async ({ page }) => {
    const first = fixture('state-scenes').scenes[0];
    const serve = await open(page, { state: ['state-scenes'], choice: ['network'] });
    await page.locator(`[data-key="scene:${first.id}"] button`).first().click();
    await expect(status(page)).toHaveText(R1.networkAction);
    await expect(enabledOptions(page)).toHaveCount(5);
    // the action is not sent again by itself
    await sleep(1500);
    expect(serve.count('choice')).toBe(1);
  });

  test('applied: the choice, the outcome and the product words for each of the four product statuses', async ({ page }) => {
    const state = fixture('state-outcome');
    await open(page, { state: ['state-outcome'] });
    const words = [R1.productAwaiting, R1.productConfirmed, R1.productActionError, R1.productRepaired];
    for (const [i, scene] of state.scenes.entries()) {
      const section = page.locator(`[data-key="scene:${scene.id}"]`);
      const picked = scene.options.find((o) => o.id === scene.decision.option.id);
      await expect(section.locator('[data-key="chosen"]')).toHaveText(`${R1.chosen} ${picked.letter}. ${picked.label}`);
      await expect(section.locator('[data-key="outcome"]')).toHaveText(scene.decision.outcome);
      await expect(section.locator('[data-key="product-status"]')).toHaveText(words[i]);
    }
    await expect(options(page)).toHaveCount(0);
  });

  test('not in time: the line shows and the options are enabled again', async ({ page }) => {
    const state = fixture('state-not-in-time');
    await open(page, { state: ['state-not-in-time'] });
    const section = page.locator(`[data-key="scene:${state.scenes[0].id}"]`);
    await expect(section.locator('[data-key="not-in-time"]')).toHaveText(R1.notInTime);
    await expect(section.locator('button')).toHaveCount(2);
    await expect(section.locator('button[aria-disabled="true"]')).toHaveCount(0);
  });

  test('scene failed: its message, or the page line when the message is empty, and no options', async ({ page }) => {
    const state = fixture('state-scene-failed');
    await open(page, { state: ['state-scene-failed'] });
    await expect(page.locator(`[data-key="scene:${state.scenes[0].id}"] [data-key="failed"]`)).toHaveText(state.scenes[0].message);
    await expect(page.locator(`[data-key="scene:${state.scenes[1].id}"] [data-key="failed"]`)).toHaveText(R1.sceneFailed);
    await expect(page.locator(`[data-key^="scene:"][data-key$="${state.scenes[0].id}"] button, [data-key="scene:${state.scenes[1].id}"] button`)).toHaveCount(0);
    await expect(page.locator(`[data-key="scene:${state.scenes[2].id}"] button`)).toHaveCount(state.scenes[2].options.length);
  });

  test('day settled: the board heading, each figure as label and text, Next day, and a read every second while the product awaits', async ({ page }) => {
    const state = fixture('state-outcome');
    const serve = await open(page, { state: ['state-outcome'] });
    await expect(page.locator('[data-key="board"] h2')).toHaveText(R1.board);
    await expect(page.locator('[data-key="board"] dt')).toHaveText(state.board.figures.map((f) => f.label));
    await expect(page.locator('[data-key="board"] dd')).toHaveText(state.board.figures.map((f) => f.text));
    await expect(nextDay(page)).toHaveText(R1.nextDay);
    await expect(page.locator('[data-key="line:board-missing"]')).toHaveCount(0);
    await expect.poll(() => serve.count('state')).toBeGreaterThanOrEqual(3);
    const g = gaps(serve, 0);
    expect(Math.min(...g)).toBeGreaterThanOrEqual(800);
    expect(Math.max(...g)).toBeLessThan(1600);
  });

  test('U-72: no board shows the board line and Next day, and the page reads every 5 s', async ({ page }) => {
    const serve = await open(page, { state: ['state-outcome-no-board'] });
    await expect(page.locator('[data-key="line:board-missing"]')).toHaveText(R1.boardMissing);
    await expect(nextDay(page)).toHaveText(R1.nextDay);
    await expect(page.locator('[data-key="board"]')).toHaveCount(0);
    expect((await bodyText(page)).trim()).not.toBe('');
    expect(serve.count('state')).toBe(1);
    await expect.poll(() => serve.count('state'), { timeout: 9000 }).toBe(2);
    const g = gaps(serve, 0);
    expect(g[0]).toBeGreaterThanOrEqual(4500);
    expect(g[0]).toBeLessThan(6500);
  });

  test('U-72 then the board: the line goes when a later read brings the board', async ({ page }) => {
    const serve = await open(page, { state: ['state-outcome-no-board'] });
    await expect(page.locator('[data-key="line:board-missing"]')).toBeVisible();
    serve.set('state', [{ body: { ...fixture('state-outcome'), scenes: fixture('state-outcome-no-board').scenes } }]);
    await expect(page.locator('[data-key="board"]')).toBeVisible({ timeout: 9000 });
    await expect(page.locator('[data-key="line:board-missing"]')).toHaveCount(0);
  });

  test('season over: the board, the result heading and each line; New game and never Next day', async ({ page }) => {
    const state = fixture('state-season-end');
    await open(page, { state: ['state-season-end'] });
    await expect(page.locator('[data-key="board"] h2')).toHaveText(R1.board);
    await expect(page.locator('[data-key="result"] h2')).toHaveText(R1.result);
    await expect(page.locator('[data-key="result"] li')).toHaveText(state.result.lines.map((l) => l.text));
    await expect(nextDay(page)).toHaveCount(0);
    await expect(newGameButton(page)).toBeVisible();
    await expect(page.locator('[data-key="line:last-day"]')).toHaveCount(0);
  });

  test('season over without a result: the last-day line, New game, never Next day or the board line', async ({ page }) => {
    await open(page, { state: ['state-season-end-no-result'] });
    await expect(page.locator('[data-key="line:last-day"]')).toHaveText(R1.lastDayNoResult);
    await expect(page.locator('[data-key="board"] h2')).toHaveText(R1.board);
    await expect(page.locator('[data-key="result"]')).toHaveCount(0);
    await expect(nextDay(page)).toHaveCount(0);
    await expect(page.locator('[data-key="line:board-missing"]')).toHaveCount(0);
    await expect(newGameButton(page)).toBeVisible();
  });

  test('season over with neither board nor result: the last-day line alone', async ({ page }) => {
    const state = { ...fixture('state-season-end-no-result'), board: null };
    await open(page, { state: [{ body: state }] });
    await expect(page.locator('[data-key="line:last-day"]')).toHaveText(R1.lastDayNoResult);
    await expect(page.locator('[data-key="line:board-missing"]')).toHaveCount(0);
    await expect(nextDay(page)).toHaveCount(0);
  });

  test('stopped reset: the resetting line and New game; no read follows', async ({ page }) => {
    const serve = await open(page, { state: ['state-resetting'] });
    await expect(page.locator('[data-key="line:resetting"]')).toHaveText(R1.resetting);
    await expect(newGameButton(page)).toBeVisible();
    await expect(nextDay(page)).toHaveCount(0);
    await expect(options(page)).toHaveCount(0);
    await sleep(900);
    expect(serve.count('state')).toBe(1);
  });

  test('an unknown phase shows the waiting line and New game, and reads nothing within a second', async ({ page }) => {
    for (const phase of ['elsewhere']) {
      const state = { ...fixture('state-queue') };
      state.seat = { status: 'seated', position: null };
      state.game = { ...state.game, phase };
      const serve = await open(page, { state: [{ body: state }] });
      await expect(page.locator('[data-key="line:waiting"]')).toHaveText(R1.waiting);
      await expect(newGameButton(page)).toBeVisible();
      await expect(nextDay(page)).toHaveCount(0);
      await expect(options(page)).toHaveCount(0);
      await sleep(900);
      expect(serve.count('state')).toBe(1);
      await serve.dispose();
    }
  });

  // After the failed read the page reads again; that answer (another state) is held back 3 s, so the render the
  // failed read left is what shows while it is on its way.
  test('a busy answer keeps the last render and is read again after 1 s', async ({ page }) => {
    const serve = await open(page, { state: ['state-pending', 'error-busy', { file: 'state-outcome', delayMs: 3000 }] });
    await expect.poll(() => serve.count('state')).toBeGreaterThanOrEqual(3);
    await expect(page.locator('[data-key="pending"]')).toHaveText(R1.pending);
    await expect(status(page)).toHaveText('');
    const g = gaps(serve, 0);
    expect(g[0]).toBeGreaterThanOrEqual(200);
    expect(g[1]).toBeGreaterThanOrEqual(900);
    expect(g[1]).toBeLessThan(1800);
    await expect(page.locator('[data-key="board"]')).toBeVisible();
  });

  test('no network: the last render stays, the network line shows, and the next read comes after 5 s', async ({ page }) => {
    const serve = await open(page, { state: ['state-pending', 'network', { file: 'state-outcome', delayMs: 3000 }] });
    await expect(status(page)).toHaveText(R1.networkRead);
    await expect.poll(() => serve.count('state'), { timeout: 9000 }).toBeGreaterThanOrEqual(3);
    await expect(page.locator('[data-key="pending"]')).toHaveText(R1.pending);
    await expect(status(page)).toHaveText(R1.networkRead);
    await expect(page.locator('[data-key="board"]')).toBeVisible();
    await expect(status(page)).toHaveText('');
    const g = gaps(serve, 0);
    expect(g[1]).toBeGreaterThanOrEqual(4500);
    expect(g[1]).toBeLessThan(6500);
  });

  test('an error answer shows the server message', async ({ page }) => {
    await open(page, { state: [{ status: 500, body: { error: { code: 'server-error', message: 'The server could not answer.' } } }] });
    await expect(status(page)).toHaveText('The server could not answer.');
  });
});

test.describe('actions and keys', () => {
  test('New game is the first focusable element: Tab reaches it, and Enter starts a game', async ({ page }) => {
    // the page opens on a day's scenes, and only the read after New game brings day 0
    const serve = await open(page, { state: ['state-scenes', 'state-day0'], game: [{ status: 200, body: { run: 4, game: fixture('state-day0').game } }] });
    await expect(enabledOptions(page)).toHaveCount(5);
    await page.keyboard.press('Tab');
    await expect(newGameButton(page)).toBeFocused();
    await page.keyboard.press('Enter');
    await expect.poll(() => serve.count('game')).toBe(1);
    await expect(page.locator('[data-key="line:day-zero"]')).toHaveText(R1.dayZero);
    await expect(options(page)).toHaveCount(0);
    await expect(nextDay(page)).toBeFocused();
  });

  test('Next day is sent once however often it is pressed before the answer', async ({ page }) => {
    const serve = await open(page, {
      state: ['state-day0', 'state-raising'],
      advance: [{ status: 200, body: { run: 4, game: fixture('state-raising').game, events: [] }, delayMs: 800 }],
    });
    await expect(nextDay(page)).toBeVisible();
    await nextDay(page).focus();
    await page.keyboard.press('Enter');
    await expect(nextDay(page)).toHaveAttribute('aria-disabled', 'true');
    await page.keyboard.press('Enter');
    await page.keyboard.press('Enter');
    await expect(page.locator('[data-key="line:raising"]')).toBeVisible();
    expect(serve.count('advance')).toBe(1);
  });

  test('a change of phase moves focus to the first enabled option; a poll that changes nothing moves nothing', async ({ page }) => {
    const serve = await open(page, { state: ['state-raising'] });
    await expect(page.locator('[data-key="line:raising"]')).toBeVisible();
    serve.set('state', ['state-pending']);
    // the first scene is pending, so the first enabled option is the second scene's
    await expect(enabledOptions(page).first()).toBeFocused();
    await expect(page.locator('[data-key="pending"]')).toBeVisible();
    await page.evaluate(() => {
      window.__mutations = 0;
      new MutationObserver((list) => {
        window.__mutations += list.length;
      }).observe(document.body, { subtree: true, childList: true, attributes: true, characterData: true });
    });
    const before = serve.count('state');
    await expect.poll(() => serve.count('state')).toBeGreaterThanOrEqual(before + 4);
    expect(await page.evaluate(() => window.__mutations)).toBe(0);
    await expect(enabledOptions(page).first()).toBeFocused();
  });

  test('after Next day settles into raising, focus is on New game; the first scene then takes it', async ({ page }) => {
    const serve = await open(page, { state: ['state-outcome-no-board'], advance: [{ status: 200, body: { run: 4, game: fixture('state-raising').game, events: [] } }] });
    await expect(nextDay(page)).toBeVisible();
    await nextDay(page).focus();
    serve.set('state', ['state-raising']);
    await page.keyboard.press('Enter');
    await expect(page.locator('[data-key="line:raising"]')).toBeVisible();
    await expect(newGameButton(page)).toBeFocused();
    serve.set('state', ['state-scenes']);
    await expect(options(page).first()).toBeFocused();
  });
});

test.describe('what the page shows and stores', () => {
  test('a figure value is never shown, and its text is', async ({ page }) => {
    const state = fixture('state-outcome');
    await open(page, { state: ['state-outcome'] });
    await expect(page.locator('[data-key="board"] dd').first()).toHaveText(state.board.figures[0].text);
    const html = await page.content();
    const shown = await bodyText(page);
    for (const f of state.board.figures) {
      expect(shown).toContain(f.text);
      expect(shown).toContain(f.label);
      expect(html).not.toContain(String(f.value));
    }
    expect(html).not.toContain('VALUE-SENTINEL');
  });

  test('the result figures and the overnight figures are not shown either', async ({ page }) => {
    const first = await open(page, { state: ['state-season-end'] });
    await expect(page.locator('[data-key="result"]')).toBeVisible();
    expect(await page.content()).not.toContain('VALUE-SENTINEL');
    await first.dispose();
    await open(page, { state: ['state-raising'] });
    await expect(page.locator('[data-key="consequences"] li')).toBeVisible();
    expect(await page.content()).not.toContain('VALUE-SENTINEL');
  });

  const stateFixtures = [
    'state-day0', 'state-raising', 'state-raising-empty', 'state-scenes', 'state-pending', 'state-not-in-time', 'state-scene-failed',
    'state-outcome', 'state-outcome-no-board', 'state-season-end', 'state-season-end-no-result', 'state-resetting', 'state-queue', 'state-none',
  ];
  for (const name of stateFixtures) {
    test(`no digit appears outside the day line: ${name}`, async ({ page }) => {
      const xed = (v, path) => {
        if (typeof v === 'string') return path === 'game.date' ? v : v.replace(/[0-9]/g, 'x');
        if (Array.isArray(v)) return v.map((item) => xed(item, `${path}[]`));
        if (v !== null && typeof v === 'object') return Object.fromEntries(Object.entries(v).map(([k, item]) => [k, xed(item, path ? `${path}.${k}` : k)]));
        return v;
      };
      const state = xed(fixture(name), '');
      const serve = await open(page, { state: [{ body: state }] });
      await expect.poll(() => serve.count('state')).toBeGreaterThanOrEqual(1);
      await expect(status(page)).toHaveText('');
      const day = await page.locator('[data-key="day"]').allInnerTexts();
      let shown = await bodyText(page);
      for (const d of day) shown = shown.replace(d, '');
      // the queued line ends with the place the server sent, which is shown as sent
      for (const line of await page.locator('[data-key="seat:line"]').allInnerTexts()) shown = shown.replace(line, line.replace(/ [0-9]+$/, ''));
      expect(/[0-9]/.test(shown)).toBe(false);
    });
  }

  test('server text never becomes markup', async ({ page }) => {
    const state = withScene(fixture('state-scenes'), 0, (scene) => {
      scene.text.situation = '<b id="injected">bold</b><img src="/ocurush/x.png" onerror="window.__pwned=1">';
      scene.options[0].label = '<i>label</i>';
    });
    state.weather.text = '<u>weather</u>';
    await open(page, { state: [{ body: state }] });
    await expect(page.locator('[data-key="weather"]')).toHaveText(`${R1.weather} <u>weather</u>`);
    await expect(page.locator('#injected, img, u, i')).toHaveCount(0);
    await expect(page.locator('#game button[data-option]').first()).toHaveText('A. <i>label</i>');
    expect(await page.evaluate(() => window.__pwned)).toBeUndefined();
  });

  test('the page keeps only the seat token, in one sessionStorage key, and sets no cookie', async ({ page }) => {
    await open(page, { state: ['state-scenes'] });
    await expect(enabledOptions(page)).toHaveCount(5);
    const stored = await page.evaluate(() => [localStorage.length, Object.keys(sessionStorage), sessionStorage.getItem('ocurush.seat'), document.cookie]);
    expect(stored).toEqual([0, ['ocurush.seat'], TEST_SEAT_TOKEN, '']);
    expect(await page.context().cookies()).toEqual([]);
  });

  test('the page asks for page files, POST /seat and then GET /state, and sends the seat header on the read only', async ({ page }) => {
    const seen = [];
    page.on('request', (r) => seen.push(`${r.method()} ${new URL(r.url()).pathname}`));
    const serve = await open(page, { state: ['state-scenes'] });
    await expect(enabledOptions(page)).toHaveCount(5);
    expect(seen.filter((s) => !(s.startsWith('GET /ocurush/') && !s.startsWith('GET /ocurush/api/')))).toEqual(['POST /ocurush/api/seat', 'GET /ocurush/api/state']);
    expect(serve.log.map((e) => e.route)).toEqual(['seat', 'state']);
    expect(serve.log[0].headers['x-ocurush-seat']).toBeUndefined();
    expect(serve.log[1].headers['x-ocurush-seat']).toBe(TEST_SEAT_TOKEN);
  });

  test('a tab that holds a token joins no second time and sends it on its first read', async ({ page }) => {
    await page.addInitScript((token) => sessionStorage.setItem('ocurush.seat', token), TEST_SEAT_TOKEN);
    const serve = await open(page, { state: ['state-scenes'] });
    await expect(enabledOptions(page)).toHaveCount(5);
    expect(serve.count('seat')).toBe(0);
    expect(serve.log[0].route).toBe('state');
    expect(serve.log[0].headers['x-ocurush-seat']).toBe(TEST_SEAT_TOKEN);
  });
});

// The read cadence on a paused clock: the clock is installed and paused before the page loads, so the page's timers
// fire only when runFor moves it. An interval is pinned by moving the clock just short of it (no read) and then past
// it (one read): 4 s and 1.5 s more for 5 s, 900 ms and 200 ms more for 1 s, 200 ms and 100 ms more for 250 ms. A
// quiet state of a seated page is pinned by moving it 29.9 s (no read) and then 100 ms more (the heartbeat). Each case
// starts once the first answer is rendered, which is when the page schedules its next read; a check that no read came
// waits 300 ms for a request already on its way.
test.describe('the page reads only when the state asks for it', () => {
  const settle = () => sleep(300);
  const shown = (key) => (page) => page.locator(`[data-key="${key}"]`).first();
  const settledOutcome = () => {
    const state = fixture('state-outcome');
    for (const scene of state.scenes) scene.decision.productStatus = 'confirmed';
    return { body: state };
  };
  const otherPhase = () => {
    const state = fixture('state-queue');
    state.seat = { status: 'seated', position: null };
    state.game.phase = 'elsewhere';
    return { body: state };
  };

  async function openPaused(page, entry, rendered) {
    await page.clock.install({ time: 1000000 });
    await page.clock.pauseAt(1001000);
    const serve = await open(page, { state: [entry] });
    await expect(rendered(page)).toBeVisible();
    expect(serve.count('state')).toBe(1);
    return serve;
  }

  const quiet = [
    ['state-day0', () => 'state-day0', shown('line:day-zero')],
    ['state-scenes', () => 'state-scenes', (page) => enabledOptions(page).first()],
    ['state-resetting', () => 'state-resetting', shown('line:resetting')],
    ['error-no-game', () => 'error-no-game', (page) => page.locator('#status', { hasText: fixture('error-no-game').error.message })],
    ['state-season-end (board and result)', () => 'state-season-end', shown('result')],
    ['a settled day with its board, nothing awaiting', settledOutcome, shown('board')],
  ];
  for (const [name, entry, rendered] of quiet) {
    test(`${name}: no read for 29.9 s, then the heartbeat at 30 s`, async ({ page }) => {
      const serve = await openPaused(page, entry(), rendered);
      await page.clock.runFor(29900);
      await settle();
      expect(serve.count('state')).toBe(1);
      await page.clock.runFor(100);
      await expect.poll(() => serve.count('state')).toBe(2);
    });
  }

  const timed = [
    ['state-queue', () => 'state-queue', shown('seat:wait'), 4000, 1500, '5 s'],
    ['an unknown phase other than queue', otherPhase, shown('line:waiting'), 4000, 1500, '5 s'],
    ['state-season-end-no-result', () => 'state-season-end-no-result', shown('line:last-day'), 4000, 1500, '5 s'],
    ['state-outcome-no-board', () => 'state-outcome-no-board', shown('line:board-missing'), 4000, 1500, '5 s'],
    ['state-outcome (the product awaits)', () => 'state-outcome', shown('board'), 900, 200, '1 s'],
    ['state-pending', () => 'state-pending', shown('pending'), 200, 100, '250 ms'],
    ['state-raising', () => 'state-raising', shown('line:raising'), 200, 100, '250 ms'],
  ];
  for (const [name, entry, rendered, before, after, every] of timed) {
    test(`${name}: the next read comes after ${every} and not before`, async ({ page }) => {
      const serve = await openPaused(page, entry(), rendered);
      await page.clock.runFor(before);
      await settle();
      expect(serve.count('state')).toBe(1);
      await page.clock.runFor(after);
      await expect.poll(() => serve.count('state')).toBe(2);
    });
  }
});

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

  test('pagehide at the season end sends one keepalive DELETE /seat with the header, and clears the token after the 200', async ({ page }) => {
    const fetched = await recordFetchInit(page);
    const serve = await open(page, { state: ['state-season-end'] });
    await expect(page.locator('[data-key="result"]')).toBeVisible();
    expect(await token(page)).toBe(TEST_SEAT_TOKEN);
    await page.evaluate(() => window.dispatchEvent(new Event('pagehide')));
    await expect.poll(() => serve.count('leave')).toBe(1);
    expect(serve.log.find((e) => e.route === 'leave').headers['x-ocurush-seat']).toBe(TEST_SEAT_TOKEN);
    expect((await fetched()).filter((f) => f.method === 'DELETE')).toEqual([{ method: 'DELETE', path: '/ocurush/api/seat', keepalive: true }]);
    await expect.poll(() => token(page)).toBeNull();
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
