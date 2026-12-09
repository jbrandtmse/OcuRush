// The heartbeat, live (AC1, DW-167): with someone waiting and the waiting limit lowered to 40 s on this stack, a seated, visible page that
// only reads a scene keeps the seat for 75 s, because it reads the state when 30 s have passed since its last request. The limit is read
// back before the wait, and put back after the test whatever happens (afterEach). Failure messages hold counts and codes only: a seat
// token is read with page.evaluate and never printed.
import { test, expect, R1, openOnScene } from './support.js';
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
// The waiting limit the seat's idle rule uses now, in seconds, or null when it could not be read.
function limitInForce() {
  const m = /limit:([0-9]+)\|/.exec(stackExec('Write "limit:", ##class(OcuRush.Engine.Config).SeatIdleWaiting(), "|", !'));
  return m ? Number(m[1]) : null;
}

// The stored limit before the test (undefined until it was read); put back after the test, also after a timeout.
let saved;
test.afterEach(() => {
  try {
    if (saved !== undefined) setLimit(saved);
  } finally {
    saved = undefined;
    clearSeat();
  }
});

test('the heartbeat keeps the seat for 75 s while someone waits and the waiting limit is 40 s', async ({ page, browser, baseURL, request }) => {
  test.setTimeout(140000);
  clearSeat();
  saved = stored();
  const other = await browser.newContext({ baseURL });
  try {
    setLimit('40');
    expect(limitInForce()).toBe(40);
    const a = page;
    const b = await other.newPage();

    await openOnScene(a);
    await b.goto('/ocurush/');
    await expect(b.locator('#seat [data-key="seat:line"]')).toHaveText(`${R1.queued} 1`);

    // A stays visible and quiet for 75 s; its state reads are timed from the moment the scene is open.
    const reads = [];
    a.on('request', (r) => {
      if (r.method() === 'GET' && new URL(r.url()).pathname === '/ocurush/api/state') reads.push(Date.now());
    });
    expect(await a.evaluate(() => document.visibilityState)).toBe('visible');
    await sleep(75000);
    const seen = reads.slice();

    // The seat is still A's and the place still B's: with the limit at 40 s, a page that sent nothing would have lost the seat.
    const tokenA = await a.evaluate(() => sessionStorage.getItem('ocurush.seat'));
    const tokenB = await b.evaluate(() => sessionStorage.getItem('ocurush.seat'));
    const read = async (token) => (await request.get('/ocurush/api/state', { headers: seatHeader(token) })).json();
    expect((await read(tokenA)).seat.status).toBe('seated');
    expect((await read(tokenB)).seat).toEqual({ status: 'queued', position: 1 });

    // A kept it by its heartbeat: at least two state reads in the 75 s, none closer than 29 s.
    const gaps = seen.slice(1).map((t, i) => t - seen[i]);
    test.info().annotations.push({ type: 'heartbeat-reads-and-gaps-ms', description: `${seen.length}: ${gaps.join(',')}` });
    expect(seen.length).toBeGreaterThanOrEqual(2);
    expect(Math.min(...gaps)).toBeGreaterThanOrEqual(29000);
  } finally {
    await other.close();
  }
});
