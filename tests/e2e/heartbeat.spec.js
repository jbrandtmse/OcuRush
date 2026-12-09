// The heartbeat, live (AC1, DW-167): with someone waiting and the waiting limit lowered to 40 s on this stack, a seated, visible page that
// only reads a scene keeps the seat for 75 s, because it reads the state when 30 s have passed since its last request. The limit is put back
// whatever happens. Failure messages hold counts and codes only: a seat token is read with page.evaluate and never printed.
import { test, expect, R1 } from './support.js';
import { clearSeat, seatHeader, stackExec } from '../contract/stack.js';

const KEY = 'seatIdleWaitingSeconds';
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

// The value stored under the key on the stack, or null when there is none.
function stored() {
  const out = stackExec(`Write "has:", $Data(^OcuRush.Config("${KEY}")), "|", $Get(^OcuRush.Config("${KEY}")), "|", !`);
  const m = /has:([0-9]+)\|([0-9]*)\|/.exec(out);
  if (!m) throw new Error('the stored limit could not be read');
  return m[1] === '0' ? null : m[2];
}
function setLimit(value) {
  if (value !== null && !/^[0-9]+$/.test(value)) throw new Error('the limit to store is not a whole number');
  stackExec(value === null ? `Kill ^OcuRush.Config("${KEY}")` : `Do ##class(OcuRush.Engine.Config).Put("${KEY}", ${value})`);
}

test('the heartbeat keeps the seat for 75 s while someone waits and the waiting limit is 40 s', async ({ page, browser, baseURL, request }) => {
  test.setTimeout(140000);
  clearSeat();
  const saved = stored();
  const other = await browser.newContext({ baseURL });
  try {
    setLimit('40');
    const a = page;
    const b = await other.newPage();
    const nextDay = a.locator('#game button[data-key="next-day"]');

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
    await b.goto('/ocurush/');
    await expect(b.locator('#seat [data-key="seat:line"]')).toHaveText(`${R1.queued} 1`);

    // A stays visible and quiet for 75 s; its state reads are timed from the moment the scene is open.
    const reads = [];
    a.on('request', (r) => {
      if (r.method() === 'GET' && new URL(r.url()).pathname === '/ocurush/api/state') reads.push(Date.now());
    });
    expect(await a.evaluate(() => document.visibilityState)).toBe('visible');
    await sleep(75000);
    const gaps = reads.slice(1).map((t, i) => t - reads[i]);
    test.info().annotations.push({ type: 'heartbeat-reads-and-gaps-ms', description: `${reads.length}: ${gaps.join(',')}` });
    expect(reads.length).toBeGreaterThanOrEqual(2);
    expect(Math.min(...gaps)).toBeGreaterThanOrEqual(29000);

    // The seat is still A's and the place still B's.
    const tokenA = await a.evaluate(() => sessionStorage.getItem('ocurush.seat'));
    const tokenB = await b.evaluate(() => sessionStorage.getItem('ocurush.seat'));
    const read = async (token) => (await request.get('/ocurush/api/state', { headers: seatHeader(token) })).json();
    expect((await read(tokenA)).seat.status).toBe('seated');
    expect((await read(tokenB)).seat).toEqual({ status: 'queued', position: 1 });
  } finally {
    await other.close();
    setLimit(saved);
    clearSeat();
  }
});
