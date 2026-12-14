// Commands in the stack the suite runs against: ci/e2e.sh sets OCR_E2E_PROJECT to the stack's compose project, and nothing here
// runs without it, so no command can reach another instance. An instance's output never reaches an error text: a seat token
// or a log row could be in it.
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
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

// The id of the running iris container of the stack under test (what ci/content-reload.sh takes as its container).
export function stackContainer() {
  const result = spawnSync('docker', ['compose', '-f', path.join(REPO, 'docker-compose.yml'), '-p', stackProject(), 'ps', '-q', 'iris'], { encoding: 'utf8', timeout: 30000 });
  const id = (result.stdout ?? '').trim().split('\n')[0];
  if (result.error || result.status !== 0 || !/^[0-9a-f]{12,64}$/.test(id)) throw new Error('the iris container of the stack was not found');
  return id;
}

// Runs ci/content-reload.sh on the host against the stack's container for <season> with OCR_CONTENT_DIR=<contentDir>; returns { status, out }
// (the script's standard output and error, which hold the installer's lines and the report and no credential).
export function reloadScript(season, contentDir) {
  const result = spawnSync('bash', [path.join(REPO, 'ci', 'content-reload.sh'), stackContainer(), season], {
    encoding: 'utf8',
    timeout: 330000,
    env: { ...process.env, OCR_CONTENT_DIR: contentDir },
  });
  return { status: result.status, out: `${result.stdout ?? ''}${result.stderr ?? ''}` };
}

// A temporary content folder that holds the repository's art-ids.json, weather/ and <season>/ (the pieces the script stages); returns its path.
export function copyContent(season) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'ocurush-content-'));
  for (const piece of ['art-ids.json', 'weather', season]) fs.cpSync(path.join(REPO, 'content', piece), path.join(dir, piece), { recursive: true });
  return dir;
}

// Reads the JSON file <file> of the folder <dir>, lets <change> edit it and writes it back.
export function editJson(dir, file, change) {
  const target = path.join(dir, file);
  const value = JSON.parse(fs.readFileSync(target, 'utf8'));
  change(value);
  fs.writeFileSync(target, JSON.stringify(value, null, 2));
}

// Removes a temporary content folder made by copyContent.
export function removeContent(dir) {
  fs.rmSync(dir, { recursive: true, force: true });
}

// What a reload that is refused must leave as it was: the run, the game's day, the dataset of the active season and a hash of the active season's record and copy, as one string.
export function reloadState() {
  const out = stackExec(
    'Set t="",r="^OcuRush.Season"\nFor  Set r=$Query(@r) Quit:r=""  Set t=t_r_"="_@r\n' +
      'Write "state:", ##class(OcuRush.Engine.Reset).Run(), "|", ##class(OcuRush.Store.Game).Current().Day, "|", ##class(OcuRush.Season.Active).Dataset(), "|", $System.Encryption.Base64Encode($System.Encryption.SHAHash(256, t)), !',
  );
  const state = /state:([^\s]+)/.exec(out)?.[1];
  if (!state) throw new Error('the state of the stack was not read');
  return state;
}

// Plays day 1 of the stack's game over HTTP as a new visitor and returns its seat token (kept by the caller; it is never printed).
export async function playDayOne(request) {
  const joined = await joinSeat(request);
  if (joined.status !== 200 || !joined.token) throw new Error(`the seat was not given (status ${joined.status})`);
  const res = await request.post('/ocurush/api/day/advance', { headers: seatHeader(joined.token) });
  if (res.status() !== 200) throw new Error(`the first day was not played (status ${res.status()})`);
  return joined.token;
}

// Gives up the seat of <token> over HTTP.
export async function leaveSeat(request, token) {
  const res = await request.delete('/ocurush/api/seat', { headers: seatHeader(token) });
  if (res.status() !== 200) throw new Error(`the seat was not given up (status ${res.status()})`);
}

// Loads the installed <season> again through ReloadContent, which puts the fixture back after a test changed the season, its rows or its copy; the seat must be empty.
export function restoreSeason(season) {
  const out = stackExec(`Set sc = ##class(OcuRush.Install.Installer).ReloadContent("${season}")\nWrite "restored:", $System.Status.IsOK(sc), !`, { timeout: 120000 });
  if (!out.includes('restored:1')) throw new Error(`the season ${season} was not restored from the installed folder`);
}
