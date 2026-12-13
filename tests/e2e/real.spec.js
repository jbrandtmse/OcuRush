// Story 7.2, the "What is real here" panel, on fixtures (no live game): each scene has a button that opens a panel with every value of the
// scene's real block as the reply holds it (the issue, the KPI, each figure with its label and source, the game rules, the forecast of a
// humidity scene, the scene's calls and the day's calls with the busy-day line), the panel works by keyboard and keeps focus and its open
// state through polls, shows the real date only where the reply sends one, moves nothing under reduced motion, and sends no request of its own.
// state-real.json holds the day-1 scenes of a live reply of fixture-3day in recorded mode (an expiry and a humidity scene) and the supplier
// scene of its day 2; the one figure with an asOf date is added by hand, since no value of the game has one today.
import { test, expect, open, fixture, clone, R1, sleep } from './support.js';

const toggleOf = (page, id) => page.locator(`#game [data-key="scene:${id}"] button[data-key="real-toggle"]`);
const panelOf = (page, id) => page.locator(`#game [data-key="scene:${id}"] [data-key="real-panel"]`);
const part = (page, id, key) => panelOf(page, id).locator(`> [data-key="${key}"]`);

// How the page words a figure's source and a game rule (the words come from WORDS; the values are the reply's).
const sourceLine = (s) => (s.method ? `${s.method} ${s.path}, ${R1.realField} ${s.field}` : `${R1.realRule} ${s.rule}`);

// The state-real scenes by kind.
function scenes() {
  const state = fixture('state-real');
  const by = Object.fromEntries(state.scenes.map((s) => [s.kind, s]));
  return { state, expiry: by.expiry, humidity: by.humidity, supplier: by.supplier };
}

// A copy of state-real in which the first scene's choice is pending, so that the page polls every 0.25 second.
function pendingState(mutate = () => {}) {
  const state = fixture('state-real');
  const first = state.scenes[0];
  first.decision = { status: 'pending', productStatus: 'awaiting', outcome: null, option: { id: first.options[0].id, letter: first.options[0].letter } };
  mutate(state);
  return state;
}

// Presses Tab until the element matching <selector> has focus (at most 30 presses).
async function tabTo(page, selector) {
  for (let i = 0; i < 30; i++) {
    await page.keyboard.press('Tab');
    if (await page.evaluate((s) => !!document.activeElement && document.activeElement.matches(s), selector)) return;
  }
  throw new Error(`Tab did not reach ${selector}`);
}

test.describe('the button and the closed panel', () => {
  test('every scene has the button, closed, and no panel content is in the page', async ({ page }) => {
    const { state } = scenes();
    await open(page, { state: ['state-real'] });
    for (const s of state.scenes) {
      const button = toggleOf(page, s.id);
      await expect(button).toHaveText(R1.real);
      await expect(button).toHaveAttribute('aria-expanded', 'false');
      await expect(button).toHaveAttribute('aria-controls', `real-panel-${s.id}`);
    }
    await expect(page.locator('#game [data-key="real-panel"]')).toHaveCount(0);
  });

  test('a failed scene has the panel too', async ({ page }) => {
    const failed = fixture('state-scene-failed').scenes.find((s) => s.status === 'failed');
    await open(page, { state: ['state-scene-failed'] });
    await expect(toggleOf(page, failed.id)).toHaveText(R1.real);
    await toggleOf(page, failed.id).click();
    await expect(panelOf(page, failed.id)).toBeVisible();
  });

  test('opening and closing sends no request', async ({ page }) => {
    const { state } = scenes();
    const serve = await open(page, { state: ['state-real'] });
    await expect(toggleOf(page, state.scenes[0].id)).toBeVisible();
    await sleep(500);
    const before = serve.log.length;
    await toggleOf(page, state.scenes[0].id).click();
    await expect(panelOf(page, state.scenes[0].id)).toBeVisible();
    await toggleOf(page, state.scenes[0].id).click();
    await expect(panelOf(page, state.scenes[0].id)).toHaveCount(0);
    await sleep(500);
    expect(serve.log.length).toBe(before);
  });
});

