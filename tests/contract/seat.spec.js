// The seat and the queue over real HTTP as the unauthenticated web user (AD-10): the join, the queue, the 423 and its place, the queue
// view and its shape, the 503 at the 21st, the hand over after a give-up (the next player reads day 0 of a new run), and the 30 seconds a failed handover waits before it is tried again. Needs a stack at
// OCR_BASE_URL and OCR_E2E_PROJECT (ci/e2e.sh sets both). Every test empties the seat first. A token is never printed: a failure message
// holds counts and codes only.
import { test, expect } from '@playwright/test';
import { check, loadStateShape } from './shape.js';
import { clearSeat, joinSeat, seatHeader, stackExec, runNumber } from './stack.js';
import { sleep } from '../e2e/support.js';

const TOKEN = /^[A-Za-z0-9_-]{43}$/;
const MUTATING = [
  ['POST', '/ocurush/api/game', undefined],
  ['POST', '/ocurush/api/day/advance', undefined],
  ['POST', '/ocurush/api/scenes/OCR-1-D1-expiry-1/choice', { option: 'x' }],
];

const hasCrossOriginHeader = (res) => Object.keys(res.headers()).some((name) => name.startsWith('access-control-') || name === 'set-cookie');

async function stateOf(request, token) {
  let res = await request.get('/ocurush/api/state', { headers: seatHeader(token) });
  for (let i = 0; i < 20 && res.status() === 409 && (await res.json()).error?.code === 'busy'; i++) {
    await sleep(250);
    res = await request.get('/ocurush/api/state', { headers: seatHeader(token) });
  }
  return { status: res.status(), body: await res.json() };
}

// A reset whose starting snapshot holds another registry signature fails before it changes anything, which is how a test makes a handover
// fail and then work again. breakSignature appends BROKEN to the stored signature; restoreSignature removes it, so the value that comes
// back is the exact one that was there, and it does nothing when the signature is not broken.
const BROKEN = '-broken';

function breakSignature() {
  const out = stackExec(`Set ^OcuRush.Snapshot("signature") = ^OcuRush.Snapshot("signature") _ "${BROKEN}"\nWrite "sig-broken:", ($Extract(^OcuRush.Snapshot("signature"), *-${BROKEN.length - 1}, *) = "${BROKEN}"), !`);
  if (!out.includes('sig-broken:1')) throw new Error('the snapshot signature was not broken');
}

function restoreSignature() {
  const out = stackExec(
    `Set sig = $Get(^OcuRush.Snapshot("signature"))\nIf $Extract(sig, *-${BROKEN.length - 1}, *) = "${BROKEN}" Set ^OcuRush.Snapshot("signature") = $Extract(sig, 1, $Length(sig) - ${BROKEN.length})\nWrite "sig-restored:", ($Extract($Get(^OcuRush.Snapshot("signature")), *-${BROKEN.length - 1}, *) '= "${BROKEN}"), !`,
  );
  if (!out.includes('sig-restored:1')) throw new Error('the snapshot signature was not put back');
}

// The number of engine log rows whose source is the handover.
function handoverRows() {
  const out = stackExec('Set rs = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Engine.Log WHERE Source = ?", "OcuRush.Engine.Seat:Handover")\nDo rs.%Next()\nWrite "rows:", rs.%GetData(1), !');
  return Number(/rows:([0-9]+)/.exec(out)?.[1]);
}

// Moves the times of the seat, the places and the retry stamp of the stack back by <seconds>.
const ageSeat = (seconds) => stackExec(`Do ##class(OcuRush.Engine.Seat).Age(${seconds})`);

