// Every phase and edge state of the page, rendered from fixtures: no live game. The page files come from the
// stack; the six routes are answered by serveFixtures (POST /seat gives the test token unless a plan says otherwise). Failure messages hold counts and codes only.
import { test, expect, fixture, R1, TEST_SEAT_TOKEN, sleep, clone, hold, open, game, status, newGameButton, nextDay, options, enabledOptions, bodyText, advanceUntilNotBusy } from './support.js';

// The gaps in milliseconds between the logged state reads from index <from>.
const gaps = (serve, from) => {
  const reads = serve.log.filter((e) => e.route === 'state').slice(from);
  return reads.slice(1).map((e, i) => e.at - reads[i].at);
};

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
    expect(html).toContain('<link rel="icon" href="/ocurush/favicon.svg" type="image/svg+xml">');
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
      await expect(section.locator('button[data-option]')).toHaveText(scene.options.map((o) => `${o.letter}. ${o.label}`));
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
    const sceneOptions = page.locator(`[data-key="scene:${first.id}"] button[data-option]`);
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

  test('the page plays its phases under the Content-Security-Policy: no securitypolicyviolation event and no console error about the policy', async ({ page }) => {
    const reasons = [];
    await page.addInitScript(() => {
      window.__violations = 0;
      document.addEventListener('securitypolicyviolation', () => {
        window.__violations += 1;
      });
    });
    page.on('console', (message) => {
      if (/content security policy|refused to (load|execute|apply|connect)/i.test(message.text())) reasons.push(message.type());
    });
    const scenes = fixture('state-scenes');
    const first = scenes.scenes[0];
    const answer = { run: 3, scene: first.id, decision: { status: 'pending', productStatus: 'awaiting', outcome: null, option: { id: first.options[0].id, letter: 'A' } } };
    const serve = await open(page, { state: ['state-day0', 'state-scenes', 'state-pending', { body: appliedState('confirmed') }, 'state-outcome'], advance: [{ body: { run: 3, game: { season: 'fixture-3day', day: 1, date: '2026-12-14' }, events: [] } }], choice: [{ status: 202, body: answer }] });
    const response = await page.request.get('/ocurush/');
    expect(response.headers()['content-security-policy']).toBe("default-src 'self'");
    await expect(page.locator('[data-key="line:day-zero"]')).toBeVisible();
    await nextDay(page).click();
    await expect(enabledOptions(page).first()).toBeVisible();
    await enabledOptions(page).first().click();
    await expect(page.locator(`[data-key="scene:${first.id}"] [data-key="pending"], [data-key="scene:${first.id}"] [data-key="product-status"]`).first()).toBeVisible();
    await sleep(1500);
    expect(await page.evaluate(() => window.__violations)).toBe(0);
    expect(reasons).toEqual([]);
    expect(serve.unplanned).toEqual([]);
  });

  test('choice refused (409 and 400): the server message shows and the options are enabled again', async ({ page }) => {
    const first = fixture('state-scenes').scenes[0];
    for (const refusal of [
      { status: 409, body: { error: { code: 'not-ready', message: 'This scene is not open for a choice.' } } },
      { status: 400, body: { error: { code: 'no-such-option', message: 'This scene has no such option.' } } },
    ]) {
      const serve = await open(page, { state: ['state-scenes'], choice: [refusal] });
      const sceneOptions = page.locator(`[data-key="scene:${first.id}"] button[data-option]`);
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
    await expect(section.locator('button[data-option]')).toHaveCount(2);
    await expect(section.locator('button[aria-disabled="true"]')).toHaveCount(0);
  });

  test('scene failed: its message, or the page line when the message is empty, and no options', async ({ page }) => {
    const state = fixture('state-scene-failed');
    await open(page, { state: ['state-scene-failed'] });
    await expect(page.locator(`[data-key="scene:${state.scenes[0].id}"] [data-key="failed"]`)).toHaveText(state.scenes[0].message);
    await expect(page.locator(`[data-key="scene:${state.scenes[1].id}"] [data-key="failed"]`)).toHaveText(R1.sceneFailed);
    await expect(page.locator(`[data-key^="scene:"][data-key$="${state.scenes[0].id}"] button[data-option], [data-key="scene:${state.scenes[1].id}"] button[data-option]`)).toHaveCount(0);
    await expect(page.locator(`[data-key="scene:${state.scenes[2].id}"] button[data-option]`)).toHaveCount(state.scenes[2].options.length);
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

  test('season over on a local install: the result carries the dashboard link as the server sent it', async ({ page }) => {
    const link = '/csp/sc/_DeepSee.UserPortal.DashboardViewer.zen?DASHBOARD=OcuRush/Warehouse.dashboard';
    await open(page, { state: [{ body: { ...fixture('state-season-end'), dashboard: link } }] });
    const anchor = page.locator('[data-key="result"] a[data-key="dashboard"]');
    await expect(anchor).toHaveText(R1.dashboard);
    await expect(anchor).toHaveAttribute('href', link);
    // A tab of its own: leaving the page at the season's end gives up the seat, and the result would be gone on the way back.
    await expect(anchor).toHaveAttribute('target', '_blank');
    await expect(anchor).toHaveAttribute('rel', 'noopener');
  });

  test('season over with no dashboard link: the result has no link', async ({ page }) => {
    await open(page, { state: ['state-season-end'] });
    await expect(page.locator('[data-key="result"] li')).not.toHaveCount(0);
    await expect(page.locator('a[data-key="dashboard"]')).toHaveCount(0);
  });

  for (const other of ['//other.invalid/x', '/\\other.invalid/x', '/\tother.invalid/x', 'https://other.invalid/x']) {
    test(`season over with a link to another site (${JSON.stringify(other)}): the result shows no link`, async ({ page }) => {
      await open(page, { state: [{ body: { ...fixture('state-season-end'), dashboard: other } }] });
      await expect(page.locator('[data-key="result"] li')).not.toHaveCount(0);
      await expect(page.locator('a[data-key="dashboard"]')).toHaveCount(0);
    });
  }

  // The link belongs to the result screen alone: whatever the state's dashboard says, no other phase of the page shows it.
  for (const name of ['state-day0', 'state-scenes', 'state-outcome', 'state-season-end-no-result']) {
    test(`${name} with a dashboard link in the state: the page shows no link`, async ({ page }) => {
      const serve = await open(page, { state: [{ body: { ...fixture(name), dashboard: '/csp/sc/_DeepSee.UserPortal.DashboardViewer.zen?DASHBOARD=OcuRush/Warehouse.dashboard' } }] });
      await expect.poll(() => serve.count('state')).toBeGreaterThan(0);
      await expect(page.locator('#game [data-key]').first()).toBeAttached();
      await expect(page.locator('a[data-key="dashboard"]')).toHaveCount(0);
    });
  }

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

  // The proxy sample refuses a read past its per-address limit with a 429 that is not JSON (deploy/nginx-ocurush.conf).
  test('a read the proxy refuses with a 429 that is not JSON shows the read notice and the next read comes after 5 s', async ({ page }) => {
    const refused = { status: 429, raw: '<html><body>429 Too Many Requests</body></html>', contentType: 'text/html' };
    const serve = await open(page, { state: ['state-pending', refused, { file: 'state-outcome', delayMs: 3000 }] });
    await expect(status(page)).toHaveText(R1.networkRead);
    await expect.poll(() => serve.count('state'), { timeout: 9000 }).toBeGreaterThanOrEqual(3);
    await expect(page.locator('[data-key="pending"]')).toHaveText(R1.pending);
    await expect(status(page)).toHaveText(R1.networkRead);
    const g = gaps(serve, 0);
    expect(g[1]).toBeGreaterThanOrEqual(4500);
    expect(g[1]).toBeLessThan(6500);
  });

  // The same refusal on an action the proxy's API zone limits (POST /game, POST /day/advance, a choice): the page shows the action line, enables the control again, and a second press is sent.
  test('a choice the proxy refuses with a 429 that is not JSON shows the action line, enables the options again and is sent again by a press', async ({ page }) => {
    const first = fixture('state-scenes').scenes[0];
    const refused = { status: 429, raw: '<html><body>429 Too Many Requests</body></html>', contentType: 'text/html' };
    const serve = await open(page, { state: ['state-scenes'], choice: [refused, { body: fixture('state-pending').scenes[0].decision, status: 202 }] });
    await page.locator(`[data-key="scene:${first.id}"] button`).first().click();
    await expect(status(page)).toHaveText(R1.networkAction);
    await expect(enabledOptions(page)).toHaveCount(5);
    await sleep(1000);
    expect(serve.count('choice')).toBe(1);
    await page.locator(`[data-key="scene:${first.id}"] button`).first().click();
    await expect.poll(() => serve.count('choice')).toBe(2);
    // The press clears the action line at once; the line is read after the second answer is handled.
    await sleep(500);
    await expect(status(page)).not.toHaveText(R1.networkAction);
  });

  test('Next day the proxy refuses with a 429 that is not JSON shows the action line, enables the button again and is sent again by a press', async ({ page }) => {
    const refused = { status: 429, raw: '<html><body>429 Too Many Requests</body></html>', contentType: 'text/html' };
    const serve = await open(page, {
      state: ['state-day0'],
      advance: [refused, { status: 200, body: { run: 4, game: fixture('state-raising').game, events: [] } }],
    });
    await expect(nextDay(page)).toBeVisible();
    await nextDay(page).click();
    await expect(status(page)).toHaveText(R1.networkAction);
    await expect(nextDay(page)).not.toHaveAttribute('aria-disabled', 'true');
    await sleep(1000);
    expect(serve.count('advance')).toBe(1);
    await nextDay(page).click();
    await expect.poll(() => serve.count('advance')).toBe(2);
    // The press clears the action line at once; the line is read after the second answer is handled.
    await sleep(500);
    await expect(status(page)).not.toHaveText(R1.networkAction);
  });

  test('New game the proxy refuses with a 429 that is not JSON shows the action line, enables the button again and is sent again by a press', async ({ page }) => {
    const refused = { status: 429, raw: '<html><body>429 Too Many Requests</body></html>', contentType: 'text/html' };
    const serve = await open(page, {
      state: ['state-scenes'],
      game: [refused, { status: 200, body: { run: 4, game: fixture('state-day0').game } }],
    });
    await expect(enabledOptions(page)).toHaveCount(5);
    await newGameButton(page).click();
    await expect(status(page)).toHaveText(R1.networkAction);
    await expect(newGameButton(page)).not.toHaveAttribute('aria-disabled', 'true');
    await sleep(1000);
    expect(serve.count('game')).toBe(1);
    await newGameButton(page).click();
    await expect.poll(() => serve.count('game')).toBe(2);
    // The press clears the action line at once; the line is read after the second answer is handled.
    await sleep(500);
    await expect(status(page)).not.toHaveText(R1.networkAction);
  });

  // An accepted action releases its control only on a good read; a refused read (the proxy's 429, a 500) keeps it busy.
  const refusedRead = { status: 429, raw: '<html><body>429 Too Many Requests</body></html>', contentType: 'text/html' };
  const refusedReads = [
    { title: 'a 429 that is not JSON', entry: refusedRead, line: R1.networkRead },
    { title: 'a 500 with an error body', entry: { status: 500, body: { error: { code: 'server-error', message: 'The server could not answer.' } } }, line: 'The server could not answer.' },
  ];
  for (const { title, entry, line } of refusedReads) {
    test(`an accepted New game stays busy through a read refused with ${title}, until a good read`, async ({ page }) => {
      const action = hold();
      const second = hold();
      const serve = await open(page, { state: ['state-scenes'], game: [{ status: 200, body: { run: 4, game: fixture('state-day0').game }, until: action.until }] });
      await expect(enabledOptions(page)).toHaveCount(5);
      await newGameButton(page).click();
      await expect(newGameButton(page)).toHaveAttribute('aria-disabled', 'true');
      serve.set('state', [entry, { file: 'state-day0', until: second.until }]);
      action.release();
      await expect(status(page)).toHaveText(line);
      await expect(newGameButton(page)).toHaveAttribute('aria-disabled', 'true');
      await newGameButton(page).dispatchEvent('click');
      await sleep(1000);
      expect(serve.count('game')).toBe(1);
      await expect(newGameButton(page)).toHaveAttribute('aria-disabled', 'true');
      second.release();
      await expect(page.locator('[data-key="line:day-zero"]')).toHaveText(R1.dayZero);
      await expect(newGameButton(page)).not.toHaveAttribute('aria-disabled', 'true');
      await expect(status(page)).toHaveText('');
      expect(serve.count('game')).toBe(1);
    });
  }

  // Next day and a choice share the release rule of New game: a refused read after the accepted action releases nothing.
  test('an accepted Next day stays busy through a read refused with a 429 that is not JSON, until a good read', async ({ page }) => {
    const action = hold();
    const second = hold();
    const serve = await open(page, { state: ['state-day0'], advance: [{ status: 200, body: { run: 4, game: fixture('state-raising').game, events: [] }, until: action.until }] });
    await expect(nextDay(page)).toBeVisible();
    await nextDay(page).click();
    await expect(nextDay(page)).toHaveAttribute('aria-disabled', 'true');
    serve.set('state', [refusedRead, { file: 'state-day0', until: second.until }]);
    action.release();
    await expect(status(page)).toHaveText(R1.networkRead);
    await expect(nextDay(page)).toHaveAttribute('aria-disabled', 'true');
    await nextDay(page).dispatchEvent('click');
    await sleep(1000);
    expect(serve.count('advance')).toBe(1);
    await expect(nextDay(page)).toHaveAttribute('aria-disabled', 'true');
    second.release();
    await expect(status(page)).toHaveText('');
    await expect(nextDay(page)).not.toHaveAttribute('aria-disabled', 'true');
    expect(serve.count('advance')).toBe(1);
  });

  test('an accepted choice keeps its options busy through a read refused with a 429 that is not JSON, until a good read', async ({ page }) => {
    const action = hold();
    const second = hold();
    const first = fixture('state-scenes').scenes[0];
    const serve = await open(page, { state: ['state-scenes'], choice: [{ body: fixture('state-pending').scenes[0].decision, status: 202, until: action.until }] });
    const sceneButtons = page.locator(`[data-key="scene:${first.id}"] button[data-option]`);
    await expect(enabledOptions(page)).toHaveCount(5);
    await sceneButtons.first().click();
    serve.set('state', [refusedRead, { file: 'state-scenes', until: second.until }]);
    action.release();
    await expect(status(page)).toHaveText(R1.networkRead);
    await expect(sceneButtons.first()).toHaveAttribute('aria-disabled', 'true');
    await expect(page.locator(`[data-key="scene:${first.id}"] button[data-option]:not([aria-disabled="true"])`)).toHaveCount(0);
    await sceneButtons.first().dispatchEvent('click');
    await sleep(1000);
    expect(serve.count('choice')).toBe(1);
    await expect(sceneButtons.first()).toHaveAttribute('aria-disabled', 'true');
    second.release();
    await expect(enabledOptions(page)).toHaveCount(5);
    await expect(status(page)).toHaveText('');
    expect(serve.count('choice')).toBe(1);
  });

  test('an accepted New game still waiting when Give up is answered leaves no new-game line, and a rejoin releases it', async ({ page }) => {
    const action = hold();
    const serve = await open(page, { state: ['state-scenes'], game: [{ status: 200, body: { run: 4, game: fixture('state-day0').game }, until: action.until }] });
    await expect(enabledOptions(page)).toHaveCount(5);
    await newGameButton(page).click();
    serve.set('state', [refusedRead]);
    action.release();
    await expect(status(page)).toHaveText(R1.networkRead);
    await expect(newGameButton(page)).toHaveAttribute('aria-disabled', 'true');
    await page.getByRole('button', { name: R1.giveUp }).click();
    await expect(page.locator('#seat [data-key="seat:line"]')).toHaveText(R1.gaveUp);
    await expect(status(page)).toHaveText('');
    expect(serve.count('leave')).toBe(1);
    serve.set('state', ['state-scenes']);
    await page.getByRole('button', { name: R1.join }).click();
    await expect(page.locator('#seat [data-key="seat:line"]')).toHaveText(R1.seated);
    await expect(enabledOptions(page)).toHaveCount(5);
    await expect(newGameButton(page)).not.toHaveAttribute('aria-disabled', 'true');
    await expect(status(page)).toHaveText('');
  });

  test('an accepted New game is released by a read that says there is no game', async ({ page }) => {
    const action = hold();
    const serve = await open(page, { state: ['state-scenes'], game: [{ status: 200, body: { run: 4, game: fixture('state-day0').game }, until: action.until }] });
    await expect(enabledOptions(page)).toHaveCount(5);
    await newGameButton(page).click();
    await expect(newGameButton(page)).toHaveAttribute('aria-disabled', 'true');
    serve.set('state', ['error-no-game']);
    action.release();
    await expect(status(page)).toHaveText(fixture('error-no-game').error.message);
    await expect(newGameButton(page)).not.toHaveAttribute('aria-disabled', 'true');
    expect(serve.count('game')).toBe(1);
  });

  // On a paused clock (see the cadence cases below): reads that keep failing keep the control busy, however long they fail.
  test('an accepted New game stays busy through reads that keep failing, with no second request, until a good read', async ({ page }) => {
    await page.clock.install({ time: 1000000 });
    await page.clock.pauseAt(1001000);
    const action = hold();
    const serve = await open(page, { state: ['state-scenes'], game: [{ status: 200, body: { run: 4, game: fixture('state-day0').game }, until: action.until }] });
    await expect(enabledOptions(page)).toHaveCount(5);
    await newGameButton(page).click();
    serve.set('state', [refusedRead]);
    action.release();
    await sleep(300);
    await page.clock.runFor(250);
    await expect(status(page)).toHaveText(R1.networkRead);
    for (const reads of [3, 4]) {
      await page.clock.runFor(5000);
      await expect.poll(() => serve.count('state')).toBe(reads);
      await sleep(300);
      await expect(newGameButton(page)).toHaveAttribute('aria-disabled', 'true');
    }
    await newGameButton(page).dispatchEvent('click');
    await sleep(300);
    expect(serve.count('game')).toBe(1);
    serve.set('state', ['state-day0']);
    await page.clock.runFor(5000);
    await expect(page.locator('[data-key="line:day-zero"]')).toHaveText(R1.dayZero);
    await expect(newGameButton(page)).not.toHaveAttribute('aria-disabled', 'true');
    expect(serve.count('game')).toBe(1);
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

  test('while New game is on its way the status line says a new game is being set up, and it is sent once', async ({ page }) => {
    const gate = hold();
    const serve = await open(page, { state: ['state-scenes'], game: [{ status: 200, body: { run: 4, game: fixture('state-day0').game }, until: gate.until }] });
    await expect(enabledOptions(page)).toHaveCount(5);
    await expect(status(page)).toHaveText('');
    await newGameButton(page).click();
    await expect(status(page)).toHaveText(R1.newGameWait);
    await expect(newGameButton(page)).toHaveAttribute('aria-disabled', 'true');
    await newGameButton(page).dispatchEvent('click');
    expect(serve.count('game')).toBe(1);
    serve.set('state', ['state-day0']);
    gate.release();
    await expect(page.locator('[data-key="line:day-zero"]')).toHaveText(R1.dayZero);
    await expect(status(page)).toHaveText('');
    await expect(newGameButton(page)).not.toHaveAttribute('aria-disabled', 'true');
    expect(serve.count('game')).toBe(1);
  });

  test('while Give up is on its way the status line says the seat is being given up, and no read ends the seat before its answer', async ({ page }) => {
    // a pending choice makes the page read every 250 ms, and from the click on every read says the seat is gone
    const gate = hold();
    const serve = await open(page, { state: ['state-pending'], leave: [{ status: 200, body: { seat: { status: 'none', position: null } }, until: gate.until }] });
    const seatLine = page.locator('#seat [data-key="seat:line"]');
    await expect(page.locator('[data-key="pending"]')).toBeVisible();
    await expect(seatLine).toHaveText(R1.seated);
    await page.getByRole('button', { name: R1.giveUp }).click();
    serve.set('state', ['state-none']);
    await expect(status(page)).toHaveText(R1.giveUpWait);
    await expect(page.locator('#seat button[data-key="give-up"]')).toHaveAttribute('aria-disabled', 'true');
    await sleep(1000);
    await expect(seatLine).toHaveText(R1.seated);
    await expect(page.locator('[data-key="pending"]')).toBeVisible();
    expect(serve.count('leave')).toBe(1);
    gate.release();
    await expect(seatLine).toHaveText(R1.gaveUp);
    await expect(status(page)).toHaveText('');
    expect(serve.count('leave')).toBe(1);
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

  test('advanceUntilNotBusy presses Next day 10 times when every advance is answered busy, then throws', async ({ page }) => {
    const serve = await open(page, { state: ['state-day0'], advance: ['error-busy'] });
    await expect(nextDay(page)).toBeVisible();
    await expect(advanceUntilNotBusy(page)).rejects.toThrow('Next day was always answered busy');
    expect(serve.count('advance')).toBe(10);
  });

  test('advanceUntilNotBusy presses Next day again after each busy answer and returns the first answer that is not busy', async ({ page }) => {
    const advanced = { status: 200, body: { run: 4, game: fixture('state-raising').game, events: [] } };
    const serve = await open(page, { state: ['state-day0'], advance: ['error-busy', 'error-busy', advanced] });
    await expect(nextDay(page)).toBeVisible();
    const answer = await advanceUntilNotBusy(page);
    expect(answer.status()).toBe(200);
    expect(serve.count('advance')).toBe(3);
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
