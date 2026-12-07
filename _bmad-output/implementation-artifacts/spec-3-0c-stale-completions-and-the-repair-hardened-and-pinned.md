---
title: 'Story 3.0c: Stale completions and the repair, hardened and pinned'
type: 'bugfix'
created: '2026-12-05'
status: 'done'
baseline_revision: '80bf6d46f0f15884691692202d3d9df67b6f3b7d'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-0b-every-scene-reaches-a-final-state.md'
warnings: [oversized]
deferred:
  - summary: >-
      The branches of RepairOne that stage a failing report or a product status the repair leaves have no test.
    evidence: |-
      The removed test of a failing report depended on the cache-based 25 s block. The remaining tests reach only the mark path and the gone issue. A mutation that marks `repaired` after a failed report would pass every ChoiceRepaired test. A test needs a double of ReportAction or an issue at status workflow action error.
    location: >-
      src/OcuRush/Engine/Advance.cls RepairOne
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Late or repeated product work can still do harm (Epic 2 retro R2, R6, R7, R11, R12; DW-117). A `ChoiceRequest` carries no `ChosenAt`, so a request still queued when its decision is replaced completes the workflow with the old letter while working as the new decision. A completion with another letter makes `Choice.Seen` throw. A late completion with the new decision's letter counts as an `Apply` error against it (DW-117). `Repair` trusts the issue cache and has no attempt cap, so a closed issue blocks every advance for 25 s. The scene process recomposes a settled scene. A retried advance on a day with no live scene plays a second day. `Store.Game.Current` fails open. Retro R14, R15 and R16 are not pinned by tests, and nothing bounds the engine log's growth under a burst of failing public requests (DW-116, owner condition U-41 (b)). Story 3.0c, sprint key `3-0c-stale-completions-and-the-repair-hardened-and-pinned`.

**Approach:**
- A decision's own completion is tied to its `ChosenAt`. The request carries it, `OcuRush Choice` marks the decision as being completed before it calls the product, and `Apply` refuses any completion that is not the decision's own before it can count as an error.
- `Repair` reads the issue first and gives up after two attempts.
- The scene process skips settled scenes and other scenes' issues.
- An advance that finishes a `raising` day stops there.
- `Game.Current` throws on an SQL error.
- The log writer keeps no row past a cap and writes one marker row when it reaches the cap.
- New tests pin R14 to R16.

## Boundaries & Constraints

**Always:**
- **R2 (a): the request carries its decision.** `Decision.Claim` also reads `ChosenAt` (`row.chosenAt`, a number), and `DecisionAdapter` puts it on the new `ChoiceRequest.ChosenAt` (`%Numeric(SCALE = 6)`). `ChoiceOperation.Complete` makes no read of `ChosenAtOf` and uses `pRequest.ChosenAt` for every step. After `Refuses`, and before `CompleteWorkflow`, it marks the decision with the new `Decision.MarkCompleting(sceneId, run, chosenAt, 1)`: one SQL `UPDATE` that sets `Completing` where `SceneId`, `Run` and `ChosenAt` match, with no lock and no transaction. It returns the number of rows changed. A `chosenAt` of "" changes none. When no row is changed, the decision was replaced or is gone, and the request is refused: it writes one `refusal` row `replaced` (`Stopped`, source `COMPLETESOURCE`), returns OK and sends nothing. Two places also mark or unmark the decision:
  - On `CompletedBefore`, when the decision is still `pending`, `Complete` unmarks it (`MarkCompleting(…, 0)`) before `Reanalyze`.
  - `Reanalyze` marks it again just before its own `CompleteWorkflow`. Zero rows changed there is the same `replaced` stop, from `REANALYZESOURCE`.
- **R2 (b) and DW-117: only the decision's own completion counts.** A completion is the decision's own only while the decision has the completion's letter and `Completing` = 1. Otherwise it is the refusal `stale-completion`, and it is decided before anything could error or be counted:
  - `Seen` reads `Letter`, `ChosenAt` and `Completing` with the option and refuses there. It no longer throws on a letter mismatch, and it returns `chosenAt`.
  - `Carry`'s authoritative `Refusal`, under the world lock, gives `stale-completion` after `no-decision` when the `pending` decision of that run no longer has `seen.chosenAt` and `Completing` = 1.
  - `CountError` counts only a decision of that run that is `pending` with the letter, `ChosenAt` = the seen `chosenAt` and `Completing` = 1. When `Work` has no `chosenAt` (an error before the decision was read), nothing is counted.
  - `Record` sets `Completing` 0 on every new or replaced decision. `RefusalText` gives the code its words. `Apply` logs the refusal as it logs every refusal.
- **R6: the repair reads the issue and stops after two tries.** `Repair` lists the decisions of the current run that are `applied` and `actionError`, with the new `Decision.Repairs` below `Advance.REPAIRATTEMPTS` (2). For each one, with no lock, under the turn, it:
  1. reads the issue through the list (`ReadIssue`, context `{run, day, eventUid}`), which AD-3 allows because `actionError` is final, and notes the status it read in the issue cache;
  2. acts by `RepairOf` on the product's status: `report`, then `IssueCache.Note(closed)` and `MarkProduct(… "actionError", "repaired")` on OK; `mark` gives `MarkProduct` with no report; a gone issue or any other status does nothing.

  An attempt that does not end `repaired` (a read error, a gone issue, another status, a report error) adds 1 to `Repairs` through the new `Decision.CountRepair(sceneId, run)`, which is one SQL `UPDATE` with no transaction. It also writes one `failure` row, code `repair-error`, source the new `Advance.REPAIRSOURCE` = `OcuRush.Engine.Advance:Repair`, with the run, the decision's day and the scene, and text that says why and "attempt n of 2". These errors are not returned. The SQL error of the listing still is. The issue cache no longer decides anything.
- **R7: the scene process skips settled scenes and other issues.** In `SceneProcess.OnRequest`, after the run check: a scene whose status is `applied` or `failed` ends with one `refusal` row `scene-settled`. A scene whose `IssueId` is not "" and is not `pRequest.issueId` ends with one `refusal` row `not-its-issue`. Each returns OK and composes, keeps and sends nothing. `Scene.KeepView` also updates only a row whose status is neither `applied` nor `failed`. Its 0 is the existing `scene-gone` stop, whose text adds "or it is settled".
- **R11: an advance finishes a raising day and stops there.** `Advance` notes whether the game was `raising` when it began. When it was, and the refusal check then passes (no live scene is left), it does not plan. It returns OK with `summary.day` and `summary.date` from the game row, `world` "" and `events` the day's `Store.Scene` rows as `{uid, kind, scene, facts: ""}`. The route then answers `200` for that day with its events. The other paths do not change: a day still `raising`, or one with a live scene, is still `day-in-play`.
- **R12: `Game.Current` fails closed.** `Current()` returns `..Row(..#CURRENTSQL)`. The new public `Row(sql)` returns the row its `SELECT ID …` names, "" when it names none, and throws a status that names the `SQLCODE` when the statement fails. Every caller already runs inside a `Try` (the implement stage confirms each call of `Game).Current()` and `Reset).InProgress()` in `src/OcuRush` outside `Test`), so stale or reset work stops with an error instead of going on.
- **DW-116: a row cap in the log writer.** `Log.Save` is the one place a row is written, for `Record` and `Flush` alike. It counts the rows as `MAX(ID) − MIN(ID) + 1` (0 when the log is empty), read with two `SELECT TOP 1 ID … ORDER BY ID [DESC]`.
  - At `ROWMAX` (10,000) rows, it saves in place of the entry one marker row: `failure`, code `log-full`, source `CAPSOURCE` = `OcuRush.Engine.Log:Save`, the entry's run and day, no subject. Its text names `ROWMAX` and the first kept-out entry's code and source, and says that no more rows are written until older ones are removed.
  - Past `ROWMAX` it writes nothing.
  - A dropped entry returns OK. An error reading the count is returned, and nothing is written.
  - The cap holds for every writer, `Turn.Failed` and `Turn.Serve` included. The span is a safe upper bound of the count, because deletions only make the cap reached sooner.
- **Unchanged:** the AD-3 decision statuses and `productStatus` values, the state's keys, `tests/contract/state-shape.json`, `Choice.Accept` and `Verdict`, `ENGINEGRANTS`, `OcuRushPlayer` and the engine role.
- **AD-1, AD-19, Concurrency.** No product, REST, cube or production call is made under the world lock. `Choice.Accept` and `Verdict`, `ENGINEGRANTS`, `OcuRushPlayer` and the engine role are unchanged. The one gateway change is a new last argument `item = "OcuRush Scene"` of the test-support method `Product.Production.DriftSceneItem` (letter (h)). No new clock read. Tests wait in `Hang` loops and never read a clock.