test.describe('the seat and the queue', () => {
  test.beforeEach(() => clearSeat());
  // The stack is left with its signature put back and with no seat and no place, whatever the test did (the content gate answers 423 on a stack with a seat held).
  test.afterEach(() => restoreSignature());
  test.afterEach(() => clearSeat());

  test('the first visitor gets a token and the seat, the second a place at 1, and the second is refused the three routes with its place', async ({ request }) => {
    const a = await joinSeat(request);
    expect(a.status).toBe(200);
    expect(TOKEN.test(a.token)).toBe(true);
    expect(a.body.seat).toEqual({ status: 'seated', position: null, idleNotice: null });

    const b = await joinSeat(request);
    expect(b.status).toBe(200);
    expect(TOKEN.test(b.token)).toBe(true);
    expect(b.token).not.toBe(a.token);
    expect(b.body.seat).toEqual({ status: 'queued', position: 1 });

    for (const [method, url, data] of MUTATING) {
      const res = await request.fetch(url, { method, data, headers: seatHeader(b.token) });
      expect(res.status()).toBe(423);
      expect(hasCrossOriginHeader(res)).toBe(false);
      const body = await res.json();
      expect(Object.keys(body)).toEqual(['error']);
      expect(Object.keys(body.error)).toEqual(['code', 'message', 'position']);
      expect(body.error.code).toBe('not-seated');
      expect(body.error.position).toBe(1);
    }
    const none = await request.post('/ocurush/api/day/advance', { headers: seatHeader('not-a-token') });
    expect(none.status()).toBe(423);
    expect((await none.json()).error.position).toBeNull();

    // a join with a token that is live changes nothing
    const again = await request.post('/ocurush/api/seat', { headers: seatHeader(b.token) });
    expect(again.status()).toBe(200);
    expect(await again.json()).toEqual({ seat: { status: 'queued', position: 1 } });
  });

  test('the queue view fits the shape file, holds no scene and nothing of the seated game, and the seated read is the game', async ({ request }) => {
    const schema = loadStateShape();
    const a = await joinSeat(request);
    const b = await joinSeat(request);
    expect((await request.post('/ocurush/api/day/advance', { headers: seatHeader(a.token) })).status()).toBe(200);

    const own = await stateOf(request, a.token);
    expect(own.status).toBe(200);
    expect(check(own.body, schema).length).toBe(0);
    expect(own.body.seat).toEqual({ status: 'seated', position: null, idleNotice: null });
    expect(own.body.game.day).toBe(1);

    const view = await stateOf(request, b.token);
    expect(view.status).toBe(200);
    expect(check(view.body, schema).length).toBe(0);
    expect(view.body.seat).toEqual({ status: 'queued', position: 1 });
    expect(view.body.game.phase).toBe('queue');
    expect(view.body.game.day).toBe(0);
    expect(view.body.game.season).toBe(own.body.game.season);
    expect(view.body.scenes).toEqual([]);
    for (const key of ['board', 'result', 'weather', 'overnight', 'dashboard']) expect(view.body[key]).toBeNull();
    expect(JSON.stringify(view.body)).not.toContain('OCR-');

    const nobody = await request.get('/ocurush/api/state');
    expect(nobody.status()).toBe(200);
    const nobodyBody = await nobody.json();
    expect(check(nobodyBody, schema).length).toBe(0);
    expect(nobodyBody.seat).toEqual({ status: 'none', position: null });
    expect(nobodyBody.game.phase).toBe('queue');
  });

  test('the 21st visitor to wait is answered 503 queue-full, and the lots and health routes need no seat', async ({ request }) => {
    const a = await joinSeat(request);
    expect(a.status).toBe(200);
    const tokens = [];
    for (let i = 1; i <= 20; i++) {
      const joined = await joinSeat(request);
      expect(joined.status).toBe(200);
      expect(joined.body.seat).toEqual({ status: 'queued', position: i });
      tokens.push(joined.token);
    }
    const full = await request.post('/ocurush/api/seat');
    expect(full.status()).toBe(503);
    expect(hasCrossOriginHeader(full)).toBe(false);
    expect(await full.json()).toEqual({ error: { code: 'queue-full', message: 'The queue is full. Try again later.' } });
    const view = await stateOf(request, tokens[19]);
    expect(view.body.seat).toEqual({ status: 'queued', position: 20 });

    expect((await request.get('/ocurush/api/lots/next/PART010')).status()).toBe(200);
    expect((await request.get('/ocurush/api/health')).status()).toBe(200);
  });

  test('giving up hands the seat to the next visitor, who reads day 0 of a new run', async ({ request }) => {
    const a = await joinSeat(request);
    const b = await joinSeat(request);
    const headersA = seatHeader(a.token);
    const headersB = seatHeader(b.token);

    const game = await request.post('/ocurush/api/game', { headers: headersA });
    expect(game.status()).toBe(200);
    const run = (await game.json()).run;
    expect((await request.post('/ocurush/api/day/advance', { headers: headersA })).status()).toBe(200);
    let day = await stateOf(request, a.token);
    for (let i = 0; i < 60 && day.body.scenes.length === 0; i++) {
      await sleep(250);
      day = await stateOf(request, a.token);
    }
    expect(day.body.scenes.length).toBeGreaterThan(0);
    expect(day.body.scenes.every((s) => s.id.startsWith(`OCR-${run}-`))).toBe(true);

    const left = await request.delete('/ocurush/api/seat', { headers: headersA });
    expect(left.status()).toBe(200);
    expect(await left.json()).toEqual({ seat: { status: 'none', position: null } });

    const next = await stateOf(request, b.token);
    expect(next.status).toBe(200);
    expect(next.body.seat).toEqual({ status: 'seated', position: null, idleNotice: null });
    expect(next.body.game.day).toBe(0);
    expect(next.body.game.phase).toBe('dayStart');
    expect(next.body.scenes).toEqual([]);

    // the new player's day belongs to a later run
    expect((await request.post('/ocurush/api/day/advance', { headers: headersB })).status()).toBe(200);
    let theirs = await stateOf(request, b.token);
    for (let i = 0; i < 60 && theirs.body.scenes.length === 0; i++) {
      await sleep(250);
      theirs = await stateOf(request, b.token);
    }
    expect(theirs.body.scenes.length).toBeGreaterThan(0);
    expect(theirs.body.scenes.every((s) => s.id.startsWith(`OCR-${run + 1}-`))).toBe(true);

    // the one who gave up holds nothing
    const gone = await stateOf(request, a.token);
    expect(gone.body.seat).toEqual({ status: 'none', position: null });
    expect((await request.post('/ocurush/api/day/advance', { headers: headersA })).status()).toBe(423);
  });

  test('a failed handover is not tried again for 30 seconds: the polls get the queue and write no row, then one request tries again', async ({ request }) => {
    const queued = { status: 'queued', position: 1 };
    const run = runNumber();
    const base = handoverRows();
    breakSignature();
    const b = await joinSeat(request);
    expect(b.status).toBe(200);
    expect(b.body.seat).toEqual(queued);
    expect(handoverRows() - base).toBe(1);

    for (let i = 0; i < 3; i++) {
      const view = await stateOf(request, b.token);
      expect(view.status).toBe(200);
      expect(view.body.seat).toEqual(queued);
      expect(view.body.game.phase).toBe('queue');
      expect(view.body.game.day).toBe(0);
    }
    expect(handoverRows() - base).toBe(1);
    expect(runNumber()).toBe(run);

    ageSeat(31);
    expect((await stateOf(request, b.token)).body.seat).toEqual(queued);
    expect(handoverRows() - base).toBe(2);

    restoreSignature();
    expect((await stateOf(request, b.token)).body.seat).toEqual(queued);
    expect(handoverRows() - base).toBe(2);
    expect(runNumber()).toBe(run);

    ageSeat(31);
    const seated = await stateOf(request, b.token);
    expect(seated.body.seat).toEqual({ status: 'seated', position: null, idleNotice: null });
    expect(seated.body.game.day).toBe(0);
    expect(seated.body.game.phase).toBe('dayStart');
    expect(runNumber()).toBe(run + 1);
    expect(handoverRows() - base).toBe(2);
  });
});