test.describe('the open panel shows what the reply holds', () => {
  test('the issue, the KPI, every figure with its label and source, the game rules, the calls and the busy-day line equal the reply', async ({ page }) => {
    const { state } = scenes();
    await open(page, { state: ['state-real'] });
    for (const s of state.scenes) {
      const real = s.real;
      await toggleOf(page, s.id).click();
      await expect(toggleOf(page, s.id)).toHaveAttribute('aria-expanded', 'true');
      await expect(part(page, s.id, 'about')).toHaveText(R1.realAbout);

      const issue = part(page, s.id, 'issue');
      await expect(issue.locator('h3')).toHaveText(R1.realIssue);
      await expect(issue.locator('[data-key="uid"] dt')).toHaveText(R1.realIssueUid);
      await expect(issue.locator('[data-key="uid"] dd')).toHaveText(real.issue.uid);
      await expect(issue.locator('[data-key="status"] dt')).toHaveText(R1.realIssueStatus);
      await expect(issue.locator('[data-key="status"] dd')).toHaveText(real.issue.status);

      const kpi = part(page, s.id, 'kpi');
      await expect(kpi.locator('h3')).toHaveText(R1.realKpi);
      await expect(kpi.locator('[data-key="name"] dd')).toHaveText(real.kpi.name);
      await expect(kpi.locator('[data-key="value"] dd')).toHaveText(String(real.kpi.value));
      await expect(kpi.locator('[data-key="watching"] dt')).toHaveText(R1.realWatching);
      await expect(kpi.locator('[data-key="watching"] dd')).toHaveText(String(real.kpi.watchingThreshold));
      await expect(kpi.locator('[data-key="warning"] dt')).toHaveText(R1.realWarning);
      await expect(kpi.locator('[data-key="warning"] dd')).toHaveText(String(real.kpi.warningThreshold));

      const figures = part(page, s.id, 'figures');
      await expect(figures.locator('h3')).toHaveText(R1.realFigures);
      await expect(figures.locator('li')).toHaveCount(real.figures.length);
      for (const [i, f] of real.figures.entries()) {
        const item = figures.locator(`li[data-key="figure:${i}"]`);
        await expect(item.locator('[data-key="label"]')).toHaveText(f.label);
        await expect(item.locator('[data-key="value"]')).toHaveText(f.text);
        await expect(item.locator('[data-key="source"]')).toHaveText(sourceLine(f.source));
        if (f.source.rule && f.source.from.length) await expect(item.locator('[data-key="reads"]')).toHaveText(`${R1.realReads} ${f.source.from.join(', ')}`);
      }

      const rules = part(page, s.id, 'rules');
      await expect(rules.locator('h3')).toHaveText(R1.realRules);
      await expect(rules.locator('li')).toHaveText(real.rules.map((r) => `${R1.realRule} ${r.text}`));

      const calls = part(page, s.id, 'calls');
      await expect(calls.locator('h3')).toHaveText(R1.realCalls);
      await expect(calls.getByRole('columnheader')).toHaveText([R1.realMethod, R1.realPath, R1.realHttp, R1.realMs]);
      await expect(calls.locator('tbody td')).toHaveText(real.calls.flatMap((c) => [c.method, c.path, String(c.status), String(c.ms)]));

      const day = part(page, s.id, 'day-calls');
      await expect(day.locator('h3')).toHaveText(R1.realDayCalls);
      await expect(day.getByRole('columnheader')).toHaveText([R1.realMethod, R1.realPath, R1.realHttp, R1.realMs]);
      await expect(day.locator('tbody td')).toHaveText(real.dayCalls.flatMap((c) => [c.method, c.path, String(c.status), String(c.ms)]));
      await expect(day.locator('[data-key="busy"]')).toHaveText(R1.realBusy);
      // the busy-day line is the last thing in the panel, under the day's table
      expect(await day.evaluate((el) => el.lastElementChild.getAttribute('data-key'))).toBe('busy');
      expect(await panelOf(page, s.id).evaluate((el) => el.lastElementChild.getAttribute('data-key'))).toBe('day-calls');
    }
  });

  test('the parts come in the order of the story, and only a humidity scene has the forecast', async ({ page }) => {
    const { state, humidity } = scenes();
    await open(page, { state: ['state-real'] });
    for (const s of state.scenes) {
      await toggleOf(page, s.id).click();
      const keys = await panelOf(page, s.id).evaluate((el) => Array.from(el.children).map((c) => c.getAttribute('data-key')));
      expect(keys).toEqual(s.id === humidity.id ? ['about', 'issue', 'kpi', 'figures', 'rules', 'weather', 'calls', 'day-calls'] : ['about', 'issue', 'kpi', 'figures', 'rules', 'calls', 'day-calls']);
    }
    const weather = part(page, humidity.id, 'weather');
    await expect(weather.locator('h3')).toHaveText(R1.realWeather);
    await expect(weather.locator('[data-key="mode"] dt')).toHaveText(R1.realMode);
    await expect(weather.locator('[data-key="mode"] dd')).toHaveText(humidity.real.weather.mode);
    await expect(weather.locator('[data-key="fetched"] dt')).toHaveText(R1.realFetched);
    await expect(weather.locator('[data-key="fetched"] dd')).toHaveText(humidity.real.weather.fetchedAt);
    await expect(weather.locator('[data-key="forecast"] dt')).toHaveText(R1.realForecast);
    await expect(weather.locator('[data-key="forecast"] dd')).toHaveText(humidity.real.weather.source);
    await expect(weather.locator('[data-key="peak"] dt')).toHaveText(R1.realPeakAt);
    await expect(weather.locator('[data-key="peak"] dd')).toHaveText(humidity.real.weather.peakAt);
    await expect(weather.locator('[data-key="fallback"]')).toHaveCount(0);
  });

  test('the fallback of a forecast shows when the reply has one, and the real date only where the reply sends asOf', async ({ page }) => {
    const { state, humidity, supplier, expiry } = scenes();
    const changed = clone(state);
    changed.scenes.find((s) => s.id === humidity.id).real.weather.fallback = 'live-unreachable';
    changed.scenes.find((s) => s.id === expiry.id).real.kpi.asOf = '2026-12-12';
    await open(page, { state: [{ body: changed }] });
    for (const s of state.scenes) await toggleOf(page, s.id).click();
    await expect(part(page, humidity.id, 'weather').locator('[data-key="fallback"] dt')).toHaveText(R1.realFallback);
    await expect(part(page, humidity.id, 'weather').locator('[data-key="fallback"] dd')).toHaveText('live-unreachable');
    const words = `${R1.realAsOf} 2026-12-12`;
    // the supplier's share figure and the expiry KPI carry the date; nothing else in any panel does
    await expect(part(page, supplier.id, 'figures').locator('[data-key="as-of"]')).toHaveText(words);
    await expect(part(page, expiry.id, 'kpi').locator('[data-key="as-of"]')).toHaveText(words);
    await expect(page.locator('#game [data-key="as-of"]')).toHaveCount(2);
    await expect(page.locator('#game [data-key="real-panel"]', { hasText: R1.realAsOf })).toHaveCount(2);
    await expect(part(page, humidity.id, 'figures').locator('[data-key="as-of"]')).toHaveCount(0);
  });

  test('the reply without an asOf shows no such words', async ({ page }) => {
    const { state } = scenes();
    const plain = clone(state);
    for (const s of plain.scenes) for (const f of s.real.figures) delete f.asOf;
    await open(page, { state: [{ body: plain }] });
    for (const s of state.scenes) await toggleOf(page, s.id).click();
    await expect(page.locator('#game [data-key="real-panel"]')).toHaveCount(3);
    await expect(page.locator('#game')).not.toContainText(R1.realAsOf);
  });

  test('the KPI value, both thresholds, a rule and a figure show as the reply sends them, whatever they are (nothing is typed in the page)', async ({ page }) => {
    // The recorded replies hold 0 and 1 for the thresholds and 1 for the value, so a figure typed in the page would pass on them: these values are none of those.
    const { state, expiry } = scenes();
    const changed = clone(state);
    const real = changed.scenes.find((s) => s.id === expiry.id).real;
    real.kpi.value = 7;
    real.kpi.watchingThreshold = 3;
    real.kpi.warningThreshold = 5;
    real.rules[0].text = 'A rule the season has not got';
    real.figures[1].text = 'a figure the reply made up';
    await open(page, { state: [{ body: changed }] });
    await toggleOf(page, expiry.id).click();
    const kpi = part(page, expiry.id, 'kpi');
    await expect(kpi.locator('[data-key="value"] dd')).toHaveText('7');
    await expect(kpi.locator('[data-key="watching"] dd')).toHaveText('3');
    await expect(kpi.locator('[data-key="warning"] dd')).toHaveText('5');
    await expect(part(page, expiry.id, 'rules').locator('li').first()).toHaveText(`${R1.realRule} A rule the season has not got`);
    await expect(part(page, expiry.id, 'figures').locator('li[data-key="figure:1"] [data-key="value"]')).toHaveText('a figure the reply made up');
  });

  test('a scene with nothing yet says so in plain lines, and an issue with no status still shows its uid', async ({ page }) => {
    const empty = fixture('state-scenes').scenes[0];
    await open(page, { state: ['state-scenes'] });
    await toggleOf(page, empty.id).click();
    await expect(part(page, empty.id, 'issue').locator('[data-key="none"]')).toHaveText(R1.realNoIssue);
    await expect(part(page, empty.id, 'kpi').locator('[data-key="none"]')).toHaveText(R1.realNoKpi);
    await expect(part(page, empty.id, 'figures').locator('[data-key="none"]')).toHaveText(R1.realNoFigures);
    await expect(part(page, empty.id, 'calls').locator('[data-key="none"]')).toHaveText(R1.realNoCalls);
    await expect(part(page, empty.id, 'day-calls').locator('[data-key="none"]')).toHaveText(R1.realNoCalls);
    await expect(part(page, empty.id, 'day-calls').locator('[data-key="busy"]')).toHaveText(R1.realBusy);
    await expect(part(page, empty.id, 'weather')).toHaveCount(0);
  });

  test('an issue with no status shows the uid and the plain line, and a KPI with no value says so', async ({ page }) => {
    const { state, expiry } = scenes();
    const changed = clone(state);
    const real = changed.scenes.find((s) => s.id === expiry.id).real;
    real.issue.status = null;
    real.kpi.value = null;
    await open(page, { state: [{ body: changed }] });
    await toggleOf(page, expiry.id).click();
    await expect(part(page, expiry.id, 'issue').locator('[data-key="uid"] dd')).toHaveText(real.issue.uid);
    await expect(part(page, expiry.id, 'issue').locator('[data-key="status"] dd')).toHaveText(R1.realNoStatus);
    await expect(part(page, expiry.id, 'kpi').locator('[data-key="value"] dd')).toHaveText(R1.realNoValue);
  });

  test('a member that is missing or malformed is left out, and nothing is invented', async ({ page }) => {
    const { state, expiry } = scenes();
    const changed = clone(state);
    const real = changed.scenes.find((s) => s.id === expiry.id).real;
    const figures = real.figures.length;
    real.figures.push({ slot: 'broken' }, 'not a figure');
    real.rules.push({ id: 'broken' }, null);
    real.calls.push({ method: 'GET', status: 200, ms: 3 }, { method: 'GET', path: '/x', status: 'ok', ms: 3 });
    delete real.figures[0].label;
    real.kpi = { value: 1 };
    await open(page, { state: [{ body: changed }] });
    await toggleOf(page, expiry.id).click();
    await expect(part(page, expiry.id, 'figures').locator('li')).toHaveCount(figures);
    await expect(part(page, expiry.id, 'figures').locator('li[data-key="figure:0"] [data-key="label"]')).toHaveText(state.scenes[0].real.figures[0].slot);
    await expect(part(page, expiry.id, 'rules').locator('li')).toHaveCount(state.scenes[0].real.rules.length);
    await expect(part(page, expiry.id, 'calls').locator('tbody tr')).toHaveCount(state.scenes[0].real.calls.length);
    await expect(part(page, expiry.id, 'kpi').locator('[data-key="none"]')).toHaveText(R1.realNoKpi);
  });
});

