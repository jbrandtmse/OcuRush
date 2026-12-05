---
title: 'Story 2.6d: A choice that was not carried out can be chosen again (the 15 s rule, the re-choice and the new analysis)'
type: 'feature'
created: '2026-12-04'
status: 'done'
baseline_revision: 'e6c8c9dc7ea7f047035bf09b5789430295dbc8a7'
baseline_commit: 'e6c8c9dc7ea7f047035bf09b5789430295dbc8a7'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-2-context.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** A choice whose carrying out failed (an `Apply` error, a send that never happened) leaves its decision `pending` for ever on a `ready` scene that holds the day, and only a new game gets past it. AD-3's 15 s rule and the choose-again path (DW-10) are not built. This is Story 2.6d (sprint key `2-6d-a-choice-that-was-not-carried-out-can-be-chosen-again`), split from 2.6c by ruling U-32.

**Approach:** Every reader reads a decision still `pending` 15 s after its click as `failed`, and the scene stays `ready`. A `failed` decision stands for nothing: any option answers `202` and replaces it in place, and the poll sends it again. When the product's workflow task was already completed, `OcuRush Choice` gets the completion's `400` "not in workflow status", has the product analyze the issue again, stamps it to `workflow` and completes it with the new letter. The same confirmation then follows. A late completion of an expired decision is refused by `Carry`, which stores `failed`. The confirmation of a replaced decision stops and never marks the new one. The story also pins two scene-process behaviors no test shows yet (DW-89, DW-86).

## Boundaries & Constraints

