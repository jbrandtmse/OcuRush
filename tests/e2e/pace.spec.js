// The page's pace against the proxy sample's API limit (DW-276, D1), live: a seated page plays a new game, Next day, every option of the day as soon as it
// is enabled, Next day, and every option again, as fast as its controls allow. The page's own fetch is timed when the page makes it, for each request under
// /ocurush/api/ except /seat and lots/next (those have limits of their own). The times are replayed through nginx's leaky bucket with the rate and the burst that
// deploy/nginx-ocurush.conf gives the zone ocurush_api, read from the file, and no request may be refused. The peak count in any second and the read count are
// printed, and the peak must stay within the worst second that D1 gives (4 reads and 5 actions: 9). The seat is put back (emptied) after the test.
import fs from 'node:fs';
import path from 'node:path';
import { test, expect, advanceUntilNotBusy, enabledOptions, newGameButton, sleep } from './support.js';
import { clearSeat } from '../contract/stack.js';

const CONF = path.join(import.meta.dirname, '..', '..', 'deploy', 'nginx-ocurush.conf');

// The rate (requests a second) and the burst of the zone ocurush_api, read from the proxy sample.
function limitOfTheConf() {
  const text = fs.readFileSync(CONF, 'utf8');
  const rate = /^limit_req_zone \$binary_remote_addr zone=ocurush_api:[0-9]+m rate=([0-9]+)r\/s;/m.exec(text);
  const burst = /^\s*limit_req zone=ocurush_api burst=([0-9]+) nodelay;/m.exec(text);
  if (!rate || !burst) throw new Error('the conf holds no zone ocurush_api with a rate and a burst');
  return { rate: Number(rate[1]), burst: Number(burst[1]) };
}

// nginx's limit_req with nodelay, in milli-requests: a request is refused when the excess it would leave is above the burst; a refused request changes nothing.
// <times> are the times of the requests in milliseconds, in order. Returns the count refused and the greatest excess an accepted request left, in requests.
function replay(times, rate, burst) {
  let excess = 0;
  let last = null;
  let refused = 0;
  let peak = 0;
  for (const t of times) {
    if (last === null) {
      last = t;
      continue;
    }
    const ms = Math.max(t - last, -60000);
    const next = Math.max(0, excess - rate * ms + 1000);
    if (next > burst * 1000) {
      refused += 1;
      continue;
    }
    excess = next;
    last = t;
    peak = Math.max(peak, excess / 1000);
  }
  return { refused, peakExcess: peak };
}

// The greatest number of the times that fall in one window of <windowMs> milliseconds.
function busiestWindow(times, windowMs = 1000) {
  const sorted = [...times].sort((a, b) => a - b);
  let best = 0;
  let from = 0;
  for (let to = 0; to < sorted.length; to++) {
    while (sorted[to] - sorted[from] >= windowMs) from += 1;
    best = Math.max(best, to - from + 1);
  }
  return best;
}

test.afterEach(() => {
  clearSeat();
});