test.describe('the panel by keyboard', () => {
  test('Tab reaches the button, Enter and Space open and close it, the ring shows and focus stays on the button', async ({ page }) => {
    const { state } = scenes();
    const id = state.scenes[0].id;
    await open(page, { state: ['state-real'] });
    await expect(toggleOf(page, id)).toBeVisible();
    await page.evaluate(() => document.activeElement && document.activeElement.blur());
    await tabTo(page, `#game [data-key="scene:${id}"] button[data-key="real-toggle"]`);
    const button = toggleOf(page, id);
    const ringShows = () =>
      page.evaluate(() => {
        const probe = document.createElement('div');
        probe.style.color = getComputedStyle(document.documentElement).getPropertyValue('--color-warm').trim();
        document.body.append(probe);
        const warm = getComputedStyle(probe).color;
        probe.remove();
        return getComputedStyle(document.activeElement).boxShadow.includes(`${warm} 0px 0px 0px 3px`);
      });
    await expect.poll(ringShows, { message: 'the ring on the button after Tab' }).toBe(true);
    await page.keyboard.press('Enter');
    await expect(button).toHaveAttribute('aria-expanded', 'true');
    await expect(panelOf(page, id)).toBeVisible();
    await expect(button).toBeFocused();
    await expect.poll(ringShows, { message: 'the ring on the button with the panel open' }).toBe(true);
    await page.keyboard.press('Space');
    await expect(button).toHaveAttribute('aria-expanded', 'false');
    await expect(panelOf(page, id)).toHaveCount(0);
    await expect(button).toBeFocused();
    await page.keyboard.press('Space');
    await expect(panelOf(page, id)).toBeVisible();
    await page.keyboard.press('Enter');
    await expect(panelOf(page, id)).toHaveCount(0);
    await expect(button).toBeFocused();
  });

  test('three polls later the panel is still open, shows the new values, and the button still has focus', async ({ page }) => {
    const { state } = scenes();
    const id = state.scenes[0].id;
    const first = pendingState();
    const more = pendingState((s) => s.scenes[0].real.calls.push({ method: 'GET', path: '/api/SC/scdata/v1/probe-after-the-poll', status: 200, ms: 7.5 }));
    const serve = await open(page, { state: [{ body: first }] });
    await expect(toggleOf(page, id)).toBeVisible();
    await page.evaluate(() => document.activeElement && document.activeElement.blur());
    await tabTo(page, `#game [data-key="scene:${id}"] button[data-key="real-toggle"]`);
    await page.keyboard.press('Enter');
    await expect(panelOf(page, id)).toBeVisible();
    const polls = serve.count('state');
    await expect.poll(() => serve.count('state'), { message: 'three polls after the panel opened', timeout: 10000 }).toBeGreaterThanOrEqual(polls + 3);
    await expect(panelOf(page, id)).toBeVisible();
    await expect(toggleOf(page, id)).toBeFocused();
    await expect(toggleOf(page, id)).toHaveAttribute('aria-expanded', 'true');
    // a poll with one more call: the new row shows, the panel stays open and the focus does not move
    serve.set('state', [{ body: more }]);
    await expect(part(page, id, 'calls').locator('tbody tr')).toHaveCount(first.scenes[0].real.calls.length + 1);
    await expect(part(page, id, 'calls').locator('tbody td', { hasText: 'probe-after-the-poll' })).toHaveText('/api/SC/scdata/v1/probe-after-the-poll');
    await expect(toggleOf(page, id)).toBeFocused();
    await expect(panelOf(page, id)).toBeVisible();
  });
});

test.describe('reduced motion', () => {
  test.use({ reducedMotion: 'reduce' });

  test('the panel is all there at once and nothing animates', async ({ page }) => {
    const { state } = scenes();
    const id = state.scenes[0].id;
    await open(page, { state: ['state-real'] });
    await toggleOf(page, id).click();
    await expect(panelOf(page, id)).toBeVisible();
    for (const key of ['about', 'issue', 'kpi', 'figures', 'rules', 'calls', 'day-calls']) await expect(part(page, id, key)).toBeVisible();
    expect(await page.evaluate(() => document.getAnimations().length)).toBe(0);
    expect(await page.evaluate(() => document.documentElement.hasAttribute('data-motion'))).toBe(false);
  });
});
