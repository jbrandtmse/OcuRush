---
title: 'Story 7.2: The "What is real here" panel'
type: 'feature'
created: '2026-12-12'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/docs/handoff/platform-facts.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-7-context.md'
warnings: [oversized, multiple-goals]
deferred: []
---

<intent-contract>

## Intent

**Problem:** `GET /state` already says what the product holds behind each scene (`real`), but the page shows none of it, so a judge cannot see that the product is not a prop. The block lacks names for its figures and the list of game rules, and it loses the product reads of a later effect on the day they run (DW-156). Separately, a new game or a seat handover that starts up to about 20 s after the last choice can fail after 10 s and leave the game on "The last reset did not finish" (DW-230).

**Approach:** Add the missing keys on the server and show the whole block in a panel that each scene opens with a button. Fix DW-230 at its measured cause: the scene process waits for the product's completion in OcuRush's own code, which a reset can end, and calls the product's action-status report only when the report can answer at once. The reset retries a process that is still blocked, so it succeeds in that case too.

## Boundaries & Constraints

**Always:**
- **The server says it, the page shows it (AD-8, AD-9).** The page prints values, sources, calls, rule texts and the product's own status words as the reply holds them. It computes, rounds, sorts, filters and rewords nothing. New state keys are additions only: `real.rules`, `real.figures[].label`, and the optional `asOf` of a figure and of `real.kpi`.
- **`asOf`.** It is the real date (`YYYY-MM-DD`, UTC) and is present only on a value that the product computes from the real clock. The server decides it from one declared mark in `OcuRush.Install.KpiDefinitions`. The page shows it as `computed by the product as of <date>`.
- **Game rules** are filled from the active season's content or the engine's parameter, never typed as a number in a text, and are always labeled as game rules.
- **The call log keeps its meaning (DW-156).** A later effect's rows keep the original scene's `eventUid` and the due day. Only the state's selection of `dayCalls` changes.
- **The scene process still makes the report.** `WorkflowActionStatus` is called from `OcuRush.Production.SceneProcess.OnResponse`, through `OcuRush.Product.Analysis.ReportAction`, after the effects are committed and outside the world lock. The process never reads the issue from the product while `productStatus` is not final (AD-3): it watches the store's `IssueCache` row, which `OcuRush Choice` keeps up to date.
- **The reset's promise stays exact (AD-5).** After a new game, a handover or a plain `Reset`, the starting fingerprint holds with zero waiting processes, and nothing of the old game is written later.
- **Accessible.** The panel opens and closes by keyboard, focus stays visible and is not moved by a poll, no motion of its own is added, and it fits a tablet with no sideways scroll of the page. Colors, type and spacing come from `web/theme/tokens.css`.

**Never:**
- No new product read on the click, the reset or the state path.
- No change to a timing limit, a pool size, a poll period, a role or grant, an AD, or a shipped account. No new call of `SC.*`, `Ens*` or `Security.*`.
- No process left running after a reset, no job terminated, and no change to the fingerprint or to `WaitingProcessCount`.
- No README change (Story 8.3), no dashboard change, no panel for the board or the result.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Panel closed | A scene is on the page | One button "What is real here", `aria-expanded="false"`; no panel content in the DOM | No error expected |
| Panel open | The button is pressed by click, Enter or Space | Every value of the scene's `real` block shows; `aria-expanded="true"`; focus stays on the button | No error expected |
| A poll while open | A new state answer, the same or with more calls | The panel stays open, shows the new values, focus does not move | No error expected |
| Failed scene | `status` is `failed` | The scene still has the panel | No error expected |
| No issue yet | `issue` null, `kpi` null, empty lists | Plain lines say there is nothing to show | No error expected |
| Issue without status | `issue.status` null | The uid shows, with the plain "no status" line | No error expected |
| Humidity scene | `weather` is an object | Mode, fetch time, forecast address and hour of the peak, as sent | `fallback` shows when it is not null |
| Real-clock value | A figure or KPI with `asOf` | The value carries "computed by the product as of 2026-12-12" | Absent `asOf`: no such words |
| Later effect's day (DW-156) | Day 2, after a day-1 choice with a later effect | `dayCalls` of each day-2 scene holds every log row of the later effect's product reads, in log order | No error expected |
| Issue closed early (DW-230) | The product closes the issue as the completion returns | The scene process reports nothing and ends within 3 s of `confirmed`; no error in the product's event log | No error expected |
| New game then (DW-230) | `POST /game`, all choices `confirmed` | `200`, day 0, starting fingerprint, within AD-17's 2 s limit | No error expected |
| Process already blocked (DW-230) | A report is inside the product's 25 s wait when a new game, handover or plain reset starts | The reset retries the delete and succeeds with the starting fingerprint (about 20 s) | After 30 s still blocked: the error of today, `resetting` kept |
| Reset during a completion | A reset 0.1 s to 2 s after a choice | Succeeds; the process ends by itself at once; 20 s later the start is still clean | The wait on the product's own completion lock stays (Design Notes, M5) |
| No signal | The cache row stays at `workflow` for 15 s, or there is no row | The process reports as it does today | The product's answer is returned as today |

