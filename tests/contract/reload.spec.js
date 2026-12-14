// ci/content-reload.sh against the stack under test (Story 5.1, AC1, AC2, AC5): content with a loader fault is refused with one fault line that names the file and the
// JSON path and changes nothing; a player who holds the seat refuses the reload and keeps the seat; an edited scene text and humidity threshold are loaded with the dataset kept,
// the game at day 0 and a play-through that passes. Needs a stack at OCR_BASE_URL and OCR_E2E_PROJECT (ci/e2e.sh sets both). Each test copies the repository's content pieces into a
// temporary folder, plays day 1 over HTTP, and, whatever it did, empties the seat and loads the installed fixture-3day again. A token is never printed.
import { test, expect } from '@playwright/test';
import { clearSeat, copyContent, editJson, leaveSeat, playDayOne, reloadScript, reloadState, removeContent, restoreSeason, seatHeader, stackExec } from './stack.js';

const SEASON = 'fixture-3day';
const SCENE = `${SEASON}/scenes/expiry-whole-lot.json`;
const EDIT = 'The recommendation was edited and holds no digit';

let content = '';

test.beforeEach(() => {
  test.setTimeout(140000);
  clearSeat();
  content = copyContent(SEASON);
});

test.afterEach(() => {
  clearSeat();
  removeContent(content);
  restoreSeason(SEASON);
});

const lines = (out, pattern) => out.split('\n').filter((line) => pattern.test(line));
// The value an instance command wrote after <label>: (an instance's output never reaches an assertion's text).
const valueOf = (label, command) => new RegExp(`${label}:(\\S*)`).exec(stackExec(command))?.[1] ?? 'none';
const COPY_LENGTH = 'Write "copy:", $Length(^OcuRush.Season("season")), !';
const editedCommand = (text) => `Set f = 0, n = ""\nFor  Set n = $Order(^OcuRush.Season("scene", n)) Quit:n=""  If ^OcuRush.Season("scene", n) [ "${text}" Set f = 1\nWrite "edited:", f, !`;

test.describe('ci/content-reload.sh', () => {
  test('content with a digit in a recommendation is refused with its file and path, and nothing changes', async ({ request }) => {
    const token = await playDayOne(request);
    await leaveSeat(request, token);
    const before = reloadState();
    const copy = valueOf('copy', COPY_LENGTH);
    expect(copy).toMatch(/^[0-9]+$/);
    editJson(content, SCENE, (scene) => {
      scene.recommendation = `${scene.recommendation} 7`;
    });

    const { status, out } = reloadScript(SEASON, content);

    expect(status).toBe(1);
    expect(lines(out, /^Reload: fault fixture-3day\/scenes\/expiry-whole-lot\.json \$\.recommendation: /)).toHaveLength(1);
    expect(lines(out, /^content-reload: fault: /).length).toBeGreaterThan(0);
    expect(lines(out, /^content-reload:    result refused/)).toHaveLength(1);
    expect(reloadState()).toBe(before);
    expect(valueOf('copy', COPY_LENGTH)).toBe(copy);
    expect(before.split('|')[1]).toBe('1');
  });

  test('a player who holds the seat refuses the reload, and the seat, the game and the rows are kept', async ({ request }) => {
    const token = await playDayOne(request);
    const before = reloadState();
    editJson(content, SCENE, (scene) => {
      scene.recommendation = EDIT;
    });

    const { status, out } = reloadScript(SEASON, content);

    expect(status).toBe(1);
    expect(out.includes('The seat is held by a player, so the season fixture-3day was not reloaded and nothing was changed. The player can give up the seat, or it ends after its idle time; then run the reload again.')).toBe(true);
    expect(reloadState()).toBe(before);
    const read = await request.get('/ocurush/api/state', { headers: seatHeader(token) });
    expect(read.status()).toBe(200);
    expect((await read.json()).seat).toEqual({ status: 'seated', position: null, idleNotice: null });
    expect(valueOf('edited', editedCommand(EDIT))).toBe('0');
  });

  test('an edited scene text and humidity threshold are loaded with the dataset kept, the game at day 0 and a passing play-through', async ({ request }) => {
    const token = await playDayOne(request);
    await leaveSeat(request, token);
    const before = reloadState();
    editJson(content, SCENE, (scene) => {
      scene.recommendation = EDIT;
    });
    editJson(content, `${SEASON}/season.json`, (season) => {
      season.rules.humidity.threshold = 87;
    });

    const { status, out } = reloadScript(SEASON, content);

    expect(status).toBe(0);
    expect(lines(out, new RegExp(`^Reload: ${SEASON}: scenes and rules loaded; dataset [0-9a-f]{12} unchanged$`))).toHaveLength(1);
    expect(lines(out, /^Season: /)).toHaveLength(0);
    expect(lines(out, /^content-reload:    result pass, games [0-9]+/)).toHaveLength(1);
    expect(lines(out, /^content-reload: PASS /)).toHaveLength(1);
    const after = reloadState().split('|');
    expect(after[1]).toBe('0');
    expect(after[2]).toBe(before.split('|')[2]);
    expect(valueOf('edited', editedCommand(EDIT))).toBe('1');
    expect(valueOf('threshold', 'Set sc = ##class(OcuRush.Season.Active).Copy(.s)\nWrite "threshold:", s.rules.humidity.threshold, !')).toBe('87');
  });
});
