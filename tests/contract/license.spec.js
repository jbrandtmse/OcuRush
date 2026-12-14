// AD-10: ten visitors keep license use at or below 4 units. Inside the stack's container (so that the ten visitors have ten source
// addresses, the worst case for a license that counts by address), tests/contract/visitors.sh seats visitor 1, who plays day 1, queues
// visitors 2 to 10, who poll and each try one advance (423), runs for 60 seconds and samples LUConsumed() every second and LUMaxConsumed() at
// the end, its own session included. Needs a stack at OCR_E2E_PROJECT (ci/e2e.sh). Only counts are printed.
import fs from 'node:fs';
import path from 'node:path';
import { test, expect } from '@playwright/test';
import { clearSeat, stackShell } from './stack.js';

const UNITS = 4;
const SECONDS = 60;

// The stack is left with no seat and no place (the content gate answers 423 on a stack with a seat held).
test.afterEach(() => clearSeat());

test('ten visitors, one playing and nine queued and polling, keep license use at or below four units', async ({}, testInfo) => {
  test.setTimeout(130000);
  clearSeat();
  const script = fs.readFileSync(path.join(import.meta.dirname, 'visitors.sh'), 'utf8');
  const out = stackShell(script, ['http://127.0.0.1:52773', String(SECONDS)], { timeout: 125000 });

  const visitors = /^visitors: seated=(\d+) queued=(\d+) refused=(\d+) outcome=(\d+) reads=(\d+)$/m.exec(out);
  const sampler = /^sampler: samples=(\d+) max=(\d+) peak=(\d+) keyunits=(\d+)$/m.exec(out);
  expect(visitors, 'the visitors line').not.toBeNull();
  expect(sampler, 'the sampler line').not.toBeNull();
  const [seated, queued, refused, outcome, reads] = visitors.slice(1).map(Number);
  const [samples, max, peak, keyUnits] = sampler.slice(1).map(Number);

  const line = `seated ${seated}, queued ${queued}, refused ${refused}, outcome ${outcome}, reads ${reads}; samples ${samples}, sampled max ${max}, peak ${peak}, key units ${keyUnits}`;
  console.log(`license: ${line}`);
  testInfo.annotations.push({ type: 'license-units', description: line });

  expect(seated).toBe(1);
  expect(queued).toBe(9);
  expect(refused).toBe(9);
  expect(outcome).toBe(1);
  expect(samples).toBeGreaterThanOrEqual(SECONDS - 10);
  expect(keyUnits).toBeGreaterThanOrEqual(UNITS);
  expect(max).toBeLessThanOrEqual(UNITS);
  expect(peak).toBeLessThanOrEqual(UNITS);
});