</intent-contract>

## Code Map

**DW-230, engine**
- `src/OcuRush/Production/SceneProcess.cls` -- `OnResponse`: `Apply`, then `ReportAction`, then `IssueCache.Note(closed)`. The wait goes between `Apply` and `ReportAction`. Its `Run`, `IssueUid` and `SceneId` properties are set by `OnRequest`.
- `src/OcuRush/Product/Analysis.cls` -- `ClearSceneWork` (letter (g)) deletes each unfinished process once. `%DeleteId` gives up after the 10 s lock timeout with error 5803. `ReportAction` (letter (f)) stays as it is.
- `src/OcuRush/Engine/Reset.cls` -- `Execute` calls `ClearWork` right after `Mark` and again before `Finish`. `InProgress()` and `Run()` are what the process's wait asks. Only its class doc changes.
- `src/OcuRush/Production/ChoiceOperation.cls` -- read-only. `Confirm` reads the issue as soon as the completion returns and then every 0.5 s, and `ReadIssue` notes each status in `IssueCache`: this is the signal. `Refuses`, `RefusalCode` and `Stopped` are the pattern for ending work on a reset.
- `src/OcuRush/Store/IssueCache.cls` -- `TRIGGERED`, `CLOSED`, `ACTIONERROR`, `Note`. It gets a `StatusOf(issueId, run)` like `OcuRush.Store.Decision.StatusOf`.
- `src/OcuRush/Engine/Choice.cls` -- read-only. `Record` writes the cache row before the decision exists, so a real choice always has one. `Carry` refuses work of another run or during a reset.
- `src/OcuRush/Engine/Advance.cls` -- read-only. `Now` is the elapsed-time counter (AD-19).

**The state and its texts**
- `src/OcuRush/Engine/State.cls` -- `Scene` builds `real` (line 194), `Kpi` the KPI, `Calls` selects the call-log rows (line 249; `dayCalls` is `Calls(run, day, "")`). `Read` already holds the season copy (`tActive`).
- `src/OcuRush/Engine/Composer.cls` -- `Figures` loops over the kind's slots: add `label` and `asOf` there, so the stored view holds them and `State` passes `figures` on as stored. `Record` makes the source of a product value.
- `src/OcuRush/Engine/Board.cls` -- the XData block `Texts` with `labels`: the sibling pattern for texts with slots.
- `src/OcuRush/Engine/Lots.cls` (`MINDAYS`), `Expiry.Detect`, `LateTrucks.Detect`, `Humidity.Detect`, `World.Slips` -- what the rule texts state. Read-only.
- `src/OcuRush/Install/KpiDefinitions.cls` -- the one KPI list. Engine code may call only `List`, `ForKind` and `Require` (`Boundary.TestOnlyTheInstallListsAreReadOutsideInstall`).
- `src/OcuRush/Store/CallLog.cls` -- `Stamp()` is the store's one real-clock read. Use its date for `asOf`.
- `src/OcuRush/Engine/Later.cls:130,135` -- where a later effect's reads get the original scene's `eventUid` and the due day. Read-only.

