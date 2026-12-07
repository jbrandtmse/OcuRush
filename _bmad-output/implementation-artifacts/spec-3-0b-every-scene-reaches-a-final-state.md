---
title: 'Story 3.0b: Every scene reaches a final state'
type: 'bugfix'
created: '2026-12-05'
status: 'done'
baseline_revision: 'a72a730c6c8985187f54e7d66ed4df1940b03ac5'
baseline_commit: 'a72a730c6c8985187f54e7d66ed4df1940b03ac5'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-0-epic-2-deferred-cleanup.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** A day can block for good (Epic 2 retro R1, R3). `Engine.Advance.Raise` throws when the product holds anything but one issue for a `raising` scene, so the day stays `raising` and every later advance or choice fails the same way. Nothing moves a `ready` scene to `failed`: one whose issue has left the product's list, or whose `Choice.Apply` errors on every attempt, stays `ready`, and only `POST /game` ends the day. AD-16 says a scene that does not get going "is marked `failed` with a plain message and does not block the day". Story 3.0b, sprint key `3-0b-every-scene-reaches-a-final-state`.

**Approach:** Phase 2 never throws for a scene whose issue it cannot find or start. It logs the product's error, leaves that scene `raising` and opens the day only once no scene is `raising`. The settle step fails a `raising` scene once the scene time has passed and then opens the day. An advance fails a `ready` scene whose issue the product's list no longer holds, when no choice of it is in flight. `Choice.Apply` counts the errors on completions of the scene's own decision, and the second one fails the scene and its decision. Each move to `failed` writes one row to `OcuRush.Engine.Log`.

## Boundaries & Constraints