test('a seated page that plays two days as fast as its controls allow stays inside the API limit of the proxy sample', async ({ page }) => {
  test.setTimeout(240000);
  const { rate, burst } = limitOfTheConf();

  // The replay reads the zone the way nginx does: a burst of 21 at once is accepted and the 22nd refused, 10 a second keeps the bucket where it is, and 20 a second fills it.
  expect(replay(Array(21).fill(0), 10, 20).refused, 'a burst of 21 at once').toBe(0);
  expect(replay(Array(22).fill(0), 10, 20).refused, 'a burst of 22 at once').toBe(1);
  expect(replay(Array.from({ length: 100 }, (_, i) => i * 100), 10, 20).refused, '10 a second').toBe(0);
  expect(replay(Array.from({ length: 100 }, (_, i) => i * 50), 10, 20).refused, '20 a second').toBeGreaterThan(0);
  expect(busiestWindow([0, 100, 999, 1000, 1100]), 'the busiest second of five times').toBe(3);

  clearSeat();

  // The time and the route of every API request the page makes, taken in the page when it calls fetch.
  await page.addInitScript(() => {
    window.__ocrApi = [];
    const original = window.fetch.bind(window);
    window.fetch = (input, init) => {
      const url = new URL(typeof input === 'string' ? input : input.url, location.href);
      window.__ocrApi.push({ t: performance.now(), method: (init && init.method) || 'GET', path: url.pathname });
      return original(input, init);
    };
  });
  const latest = { day: null, phase: null };
  page.on('response', async (r) => {
    if (r.request().method() !== 'GET' || new URL(r.url()).pathname !== '/ocurush/api/state') return;
    try {
      const body = await r.json();
      latest.day = body.game.day;
      latest.phase = body.game.phase;
    } catch {
      // an answer that holds no game (a seat that ended) leaves the last values
    }
  });

  await page.goto('/ocurush/');
  await expect(newGameButton(page)).toBeVisible();
  await expect.poll(() => latest.phase, { timeout: 30000 }).not.toBeNull();

  // New game.
  const started = page.waitForResponse((r) => r.request().method() === 'POST' && new URL(r.url()).pathname === '/ocurush/api/game', { timeout: 60000 });
  await newGameButton(page).click();
  expect((await started).status(), 'the New game answer').toBe(200);
  await expect.poll(() => latest.day === 0 && latest.phase === 'dayStart', { timeout: 60000 }).toBe(true);

  // Two days: Next day, then every option of every scene as soon as it can be chosen.
  const chosen = [];
  for (const day of [1, 2]) {
    await advanceUntilNotBusy(page);
    const seen = new Set();
    const deadline = Date.now() + 120000;
    while (Date.now() < deadline) {
      const ready = await enabledOptions(page).evaluateAll((els) => els.map((e) => e.getAttribute('data-scene')));
      for (const id of new Set(ready)) {
        if (seen.has(id)) continue;
        seen.add(id);
        await page.locator(`#game button[data-option][data-scene="${id}"]:not([aria-disabled="true"])`).first().click({ timeout: 5000 }).catch(() => seen.delete(id));
      }
      if (seen.size > 0 && latest.day === day && latest.phase === 'outcome') break;
      await sleep(40);
    }
    expect(latest.day === day && latest.phase === 'outcome', `day ${day} reached its outcome (day ${latest.day}, phase ${latest.phase})`).toBe(true);
    chosen.push(seen.size);
  }

  // The requests under /ocurush/api/ that the seat and lots zones do not take.
  const all = await page.evaluate(() => window.__ocrApi);
  const counted = all.filter((r) => r.path.startsWith('/ocurush/api/') && r.path !== '/ocurush/api/seat' && !r.path.startsWith('/ocurush/api/lots/next/'));
  const times = counted.map((r) => r.t);
  const reads = counted.filter((r) => r.method === 'GET' && r.path === '/ocurush/api/state').length;
  const actions = counted.length - reads;
  const peak = busiestWindow(times);
  const result = replay(times, rate, burst);
  const line = `pace: ${counted.length} requests (${reads} reads, ${actions} actions), peak ${peak} in any 1-s window, replayed through rate=${rate}r/s burst=${burst} nodelay: ${result.refused} refused, greatest excess ${result.peakExcess.toFixed(2)} of ${burst}`;
  console.log(line);
  test.info().annotations.push({ type: 'pace', description: line });

  expect(chosen.every((n) => n >= 1), `each day had a scene to choose (${chosen.join(',')})`).toBe(true);
  expect(reads, 'the page read the state while it played').toBeGreaterThanOrEqual(10);
  expect(result.refused, line).toBe(0);
  // The pace the conf's comment and docs/handoff/demo-deploy.md state: a seated page reads at most 4 times a second (every 250 ms) and has at most 5 actions in flight, so its worst second is 9.
  expect(peak, line).toBeLessThanOrEqual(9);
});