**Never:**
- No edit to the architecture spine, `epics.md`, `Product/Security.cls`, the web application settings, the shape file or `irislib/`/`irissys/`. No storage block edited by hand: the compiler writes it, and the implement stage exports it back.
- No refusal of a re-choice while an earlier completion may be in flight. AD-3's 15 s rule and `Accept` stay as they are.
- No deletion of rows by the log writer (the purge is 8.2's). No rate limit that reads a clock.
- Not in scope: the log's kept days and purge (8.2), the installer's resets outside the turn (5.1), and the stale scene process response that arrives in the milliseconds between a re-choice's mark and its product answer (Design Notes, residual).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Queued request of a replaced decision (R2 a) | `OcuRush Choice` disabled; choose A; at 15 s choose C; enable | one completion of the scene (C, 200); one `replaced` row from `Complete`; decision `applied`/`confirmed`/C | the refused request returns OK |
| Other letter (R2 b) | decision A, `Completing` 1; completion C | `Apply` OK, refusal `stale-completion`; nothing written or counted; `OnResponse` OK, reports nothing | logged as a refusal |
| Late completion with the same letter (DW-117) | the scene item disabled while A completes; at 15 s choose A again; enable; a ledger line staged so the choice cannot be carried out | the late completion is refused `stale-completion`; the new decision's own completion errors once: `ApplyErrors` 1, scene `ready` (not `failed`) | `Apply` returns the own error |
| Closed issue under repair (R6) | `actionError`; the product closed the issue, the cache says triggered | `POST /day/advance` `200` within 2 s; `repaired`; no report | none |
| Repair that cannot finish | `actionError`; issue deleted; three advances refused `season-over` | issue reads 1, 1, then 0; `Repairs` 2; two `repair-error` rows; still `actionError` | not returned |
| Settled scene or another issue (R7) | analysis request for a scene `failed`/`applied`, or whose `IssueId` differs | no view, task or option written; one row `scene-settled` / `not-its-issue` | OK |
| Retried advance (R11) | phase 1 of a day with no event committed, game `raising` | `POST /day/advance` `200` with that day and `events` `[]`; game still on that day; the next advance plays the following day | none |
| SQL error (R12) | `Game.Row` with a failing statement | throws a status naming the `SQLCODE` | caller's `Try` |
| Burst (DW-116) | log filled to `ROWMAX` − 3; 20 failing requests through `/engine/failed` | 3 `Turn:failed` rows and 1 `log-full` row, nothing more; every answer as before | dropped entries return OK |

</intent-contract>

## Code Map

- `src/OcuRush/Production/ChoiceRequest.cls`: properties l.7-20 (add `ChosenAt`, `%Numeric(SCALE = 6)`), class doc l.1-3. Storage from the compiler.
- `src/OcuRush/Store/Decision.cls`: class doc l.1-9; `ChosenAt` l.40, `Sent` l.43 (add `Completing As %Boolean [InitialExpression = 0]` and `Repairs As %Integer [InitialExpression = 0]` after them); `Claim` l.65-80 (SELECT and `row` add `ChosenAt`); `MarkProduct` l.109-119 is the shape for `MarkCompleting` and `CountRepair`. Storage from the compiler.
- `src/OcuRush/Production/DecisionAdapter.cls` l.27: set `ChosenAt`.
- `src/OcuRush/Production/ChoiceOperation.cls`: class doc l.1-14 (ChosenAt is the request's now); `Stopped` l.64-67 (reuse, code `replaced`); `Complete` l.89-107 (l.97 `ChosenAtOf` goes); `Reanalyze` l.125-159 (mark before l.154); `Confirm` l.180-205 unchanged.
- `src/OcuRush/Engine/Choice.cls`:
  - class doc l.1-15;
  - `Record` l.185-222 (l.209: also `Completing = 0`, `Repairs = 0`);
  - `Apply` l.239-251 (passes `chosenAt` from `Work` to `CountError`);
  - `Work` l.254-278;
  - `RefusalText` l.282-285;
  - `Seen` l.321-361 (l.324 SELECT; l.331-333 the throw becomes the refusal);
  - `Carry` l.399-431 (passes `seen.chosenAt`);
  - `Refusal` l.438-447;
  - `CountError` l.457-489 (l.465 condition).
- `src/OcuRush/Engine/Advance.cls`:
  - class doc l.1-20;
  - `Advance` l.59-97 (note `raising` at l.63-66; return after the refusal check l.69-74);
  - `InFlight` l.400 unchanged;
  - `Repair` l.418-447 (rewritten as above; `RepairOf` l.450-454 reused on the product's status; `ReadIssue` l.459-465 reused);
  - new `REPAIRATTEMPTS`, `REPAIRSOURCE` beside `SETTLESOURCE` l.50.
- `src/OcuRush/Production/SceneProcess.cls` `OnRequest` l.24-68 (insert after l.55); class doc l.1-8.
- `src/OcuRush/Store/Scene.cls` `KeepView` l.46-62 (SQL l.55, doc).
- `src/OcuRush/Store/Game.cls` `Current` l.22-28 → `CURRENTSQL`, `Row`.
- `src/OcuRush/Store/IssueCache.cls` class doc l.1-7 (the repair notes the status it read and no longer decides by the cache).
- `src/OcuRush/Engine/Log.cls`: class doc l.1-17 (cap, codes); new `ROWMAX`, `CAPSOURCE`; `Save` l.180-186 (the cap, the marker); a private `Rows()`.
- `src/OcuRush/Product/Production.cls` `DriftSceneItem` l.226-253: last argument `item`, used at l.239-240 and in its doc. The callers stay as they are (the default).
- `docs/api.md` l.11 (the `POST /day/advance` row): the repair sentences and R11.
- Read-only: `Engine/Reset.cls` `Execute` l.79-100 (the order R15 pins: `SyncCubes` l.91, `ClearIssues` l.93); `ci/content-gate.sh` l.66-69 (timeout check), l.190-193 (expiry); `ci/bounded.sh`; `Engine/PlayThrough.cls` `PlayDay` l.233 (it waits on the state, so R11 does not change it); `Engine/Turn.cls` (the reply's `game` comes from the game row, l.132-134).
- Test anchors:
  - `Test/GameCase.cls`: `InsertDecision` l.287-294 (also sets `Completing` = `sent`), `LogRows`, `MarkEngineLog`, `RemoveEngineLogRows`.
  - `Test/ApiCase.cls`: `ReadyScene` l.197, `Choose` l.82, `AdvanceDay` l.98, `Post` l.75, `Request` l.33.
  - `Test/Choice.cls`: `Completions` l.74, `WaitCompleted` l.91, `WaitConfirmed` l.104, `SentFlag` l.47.
  - `Test/ChoiceConfirmed.StageApplyError`; `Test/ChoiceApplied.cls`: `Frozen` l.61, `LotOf`, `Text`, `MARKDOWN`, `DONATE`; `Test/ChoiceAgain.cls` `KEEP`, `Stored`.
  - `Test/ChoiceHosts.cls` l.34-53 (the claim row's JSON gains `chosenAt`), l.123-140 (the `MarkProduct` test shape), `PausePoll`, `Product`, `CachedStatus`.
  - `Test/Scene.cls`: `RunStale` l.333-357 (new modes), l.401-407 (steps string); `Test/ResetWorkDouble.cls` (add a `SyncCubes` note `cubes`).
  - `Test/Advance.cls`: `AssertFailsAfterTheSceneTime` l.683-702 (`byAdvance` 1 now needs two advances), `PlanAndEvents` l.47.
  - `Test/Routes.cls`: probe `/engine/failed` l.264-276.
  - `Test/SceneResponse.cls` l.105-122 (the letter-C test), l.147-166 (doc: the advance reads the list).
  - `Test/ChoiceRepaired.cls` l.78-122 (tests 2 and 3).
  - `tests/ci/content-gate.test.sh`: shim l.175-205, `gate` l.291.

## Tasks & Acceptance

**Execution** (in this order):
- `src/OcuRush/Store/Game.cls` -- `CURRENTSQL`, `Row`, `Current` -- R12.
- `src/OcuRush/Production/ChoiceRequest.cls`, `src/OcuRush/Store/Decision.cls`, `src/OcuRush/Production/DecisionAdapter.cls` -- `ChosenAt`, `Completing`, `Repairs`, `Claim`, `MarkCompleting`, `CountRepair`, docs. Compile, then export each storage block back -- R2, R6, DW-117.
- `src/OcuRush/Production/ChoiceOperation.cls` -- mark, unmark and mark again; the request's `ChosenAt`; docs -- R2 (a).
- `src/OcuRush/Engine/Choice.cls` -- `stale-completion` in `Seen`, `Refusal` and `CountError`; `Record` resets the mark; docs -- R2 (b), DW-117.
- `src/OcuRush/Engine/Advance.cls` -- R11's stop; the new `Repair`; docs -- R6, R11.
- `src/OcuRush/Production/SceneProcess.cls`, `src/OcuRush/Store/Scene.cls`, `src/OcuRush/Store/IssueCache.cls` -- R7's two refusals, the `KeepView` guard, docs -- R7.
- `src/OcuRush/Engine/Log.cls` -- the cap and the marker; the codes in the class doc -- DW-116.
- `src/OcuRush/Product/Production.cls` -- `DriftSceneItem`'s `item` -- test support (h).
- `docs/api.md` -- the `POST /day/advance` row:
  - "First it repairs …" now says the server reads the choice's issue from the product. A closed issue is only marked `repaired`. An issue that still waits for its workflow action is reported, and reads `repaired` once the product closes it. One in workflow action error, or that the product no longer holds, is left as it is. A choice still not repaired after two advances is left `actionError`.
  - It adds: "If the day is still being raised because an earlier advance stopped part way, the advance finishes that day and answers it with its events; it does not also play the next day."
- `ci/content-gate.sh` unchanged. `tests/ci/content-gate.test.sh` gets two `check` lines (R16):
  - With `OCR_CONTENT_GATE_TIMEOUT=2` and a shim whose `PlayThrough` session sleeps 30 s (new `SHIM_HANG`), the gate exits 1 with `passed its time limit of 2 seconds`, copies nothing, and returns within 15 s (bash `SECONDS`).
  - `OCR_CONTENT_GATE_TIMEOUT=abc` exits 2 with its line and calls docker never.
- Shared surfaces (update each test that pins the old shape):
  - `GameCase.InsertDecision` sets `Completing` = `sent`.
  - `ChoiceHosts` claim JSON.
  - `ChoiceApplied:TestEffectWorkThatIsStale…`: the C call is now OK with refusal `stale-completion`; the log codes read `…,refusal:stale-completion,…`; the doc says so.
  - `ChoiceApplied:TestAnApplyThatErrorsOnEveryAttempt…`: the two C calls are refusals, still not counted.
  - `SceneResponse:TestAnErroringApply…` becomes `TestACompletionWithAnotherLetterIsRefusedAndReportsNothing`: not an error, one `stale-completion` row, the issue triggered, nothing reported.
  - `SceneResponse:TestASceneProcessThatCloses…`: doc only.
  - `Advance.AssertFailsAfterTheSceneTime` with `byAdvance` 1: the first advance answers day 1 with no refusal, the second day 2.
  - `Scene:TestAResetClearsTheWorkAfterTheMark…`: steps `work resetting 1 analyses|cubes|issues|work resetting 0 analyses`.
  - Also search `src/OcuRush/Test` for `letter C`, `ChosenAtOf`, `"letter"`, `Claim(`, `Repair`, `repaired`, `KeepView`, `DriftSceneItem(`, `Game).Current`, `"|2"` after `Advance(` and for exact engine-log row counts.
- Tests (each a new `Test*` method unless marked; the declared count is computed by `ci/unit-test.sh` and becomes 409 + 9 = 418):
  - **New** `src/OcuRush/Test/ChoiceStale.cls` (extends `Test.ApiCase`; real unauthenticated HTTP and the real production; its `OnAfterOneTest` first puts the production back with `Production.EnsureProductionItems(Install.ProductionItems.ForActiveSeason(), .c)` and asserts OK; each test waits until its confirmation has ended):
    - `TestARequestOfAReplacedChoiceCompletesNothing` (matrix row "Queued request …"; `DriftSceneItem("", "", 0, 1, "OcuRush Choice")`; the first request's row in `OcuRush_Production.ChoiceRequest` carries the decision's `ChosenAt`; keep is option C, lot 1,804).
    - `TestALateCompletionWithTheSameLetterIsRefusedAndNotCounted` (matrix row "Late completion …"; `StageApplyError`; the scene item disabled after `ReadyScene`; the wait for the first completion's 200; the re-choice of the markdown after the state shows `failed`; then the item enabled; poll until one `stale-completion` row and `ApplyErrors` 1, at most 20 s).
  - `src/OcuRush/Test/ChoiceApplied.cls` `TestALateCompletionWithTheDecisionsLetterIsRefusedBeforeItCounts`:
    - setup: `ReadyScene`; `InsertDecision(A, sent 1)`; the ledger line `<scene>-L1` written as in 3.0b's test; `Completing` set to 0 by SQL.
    - `Apply(…, "A")` is OK with refusal `stale-completion`. `ApplyErrors` stays 0, nothing is written, one refusal row.
    - With `Completing` back at 1, `Apply` errors and `ApplyErrors` is 1.
  - `src/OcuRush/Test/ChoiceHosts.cls` `TestTheCompletionMarkHoldsOnlyForItsChosenAt`: `PausePoll`; a row is inserted. `MarkCompleting` with another `ChosenAt`, another run or "" changes 0 rows. With the row's own values it changes 1 and `Completing` reads 1; `to` 0 sets it back.
  - `src/OcuRush/Test/ChoiceRepaired.cls`: test 2 is rewritten as `TestTheRepairReadsAClosedIssueAndMarksItWithoutAReport` (matrix row "Closed issue …"; the cache reads `closed` afterwards). Test 3 is rewritten as `TestARepairThatCannotFinishIsTriedTwiceAndThenLeftAlone` (matrix row "Repair that cannot finish": `Dataset.DeleteRecord("issues", issue, {run})`; the game put at day 3 as test 2 did; reads counted with `ChoiceConfirmed.Letters(…, "L")`). Class doc.
  - `src/OcuRush/Test/Scene.cls` `TestARequestForASettledSceneOrAnotherIssueWritesNothing`: `RunStale` gains the modes `failed`, `applied` (scene status by SQL) and `issue` (`IssueId` = `OCR-test-other-issue`). For each: no task, no waiting process, no option, no view, and one row with the code. `TestKeepingAViewUpdatesOnlyTheSceneOfItsRun` also asserts that a `failed` scene keeps no view.
  - `src/OcuRush/Test/Routes.cls`:
    - `TestARetriedAdvanceFinishesTheRaisingDayAndPlaysNoOther` (matrix row "Retried advance": `World.Plan(1)` and `Advance.Commit(plan, [])`, then `POST /day/advance` twice: day 1 with `events` `[]`, then day 2; `AssertFits` is not needed).
    - `TestABurstOfFailingRequestsStopsAtTheLogsRowCap` (matrix row "Burst": filler rows by SQL `INSERT` into `OcuRush_Engine.Log` with source `OcuRush.Test.Routes:filler`; the test fails at once if the log already holds `ROWMAX` − 3 rows or more; each probe answer 200; then one direct `Log.Refusal` writes no row; the count is `ROWMAX` + 1; `GameCase`'s teardown removes every row after the mark).
  - `src/OcuRush/Test/Advance.cls` `TestTheGameRowReadFailsClosedOnAnSqlError` (`Row("SELECT ID FROM OcuRush_Store.NoSuchTable")` throws, its text names `SQLCODE`; `Row` with `WHERE 1 = 0` is ""; `Current()` is the game row).
  - `src/OcuRush/Test/Choice.cls` `TestAChoiceWhoseRecordFailsRollsBackAndReleasesTheLock` (R14):
    - setup: `ReadyScene`; the option's `letter` in the scene's stored `View` set by SQL to `ABCDEFGHIJ`, longer than `Decision.Letter` holds.
    - `Choice.Accept` returns an error.
    - Afterwards `$TLevel` is 0, `WorldLock.Held()` is 0, and there is no `Decision` row and no `IssueCache` row of the issue (the cache row was saved inside the rolled-back transaction).
  - `tests/ci/content-gate.test.sh`: the two checks above, and the header lines.

**Acceptance Criteria:**
- AC 1 (R2, AD-3, AD-5; real HTTP): Given a choice whose request waits in `OcuRush Choice`'s queue while the decision is replaced by a choice of another option, when the queue runs, then the old request completes nothing and writes one `replaced` row, and the new choice is carried out and confirmed with its own letter. A completion with a letter that is not the decision's is the refusal `stale-completion`: no error, nothing written, nothing reported. (`ChoiceStale:TestARequestOfAReplaced…`, `ChoiceHosts:TestTheCompletionMark…` and the claim test, `SceneResponse:TestACompletionWithAnotherLetter…`, `ChoiceApplied:TestEffectWorkThatIsStale…`)
- AC 2 (DW-117, AD-3; real HTTP): Given a completion of an expired decision that reaches the scene process after the same option was chosen again, when it is applied, then it is refused `stale-completion` and not counted, and only the new decision's own completion counts toward `APPLYATTEMPTS`. (`ChoiceStale:TestALateCompletionWithTheSameLetter…`, `ChoiceApplied:TestALateCompletion…`)
- AC 3 (R6, AD-3, AD-1 (f), Product defects; real HTTP): Given an `actionError` decision whose issue the product has closed, when the player advances, then the issue is read, the decision reads `repaired`, nothing is reported, and the advance answers within 2 seconds. Given one whose repair cannot finish, then it is tried on two advances, with one `repair-error` row each, and never again. (`ChoiceRepaired`)
- AC 4 (R7, AD-2, AD-5): Given an analysis request for a scene that is `applied` or `failed`, or whose issue is another, when the scene process runs, then it writes no view, task or option and logs one refusal. (`Scene:TestARequestForASettledScene…`)
- AC 5 (R11; real HTTP): Given a day whose phase 1 committed with no scene and whose phase 2 never ran, when the player advances, then the answer is `200` for that day and the game stays on it. The next advance plays the following day. (`Routes:TestARetriedAdvance…`; `Advance` with `byAdvance` 1)
- AC 6 (R12): Given an SQL error reading the game row, when it is read, then a status naming the `SQLCODE` is thrown and no empty row is returned. (`Advance:TestTheGameRowReadFailsClosed…`)
- AC 7 (R14, R15, R16): Given a `Record` that fails inside its transaction, then the transaction is rolled back and the world lock released. Given a reset, then the cubes are synced before the issues are cleared. Given a content gate past its time limit, then it exits 1 with its line, and a bad limit exits 2. (`Choice:TestAChoiceWhoseRecordFails…`, `Scene:TestAResetClearsTheWorkAfterTheMark…`, `tests/ci/content-gate.test.sh`)
- AC 8 (DW-116, U-41 (b), AD-5, AD-18; real HTTP): Given a log 3 rows short of `ROWMAX`, when 20 failing public requests arrive, then the log gains 3 rows and one `log-full` marker and nothing more, every answer is unchanged, and any later writer adds no row. (`Routes:TestABurstOfFailingRequests…`)
- AC 9 (AD-1, AD-19, AD-7, AD-17): Given the story's tree on fresh `ocr-3-0c-*` stacks, when the unit gate (`Test.Boundary` and `Test.Clock` among the classes), the shell suites and `bash ci/content-gate.sh <stack> fixture-3day` run, then all pass and the fixture still plays inside its timing limits.

### Review Findings

Code review 2026-12-05, Tier 1, mode full, all four layers as subagents (blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor); none failed. 0 decision-needed, 14 patch, 1 defer, 17 rejected.

- [x] [Review][Patch] (medium) The retried-advance sentence promises `200` with the day's events, but a finished raising day with a live scene answers `409` `day-in-play` and the season's last day `409` `season-over` (owner condition 3 of U-46) [docs/api.md:11]
- [x] [Review][Patch] (low) The repair sentences say "a closed issue is only marked `repaired`" (the choice is marked, not the issue), "is reported" (not plain words) and leave out the other statuses the repair leaves (owner condition 3) [docs/api.md:11]
- [x] [Review][Patch] (medium) No test shows that a retried advance on a raising day whose scene is still live is refused `day-in-play`; moving R11's return above the refusal check passes every test [src/OcuRush/Test/Advance.cls:687]
- [x] [Review][Patch] (medium) `Record` resetting `Completing` to 0 on a replaced decision is pinned by no test; without it a late same-letter response passes `Seen` and `Own` until the new request marks the decision (DW-117) [src/OcuRush/Test/ChoiceStale.cls:61]
- [x] [Review][Patch] (medium) `Seen`'s `Completing` check, the refusal before any product read, is pinned only together with `Own`'s; without it a stale completion reads the facts from the product first [src/OcuRush/Test/ChoiceApplied.cls:296]
- [x] [Review][Patch] (medium) `RepairOne`'s Catch (a read of the issue that throws) is reached by no test; without it a failing read is returned and the two-try cap never stops it [src/OcuRush/Test/AdvanceRepair.cls:72]
- [x] [Review][Patch] (low) Assertions skipped silently: the retried-advance answers behind `If $IsObject(...)`, and both `ChoiceStale` state blocks behind a scene-count guard [src/OcuRush/Test/Routes.cls:570]
- [x] [Review][Patch] (medium) `ChoiceStale:TestALateCompletion...` disables the scene item and goes on without checking that the item has no job (Rule 19: act once the system signals it is ready) [src/OcuRush/Test/ChoiceStale.cls:96]
- [x] [Review][Patch] (low) Docs still say the repair decides by the issue cache: `ReportAction`, `SceneProcess.OnResponse` and the `SceneResponse` class doc [src/OcuRush/Product/Analysis.cls:35]
- [x] [Review][Patch] (low) `StatusOf`'s doc names `ChosenAtOf` as the source of its `chosenAt`; the request carries it now [src/OcuRush/Store/Decision.cls:103]
- [x] [Review][Patch] (low) The `Completing` docs leave out the unmark before `Reanalyze` and the mark again before its completion, and the `Choice` class doc's "own" leaves out the `ChosenAt` term [src/OcuRush/Store/Decision.cls:7]
- [x] [Review][Patch] (low) The doc of `ChoiceStale:TestARequestOfAReplaced...` says the one completion carries the keep option's letter, which no assertion checks [src/OcuRush/Test/ChoiceStale.cls:66]
- [x] [Review][Patch] (low) The class docs of `Routes`, `Choice` and `ChoiceApplied` do not name their new tests [src/OcuRush/Test/Routes.cls:1]
- [x] [Review][Patch] (low) Owner print rule: 26 assertion messages in 11 Epic 3 test classes print engine-log row text or the JSON of log rows when they fail; they get counts and codes only (the comparisons stay) [src/OcuRush/Test/GameCase.cls:126]
- [x] [Review][Defer] (low) R11's events loop opens each scene row with no check, so a scene deleted between `ForDay` and `%OpenId` by a reset outside the turn lock gives `<INVALID OREF>` [src/OcuRush/Engine/Advance.cls:91] — deferred: an occurrence of DW-104 (reset outside the turn lock, owner 5-1)

**Rejected:**
- `low` (edge, auditor, blind) `CountRepair`'s SQL error leaves `Repair` and fails the advance: it needs an `UPDATE` of a committed decision row to fail (a lock timeout or a database error); the fix adds a guard. `wontfix-theoretical`, real if a decision row can be held locked for 10 s during an advance.
- `false` (edge) `MarkProduct` changing 0 rows counts as repaired: only the repair changes `actionError`, one decision at a time under the turn; the one way in is a reset outside the turn (DW-104). Already rejected by the implement review.
- `low` (edge) A same-letter completion inside the `Completing` = 1 window is taken as the decision's own: the Residual in Design Notes, already rejected.
- `low` (edge) Concurrent log writers at the cap can pass it or skip the marker: the overshoot happens once, is at most the writers in flight, and stops; already rejected.
- `false` (edge) An id counter ahead of the greatest id makes the span jump past the cap with no marker: nothing in production deletes the newest rows, `GameCase` resets the counter, and 8.2 purges the oldest first.
- `low` (edge) `RemoveEngineLogRows` can race a writer: test support, already rejected.
- `false` (edge) The burst test can meet a background writer: already rejected; the stack has none during the test.
- `false` (edge) The burst test's fill overshoots when the counter is above the greatest id: only `GameCase` deletes log rows, and it resets the counter.
- `false` (edge) Rows and requests from before an upgrade: already rejected; a reset clears the store.
- `medium` (auditor) The two-try cap narrows AD-3's "repairs every `actionError`": spec-bound (R6, ruled with `Decision.Repairs` in U-46); every `actionError` is still tried, and the cap keeps the advance from blocking on an issue a report cannot close. `by-design`.
- `low` (auditor, verification-gap) The frontmatter `deferred:` still lists DW-118's text: the fix edits the spec under review; the ledger entry is the lead's to adjudicate.
- `low` (verification-gap) The claim test expects `chosenAt` 0: already rejected; `ChoiceStale` pins the value end to end.
- `false` (verification-gap) `AdvanceRepair`'s cache assertion in the triggered case cannot fail: it fails if `closed` is noted after a failed report.
- `low` (verification-gap) Three named pinning tests have no `mutation:` line: Rule 19 asks one per AC, and AC 1, 5 and 7 each have one.
- `low` (verification-gap) The burst test needs its teardown to take the log off the cap: Design Notes 11; the test checks its start loudly.
- `low` (blind) `Claim`'s two statements let a re-choice between them attach the replacement's `ChosenAt`: it needs the poll stalled 15 s and a re-choice within microseconds, and the same gap already held for the letter. `wontfix-theoretical`.
- `low` (blind) `Game.Row` is public and runs any SQL: R12 names a public `Row` (spec decision 7). `by-design`.

## Spec Change Log

## Review Triage Log

### 2026-12-05 — Review pass
- verdicts: 32 findings — high 0, medium 3, low 19, false 10, maybe-false 0
- findings:
  - `[low]` `reject` Blind: the log cap blinds the log after 10,000 rows and nothing purges — ruled by U-46 (earliest rows kept, later entries dropped until Story 8.2's oldest-first purge); Design Notes 2.
  - `[low]` `reject` Blind: the cap check is not atomic, so concurrent writers can add a second marker or a few rows over — the doc calls the span an upper bound; a duplicate marker or a few extra rows do no harm and the fix (a lock around every log write) adds a lock to a path that must take none.
  - `[low]` `reject` Blind: `Completing` is a flag, not an owner, so a same-letter late completion after `Reanalyze` re-marks is taken as own — that response belongs to the same decision (same `ChosenAt` and letter); the spec's Residual records the one narrow case and its reopen probe.
  - `[false]` `reject` Blind: rows written before the upgrade read NULL `Completing` — no deployed store holds rows; a reset clears the store and every run starts clean (Design Notes 1).
  - `[false]` `reject` Blind: `Game.Current` callers have no `Try` — each caller checked (`Choice` Carry/Refusal, `ChoiceOperation`, `DecisionAdapter.OnTask`, `SceneProcess.OnRequest`, `Advance`, `Turn`, `Composer.Figures`) runs inside a `Try` or a host's error handling; `Installer` stops visibly. Spec decision 7.
  - `[low]` `reject` Blind: a refused advance spends a repair attempt — AD-3 asks every advance to repair; the matrix row "Repair that cannot finish" pins three refused advances, two tries.
  - `[false]` `reject` Blind: a retried advance's answer is neither stated nor tested — `docs/api.md` states it; the events assertion was added to `Advance:TestAnAdvanceFinishesADayLeftRaising` (see the patch row below).
  - `[low]` `reject` Blind: `RepairOne` ignores `MarkProduct`'s row count and `CountRepair` ignores `ChosenAt` — a decision gone in between needs no repair, and the repair is per scene and run as the spec says; fixing adds a branch for no reachable harm.
  - `[low]` `reject` Blind: stale "cached" names in `AdvanceRule` and `RepairOf` constants — `RepairOf` is pure on a status and the spec lists those cases as unchanged; a rename is cosmetic.
  - `[false]` `reject` Blind: unrelated changes bundled (reset step, gate checks, R14, `item`) — each is in the spec's Tasks (R14 to R16, test support (h)).
  - `[low]` `reject` Blind: `RemoveEngineLogRows` rewrites `^OcuRush.Engine.LogD` and could race a writer — test support on a throwaway stack with no running writer for the test's rows; the cap needs the counter to match.
  - `[medium]` `patch` Edge: `Work` loses `chosenAt` when `Seen` throws after it read the decision (option missing, scene read error), so that error is never counted and the scene never fails — real: 3.0b counted it; `Seen` now returns `chosenAt` in an output set as soon as the decision is read, with `ChoiceApplied:TestAnErrorAfterTheDecisionWasReadIsStillCounted`.
  - `[low]` `reject` Edge: same-letter late completion in the `Completing` = 1 window — same as the Blind row above.
  - `[low]` `reject` Edge: the cap can be passed by concurrent writers or leave no marker — same as the Blind row above.
  - `[low]` `reject` Edge: id gaps count as rows, so the cap is reached early — Design Notes 6 (upper bound, safe side).
  - `[false]` `reject` Edge: rows and queued requests from before an upgrade have NULL or empty values — same as the Blind row on NULL `Completing`.
  - `[false]` `reject` Edge: `InProgress` and `Today` called outside a `Try` — same as the Blind row on `Current` callers.
  - `[low]` `reject` Edge: `IssueCache.Note` runs with an empty product status — the product's issues always carry a status; `RepairOf` leaves "" as it is.
  - `[low]` `reject` Edge: a persistent wrong letter is refused, never counted — it is the refusal the spec asks for (R2 b); the decision expires after 15 s.
  - `[low]` `reject` Edge: claim "Apply refuses any completion not the decision's own" holds only by letter, `ChosenAt` and `Completing` — the spec's definition of own; see the Residual.
  - `[low]` `reject` Edge: the answer to a retried advance holds only scene rows, `world` "" — the spec's R11 shape; `docs/api.md` says "with its events".
  - `[medium]` `patch` Verification gap: the events of a finished raising day with a scene are never asserted — real: the route test uses a day with none; `Advance:TestAnAdvanceFinishesADayLeftRaising` now asserts the one event's uid, kind and empty facts.
  - `[medium]` `defer` Verification gap: the branches of `RepairOne` that stage a report error or a status the repair leaves have no test (the old failing-report test was removed with the cache's 25 s block) — see `deferred:`.
  - `[low]` `reject` Verification gap: no test pins the `ChosenAt` term of `Own` — the AC's pinning tests exist and the term needs a seam that changes `ChosenAt` between `Seen` and the locked check; the guarded window is milliseconds.
  - `[low]` `reject` Verification gap: no `mutation:` line for `not-its-issue`, the unmark before `Reanalyze`, the re-mark, `Record`'s reset — Rule 19 asks one per AC and every AC has one.
  - `[low]` `reject` Verification gap: the claim test of `ChoiceHosts` expects `chosenAt` 0 — `ChoiceStale` pins `ChosenAt` end to end (the request's row carries the decision's nonzero value).
  - `[low]` `reject` Verification gap: three callers of `Current()` have no `Try` of their own — same as the Blind row on `Current` callers.
  - `[false]` `reject` Verification gap: hermeticity of the added tests — the reviewer read them and found none to report.
  - `[false]` `reject` Verification gap: the burst test's exact spans could meet a background writer — the throwaway stack has none during the test.
  - `[false]` `reject` Intent: `Current` itself is never made to throw in a test — spec decision 7 pins the store's `Row`, where the SQL can be made to fail.
  - `[false]` `reject` Intent: the cap counts an id span, not rows — spec decision 6 and the departure recorded in Design Notes 10 to 13.
  - `[low]` `reject` Intent: ownership is a state window (`Completing` plus `ChosenAt`), not an identity carried by the completion — the spec's reading (reading A2); the Residual records the case.

## Design Notes

**Governing ADs (Rule 6):**
- AD-3:
  - `Completing` and `ChosenAt` decide which completion is a decision's own.
  - Only the scene process sets `failed`, and only `OcuRush Choice` and the repair set `productStatus`.
  - The repair reads an issue only once `productStatus` is final (`actionError`).
  - The 15 s rule and the re-choice are unchanged.
- AD-5: every stale refusal is decided under the world lock where it writes (`Carry`, `CountError`) and logged.
- AD-2: the scene process takes no new lock.
- AD-1: as written, no new letter; `DriftSceneItem` is (h) test support.
- AD-13: no grant and no role change.
- AD-17: one list read per repaired decision.
- AD-18: the log stays bounded until 8.2's purge.
- AD-19: no new clock read.
- AD-7: the content gate is rerun.
- Conventions: Concurrency, Output, Product defects (the 25 s block on a closed issue).

No AC contradicts an AD. R6's cap leaves a decision `actionError` after two tries: AD-3 asks the advance to repair every `actionError`, which it still attempts. No NFR is unmeasurable (Rule 5).

**For the lead's ruling (veto window; planned fully, built as written unless vetoed):**
1. *Stored-data format:*
   - (a) `OcuRush.Production.ChoiceRequest.ChosenAt` (a persisted message body field).
   - (b) `OcuRush_Store.Decision.Completing` (Boolean, 0), set by `OcuRush Choice`, reset by `Record`.
   - (c) `OcuRush_Store.Decision.Repairs` (Integer, 0).

   Each is cleared with the store by reset. The rejected alternative to (b) was to refuse a completion while `Sent` is 0, which needs no column. Under a busy production it lets a late response through from the claim on, while `Completing` keeps refusing it until the new request is answered `400`. The rejected alternative to (c) was to count `repair-error` rows: scene ids recur across resets, the same reason 3.0b gave.
2. *Engine log stored behavior (DW-116):* at most `ROWMAX` = 10,000 rows, plus one `log-full` marker row. The earliest rows are kept, and every later entry is dropped (`Record` returns OK) until rows are removed. The number dropped is not counted.
   - Rejected: deleting the oldest rows (a burst would wipe the onset of a failure); a time-window rate limit (it needs a clock read that AD-19 does not list); a per-source cap (more code for the same bound).
   - 8.2's purge removes the oldest rows first, so the span stays exact.
3. *Public-facing text:* the `docs/api.md` sentences under Tasks.

**Decided in-stage:**
1. `epics.md` is newer than `epic-3-context.md` (DW bullets added under the 3.0c block). As the dispatch directs, the committed context and the 3.0 and 3.0b specs were used, and the 3.0c block was read from `epics.md` itself.
2. The stale request is the one whose `ChosenAt` no longer names the decision (code `replaced`, as `Confirm` already uses it). A request of the same `ChosenAt` whose decision reads expired still completes, and `Carry`'s `expired` refusal handles it as today, so `productStatus` always reaches a final value (3.0b's in-flight rule).
3. One code, `stale-completion`, covers both shapes. The text says which.
4. `REPAIRATTEMPTS` = 2, like `APPLYATTEMPTS`: the first try may fail for a passing reason. It is a parameter.
5. R11 stops only when the advance found the day `raising` and nothing then refuses it. An advance that finds the day open is unchanged.
6. The cap counts the span of ids, read in constant time (two `TOP 1` reads of the master map), so the cap costs no scan at 10,000 rows. The count is an upper bound when rows were deleted in the middle (inference: no deletion other than the oldest first, or the newest by tests).
7. R12 is pinned at the store (`Row`), where the SQL can be made to fail without harming the instance. Each caller's `Try` is read, not tested.
8. `KeepView` also refuses a settled scene, which closes the window between R7's check and the write.
9. The tree was clean at planning (HEAD `0edcc1818a5856d4eba0234a773e825f8da1a821`). No stack was started.
10. *Implement stage, `Log.Rows` reads the ids by `$Order`, not by SQL.* A public request writes the log under the engine role, which holds no SQL privilege on `OcuRush_Engine.Log` (`ENGINEGRANTS` covers the schema `OcuRush_Store` and listed product tables), so the two `SELECT TOP 1 ID` statements failed there and no row of a route's failure was written. `Rows` takes the least and the greatest id with two `$Order` steps over the class's id global (`^OcuRush.Engine.LogD`, its `IdLocation`), which the role can read: the same constant-time span, with `ENGINEGRANTS` unchanged as the contract says.
11. *The span needs the ids back.* The log never reuses the id of a deleted row, so a test's removal of its rows leaves the id counter high and the span grows (the burst test would leave the log "full" for every later test). `GameCase.RemoveEngineLogRows` sets the id counter back to the greatest id the log still holds. Production never deletes rows before 8.2's purge, which removes the oldest first and leaves the counter where it is: 8.2 must keep the span below the cap by removing the oldest rows (the span counts from the least id).
12. *`Seen` also reads the decision's day,* so the `stale-completion` refusal row carries the scene's day, like every other refusal of `Apply` except `no-decision`.
13. *`ChoiceWorkDouble.Work`* gains the `chosenAt` output of `Work` and gives the stored `ChosenAt` of the scene's decision, so that only the run and reset checks of `CountError` keep its error from being counted.

**Measured in the implement stage (U-46 condition)** on the throwaway stack `ocr-3-0c-dev` (IRIS 2026.1 Build 234U ARM64, 2026-12-05), with a probe test class that was never committed; only counts and times were printed:
- A request queued for a disabled item waits and is handled once the item is enabled. With `OcuRush Choice` disabled through `DriftSceneItem("", "", 0, 1, "OcuRush Choice")` (the call returned in 0.01 s and the item then had no live job), a choice made 4 s earlier was claimed and sent: one new row in `OcuRush_Production.ChoiceRequest`, the decision still `Sent` 1 and `Completing` 0, and no completion in the call log. After `DriftSceneItem("", "", 1, 1, "OcuRush Choice")` (0.01 s, and the item then had jobs) the decision read `Completing` 1 within 0.06 s of the start of the enable call, and the choice ended `applied` and `confirmed` with one completion.
- A response queued for a disabled scene item waits and is handled once it is enabled. With `OcuRush Scene` disabled after the scene was ready, the product completed the task (one completion in the call log), the scene process stayed waiting (one waiting process) and the scene stayed `ready` for 31 s, past the 15 s the decision reads `failed`. The decision's product status read `actionError` after 20 s, since nobody reported the action status. After the enable (0.01 s) the waiting process was gone within 0.06 s, with one `expired` refusal row from `Choice.Apply` and the decision `failed`. So a late response is not lost: it reaches `Apply` after the decision has been replaced or has expired, which is the case `ChoiceStale:TestALateCompletion...` stages.
- The re-enable time of an item is under 0.1 s in both cases, far under the 10 s (`ANALYSISSECONDS`) of `Reanalyze`.
- A running host picks up a recompiled class only when its job starts: after loading a changed host or adapter class on a stack, restart the production (`Product.Production.RestartProduction`) before a test that depends on it. A claim row read by an older `OcuRush Entry` job carries no `ChosenAt`, which `Complete` then refuses as `replaced`.
- Still inference: the ordering of the late response and the new analysis request in the scene item's queue after the enable (first in, first out; the late response was queued first), and the same with a pool of several jobs.

The response was not lost, so `ChoiceStale:TestALateCompletionWithTheSameLetter…` is kept, as written, and `deferred:` stays empty. On the stack it passed at the first run.

**Residual (recorded, not fixed):** a late response is accepted as the decision's own in one case. The response must arrive after the new request has marked the decision and before the product answers that request's completion `400`. The `400` comes at once when the earlier completion's call has returned, and otherwise when that call returns, at most about 5 s after it began (Product defects: a second completion waits for the first). The response would have to be held in the scene item's queue past the re-choice and the claim, which needs every scene job busy (inference: rare with a pool of `maxScenesPerDay` + 1). The response then carries the option the player chose. Reopen if a `stale-completion` row is missing in a run where the scene's calls show a completion answered `400` before an error of `Apply`.

**Integration (Rules 1-2):** no service or module is introduced.
- **Consumes:** `OcuRush.Engine.Log` (3.0), `Test.ApiCase`, `ChoiceConfirmed.StageApplyError`, `Production.DriftSceneItem` and `EnsureProductionItems`.
- **Consumed-by:**
  - 3.1c, 3.2b, 3.3b: new kinds' completions pass the same ownership check.
  - 4.x: the page reads `repaired`/`actionError` as before.
  - 8.2: the purge frees room under the cap (oldest first) and must not delete in the middle; the demo's 24-hour run relies on the cap.

**Extend, don't copy (Rule 2):**
- `MarkCompleting` and `CountRepair` follow `MarkProduct`'s shape.
- `Stopped`, `RepairOf`, `ReadIssue`, `RunStale`, `ResetWorkDouble`, `DriftSceneItem` and the probe's `/engine/failed` are extended, not copied.
- `ChoiceStale` reuses `ChoiceAgain`'s, `Choice`'s and `ChoiceConfirmed`'s helpers.

**Ledger (Rule 17):** DW-116 is addressed (AC 8). DW-117 is addressed (AC 2).

**Size:** small edits in 13 source files, one new test class, 9 new tests and about 8 updated ones. There is no split. The goals share the choice path, its tests and their batches, and each is one implement-pass change.

**Lead rulings (2026-12-05, unattended, veto window — inbox U-46):** accepted as planned: the stored fields `ChoiceRequest.ChosenAt`, `Decision.Completing` and `Decision.Repairs`; the engine log cap (10,000 rows, one `log-full` marker, later entries dropped until Story 8.2's oldest-first purge); and the `docs/api.md` sentences for the repair and the retried advance. Condition: the implement stage measures the two inference points first (a disabled item's queued messages; the re-enable time) and records the result.

## Verification

Run from `/Users/jbrandt/git/contests/contest-50/OcuRush`:
- Each command runs in the foreground with `timeout: 600000`, one test class or batch per call, and is sized for under 150 s.
- At most two `ocr-*` projects at once. State-changing work runs only on `ocr-3-0c-*` stacks. The dev slot `c50-rush-a` (profile `ocurush-slot-a`) is read-only.
- Never print a credential, an engine-log row's text, or a query result that could hold the service password. Print counts, booleans or `Gateway.SecretIn` results.

**Commands:**
- (once per source change) `OCURUSH_WEB_PORT= OCURUSH_PROFILE=test docker compose -f docker-compose.yml -p ocr-3-0c-dev build` -- expected: built. If the harness moves it to the background, start no second build; check with short foreground `docker image ls` calls, never `Monitor`.
- (loop) `bash ci/stack.sh up 3-0c dev` -- expected: `project=ocr-3-0c-dev`.
- (loop) After each class change: `docker compose -f docker-compose.yml -p ocr-3-0c-dev cp <file> iris:/opt/ocurush/<same path>`, then `Do $SYSTEM.OBJ.Load("<path>","ck")` in `iris session IRIS -U SC`. After `ChoiceRequest.cls` and `Decision.cls` compile, export each back (`$SYSTEM.OBJ.ExportUDL`, then `docker compose cp` out) -- expected: compiled; `git diff` of each storage block shows only the compiler's new lines.
- (loop) One class per call, for each of `ChoiceStale`, `ChoiceApplied`, `ChoiceHosts`, `ChoiceRepaired`, `Scene`, `Routes`, `Advance`, `Choice`, `SceneResponse`, `ChoiceAgain`, `SceneFinal`, `EngineLog`, `Boundary`, `Clock`:
  ```
  printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:OcuRush.Test.<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-3-0c-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'
  ```
  -- expected: each method `passed`.
- (once) `bash tests/ci/content-gate.test.sh` -- expected: exit 0, 39 passed.
- (once) The unit gate on a fresh `ocr-3-0c-f1`, one call per batch, with `OCR_UNIT_STACK=ocr-3-0c-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh`. Batches: 3.0b's 16, with `ChoiceStale` alone as a 17th. Any class that `ci/unit-test.sh` lists and no batch names runs in a batch of its own. Then `bash ci/stack.sh down ocr-3-0c-f1`. -- expected: every batch passes; 418 declared.
- (once) The content gate on a fresh `ocr-3-0c-cg`: `OCR_CONTENT_GATE_TIMEOUT=140 bash ci/content-gate.sh ocr-3-0c-cg fixture-3day`, then `bash ci/gate.sh content`, then `bash ci/stack.sh down ocr-3-0c-cg` -- expected: exit 0 with `PASS fixture-3day`, then `PASS content`. If `playthrough.json` changed in its timing maxima only, restore it byte for byte with `git checkout --`.
- (once) Hermeticity on `ocr-3-0c-f1` before it is removed. Run `ChoiceStale` and each new or rewritten method of `ChoiceRepaired`, `Routes`, `Scene` and `ChoiceApplied` in reverse method order, from a scratchpad copy with renamed methods, then load the repo file again -- expected: all pass; `Unclean()` is "".
- (once) `bash tests/ci/repo.test.sh` -- expected: exit 0.
- (once) Mutations (Rule 19). Apply each from a scratchpad copy on `ocr-3-0c-dev`, observe red, load the repo file again, and check that `git status --short` and `git diff --stat` are unchanged. Record each here as `mutation: <change> -> <test red>`. At least:
  - AC 1: `Complete` skips the mark and reads `ChosenAtOf` as before → `ChoiceStale:TestARequestOfAReplaced…` red.
  - AC 1: `Seen` throws on a letter mismatch again → `SceneResponse:TestACompletionWithAnotherLetter…` red.
  - AC 2: the `Completing` checks removed from `Seen`, `Refusal` and `CountError` → `ChoiceApplied:TestALateCompletion…` and `ChoiceStale:TestALateCompletion…` red.
  - AC 3: `Repair` acts on the cached status with no read → `ChoiceRepaired:TestTheRepairReadsAClosedIssue…` red.
  - AC 3: `REPAIRATTEMPTS` 99 → `ChoiceRepaired:TestARepairThatCannotFinish…` red.
  - AC 4: the `scene-settled` check removed → `Scene:TestARequestForASettledScene…` red.
  - AC 5: the R11 stop removed → `Routes:TestARetriedAdvance…` red.
  - AC 6: `Row` returns "" on an SQL error → `Advance:TestTheGameRowReadFails…` red.
  - AC 7: `Record` without `TRollback 1` → `Choice:TestAChoiceWhoseRecordFails…` red. `Reset.Execute` with `SyncCubes` after `ClearIssues` → `Scene:TestAResetClearsTheWorkAfterTheMark…` red. `content-gate.sh` without `run_bounded` (calling `main` directly) → the time-limit check red.
  - AC 8: `Save` without the cap → `Routes:TestABurstOfFailingRequests…` red.
  - AC 9: a `$Horolog` read added to `Log.Rows` → `Clock:TestNoClassReadsTheClockOutsideTheAllowedUses` red.

**Mutations (Rule 19), each applied from a scratchpad copy on `ocr-3-0c-dev`, red observed, the repo file loaded again, `git status --short` and `git diff --stat` unchanged (a host class was loaded with a production restart):**
- mutation: `Complete` skips the mark and reads `ChosenAtOf` as before -> `ChoiceStale:TestARequestOfAReplacedChoiceCompletesNothing` red (two completions, no `replaced` row)
- mutation: `Seen` throws on a letter mismatch again -> `SceneResponse:TestACompletionWithAnotherLetterIsRefusedAndReportsNothing` red
- mutation: the `Completing` checks removed from `Seen` and from `Own` (which `Refusal` and `CountError` use) -> `ChoiceApplied:TestALateCompletionWithTheDecisionsLetterIsRefusedBeforeItCounts` and `ChoiceStale:TestALateCompletionWithTheSameLetterIsRefusedAndNotCounted` red
- mutation: `RepairOne` takes the status from the issue cache row, with no read of the product -> `ChoiceRepaired:TestTheRepairReadsAClosedIssueAndMarksItWithoutAReport` red (the advance took 25.2 s)
- mutation: `REPAIRATTEMPTS` 99 -> `ChoiceRepaired:TestARepairThatCannotFinishIsTriedTwiceAndThenLeftAlone` red
- mutation: the `scene-settled` check of `SceneProcess` disabled (`If 0`) -> `Scene:TestARequestForASettledSceneOrAnotherIssueWritesNothing` red (the `failed` and `applied` cases; `KeepView`'s guard alone ends the request as `scene-gone`)
- mutation: the R11 stop of `Advance` disabled (`If 0`) -> `Routes:TestARetriedAdvanceFinishesTheRaisingDayAndPlaysNoOther` red
- mutation: `Game.Row` returns "" on an SQL error -> `Advance:TestTheGameRowReadFailsClosedOnAnSqlError` red
- mutation: `Choice.Record` without `TRollback 1` -> `Choice:TestAChoiceWhoseRecordFailsRollsBackAndReleasesTheLock` red (a transaction and the world lock left, the cache row left)
- mutation: `Reset.Execute` with `SyncCubes` after `ClearIssues` -> `Scene:TestAResetClearsTheWorkAfterTheMarkAndAgainAfterTheIssues` red
- mutation: `content-gate.sh` calls `main` directly, with no `run_bounded`, in a scratchpad copy of the tree -> the time-limit check of `tests/ci/content-gate.test.sh` red alone (38 passed, 1 failed)
- mutation: `Decision.MarkCompleting` with no hold on `ChosenAt` -> `ChoiceHosts:TestTheCompletionMarkHoldsOnlyForItsChosenAt` red
- mutation: `Decision.Claim` gives no `chosenAt` -> `ChoiceHosts:TestTheUnsentDecisionsAreListedInOrderAndEachIsClaimedOnce` red
- mutation: `Scene.KeepView` without its status guard -> `Scene:TestKeepingAViewUpdatesOnlyTheSceneOfItsRun` red
- mutation: `Log.Save` without the cap -> `Routes:TestABurstOfFailingRequestsStopsAtTheLogsRowCap` red
- mutation: a `$Horolog` read added to `Log.Rows` -> `Clock:TestNoClassReadsTheClockOutsideTheAllowedUses` red (it names `OcuRush.Engine.Log:Rows` alone)
- mutation: `Choice.Work` sets `chosenAt` from `tSeen.chosenAt` after `Seen` returns and does not use `Seen`'s output -> `ChoiceApplied:TestAnErrorAfterTheDecisionWasReadIsStillCounted` red (the only red method of the class)
- mutation: the `%Push` of each event dropped from the raising-day branch of `Advance.Advance` -> `Advance:TestAnAdvanceFinishesADayLeftRaising` red (the only red method of the class)

**Implement stage record (2026-12-05, throwaway stacks `ocr-3-0c-dev`, `ocr-3-0c-f1` and `ocr-3-0c-cg`, all removed):**
- Unit gate on `ocr-3-0c-f1`, one call per batch, in 17 batches (3.0b's 16 and `ChoiceStale` alone): 418 passed, 0 failed, 418 declared (409 + 9). Each batch's output was searched for the service password inside the stack (`Test.ServiceUser.LogHoldsPassword`): 0. `Boundary` and `Clock` are in the first batch and green.
- Hermeticity on `ocr-3-0c-f1`: `ChoiceStale`, `ChoiceRepaired`, `Routes`, `Scene` and `ChoiceApplied` in reverse method order from a renamed scratchpad copy, all passed, then the repo file was loaded again; `Unclean()` was "".
- Content gate on `ocr-3-0c-cg`: `OCR_CONTENT_GATE_TIMEOUT=140 bash ci/content-gate.sh ocr-3-0c-cg fixture-3day` exited 0 with `PASS fixture-3day` in 34 s (3 games, no fault). `playthrough.json` changed in three timing maxima only and was restored with `git checkout --` (sha1 `1c4247266153b5d00f99577a95705ca7cb775cef`); `bash ci/gate.sh content` gave `PASS content`.
- Shell suites: `content-gate.test.sh` 39 passed, `repo.test.sh` 46, `gate.test.sh` 8, `unit-test.test.sh` 13, `workflow.test.sh` 33, `build.test.sh` 19 and `stack.test.sh` 53 (with no `ocr-*` project up).

**QA stage record (2026-12-05, throwaway stack `ocr-3-0c-dev`, removed):**
- DW-118 closed (the `deferred:` entry of the frontmatter): the failing report and the status the repair leaves are pinned by `AdvanceRepair` (QA) and `ChoiceRepaired:TestAnIssueInWorkflowActionErrorIsLeftAsItIsByTheAdvance`.
- Files added (QA): `src/OcuRush/Test/AdvanceRepair.cls` (3 tests), `src/OcuRush/Test/AdvanceRepairDouble.cls` (a double of `Engine.Advance` whose `ReadIssue` gives a set status; the report is the real call, which fails at once on an issue the product does not hold). New test in `src/OcuRush/Test/ChoiceRepaired.cls`. Stronger assertions in `ChoiceStale` (an advance after each stale case; day on each row), `ChoiceApplied` (run, day, subject, no password) and `Routes` (the `log-full` row's run and day; no password in the burst's own rows).
- mutation: `RepairOne` marks `repaired` after a failed report (`If $$$ISERR(tSC)` made `If 0`) -> `AdvanceRepair:TestAReportThatFailsLeavesTheChoiceAnActionErrorAndCountsTheTry` red alone
- mutation: `RepairOne` marks `repaired` when the status is one the repair leaves -> `AdvanceRepair:TestAnIssueInWorkflowActionErrorIsLeftAsItIsAndCountsTheTry` and `ChoiceRepaired:TestAnIssueInWorkflowActionErrorIsLeftAsItIsByTheAdvance` red (the three older `ChoiceRepaired` tests stay green)
- mutation: the `log-full` marker carries run 0 and day 0 -> `Routes:TestABurstOfFailingRequestsStopsAtTheLogsRowCap` red
- mutation: `Choice.Apply` logs its refusal with day "" -> `ChoiceApplied:TestALateCompletionWithTheDecisionsLetterIsRefusedBeforeItCounts` red
- mutation: `Advance.Refusal` counts an `applied` scene as in play -> `ChoiceStale:TestARequestOfAReplacedChoiceCompletesNothing` red (the advance after the replaced choice)
- Batches on the stack, each passed: `AdvanceRepair ChoiceApplied Routes` (31 of 31), `ChoiceRepaired` (4 of 4), `ChoiceStale Boundary Clock` (20 of 20); `ChoiceStale` and `ChoiceRepaired` also in reverse method order, `Unclean()` "". `bash tests/ci/repo.test.sh`: 46 passed. Every mutated class was loaded again from the repo file; `git status` shows no production file changed.

**Code review record (2026-12-05, throwaway stacks `ocr-3-0c-dev`, `ocr-3-0c-f1` and `ocr-3-0c-cg`, all removed):**
- Owner condition (4), observed red again on `ocr-3-0c-dev` and reverted: `REPAIRATTEMPTS` 99 -> `ChoiceRepaired:TestARepairThatCannotFinishIsTriedTwiceAndThenLeftAlone` red (3 assertions); `Complete` marks the decision that `ChosenAtOf` names in place of the request's -> `ChoiceStale:TestARequestOfAReplacedChoiceCompletesNothing` red. Both classes green again on the repo files.
- mutation: `Choice.Record` keeps `Completing` when it replaces a decision -> `ChoiceStale:TestARequestOfAReplacedChoiceCompletesNothing` red (one assertion: the decision that replaced it reads completing)
- mutation: `Choice.Seen` ignores `Completing` -> `ChoiceApplied:TestALateCompletionWithTheDecisionsLetterIsRefusedBeforeItCounts` red (one assertion: the facts were read before the refusal)
- mutation: `Advance.RepairOne` without its Try/Catch -> `AdvanceRepair:TestAReadThatFailsIsCountedAndNotReturned` red
- mutation: `Advance.Advance` answers a day it found raising before its refusal check -> `Advance:TestTwoIssuesForOneSceneLeaveItRaisingUntilTheSceneTime` red (the advance within the scene time)
- Unit gate on a fresh `ocr-3-0c-f1` built from the final tree, one call per batch, 18 batches (3.0b's 16, `ChoiceStale` and `AdvanceRepair` each alone; `Boundary` and `Clock` in the first; `ChoiceConfirmed` and `ChoiceRepaired` each alone): 424 passed, 0 failed, 424 declared (423 + the review's `AdvanceRepair:TestAReadThatFailsIsCountedAndNotReturned`). Two batches went red once and passed whole on a rerun: `Issues:TestAStrayIssueOfAGameKpiIsDeletedByTheReset` (one assertion) and `Scene:TestARequestForASettledSceneOrAnotherIssueWritesNothing`, whose `HoldAnalysisQueue` could not hold the analysis queue, so the analysis ran before the scene was made stale. The batch outputs searched inside the stack for the service password (`Test.ServiceUser.LogHoldsPassword`): 0.
- Content gate on a fresh `ocr-3-0c-cg`: `PASS fixture-3day` in 39 s; `playthrough.json` changed in three timing maxima only and was restored with `git checkout --` (sha1 `1c4247266153b5d00f99577a95705ca7cb775cef`); `bash ci/gate.sh content` gave `PASS content`.
- Shell suites (`bash ci/gate.sh shell`, no `ocr-*` project up): `build` 19, `content-gate` 39, `gate` 8, `repo` 46, `stack` 53, `unit-test` 13, `workflow` 33; `PASS shell`.

**Manual checks:**
- `docs/api.md` uses US spelling and claims only what the code does.
- `git diff` touches no spine, `epics.md`, `Product/Security.cls`, shape file or `ci/` script.
- At the end, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-3-0c-*`.

**Shared surfaces:**
- the `OcuRush_Store.Decision` columns `Completing` and `Repairs`, and `GameCase.InsertDecision`;
- the `OcuRush_Production.ChoiceRequest` column `ChosenAt`, and `Claim`'s row;
- the letter-mismatch tests (`ChoiceApplied` ×2, `SceneResponse`);
- the repair tests (`ChoiceRepaired`, the doc of `SceneResponse`'s close test) and `AdvanceRule`'s `RepairOf` cases (unchanged);
- the reset steps string;
- the `byAdvance` advance count;
- `DriftSceneItem`'s callers;
- the engine log's row count (the burst test fills and removes rows above its mark) and its codes;
- `docs/api.md`;
- the unit gate's batch list (`ChoiceStale`);
- the check count of `tests/ci/content-gate.test.sh`.

Every test added or changed passes on a fresh environment, in either order.

## Auto Run Result

Status: done
Blocking condition: none

**Implementation (2026-12-05).** The story is built as the spec says, with the deviations of Design Notes 10 to 13.
- R12: `Game.Row` and `CURRENTSQL`; `Current` throws on an SQL error. Every caller outside `Test` runs inside a `Try` (checked for `Game).Current()`, `Reset).InProgress()` and `Clock).Today()`).
- R2, DW-117: `ChoiceRequest.ChosenAt`, `Decision.Completing` and `Decision.Repairs`, `Claim`, `MarkCompleting`, `CountRepair`; `ChoiceOperation.Complete` and `Reanalyze` mark and unmark and stop as `replaced`; `Choice.Seen`, `Refusal` and `CountError` (through the new private `Own`) refuse `stale-completion`. Storage blocks were exported from the compiler.
- R6: `Advance.Repair` reads the issue and acts through `RepairOne`; `REPAIRATTEMPTS` and `REPAIRSOURCE`. R11: the advance that finds the day `raising` answers it and plans no other.
- R7: `SceneProcess` refuses `scene-settled` and `not-its-issue`; `KeepView` is guarded. DW-116: `Log.Save` holds the cap, `Log.Rows` counts the id span. `Production.DriftSceneItem` takes the item.
- Tests: new `ChoiceStale` (2) and 7 new methods, 2 rewritten in `ChoiceRepaired`, and the shared surfaces updated; `tests/ci/content-gate.test.sh` gained 2 checks (39). `docs/api.md` carries the two row edits.
- Measured first, as the lead's condition says: see Design Notes. The late-completion test of `ChoiceStale` works as planned.
- Verification: see the record under Verification; every mutation of the list was observed red and reverted. No `ocr-3-0c-*` container, volume, network or image remains.
- Residual risks: the cap's id-span count assumes 8.2 purges the oldest rows first (Design Notes 11); a running production host needs a production restart to pick up a changed class on a long-lived stack (Design Notes, measured).

**Review (2026-12-05).** Four layers ran on the diff (blind hunter, edge-case hunter, verification gap, intent alignment): 32 findings, none high.
- Patches applied (2, both medium): `Choice.Seen` returns `chosenAt` in an output as soon as the decision is read, so an error thrown later inside `Seen` is still counted (new test `ChoiceApplied:TestAnErrorAfterTheDecisionWasReadIsStillCounted`); `Advance:TestAnAdvanceFinishesADayLeftRaising` asserts the events of the finished day.
- Deferred (1, medium): the report-error and other-status branches of `RepairOne` have no test (frontmatter `deferred:`).
- Rejected: 29, each with its reason in the Review Triage Log (by-design, ruled by U-46, theoretical, or cosmetic).
- Follow-up review recommended: false (no high patched, one medium patch to code and one to a test).
- Verification after the patches: unit gate on a fresh stack, 17 batches, 419 passed of 419 declared (`Boundary` and `Clock` green); shell suites `content-gate` 39, `repo` 46, `gate` 8, `unit-test` 13, `workflow` 33, `build` 19, `stack` 53; `PASS fixture-3day` and `PASS content` (`playthrough.json` restored byte for byte); the two new mutations went red. No `ocr-3-0c-*` stack remains.
- Residual risks: as above, and the log cap's span count needs Story 8.2's purge to remove the oldest rows first.