**Always:**
- **The scene time (AD-16).** "After the scene time" means `Advance.SCENESECONDS` (10 s, AD-16's own number) on the elapsed counter (`Advance.Now`). For a `raising` scene it counts from phase 1: `Commit` stamps `RaisedAt` when it writes the scene, and `MarkOpen` stamps it again when phase 2 finds the issue, as it does today. One pure rule, `Overdue(since, now)`, decides both waits. It is true when `now - since` is at least `SCENESECONDS` or when `now < since` (the counter restarted). Today's raised-scene rule in `Settle` uses it.
- **Phase 2 (`Raise`).** A scene stays `raising`, with no issue, when phase 2 cannot get it going. That covers: the cube sync fails; the kind has no KPI definition; the KPI raise fails; the issue list read fails; the list holds 0 issues or more than 1; or the analysis read or start fails. Each product or definition error writes one `failure` row, code `raise-error`, source `OcuRush.Engine.Advance:Raise`, with the run, the day and the scene (or the kind), and it is not returned. `MarkOpen` marks `raised` each `raising` scene that phase 2 found, with its issue. It opens the game only when no scene of the day is still `raising`. Otherwise the game stays `raising`, and `Raise` returns OK. Errors of the lock and the store (`MarkOpen`'s own) are still returned. A found issue is handled as today (one analysis start, the "still running" 400 counts as started).
- **Settle (`Settle(readyToo = 0)`).** For a game that is `raising`, it marks `failed` each `raising` scene of the day whose scene time has passed, with `NOISSUETEXT` and code `scene-not-raised`, and makes no product call. Then it calls `MarkOpen(run, day, {})`, which opens the day if no scene is left `raising`, and goes on as for an open day. For an open day, it handles `raised` scenes as today, and a failure now also writes code `scene-not-taken-up`. Only with `readyToo` = 1 (the advance's call), it also reads the product's issue list (outside the lock) for each `ready` scene that has no decision, or whose decision's `ProductStatus` is not `awaiting`. A scene whose list holds no row is marked `failed` with `GONETEXT` and code `scene-issue-gone`. `GET /state` and `Choice.Accept` keep calling `Settle()`, so they make no new product call. Every move to `failed` goes through `MarkScene` under the world lock, from the status it expects (`raising`, `raised` or `ready`), in the scene's run. It writes one `failure` row (source `OcuRush.Engine.Advance:Settle`, the run, the day, the scene id as subject) only when the row actually changed.
- **Apply on every attempt (AD-3).** When `Choice.Apply` returns an error, a new private step runs under the world lock in one transaction. It runs only when no reset is under way, the run is current, the scene of that run is `ready` and its decision of that run is `pending` with the completion's letter. It adds 1 to the scene's new `ApplyErrors`. At `Choice.APPLYATTEMPTS` (2) it also sets the scene `failed` with `NOTCARRIEDTEXT` and the decision `pending` to `failed`, and writes one `failure` row, code `scene-not-carried-out`, source `OcuRush.Engine.Choice:Apply`. A completion whose letter is not the decision's (the stale completion of R2) is not counted. `Apply` still returns the error, and `OnResponse` still reports nothing. Only the scene process reaches this code, through `Apply`, so AD-3's "only the scene process sets `failed`" holds. The advance never writes a decision.
- **Messages and the day gate.** `Refusal`'s day gate is unchanged: a `failed` scene does not block the day. A choice of a `failed` scene is `not-ready`, as today (`Verdict`). The scene messages, new `Advance` parameters beside `FAILEDTEXT`:
  - `NOISSUETEXT`: "The product did not raise this scene's issue within 10 seconds, so the day goes on without it."
  - `GONETEXT`: "The product no longer holds this scene's issue, so the day goes on without it."
  - `NOTCARRIEDTEXT` (a `Choice` parameter): "This scene's choice could not be carried out, so the day goes on without it."
- **Contract (AD-9).** `docs/api.md` describes the new behavior (Tasks). The state's keys and `tests/contract/state-shape.json` are unchanged.
- **Concurrency, AD-1, AD-19.** No REST call is made under the world lock. No new gateway method or grant is added, and `OcuRushPlayer` is not widened. Tests call only existing gateway methods. The only time read is the elapsed counter through `Advance.Now`. Tests make time pass by moving `RaisedAt` back, or by waiting the real 10 s over HTTP; they never read a game clock.

**Never:**
- No edit to the architecture spine, `epics.md`, `Product/*`, `Engine/Reset.cls`, `ci/`, the shape file, or `irislib/`/`irissys/`. No storage block edited by hand.
- No report of an action status for a failed scene. Its issue stays as the product holds it, and reset clears it.
- No change to `Choice.Accept` (a choice of a scene whose issue is gone stays `409 not-ready`) or to `Choice.Seen`.
- Not in scope (3.0c): `ChosenAt` on `ChoiceRequest`, the letter mismatch as a refusal (R2), `Repair`'s attempt cap (R6), `SceneProcess` skipping a settled scene (R7), a retried advance on a day with no scenes (R11), `Store.Game.Current` failing closed (R12).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Never raised (R1) | KPI condition matches no event; `POST /day/advance` | `200`, day 1. The scene is `raising` with phase `dayStart`; `POST /day/advance` answers `409 day-in-play`. 10 s after phase 1, `GET /state` shows the scene `failed` with `NOISSUETEXT` and phase `outcome`; one `scene-not-raised` row. `POST /day/advance` then answers `200`, day 2. | `kpiissues` OK with 0 new issues: no row of its own |
| Two issues | the product holds 2 issues for the scene | the same as "never raised": no issue is taken, and the scene fails after the scene time | none |
| Product error in phase 2 | a scene of a kind with no KPI definition | `Raise` returns OK; one `raise-error` row naming the kind; the scene fails after the scene time | logged, not returned |
| Issue gone (R3) | `ready` scene, no decision, issue deleted; `POST /day/advance` | `200`, day 2; the day-1 scene is `failed` with `GONETEXT`; one `scene-issue-gone` row | none |
| Choice in flight | `ready` scene, decision `pending`/`awaiting`, issue deleted; advance | `409 day-in-play`; no issue read for the scene; the scene stays `ready` | none (AD-3) |
| Apply errors twice (R3) | first-line ledger uid taken; choose, wait for `failed`, choose again | after the 1st: scene `ready`, decision reads `failed` at 15 s; after the 2nd: scene and decision `failed`, `NOTCARRIEDTEXT`, one `scene-not-carried-out` row; `POST /day/advance` answers `200`, day 2 | `Apply` returns each error |
| Stale completion | decision letter A; completions with C twice | not counted: the scene stays `ready`, and `ApplyErrors` stays 0 | `Apply` errors (as today) |
| Reset under way / old run | `Apply` errors while resetting or with run − 1 | nothing counted, nothing failed | none |

</intent-contract>

## Code Map

- `src/OcuRush/Engine/Advance.cls`: `Advance` l.43-76 (calls `Settle()` at l.51, which becomes `Settle(1)`); `Commit` l.151-154 (stamp `RaisedAt = ..Tick()` on each new scene); `Raise` l.181-239 (throws at l.201-203 (no KPI), l.204 (raise), l.212 (list), l.213-215 (count), l.220-231 (analysis)); `Settle` l.250-282 (raised rule, `Tick` l.274-276); `MarkOpen` l.409-440 (today it gives every `raising` scene an issue and opens unconditionally); `MarkScene` l.446-464 (only `raised` →; add `from` and the log row); `ReadIssue` l.335-342 (reuse for ready scenes); `FAILEDTEXT` l.31; `Refusal` l.371-402 (unchanged). Class doc l.1-17.
- `src/OcuRush/Engine/Choice.cls`: `Apply` l.229-239 (log, then the new step, then `Flush`); `Carry` l.387-419 (the lock and transaction shape to follow); `MarkApplied` l.450-456 (extend with an optional message for the scene row); `Refusal` l.426-435 (reuse its first two checks); class doc l.1-13.
- `src/OcuRush/Store/Scene.cls`: new `Property ApplyErrors As %Integer [ InitialExpression = 0 ]`. The compiler adds it to the storage block: export the compiled class back, never hand-edit. Docs for `RaisedAt` (l.35-36: phase 1's write, then phase 2's find) and the class (l.1-7: who sets `failed`).
- `src/OcuRush/Production/SceneProcess.cls` `OnResponse` doc only (the second counted error fails the scene). `src/OcuRush/Engine/Turn.cls` doc only (`State` l.43-47 and the `Serve` doc: the state's settle also fails an overdue `raising` scene, with no product call). `src/OcuRush/Engine/Log.cls` class doc l.1-7 only (it also holds scene failures and phase-2 product errors).
- `docs/api.md`: l.11 (`POST /day/advance`), l.12 (choice), l.13 (`GET /state`), l.48 (refusals after the finishing work), l.82 (the decision's `failed`: "the scene then stays `ready` ... until a new choice of it is `applied`").
- Tests to reuse: `Test/Advance.cls` `CommittedDayOne`, `ShiftRaisedAt` l.329, `WriteSecondIssue` l.~620, `SceneOf`, `AdvancedDayOne`, `CallsTo`; the two tests that pin the throw (l.629-658) are rewritten. `Test/GameCase.cls` `LogRows` l.126, `InsertDecision` l.286, `AgeDecision` l.297. `Test/ApiCase.cls` `ReadyScene` l.197, `AdvanceDay`, `Choose`, `Get`, `ReadUntilScenes`. `Test/ChoiceApplied.cls` `Frozen` l.60, `LotOf` l.21. The ledger-collision staging is in `Test/SceneResponse.cls` l.135 (`Product.World.InsertLedger(<scene>-L2, …)`). The KPI definition: `Install.KpiDefinitions.ForKind`, `Product.Issues.EnsureKpiDefinition` l.19.
- Unchanged and read-only: `Engine/State.cls` (`Phase`: `raising` is `dayStart`), `Engine/PlayThrough.cls` (a `failed` scene is a fault, l.~262; `READYSECONDS` 15), `Production/ChoiceOperation.cls`, `Store/Decision.cls`.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Engine/Advance.cls` -- `Overdue`, `NOISSUETEXT`, `GONETEXT`; `Commit` stamps `RaisedAt`; `Raise` logs and keeps going; `MarkOpen` marks only the scenes it found and opens only when none is `raising`; `Settle(readyToo)` with its `raising` and `ready` branches; `MarkScene(sceneId, run, status, message, from = "raised", code = "")` writes its row only when it changed the scene; `Advance` calls `Settle(1)`; class and method docs -- R1, R3, AD-16, AD-2.
- `src/OcuRush/Store/Scene.cls` -- `ApplyErrors` and the docs -- the attempt count, cleared with the store.
- `src/OcuRush/Engine/Choice.cls` -- `APPLYATTEMPTS` = 2, `NOTCARRIEDTEXT`, the private counting step called by `Apply` on an error; `MarkApplied` takes an optional message; docs -- R3, AD-3.
- `src/OcuRush/Production/SceneProcess.cls`, `src/OcuRush/Engine/Turn.cls`, `src/OcuRush/Engine/Log.cls` -- docs only.
- `docs/api.md` -- these rows:
  - the advance answers `200` while a scene is still being raised;
  - an advance fails a `ready` scene whose issue the product no longer holds;
  - a second choice that cannot be carried out fails the scene;
  - `GET /state` also fails a scene the product did not raise within 10 seconds;
  - l.82 is corrected.
- Shared surfaces: search `src/OcuRush/Test` for `holds 0 issues`, `holds 2 issues`, `Settle(`, `MarkOpen`, `MarkScene`, `OpenDay`, `"raising|raising"`, `day-in-play` and for exact call-log counts after an advance (`CallsTo`, `CallRows`, `LastCalls`), and update each test that pins the old shape. Also find each test that makes `Apply` error twice on one scene with the decision's letter (there is no known one; `ChoiceApplied` l.~192 uses one `ChoiceStepDouble` error, then applies).
- Tests (the declared count is computed by `ci/unit-test.sh` from the files; 393 + 6 = 399):
  - `src/OcuRush/Test/Advance.cls`:
    - rewrite `TestNoIssueForOneSceneIsAnError` as `TestASceneWithNoIssueFailsAfterTheSceneTimeAndTheDayGoesOn`. `CommittedDayOne`, then delete the event row. `Raise` is OK; the scene is `raising` with no issue and the game is `raising`. `Settle` changes nothing. After `ShiftRaisedAt(-11)`, `Settle` makes the scene `failed` with `NOISSUETEXT`, opens the game and writes one `scene-not-raised` row with run, day 1 and the scene. `Advance` then reaches day 2.
    - rewrite `TestTwoIssuesForOneSceneAreAnError` as `TestTwoIssuesForOneSceneLeaveItRaisingUntilTheSceneTime`: the same, with `WriteSecondIssue`; neither issue is taken.
    - new `TestAProductErrorInPhaseTwoIsLoggedAndNotReturned`: after `CommittedDayOne`, the scene's `Kind` is set by SQL to `test-kind` (a kind no KPI will ever name). `Raise` is OK; one `raise-error` row names the kind; the scene stays `raising`.
    - new `TestAnAdvanceReadsNoIssueOfAChoiceInFlightAndFailsOneWhoseIssueIsGone`. Day 1 is advanced with the engine's class and settled until `ready`; `InsertDecision(…, sent 1)`; the issue is deleted. `Advance` is refused `day-in-play`, the scene stays `ready`, and `CallsTo("…issues")` for the scene is 0 since the mark. Then `MarkProduct` → `actionError` and `AgeDecision`, and `Advance` reaches day 2 with the scene `failed`, `GONETEXT`, and one `scene-issue-gone` row. The decision is then deleted (`DeleteDecisions`).
    - `TestAnIssueNotAtWorkflowAfterTenSecondsFailsItsScene` also asserts its `scene-not-taken-up` row.
    - the class doc is updated.
  - `src/OcuRush/Test/ChoiceApplied.cls` new `TestAnApplyThatErrorsOnEveryAttemptFailsTheScene`:
    - setup: `ReadyScene`; `InsertDecision(A, markdown, sent 1)`; the ledger line `<scene>-L1` written.
    - two `Apply(…, "C")`: each errors; `ApplyErrors` stays 0 and the scene stays `ready`.
    - `Apply(…, run − 1, "A")` and `Apply` while `resetting`: not counted.
    - `Apply(…, "A")`: error; `ApplyErrors` 1, the scene `ready`, the decision `pending`, no `scene-not-carried-out` row.
    - `Apply(…, "A")` again: error; the scene `failed` with `NOTCARRIEDTEXT` and the decision `failed`; one `scene-not-carried-out` row; the lot and the ledger (the test's line alone) unchanged; no world lock held.
  - **New** `src/OcuRush/Test/SceneFinal.cls` (extends `Test.ApiCase`; real unauthenticated HTTP). Its `OnAfterOneTest` re-ensures every `KpiDefinitions` definition before `##super`, and each test asserts the restore answered `updated` or `unchanged`. The tests:
    - `TestADayWhoseIssueTheProductNeverRaisesGoesOn` (matrix "Never raised"; the KPI's `kpiConditions` set to `["[Kind].[H1].[Kind].&[none]"]` through `EnsureKpiDefinition`; poll `GET /state` every 0.5 s for at most 15 s; restore the KPI before the second advance);
    - `TestAnAdvanceFailsAReadySceneWhoseIssueIsGone` (matrix "Issue gone"; also `AssertFits` on the state);
    - `TestASceneWhoseChoiceCannotBeCarriedOutTwiceGoesOn` (matrix "Apply errors twice"):
      - stage: the ledger line `<scene>-L1`.
      - first choice, then `GET /state` until the decision reads `failed` (at most 17 s), with one `error` row from `Choice:Apply`.
      - second choice (`202`), then wait until the scene reads `failed` (at most 10 s): the scene's `message` is `NOTCARRIEDTEXT` and its decision `failed`.
      - `POST /day/advance` answers `200`, day 2.
    - Each test checks its rows with `LogRows` and `AssertLogHoldsNoPassword`.

**Acceptance Criteria:**
- AC 1 (R1, AD-16, AD-2; real HTTP): Given a day whose scene's issue the product never raises, when the player advances, reads the state and advances again over real HTTP, then the first advance answers `200` and no route answers `500`. The scene is `raising` (phase `dayStart`, and an advance is refused `day-in-play`) until 10 s after phase 1, then `failed` with its plain message (phase `outcome`) with one `scene-not-raised` log row, and the next advance answers `200` at day 2. (`SceneFinal:TestADayWhoseIssueTheProductNeverRaisesGoesOn`; `Advance:TestASceneWithNoIssue…`, `:TestTwoIssues…`, `:TestAProductError…`)
- AC 2 (R3, AD-16, AD-3; real HTTP): Given a `ready` scene with no choice in flight whose issue the product no longer holds, when the player advances, then it answers `200` at day 2, and the scene is `failed` with its message and one `scene-issue-gone` row. Given the same scene with a choice still `awaiting`, the advance reads no issue of it and answers `409 day-in-play`. (`SceneFinal:TestAnAdvanceFailsAReadySceneWhoseIssueIsGone`; `Advance:TestAnAdvanceReadsNoIssueOfAChoiceInFlight…`)
- AC 3 (R3, AD-3; real HTTP): Given a scene whose `Apply` errors on every attempt, when the player chooses and then chooses again after the first decision reads `failed`, then after the second error the scene and its decision are `failed` with the plain message and one `scene-not-carried-out` row, and the next advance answers `200` at day 2. A completion with another letter, of another run or during a reset is not counted. (`SceneFinal:TestASceneWhoseChoiceCannotBeCarriedOutTwiceGoesOn`; `ChoiceApplied:TestAnApplyThatErrorsOnEveryAttemptFailsTheScene`)
- AC 4 (AD-1, AD-19, AD-7, AD-17): Given the story's tree on fresh `ocr-3-0b-*` stacks, when the unit gate, `Test.Boundary`, `Test.Clock` and `bash ci/content-gate.sh <stack> fixture-3day` run, then all pass and the fixture still plays inside its timing limits.

### Review Findings

Code review 2026-12-05 (follow-up review of the implement and QA passes; Tier 1, full mode, baseline `a72a730`, the diff including QA's uncommitted tests). Four layers, each a subagent: Blind Hunter (BH), Edge Case Hunter (EC), Verification Gap (VG), Acceptance Auditor (AA). 37 raw findings became 29 entries: 1 high, 6 medium and 11 low patched in this pass; 9 low and 2 false rejected. Fields: severity | fix-risk | footprint | spec-status.

- [x] [Review][Patch] The advance read the product's issue list while the decision's `productStatus` was still `awaiting`, once the decision had aged or was stored `failed` [src/OcuRush/Engine/Advance.cls:InFlight]. high | low | in-story | clear. (AA, EC)
  - It breached AD-3 as written: "No other code reads that issue from the product until `productStatus` is final". AD-3's one exception is the scene process's list lookup on a re-choice. It also broke this spec's Always rule ("whose decision's `ProductStatus` is not `awaiting`") and AC 2.
  - The fix complies: a choice is in flight while its decision's `ProductStatus` is `awaiting`, whatever its own status.
  - No scene is left stuck. `OcuRush Choice` records a final product status within `CONFIRMSECONDS` (20 s) of the completion's return; a gone issue ends in `actionError`. `Accept` already reads no issue for a re-choice.
  - `TestAnAdvanceFailsAReadySceneWhoseChoiceHasExpiredAndWhoseIssueIsGone` is replaced by `TestAnAdvanceReadsNoIssueOfAnExpiredChoiceUntilTheProductHasAnswered`. Both in-flight tests share `AssertInFlight`. Design Notes 11 is corrected.
- [x] [Review][Patch] The decision paragraph of `docs/api.md` still said that the day cannot advance until a new choice is `applied`, which the gone-issue path contradicts [docs/api.md:82]. medium | low | in-story | clear. (BH, AA)
  - It now ends "unless the product no longer holds the scene's issue (see `POST /day/advance`)".
  - This completes U-44's line-82 correction. The new public words are reported to the lead for veto.
- [x] [Review][Patch] `SceneFinal:TestANewGameWhileASceneIsRaising…` asserted "the old scene did not fail after the new game", which could not fail [src/OcuRush/Test/SceneFinal.cls]. medium | low | in-story | clear. (BH, VG)
  - The check ran 3–6 s after phase 1, and a new run scopes every settle, so no single mutation could make it red.
  - It is removed, with its doc claim.
- [x] [Review][Patch] Near-copies of sibling helpers (Rule 2) [src/OcuRush/Test/SceneFinal.cls, ChoiceApplied.cls, Advance.cls]. medium | low | in-story (`GameCase.cls` extended) | clear. (BH)
  - `MatchNoEvent`'s body was copied inline, and two poll loops copied `WaitForStatus`.
  - `SceneFinal.RowsOf` and `ChoiceApplied.CodeCount` each re-filtered `GameCase.LogRows` by code.
  - `Test.Advance.CallsFor` copied `CallsTo`.
  - The copies now call `MatchNoEvent`, `WaitForStatus`, `LogRows(source, code)` and `CallsTo(prefix, uid)`.
- [x] [Review][Patch] `MarkOpen`'s partial path, a day with one scene found and one not, had no test [src/OcuRush/Test/Advance.cls]. medium | low | in-story | clear. (BH)
  - With the mutation "all or nothing", every existing test stayed green; on a day of several scenes, a found scene would have failed as `scene-not-raised`.
  - New test: `TestPhaseTwoGivesTheScenesItFoundTheirIssueAndOpensTheDayOnlyWhenNoneIsLeftRaising`.
- [x] [Review][Patch] `SceneFinal` assumed that the product's expiry KPI was at its default [src/OcuRush/Test/SceneFinal.cls]. medium | low | in-story | clear. (VG)
  - A run stopped before `OnAfterOneTest` left the KPI matching no event for every later test (Rule 19, hermeticity).
  - `OnBeforeOneTest` now puts the definitions back too.
- [x] [Review][Patch] The advance's own settle of an overdue `raising` scene, with nothing settled before it, had no test [src/OcuRush/Test/Advance.cls:AssertFailsAfterTheSceneTime]. medium | low | in-story | clear. (VG)
  - With the mutation "`raising` branch only when `readyToo` is 0", every existing test stayed green.
  - `AssertFailsAfterTheSceneTime` gains `byAdvance`, which the two-issue test uses.
- [x] [Review][Patch] `docs/api.md` used "in flight" without defining it [docs/api.md:12]. Added: "that is, its `productStatus` is still `awaiting`" (reported for veto with the row above). low | low | in-story | clear. (AA, BH)
- [x] [Review][Patch] `Settle` took the world lock and a transaction (`MarkOpen`) on every state read while a scene was still within its scene time [src/OcuRush/Engine/Advance.cls:Settle]. It now calls `MarkOpen` only once no scene is left `raising`. low | low | in-story | clear. (BH, EC)
- [x] [Review][Patch] The `Store/Scene.cls` doc named the count `ApplyErrors` as the limit; it now names `APPLYATTEMPTS` [src/OcuRush/Store/Scene.cls:6]. low | low | in-story | clear. (BH, AA)
- [x] [Review][Patch] The `Engine/Log.cls` doc was only half updated, and the empty subject of the cube-sync `raise-error` row was not written down [src/OcuRush/Engine/Log.cls:1-7, Advance.cls `Raise` doc]. low | low | in-story | clear. (BH, AA)
- [x] [Review][Patch] The `Test/Advance.cls` doc claimed a log row for the gone, closed and restarted settles that no test checked. The three tests now call `AssertSettleRow`. low | low | in-story | clear. (BH)
- [x] [Review][Patch] `MarkScene`'s rule "a row only when it changed the scene" had no test. An assertion is added to `TestASceneChangedAfterItWasReadIsNotMarkedFailed`. low | low | in-story | clear. (BH, VG)
- [x] [Review][Patch] "No issue of the scene was read" had no positive control. `AssertGoneSceneFails` now asserts that the advance read the issue. low | low | in-story | clear. (BH)
- [x] [Review][Patch] The `SceneFinal` class doc described three of its eight tests. low | low | in-story | clear. (BH)
- [x] [Review][Patch] `GoneSceneWithDecision` asserted inside its poll loop, so its assertion count varied. low | low | in-story | clear. (BH)
- [x] [Review][Patch] The assertions after refused `Apply` calls read as guards of `CountError` and are relabeled. low | low | in-story | clear. (VG)
- [x] [Review][Patch] AC 4 had no `mutation:` line; it is recorded under Verification. low | low | in-story | clear. (VG)

**Rejected** (verdict, then disposition):
- low | `wontfix-theoretical`: an expired choice, or one whose completion never arrives, is not counted toward `APPLYATTEMPTS`, so the scene can be chosen again without end (BH, EC, AA). This would be real only if every completion of one scene arrived 15 s or more after its click while the production still completed other scenes. A stalled production fails every choice alike, and `POST /game` ends the day. Counting expirations would also change the ruled count (Decided in-stage 6, U-44).
- low | `by-design`: `NOISSUETEXT` and `scene-not-raised` are used for every overdue `raising` scene, including two issues and an analysis that could not be started (BH, EC). Decided in-stage 2 and the ruled text (U-44); the `raise-error` row carries the cause.
- low | `wontfix-accepted`, reopen_if a third test class calls a helper of `OcuRush.Test.ChoiceApplied`: `SceneFinal` uses `ChoiceApplied.Text` and `#MARKDOWN` (BH). This is reuse, not a copy, and no harm was named.
- low | `by-design`: `CountError` takes the world lock in the scene process, while AD-2 says "never takes the engine lock except to apply effects" (AA). It is the failure outcome of the apply step, as the spec's Always rule "Apply on every attempt" places it. `Carry`'s `expired` branch already writes `failed` under the lock, and AD-3 makes the scene process the only writer of `failed`.
- low | `by-design`: after a passing phase-2 error, a scene that only `GET /state` reads fails after 10 s (EC). This is Decided in-stage 3 (the state's settle makes no product call); the next advance reruns phase 2.
- false: a `raising` scene with an empty `RaisedAt` fails at once (EC). `Commit` stamps every scene, reset clears the table, and the game starts clean for every player.
- false: an issue with an empty uid would be taken (EC). The line is unchanged, moved from `Raise`, and the product gives every issue a uid.
- low | `wontfix-theoretical`: `AssertFailsAfterTheSceneTime` would flake if phase 2 took 10 s (EC). Measured: `kpiissues` takes 7–187 ms.
- low | `wontfix-theoretical`: `SceneFinal`'s 409 would flake if one state read and one POST took 10 s (EC).
- low | `wontfix-accepted`, reopen_if a gate report shows `<INVALID OREF>` from `SceneFinal` in place of the failed assertion: a failed wait can raise `<INVALID OREF>` instead of an assertion (EC). The test is red either way. The two waits that read the scene now guard it.
- low | `wontfix-accepted`, reopen_if `ChoiceApplied:TestAnApplyThatErrorsOnEveryAttemptFailsTheScene` meets an `expired` refusal on a letter-A completion: the test's letter-A completions must come within 15 s of phase 2 (VG). Making the decision fresh would need a clock read, which `Test.Clock` (AD-19) forbids in tests. A slow stack fails red, never a false pass. The in-flight test no longer depends on age.

## Spec Change Log

## Review Triage Log

### 2026-12-05 — Review pass
- verdicts: 36 findings — high 0, medium 8, low 26, false 2, maybe-false 0
- findings:
  - `[low]` `[reject]` BH: a transient phase 2 error fails a scene unless the player posts an advance (Settle makes no product call) — spec-bound: the ruled design has Settle fail an overdue scene with no product call, and each advance reruns phase 2.
  - `[medium]` `[patch]` BH: the second-choice wait in SceneFinal is 10 s against a workflow that takes 5 s and sometimes 10 — wait raised to 15 s.
  - `[low]` `[patch]` BH: assertions inside the poll loop make the assertion count vary — one flag asserted after the loop.
  - `[low]` `[patch]` BH: nothing shows that GET /state leaves a gone-issue ready scene alone — SceneFinal reads the state before the advance and asserts `ready`.
  - `[low]` `[reject]` BH: untested paths (mixed day, clock restart for a raising scene, CountError rollback, KPI-raise skip) — the restart is now pinned by the Overdue test; the others repeat the log-and-continue shape of the tested branches; reopen_if a mixed-day defect is seen.
  - `[low]` `[reject]` BH: "10 seconds" is hard-coded in the failure texts — the texts are ruled (U-44) and FAILEDTEXT already did so.
  - `[low]` `[reject]` BH: InFlight reads the counter through Advance, Choice through its COUNTER parameter — every COUNTER defaults to Advance and no test overrides it; no caller diverges.
  - `[low]` `[reject]` BH: a failed scene leaves its product issue open — spec-bound ("No report of an action status for a failed scene", reset clears it).
  - `[low]` `[reject]` BH: docs/api.md gives no list of the three messages — the rows are the ruled text; adding more is a veto-window item.
  - `[low]` `[reject]` BH: the new log codes are not listed in Log.cls — each is documented where it is written; no reader is harmed.
  - `[low]` `[reject]` EC: ReadIssue throws on a product read error for a ready scene in an advance — the advance returns the error and the next advance retries; the raised branch behaves the same.
  - `[low]` `[reject]` EC: one ReadIssue error skips the later ready scenes — the same transient error, retried by the next advance.
  - `[low]` `[reject]` EC: an exception (not a status) inside Find propagates — only a defect throws; Raise then returns it as before.
  - `[low]` `[reject]` EC: Raise's lock or store error stops the advance before Settle(1) — spec-bound ("Errors of the lock and the store are still returned"); GET /state still settles.
  - `[false]` `[reject]` EC: a raising scene with empty RaisedAt is overdue at once — Commit stamps RaisedAt on every scene it writes and reset clears the table, so no such row exists.
  - `[low]` `[reject]` EC: a choice recorded between the in-flight read and MarkScene is dropped — the issue is already gone, so the choice could not be carried out either way, and its decision expires.
  - `[medium]` `[defer]` EC: a late completion with the same letter counts against a new decision — pre-existing stale-completion gap, 3.0c R2; recorded in `deferred:`.
  - `[low]` `[reject]` EC: two passing errors fail a scene for good — decided in Design Notes (decided in-stage 6); APPLYATTEMPTS is a parameter.
  - `[low]` `[reject]` EC: a MarkApplied mismatch rolls the count back — the error is returned and logged and the next completion retries.
  - `[low]` `[patch]` EC: SceneFinal's poll can read an empty scenes array — guarded in the loop.
  - `[low]` `[reject]` EC claim: "Phase 2 never throws" — the doc says what it returns; an exception is a defect, not a handled case.
  - `[low]` `[reject]` EC claim: ApplyErrors is one counter per scene — as ruled (U-44).
  - `[medium]` `[patch]` VG: no test reaches CountError's reset and stale-run guard (Apply refuses before an error) — new double `ChoiceWorkDouble` makes Apply error during a reset and for run - 1; the test asserts nothing is counted.
  - `[medium]` `[patch]` VG: the in-flight test changes both clauses at once and never covers an aged `awaiting` decision — split: `actionError` alone in one test, an aged decision alone in `TestAnAdvanceFailsAReadySceneWhoseChoiceHasExpiredAndWhoseIssueIsGone`.
  - `[medium]` `[patch]` VG: the log-and-continue branches of Find for the analysis, list, cube and KPI errors are untested — `AdvanceRaiseDouble` and `TestAnAnalysisThatCannotBeStartedIsLoggedAndTheSceneStaysRaising` cover the analysis branch; the other three repeat its shape and are closed `wontfix-accepted`, reopen_if one of them throws.
  - `[low]` `[patch]` VG: the lower bound of the scene time is not pinned — `TestTheSceneTimeIsOverAfterTenSecondsOrWhenTheCounterRestarted` pins 9.9 s, 10 s, 0 s and a restart.
  - `[low]` `[reject]` VG: the first EnsureKpiDefinition expects `updated`, which relies on the earlier restore — the product holds the default definition on every stack and OnAfterOneTest restores it.
  - `[low]` `[reject]` VG: the 3 s wait for `ready` is timing-sensitive — the same loop the class's existing ready tests use.
  - `[low]` `[reject]` VG: MarkScene's `from` guard has no test of a row changed since the read — the guard is the unlocked-read pattern of the existing `raised` guard; reopen_if a scene is failed from the wrong status.
  - `[medium]` `[patch]` IA: the reset and old-run row is not exercised through CountError — same as the VG reset finding.
  - `[low]` `[reject]` IA: the no-KPI test does not follow the scene to `failed` — the same settle path is pinned by the no-issue and two-issue tests.
  - `[medium]` `[patch]` IA: the other phase-2 causes have no test — same as the VG branch finding.
  - `[medium]` `[patch]` IA: the aged-but-awaiting reading is untested — same as the VG in-flight finding.
  - `[low]` `[reject]` IA: no assertion that a never-raised day writes no extra raise-error row, and reruns add rows — the matrix pins the `scene-not-raised` row; a rerun row per advance is the spec's "each product or definition error writes one row".
  - `[low]` `[reject]` IA: no mixed-day test — same as the BH untested-path row.
  - `[false]` `[reject]` IA: docs do not say a never-raised scene fails with its own message — the `GET /state` row of docs/api.md says it.

## Design Notes

**Governing ADs (Rule 6):**
- AD-16: the 10 s rule and "does not block the day"; the day gate counts scenes that are not `failed`.
- AD-3: only the scene process sets a decision `failed`. The advance writes scene status only, and reads a scene's issue only when no decision of it is `awaiting`.
- AD-2: phase 2 is still idempotent and still opens the day when it finds every issue; AD-16's rule opens it when it does not.
- AD-5: the run checks and "logged".
- AD-1 as written: no new gateway method or letter.
- AD-17: the normal path is unchanged; the new list reads run only on an advance with `ready` scenes.
- AD-19: the elapsed counter only.
- AD-9: `docs/api.md` is changed, the shape is not.
- AD-7: the content gate still faults on a `failed` scene.
- Conventions: Concurrency (no REST under the lock), Output (the log), Product defects (below).

No AC contradicts an AD. No NFR is unmeasurable (Rule 5).

**Measured while planning** (throwaway `ocr-3-0b-measure`, IRIS 2026.1 Build 234U ARM64, 2026-12-05, started and removed by this stage; only counts and times were printed):
- (a) Raise. `kpiissues` answered in 7, 54 and 187 ms, and the issue was held at the first list read after it in 3 of 3 games. So a scene with no issue right after its phase 2 was not raised by that call.
- (b) No issue on its own. Without `kpiissues` and without our cube sync, the product raised nothing in 140 s (275 reads, two minute-task runs).
- (c) A late issue. After our cube sync with no `kpiissues`, the product's minute task raised the issue 17.5 s later, at the minute boundary. A late issue can therefore come after AD-16's 10 s. It then meets a `failed` scene, which is 3.0c's R7 (inference: up to about 60 s).
- (d) A silent non-raise. A KPI condition that matches no event gave `kpiissues` OK with `newIssue` 0 and no issue held. Today's advance then fails with "holds 0 issues" and leaves the game `raising` (R1 reproduced). `EnsureKpiDefinition` of the list's definition answered `updated`, then `unchanged`, and the next advance was OK in 251 ms.
- (e) A deletion. `DELETE issues/<uid>` answered in 5 to 18 ms, and the first list read after it held no row (3 of 3).
- (f) A closed issue stayed in the list for 75 s, across a minute-task run.
- Hence: one empty list read means the issue is gone, with no grace period needed; an issue leaves the list only when it is deleted; and 10 s is far above the product's own raise time.

**For the lead's ruling (veto window; planned fully, built as written unless vetoed):**
1. *Stored-data format:* a new column `ApplyErrors` (Integer, initial 0) on `OcuRush_Store.Scene`, cleared with the store by reset. The rejected alternative was counting `Choice:Apply` rows of the engine log, which 3.0's Design Notes suggested. `Reset.Reset` keeps the run (GameCase resets between tests), so scene ids recur while the log survives every reset, and the count would carry over.
2. *Public-facing text:* the three scene messages above, and the `docs/api.md` changes (Tasks).

**Decided in-stage:**
1. The scene time is AD-16's 10 s, counted from phase 1's write of the scene (measured (a)-(c)).
2. 0 issues, 2 or more issues and every product error of phase 2 are handled alike: the scene stays `raising` until the scene time, and the error is logged, not returned.
3. The state's settle fails an overdue `raising` scene and opens the day with no product call. The page then sees the failure without a mutating call, and a later advance never has to finish one day and play the next in one call (R11's shape).
4. The gone-issue check runs only on an advance, so a state poll makes no REST call and adds no rows to `real.calls`. It skips a scene whose decision is `awaiting` (AD-3). An `actionError` status is final (`ChoiceOperation.ProductStatusOf`).
5. `Accept` is unchanged: the advance fails such a scene (smaller).
6. "Every attempt" means `APPLYATTEMPTS` = 2 completions of the scene's own decision. A first error may be passing (a lot changed under the lock, or a read failed), and AD-3's re-choice already offers the second attempt with fresh facts (measured, Story 2.6d: carried out 0.30 s after a re-choice). Two is the fewest attempts that make "every". It is a parameter.
7. The decision is failed with the scene, by the scene process.
8. No action status is reported for a failed scene.
9. Every move to `failed`, including the existing 10 s rule, writes one `failure` row. The codes are `scene-not-raised`, `scene-not-taken-up`, `scene-issue-gone`, `scene-not-carried-out` and `raise-error`.
11. A choice is in flight (AD-3) while its decision's `ProductStatus` is `awaiting`, whatever the decision's own status (the Always rule above). The implement stage had added an age clause, under which a decision aged to `failed` was no choice in flight. Code review found that this breached AD-3 (high) and removed it. No scene stays stuck: `OcuRush Choice` records a final product status within its `CONFIRMSECONDS` of the completion's return (a gone issue ends in `actionError`), and the advance then reads the issue.
10. The tree held the lead's own uncommitted writes when planning began (`cycle-log-epic-3.md`, `deferred-work.md`, `epics.md`, made after this spawn); this stage left them untouched.

**Integration (Rules 1-2):** no service or module is introduced. **Consumes:** `OcuRush.Engine.Log` (3.0: `Failure`, `Flush`, `GameCase.LogRows`), `Test.ApiCase`. **Consumed-by:**
- 3.0c: R7's skip covers the `failed` scenes this story makes. R2's refusal leaves this story's letter check in place.
- 3.1c, 3.2b, 3.3b: the `Facts` errors of a new kind end in a `failed` scene, not a blocked day.
- Epic 4: the page renders `failed` and `message`.
- 8.2: the log's kept days cover the new rows.

**Extend, don't copy (Rule 2):** `Overdue` is the one time rule for both waits; `MarkScene` gains `from` and `code`; `MarkOpen` is reused by `Settle`; `ReadIssue` is reused for ready scenes; `MarkApplied` gains a message; the counting step follows `Carry`'s lock and transaction shape and reuses `Refusal`'s checks. `SceneFinal` extends `ApiCase`, and the in-process tests extend `Test.Advance` and `Test.ChoiceApplied`.

**Ledger (Rule 17):** no entry is owned by this key.

**Lead rulings (2026-12-05, unattended, veto window — inbox U-44):** accepted as planned: the `ApplyErrors` column on `OcuRush_Store.Scene` and the three scene messages with the `docs/api.md` edits (including line 82's correction).

## Verification

Run these from `/Users/jbrandt/git/contests/contest-50/OcuRush`:
- Each command runs in the foreground with `timeout: 600000`, one test class or batch per call, and each is sized for under 150 s; a batch past it is split.
- State-changing work runs only on `ocr-3-0b-*` stacks, at most two at once. The dev slot `c50-rush-a` is read-only.
- Never print a credential, an engine-log row's text, or a query result that could hold the service password; print counts, booleans or `Gateway.SecretIn` results.

**Commands:**
- (once per source change) `OCURUSH_WEB_PORT= OCURUSH_PROFILE=test docker compose -f docker-compose.yml -p ocr-3-0b-dev build` -- expected: built. If the harness moves the build to the background, do not start a second one; check with short foreground `docker image ls` calls, never `Monitor`.
- (loop) `bash ci/stack.sh up 3-0b dev` -- expected: `project=ocr-3-0b-dev`.
- (loop) After each class change: `docker compose -f docker-compose.yml -p ocr-3-0b-dev cp <file> iris:/opt/ocurush/<same path>`, then `Do $SYSTEM.OBJ.Load("<path>","ck")` in `iris session IRIS -U SC`. After `Store/Scene.cls` compiles, export its storage back to the repo file (`$SYSTEM.OBJ.ExportUDL`, then `docker compose cp` out). -- expected: compiled, no error; `git diff` of `Scene.cls` shows the compiler's storage line only.
- (loop) One class per call, for each of `Advance`, `ChoiceApplied`, `SceneFinal`, `SceneResponse`, `Choice`, `Routes`, `State`, `Scene`, `Boundary`, `Clock`, `PlayThrough`:
  ```
  printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:OcuRush.Test.<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-3-0b-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'
  ```
  -- expected: each method `passed`.
- (once) The unit gate on a fresh `ocr-3-0b-f1`, one call per batch: `OCR_UNIT_STACK=ocr-3-0b-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh`. Use the batches of 3.0's final run (2.7's B1-B12, B3a split in two, `EngineLog` in B5), with `SceneFinal` as its own batch. Then `bash ci/stack.sh down ocr-3-0b-f1`. -- expected: every batch passes, 399 declared.
- (once) The content gate on a fresh `ocr-3-0b-cg`: `OCR_CONTENT_GATE_TIMEOUT=140 bash ci/content-gate.sh ocr-3-0b-cg fixture-3day`, then `bash ci/gate.sh content`, then `bash ci/stack.sh down ocr-3-0b-cg`. -- expected: exit 0 and `PASS fixture-3day`; then `PASS content`. If `playthrough.json` changed in its timing maxima only, restore it byte for byte with `git checkout --`.
- (once) Hermeticity on `ocr-3-0b-f1` before it is removed: `SceneFinal` and `Advance`'s four new or rewritten tests in reverse method order, from a scratchpad copy with renamed methods; then load the repo file again. -- expected: all pass; `Unclean()` "".
- (once) Mutations (Rule 19), each from a scratchpad copy on `ocr-3-0b-dev`: observe red, load the repo file again, and check `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>` here. At least:
  - AC 1: `Raise` throws again on a count other than 1 → `SceneFinal:TestADayWhoseIssue…` red (`500`).
  - AC 1: `Settle`'s `raising` branch removed → `SceneFinal:TestADayWhoseIssue…` red (the scene stays `raising`).
  - AC 1: `MarkOpen` opens with a scene still `raising` → `Advance:TestASceneWithNoIssue…` red.
  - AC 2: `Advance` calls `Settle()` without `readyToo` → `SceneFinal:TestAnAdvanceFails…` red.
  - AC 2: the `awaiting` skip removed → `Advance:TestAnAdvanceReadsNoIssueOfAChoiceInFlight…` red.
  - AC 3: `APPLYATTEMPTS` 99 → `SceneFinal:TestASceneWhoseChoice…` and `ChoiceApplied:TestAnApplyThatErrors…` red.
  - AC 3: the letter check removed → `ChoiceApplied:TestAnApplyThatErrors…` red (counted on `C`).
  - Any: `MarkScene` writes no row → the `LogRows` assertions red.
- (once) `bash tests/ci/repo.test.sh` -- expected: exit 0 (docs changed).

**Mutations (Rule 19), each applied from a scratchpad copy on `ocr-3-0b-dev`, red observed, the repo file loaded again, `git status --short` and `git diff --stat` unchanged:**
- mutation: `Find` throws on a count other than 1 -> `SceneFinal:TestADayWhoseIssueTheProductNeverRaisesGoesOn` red
- mutation: `Settle`'s `raising` branch skipped (`If 0`) -> `SceneFinal:TestADayWhoseIssueTheProductNeverRaisesGoesOn` red
- mutation: `MarkOpen` opens with a scene still `raising` -> `Advance:TestASceneWithNoIssue...`, `:TestTwoIssues...`, `:TestAProductErrorInPhaseTwo...` red
- mutation: `Advance` calls `Settle()` without `readyToo` -> `SceneFinal:TestAnAdvanceFailsAReadySceneWhoseIssueIsGone` red
- mutation (code review): the in-flight skip removed (`InFlight` returns 0) -> `Advance:TestAnAdvanceReadsNoIssueOfAChoiceInFlight...` and `Advance:TestAnAdvanceReadsNoIssueOfAnExpiredChoiceUntilTheProductHasAnswered` red
- mutation (code review): `InFlight` with the implement stage's age clause back (an aged decision is no choice in flight) -> `Advance:TestAnAdvanceReadsNoIssueOfAnExpiredChoiceUntilTheProductHasAnswered` red
- mutation (code review): `InFlight` counts only a `pending` decision (a stored `failed` one still `awaiting` is no choice in flight) -> `Advance:TestAnAdvanceReadsNoIssueOfAnExpiredChoiceUntilTheProductHasAnswered` red
- mutation: `SCENESECONDS` 3 -> `Advance:TestTheSceneTimeIsOverAfterTenSecondsOrWhenTheCounterRestarted` red
- mutation: `MarkScene` writes no row -> `Advance` (5 tests with `LogRows` assertions) red
- mutation: the analysis-start error thrown in `Find` -> `Advance:TestAnAnalysisThatCannotBeStartedIsLoggedAndTheSceneStaysRaising` red
- mutation: `APPLYATTEMPTS` 99 -> `SceneFinal:TestASceneWhoseChoiceCannotBeCarriedOutTwiceGoesOn` and `ChoiceApplied:TestAnApplyThatErrorsOnEveryAttemptFailsTheScene` red
- mutation: the decision's letter dropped from `CountError`'s query -> `ChoiceApplied:TestAnApplyThatErrorsOnEveryAttemptFailsTheScene` red
- mutation: `Stale` dropped from `CountError` -> `ChoiceApplied:TestAnApplyThatErrorsOnEveryAttemptFailsTheScene` red
- mutation (code review): `MarkOpen` marks no scene unless it found every one -> `Advance:TestPhaseTwoGivesTheScenesItFoundTheirIssueAndOpensTheDayOnlyWhenNoneIsLeftRaising` red (`Advance:TestASceneWithNoIssue...` stays green)
- mutation (code review): `Settle`'s `raising` branch only when `readyToo` is 0 -> `Advance:TestTwoIssuesForOneSceneLeaveItRaisingUntilTheSceneTime` red (the advance alone settles; `Advance:TestASceneWithNoIssue...` stays green)
- mutation (code review): `MarkScene` writes its row also when it changed nothing -> `Advance:TestASceneChangedAfterItWasReadIsNotMarkedFailed` red
- mutation (code review, AC 4): a `$Horolog` read added to `Advance.Overdue` -> `Clock:TestNoClassReadsTheClockOutsideTheAllowedUses` red (it names `OcuRush.Engine.Advance:Overdue` alone)
- mutation (code review, re-run on the changed tests): `Settle`'s `raising` branch skipped -> `SceneFinal:TestADayWhoseIssueTheProductNeverRaisesGoesOn` red; `APPLYATTEMPTS` 99 -> `SceneFinal:TestASceneWhoseChoiceCannotBeCarriedOutTwiceGoesOn` and `ChoiceApplied:TestAnApplyThatErrorsOnEveryAttemptFailsTheScene` red
- Code review's mutations were each loaded from a scratchpad copy on throwaway `ocr-3-0b-dev`; after each run the repo file was loaded again and found equal to the container's copy, and `git status --short` did not change.

**Code review gate (2026-12-05, fresh stacks built from the final tree, then removed):**
- Unit gate on `ocr-3-0b-f1`, one call per batch, in 16 batches: 2.7's B1–B12, with B3a split into `Generator Installer Issues Kit ProductMemberMap` and `Production Reset ResetRegistry SeasonActivation ServiceUser`; `EngineLog` in B5; `PlayThroughFault` with `PlayThrough`; `ChoiceConfirmed` and `ChoiceRepaired` each alone; `SceneFinal` alone. Result: 409 passed, 0 failed, 409 declared (402 + QA's 6 + review's 1). `Boundary` and `Clock` are in B1 and green.
- Content gate on `ocr-3-0b-cg`: `OCR_CONTENT_GATE_TIMEOUT=140 bash ci/content-gate.sh ocr-3-0b-cg fixture-3day` exited 0 with no fault, and the report hash equals the host's. `playthrough.json` changed in 3 timing maxima only and was restored byte for byte (sha1 `1c4247266153b5d00f99577a95705ca7cb775cef`). `bash ci/gate.sh content` gave `PASS content`.
- `bash tests/ci/repo.test.sh`: 46 passed. No `ocr-3-0b-*` container, volume, network or image remains.

**QA stage (2026-12-05), throwaway `ocr-3-0b-qa`, removed; no new test file (the six tests are added to existing files, marked (QA)):**
- (QA) `src/OcuRush/Test/SceneFinal.cls`: `TestANewGameWhileASceneIsRaisingLeavesTheStartingFingerprint`, `TestANewGameAfterASceneWasNotRaisedLeavesTheStartingFingerprint`, `TestANewGameAfterASceneIssueWasGoneLeavesTheStartingFingerprint`, `TestANewGameAfterAChoiceCouldNotBeCarriedOutTwiceLeavesTheStartingFingerprint`, `TestASceneWhoseIssueIsNotTakenUpGoesOn` (real HTTP; the helpers `MatchNoEvent`, `WaitForStatus`, `AssertNewGameIsClean`).
- (QA) `src/OcuRush/Test/Advance.cls`: `TestAResetClearsTheApplyErrorsOfASceneIdThatComesAgain`.
- mutation: `Reset.ClearStore` skips `OcuRush.Store.Scene` -> `Advance:TestAResetClearsTheApplyErrors...` and `SceneFinal:TestANewGameWhileASceneIsRaising...` red
- mutation: `Reset.ClearStore` skips `OcuRush.Store.Decision` -> `SceneFinal:TestANewGameAfterAChoiceCouldNotBeCarriedOutTwice...` red
- mutation: the `scene-not-taken-up` code of `Settle` renamed -> `SceneFinal:TestASceneWhoseIssueIsNotTakenUpGoesOn` red
- Each mutation was loaded from a scratchpad copy, then the repo file loaded again (md5 equal to the repo file); `git status --short` showed only the two test files. `Advance` 32/32, `SceneFinal` 8/8, `Boundary` 15/15, `Clock` 3/3 green on the stack.

**Manual checks:**
- `docs/api.md` uses US spelling and claims only what the code does.
- `git diff` touches no spine, `epics.md`, `Product/*`, `Reset.cls`, `ci/` or shape file.
- At the end, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-3-0b-*`.

**Shared surfaces:** `OcuRush_Store.Scene` (new column; tests that compare scene rows as text, such as `Test.Advance.State()`); the tests that pinned the phase-2 throw; every `Settle`/`MarkOpen`/`MarkScene`/`OpenDay` caller and double (`AdvanceDouble`); the call-log counts after an advance with `ready` scenes; the engine log (each test reads only rows after its own mark); the product's expiry KPI definition (`SceneFinal` changes it and its `OnAfterOneTest` restores it); `docs/api.md`; the batch list of the unit gate (`SceneFinal` added).

Every test added or changed passes on a fresh environment, in either order.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** I planned Story 3.0b against AD-16, AD-3, AD-2, AD-5, AD-1, AD-17 and AD-19, and the Conventions on concurrency and output.
- Phase 2 logs product errors and leaves an unfound scene `raising`.
- The settle step fails it after AD-16's 10 s and opens the day.
- An advance fails a `ready` scene whose issue is gone, when no choice of it is in flight.
- The second `Apply` error on the scene's own decision fails the scene and its decision.
- Each move to `failed` writes one row to the engine log.
- The timings were measured on the throwaway stack `ocr-3-0b-measure`, which was then removed: the raise takes 7 to 187 ms and the issue is held at once; a deletion is gone at the next read; the product's own raise comes at the next minute boundary or not at all; a closed issue stays in the list.

**Veto items for the lead:** (1) the column `OcuRush_Store.Scene.ApplyErrors`; (2) the three scene messages and the `docs/api.md` changes.

**Notes.** The working tree held the lead's own uncommitted bookkeeping (`cycle-log-epic-3.md`, `deferred-work.md`, `epics.md`), written after this spawn. Planning does not commit, so I did not halt on the dirty tree and left those files untouched. No `ocr-3-0b-*` resource remains.

**Implementation and review (2026-12-05).** Every scene now reaches a final state, as the spec says.
- Phase 2 (`Raise`, with the private `Find`, `Analyze` and `LogRaise`) logs each product or definition error as one `raise-error` row and leaves an unfound scene `raising`. `MarkOpen` opens the day only when no scene is left `raising`.
- `Settle(readyToo)` fails an overdue `raising` scene (`scene-not-raised`) and opens the day with no product call. With `readyToo` = 1 (the advance) it fails a `ready` scene whose issue is gone (`scene-issue-gone`) when no choice of it is in flight. `Overdue` is the one time rule. `MarkScene` writes one row only when it changed the scene.
- `Choice.Apply` counts an error through the private `CountError` under the world lock; the second error on the scene's own decision fails the scene and the decision (`scene-not-carried-out`). `Scene.ApplyErrors` is new. `docs/api.md` carries the five edits.
- Files: `src/OcuRush/Engine/Advance.cls`, `src/OcuRush/Engine/Choice.cls`, `src/OcuRush/Store/Scene.cls` (code); `src/OcuRush/Engine/Log.cls`, `src/OcuRush/Engine/Turn.cls`, `src/OcuRush/Production/SceneProcess.cls` (docs only); `docs/api.md`; tests `src/OcuRush/Test/Advance.cls`, `ChoiceApplied.cls`, `SceneFinal.cls` (new), `AdvanceDouble.cls` (doc), and the new doubles `AdvanceRaiseDouble.cls` and `ChoiceWorkDouble.cls`.
- Review: 36 findings (high 0, medium 8, low 26, false 2). Patches: the second-choice wait raised to 15 s, the poll loop's assertions made deterministic, a state read before the gone-issue advance, a `ChoiceWorkDouble` test for `CountError`'s reset and stale-run guard, the in-flight test split into an `actionError` case and an aged-decision case, an `AdvanceRaiseDouble` test for the analysis branch, and an `Overdue` unit test. Deferred: one (a late same-letter completion counts against a new decision; 3.0c R2). Rejected: 21 lows and 2 false, with the reasons in the triage log above.
- Follow-up review recommended: true. Four medium entries were patched after the layers read the diff (the new doubles and the split tests). Each patch was then run and mutated red once, but no layer has read them.
- Verification on fresh `ocr-3-0b-*` stacks of the final tree: per-class loop green; unit gate on `ocr-3-0b-f1`, 12 batches, 402 passed, 0 failed, 402 declared (393 + 9: the spec's 6 plus `TestAnAdvanceFailsAReadySceneWhoseChoiceHasExpired...`, `TestAnAnalysisThatCannotBeStartedIsLogged...`, `TestTheSceneTimeIsOverAfterTen...`); `Boundary` and `Clock` green; `SceneFinal`, `Advance` and `ChoiceApplied` also green in reverse method order; content gate on `ocr-3-0b-cg` exit 0, `PASS fixture-3day`, `bash ci/gate.sh content` `PASS content`, `playthrough.json` timing maxima only, restored byte for byte (sha1 `1c4247266153b5d00f99577a95705ca7cb775cef`); `bash tests/ci/repo.test.sh` 46 passed. No `ocr-3-0b-*` container, volume, network or image remains.
- Residual risks: the unfound-scene wait of `GET /state` makes no product call, so a transient phase 2 error is retried only by the next advance; a late issue after a scene failed is 3.0c's R7; the same-letter stale completion above.
- Deviation recorded: `InFlight` treats an aged decision as no choice in flight (Design Notes 11).
