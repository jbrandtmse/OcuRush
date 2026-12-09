// The state's shape, checked from outside the container (AD-9): the checker's own rules, every fixture of the
// browser specs, and the live replies of a fixture-3day season played through the API over HTTP. Needs a stack
// at OCR_BASE_URL. Failure messages hold counts and codes only.
import fs from 'node:fs';
import path from 'node:path';
import { test, expect } from '@playwright/test';
import { check, faultPaths, loadStateShape } from './shape.js';
import { clearSeat, joinSeat, seatHeader } from './stack.js';

const FIXTURES = path.join(import.meta.dirname, '..', 'e2e', 'fixtures');
const API_DOC = path.join(import.meta.dirname, '..', '..', 'docs', 'api.md');
const fixtureFiles = (prefix) => fs.readdirSync(FIXTURES).filter((f) => f.startsWith(prefix) && f.endsWith('.json')).sort();
const readFixture = (file) => JSON.parse(fs.readFileSync(path.join(FIXTURES, file), 'utf8'));
const documentedCodes = () => new Set([...fs.readFileSync(API_DOC, 'utf8').matchAll(/\| `[0-9]{3}` \| `([a-z-]+)` \|/g)].map((m) => m[1]));
const wellFormedError = (body) =>
  typeof body === 'object' && body !== null && typeof body.error === 'object' && body.error !== null &&
  typeof body.error.code === 'string' && body.error.code !== '' && typeof body.error.message === 'string' && body.error.message !== '';

const clone = (v) => JSON.parse(JSON.stringify(v));

test.describe('(a) the checker', () => {
  const schema = loadStateShape();
  const valid = () => clone(readFixture('state-scenes.json'));

  test('a valid state gives no fault', () => {
    expect(check(valid(), schema).length).toBe(0);
  });

  test('a missing required key is a fault', () => {
    const state = valid();
    delete state.game;
    const faults = check(state, schema);
    expect(faults.length).toBeGreaterThan(0);
    expect(faultPaths(faults)).toContain('$');
  });

  test('a wrong type is a fault', () => {
    const state = valid();
    state.game.day = 'one';
    const faults = check(state, schema);
    expect(faultPaths(faults)).toEqual(['$.game.day']);
  });

  test('a value outside an enum is a fault', () => {
    const state = valid();
    state.game.phase = 'nowhere';
    state.scenes[0].decision.productStatus = 'maybe';
    const faults = check(state, schema);
    expect(faultPaths(faults).sort()).toEqual(['$.game.phase', '$.scenes[0].decision.productStatus']);
  });

  test('an unknown keyword in the schema is a fault', () => {
    const odd = clone(schema);
    odd.properties.game.additionalProperties = false;
    odd.properties.scenes.items.properties.options.items.minLength = 1;
    const faults = check(valid(), odd);
    expect(faults.length).toBe(2);
  });

  test('a whole number is an integer and a fraction is not', () => {
    const state = valid();
    state.game.day = 2.5;
    expect(faultPaths(check(state, schema))).toEqual(['$.game.day']);
  });
});

test.describe('(b) the fixtures', () => {
  const schema = loadStateShape();

  test('there is a fixture for every phase and edge the specs render', () => {
    expect(fixtureFiles('state-').length).toBeGreaterThanOrEqual(13);
    expect(fixtureFiles('error-').length).toBeGreaterThanOrEqual(2);
  });

  for (const file of fixtureFiles('state-')) {
    test(`${file} fits the shape`, () => {
      expect(check(readFixture(file), schema).length).toBe(0);
    });
  }

  for (const file of fixtureFiles('error-')) {
    test(`${file} is a well-formed error with a documented code`, () => {
      const body = readFixture(file);
      expect(wellFormedError(body)).toBe(true);
      expect(documentedCodes().has(body.error.code)).toBe(true);
    });
  }
});

test.describe('(c) the live replies', () => {
  // The stack is left with no seat and no place, whatever the test did (the content gate answers 423 on a stack with a seat held).
  test.afterEach(() => clearSeat());

  test('a fixture-3day season played through the API fits the shape in every phase', async ({ request }) => {
    const schema = loadStateShape();
    const decisionSchema = schema.properties.scenes.items.properties.decision;
    const phases = new Set();
    const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

    // The test's own seat: the join starts the game, and every later request carries the token.
    clearSeat();
    const seat = await joinSeat(request);
    expect(seat.status).toBe(200);
    expect(check(seat.body.seat, schema.properties.seat).length).toBe(0);
    const headers = seatHeader(seat.token);
    const started = await request.post('/ocurush/api/game', { headers });
    expect(started.status()).toBe(200);

    async function read() {
      let res = await request.get('/ocurush/api/state', { headers });
      for (let i = 0; i < 20 && res.status() === 409 && (await res.json()).error?.code === 'busy'; i++) {
        await sleep(250);
        res = await request.get('/ocurush/api/state', { headers });
      }
      expect(res.status()).toBe(200);
      const body = await res.json();
      expect(check(body, schema).length).toBe(0);
      expect(body.seat).toEqual({ status: 'seated', position: null });
      phases.add(body.game.phase);
      return body;
    }
    async function readUntil(done, tries) {
      let body = await read();
      for (let i = 0; i < tries && !done(body); i++) {
        await sleep(250);
        body = await read();
      }
      expect(done(body)).toBe(true);
      return body;
    }

    let state = await read();
    expect(state.game.phase).toBe('dayStart');
    expect(state.game.day).toBe(0);

    let over = null;
    for (let day = 1; day <= 10 && over === null; day++) {
      // The advance right after a day's last choice may find the turn held by the product's confirmation of it (DW-105): busy is
      // answered plainly after about 5 seconds and nothing changed, so it is sent again, at most 10 times, 1 second apart.
      let advanced = await request.post('/ocurush/api/day/advance', { headers });
      for (let i = 0; i < 10 && advanced.status() === 409 && (await advanced.json()).error?.code === 'busy'; i++) {
        await sleep(1000);
        advanced = await request.post('/ocurush/api/day/advance', { headers });
      }
      if (advanced.status() === 409) {
        over = await advanced.json();
        break;
      }
      expect(advanced.status()).toBe(200);
      state = await readUntil((b) => b.game.phase !== 'dayStart', 60);
      expect(state.game.day).toBe(day);
      for (const scene of state.scenes.filter((s) => s.status === 'ready')) {
        const chosen = await request.post(`/ocurush/api/scenes/${encodeURIComponent(scene.id)}/choice`, {
          data: { option: scene.options[0].id },
          headers,
        });
        expect(chosen.status()).toBe(202);
        const answer = await chosen.json();
        expect(check(answer.decision, decisionSchema).length).toBe(0);
        expect(answer.decision.status).toBe('pending');
      }
      state = await readUntil((b) => b.game.phase === 'outcome' || b.game.phase === 'seasonEnd', 80);
      if (state.game.phase === 'seasonEnd') {
        state = await readUntil((b) => b.result !== null, 60);
        expect(state.result.lines.length).toBeGreaterThan(0);
      }
    }
    expect(over).not.toBeNull();
    expect(wellFormedError(over)).toBe(true);
    expect(over.error.code).toBe('season-over');
    expect(documentedCodes().has(over.error.code)).toBe(true);
    for (const phase of ['dayStart', 'scenes', 'outcome', 'seasonEnd']) expect(phases.has(phase)).toBe(true);
  });
});