**The page**
- `web/js/view.js` -- `WORDS`, `node`/`parent`, `sceneNode`, `sync` (it removes every attribute that is not in the node's `attrs`, so a native `details` would close on each poll), `focusTarget`.
- `web/js/main.js` -- `ui`, `render`, the one click listener.
- `web/theme/frame.css`, `web/theme/tokens.css`, `web/theme/motion.css` (applies only under `data-motion="on"`), `docs/art-direction.md`.

**Tests and documents**
- `tests/e2e/phases.spec.js` (compares `WORDS` with `R1` of `support.js`), `tests/e2e/fixtures/state-*.json` (nine files hold a `real` block), `tests/e2e/tablet.spec.js`, `tests/e2e/motion.spec.js`, `tests/e2e/frame.spec.js`.
- `tests/e2e/dashboard.spec.js` -- `scenesAtWork` and `scenesSettled` (three calls) are the wait to remove.
- `tests/contract/state-shape.json`; `src/OcuRush/Test/StateRule.cls` and `Shape.cls` check it; `docs/api.md` (checked by `tests/ci/api-docs.test.sh`); `tests/ci/web.test.sh` (no digit in a `WORDS` value).
- `src/OcuRush/Test/SceneResponse.cls` -- `TestASceneProcessThatClosesTheIssueNotesIt...` and `TestASceneProcessWhoseReportFails...` store a cache row at `workflow` and complete the task themselves, so nothing sends the signal.
- `src/OcuRush/Test/LaterScene.cls` (`TestAKeptLotIsWrittenOffTheNextMorning`), `State.cls` (line 34), `ComposerRule.cls`, `Boundary.cls` (`EngineTexts`: no digit outside a slot), `SeatHandover.cls` and `ApiCase.cls` (helpers), `Dataset.PatchRecord`.

**Readers of the call log today** (their meaning must not move): `State.Calls`, `PlayThrough.QueueSeconds`, `PlayThrough.ClickAt`, `PlayThrough.FactSeconds`, `Reset.ClearStore`, the failure dump of `ci/content-gate.sh`, and tests.

## Tasks & Acceptance

**Execution:**

*DW-230 (first: it stands alone)*
- [ ] `src/OcuRush/Store/IssueCache.cls` -- add `StatusOf(issueId, run)`: the row's status by SQL, "" when there is none -- the signal's reader.
- [ ] `src/OcuRush/Production/SceneProcess.cls` -- add the pure `ReportStep(refused, cached, seconds)` and the wait that uses it, and call it in `OnResponse` between an applied `Apply` and `ReportAction`:
  - `end` when the run is refused (a reset in progress or another run), or the cache says `closed` or `workflow action error`;
  - `report` when the cache says `workflow action triggered`, there is no row, or 15 s have passed (`REPORTSECONDS`);
  - `wait` otherwise, 0.1 s a round (`REPORTPOLL`), timed with `OcuRush.Engine.Advance.Now`.
  - `end` returns OK and reports nothing. An `end` because the run is refused writes one refusal row (`resetting` or `stale-run`, source `OcuRush.Production.SceneProcess:OnResponse`), as `ChoiceOperation.Stopped` does.
  - Rewrite the doc comments to this contract -- the process's wait is now ours, so a reset can end it.
- [ ] `src/OcuRush/Product/Analysis.cls` -- in `ClearSceneWork`, repeat the delete of a process while it fails with error 5803 and the row is still there, for at most 30 s over the whole call (`CLEARSECONDS`, above the product's 25 s); any other error, and the time running out, is returned as today -- the backstop for a process already inside the product's wait.
- [ ] `src/OcuRush/Test/SceneWork.cls` (new, on `ApiCase`, fixture-3day) -- five tests, each making and clearing its own state:
  - `TestTheStepOfTheReport`: the table of `ReportStep`.
  - `TestAnIssueClosedEarlyEndsTheProcessAtOnce`: 0.5 s after a choice another job closes its issue with `Dataset.PatchRecord("issues", uid, {"status":"closed"})`, which takes effect as the completion returns. The process ends within 3 s of `confirmed`, and the responses marked as errors do not go up.
  - `TestANewGameAfterAnEarlyCloseTakesTheOrdinaryTime`: the same for every choice of the day, then `POST /game` right after the last `confirmed`: `200` within 2 s and the starting fingerprint.
  - `TestAHandoverWaitsForABlockedReportAndSucceeds`: the test notes `workflow action triggered` in the cache right after `applied`, so the process is inside the product's wait when the issue is closed. The give-up is answered `200`, the waiter is seated at day 0, the fingerprint is the starting one, and 5 s later it still is.
  - `TestAPlainResetDuringACompletionLeavesNothingBehind`: `Reset.Reset()` 2 s after the choices returns OK; 20 s later the fingerprint is the starting one, the store has no decision, scene, issue-cache or consequence row, the ledger is empty and the product holds no issue of the old uids.
- [ ] `src/OcuRush/Test/SceneResponse.cls` -- in the two tests with a cache row, note `workflow action triggered` at the point where `OcuRush Choice` would, so each still pins what it pins.
- [ ] `tests/e2e/dashboard.spec.js` -- remove `scenesAtWork`, `scenesSettled` and their calls -- the suite then covers a new game right after a played one.

*The panel's data*
- [ ] `src/OcuRush/Install/KpiDefinitions.cls` -- document an optional `"realClock": true` on an entry: its value counts something the product works out from the real clock. No entry of today has it (Design Notes, D3).
- [ ] `src/OcuRush/Engine/Composer.cls` -- an XData block `Texts` with the figure labels by kind and the rule texts (Design Notes tables); `label` on each figure of a scene; `asOf` on a figure whose source is a marked KPI; and the pure `Rules(kind, rules)` that returns `[{id, text}]` with the slots filled from the season's rules and `Lots.MINDAYS`.
- [ ] `src/OcuRush/Engine/State.cls` -- add `real.rules` (for every scene, also before its view is written) and `asOf` on a marked KPI. `dayCalls` becomes the day's rows whose event uid is empty or is not a scene of that day (DW-156). Update the class doc.
- [ ] `tests/contract/state-shape.json`, `docs/api.md`, the fixtures of `tests/e2e/fixtures/` with a `real` block, `src/OcuRush/Test/StateRule.cls` -- `rules` required in `real`, `label` required in a figure of `real.figures`, `asOf` described and not required, the new text of `dayCalls`.
- [ ] `src/OcuRush/Test/ComposerRule.cls` -- three tests: every slot of every kind has a label; each kind's rules are filled from the rules given (a changed threshold changes the text); a figure and a KPI of a marked definition carry `asOf`, and no KPI that counts an arrival category without the delivered filter is unmarked.
- [ ] `src/OcuRush/Test/LaterScene.cls`, `State.cls`, `Boundary.cls` -- extend the existing tests: the day-2 `dayCalls` holds the later effect's reads and the log rows keep their `eventUid`; `real.rules`; `EngineTexts` covers the new texts.

*The page*
- [ ] `web/js/view.js` -- the new `WORDS`, and in `sceneNode` for every scene a last part: the button (`aria-expanded`, `aria-controls`) and, when `ui.open` holds the scene id, the panel, in this order: about line, issue, KPI, figures with sources, game rules, forecast (humidity only), the scene's calls, the day's calls with the busy-day line. Calls are tables with headers. A missing or malformed member is skipped, never invented.
- [ ] `web/js/main.js` -- `ui.open` (a set of scene ids), toggled by the click listener, then `render()`; no request is sent.
- [ ] `web/theme/frame.css` -- the panel in the frame's style: long paths wrap, a table scrolls inside itself at most, focus ring as on other buttons.
- [ ] `tests/e2e/fixtures/state-real.json` (new; taken from a live recorded-mode reply, one scene of each kind, plus one figure with `asOf`), `tests/e2e/support.js` (`R1`), `tests/e2e/real.spec.js` (new), `tests/e2e/tablet.spec.js` -- the panel's tests (acceptance criteria below).

*Close*
- [ ] `docs/handoff/platform-facts.md` -- correct M17 and add the Design Notes measurements as M18 to M22, classes cited by name only.
- [ ] `content/fixture-3day/playthrough.json`, `content/rush-week/playthrough.json` -- regenerate on fresh stacks (the engine hash changes).

**Acceptance Criteria:**
- **AC1 (panel).** Given a scene on the page, when the player opens "What is real here", then the panel shows the issue's uid and status, the KPI with its value and both thresholds, every figure with its label and source, the game rules labeled as game rules, the day's calls and the scene's own calls (method, path, status, milliseconds) and, for a humidity scene, the mode and the fetch time, each equal to the reply's text.
- **AC2 (real clock).** Given a figure or KPI with `asOf`, when the panel shows it, then the value carries "computed by the product as of" and that date; without `asOf` those words are absent.
- **AC3 (keyboard).** Given only a keyboard, when Tab reaches the button and Enter or Space is pressed, then the panel opens and closes, the 3-pixel ring is visible, and three polls later the panel is still open and the button still has focus.
- **AC4 (reduced motion).** Given `prefers-reduced-motion: reduce`, when the panel opens, then all of it is visible at once and `document.getAnimations()` is empty.
- **AC5 (tablet).** Given a window 820 pixels wide with the panel open, then the page has no sideways scroll.
- **AC6 (integration, DW-156).** Given a day-1 choice with a later effect, when day 2 is read through `GET /state`, then `dayCalls` holds that effect's reads, the panel's table lists them, and the call-log rows still carry the original scene's uid.
- **AC7 (integration, U-139 (2)).** Given an open panel, then under the day's calls it says that a busy day takes a second or two longer because the product starts one issue analysis per second.
- **AC8 (integration, DW-230).** Given a played game whose choices all read `confirmed`, when a new game (`POST /game`), a handover or a plain `Reset` starts, then it succeeds with the starting fingerprint, and the page never shows "The last reset did not finish" for that cause.
- **AC9 (DW-230, the old game writes nothing).** Given a reset that ended a scene process's wait, when 20 s have passed, then the store, the ledger, the product's issues, analyses and tasks and the fingerprint are those of a fresh start.
- **AC10 (timing).** Given both content gates on the final tree, then every figure is within AD-17's limits, and click and reset, measured before and after side by side on one host, do not grow beyond the spread of the runs before.

## Spec Change Log

## Review Triage Log

## Design Notes

**Governing decisions:** AD-1 (f, g), AD-3, AD-5, AD-8, AD-9, AD-11, AD-12, AD-13, AD-14, AD-17, AD-19. No AD changes.

**Consumes:** the `real` block (2.5b, 2.6, 3.3b), later effects (3.4), the reset (2.3, 5.1b), the seat's handover (4.2), the page and its fixtures (4.1 to 4.3), `dashboard.spec.js` (7.1). **Consumed-by:** 8.2 (every handover of the unattended demo is this reset), 8.3 (the README's "What is real here"). Integration ACs: AC6 to AC8.

**Ledger inbox:** DW-156 is addressed by AC6; DW-230 by AC8 and AC9. Nothing is declined.

### DW-230: what was measured

All on `ocr-7-2p-measure` (local profile, Rush Week, started and removed by this plan, 2026-12-12), variants side by side on that one stack.

- **M1. What the process waits on.** A late scene process is inside `SC.Core.Util.IssueUtil.WorkflowActionStatus`, in a `HANG` (read with `%SYS.ProcessQuery`). The call looks at the issue every 5 s and gives up after 25 s; it answers only when one of those looks finds `workflow action triggered`. So a report that just misses the completion lives 10 s (19 of 80 choices in a run of 8 games), and one whose issue is already `closed` lives 25 s (1 of those 80) and fails with "is not in Workflow action triggered status".
- **M2. Who closes the issue.** The product's minute task. Its step `SC.Core.Tasks.CleanUpIssues`, started while a completion is under way, waits for it and closes the issue the moment it returns. Both scenes of the day then read `confirmed` while their processes ran 25 s. Run the same way, `SynchIssueCube` and `CheckIssueAnalysisStatus` left the issue open; `UpdateKPIIssue` did too, but it ended with an SQL error in that session, so it is not ruled out. A player meets this when the minute task falls in the seconds after a choice, before the report is answered.
- **M3. The failure, reproduced every time.** A new game and a plain `Reset` started then each failed after 10.01 s with `ERROR #5803 ... OcuRush.Production.SceneProcess`, game `resetting`. Closing the issue over the documented data API (`PATCH issues/<uid>`), sent 0.5 s after the choice, gives the same state. The tests use that, because `CleanUpIssues` is not one of AD-1's listed calls.
- **M4. Deleting the issue does not free the process:** it ran its 25 s and ended with `<INVALID OREF>`.

| Variant | Clean-up step every 1 s: processes over 15 s | New game right after `confirmed` | Fingerprint | Verdict |
| --- | --- | --- | --- | --- |
| Today | 20 of 20 (mean life 24.9 s) | fails at 10.01 s | not restored | - |
| (a) End what it waits on | - | - | - | No listed call ends it; deleting the issue does not (M4); ending the job would take a pool job from the production |
| (b) Leave it running | - | 0.27 s | `processes 2 (not 0)` for 20 s | Breaks AD-5's "zero waiting processes", so it needs an AD change |
| (c) Wait and retry | - | 20.5 s, succeeds | exact | Safe, but over AD-17's 2 s by itself |
| **(d) Own wait, with (c) as backstop** | **0 of 40 (mean life 4.9 s)** | **0.28 to 0.40 s** | **exact** | **Chosen** |

- **M5. What else (d) changes.** A reset 2 s after the choices took 2.9 s against 8.2 s, and one 0.1 s after them 4.8 s against 5.0 s; both were clean 8 s later. What is left is the product's own lock on the issue's analysis until its completion returns. That is there today, succeeds, and is not this story's cause.
- **M6. Click and reset do not move.** 30 clicks each: 0.139 s mean and 0.189 s at most before; 0.138 to 0.140 s and 0.186 to 0.194 s after. Reset 0.39 s at most in all.

**Why (d) is safe.** The call, its place and its effect on the product stay. Only its start moves from "at once, then wait inside the product" to "when the product is ready". The report then answers at once, because the signal comes from `OcuRush Choice`, which reads the issue as soon as the completion returns.

**What a process could still write to the new game, and what proves it does not:**

| Target | Why nothing is written | Test |
| --- | --- | --- |
| The store | The process ends before the reset goes on; `IssueCache.Note` is keyed by uid and run | `TestAPlainResetDuringACompletionLeavesNothingBehind` |
| The product's issue | No report is made once the run is refused; the issue's uid is never used again | the same test |
| The workflow task | `OnResponse` sends none, and the reset clears the role's tasks twice | the fingerprint in all three reset tests |
| The engine log | One refusal row that carries the old run | the same test |

**The remaining window.** If the product closes the issue in the at most 0.1 s between the signal and the report, the process is blocked as today. Then the backstop makes the reset take up to about 20 s instead of failing. The 40 stressed choices never hit it.

### Decided in-stage

- **D1. A button, not `details`.** `sync` strips attributes the node does not list, so a native `details` would close on every poll. A button with `aria-expanded` has the same keyboard behavior.
- **D2. The closed panel is not in the DOM,** so a scene costs no extra nodes until a judge asks.
- **D3. `asOf` applies to no value today.** The product computes the arrival category of a truck in transit from the real clock, and OcuRush counts delivered trucks only (AD-19). The mark, the key, the words and their tests exist so that a later KPI cannot be shown without them.
- **D4. DW-156 is fixed in the state's selection,** not in `Later`, so the log still says which scene a read belongs to. Measured on day 3 of a played Rush Week: 6 reads of a day-2 scene's later effect were in no list. The same rule also brings in the weather reading of a dry day, which names an event that has no scene.
- **D5. The busy-day line lives in the panel,** after the day's calls, the panel's last lines. Story 8.3 need not carry it.
- **D6. `label` is stored with the view,** so `State` still passes the figures on as stored. Every reply of this version has it; the page falls back to the slot name only for a view stored before the update.
- **Siblings extended:** `IssueCache.StatusOf` after `Decision.StatusOf`; the process's wait after `ChoiceOperation.Confirm`; `Composer`'s `Texts` after `Board`'s. `ReportStep` is new, because `Confirm` decides on a product read and this on the store.

### Public text: Decided in-stage (veto window)

Words of the page (`WORDS`):

| Key | Text |
| --- | --- |
| `real` | What is real here |
| `realAbout` | OcuRush runs on InterSystems Supply Chain Orchestrator. This panel shows what the product holds for this scene, and which rules are the game's own. |
| `realIssue` | The product's issue |
| `realIssueUid` / `realIssueStatus` | Issue / Status |
| `realNoIssue` | The product has no issue for this scene. |
| `realNoStatus` | No status to show. |
| `realKpi` | The KPI that raised it |
| `realKpiName` / `realKpiValue` | KPI / Value |
| `realWatching` / `realWarning` | Watching threshold / Warning threshold |
| `realNoKpi` / `realNoValue` | No KPI to show. / No value |
| `realAsOf` | computed by the product as of |
| `realFigures` | The figures and where each one came from |
| `realNoFigures` | No figures yet. |
| `realField` / `realReads` | field / Reads: |
| `realRules` / `realRule` | Game rules used / Game rule: |
| `realWeather` | The forecast behind this scene |
| `realMode` / `realFetched` / `realForecast` | Mode / Fetched / Forecast |
| `realPeakAt` / `realFallback` | Hour of the peak / Why a recorded forecast was used |
| `realCalls` | Calls to the product for this scene |
| `realDayCalls` | Calls to the product for the whole day |
| `realNoCalls` | None. |
| `realMethod` / `realPath` / `realHttp` / `realMs` | Method / Path / HTTP status / Milliseconds |
| `realBusy` | A busy day takes a second or two longer, because the product starts one issue analysis per second. |

Labels of the figures (server, `Composer` `Texts`):

| Kind | Labels by slot |
| --- | --- |
| all | `date` Game date |
| expiry | `item` Product; `lot` Lot; `units` Units in the lot; `expiresOn` Expires on; `daysLeft` Days left; `value` Value at cost; `nextLot` Next good lot; `nextUnits` Units in the next good lot; `nextExpiresOn` Next good lot expires on; `nextDaysLeft` Days left on the next good lot |
| supplier | `supplier` Supplier; `units` Units on the truck; `worth` Value at cost; `due` Was due; `arrives` Now arrives; `onTime` Deliveries on time; `delivered` Deliveries counted; `share` On-time share in percent |
| humidity | `peak` Peak humidity; `threshold` Damp-air line; `forecast` Forecast used; `fetchedAt` Forecast fetched at; `source` Forecast address; `item` Product; `lot` Lot; `units` Units in the lot; `value` Value at cost; `expiresOn` Expires on |

Game rules (server; each slot is filled from the season or the engine's parameter):

| Id | Kinds | Text |
| --- | --- | --- |
| `good-stock` | expiry, humidity | A lot is good stock while it expires more than {days} days after the game date. |
| `expiring-lot` | expiry | The scene is about the largest lot that stopped being good stock on this game day. |
| `late-truck` | supplier | A truck the season marks as late slips when its supplier's on-time share is under {threshold}%. Days it slips: {days}. |
| `largest-truck` | supplier | The scene is about the late truck with the most units. |
| `damp-day` | humidity | A day is damp when its peak humidity is {threshold}% or more. |
| `damp-lot` | humidity | The scene is about the largest good lot of the parts the season lists for damp air. |

## Verification

**Shared surfaces:**
- the keys of `real` and of a figure (`state-shape.json`, `docs/api.md`, `StateRule`, `State`, `ComposerRule`, nine state fixtures);
- the `WORDS` table (`phases.spec.js`, `support.js` `R1`, `web.test.sh`) and the children of a scene's section;
- the rows `dayCalls` selects;
- the engine log's refusal rows during a reset (`EngineLog`, `SceneResponse`, `ChoiceConfirmed`, `Scene`);
- the issue cache's row as a signal (`SceneResponse`, `ChoiceRepaired`, `ChoiceAgain`);
- `EngineTexts` (`Boundary`), the member map (`ProductMemberMap`) and the engine hash (`content/*/playthrough.json`);
- the unit total: 748 before, **756 declared** after (`SceneWork` 5, `ComposerRule` 3). QA and review state the new total when they add a test.

Every test added or changed passes on a fresh environment, in either order.

Every command runs in the foreground with `timeout: 600000`, its output in a file under the session scratchpad (`<scratch>/impl-7-2/`), on stacks named `ocr-7-2-*`, at most two at once, each removed by the run that started it.

**Commands:**
- (loop) `bash ci/stack.sh up 7-2 u1` once, then one call per class: `OCR_UNIT_STACK=ocr-7-2-u1 OCR_UNIT_CLASSES='<class>' bash ci/unit-test.sh` for `SceneWork`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceApplied`, `ChoiceAgain`, `ChoiceRepaired`, `SeatHandover`, `State`, `StateRule`, `ComposerRule`, `Boundary` and `LaterScene` (per method, as 4.2 runs it) -- expected: all passed.
- (loop) `bash tests/ci/web.test.sh`, `bash tests/ci/api-docs.test.sh`, `bash tests/ci/platform-facts.test.sh` -- expected: all pass.
- (loop) `OCR_E2E_STACK=ocr-7-2-u1 bash ci/e2e.sh browser e2e/real.spec.js`, then `e2e/phases.spec.js`, one spec per call -- expected: passed.
- (once) `OCR_STORY_KEY=7-2 bash ci/e2e.sh contract` -- expected: passed.
- (once) `OCR_STORY_KEY=7-2 bash ci/e2e.sh browser e2e/<spec>` for `frame`, `motion`, `tablet`, `season`, `art` and `seat-fixtures` -- expected: passed.
- (once) `OCR_STACK_PROFILE=local OCR_STORY_KEY=7-2 bash ci/e2e.sh browser e2e/dashboard.spec.js`, three times -- expected: passed each time, with no wait for the scene processes in the file.
- (once) Before and after, side by side on one host: Rush Week on a `local`, 2-CPU stack of the base tree and one of the final tree (`OCR_STACK_PROFILE=local OCR_STACK_CPUS=2 bash ci/stack.sh up 7-2 m0`, then `m1`), `bash ci/content-gate.sh <stack> rush-week` alternating, three runs each -- expected: within AD-17's limits, click and reset inside the spread of the runs before. Record the maxima.
- (once) On a fresh test-profile `ocr-7-2-cg` from the final tree: `bash ci/content-gate.sh ocr-7-2-cg fixture-3day`; `bash ci/content-reload.sh <its iris container> rush-week`; `bash ci/content-gate.sh ocr-7-2-cg rush-week`. Keep the Rush Week report from `m1`, remove the stacks, then `bash ci/gate.sh content` -- expected: `PASS content`.
- (once) `OCR_STORY_KEY=7-2 bash ci/install-test.sh` -- expected: rc=0; record `elapsed=`.
- (once) The full unit gate on a fresh, uncapped `ocr-7-2-f1`, one call per batch or class: the list of `spec-7-1-the-warehouse-dashboard-task-4.md`'s `## Verification`, plus `SceneWork` alone -- expected: 756 declared, 756 passed.
- (once) Hermeticity on a fresh stack: `SceneWork SceneResponse State ComposerRule`, then the reverse order -- expected: all green.
- (once) `bash ci/gate.sh shell`, then `bash ci/gate.sh paths`, with no `ocr-*` stack up -- expected: PASS.

**Pinning mutations** (to run and record as `mutation:` lines):
- AC1: `sceneNode` skips the KPI's warning threshold → `real.spec.js` red.
- AC2: the page ignores `asOf` → `real.spec.js` red; `Composer` ignores the mark → `ComposerRule` red.
- AC3: the panel's open state is not kept in `ui.open` → the three-poll check red.
- AC4: a transition on the panel outside `motion.css` → the reduced-motion check red.
- AC5: the path cells do not wrap → the tablet check red.
- AC6: the old condition of `Calls` → `LaterScene` red.
- AC7: the busy-day node removed → `real.spec.js` red.
- AC8: the wait removed from `OnResponse` → `TestANewGameAfterAnEarlyCloseTakesTheOrdinaryTime` red; the retry removed from `ClearSceneWork` → `TestAHandoverWaitsForABlockedReportAndSucceeds` red.
- AC9: `ReportStep` ignores `refused` → `TestTheStepOfTheReport` red.
- AC10: needs no mutation; the gate's own limits are pinned by `PlayThroughRule`.

**Manual checks:**
- Open the panel on one scene of each kind on a local stack, at 1280 and 820 pixels: it reads as part of the frame, and each figure's source is true when its path is opened.

## Auto Run Result

Status: ready-for-dev
Blocking condition: none

Planned on 2026-12-12 from branch `OCR-epic7` at 053f4a1. The measurements ran on one throwaway stack, `ocr-7-2p-measure`, which is removed. Nothing was implemented and nothing was committed.
