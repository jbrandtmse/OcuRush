---
title: 'Story 3.0b: Every scene reaches a final state'
type: 'bugfix'
created: '2026-12-05'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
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

## Spec Change Log

## Review Triage Log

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

**Manual checks:**
- `docs/api.md` uses US spelling and claims only what the code does.
- `git diff` touches no spine, `epics.md`, `Product/*`, `Reset.cls`, `ci/` or shape file.
- At the end, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-3-0b-*`.

**Shared surfaces:** `OcuRush_Store.Scene` (new column; tests that compare scene rows as text, such as `Test.Advance.State()`); the tests that pinned the phase-2 throw; every `Settle`/`MarkOpen`/`MarkScene`/`OpenDay` caller and double (`AdvanceDouble`); the call-log counts after an advance with `ready` scenes; the engine log (each test reads only rows after its own mark); the product's expiry KPI definition (`SceneFinal` changes it and its `OnAfterOneTest` restores it); `docs/api.md`; the batch list of the unit gate (`SceneFinal` added).

Every test added or changed passes on a fresh environment, in either order.

## Auto Run Result

Status: ready-for-dev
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
