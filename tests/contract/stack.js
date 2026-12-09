// Commands in the stack the suite runs against: ci/e2e.sh sets OCR_E2E_PROJECT to the stack's compose project, and nothing here
// runs without it, so no command can reach another instance. An instance's output never reaches an error text: a seat token
// or a log row could be in it.
import { spawnSync } from 'node:child_process';
import path from 'node:path';

const REPO = path.join(import.meta.dirname, '..', '..');
const PROJECT = /^ocr-[a-z0-9][a-z0-9-]*-[a-z0-9][a-z0-9-]*$/;

// The compose project of the stack under test; throws when the run was not started through ci/e2e.sh.
export function stackProject() {
  const project = process.env.OCR_E2E_PROJECT ?? '';
  if (!PROJECT.test(project)) throw new Error('OCR_E2E_PROJECT must name an ocr-<story-key>-<purpose> stack; run the suite through ci/e2e.sh');
  return project;
}

function compose(args, input, timeout) {
  const result = spawnSync('docker', ['compose', '-f', path.join(REPO, 'docker-compose.yml'), '-p', stackProject(), 'exec', '-T', 'iris', ...args], {
    input,
    encoding: 'utf8',
    timeout,
  });
  if (result.error || result.status !== 0) throw new Error(`a command in the stack ended with status ${result.status} (${result.error ? result.error.code : 'no error'})`);
  return result.stdout;
}

// Runs the ObjectScript lines of <script> in an iris session in namespace SC of the stack and returns what the session printed.
export function stackExec(script, { timeout = 60000 } = {}) {
  return compose(['iris', 'session', 'IRIS', '-U', 'SC'], `${script}\nHalt\n`, timeout);
}

// Runs <script> with bash in the stack (bash -s, so that nothing is copied into it) with the positional arguments <args>, and
// returns what it printed.
export function stackShell(script, args = [], { timeout = 300000 } = {}) {
  return compose(['bash', '-s', '--', ...args], script, timeout);
}

// Empties the seat, the queue and the token index of the stack, so that a test starts with nobody seated.
export function clearSeat() {
  const out = stackExec('Do ##class(OcuRush.Engine.Seat).Clear()\nWrite "seat-cleared:", ($Data(^OcuRush.Seat) = 0), !');
  if (!out.includes('seat-cleared:1')) throw new Error('the seat of the stack was not cleared');
}

// The run number of the stack's game. Throws when the session does not give one, so that no comparison of run numbers can pass on NaN.
export function runNumber() {
  const run = Number(/run:([0-9]+)/.exec(stackExec('Write "run:", ##class(OcuRush.Engine.Reset).Run(), !'))?.[1]);
  if (!Number.isInteger(run)) throw new Error('the run number of the stack was not read');
  return run;
}

// Joins the game over <request> (a Playwright APIRequestContext) with no token; returns { status, token, body }, token '' when none came.
export async function joinSeat(request) {
  const res = await request.post('/ocurush/api/seat');
  const body = await res.json().catch(() => null);
  return { status: res.status(), token: body && typeof body.token === 'string' ? body.token : '', body };
}

// The header of a request that carries <token>.
export const seatHeader = (token) => ({ 'X-OcuRush-Seat': token });
