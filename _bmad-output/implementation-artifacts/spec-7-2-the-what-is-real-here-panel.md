---
title: 'Story 7.2: The "What is real here" panel'
type: 'feature'
created: '2026-12-12'
status: 'done'
baseline_revision: 'c153376ad7d31f1bca1c0f5dc20e2e97ece6e9da'
baseline_commit: 'c153376ad7d31f1bca1c0f5dc20e2e97ece6e9da'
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

### Review Findings

Code review, 2026-12-12: the story's first full review (four layers, every one on the review model; the whole diff from `c153376` with QA's uncommitted tests). 37 findings reported, 13 entries after grouping (high 0, medium 3, low 10), 19 rejected. Every patch is applied and its tests ran green on throwaway stacks `ocr-7-2cr-a` and `ocr-7-2cr-b`, both removed. No class outside `src/OcuRush/Test` changed, so the engine hash (`1c23c527...421d`) and both `playthrough.json` reports stand.

- [x] [Review][Patch] DW-236: nothing said to wait while a new game or a give-up waited for its reset, and a read during the give-up showed "Your seat has ended." before the give-up's answer [web/js/main.js:51, web/js/main.js:92, web/js/view.js:11, web/js/view.js:41] -- `#status` shows `newGameWait` while `new-game` is busy and `giveUpWait` while `give-up` is busy; the page reads nothing while Give up is on its way, so only the leave's answer ends the seat on the page; `R1` gains both; two pins in `phases.spec.js` 'actions and keys' (medium; acceptance-auditor + blind-hunter + edge-case-hunter + verification-gap)
- [x] [Review][Patch] `State`'s oracle for `dayCalls` was still the old rule (rows with no event uid), on a shared surface this story moved; it passed only because day 1 of fixture-3day is damp [src/OcuRush/Test/State.cls:82] -- `ApiCase.CallRows` gains `noScene` (extended, not copied), and the oracle is the day's rows of no scene of the day (medium; blind-hunter + edge-case-hunter)
- [x] [Review][Patch] The DW-230 tests did not check that what they stage happened: the close job dropped `PatchRecord`'s status, and the handover test passed whether or not a delete met the lock [src/OcuRush/Test/SceneWork.cls:22, src/OcuRush/Test/SceneWork.cls:225] -- `CloseIssue` records the close, `ClosedEarly` is asserted in the three tests that close early, and the handover asserts at least 10,000 ms (medium; verification-gap + edge-case-hunter)
- [x] [Review][Patch] `docs/api.md` and the contract described `dayCalls` as two kinds of row; the selection also takes the reading of a dry day's weather [docs/api.md:150, tests/contract/state-shape.json:407] (low; blind-hunter)
- [x] [Review][Patch] `docs/api.md` and the contract said every rule is filled from the season; the days of good stock come from the engine's rule (`Lots.MINDAYS`) [docs/api.md:148, tests/contract/state-shape.json:361] (low; blind-hunter)
- [x] [Review][Patch] The U-147 typed-number scan missed a number typed in quotes, such as `by("days") = "21"` [src/OcuRush/Test/Boundary.cls:961] -- the pattern takes a quoted number, with three more self-checks (low; blind-hunter)
- [x] [Review][Patch] M17 still said a test that resets after a played game waits for the processes; since this story none does [docs/handoff/platform-facts.md:387] (low; acceptance-auditor)
- [x] [Review][Patch] The new-game test did not check day 0, which the matrix row "New game then" names [src/OcuRush/Test/SceneWork.cls:200] (low; acceptance-auditor)
- [x] [Review][Patch] A `seat.spec.js` assertion (the next visitor's scene id is not an old one) could not fail once the run is checked one higher [tests/e2e/seat.spec.js:121] -- removed (low; verification-gap)
- [x] [Review][Defer] The `asOf` wiring is pinned only by a source-text scan, which a disabled condition (`If 0 && ...`) passes [src/OcuRush/Test/Boundary.cls:986] -- deferred: DW-238 `wontfix-accepted`, reopen_if a KPI entry carries `realClock`; no value is marked today (D3), and a behavioral test needs a seam on `Figures` and `Kpi` (verification-gap)
- [x] [Review][Defer] A reset that meets a blocked process can hold `POST /game` or `DELETE /seat` about 40 s (the 30 s budget is checked after each 10 s lock wait), past the 25 to 30 s the class docs give; the demo front end's timeout is unmeasured [src/OcuRush/Product/Analysis.cls:120] -- deferred: DW-239 `wontfix-accepted`; a doc-only fix changes the engine hash and both reports, for a case no run met (blind-hunter + edge-case-hunter)
- [x] [Review][Defer] AD-17 and AD-8 do not record two choices this spec approved: the 30 s retry outside the reset target, and the good-stock days from the engine's rule [src/OcuRush/Product/Analysis.cls:120, src/OcuRush/Engine/Composer.cls:146] -- deferred: DW-240 `by-design`; a Rule 20 note is the lead's (acceptance-auditor)
- [x] [Review][Defer] `Composer.Texts()` repeats `Board.Texts()` line for line [src/OcuRush/Engine/Composer.cls:98] -- deferred: DW-241 `wontfix-accepted` (Rule 2: the spec names Board's as the pattern; one shared reader would change an Epic 3 file) (reviewer)

Rejected:
- `low` AC6 has no page test with a later effect's read in the table (acceptance-auditor) -- covered in two steps: `LaterScene` pins that `dayCalls` holds the reads, and `real.spec.js` pins that the table equals the reply's `dayCalls` row for row.
- `low` A malformed `issue` or `kpi` shows a "nothing to show" line instead of being left out (acceptance-auditor) -- the server builds `issue` only with its uid and `kpi` only with its name, and the contract test checks live replies; the fix adds branches for a reply no server sends.
- `low` A blocked report is tested only for a handover, and a plain `Reset` after an early close not at all (acceptance-auditor) -- all three go through `Reset.Execute` and the same `ClearWork`; a test per entry point would repeat one path.
- `false` QA's tests are uncommitted (acceptance-auditor) -- by the stage's design: the lead commits after the smoke.
- `low` The focus ring on the open toggle is the toggle's own color (blind-hunter) -- the frame's focus style for every warm button (New game, Join): the 3-pixel warm ring stands out against the navy around it; changing it is an art-direction change outside this story.
- `low` Each open panel adds two tab stops and regions with the same name (blind-hunter) -- a scrolling region with `tabindex="0"` is the keyboard pattern for scrolling; the names repeat only with several panels open, and unique names need id wiring.
- `false` The manual check has no recorded result (blind-hunter) -- the spec's manual checks are the lead's per-story smoke, after this review.
- `false` DW-237's severity and owner (blind-hunter) -- not a finding on the diff: the lead adjudicates DW-237 from this review's note.
- `false` Stale bookkeeping: the residual risk on `asOf`, the fixture called a recorded reply, the inbox snapshot, "30 figure labels" (blind-hunter, verification-gap) -- the Auto Run Result records the implement pass only (QA's scan is in the QA block); the fixture is spliced as its task says; the inbox snapshot and its count (29 labels, not 30) are the lead's to correct.
- `low` An immediate 5803 would spin the retry loop (edge-case-hunter) -- every 5803 measured answered after 10.01 s; the guard adds a branch and a pause for a case no run met.
- `low` A cache row with an empty status would report at once (edge-case-hunter) -- the cache is written only from a product read of the issue, which always has a status; the outcome would be today's report.
- `false` `seat.spec.js` would throw on a scene with no issue (edge-case-hunter) -- it then fails loudly in a state where it cannot run as designed; nothing passes wrongly.
- `false` "Reports only when the report can answer at once" is not strictly true (edge-case-hunter) -- the class doc and Design Notes name the no-row and 15 s fallbacks and the 0.1 s window.
- `low` `dashboard.spec.js` lost its wait for the processes (edge-case-hunter) -- the removal is this spec's task; the remaining window is recorded in Design Notes.
- `low` The handover test's last loop goes red only on two faults (verification-gap) -- defense in depth, as QA recorded; AD-5's fingerprint tests pin the reset.
- `low` The plain-reset test accepts one or two refusal rows (verification-gap) -- both processes run the same code, and one may end by itself before the reset; an exact count would race; the recorded mutation (0 rows) shows the pin fails when the path breaks.
- `false` The "No signal" test's 3 s bound would flake on the product's 5 s look (verification-gap) -- measured in this review: 0.106, 0.103 and 0.102 s in three runs of `SceneResponse` on one stack (0.1 s at implement); no 5 s step in this staging.
- `false` AC1, AC3, AC5, AC8 and AC10 clauses have no mutation line (verification-gap) -- Rule 19 asks one demonstrated mutation per AC: AC1, AC3, AC5 and AC8 each have one; AC10 is the gate's measurement, whose limits `PlayThroughRule` pins.
- `false` `$ZHorolog` resets at midnight, unlike the counter `SceneProcess` uses (verification-gap) -- `Advance.Now` is `$ZHorolog`, which counts seconds since the instance started; `Product` classes do not call `Engine`.

## Spec Change Log

## Review Triage Log

### 2026-12-12 -- Review pass
- verdicts: 30 findings -- high 0, medium 1, low 29, false 0, maybe-false 0
- findings:
  - `[low]` `[reject]` `ClearSceneWork` can run past its 30 s bound (an attempt started late waits about 10 s on the lock) and has no pause in its retry loop (blind-hunter; edge-case-hunter x2) -- the product's own wait ends by itself within 25 s, so the retry succeeds before the bound in every measured case (M5, the 19.5 s long-reset check); a spin needs a 5803 that answers at once, which no run showed (every measured one answered after 10.01 s); the fix adds a branch and a pause for a case nobody met
  - `[low]` `[reject]` The rule and label texts are parsed on every `GET /state` (blind-hunter) -- measured on the busiest day: 50.4 ms before and 50.8 ms after, so no visible growth; caching adds state to the engine for no measured gain
  - `[low]` `[reject]` The day's calls are copied into every scene and repeated in each panel (blind-hunter) -- the spec's D4 and the recorded growth (23,287 B to 26,521 B on day 3) are the design; the state's time did not move
  - `[low]` `[reject]` `asOf` and `realClock` are inert today; the guard test asserts no entry is marked and matches the cube spec by text; `ClockMarked` rebuilds the definitions list per KPI read (blind-hunter) -- inert by the spec's D3 and the lead's note (build the mark and its tests, no more); the guard is meant to fail when a KPI is marked so that the marking story must revisit it; the rebuild is not measurable in the state's time
  - `[low]` `[reject]` The rule texts are fixed prose that can drift from the engine's selection (blind-hunter) -- the texts are the spec's own Design Notes table filed for the owner's veto; the numbers come from the season and the engine, as the spec requires
  - `[low]` `[reject]` `RuleSlots` does not guard a season rule that lacks its members (blind-hunter) -- (inference) the seasons are ours and both content gates play them, none lacks these members; a guard would guard a content fault the gates already show
  - `[low]` `[reject]` The page falls back to the slot name without a label, `aria-controls` points at a node that exists only while open, `ui.open` is never pruned (blind-hunter) -- the fallback is the spec's D6 for a view stored before the update; (inference) a reference to an absent id while `aria-expanded` is false is allowed by ARIA; the set holds a few short scene ids
  - `[medium]` `[patch]` The poll loop of `AwaitReport` and the no-signal branch of the process have no test through the process; only the pure `ReportStep` table pins them, so the matrix row 'No signal' is covered at the decision, not the behavior (blind-hunter; verification-gap) -- verified: no `SceneResponse` or `SceneWork` test completes a task with no cache row. Patched: `SceneResponse.TestASceneProcessWithNoCacheRowReportsAtOnce` (a decision with no cache row; the process ends within 3 s of the completion's return, 0.1 s measured, and the issue is closed). Mutation: `ReportStep` waits for a missing row (`(tCached = "")` changed) -> that test red (10.1 s), reverted
  - `[low]` `[reject]` `realBusy` states a product behavior as fact on every scene (blind-hunter) -- the sentence is AC7 and U-139 (2) as filed in the spec's veto-window table; the product's task interval is the one the install sets and the spec measured
  - `[low]` `[reject]` `docs/api.md` omits that a rule is left out when the season lacks it, words the `dayCalls` rule as 'a scene of another day', and M17 lacks the no-signal case (blind-hunter) -- the wording covers the rows the selection returns and the rule texts are listed per kind; the no-signal case is documented in the class doc of `OnResponse`
  - `[low]` `[reject]` A throw of `IssueCache.StatusOf` or `Reset.InProgress` inside the poll would end the wait with an error (edge-case-hunter) -- both are local reads of the store; no failure of either was met in any run, and a guard would hide a store fault as a report
  - `[low]` `[reject]` Spin of the delete loop on an immediate 5803 (edge-case-hunter) -- same root cause as the first row; no immediate 5803 was measured
  - `[low]` `[reject]` The delete loop can end near 40 s (edge-case-hunter) -- same root cause as the first row
  - `[low]` `[reject]` A figure's `asOf` is fixed at compose time while a KPI's is taken at each read (edge-case-hunter) -- no value is marked today (D3); the day it is, the two are the same UTC date except across midnight
  - `[low]` `[reject]` `ClockMarked` rebuilds the list per KPI read and has no guard on a failing `List()` (edge-case-hunter) -- same root cause as the fourth row; `List()` is a literal built in memory
  - `[low]` `[reject]` The removal of `scenesSettled` and `scenesAtWork` from `dashboard.spec.js` leaves no wait if a process lingers (edge-case-hunter) -- the removal is the spec's own task; three runs passed with no wait, and a lingering process shows as a failed reset
  - `[low]` `[reject]` The wiring of `asOf` through `Composer.Figures` and `State.Kpi` is not pinned by a test; only `Dated` and `ClockMarked` are (verification-gap) -- real: removing the `Dated` call keeps every test green, because no entry is marked. No user meets it today (D3); the story that marks the first KPI adds the entry and must read both lines; fixing it needs a list argument on `Figures` and `Kpi`, which changes the engine and its hash for a case that does not exist. reopen_if: a KPI of `KpiDefinitions` carries `realClock`
  - `[low]` `[reject]` The `stale-run` branch of `AwaitReport` (`..Run '= Reset.Run()`) and the 15 s fallback run in no test (verification-gap) -- the branch's result goes through the same `ReportStep` row as `resetting`, which is pinned; a process of an old run cannot outlive its reset (AD-5, pinned); the 15 s case is a 15 s test for a path the no-row test now covers at its first half
  - `[low]` `[patch]` The AC9 integration test has no mutation line; its only recorded mutation hits the pure table (verification-gap) -- verified. Patched: mutation `AwaitReport` never reads `InProgress()` -> `TestAPlainResetDuringACompletionLeavesNothingBehind` red ('the processes' own endings are one row each: 0 row(s)'), reverted; line written in `## Verification`
  - `[low]` `[patch]` `LaterScene` compares `CallRows` with the list it just took from the same call (verification-gap) -- verified, it cannot fail. Patched: the line is removed; the uid and day claim stays with the earlier assertion that the rows are found by the scene's uid on day 2
  - `[low]` `[patch]` The day-2 loop in `LaterScene` asserts nothing when `scenes` is empty (verification-gap) -- verified. Patched: an assertion that day 2 has scenes
  - `[low]` `[reject]` The new tests assert wall-clock limits (2 s, 3 s) and fixed hangs, which can flake on a loaded host (verification-gap) -- the limits are the spec's (AD-17 and M-numbers); every one of these tests passed in the implement stage's runs and again in this pass; (inference) the limits leave room, since the measured values are 0.2 s and 0.1 s
  - `[low]` `[reject]` `TestAnIssueClosedEarlyEndsTheProcessAtOnce` takes its error baseline from a class-wide count (verification-gap) -- `OnBeforeOneTest` resets the game and the count is read after the staging; (inference) a process of an earlier test ends with its game's reset
  - `[low]` `[reject]` `State.Kpi` and `Figures` build the definitions list on the polled path (verification-gap) -- same root cause as the fourth row; measured state time unchanged
  - `[low]` `[reject]` `asOf` reaches the page on no live reply (intent-alignment) -- the spec's D3 and the lead's note; the matrix row is met at the page and unit surfaces and the mark exists for the first KPI that needs it
  - `[low]` `[reject]` The panel's tests run on fixtures, not on a live game (intent-alignment) -- `state-real.json` is a recorded live reply, `Test.State` checks the live shape against the contract, and the tablet spec plays a day on a live stack with the panel open
  - `[low]` `[reject]` DW-230 is exercised with a data-API close in place of the product's own task (intent-alignment) -- the spec's own test way (M3: same state, and `CleanUpIssues` is not one of AD-1's listed calls)
  - `[low]` `[reject]` No test covers a block that lasts beyond 30 s (intent-alignment) -- the matrix row says the error of today stays; the product's wait ends within 25 s, so the case needs a stuck product
  - `[low]` `[reject]` `dayCalls` is broader than the later effect's rows (intent-alignment) -- the spec's D4 names it, and the contract text says it
  - `[low]` `[reject]` The page owns its labels and one fixed sentence outside the value, source and call texts (intent-alignment) -- the spec's table of words, filed for the owner's veto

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
- the unit total: 748 before, 757 declared after the review pass (`SceneWork` 5, `ComposerRule` 3, and `SceneResponse` 1), **759 declared** after QA (`Boundary` 2 added). QA and review state the new total when they add a test.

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
- (once) The full unit gate on a fresh, uncapped `ocr-7-2-f1`, one call per batch or class: the list of `spec-7-1-the-warehouse-dashboard-task-4.md`'s `## Verification`, plus `SceneWork` alone -- expected: 756 declared, 756 passed (QA: 759, see the QA block below).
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

Recorded by the implement stage (each applied on a dev-loop stack, red observed, reverted, the tracked tree byte-identical afterwards):
- mutation: AC1: `kpiPart` in `web/js/view.js` no longer pushes the warning-threshold row → `e2e/real.spec.js` "the issue, the KPI, every figure with its label and source, the game rules, the calls and the busy-day line equal the reply" red (1 failed, 12 passed).
- mutation: AC2 (page): `figuresPart` and `kpiPart` ignore `asOf` → `e2e/real.spec.js` "the fallback of a forecast shows when the reply has one, and the real date only where the reply sends asOf" red (1 failed, 12 passed).
- mutation: AC2 (server): `Composer.ClockMarked` skips every entry (the mark is ignored) → `ComposerRule.TestAFigureAndAKpiOfAMarkedDefinitionCarryTheRealDate` red (four assertions: a figure of a marked KPI carries a date, the real date, the KPI's own read, the other list's marked KPI).
- mutation: AC3: the page's `readOnce` clears `ui.open` before each render (the open state is not kept across polls) → `e2e/real.spec.js` "three polls later the panel is still open, shows the new values, and the button still has focus" red (1 failed, 12 passed).
- mutation: AC4: `animation: scene-in var(--motion-scene) var(--motion-ease) both` on the panel in `web/theme/frame.css` (an animation, not a transition, because a transition does not run on an element that is inserted) → `e2e/real.spec.js` "reduced motion › the panel is all there at once and nothing animates" red (`document.getAnimations()` not empty).
- mutation: AC5: the path cells set `white-space: nowrap` in place of wrapping → `e2e/tablet.spec.js` red ("no table scrolls inside itself at this width": 125 px of scroll; the page itself would not scroll sideways, since the table's region catches the overflow).
- mutation: AC6: `State.DayCalls` selects only rows with an empty event uid (the old condition) → `LaterScene.TestAKeptLotIsWrittenOffTheNextMorning` red (both day-2 scenes miss the later effect's reads in `dayCalls`).
- mutation: AC7: the busy-day node is not built → `e2e/real.spec.js` red in two tests (the equal-to-reply test and the plain-lines test, 2 failed, 11 passed).
- mutation: AC8 (wait): `OnResponse` no longer calls `AwaitReport` → `SceneWork.TestANewGameAfterAnEarlyCloseTakesTheOrdinaryTime` red (the new game took 20095.61 ms, limit 2000; the backstop still gives 200).
- mutation: AC8 (retry): `ClearSceneWork` throws the first delete failure at once → `SceneWork.TestAHandoverWaitsForABlockedReportAndSucceeds` red (five assertions: the fingerprint after the handover and 5 seconds later, the waiting process count twice, the waiter seated at day 0).
- mutation: AC9: `ReportStep` no longer returns `end` for a refused run → `SceneWork.TestTheStepOfTheReport` red (three assertions).
- mutation: AC9 (integration): `AwaitReport` never reads `Reset.InProgress()` (the code is `0` in its place) → `SceneWork.TestAPlainResetDuringACompletionLeavesNothingBehind` red ("the processes' own endings are one row each: 0 row(s)"); reverted, the file's checksum equal to before.
- mutation: matrix row "No signal": `ReportStep` no longer answers `report` for a missing row → `SceneResponse.TestASceneProcessWithNoCacheRowReportsAtOnce` red (the process ended 10.1 s after the completion returned, at most 3); reverted, the file's checksum equal to before.

**QA (stage qa, 2026-12-12, files marked `(QA)`; every stack named `ocr-7-2-qa-*` and removed):**
- (QA) `src/OcuRush/Test/Boundary.cls`: `TestNoGameRuleSlotHoldsATypedNumber` (U-147: the code that fills the rules' slots types no number and reads `Lots.MINDAYS`; a typed value equal to the season's or the engine's own passes every filled-text test) and `TestTheRealClockMarkIsAskedWhereAFigureAndAKpiAreBuilt` (the `asOf` wiring through `Composer.Figures` and `State.Kpi`, which no entry exercises today because none is marked). Unit total **759 declared, 759 passed** (753 through `ci/unit-test.sh` in the 7.1 batches 1 to 7, singles and `SceneWork` alone, plus the 6 `LaterScene` and `BoardScene` methods each `All PASSED`; batch 6 split into `BoardRoles` and `PlayThroughBoardFault`). Hermeticity on a fresh stack: `Boundary SceneWork ComposerRule State` forward and `State ComposerRule SceneWork Boundary` reversed, 46 of 46 both ways.
- (QA) `tests/e2e/real.spec.js`: the test "the KPI value, both thresholds, a rule and a figure show as the reply sends them, whatever they are (nothing is typed in the page)" (14 tests now). The recorded replies hold 0 and 1 for the thresholds, so a typed 1 passed all 13 earlier tests.
- (QA) `tests/e2e/seat.spec.js`: "a handover with the panel open: the panel equals the live reply, and the next visitor gets a clean day 1 whose panel shows nothing of the old game" (4 tests now), on the live stack: the leaving player's open panel equals the reply it was drawn from; after the give-up the next visitor's day 1 has scenes and issue uids of its own, no choice, a panel equal to its own reply, and no id of the old game anywhere in its reply or its page.
- mutation: AC1: `kpiPart` no longer pushes the warning-threshold row -> `real.spec.js` "the issue, the KPI, every figure..." and the new "whatever they are" test red (2 failed, 12 passed); re-demonstrated by QA.
- mutation: AC2 (page): `kpiPart` and `figuresPart` ignore `asOf` -> `real.spec.js` "the fallback of a forecast shows ... only where the reply sends asOf" red (1 failed, 13 passed); re-demonstrated by QA.
- mutation: AC2 (server): `Composer.ClockMarked` skips every entry -> `ComposerRule.TestAFigureAndAKpiOfAMarkedDefinitionCarryTheRealDate` red (4 assertions); re-demonstrated by QA.
- mutation: AC2 (wiring): `Composer.Figures` pushes `tFigure` without `Dated` -> `Boundary.TestTheRealClockMarkIsAskedWhereAFigureAndAKpiAreBuilt` red ("each figure goes through Dated with the marks"); the line `If ClockMarked(...) Set tKpi.asOf = ...` removed from `State.Kpi` -> the same test red (two assertions) (QA, DW wiring gap).
- mutation: AC3: `readOnce` clears `ui.open` before each render -> `real.spec.js` "three polls later the panel is still open..." red (1 failed, 13 passed); re-demonstrated by QA.
- mutation: AC4: an `animation` on the panel in `frame.css` -> `real.spec.js` "reduced motion" red (1 failed, 13 passed); re-demonstrated by QA.
- mutation: AC5: the path cells set `white-space: nowrap` -> `tablet.spec.js` red ("no table scrolls inside itself at this width", 317 px); re-demonstrated by QA.
- mutation: AC6: `State.DayCalls` selects only rows with an empty event uid -> `LaterScene.TestAKeptLotIsWrittenOffTheNextMorning` red (both day-2 scenes miss the later effect's reads in `dayCalls`); re-demonstrated by QA.
- mutation: AC7: the busy-day node is not built -> `real.spec.js` red in two tests (2 failed, 12 passed); re-demonstrated by QA.
- mutation: AC8 (wait): `OnResponse` no longer calls `AwaitReport` -> `SceneWork.TestANewGameAfterAnEarlyCloseTakesTheOrdinaryTime` red ("in 20161.914 ms (at most 2000)"); re-demonstrated by QA.
- mutation: AC8 (retry): `ClearSceneWork` throws the first delete failure at once -> `SceneWork.TestAHandoverWaitsForABlockedReportAndSucceeds` red (five assertions, 2 processes, issues, analyses and tasks left); re-demonstrated by QA.
- mutation: AC9: `ReportStep` no longer returns `end` for a refused run -> `SceneWork.TestTheStepOfTheReport` red (3 assertions) and `TestAPlainResetDuringACompletionLeavesNothingBehind` red ("the processes' own endings are one row each: 0 row(s)"); re-demonstrated by QA.
- mutation: U-147 (engine text): a digit typed into the damp-day rule's text in `Composer`'s `Texts` -> `Boundary.TestNoEngineTextHoldsADigit` red (QA).
- mutation: U-147 (page text): a digit typed into `realWatching` in `WORDS` -> `tests/ci/web.test.sh` red (`digit-in-words`); reverted with the tree unchanged (QA).
- mutation: U-147 (threshold in the composer): `RuleSlots` sets the damp-air threshold to a typed number in place of the season's -> `ComposerRule.TestEachKindsRulesAreFilledFromTheRulesGiven` red (two assertions) (QA).
- mutation: U-147 (day count in the composer): `RuleSlots` types the days of good stock (the value of `Lots.MINDAYS`) -> every earlier test green; `Boundary.TestNoGameRuleSlotHoldsATypedNumber` red (two assertions) (QA).
- mutation: U-147 (figure in the page): `kpiPart` shows a typed `'1'` in place of the warning threshold -> every earlier `real.spec.js` test green (the recorded replies hold 1); the new "whatever they are" test red (Expected "5", Received "1") (QA).
- mutation: handover with the panel open: `Reset.ClearStore` keeps the call log and `State.DayCalls` drops its run condition -> `seat.spec.js` "a handover with the panel open..." red ("the next visitor holds a text of the old game"); a two-point mutation, since the selection by run alone keeps the old rows out of a new game's panel (QA).
- mutations_demonstrated=19. Each was applied to a copy of the file (the tree itself was edited only for the `web.test.sh` one, restored with the tree equal to before), compiled or copied into a throwaway stack, red observed, and the original compiled or copied back; `git status --short` after the pass lists only the QA files.
- (QA) Real-stack evidence, local profile, 2 CPUs (`ocr-7-2-qa-m`, Chromium, scripts in the session scratchpad): the new game after an early close (both issues closed by a job 0.5 s after each choice) answered 200 in 0.21 s, 0 waiting processes, the page showed day 0 0.81 s after the click. Rush Week gate once: pass, `advanceToReady.max` 1.977 s (game 5, day 1), `clickToApplied.max` 0.255 s (game 2, day 5, `supplier-friday`), `reset.max` 0.469 s. `ci/e2e.sh contract` 37 passed; `phases` 77, `frame` plus `tablet` 32, `real` 14, `seat` 4 passed on a fresh test stack; `dashboard.spec.js` 2 passed on a local stack; `web.test.sh` 23, `api-docs.test.sh` 45, `platform-facts.test.sh` 7 passed.
- DW-236, what a player sees while a new game waits (page at f19cd91 plus QA tests; the hold is the `SceneWork` one: the choice's issue is closed by a job 0.5 s later, the issue cache is told `workflow action triggered` right after `applied`, so the scene process is inside the product's 25 s wait; one scene process was confirmed inside it before each action): (a) New game during the hold: `POST /game` 23.01 s, day 0 on screen 23.5 s after the click; the old day-1 page stays as it was with only New game dimmed (`aria-disabled`), the status line empty, nothing says to wait; one `POST /game`, none repeated; three `GET /state` answered 409 `busy` (at 5, 11 and 17 s) that the page retries silently and that show as console errors only; button enabled again at the end. (b) The next visitor on a handover during the hold (queued before the give-up): the queue text ("Your place in the queue: 1. The game opens here when your turn comes. Keep this page open.") for 24 s, then day 0 (24.0 s after the give-up, up to one 5 s poll after the delete answered), no request error, `Next day` then shows day 1 in 2.3 s; the leaving player's `DELETE /seat` answered 200 after 22.0 s, the page showed the unchanged seat with the Give up button dimmed for 5.4 s, then "Your seat has ended." with the game gone, then "You gave up the seat." when the answer came. A visitor who arrives during the hold: `POST /seat` held 18 s, the page shows "Asking for a seat at the game." and "Loading the game." (words that tell the visitor to wait). (c) Within 5 s of a choice (no early close): New game 0.1 s after the choice `POST /game` 4.96 s (day 0 on screen at 5.4 s), 2.7 s after 2.40 s; handover 1.7 s after the choice `DELETE /seat` 3.34 s, 3.7 s after 1.35 s, the next visitor's day 0 about 3.9 s after the give-up click; what is on screen is the same as in (a): the old scene, New game dimmed, no line; no request error, none repeated. The pin for the line, for the review to add with it: in `tests/e2e/phases.spec.js`, `test.describe('actions and keys')`, beside "Next day is sent once however often it is pressed before the answer": serve `state: ['state-scenes', 'state-day0']` and `game: [{ status: 200, body: { run: 4, game: fixture('state-day0').game }, delayMs: 3000 }]`, press New game, then within the 3 s expect `#status` to have the text of the new `WORDS` entry (add it to `R1` of `support.js`; one plain line, no digit, which `web.test.sh` checks), `newGameButton` `aria-disabled="true"`, and `serve.count('game')` 1; after the answer expect `#status` empty and the button enabled. The same with `leave: [{ ..., delayMs: 3000 }]` for Give up, where `#seat [data-key="seat:line"]` must not read `R1.seatEnded` while the leave is pending. The line comes from `render()` in `web/js/main.js` (where `ui.busy` holds `new-game` or `give-up`), and the page's `GET /state` 409 `busy` answers need no change.
- DW-237: the fresh builds of this pass (`ocr-7-2-qa-f2`, 67 s up, then `h1`, the local `m` and the dashboard stack on cached layers) had one install with a warm-up game: "Warm: one game of fixture-3day played in 15.3 s; new game, run 2, at the starting fingerprint" -- no warm-up failure; DW-237 did not recur in 1 install (no `did not raise` text seen).

**Code review (stage cr, 2026-12-12; files marked `(CR)`; stacks `ocr-7-2cr-a` and `ocr-7-2cr-b`, test profile, both removed):**
- (CR) `web/js/main.js`, `web/js/view.js`, `tests/e2e/support.js`, `tests/e2e/phases.spec.js`: DW-236's waiting lines and their two pins (phases 79 passed, 77 before); `seat-fixtures.spec.js` 30 and the live `seat.spec.js` 4 passed with the change. `src/OcuRush/Test/ApiCase.cls`, `State.cls`, `SceneWork.cls`, `Boundary.cls`: `Boundary` 19, `State` 13 and `SceneWork` 5 passed (handover 23,747 ms, new game 220 ms, the process ended 0.0001 s after `confirmed`); `SceneResponse` 6 passed three times, the "No signal" test measured at 0.106, 0.103 and 0.102 s. `tests/ci` web 23, api-docs 45, platform-facts 7 passed. No `Test*` method was added to a unit class: the unit total stays **759 declared**. The install of `ocr-7-2cr-a` warmed up first time ("Warm: one game of fixture-3day played in 15.6 s"; `ocr-7-2cr-b` reused that build layer): DW-237 did not recur in 1 more install.
- mutation: DW-236 (new game): `render` no longer sets `WORDS.newGameWait` while `new-game` is busy -> `phases.spec.js` "while New game is on its way the status line says a new game is being set up, and it is sent once" red (Expected "Setting up a new game. Keep this page open.", Received ""); the give-up pin green (CR).
- mutation: DW-236 (give-up): `reads()` no longer pauses while `give-up` is busy -> `phases.spec.js` "while Give up is on its way the status line says the seat is being given up, and no read ends the seat before its answer" red (Expected "You have the seat.", Received "Your seat has ended."); the new-game pin green (CR).
- mutation: AC8 and AC9 staging (the early close): `SceneWork.CloseIssue` patches a uid that does not exist -> `SceneWork` red in `TestAnIssueClosedEarlyEndsTheProcessAtOnce`, `TestANewGameAfterAnEarlyCloseTakesTheOrdinaryTime` and `TestAHandoverWaitsForABlockedReportAndSucceeds` on the new `ClosedEarly` checks, and the handover on its 10,000 ms floor (3,771 ms); every earlier assertion of the three stayed green, which is what the patch closes (CR).
- U-147 (quoted number): `RuleSlots` with the days of good stock typed as `"21"` -> the old `TYPEDNUMBER` finds nothing, the new one finds it (checked offline on the method's text); the self-checks in `TestNoGameRuleSlotHoldsATypedNumber` hold the quoted forms (CR).
- Each mutation was applied to a copy (a class loaded into the stack, or `main.js` copied into its web folder), red observed, and the original loaded or copied back; the tracked tree was never mutated.

**Manual checks:**
- Open the panel on one scene of each kind on a local stack, at 1280 and 820 pixels: it reads as part of the frame, and each figure's source is true when its path is opened.

## Auto Run Result

Status: done
Blocking condition: none

**Implemented.** DW-230 is fixed in design (d): `OcuRush.Production.SceneProcess` waits in its own code (`AwaitReport`, `ReportStep`) on the `IssueCache` signal that `OcuRush Choice` notes, between `Apply` and `ReportAction`; it ends with no report when the run is refused (one refusal row) or the cache says `closed` or `workflow action error`, and reports as before with no row or after 15 s. `WorkflowActionStatus` stays in `OnResponse`. `OcuRush.Product.Analysis.ClearSceneWork` retries a delete that fails with 5803 for at most 30 s over the call (the backstop). The panel's data (`real.rules`, `figures[].label`, the `asOf` mark through `realClock` in `KpiDefinitions`, and DW-156's `dayCalls` selection) and the page (button, panel, `ui.open`, styles) are built as the spec's tables say. No visible string was changed, so nothing needs refiling. `asOf` shows on no live value (D3), as the spec says.

**Files changed (one line each).**
- `src/OcuRush/Production/SceneProcess.cls`, `src/OcuRush/Product/Analysis.cls`, `src/OcuRush/Store/IssueCache.cls`, `src/OcuRush/Engine/Reset.cls` (class doc only): the wait, the retry and the signal's reader.
- `src/OcuRush/Engine/Composer.cls`, `State.cls`, `src/OcuRush/Install/KpiDefinitions.cls`: texts, labels, rules, `asOf`, the `dayCalls` selection.
- `web/js/view.js`, `web/js/main.js`, `web/theme/frame.css`: the panel.
- `tests/contract/state-shape.json`, `docs/api.md`, nine `tests/e2e/fixtures/state-*.json`, new `tests/e2e/fixtures/state-real.json`: the contract and fixtures.
- New `src/OcuRush/Test/SceneWork.cls` (5 tests); changed `Test/SceneResponse.cls` (signal noted in two tests; one test added in review), `ComposerRule` (3 tests), `State`, `StateRule`, `LaterScene`, `HumidityScene`, `Boundary`, `SeatHandover`, `ApiCase`, `Clock` (the allowed-clock list gains `Analysis:ClearSceneWork`).
- New `tests/e2e/real.spec.js`; changed `support.js`, `phases.spec.js`, `frame.spec.js`, `tablet.spec.js`, `dashboard.spec.js` (the scene-process wait removed).
- `docs/handoff/platform-facts.md` (M17 corrected, M18 to M22); `content/fixture-3day/playthrough.json`, `content/rush-week/playthrough.json` (regenerated on the final engine).

**Review.** Four layers, 30 findings: high 0, medium 1, low 29 (the rows are in the triage log). Patches applied: 4 (1 medium, 3 low), all in tests: `SceneResponse.TestASceneProcessWithNoCacheRowReportsAtOnce` (the "No signal" row had no test through the process), the AC9 integration test's mutation line, and two assertions in `LaterScene` (a self-comparison removed, an empty-loop guard added). No engine file changed in the review pass, so the engine hash and both `playthrough.json` reports are those of the implement stage's final tree. Deferred: none. Rejected: 26, each with its reason in the log. Follow-up review recommended: false (one medium patched, no high; patches are tests only).

**Verification (implement stage, on stacks named `ocr-7-2-*`, all removed).**
- Unit totals: 756 planned and declared, 756 passed at the implement stage's gate (13 batches on a fresh `f1`; batch 6, the PlayThrough classes, took 649 s; `Clock` failed once on `Analysis:ClearSceneWork` and passed after the allowed-list entry); 757 declared after the review's one added test; the review pass re-ran `SceneResponse` (6 of 6), `SceneWork` (5 of 5) and `LaterScene` (4 of 4) green on a fresh stack (the first `ci/stack.sh up` of that stack failed in the install's warm-up game, "did not raise this scene's issue within 10 seconds", and the second succeeded; host load, not the change). Hermeticity (`SceneWork SceneResponse State ComposerRule`, then reversed): 32 of 32 both ways.
- DW-230 reproduction, test profile, issue closed over the data API 0.5 s after the choice. Before (base engine): `POST /game` failed after 10.01 s, game left `resetting`, fingerprint not restored (2 issues, 2 analyses, 2 tasks, 2 processes); the scene process ended 19.94 s after `confirmed`. After: `POST /game` 200 in 0.204 s with the starting fingerprint; the process ended 0.0001 s after `confirmed`, no error row. Handover while a report is blocked inside the product's 25 s wait: 200 after 23.8 s, fingerprint exact, still exact 5 s later.
- Long-reset check (Chromium through the stack's own web server, report held inside the product's wait): a new game and a give-up with a visitor waiting each answered 200 after 19.5 s; no error line, exactly one `POST /game`, the waiting visitor's polls started no second reset (run +1 only), fingerprint exact, button enabled again. The hosted demo's front end may time out differently (not measured here).
- State size and time, busiest Rush Week day (day 3, three scenes, median of five reads): 23,287 B and 50.4 ms before; 26,521 B and 50.8 ms after.
- Rush Week gate, alternating on one host, 2 CPUs (before is the base tree, after the final tree). `advanceToReady.max`: 2.355, 2.024, 2.101 before; 1.857, 1.945, 2.102 after. `clickToApplied.max`: 0.264, 0.214, 0.225 before; 0.241, 0.226, 0.257 after. `reset.max`: 0.486, 0.448, 0.505 before; 0.437, 0.413, 0.424 after. Slowest click before (run 1, game 3 day 3, `supplier-wednesday` / `wednesday-truck-reorder`): sent 0.029, completing 0.029, facts 0.059, read 0.114, settle 0, close 0.089, state 0.025. Slowest click after (run 3, game 4 day 1, `supplier-monday` / `monday-truck-reorder`): sent 0.033, completing 0.033, facts 0.069, read 0.104, settle 0, close 0.078, state 0.025. No gate run failed on a timing limit; the three "before" runs exit 1 only because that stack's engine hash is the base tree's (their results read pass).
- Fixture gate on a fresh test-profile stack: pass, `advanceToReady.max` 2.11, `clickToApplied.max` 0.236, `reset.max` 0.327; Rush Week on the same stack after `content-reload.sh`: pass (1.948, 0.237, 0.365); `bash ci/gate.sh content`: `PASS content`.
- Playwright (each on a fresh stack): contract 37, frame 31, tablet 1, motion 5, season 1, seat-fixtures 30, art 38, phases 77, real 13, all passed; `dashboard.spec.js` three times on a local stack, 2 passed each (45.4, 41.1, 44.9 s), with no wait for the scene processes in the file.
- Install test: rc=0, `elapsed=69`. `ci/gate.sh shell` and `ci/gate.sh paths`: PASS. `tests/ci` web, api-docs and platform-facts checks: 23, 45 and 7 passed in the review pass.
- Mutations (each applied, red observed, reverted, tracked tree unchanged; the lines are in `## Verification`): AC1 to AC9 as listed, plus the AC9 integration test and the "No signal" test added in review. AC4 used an animation because a transition does not run on an inserted element; AC5's red is the "no table scrolls inside itself" assertion; AC8 (wait) went red on the 20,095 ms timing assertion while the backstop still gave 200.
- Failed gate runs: none on a timing limit.

**Residual risks and notes for the lead.**
- The wiring of `asOf` through `Composer.Figures` and `State.Kpi` is pinned only through `Dated` and `ClockMarked` (triage row, low, `reopen_if`: a KPI of `KpiDefinitions` carries `realClock`). The story that marks the first KPI should add a test through `Figures` and `Kpi`; it needs a list argument on both.
- A reset within about 5 s of a choice still waits for the product's own completion lock (M5), known and recorded by the lead.
- If the product closes the issue in the at most 0.1 s between the signal and the report, the process is blocked as before and the backstop makes the reset take up to about 20 s.
- Any later change to a non-test class under `src/OcuRush` changes the engine hash: regenerate both `content/*/playthrough.json` reports from gate runs on that tree.
- Rule 22: the implement stage ran one `rm -f` on two non-existent paths with `$N` (a zsh splitting slip); no effect.
