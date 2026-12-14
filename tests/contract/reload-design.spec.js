// ci/content-reload.sh with a changed design over a played game (Story 5.1, AC3, DW-54): the forecast quantity of the fixture goes from 60 to 61, so the old snapshot's reset
// comes first, the season's one generated row is replaced, the Season: line reports at most 30 seconds (AD-17), a new snapshot is taken for the new dataset, no game row is left and the
// play-through passes. Needs a stack at OCR_BASE_URL and OCR_E2E_PROJECT (ci/e2e.sh sets both). The test copies the repository's content pieces into a temporary folder, plays day 1
// over HTTP and, whatever it did, empties the seat and loads the installed fixture-3day again. A token is never printed.
import { test, expect } from '@playwright/test';
import { clearSeat, copyContent, editJson, leaveSeat, playDayOne, reloadScript, reloadState, removeContent, restoreSeason, stackExec } from './stack.js';

const SEASON = 'fixture-3day';
const ACTIVATION_SECONDS = 30;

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

test('a changed forecast quantity over a played day replaces the season row in at most 30 seconds, takes a new snapshot and passes the play-through', async ({ request }, testInfo) => {
  const token = await playDayOne(request);
  await leaveSeat(request, token);
  const before = reloadState();
  expect(before.split('|')[1]).toBe('1');
  editJson(content, `${SEASON}/season.json`, (season) => {
    season.design.forecasts[0].quantity = 61;
  });

  const { status, out } = reloadScript(SEASON, content);

  expect(status).toBe(0);
  const season = out.split('\n').map((line) => /^Season: fixture-3day active; loaded 1 generated row \(SC_Data\.DemandPlan 1\) in ([0-9]+(?:\.[0-9]+)?) s; dataset ([0-9a-f]{12})$/.exec(line)).find(Boolean);
  expect(season).toBeTruthy();
  const seconds = Number(season[1]);
  testInfo.annotations.push({ type: 'activation-seconds', description: String(seconds) });
  expect(seconds).toBeLessThanOrEqual(ACTIVATION_SECONDS);
  expect(out.split('\n').filter((line) => line.startsWith(`Snapshot: taken for dataset ${season[2]}`))).toHaveLength(1);
  expect(out.split('\n').filter((line) => /^content-reload:    result pass, games [0-9]+/.test(line))).toHaveLength(1);
  const playSeconds = out.match(/^Game: new game, run [0-9]+, day 0 \([0-9-]+\) in ([0-9.]+) s$/m);
  testInfo.annotations.push({ type: 'reload-new-game-seconds', description: playSeconds ? playSeconds[1] : 'none' });
  const after = reloadState().split('|');
  expect(after[2]).not.toBe(before.split('|')[2]);
  expect(after[2].slice(0, 12)).toBe(season[2]);
  expect(after[1]).toBe('0');
  const left = /ocr:([0-9]+)\|match:([01])/.exec(
    stackExec(
      'Do ##class(OcuRush.Product.Dataset).KitTableCounts(##class(OcuRush.Install.Kit).Tables(), .c, "", "OCR-")\nSet s = 0, t = ""\nFor  Set t = $Order(c(t)) Quit:t=""  Set s = s + c(t)\n' +
        'Write "ocr:", s, "|match:", ##class(OcuRush.Engine.Snapshot).Matches(##class(OcuRush.Season.Active).Dataset()), !',
    ),
  );
  expect(left ? `${left[1]}|${left[2]}` : 'none').toBe('0|1');
});