**Always:**
- **The 15 s rule (AD-3, AD-19).** `OcuRush.Engine.Choice` gains the parameter `EXPIRESECONDS` (15) and the pure public `DecisionStatus(status, chosenAt, now) As %String`. It returns `failed` for a `pending` decision when `now - chosenAt >= 15`, or when `now < chosenAt` (the counter restarted, as in `Advance.Settle`). Otherwise it returns `status` unchanged. `now` is `OcuRush.Engine.Advance.Now()`, always read as `$ClassMethod(..#COUNTER, "Now")`, never written `Advance).Now(` (`Test.Clock` flags that). The readers that use it:
  - `Engine.State` (the scene's `decision.status`);
  - `Choice.Look`, both in `Accept` and under the lock in `Record`.
  
  The advance's gate already reads the scene, which stays `ready`, so it needs no change.
- **Only the scene process stores `failed`.** `Choice.Refusal` gains a last check, `expired`, after `no-decision` and both `not-ready` checks: the `pending` decision of that run is `failed` by `DecisionStatus`. On `expired`, `Carry` changes the decision from `pending` to `failed` in its transaction, under the lock. It writes nothing else, commits, and returns the refusal. `Apply` returns `{applied: 0, refusal: "expired"}`, and `OnResponse` reports nothing, as for any refusal. No other code writes `failed`.
- **The verdict.** `Verdict` gains a last argument, `decisionStatus` (default ""). A `failed` decision counts as no decision, so any option of the scene, the same one included, gets "" (record it). A decision that is `pending` within its 15 s, or `applied`, gives `same` or `choice-made` as today.
- **The re-choice (`Accept`, `Record`).** When `Look` found a decision, so that it is a failed one, `Accept` makes no issue read: AD-3 lets no other code read that issue while its `productStatus` is not final. It passes "" as the issue to `Record`. Under the lock, `Record` replaces the existing row in place: one row per scene, the same ID, re-read with `%Reload`. The new values are the option id and letter, the day, the issue, `pending`, `awaiting`, `Sent` 0 and a new `ChosenAt`, and the row is still the transaction's last write. With an issue of "", `Record` leaves the `IssueCache` row as it is, because the row already follows the product. A first choice works as today. The route answers `202` with the new decision.
- **`OcuRush Choice` (`ChoiceOperation.Complete`).** After `Refuses(run)`, it reads the decision's `ChosenAt` once (`Decision.ChosenAtOf(sceneId, run)`, "" when there is none). That value names the decision this request works for. Then it calls `CompleteWorkflow`. When the pure public `CompletedBefore(httpStatus, errorText)` holds (HTTP 400 and the parameter `NOTINWORKFLOW` "not in workflow status" in the text), and the decision is still `pending` with that `ChosenAt` (`Decision.StatusOf(sceneId, run, chosenAt)`), it runs the private `Reanalyze`:
  1. The scene's `Kind` comes from the store by SQL, and the process from `Advance.AnalysisService(kind)`. No process is an error that names the scene.
  2. `Issues.StartAnalysis(issue, process, {run, day, eventUid})`. A 400 holding `Advance.#STILLRUNNING` counts as started.
  3. Rounds every `STAMPSECONDS` (0.1) for at most `ANALYSISSECONDS` (10, timed with `Now`). Each round stops silently when `Refuses(run)` holds or the decision is no longer `pending` with that `ChosenAt`. Otherwise it runs `Analysis.StampAnalyses()`, then one list read of the issue, whose status goes to the cache (`IssueCache.Note`). At `workflow` it calls `CompleteWorkflow(issue, letter, context)` and ends with that status. When the time is up, it ends with an error that names the issue.
  
  `Confirm` then runs as today, whatever was answered.
- **The confirmation of a replaced decision.** Each round of `Confirm` also stops silently, writing nothing more, when `StatusOf(sceneId, run, chosenAt)` is "": the decision was replaced or is gone. Its final write is `Decision.MarkProduct(sceneId, run, "awaiting", value, chosenAt)`. `MarkProduct` gains an optional last argument, `chosenAt`, which adds `AND ChosenAt = ?`. `Confirm` and the loop of `Reanalyze` share one private round that reads the issue through the list and notes its status (extended from `Confirm`'s inline read, not copied).
- **Store.** `Decision.ChosenAtOf(sceneId, run) As %String` and `Decision.StatusOf(sceneId, run, chosenAt) As %String` are one SQL `SELECT` each, with no lock and no `TSTART`, and they throw on SQLCODE < 0. No new column or property. `ChoiceRequest`, `Claim` and `DecisionAdapter` are unchanged.
- **Contract.** `docs/api.md` takes the three U-32 texts verbatim (Design Notes, "Public text"). `tests/contract/state-shape.json` is unchanged, since `failed` is already in its enum.
- Destructive work runs only on throwaway `ocr-2-6d-*` stacks bound to 127.0.0.1. Read-only probing of the dev slot `c50-rush-a` uses the MCP profile `ocurush-slot-a`, with the namespace named on every call.

**Never:**
- No stored `failed` outside `Carry`. No new route, error code, status value, shape key, store column or `ChoiceRequest` property. No new AD-1 letter, grant, role or registry entry.
- No product read of an issue whose decision is unconfirmed, outside `OcuRush Choice` (the re-choice route makes none). No `PATCH` of the product's issue. No repair of `workflow action error` (2.6c decision 10 stands).
- No lock or transaction in `OcuRush Choice` or in the new store methods, and no product call under the world lock.
- No change to `irislib/`, `irissys/`, `_bmad/`, `.claude/`, `CLAUDE.md`, the spine or `epics.md`.

## I/O & Edge-Case Matrix

Measured on the throwaway `ocr-2-6d-measure` (Design Notes). Each row starts from a new game and a day-1 scene that is `ready`, and the choices go over real HTTP.

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Failed at 15 s | `-L2` staged, markdown chosen: `Apply` fails at about 5 s | At 12 s the state shows `pending`. By 18 s it shows `failed`/`awaiting`, the scene `ready`, phase `scenes`, every read fits the shape. `POST /day/advance` answers `409 day-in-play`. The store still says `pending`. | — |
| Re-choice, completed task | The scene above at about 22 s (the old confirmation still running), the `keep` option | `202` `pending`/`awaiting`, option `whole-lot-keep`/`C`. Applied within 2 s (measured 0.30 s from the `400`). The scene's calls since the re-choice hold, in order, a completion answered `400`, `runissueanalysis` answered `201` and a completion answered `200`, with no read of the issue besides list reads; the re-run scene process's composer also reads the event, the part, the lot and the part's purchase-order lines (the old confirmation may add a list read before it stops) [amended by the lead 2026-12-05, measured `CRF?FFC`]. The decision ends `confirmed`, never `actionError`. | — |
| Re-choice, never sent | A decision claimed (`Sent` 1) and never sent, aged 15 s | The state shows `failed`. The same option answers `202` with a new `pending` decision, which is sent once (one more `ChoiceRequest`). One completion (`200`, no new analysis). The lot goes to 0, `applied`, then `confirmed`. | — |
| Late completion | An unsent decision (`A`) aged 15 s, then sent | The completion `200` reaches `OnResponse`: `Carry` refuses `expired` and stores `failed`. Lot 1,804, no ledger line, nothing reported (issue `workflow action triggered`), no error response. The donate option then answers `202` and goes through the new analysis: the lot goes to 902, `applied`, `confirmed`. | refusal, silent |
| Other option within 15 s | A decision `pending` for less than 15 s | `409 choice-made`, as today | — |
| Closed note (DW-89) | A decision marked sent with a cache row at `workflow`. The test completes the task, so no confirmation runs. | The scene process applies, reports, and notes `closed` in the cache. With `ProductStatus` set to `actionError`, `POST /day/advance` answers `200` within 2 s and the decision reads `repaired` (measured 0.29 s, no report). | — |
| Failed report (DW-86) | As above, with the world lock held while the task is completed. The test closes the issue, then releases the lock. | `Apply` applies. The scene process's report on the `closed` issue fails after 25 s, and `OnResponse` returns that error (the error count goes up). The cache row stays `workflow`. | error returned |

</intent-contract>

## Code Map

- **Changed** `src/OcuRush/Engine/Choice.cls`:
  - class doc (l.1-9);
  - `Accept` (l.39-58): no issue read when `Look` found a decision; `Record` gets "";
  - `Verdict` (l.67-75) and its doc (l.60-66): the `decisionStatus` argument;
  - `Look` (l.106-136): selects `ChosenAt`, reads `Now` once, and gives `stored.status` and `Verdict` the effective status;
  - `Record` (l.145-175): replaces in place, and keeps the cache row for "";
  - `Apply`'s doc (l.177-187): `expired` stores `failed`;
  - `Carry` (l.324-354): `expired` → `MarkApplied` from `pending` to `failed`;
  - `Refusal` (l.360-368): the `expired` check, last;
  - `MarkApplied` (l.382-388) gains `to` (default `applied`) instead of a copy;
  - new `EXPIRESECONDS` and `DecisionStatus`.
- **Changed** `src/OcuRush/Engine/State.cls`:
  - new parameter `COUNTER` (`OcuRush.Engine.Advance`);
  - `Read` (l.29-57) reads `Now` once and passes it through `Scenes` (l.116-125) to `Scene`, whose l.148 uses `Choice.DecisionStatus`;
  - `Rows` (l.103) selects `d.ChosenAt` as its 11th column;
  - the class doc (l.15: "reads no clock") says it reads the elapsed-time counter once, for AD-3's 15 s rule.
- **Changed** `src/OcuRush/Production/ChoiceOperation.cls`:
  - `Complete` (l.41-52);
  - `Confirm` (l.62-85): the replaced-decision stop, `MarkProduct` with `chosenAt`, and the shared read round;
  - new private `Reanalyze` and pure public `CompletedBefore`;
  - parameters `NOTINWORKFLOW`, `ANALYSISSECONDS` and `STAMPSECONDS`;
  - the class doc (l.1-8).
  
  Siblings reused, not copied: `Advance.AnalysisService` (l.343), `Advance.#STILLRUNNING` (l.34), and the stamp-then-list-read order of `Advance.Settle` (l.259-269).
- **Changed** `src/OcuRush/Store/Decision.cls`: new `ChosenAtOf` and `StatusOf`, shaped like `Unsent`; `MarkProduct` (l.82-89) gains `chosenAt`; the class doc (l.1-6) and the `Status` doc (l.28) say who stores `failed`.
- **Changed** `src/OcuRush/Production/SceneProcess.cls`: the `OnResponse` doc (l.51-58) says that the refusal `expired` stores `failed` and reports nothing. No code change.
- **Changed** `docs/api.md` l.12, l.41 and l.82 (Design Notes, "Public text").
- **Unchanged:** `ChoiceRequest`, `DecisionAdapter`, `EntryService`, `Engine/Advance.cls`, `Engine/Turn.cls`, `Api/Game.cls`, `Product/*` (the gateway members and letters), `Install/*`, `Engine/ResetRegistry.cls` and `tests/contract/state-shape.json`.
- **Tests:**
  - **New** `src/OcuRush/Test/ChoiceAgain.cls` (extends `Test.ApiCase`; real HTTP; reads the product only through `Dataset.ListRecords`, and the store and the call log by SQL). Three tests (Tasks).
  - **Changed** `Test/GameCase.cls`:
    - `InsertDecision` (l.238-243) stamps `ChosenAt` with the scene's `RaisedAt` when the store holds that scene in that run, else 0. A staged decision is then as fresh as its scene, and no clock is read;
    - new `AgeDecision(sceneId, seconds = 15)`: SQL `ChosenAt = ChosenAt - seconds`;
    - new `InsertCache(issueId, run, status)`: SQL insert of an `IssueCache` row, KPI `OcuRushExpiry`.
  - **Changed** `Test/Choice.cls`: `Completions` (l.70-74) and `WaitCompleted` (l.81-88) gain optional arguments, the HTTP status counted and the number of answered completions to wait for. Their defaults keep today's callers.
  - **Changed** `Test/ChoiceConfirmed.cls`: `Sequence` (l.29-46) adds `R` for `runissueanalysis/<issue>`. In `TestAnIssueTheProductDoesNotClose…`, l.103 expects `ready|failed|awaiting`, l.105 waits for state status `failed`, and the doc (l.80-87) follows. The stored `pending|actionError` at l.117 stays.
  - **Changed** `Test/SceneResponse.cls`: two tests (Tasks); the class doc (l.1-10) follows.
  - **Changed** `Test/ChoiceRule.cls` (the `Verdict` test, l.17-42, and one new test) and `Test/ChoiceHosts.cls` (two new tests).
- **Reuse:**
  - `ApiCase`: `ReadyScene`, `Choose`, `Read`, `ReadUntilApplied` (status `failed` works as is), `AssertFits`, `Post`, `AdvanceDay`, `CallRows`;
  - `ChoiceConfirmed.StageApplyError`, `Letters`;
  - `ChoiceApplied`: `LotOf`, `LotQuantity`, `Frozen`, `Text`, `#MARKDOWN`, `#DONATE`;
  - `ChoiceHosts`: `CachedStatus`, `Product`, `PausePoll`;
  - `SceneResponse`: `Complete`, `Errors`, `IssueStatus`, `#TRIGGERED`;
  - `Test.Choice`: `Requests`, `WaitConfirmed`;
  - `Test.WorldLock`: `StartHolder`, `StopHolder`.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Store/Decision.cls`: add `ChosenAtOf` and `StatusOf`, and `MarkProduct`'s `chosenAt`. These are the decision's identity for `OcuRush Choice` (AD-3, Concurrency).
- `src/OcuRush/Engine/Choice.cls`: add `DecisionStatus`, `EXPIRESECONDS`, the `Verdict` argument, `Look`, `Accept`, `Record`, `Refusal`, `Carry` and the `MarkApplied` `to` argument. This is AD-3's 15 s rule and re-choice (AD-19: the counter through `COUNTER`).
- `src/OcuRush/Engine/State.cls`: the counter, `ChosenAt`, and `DecisionStatus` for the scene's `decision.status` (AD-8, AD-9).
- `src/OcuRush/Production/ChoiceOperation.cls`: `ChosenAtOf` at the start, `CompletedBefore`, `Reanalyze`, the shared read round, and `Confirm`'s stop and guarded write. This is AD-3 and AD-1 as written: documented REST plus letter (a), with no new letter.
- `src/OcuRush/Production/SceneProcess.cls`: doc only.
- `docs/api.md`: the three texts (AD-9).
- Shared surfaces (Verification): update each listed test, then search `src/OcuRush/Test`, `ci/` and `tests/` for any other assertion of a `pending` state read 15 s or more after a click, of a decision inserted with `ChosenAt` 0 that reaches `Carry`, or of the scene's call sequence after a completion, and update it.
- `src/OcuRush/Test/ChoiceAgain.cls`, three tests:
  - `TestAChoiceNotCarriedOutReadsFailedAndAnotherOptionIsThenCarriedOutAndConfirmed` (matrix "Failed at 15 s", then "Re-choice, completed task"). It reads at 12 rounds of `Hang 1` after the `202`, then until `failed` in rounds of 0.25 s, at most 24. It asserts the advance's 409. It waits until about 22 s after the click, asserts the stored `ProductStatus` is still `awaiting` (the old confirmation is running), then re-chooses `whole-lot-keep`. Applied within 2 s (`ReadUntilApplied`'s ms), with the keep outcome and the lot at 1,804. The calls since the re-choice (`CallRows`, `Sequence`) hold, in order, a `C` answered 400, an `R` answered 201 and a `C` answered 200, with only `L` besides them and no `?`. `WaitCompleted` for two answered completions, then `WaitConfirmed` (100 rounds): `applied|confirmed`, letter `C`.
  - `TestAClaimedChoiceThatWasNeverSentIsChosenAgainWithTheSameOption` (matrix "Re-choice, never sent"). Staging: `InsertDecision(…, sent 1)`, `InsertCache(…, "workflow")`, `AgeDecision`.
  - `TestALateCompletionOfAnExpiredChoiceIsNotCarriedOutAndTheSceneIsChosenAgain` (matrix "Late completion"). Staging: `InsertDecision(…, sent 1)`, `InsertCache`, `AgeDecision`, then SQL `Sent = 0`. The assertions follow the matrix row, then the donate re-choice.
  
  Each state read is checked with `AssertFits`. Each test that makes a real choice waits for its completions, its scene process and its confirmation to end.
- `src/OcuRush/Test/SceneResponse.cls`, two tests:
  - `TestASceneProcessThatClosesTheIssueNotesItSoTheAdvanceOnlyMarksIt` (DW-89; matrix "Closed note"). It checks the cache row `closed` while no confirmation ran (the decision was never sent), and the advance under 2 s with `repaired`.
  - `TestASceneProcessWhoseReportFailsReturnsTheError` (DW-86; matrix "Failed report"). The order: `StartHolder`; `Issues.CompleteWorkflow` from the test (5 s); `Analysis.ReportAction(issue, $$$OK)` from the test; `StopHolder`; wait at most 40 s for no waiting process. It asserts decision `applied`, `Errors()` up, the cache row `workflow` and the product's list `closed`.
- `src/OcuRush/Test/ChoiceRule.cls`:
  - new `TestADecisionPendingFifteenSecondsReadsFailed` (`DecisionStatus`: pending at 14.9 s gives `pending`, at 15 s `failed`, with `now < chosenAt` `failed`; `applied` and `failed` unchanged);
  - the `Verdict` test gains rows: with `failed`, the same and another option are ""; with `pending` they are `same` and `choice-made`.
- `src/OcuRush/Test/ChoiceHosts.cls`:
  - new `TestACompletionOfACompletedTaskIsKnownByItsAnswer` (`CompletedBefore`: 400 with the product's text → 1; 400 "still running", 200 or 500 → 0);
  - new `TestTheDecisionIsKnownByWhenItWasChosen` (rows of run − 1 under `PausePoll`: `ChosenAtOf`, `StatusOf` with the right and a wrong `ChosenAt`, `MarkProduct` with a wrong `chosenAt` 0 rows and the right one 1; rows deleted).

**Acceptance Criteria:**
- AC 1 (AD-3, AD-19): Given a choice whose `Apply` fails, when the state is read 12 s after the click, then the decision is `pending`. By 18 s it reads `failed`, `productStatus` `awaiting`, the scene `ready` and the phase `scenes`, and each read fits the shape. `POST /day/advance` answers `409 day-in-play`. The stored status stays `pending` (`ChoiceAgain:TestAChoiceNotCarriedOut…`; `ChoiceRule:TestADecisionPendingFifteenSecondsReadsFailed`).
- AC 2 (AD-3, Integration per Rule 1): Given a `failed` decision, when another option is posted, or the same option of a decision whose send was lost, then the route answers `202` with a new `pending` decision that replaces the old one (still one row for the scene). The poll sends it, and the state then shows it `applied` within 2 s and later `confirmed` (`ChoiceAgain`'s three tests; `ChoiceRule`'s `Verdict` test).
- AC 3 (AD-3, AD-1, AD-2, AD-17): Given a re-choice of a scene whose workflow task was already completed, when `OcuRush Choice` sends it, then the product answers the completion `400`. `OcuRush Choice` starts a new analysis (`201`), the issue reaches `workflow`, and the completion with the new letter answers `200`. The new choice is `applied` within 2 s of the re-choice and then `confirmed`. The scene's calls never hold a single read of the issue (`ChoiceAgain:TestAChoiceNotCarriedOut…`, `…TestALateCompletion…`; `ChoiceHosts:TestACompletionOfACompletedTask…`).
- AC 4 (AD-3, AD-5, Concurrency): Given a decision replaced while its own confirmation still runs, when that confirmation's 20 s run out, then it writes nothing, and the new decision ends `confirmed`. Given a completion that reaches an expired decision, then `Carry` refuses it: it stores `failed`, writes no lot or ledger line and reports nothing (`ChoiceAgain`; `ChoiceHosts:TestTheDecisionIsKnownByWhenItWasChosen`).
- AC 5 (DW-89, AD-3): Given an applied choice whose scene process closed the issue while no confirmation ran, when the decision is `actionError` and `POST /day/advance` is sent, then the cache row reads `closed` and the advance answers `200` within 2 s with the decision `repaired`, with no report (`SceneResponse:TestASceneProcessThatClosesTheIssue…`).
- AC 6 (DW-86, AD-1 (f)): Given an applied choice whose report the product refuses, when the scene process ends, then `OnResponse` has returned that error and the cache row was not noted `closed` (`SceneResponse:TestASceneProcessWhoseReportFails…`).
- AC 7 (static): Given the tree, when `Test.Boundary`, `Test.Reset`, `Test.Clock`, `Test.ProductMemberMap`, `Test.StateRule` and `Test.ResetRegistry` run, then they pass: the hosts and the store take no lock and open no transaction, the clock reads are the allowed ones, and the gateway members and letters are unchanged. `docs/api.md` claims only what the server does (manual check).

### Review Findings

Code review 2026-12-04 (the follow-up the implement stage recommended). Layers: blind, edge, verification gap, acceptance; tier `full-opus`. Each item: severity / fix-risk / footprint / spec-status.

- [x] [Review][Decision] On a re-choice's new analysis the scene process lists the unconfirmed issue: AD-3 says no other code reads it until `productStatus` is final, and AD-2's lookup reads it (med / high / in-story / spec-bound) [src/OcuRush/Production/SceneProcess.cls:36]. Resolved under pre-answered checkpoint 2: the read is the scene process's non-blocking list lookup inside the analysis that `OcuRush Choice` starts, which the Design Notes plan ("AD-2: the scene process runs again"). Changing the lookup would race phase 2's `MarkOpen`. Ledgered as DW-95 `decision-pending`, recommending by-design plus an AD-3 clause.
- [x] [Review][Patch] `ChoiceAgain.ChoiceRequests` reads `Ens.MessageHeader` by SQL outside a lettered gateway method, against AD-1's "tests get no package exemption"; `Test.Boundary` misses it because the SQL goes through `GameCase.Count` (high / low / in-story / clear) [src/OcuRush/Test/ChoiceAgain.cls:186] Patched: the helpers `ChoiceRequests` and `Analyses` and the parameter `CHOICEITEM` are gone; the new-game test reads only the store and the call log (`Sequence`, `Reads`).
- [x] [Review][Patch] Nothing pins Design Notes decision 4: a completion answered 400 for a decision no longer `pending` must start no new analysis (med / low / in-story / clear) [src/OcuRush/Production/ChoiceOperation.cls:69] Patched: test 3 sends the stored-`failed` decision once more and asserts the 400 and no `R` (mutation recorded).
- [x] [Review][Patch] `TestAnotherOptionIsRefused…` asserts "no request was sent" before the poll could have sent one (med / low / in-story / clear) [src/OcuRush/Test/ChoiceAgain.cls:215] Patched: `Hang 0.4` before the check, as `Test.Choice` does; the QA mutation now also turns it red.
- [x] [Review][Patch] The `Refuses` half of `Reanalyze`'s per-round stop is pinned by no test of its own: the new-game test's `StatusOf` half also ends the request once the reset clears the store (med / low / in-story / clear) [src/OcuRush/Production/ChoiceOperation.cls:106] Patched: the new-game test marks the game `resetting` (`ChoiceHosts.PausePoll`) while the decision is still stored and asserts that the list reads stop (two mutations recorded).
- [x] [Review][Patch] Class docs not updated for the in-place replacement: `Store.Decision` (`Sent`, `ProductStatus`, `ChosenAt`) and `Engine.Choice` ("reads the scene's issue once") (low / low / in-story / clear) [src/OcuRush/Store/Decision.cls:1] Patched: the `Store.Decision` class and `ProductStatus` docs and the `Engine.Choice` class doc.
- [x] [Review][Patch] Test 1 does not assert the keep outcome its Tasks line names (low / low / in-story / clear) [src/OcuRush/Test/ChoiceAgain.cls:98] Patched: "with the keep option's outcome".
- [x] [Review][Patch] AC 3 cites `TestALateCompletion…`, which checks no call of the issue (low / low / in-story / clear) [src/OcuRush/Test/ChoiceAgain.cls:150] Patched: test 3 asserts that the calls since the donate re-choice start `CR` and that none is a read of the issue itself.
- [x] [Review][Patch] No doc says the new analysis composes the ready scene again from the product's current data (low / low / in-story / clear) [src/OcuRush/Production/ChoiceOperation.cls:94] Patched: `Reanalyze`'s doc.
- [x] [Review][Patch] The `Refusal` doc reads "… and not-ready … and expired"; the DW-86 test's doc says the error count goes up "by one" (2 measured, asserted `>`) (low / low / in-story / clear) [src/OcuRush/Engine/Choice.cls:394] Patched: both docs.
- [x] [Review][Patch] The `ChoiceHosts` tests AC 3 and AC 4 cite have no `mutation:` line, and the AC 4 mutation's red depends on the first completion answering in under about 7.5 s, which the QA timing note does not say (low / low / in-story / clear) [spec Verification] Patched: two `mutation (CR)` lines and the AC 4 line qualified (Verification).
- [x] [Review][Patch] No reverse-order evidence for QA's two tests (low / low / in-story / clear) [src/OcuRush/Test/ChoiceAgain.cls] Done: on a fresh `ocr-2-6d-crdev`, `ChoiceAgain` with its five methods renamed into reverse order passed (76.5 s), then 0 decisions, 0 waiting processes, `Unclean()` "".
- [x] [Review][Defer] `Test.Boundary` does not see SQL on `Ens*`/`SC*` tables passed as a string to a test helper [src/OcuRush/Test/Boundary.cls] — deferred: pre-existing Epic 1 scanner gap, out-of-footprint (med / med); DW-96 `routed` owner `burndown`.

Rejected:
- (low) `Carry` does not compare the decision `Seen` read with the one `Refusal` reads (Edge). It needs a completion 15 s or more after the click (all of `OcuRush Choice`'s pool, at least scenes + 1 jobs, busy for 15 s, or a stalled poll) plus a click inside the about 0.1 s between `Seen` and `Carry`, and the fix adds a parameter. reopen_if: a played run shows a decision `applied` whose lot change does not match its letter.
- (low) A request queued past a re-choice adopts the new decision; its 400 then ends as an error although the choice was carried out (Edge, Blind). This is spec-bound (decision 2: no message property) and needs a request queued 15 s. `Seen`'s letter check stops a wrong letter, and the repair marks a stale `actionError` `repaired`.
- (low) `Claim`'s `UPDATE` and its `SELECT` are two statements (Edge). `Claim` is unchanged by this story, and the window needs an unsent row 15 s old replaced between them.
- (low) `OcuRush Choice` does not apply the 15 s rule itself, so an expired request uses up the task (Edge, Blind). This is spec-bound (matrix "Late completion": `Carry` is the guard) and needs a request 15 s late.
- (low) `StartAnalysis` runs before a `Refuses` check of its own (Edge). It runs about 15 ms after `Complete`'s check, and the reset's purge, abort and deletions clear what it started (QA's new-game test). reopen_if: a fingerprint after a new game shows a stray analysis.
- (low) The old `Confirm` keeps polling after `Carry` stores `failed` (Edge). This is spec-bound (it stops when `StatusOf` is ""), and its `actionError` then says what `docs/api.md` says.
- (false) `ChosenAtOf` returns "" after `Refuses` passed, so a completion would be sent during a reset (Edge). A decision row is deleted only by the reset's `ClearStore`, long after the reset marks the game `resetting`, which `Refuses` read one statement earlier.
- (low) `InsertDecision` takes `ChosenAt` from the scene's `RaisedAt` (Edge). This is decision 5, and every staged test acts within about 8 s of it.
- (low) The DW-86 test fails if the completion answers after 10 s while the lock is held (Edge). It was measured at 5.0 s here and 13 of 13 times in 2.6c. reopen_if: that test fails on `Apply`'s lock timeout.
- (low) Test 1's `awaiting` check at about 22 s has 2.8 s of margin (Edge). It was measured, and it fails loudly rather than passing silently. reopen_if: it fails at "the first choice's confirmation is still running".
- (false) The `ChoiceOperation` class doc overclaims the replaced-decision stop (Edge). It says `ChosenAt` is read when the request starts, so a later request works for the decision it reads.
- (low) `Reanalyze`'s timeout and "still running" paths are untested (Blind). The time check is bounded and plain in the code, decision 6 is no AC, and a test would add about 30 s to a class near the per-call cap. reopen_if: an `OcuRush Choice` job is busy more than 30 s on one request.
- (low) `MarkApplied` is misnamed now that it also stores `failed` (Blind). The spec names the extended method, so this is cosmetic.
- (low) `Trace` and `Others` repeat one 8-line walk (Blind). They are two helpers of one test, so this is cosmetic.
- (rejected) The matrix row "Re-choice, completed task" still says "only list reads" (Acceptance). Its fix edits the spec under review; the Spec Change Log already asks the lead to amend it.

Gate after the patches: a fresh `ocr-2-6d-crf1`, built from the final tree, passed batches B1 to B10 with 350 passed, 350 declared and 0 failed, `Test.Clock` included. Every stack was removed. No high or medium finding is left unresolved: DW-95 (`decision-pending`) and DW-96 (`routed`) are owned by `burndown`.

## Spec Change Log

- Implement-stage decision (small, inside this story): the matrix row "Re-choice, completed task" and the Tasks line for `TestAChoiceNotCarriedOut...` say the scene's calls since the re-choice are `C400, R201, C200` "with only list reads of the issue besides them" and no `?`. Measured on the real stack: the new analysis runs the scene process again, so its composer also reads the event, the part, the lot and the part's purchase-order lines (letters `F`, and one `?` for the part under `/products/`). The test asserts `CRF?FFC` and that the `?` is a read of the part, never of the issue. AC 3 ("never holds a single read of the issue") holds as written. The row's wording needs the composer's reads added when the lead next amends the spec.
- Implement-stage decision: the test re-chooses at about 22 s as the Tasks line says (`Hang 7` after the 409 read; the first version re-chose at 19.5 s, before the first confirmation's 20 s could run out).

## Review Triage Log

### 2026-12-04 - Review pass
- verdicts: 29 findings reported (10 blind, 8 edge, 8 gap, 3 intent), grouped into 24 rows - high 0, medium 3, low 18, false 3, maybe-false 0
- findings:
  - `[low]` `[reject]` Blind 1 / Edge 3: `Carry` does not compare the decision it works for with the pending row (an old completion read the decision, the scene is re-chosen in the ~100 ms before `Carry` takes the lock) - the window needs a click inside one `Apply` and a late completion that itself follows a failure; the fix adds a refusal code and a `ChosenAt` through `Seen`. reopen_if: a played run shows a decision `applied` whose lot does not match its letter.
  - `[low]` `[reject]` Blind 2: a re-choice through `Reanalyze` can pass its own 15 s window - spec-bound (AD-3's 15 s, decision 6); measured 0.30 s from the 400 to `applied`; only the product's 10 s completion plus a 10 s analysis wait reaches it, and then the choice reads `failed` and can be chosen again.
  - `[low]` `[reject]` Blind 3 / Edge 1 / Edge 8: `Complete` reads `ChosenAt` itself - spec-bound (Design Notes decision 2: no message property); a request starts 0.1 s after the click and a re-choice needs a decision 15 s old, so only a request queued for 15 s reaches it.
  - `[false]` `[reject]` Blind 4 / Edge 4: a re-choice makes no read of the issue, so it never answers `not-ready` for a vanished issue - spec-bound (decision 1, AD-3: no read of an unconfirmed issue); `docs/api.md` line 40 stays true because no issue is deleted outside a reset, which clears every decision.
  - `[low]` `[reject]` Blind 5: `docs/api.md` does not say a `failed` decision can end `actionError` or what the advance says about it - public text beyond the three ruled texts is a veto item; the three texts were used verbatim.
  - `[low]` `[reject]` Blind 6: `failed` is read-time and stored only by `Carry` - by design (AD-3); the readers of the stored status (the advance's gate, repair) use the scene's status or `applied`.
  - `[low]` `[reject]` Blind 7: a late completion of an expired decision leaves the issue at `workflow action triggered` - by design (matrix row "Late completion"): the next choice goes through the new analysis.
  - `[low]` `[reject]` Blind 8: an error from `Reanalyze` still runs the 20 s `Confirm` - spec-bound ("`Confirm` then runs as today, whatever was answered").
  - `[low]` `[reject]` Blind 9 (slow, clock-bound tests) and Blind 10 (a long doc line, `Completions` without an SQLCODE check, positional `now`, `InsertDecision`'s `ChosenAt`) - the 12/18/22 s steps are the spec's; every other caller of `InsertDecision` passed in the unit gate; the helper rest is cosmetic.
  - `[false]` `[reject]` Blind 10 (last point): the `Accept` doc says no read is made when the look found a decision - `Answer` has already returned for `same` and `choice-made`, so only a `failed` decision reaches that branch.
  - `[low]` `[reject]` Edge 2: `Reanalyze` does not re-check the decision just before its final completion - the gap is one `StampAnalyses` and one list read (about 50 ms) and a replacement needs a decision 15 s old.
  - `[low]` `[reject]` Edge 5: `Record` with "" when the row vanished under a reset - the reset sets the game `resetting` and clears scenes, so `Look` under the lock answers a refusal first.
  - `[low]` `[reject]` Edge 6: a 400 on a decision that is no longer pending returns the error as before this story - not caused by this story.
  - `[medium]` `[patch]` Gap 1 / Gap "other": the re-choice of test 1 came at about 19.5 s, so the stale confirmation guards were not reliably exercised (the spec says about 22 s) - `Hang 4` changed to `Hang 7`; the AC 4 mutation was re-observed red at the new time.
  - `[low]` `[reject]` Gap 2: the `StatusOf` stop in `Confirm` alone is masked by the guarded `MarkProduct` - the stop only saves reads and cache notes; the spec's mutation removes both.
  - `[medium]` `[patch]` Gap 3: nothing pinned that a re-choice reads no issue (list reads are stripped from the sequence) - test 2 asserts the scene's calls begin `FFFC`; mutation `Accept` reads the issue → `LFFFC` red.
  - `[medium]` `[patch]` Gap 4: the order of `Refusal` (`expired` last) was not pinned - `ChoiceApplied:TestEffectWorkThatIsStale...` ages the decision 15 s for each refusal and un-ages it before the final apply; mutation `expired` moved first → red.
  - `[low]` `[reject]` Gap 5: no test of the `Reanalyze` timeout, "no process" and "still running" paths - they need a staged product state and are not among the spec's three tests. reopen_if: a product change makes `runissueanalysis` answer 400 on a re-choice.
  - `[low]` `[reject]` Gap 6: `InsertDecision`'s `ChosenAt` is the scene's `RaisedAt`, so the DW-86 test (5 s lock wait) could exceed 15 s only for a scene that took about 10 s to become ready - the spec's decision 5; a later clock stamp would break `Test.Clock`.
  - `[low]` `[reject]` Gap (other): test 2 checks one request, not none later - minor.
  - `[false]` `[reject]` Gap (ACs): AC 1, 2, 3, 5, 6, 7 have pinning tests with mutation lines; no unfalsifiable assertion found.
  - `[low]` `[reject]` Intent: the matrix row "Other option within 15 s" has no new HTTP test - `Test.Choice` (409 `choice-made` within 15 s) covers it and passed.
  - `[low]` `[reject]` Intent: `Reanalyze` branches untested - as Gap 5.
  - `[low]` `[reject]` Intent: the test asserts `CRF?FFC`, the row says list reads only - recorded as a decision in the Spec Change Log; AC 3 holds.

## Design Notes

**Governing ADs:**
- AD-3: the 15 s rule, `failed` stored only by the scene process, the re-choice, the confirmation, and no issue read by other code while unconfirmed.
- AD-1, as written: `runissueanalysis` is documented REST and `StampAnalyses` is letter (a). AD-1's list of REST operations names "starting an analysis"; no new letter.
- AD-2: the scene process runs again for the new analysis and never opens the issue object.
- AD-5: the run on every round, and a silent stop.
- AD-13 and "Player-request privileges": the route writes only the store. No new grant.
- AD-17: a re-choice is `applied` 0.30 s after the `400` (measured); the test bound is 2 s.
- AD-19: `Advance.Now`, the allowed call-timing read, through `COUNTER`.
- AD-9: `docs/api.md`.

Conventions: Concurrency, Product defects, Public text.

**Measured while planning** (throwaway `ocr-2-6d-measure`, 2026-12-04, built from HEAD `938bb5a6a5845f458c545252a05e7a2cb91ccc5f`, started and removed by this stage; scratch classes loaded on the stack only; the dev slot was not used):
- Every production job (the `OcuRush Choice` pool among them) runs as `_Ensemble` with the roles `%All`, so `StampAnalyses` works from `OcuRush Choice`.
- **The re-choice after a completed task.** The `-L2` markdown left the decision `pending`/`awaiting`, `Sent` 1, and the issue at `workflow action triggered` 5.4 s after the click. The steps, measured from the re-choice:
  - the completion with `C` answered `400` "Issue with id [<uid>] is not in workflow status." in 4.8 ms;
  - `runissueanalysis` with `OcuRush Scene` answered `201` in 4.8 ms;
  - after 3 rounds of `StampAnalyses` plus a list read (0.1 s apart), the issue was at `workflow` 0.23 s after the re-choice, with 2 tasks and 1 waiting process;
  - the completion with `C` carried the choice out (`applied`) 0.295 s after the re-choice; it answered `200` in 5.015 s, and the issue was `closed` at 5.37 s;
  - a new game afterwards left 0 options and 0 analyses, and the fingerprint matched.
  
  The old confirmation, still polling, marked that new choice `confirmed`. This is the cross-marking that `ChosenAt` now prevents: had the re-choice come later, it would have marked it `actionError`.
- **DW-89 staging.** A decision marked sent plus a cache row at `workflow`, then the completion sent by the test (5.2 s): `applied`, the cache `closed` (written only by the scene process) and the issue `closed`. With `actionError` set, the advance answered `200` in 0.29 s with the decision `repaired`.
- **DW-86 staging.** The world lock was held while the test completed the task (5.0 s). The test's own report closed the issue in 0.7 ms, then the lock was released at 5.13 s. `Carry` applied, and the scene process's report failed. The process ended at 30.1 s with 2 more error responses, the decision `applied` and the cache `workflow`.

**Decided in-stage (small, reversible, inside this story):**
1. A re-choice makes no product read and leaves the cache row as it is. This departs from the U-32 sketch ("rewritten from the route's read") because AD-3 lets no other code read an unconfirmed decision's issue. The cache row already follows the product through `OcuRush Choice`, and the re-analysis notes each status it reads. `docs/api.md` l.40 (`not-ready` when the product no longer holds the issue) stays true: outside a reset no issue is deleted, and a reset clears every decision.
2. The identity of a decision is its `ChosenAt`, read by `OcuRush Choice` when the request starts. No message property is added, so `ChoiceRequest`'s storage is unchanged. A re-choice cannot come before 15 s, and a request starts 0.1 s after the click. A request queued past a re-choice reads the new `ChosenAt`, and the letter check in `Apply` (`Seen`) still stops a wrong letter.
3. `expired` is the last refusal, so `Carry` stores `failed` only for a ready scene of the open day. The other refusals still change nothing.
4. `Reanalyze` runs only while the decision is `pending`. A late completion may already have carried out a same-letter re-choice, and then there is nothing to analyze.
5. `InsertDecision` takes `ChosenAt` from the scene's `RaisedAt`, so staged decisions are as fresh as their scene with no clock read in a test. `AgeDecision` makes one expired by SQL.
6. A failed re-analysis (no `workflow` within 10 s) returns an error and leaves the decision `pending`, which expires again. A new game is always the way out.

**Public text, `docs/api.md`** (the three texts drafted in 2.6c and accepted by U-32 as the starting point, used verbatim; no other public text):
- l.12, choice route, appended: "If the server has not carried a choice out 15 seconds after it was made, its decision reads `failed`, and the scene can be chosen again with any of its options; the new choice replaces the failed one."
- l.41, `choice-made`: "`POST /scenes/<sceneId>/choice` names another option than the one already chosen for the scene, while that choice is `pending` or `applied`. The decision does not change."
- l.82, after "…until then `outcome` is `null`.": "`status` is `failed` when the choice was not carried out within 15 seconds; the scene then stays `ready`, and the day cannot advance until a new choice of it is `applied`."

**For the lead (Rule 20, Rule 17):**
- Recommended for the spine, under "Product defects": "Measured (Story 2.6d): production jobs run as `_Ensemble` with `%All`. On an issue whose workflow task was completed, `runissueanalysis` answers `201` in 5 ms, and with the status stamp every 0.1 s the issue is at `workflow` 0.23 s later. A completion with the new letter then carries the choice out 0.30 s after the first `400`."
- No veto item: no new public text beyond U-32's, no grant, no stored-data change, no new dependency.

**Ledger (Rule 17):**
- DW-10: addressed (built here, AC 1 to AC 4).
- DW-89: addressed (AC 5, staged without a confirmation, measured).
- DW-86: addressed (AC 6, staged with the world lock, measured).

**Integration ACs (Rule 1):** AC 2 and AC 3. The chain is the route → `OcuRush Entry` → `OcuRush Choice` (new analysis) → the product → the scene process → `Carry` → the store → `GET /state`. Both run against a real instance.

**Consumed-by:**
- 2.7: the play-through reports any `failed` decision and may re-choose.
- 4.1: the page offers to choose again on `failed` (AD-3).

**Consumes:**
- `Issues.CompleteWorkflow`, `Issues.StartAnalysis`, `Analysis.StampAnalyses`, `Dataset.ListRecords`;
- `Advance.AnalysisService`, `Advance.Now`;
- `Store.Decision`, `Store.IssueCache`;
- the 2.6c confirmation and its test helpers.

**Extend, don't copy (Rule 2):**
- `MarkApplied` gains `to`, and `MarkProduct` gains `chosenAt`.
- `ChosenAtOf` and `StatusOf` follow `Unsent`.
- The read round is shared by `Confirm` and `Reanalyze`. `Reanalyze` reuses `AnalysisService` and `STILLRUNNING` and follows `Settle`'s stamp-then-read order.
- `DecisionStatus` sits beside `Verdict`.
- The test helpers in `GameCase` and `Test.Choice` gain arguments. `Sequence` gains a letter.

**Size.** One implement pass, about 2.6c's size: five changed source files plus the docs, one new test class (3 tests), five new tests in existing classes, and about six changed test files.

## Verification

Run every command from `/Users/jbrandt/git/contests/contest-50/OcuRush`. Each runs in the foreground with `timeout: 600000`, one test class or batch per call, and finishes in under 150 s. At most two `ocr-*` projects exist at once. State-changing work runs only on `ocr-2-6d-*` stacks, never on the dev slot. If the harness moves an image build to the background, do not start a second build: wait for it in short foreground checks, never with `Monitor`.

**Commands:**
- (once per source change, before `up`) In a call of its own: `OCURUSH_WEB_PORT= OCURUSH_PROFILE=test docker compose -f docker-compose.yml -p ocr-2-6d-<purpose> build`. Then (loop) `bash ci/stack.sh up 2-6d <purpose>`. Expected: `project=ocr-2-6d-<purpose>`.
- (loop) On `ocr-2-6d-dev`, after a class change: `docker compose -f docker-compose.yml -p ocr-2-6d-dev cp <file> iris:/opt/ocurush/<same path>`, then `$SYSTEM.OBJ.Load(<path>,"ck")`. After a change to `ChoiceOperation`, `SceneProcess`, `Store.*` or `Engine.Choice`, run `Do ##class(OcuRush.Product.Production).RestartProduction()` once, because a running job keeps the old code.
- (loop) One class per call, each under `OcuRush.Test.`: `ChoiceRule`, `ChoiceHosts`, `ChoiceAgain`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`, `Choice`, `ChoiceApplied`, `Boundary`, `Reset`, `Clock`, `ProductMemberMap`, `StateRule`, `State`.

  `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:OcuRush.Test.<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-2-6d-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'`

  Expected: each method `passed`. Timings (inference): `ChoiceAgain` about 60 s, `SceneResponse` about 65 s.
- (once) `bash ci/stack.sh down ocr-2-6d-dev`. Then the shell suite, one file per call: `bash tests/ci/<name>.test.sh` for each of `build`, `gate`, `repo`, `stack`, `unit-test` and `workflow`. Then `OCR_STORY_KEY=2-6d bash ci/install-test.sh` in its own call. Expected: no `FAIL` line, and every script exits 0.
- (once) The unit gate on a fresh stack `ocr-2-6d-f1`, built and started as above, one call per batch: `OCR_UNIT_STACK=ocr-2-6d-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh`. The batches:
  - B1 `Advance AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild`;
  - B2 `CustomCubes CustomObjects Gateway`;
  - B3a `Generator Installer Issues Kit ProductMemberMap Production Reset ResetRegistry SeasonActivation ServiceUser`;
  - B3b `Routes`;
  - B4 `Scene WebApps World WorldLock WorldPlan WorldRule`;
  - B5 `ChoiceHosts ChoiceRule EffectRule KpiRead State StateRule`;
  - B6 `Choice`;
  - B7 `ChoiceApplied`;
  - B7b `SceneResponse`;
  - B8 `ChoiceConfirmed`;
  - B9 `ChoiceRepaired`;
  - B10 `ChoiceAgain`.
  
  Then `bash ci/stack.sh down ocr-2-6d-f1`. Expected: every batch passes. The declared counts sum to 340 plus 8 new `Test*` methods, which is 348.
- (once) Hermeticity, on a second fresh stack `ocr-2-6d-f2`: run `Test.ChoiceAgain` and `Test.SceneResponse` in reverse method order (a scratch copy with the methods renamed, loaded from the scratchpad; then the repo file loaded again). Expected: all pass. After each class, `SELECT COUNT(*) FROM OcuRush_Store.Decision` is 0, `Analysis.WaitingProcessCount()` is 0 and `Unclean()` is "".
- (once) Mutations (Rule 19), at least one per AC. Each is loaded from a scratchpad copy on `ocr-2-6d-dev` (with the production restarted after a host or engine change), observed red, then the repo file loaded again. Afterwards `git status --short`, `git diff --stat` and the md5 of every changed file are as they were. The implement stage records each one here as `mutation: <change> → <test red>`, at least these:
  - AC 1: `EXPIRESECONDS` 10 (red at the 12 s `pending` read);
    mutation: `EXPIRESECONDS` 15 to 10 → `ChoiceAgain:TestAChoiceNotCarriedOut…` red at "12 seconds after the click the decision is still pending".
  - AC 1: `DecisionStatus` never `failed`;
    mutation: `DecisionStatus` returns `status` always → `ChoiceRule:TestADecisionPendingFifteenSecondsReadsFailed` red (15 s, later and counter-went-back rows).
  - AC 2: `Verdict` ignores `decisionStatus` (409);
    mutation: `Verdict` without `|| (decisionStatus = "failed")` → `ChoiceRule:TestTheVerdictOfEachSceneDecisionAndOption` red (the failed rows).
  - AC 2: `Record` keeps `Sent` (never sent);
    mutation: `Record` without `tDecision.Sent = 0` → `ChoiceAgain:TestAClaimedChoiceThatWasNeverSentIsChosenAgainWithTheSameOption` red (no further request, never applied).
    mutation: `Accept` reads the issue for a re-choice too (`If 1 {`) → `ChoiceAgain:TestAClaimedChoiceThatWasNeverSentIsChosenAgainWithTheSameOption` red (the scene's calls start `LFFFC`, not `FFFC`).
  - AC 3: `Complete` without `Reanalyze`;
    mutation: `Complete` keeps the 400 as its status instead of `Reanalyze` → `ChoiceAgain:TestAChoiceNotCarriedOut…` red (applied only after 4.9 s, sequence all `L`).
  - AC 3: `Reanalyze` without `StampAnalyses`;
    mutation: `Reanalyze` without the `StampAnalyses` call → `ChoiceAgain:TestAChoiceNotCarriedOut…` red (no second completion in time).
    mutation (CR): `CompletedBefore` returns `httpStatus = 400` alone → `ChoiceHosts:TestACompletionOfACompletedTaskIsKnownByItsAnswer` red ("a 400 that says the issue is still running is not").
    mutation (CR): `Complete` without `&& (StatusOf(…) = "pending")` (Design Notes decision 4) → `ChoiceAgain:TestALateCompletion…` red at "and OcuRush Choice starts no new analysis for a decision that is no longer pending" (and the donate re-choice that follows is not applied).
  - AC 4: `Confirm` without the `StatusOf` stop, and `MarkProduct` without `chosenAt` (the re-choice ends `actionError`);
    mutation: `Confirm` without the `StatusOf` stop and `MarkProduct` without `AND ChosenAt = ?` → `ChoiceAgain:TestAChoiceNotCarriedOut…` red at "the decision ends applied and confirmed with the letter C, not an action error". (CR) This red needs the old confirmation's 20 s to run out after the re-choice at about 22.2 s and before the new issue closes at about 27.6 s. That holds while the product answers the first completion in roughly 2 to 7.5 s (measured 5.01 s); a later answer lets the unguarded confirmation write `confirmed`, and the test stays green.
    mutation (CR): `MarkProduct` without its `AND ChosenAt = ?` line → `ChoiceHosts:TestTheDecisionIsKnownByWhenItWasChosen` red ("MarkProduct with a wrong chosenAt changes nothing", "so the row is as it was", "with the right chosenAt it changes one row").
  - AC 4: `Refusal` without `expired` (the late completion sets the lot to 0);
    mutation: `Refusal` without the `expired` line → `ChoiceAgain:TestALateCompletion…` red (lot changed, issue reported). Refusal order: `expired` moved first → `ChoiceApplied:TestEffectWorkThatIsStaleResettingOrMismatchedChangesNothing` red (the decision aged 15 s).
  - AC 5: `OnResponse` without its `Note`;
    mutation: `OnResponse` without the `IssueCache.Note` line → `SceneResponse:TestASceneProcessThatClosesTheIssue…` red (cache row stays `workflow`, decision not `repaired`).
  - AC 6: `OnResponse` returns OK whatever the report answered;
    mutation: `Set tSC = $$$OK` after the report → `SceneResponse:TestASceneProcessWhoseReportFails…` red (error count unchanged).
  - AC 7: `Decision.StatusOf` wrapped in `TSTART`/`TCOMMIT` (`Boundary` red).
    mutation: `TStart` in `Decision.StatusOf` → `Boundary:TestTheProductionHostsOpenNoTransaction` red.
  - (QA) Two tests added to `src/OcuRush/Test/ChoiceAgain.cls` (existing file, no new file; the declared `Test*` count is 350):
    - matrix "Other option within 15 s" (real HTTP, staged pending decision as fresh as its scene): `TestAnotherOptionIsRefusedWhileTheChoiceIsStillPending`;
      mutation: `Engine.Choice.Look` reads the decision with the counter plus 100 (a pending decision reads `failed` in `Look`) → `ChoiceAgain:TestAnotherOptionIsRefusedWhileTheChoiceIsStillPending` red ("another option is refused", "with choice-made and its words", "and it was not chosen again"; re-observed in CR, also "no request was sent in the next 0.4 seconds").
    - a new game while `Reanalyze` waits (scene item disabled so the new analysis cannot reach `workflow`): `TestANewGameWhileTheIssueIsAnalyzedAgainLeavesTheStartingFingerprint` (reworked in CR: it reads only the store and the call log, and marks the game `resetting` before the new game);
      mutation (CR): `Reanalyze` without its per-round `Refuses`/`StatusOf` stop line → `ChoiceAgain:TestANewGameWhileTheIssueIsAnalyzedAgainLeavesTheStartingFingerprint` red at "while the game is resetting OcuRush Choice reads the issue no more" and "4 seconds after the new game the call log holds no row of the old run".
      mutation (CR): that line without `..Refuses(pRequest.Run) ||` → the same test red at "while the game is resetting OcuRush Choice reads the issue no more".
  - (QA) `ChoiceAgain` test 1 timing, measured on a fresh `ocr-2-6d-qa`: click to re-choice 22.2 s (22.1, 22.2, 22.2 in three probes), the first completion answered 200 in 5.01 s (5.01, 5.01 in the probes), so the old confirmation ends at about 25.1 s and the margin is about 2.8 s. A later first completion only widens it; no test change.

**Shared surfaces:**
- the state's `decision.status` 15 s or more after a click (`Test.ChoiceConfirmed` l.103, l.105);
- `GameCase.InsertDecision`'s `ChosenAt`, used by `SceneResponse`, `ChoiceApplied`, `ChoiceHosts` and `Choice`;
- `Test.Choice.Completions` and `WaitCompleted`, and `ChoiceConfirmed.Sequence`;
- the one `Decision` row per scene, now replaced in place;
- `Choice.Refusal`'s codes (`ChoiceApplied:TestEffectWork…` asserts the order);
- `OcuRush Choice`'s job, about 0.3 s longer on a re-choice;
- the declared `Test*` count (348).

Every test added or changed passes on a fresh environment, in either order. A test that makes a real choice ends only once its completions have answered, its scene process has ended and its decision's product status is final.

**Manual checks:**
- `docs/api.md`: every passage matches the code. No sentence claims a repair of `workflow action error` or a new error code.
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-6d-*`.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** A `pending` decision reads `failed` 15 s after its click (`Choice.DecisionStatus`, `EXPIRESECONDS`; read by `State`, `Look` and `Refusal`); only `Carry` stores `failed` (refusal `expired`). A `failed` decision stands for nothing: any option answers `202` and `Record` replaces the row in place, with no product read. `OcuRush Choice` answers a completion `400` "not in workflow status" with `Reanalyze` (`StartAnalysis`, `StampAnalyses`, list read, new completion), identifies its decision by `ChosenAt` (`ChosenAtOf`, `StatusOf`, `MarkProduct(chosenAt)`) and stops the confirmation of a replaced decision. `docs/api.md` has the three ruled texts. DW-89 and DW-86 are pinned by two new `SceneResponse` tests. DW-10 addressed.

**Files changed.** `src/OcuRush/Engine/Choice.cls` (15 s rule, `Verdict` argument, re-choice, `expired`, `MarkApplied` `to`); `src/OcuRush/Engine/State.cls` (counter once per read, `ChosenAt`, effective status); `src/OcuRush/Production/ChoiceOperation.cls` (`CompletedBefore`, `Reanalyze`, shared `ReadIssue`, guarded `Confirm`); `src/OcuRush/Production/SceneProcess.cls` (doc); `src/OcuRush/Store/Decision.cls` (`ChosenAtOf`, `StatusOf`, `MarkProduct` `chosenAt`); `docs/api.md`; tests: new `Test/ChoiceAgain.cls` (3), `SceneResponse` (+2), `ChoiceRule` (+1 and rows), `ChoiceHosts` (+2), `GameCase` (`InsertDecision`, `AgeDecision`, `InsertCache`), `Test/Choice`, `ChoiceConfirmed`, `ChoiceApplied` (refusal order with an aged decision).

**Review.** 4 layers, 29 findings in 24 rows: 3 patched (all medium, test-only: the re-choice of `ChoiceAgain` test 1 moved from 19.5 s to 22 s; a no-issue-read assertion in test 2; the refusal order pinned with an aged decision in `ChoiceApplied`), 0 deferred, 21 rejected with their reasons in the Review Triage Log (spec-bound, by design, negligible or cosmetic; two carry a `reopen_if`). No intent gap.

**Follow-up review recommended: true** (two or more medium patches on a first pass). Unverified risk: test 1 now re-chooses about 3 s before the first confirmation ends, which is tight if the product's completion returns late; and the matrix row "Re-choice, completed task" says "only list reads" where the scene process's composer also reads the part (see Spec Change Log).

**Verification performed (all on throwaway `ocr-2-6d-*` stacks, removed; the dev slot was not touched).** Loop classes on `ocr-2-6d-dev` (ChoiceRule, ChoiceHosts, ChoiceAgain, SceneResponse, ChoiceConfirmed, Choice, ChoiceApplied, Boundary, Clock, StateRule, ProductMemberMap, State, ChoiceRepaired): all passed. Shell suites `build gate repo stack unit-test workflow`: all passed; `OCR_STORY_KEY=2-6d bash ci/install-test.sh`: ok. Unit gate on a fresh `ocr-2-6d-f1`, batches B1 to B10: 348 passed, 348 declared, 0 failed (`Test.Clock` included). Hermeticity on a fresh `ocr-2-6d-f2`: `ChoiceAgain` and `SceneResponse` in reverse method order passed, each followed by 0 decisions, 0 waiting processes and `Unclean()` "". 12 mutations observed red and reverted (lines in Verification). Manual: `docs/api.md` holds only the three ruled texts. After the stage `docker ps -a`, `volume ls`, `network ls` and `image ls` show nothing named `ocr-2-6d-*`.

**Residual risks.** Low-probability races rejected in triage (a click inside one `Apply` for `Carry`'s identity; a request queued 15 s). The `Reanalyze` failure paths (timeout, no process, still running) have no test. The shell suites `repo` and `stack` ran in one message with the next two, one after another by the harness; no result was affected.
