---
title: 'Story 2.6c: The product confirms the choice (the confirmation poll, the product status, the issue cache and the repair)'
type: 'feature'
created: '2026-12-04'
status: 'done'
baseline_revision: 'e88a7131dd6316c11d60613fb3fb7dc27c5c4eb5'
baseline_commit: 'e88a7131dd6316c11d60613fb3fb7dc27c5c4eb5'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-2-context.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** Since 2.6b a choice is carried out and its scene process reports the action status, but nothing records the product's answer: every decision's `productStatus` stays `awaiting`, so `GET /state` shows the issue cached at the click (`workflow`) for ever, and an issue the product never closes (a failed report, a scene process that stopped after its commit) is never repaired. This is Story 2.6c (sprint key `2-6c-the-product-confirms-the-choice`), AD-3's confirmation half. AD-3's 15 s rule and the re-choice (DW-10) are defined and measured here and proposed as sibling Story 2.6d (Design Notes).

**Approach:** After `completeissueworkflow` returns, `OcuRush Choice` reads the issue through the list read every 0.5 s for at most 20 s, keeps each status it reads in the issue cache, and records the decision's `productStatus`: `confirmed` once the issue is `closed`, `actionError` once it is in `workflow action error` or the 20 s are up. The scene process notes `closed` in the cache once its own report closed the issue. The next advance first repairs each carried-out choice in `actionError` by re-reporting the action status from its own job when the cache says it can work, and never waits on `awaiting`.

## Boundaries & Constraints

**Always:**
- **`OcuRush Choice` (`ChoiceOperation.Complete`).** A refused request (`Refuses(run)`) ends with OK as today. Otherwise, after `Issues.CompleteWorkflow` returns, whatever it answered, it runs the private `Confirm(request)`:
  1. Each round, first `Refuses(request.Run)`: when it holds, stop and write nothing more.
  2. One list read `Dataset.ListRecords("issues", …, {run, day, eventUid: sceneId}, {uid: issueId})`. A read that fails or finds no issue is a round that is not final and changes nothing.
  3. Otherwise the status read goes into the cache (`IssueCache.Note(issueId, run, status)`), and the pure `ProductStatusOf(status)` decides: `closed` → `confirmed`, `workflow action error` → `actionError` (case-insensitive), any other status → "" (go on).
  4. A final value is written with `Decision.MarkProduct(sceneId, run, "awaiting", value)` and the loop ends. Otherwise `Hang` `POLLSECONDS` (0.5) and read again, until `CONFIRMSECONDS` (20) have passed since the completion returned (timed with `OcuRush.Engine.Advance.Now()`); then `MarkProduct(…, "awaiting", "actionError")`.
  
  The first read is made as soon as the completion returns. `Complete` returns the completion's status, with any error of `Confirm`'s store writes added. The operation takes no lock and opens no transaction.
- **Store.** `Store.Decision.MarkProduct(sceneId, run, from, to) As %Integer`: one SQL `UPDATE … SET ProductStatus = to WHERE SceneId = ? AND Run = ? AND ProductStatus = from`, no `TSTART`, returning the rows changed (0 is not an error), throwing on SQLCODE < 0. `Store.IssueCache.Note(issueId, run, status) As %Integer`: one SQL `UPDATE … SET Status = ? WHERE IssueId = ? AND Run = ?`, the same way; it never inserts. `IssueCache` gains the parameters `CLOSED` (`closed`), `TRIGGERED` (`workflow action triggered`) and `ACTIONERROR` (`workflow action error`), the product's issue statuses the game acts on; the other classes use them.
- **Scene process.** `OnResponse`, after `ReportAction` returns OK for an applied choice, calls `IssueCache.Note(IssueUid, Run, "closed")` and returns its status. Nothing else changes; it still never reads or opens the issue.
- **Repair (`Engine.Advance`).** `Advance` calls the private `Repair()` right after `Settle()`, before the refusal check. `Repair` does nothing while a reset is in progress or with no game row. Otherwise it reads, by SQL with no lock, every decision of the current run with `Status` `applied` and `ProductStatus` `actionError`, with its cache row's status. For each it applies the pure public `RepairOf(cachedStatus)`:
  - `report` for `workflow action triggered`: `Analysis.ReportAction(issueId, $$$OK)`; on OK, `IssueCache.Note(…, "closed")` then `MarkProduct(…, "actionError", "repaired")`; on an error, nothing changes.
  - `mark` for `closed`: `MarkProduct(…, "actionError", "repaired")` with no product call.
  - "" for any other status (`workflow action error` among them): nothing.
  
  A failed report does not stop the advance; the next advance tries again. `Repair` never reads the issue from the product, holds no world lock and ignores `awaiting` decisions. Its SQL errors are returned.
- **Reads while unconfirmed.** While a decision's `productStatus` is `awaiting` or `actionError`, the only code that reads its issue from the product is `OcuRush Choice`'s confirmation. `GET /state` keeps showing the cache row (`Engine.State.CachedIssue`, unchanged code), which now follows the product. The choice route answers `same` or `choice-made` for a decided scene before any issue read, as today.
- **Contract.** `docs/api.md` changes as planned under Design Notes, "Public text". `tests/contract/state-shape.json` is unchanged (its `productStatus` enum already holds the four values).
- Destructive work runs only on throwaway `ocr-2-6c-*` stacks bound to 127.0.0.1. Read-only probing of the dev slot `c50-rush-a` uses the profile `ocurush-slot-a`, with the namespace named on every call.

**Never:**
- No 15 s rule, no `failed` decision, no re-choice, no new analysis of an issue and no change to `Verdict`, `Record`, `Carry` or `Apply` (Story 2.6d, proposed).
- No `WorkflowActionStatus` call on an issue the cache does not show at `workflow action triggered` (measured: on a `closed` issue it blocks 25 s and fails). No `PATCH` of the product's issue. No read of an unconfirmed decision's issue outside `OcuRush Choice`.
- No lock or transaction in `OcuRush Choice`, the scene process or the store methods. No product call under the world lock.
- No new AD-1 letter, grant, role, resource, registry entry, store column or shape-file change.
- No change to `irislib/`, `irissys/`, `_bmad/`, `.claude/`, `CLAUDE.md`, the spine or `epics.md`.

## I/O & Edge-Case Matrix

Measured on the throwaway `ocr-2-6c-measure` (Design Notes). Each row starts from a new game and a day-1 scene that is `ready`, and the choice is made over real HTTP.

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Confirmed | `whole-lot-markdown` | `202`; `applied` within 2 s (2.6b). The completion answers `200` after about 5 s, and within 12 s of the click the decision is `confirmed` (measured: closed 0.15-0.45 s after the completion returned, once 5.1 s). The cache row reads `closed`. `GET /state` then reads the issue from the product: `closed`. The scene's calls since the choice are the three facts reads (2.6b), the completion, then 1 to 41 list reads of the issue, and never a single read `issues/<uid>` | — |
| Not closed | `-L2` ledger line staged, then `whole-lot-markdown`: `Apply` fails, nothing is reported | The issue stays `workflow action triggered`. At 15 s after the click the decision is `pending`/`awaiting` and the state shows the cached `workflow action triggered`. Within 28 s it is `actionError`, and no read of the issue follows. A `POST /day/advance` then answers `409 day-in-play` and repairs nothing: the decision stays `actionError` and the issue `workflow action triggered` (no report for a choice that was not carried out) | the completion's status is returned |
| Repair | An `applied` decision of day 1 in `actionError`, cache `workflow action triggered` | `POST /day/advance` answers `200` for day 2 within 2 s. The decision reads `repaired`, the cache `closed`, and the product's list `closed` (measured: the report from the route's job took 0.4 ms, with no privilege error) | a failed report leaves `actionError` |
| Awaiting | A day-2 choice `applied` and still `awaiting` | `POST /day/advance` answers `200` for day 3 within 2 s (measured 0.128 s). The repair leaves the decision alone, and it is `confirmed` once the product closes the issue | — |
| Reset during the poll | `-L2` staged, markdown; `POST /game` about 1 s after the completion returned | `200`. No call-log row of the old run is written after the new game answered, and the store holds no decision or cache row | silent stop (DW-68) |
| Cache says closed | A decision in `actionError` whose cache row reads `closed` (a late report of the scene process) | The repair marks it `repaired` with no product call | — |

</intent-contract>

## Code Map

- **Changed** `src/OcuRush/Production/ChoiceOperation.cls`: the class doc (l.1-4: it now waits for the product's confirmation and writes the decision's product status and the cache row); `Complete` (l.20-30) calls `Confirm` after the completion; new private `Confirm`, new pure public `ProductStatusOf(status) As %String`, and the parameters `POLLSECONDS` (0.5) and `CONFIRMSECONDS` (20). `Refuses` (l.12-15) is reused each round.
- **Changed** `src/OcuRush/Production/SceneProcess.cls`: `OnResponse` (l.57-68) notes `closed` after an OK report; its doc (l.51-56) and the class doc (l.4-6) say so.
- **Changed** `src/OcuRush/Store/Decision.cls`: new `MarkProduct`, shaped like `Claim` (l.55-74: one SQL `UPDATE`, no `TSTART`, `%ROWCOUNT`); the class doc (l.1-5) and the `ProductStatus` doc (l.30) name its writers (`OcuRush Choice` and the advance's repair).
- **Changed** `src/OcuRush/Store/IssueCache.cls`: new `Note` and the three status parameters; the class doc (l.1-3) says that `OcuRush Choice` and the scene process keep it up to date and the repair reads it.
- **Changed** `src/OcuRush/Engine/Advance.cls`: `Advance` (l.43-75, a `Repair` call after `Settle` at l.51); new private `Repair` (shaped like `Settle` l.245-277: SQL first, then each product call outside the lock); new pure public `RepairOf`; the class doc (l.11-14) and `Advance`'s doc (l.36-42) add the repair to "finishing the day".
- **Changed** `src/OcuRush/Product/Analysis.cls`: `ReportAction`'s doc (l.35-40) names its second caller, the advance's repair (AD-3), which calls it only at `workflow action triggered`, and says that on a closed issue it blocks 25 s and fails (measured). No code change.
- **Changed** `src/OcuRush/Engine/State.cls`: the class doc (l.9-11) and `CachedIssue`'s doc (l.173-174): the cache follows the product's status as `OcuRush Choice` reads it. No code change.
- **Changed** `docs/api.md`: l.11 (the advance route), l.48 (the refusals), l.82 (`productStatus`), l.94 (the cached issue), as planned under Design Notes, "Public text".
- **Unchanged:** `Engine/Choice.cls`, `Api/Game.cls`, `Engine/Turn.cls`, `Product/Security.cls` (`ENGINEGRANTS`: measured, the route's job reported with no new grant), `Install/*`, `Engine/ResetRegistry.cls`, `tests/contract/state-shape.json`.
- **Tests:**
  - **New** `src/OcuRush/Test/ChoiceConfirmed.cls` (extends `Test.ApiCase`; real HTTP). It stages the `Apply` error as `Test.SceneResponse` does (l.126: an `InsertLedger` under `<sceneId>-L2`). It reads the product only through `Dataset.ListRecords`, and the store and the call log by SQL.
  - **New** `src/OcuRush/Test/ChoiceRepaired.cls` (extends `Test.ApiCase`; real HTTP plus a direct `Engine.Choice.Apply`, as `Test.ChoiceApplied` l.153-209 does).
  - **Changed** `Test/ApiCase.cls`: `ReadUntilApplied` (l.175-190) is extended into a shared wait with the decision's wanted `status` or `productStatus`, its rounds and its pause, keeping its current callers' behavior (not a copy).
  - **Changed** `Test/Choice.cls`:
    - new class method `WaitConfirmed(sceneId, rounds)` next to `WaitCompleted` (l.77-85): waits until the scene's decision has a `ProductStatus` other than `awaiting`;
    - `TestTheSameOptionAgain…` (l.184-220): after `WaitCompleted(…, 70)` it also waits with `WaitConfirmed`. Its last two assertions become: the new rows of the scene's calls are the completion first, then only `GET /api/SC/scdata/v1/issues?pageSize=1000&uid=<issue>` reads (no read of the lot, the part or its cost);
    - `AssertCached` (l.222-229) and `TestTheStateShows…` (l.235-273): the 0.2 s read is still the cached `workflow`. The 6 s read is replaced by `ReadUntilApplied` (applied, outcome, phase). After `WaitCompleted` and `WaitConfirmed`, the state shows `confirmed` with the issue read live, `closed`. The calls since the choice about the issue are the completion and list reads only, never `issues/<uid>`. In the SQL-set loop, the test first sets the cache row's status to `workflow action triggered`: `confirmed` and `repaired` then read the live `closed`, and `actionError` the cached `workflow action triggered`. The class doc (l.1-11) follows.
  - **Changed** `Test/ChoiceApplied.cls` `TestAChoiceIsCarriedOut…` (l.72-120): its last assertion and its doc ("the state still shows the cached issue, workflow") are removed. The cached `workflow` at the applied read (l.93) stays: the poll starts only after the completion.
  - **Changed** `Test/ChoiceHosts.cls`: two new tests (Tasks); the class doc (l.1-8) follows.
  - **Changed** `Test/AdvanceRule.cls`: a new pure test of `RepairOf`.
  - **Changed** `Test/Boundary.cls`: `OcuRush.Store.IssueCache` joins the class lists of `TestTheSceneProcessTakesNoLock` (l.680) and `TestTheProductionHostsOpenNoTransaction` (l.701), and their docs (l.666-673, l.689-695) follow.
- **Reuse:** `ApiCase` `ReadyScene`, `Choose`, `Read`, `AssertFits`, `AdvanceDay`, `Post`, `CallRows`, `LastCall`; `Test.Choice` `WaitCompleted`, `Completions`, `#COMPLETION`; `Test.ChoiceApplied` `LotOf`, `LotQuantity`, `#MARKDOWN`, `#DONATE`; `Test.SceneResponse` `IssueStatus`, `#TRIGGERED`; `Test.ChoiceHosts.PausePoll`; `GameCase.InsertDecision`, `DeleteDecisions`, `Count`, `Unclean`.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Store/Decision.cls`, `src/OcuRush/Store/IssueCache.cls` -- add `MarkProduct`, `Note` and the status parameters -- the writes the confirmation, the scene process and the repair share (AD-3).
- `src/OcuRush/Production/ChoiceOperation.cls` -- add `Confirm`, `ProductStatusOf` and the two parameters, and call `Confirm` from `Complete` -- AD-3's poll (Concurrency: no lock, no transaction; AD-5: the run each round; AD-19: `Advance.Now`).
- `src/OcuRush/Production/SceneProcess.cls` -- note `closed` after an OK report -- keeps the repair from re-reporting a closed issue (measured 25 s).
- `src/OcuRush/Engine/Advance.cls` -- add `Repair` and `RepairOf`, called after `Settle` -- AD-3's repair (AD-1 (f), AD-17).
- `src/OcuRush/Product/Analysis.cls`, `src/OcuRush/Engine/State.cls` -- doc comments only -- the second caller of (f), and the cache that follows the product.
- `docs/api.md` -- the four passages under Design Notes, "Public text" -- AD-9 (veto window: public text).
- Shared surfaces (see Verification): update each listed test, then search `src/OcuRush/Test`, `ci/` and `tests/` for every assertion of the old shape (a cached `workflow` after the completion, `awaiting` after the completion, the scene's calls growing by exactly one) and update it.
- `src/OcuRush/Test/ChoiceConfirmed.cls` -- the tests:
  - `TestTheProductConfirmsAChoiceAndTheStateThenReadsTheIssue` (matrix "Confirmed");
  - `TestAnIssueTheProductDoesNotCloseIsAnActionErrorAfterTwentySeconds` (matrix "Not closed");
  - `TestAResetDuringTheConfirmationStopsIt` (matrix "Reset during the poll").
  
  Each state read is checked with `AssertFits`. Each test that makes a real choice waits for its completion and its confirmation to end.
- `src/OcuRush/Test/ChoiceRepaired.cls` -- `TestTheNextAdvanceRepairsAnActionErrorAndDoesNotWaitOnAnAwaitingChoice` (matrix "Repair", then "Awaiting" on days 2 and 3). The staging: `-L2`, markdown (an `Apply` error, nothing reported); once the completion answered, `DeleteRecord("rushledgers", "<sceneId>-L2")` and a direct `Engine.Choice.Apply(sceneId, run, "A")`, which applies and reports nothing; then a wait for the confirmation's own `actionError` (within 28 s of the click). After the repairing advance, the day-2 scene is chosen (`short-dated-write-off`) and read `applied`; the advance to day 3 is sent while the store still says `awaiting` for it; then `WaitConfirmed` shows it `confirmed`.
- `src/OcuRush/Test/ChoiceHosts.cls` -- the tests:
  - `TestTheProductStatusOfEachIssueStatus` (`closed`, `Closed`, `workflow action error`, `workflow action triggered`, `workflow`, `open`, "");
  - `TestTheProductStatusAndTheCacheChangeOnlyFromWhatTheyHold` (rows of run − 1 with `PausePoll`: `MarkProduct` changes 1 row from `awaiting`, then 0; 0 for another run; `actionError` → `repaired`; `Note` changes the run's row and inserts nothing for an unknown issue; the rows are deleted).
- `src/OcuRush/Test/AdvanceRule.cls` -- `TestTheRepairOfEachCachedIssueStatus` (matrix "Cache says closed"; `workflow action error`, `workflow`, `open`, "" → "").

**Review patches (pass 1; apply only these, nothing wider):**
- `src/OcuRush/Test/ChoiceRepaired.cls` -- add one test, `TestTheRepairMarksADecisionWhoseCacheRowIsClosedWithoutCallingTheProduct` (matrix "Cache says closed", through `POST /day/advance` over real HTTP): stage a carried-out day-1 decision as the existing repair test does, then set its cache row's status to `closed` by SQL while its `ProductStatus` is `actionError`; the advance answers `200` for day 2 within 2 s, the decision reads `repaired`, and the call log holds no `workflowactionstatus` row of the issue after the click's completion. Its mutation line: `Repair` marks only for `report` (`If tDo = "report"`) -> this test red.
- `src/OcuRush/Test/ChoiceRepaired.cls` -- the day-2 choice of the existing test also ends with `WaitCompleted` before `WaitConfirmed` (the choice ends only when its completion has answered).
- `src/OcuRush/Test/ChoiceApplied.cls` -- `TestTheNextDayReflectsTheChoice` also waits for its choice's confirmation (`Test.Choice.WaitConfirmed`) before it ends.
- `src/OcuRush/Test/ChoiceConfirmed.cls` -- in `TestAnIssueTheProductDoesNotCloseIsAnActionErrorAfterTwentySeconds` the 15 s state read also asserts status `200` and a latency under 1000 ms.
- `src/OcuRush/Engine/State.cls` -- the two doc comments that say the cache "follows the status of the issue as OcuRush Choice last read it" say "follows the status of the issue as `OcuRush Choice` read it, or as the scene process noted it closed". Comment only.
- `## Verification` -- record and run one more mutation line: `Repair` also selects `ProductStatus = 'awaiting'` decisions (the day-3 advance reports a still-open issue and waits) -> `ChoiceRepaired:TestTheNextAdvanceRepairs...` red at its `awaiting` leg (AC 3); apply from a scratchpad copy, restore with `cp`, confirm `git status --short` and md5 unchanged.

**Acceptance Criteria:**
- AC 1 (AD-3, Integration per Rule 1): Given a ready scene, when `POST /ocurush/api/scenes/<id>/choice` chooses `whole-lot-markdown`, then `OcuRush Choice` consumes the completion's return and the product's list read. `GET /state` shows the decision `confirmed` within 12 s of the click and then shows the issue read live, `closed`. The scene's calls since the choice are the facts reads, the completion and then only list reads of the issue (never `issues/<uid>`), and every state reply fits the shape (`ChoiceConfirmed:TestTheProductConfirmsAChoiceAndTheStateThenReadsTheIssue`; `ChoiceHosts:TestTheProductStatusOfEachIssueStatus`).
- AC 2 (AD-3): Given a choice whose `Apply` fails, so that nothing reports the action status, when the product leaves the issue at `workflow action triggered`, then the decision stays `awaiting` with the state showing the cached `workflow action triggered` at 15 s, becomes `actionError` within 28 s of the click, and the confirmation reads the issue no more; a `POST /day/advance` then answers `409 day-in-play`, and the decision stays `actionError` with the issue at `workflow action triggered`, since only a carried-out choice is repaired (`…TestAnIssueTheProductDoesNotClose…`).
- AC 3 (AD-3, AD-1 (f), AD-13, AD-17): Given an applied day-1 decision in `actionError` whose cache shows `workflow action triggered`, when `POST /day/advance` is sent, then it answers `200` for day 2 within 2 s, the decision reads `repaired` and the product lists the issue `closed`. Given a day-2 choice still `awaiting`, the next advance answers `200` within 2 s, and that decision later becomes `confirmed` (`ChoiceRepaired:…`; `AdvanceRule:TestTheRepairOfEachCachedIssueStatus`).
- AC 4 (AD-5, Concurrency): Given a confirmation under way, when `POST /game` starts a new game, then the confirmation stops: no call-log row of the old run is written after the new game answered, and no decision or cache row is left (`…TestAResetDuringTheConfirmationStopsIt`; `ChoiceHosts:TestTheProductStatusAndTheCacheChangeOnlyFromWhatTheyHold`).
- AC 5 (static): Given the tree, when `Test.Boundary`, `Test.Reset`, `Test.Clock`, `Test.ProductMemberMap`, `Test.StateRule`, `Test.WebApps` and `Test.ResetRegistry` run, then they pass: the hosts and the store classes take no lock and open no transaction, no product call sits in a locked region, the clock reads are the allowed ones, the gateway members and letters are unchanged, and the engine role is unchanged. `docs/api.md` claims only what the server does (manual check).

### Review Findings

Code review, 2026-12-05 (`bmad-code-review`, mode full, four layers with no model override: Blind Hunter, Edge Case Hunter, Verification Gap, Acceptance Auditor). The diff ran from `e88a713` to the working tree over `src`, `docs`, `tests` and `ci`, including QA's uncommitted tests. Findings below are listed by triage entry. Patched: 1 high, 3 medium, 5 low. Ledgered: DW-91 to DW-94. Closed at emission: 11.

- [x] [Review][Patch] (high) QA's `TestAWorkflowActionErrorOfTheProductIsAnActionErrorAtOnce` read the clock (`Advance.Now()`) to time the status change, so `Test.Clock` failed (AD-19, AC 5) [src/OcuRush/Test/ChoiceConfirmed.cls:128]. The review's gate run found it. The bound is now the test's loop of 12 rounds of 0.25 s, with no clock read, and its mutation was run again.
- [x] [Review][Patch] (medium) `TestTheRepairMarksADecisionWhoseCacheRowIsClosedWithoutCallingTheProduct` could not detect a product call [src/OcuRush/Test/ChoiceRepaired.cls:78]. `ReportAction` writes no call-log row, and the product's issue was still at `workflow action triggered`, so a wrong report passed every assertion. The test now asserts that the product's list still says `workflow action triggered` after the advance.
- [x] [Review][Patch] (medium) Design decision 8 (the repair runs before the refusal check; `docs/api.md` l.48) was pinned by no test, so a regression could leave the last day's `actionError` unrepaired [src/OcuRush/Test/ChoiceRepaired.cls:78]. The same test now puts the game at the fixture's last day, as `Test.Routes` does. The advance answers 409 `season-over` within 2 s, and the decision reads `repaired`.
- [x] [Review][Patch] (medium, Rule 2) The tests copied helpers and constants instead of reusing the siblings [src/OcuRush/Test/ChoiceRepaired.cls:24, src/OcuRush/Test/ChoiceConfirmed.cls:14]:
  - `ChoiceRepaired.Cached` and `Product` copied `ChoiceHosts.CachedStatus` and `Product`;
  - `ChoiceConfirmed.#MARKDOWN` and `#TRIGGERED` copied `ChoiceApplied.#MARKDOWN` and `SceneResponse.#TRIGGERED`, which the Code Map's Reuse list names.
  
  The copies are removed.
- [x] [Review][Patch] (low) The failed-report advance (measured at 25.2-25.3 s) ran within 5 s of the client's 30 s timeout. A timeout would also have left that advance running into the next test [src/OcuRush/Test/ApiCase.cls:33]. `Request`, `Send`, `Post` and `AdvanceDay` now take a `timeout` (default 30). That advance waits up to 60 s, and its bound is `> 20000` ms instead of `> 5000`.
- [x] [Review][Patch] (low) AC 1's "within 12 s" was only a round count, and `tMs` was unused [src/OcuRush/Test/ChoiceConfirmed.cls:65]. The test now asserts `tMs < 12000`.
- [x] [Review][Patch] (low) The doc of `Choice:TestTheStateShows…` said that both reads answer within 1 s, but only the 0.2 s read is timed [src/OcuRush/Test/Choice.cls:265]. The doc now says what is asserted.
- [x] [Review][Patch] (low) Four doc comments were wrong [src/OcuRush/Engine/Advance.cls:290, src/OcuRush/Engine/State.cls, src/OcuRush/Store/IssueCache.cls, src/OcuRush/Store/Decision.cls]:
  - `Repair`'s doc said "outside every lock", but the route holds the turn;
  - the cache's writers left out the repair's `Note`;
  - `ProductStatus`'s writers left out the initial `awaiting`;
  - `Advance` said its first three steps "finished day d".
- [x] [Review][Patch] (low) The test class docs left out the QA tests [src/OcuRush/Test/ChoiceConfirmed.cls:1, src/OcuRush/Test/ChoiceRepaired.cls:1]: in `ChoiceConfirmed`, the `workflow action error` test and its `ReportAction`; in `ChoiceRepaired`, the mark test and the failed-report test.
- [x] [Review][Defer] (medium) `docs/api.md` overclaims the repair [docs/api.md:11, docs/api.md:82]. Deferred as DW-91, `decision-pending`: public text beyond rulings U-32 and U-33 is a veto item.
  - l.11 promises a new request for every carried-out `actionError`. The code asks only when the cache says `workflow action triggered`. It asks nothing for `workflow action error`, which l.82 (U-33) now names as a cause of `actionError`, and nothing on the mark branch.
  - l.82's `repaired` ("has had the product close it") does not fit the mark branch.
  - l.82's 20 s also run after a completion that failed.
  
  Proposed for the ruling:
  - l.11: "First it asks the product again to close the issue of each earlier choice that was carried out but whose `productStatus` is `actionError` because the product had not closed the issue in time, and that choice then reads `repaired` once its issue is closed."
  - l.82: "`actionError` when the product marks the issue's workflow action as an error, or has still not closed the issue 20 seconds after the server's request to complete the choice's workflow returned; and `repaired` once a later `POST /day/advance` has found the issue closed or has had the product close it."
- [x] [Review][Defer] (medium) A cached `workflow action triggered` on an issue that the product has already closed makes every later advance report it again, block 25 s with the turn held, and fail [src/OcuRush/Engine/Advance.cls:290, src/OcuRush/Production/ChoiceOperation.cls]. Deferred as DW-92, `wontfix-theoretical`. It needs one of two things:
  - a list read that lags an OK report by 20 s (the longest measured lag is 5.1 s), after `Confirm`'s `Note` has overwritten the scene process's `closed`;
  - the race at the 20 s deadline, a window of milliseconds.
  
  The guard, if this becomes real: `Note` never overwrites `closed`.
- [x] [Review][Defer] (low) `Confirm`'s round for a failed or empty list read is pinned by no test [src/OcuRush/Production/ChoiceOperation.cls]. Deferred as DW-93, `wontfix-accepted`. Reopen when a story (2.6d's re-choice) stages a failed or empty read.
- [x] [Review][Defer] (low) The `actionError` waits leave about 2 s over a 5 s completion, so a 10 s completion runs out [src/OcuRush/Test/ChoiceConfirmed.cls, src/OcuRush/Test/ChoiceRepaired.cls:24]. Deferred as DW-94, `wontfix-accepted`. AC 2's 28 s is calibrated on the measured 5.0 s completion.

**Rejected** (closed at emission):
- by-design: AD-1 (f)'s spine text names only the scene process's call. `Repair` is a second caller of `Analysis.ReportAction`, which AD-3 requires ("from another job"). Ruling U-32 kept AD-1 as written, no letter was added, and `ProductMemberMap` passes. Rewording (f) is the lead's call (Rule 20).
- by-design: `OcuRush Choice` jobs are held for up to about 25 s while a confirmation fails. The pool is `maxScenesPerDay` + 1, and the Shared surfaces list records it.
- low: an `awaiting` decision whose confirmation job is killed (a production restart without a reset) stays `awaiting`. This is rare: the advance never waits on it and a new game clears it. Fixing it means an age rule in `Repair`, which is new behavior, and 2.6d owns the time rules.
- maybe-false, low: the product's `workflow action success` status is not mapped. It was never observed: in 7 of 7 measured runs the issue closed within 5.1 s of the completion. If it persisted, only the quiet indicator would read `actionError`.
- false: `docs/api.md` not naming the confirmation's list reads in `real.calls`. The contract defines `calls` as the scene's own calls to the product, and these reads are such calls.
- false: `ChoiceConfirmed.Sequence` is not a copy of `SceneResponse.PathsSince`. It gives one letter per call from the method and the path, where `PathsSince` joins the paths.
- low: `StageApplyError` repeats `SceneResponse`'s inline `InsertLedger` line. The new helper is the extraction, and back-applying it would touch an unchanged class.
- low: `ReadUntilApplied` also waits for `pending` and `actionError`, so its name is too narrow. The spec chose to extend it.
- low: `ChoiceRepaired`'s last assertion ("the issue stays closed") cannot fail. It is context, not a pinning assertion.
- note: the reverse-order hermeticity run predates the QA tests and did not include `ChoiceRepaired`. The lead's `fresh_check` covers it.
- reject: the Design Notes line "DW-86 … not reopened" is out of date, because the lead re-routed DW-86 to 2.6d. Fixing it would edit the spec under review.

## Spec Change Log

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 33 findings — high 0, medium 2, low 21, false 10, maybe-false 0
- findings:
  - Blind `[low]` `reject` Repair's Note or MarkProduct SQL error fails the advance — the spec says "Its SQL errors are returned"; a SQL error on the store is not a case the game continues past; by-design.
  - Blind `[low]` `reject` Repair adds latency to the advance (5 to 10 s, 25 s on failure) with no cap — the cache gate (report only at workflow action triggered) avoids the 25 s case; the measured report takes under 1 ms; the 2 s check is in the test; theoretical.
  - Blind `[low]` `defer` docs read as if every actionError is repaired, and the actionError trigger omits the immediate workflow action error case — the sentence is U-32's ruled text; recorded in `deferred:`.
  - Blind `[low]` `reject` stale-cache race between Confirm and the scene process — the next round re-reads and rewrites; it matters only if the two writes land within milliseconds of the 20 s deadline; wontfix-theoretical.
  - Blind `[false]` `reject` repair paths have little test coverage, Boundary does not scan Repair — Repair holds no lock or transaction (read at Advance.cls) and Boundary already scans the lock-free hosts and stores; the missing mark-branch test is the verification-gap row below.
  - Blind `[false]` `reject` test time budgets conflict with the 10 s tail — the 28 s and 12 s bounds are the spec's, and the 10 s completion was not seen in 13 of 13 calls; the budgets hold for a 5 s completion.
  - Blind `[low]` `reject` ChoiceConfirmed assumes fixed call counts (`FFFC`) — the shape is the spec's matrix row; a change of Choice's reads should break it.
  - Blind `[false]` `reject` OcuRush Choice holds its job up to 25 s per choice — spec shared surface, pool 4, decided in the plan.
  - Blind `[false]` `reject` Confirm runs when the completion failed and ends actionError — spec decision 2.
  - Blind `[low]` `patch` cache-ownership doc comments in State name only OcuRush Choice as the writer — the two comments now name the scene process too.
  - Blind `[low]` `reject` status strings duplicated in tests — the tests state the product's strings as data on purpose; no named harm.
  - Edge `[low]` `reject` stale cache makes Repair report a closed issue (25 s) — Repair never reads the product (spec); same root cause as the race row above.
  - Edge `[low]` `reject` several reports in one repair can add up — theoretical, one report per issue stuck in actionError with the cache at triggered.
  - Edge `[false]` `reject` Note or MarkProduct throwing aborts Repair — spec: SQL errors are returned; same as the first row.
  - Edge `[low]` `reject` Repair races with an in-flight report of the scene process — the completion returns before Confirm starts, so the report has returned before Confirm's 20 s end; theoretical.
  - Edge `[low]` `reject` Note writes an empty status — the product's list always carries a status.
  - Edge `[low]` `reject` Refuses is checked before the read, not after it — spec step 1 (first in each round); a read in flight over a reset is DW-68's silent stop, and the reset test shows no row written after the new game.
  - Edge `[false]` `reject` the deadline is tested after the read — the spec's loop checks the elapsed time after each read; the data API call has its own timeout.
  - Edge `[low]` `reject` OnResponse returns a Note SQL error as a failed response — a SQL error is not a reachable case; wontfix-theoretical.
  - Edge `[false]` `reject` workflow action error is never repaired — the ruling of U-32 (decision 10).
  - Edge `[low]` `defer` docs actionError wording vs the immediate workflow action error — same root cause as the Blind docs row; in `deferred:`.
  - VerGap `[medium]` `defer` the scene process's closed note is pinned by no test — a late report cannot be staged without holding the completion; the spec records the gap; in `deferred:`.
  - VerGap `[medium]` `patch` Repair's mark branch has no integration test — new `ChoiceRepaired` test with its mutation line (mark only for `report` goes red).
  - VerGap `[low]` `patch` the awaiting half of AC 3 has no mutation line — recorded (`Repair` also selects awaiting and reports -> red at the day-3 leg).
  - VerGap `[low]` `patch` the 15 s state read had no status and latency assertion — `ChoiceConfirmed` asserts 200 and under 1000 ms.
  - VerGap `[low]` `reject` "reads the issue live" in `ChoiceConfirmed` cannot tell the cache from the product — AC 1's live read is pinned by the SQL-set loop in `Choice:TestTheStateShows…` (mutation recorded: repaired treated as unconfirmed).
  - VerGap `[low]` `reject` the reset test's "no decision, no cache row" lines cannot fail from Confirm — the call-log count is the pinning assertion and its mutation is recorded.
  - VerGap `[low]` `patch` `ChoiceApplied:TestTheNextDayReflectsTheChoice` ends before the confirmation — now waits with `WaitConfirmed`.
  - VerGap `[low]` `patch` `ChoiceRepaired` day-2 choice ends before its completion answered — waits for the completion and the one waiting process.
  - VerGap `[false]` `reject` hermeticity check covers only two classes — the spec's check; the other classes passed in the full gate in both batches.
  - VerGap `[low]` `defer` docs actionError wording — same root cause as above.
  - VerGap `[false]` `reject` Confirm runs after a failed completion and ties the job 20 s — spec decision 2.
  - Intent `[false]` `reject` descriptive report: the diff implements the component contracts through the HTTP and production surfaces; the gaps it names are the mark branch (patched), the closed note (deferred), the actionError and failed-read paths (pure and spec-bound), and the docs wording (deferred).


## Design Notes

**Governing ADs:**
- AD-3: the confirmation (0.5 s, 20 s, a timeout as `actionError`), the cache while unconfirmed, and the repair before phase 1 that never waits on `awaiting`.
- AD-1, as written: the poll is documented REST (the list read); the repair's report is the (f) method `Analysis.ReportAction`, whose second caller AD-3 itself names ("re-report the action status from another job"); no new letter.
- AD-2: the scene process still never opens the issue object.
- AD-5: the run on each round; a silent stop on a reset or another run.
- AD-13 and "Player-request privileges": no new grant (measured).
- AD-17: the advance stays within 2 s; the repair takes under 1 ms a decision.
- AD-19: the 20 s are timed with `Advance.Now`, the allowed call-timing read.
- AD-9: `docs/api.md`.

Conventions: Concurrency (the polling job holds no lock or transaction), Product defects (the measured facts below), Output, Public text.

**Measured while planning** (throwaway `ocr-2-6c-measure`, 2026-12-04, built from HEAD `2e56270`, started and removed by this stage; the dev slot was not used; scratch classes were loaded on the stack only):
- **Confirmation timing** (7 choices, 5 markdown and 2 keep). The choice read `applied` at 0.28-0.61 s. `completeissueworkflow` answered `200` in 5.006-5.046 s (13 of 13 calls in the session; none took 10 s). The issue was `closed` 0.15-0.45 s after the completion returned in 6 of 7 runs, and 5.1 s after it in one keep run, so a 20 s window from the return saw `closed` every time. `productStatus` stayed `awaiting` throughout (today's code).
- **A completed task with no report** (the `-L2` `Apply` error). After 25 s: the issue was at `workflow action triggered`, the decision `pending`/`awaiting`, the scene `ready`, the task `Completed`/A, no waiting process, the analysis `completed` (`workflowAction`).
- **The report from another job.** On an issue at `workflow action triggered` it returned OK in under 1 ms and closed the issue. On a `closed` issue it blocked 25.0 s and failed with "Issue with uid [<uid>] is not in Workflow action triggered status."; the issue stayed `closed`. Hence the cache rule of the repair and the scene process's `closed` note.
- **The repair from a player request.** A scratch `Advance` reported for an `applied`/`actionError` decision inside `POST /day/advance`. It ran as `UnknownUser` with the roles `OcuRushEngine,OcuRushPlayer`; the report returned OK in 0.37 ms, and the route answered `200` for day 2 in 0.345 s, with the issue `closed` and the decision `repaired`. So no new grant is needed.
- **The advance with an `awaiting` decision.** It answered `200` in 0.128 s, 0.06 s after `applied`. The completion returned at 5.02 s and the issue closed at 5.15 s.
- **For 2.6d** (below): see "DW-10" under "For the lead's ruling".

**Decided in-stage (small, reversible, inside this story):**
1. The poll lives in `ChoiceOperation`, so `Test.Boundary`'s existing host scans pin "no lock, no transaction" for it. The pure mapping `ProductStatusOf` sits beside `Refuses`.
2. The confirmation runs after every completion that was sent, whatever it answered. AD-3 says "after `completeissueworkflow` returns". A completion that failed while the task still waits ends `actionError` after 20 s, harmlessly.
3. Each status read goes into the cache, so the state shows the product's status as the game last read it (AD-8). A read that fails or finds nothing changes neither the cache nor the outcome.
4. The poll's reads carry `{run, day, eventUid}`, like the completion, so they are the scene's own calls in `real.calls` (1-2 rows normally, at most 41).
5. The cache row is updated and never inserted (it exists from the choice). After a reset or a new run, an update finds no row, so a late round cannot write into the next game.
6. The scene process notes `closed` after its OK report. Its report is the one that can come late, after the poll gave up, and without the note the repair would re-report a closed issue and block the advance for 25 s.
7. The repair runs only for `applied` decisions. An `actionError` on a decision whose `Apply` failed is not a carried-out choice: reporting OK for it would close the issue of a choice that never happened. 2.6d's re-choice takes it.
8. The repair runs before the refusal check, with the rest of "finishing the day". A refused advance therefore still repairs, and the refusal itself still writes nothing.
9. A failed report leaves `actionError` and does not fail the advance. The game's own state is consistent, and every later advance tries again (safe: the game never stops on the product's bookkeeping).
10. `workflow action error` is not repaired (decided under AD-3 as written). AD-3's repair is a re-report, and a re-report on that status blocks 25 s and fails (measured in 2.6). No OcuRush code reports an error status, so only the product itself can put an issue there. The measured ways that do close such an issue are under "For the lead's ruling".
11. `Hang` is the only wait. The deadline uses `Advance.Now`, so no new clock read is added.

**Lead rulings (2026-12-05, unattended, veto window — inbox U-32):** accepted as planned: the split (DW-10 and the choose-again half to the new sibling Story 2.6d, now in `epics.md`; DW-10 re-owned to 2.6d); the four `docs/api.md` passages for this story; `workflow action error` left unrepaired (ledger wontfix-theoretical, reopen if a run shows the product putting an issue there on its own); the 2.6d semantics and its three drafted texts as the starting point for 2.6d's plan. The spine sentence is written; DW-68 gets an occurrence; DW-81 is reopened and routed to Story 2.7 (`deferred:` harvested).

**For the lead's ruling (veto window; the plan is written as recommended):**
- **Public text, `docs/api.md`** (US English, plain words):
  - l.11, `POST /day/advance`: append "First it asks the product again to close the issue of each earlier choice that was carried out but whose `productStatus` is `actionError`; each issue the product then closes reads `repaired`. It does not wait for a choice whose confirmation is still `awaiting`."
  - l.48: "…such as raising its issues and settling its scenes" becomes "…such as raising its issues, settling its scenes and the repair of an earlier choice's `productStatus`".
  - l.82: replace "In this version `productStatus` stays `awaiting`." with "`productStatus` is the product's confirmation of the choice: `awaiting` while the server waits for it; `confirmed` once the product has closed the scene's issue, usually about 5 seconds after the choice and sometimes 10; `actionError` when the product still had not closed it 20 seconds after it completed the choice's workflow; and `repaired` once a later `POST /day/advance` has had the product close it."
  - l.94: replace the last two sentences with "While a choice's `productStatus` is `awaiting` or `actionError`, `issue` is not read from the product: it is the server's own copy, taken when the choice was made and kept up to date as the server checks for the product's confirmation (for example `workflow`, then `workflow action triggered`, then `closed`). Once `productStatus` is `confirmed` or `repaired`, the issue is read from the product again."
- **`workflow action error`** (decision 10, AD-3 as written; an amendment is a veto item, so none is proposed). Two measured ways close such an issue. Neither is a re-report, so both would need AD-3's repair wording widened:
  - a new analysis (`runissueanalysis` answered `201`; the scene process ran again with a new task; after the status stamp, a completion answered `200` in 5.0 s and the issue `closed`);
  - `PATCH scdata/v1/issues/<uid>` with `{"status":"closed"}`, which answered `200` in 6 ms, closed the issue and left its analysis as it was.
  
  Recommended: leave it unrepaired until a run shows the product putting an issue there on its own (no OcuRush code does).
- **Split (DW-10 to a new sibling Story 2.6d, "A choice that was not carried out can be chosen again").** Moving an AC to a story not yet planned is a veto item. 2.6c keeps the epics block's two ACs (the confirmation and the repair). 2.6d takes the DW-10 bullet and the "choose again" half of the user story. Why: the two are independent (2.6c builds on 2.6b's applied path, and 2.6d on the decision's failure), and together they are about twice 2.6b's size, with eight slow real-HTTP tests. The epic's limit allows it: 2.6 becomes four stories, within six. Proposed 2.6d ACs: "Given a decision still `pending` 15 s after the click, when the state is read, then it shows `failed` and the scene stays `ready`, and a choice of any option of that scene answers `202` and records a new decision that is then carried out" and "Given a re-choice of a scene whose workflow task was already completed, when it is sent, then `OcuRush Choice` has the product analyze the issue again and the new choice is carried out and confirmed". DW-10 then moves to 2.6d.
- **DW-10, defined within AD-3 as written** (no amendment), for 2.6d's plan:
  - **Who writes `failed`.** AD-3 says only the scene process sets `applied` or `failed`. So a `pending` decision whose `ChosenAt` is 15 s or more behind `Advance.Now()` is read as `failed` by every reader: the state, `Verdict` and the advance's gate. The stored row is changed only by the scene process: `Carry` refuses an expired decision and marks it `failed`, so a late completion never carries out a choice the page has already offered again. No other code writes `failed`.
  - **The 409.** AD-3's "a different option answers 409" holds against a decision that stands (`pending` within its 15 s, or `applied`). A `failed` decision stands for nothing, so any option, the same one included, answers `202` and replaces it in place: one decision per scene, a new option and letter, `pending`, `awaiting`, `Sent` 0 (so the poll sends it again, which also covers a claimed decision whose send failed) and a new `ChosenAt`. The cache row is rewritten from the route's read.
  - **The scene.** It stays `ready` (phase `scenes`, the day still in play) until a re-choice is `applied`. A new game is always the way out.
  - **A completed task** (measured; the issue at `workflow action triggered` or `workflow action error`). The completion answers `400` "Issue with id [<uid>] is not in workflow status." in 6 ms. `runissueanalysis` with `OcuRush Scene` answers `201` in 5 ms. The real scene process then runs again: a second task appears by 0.53 s, and the issue stays `open` until `StampAnalyses()` moves it to `workflow` (1 ms; otherwise only the product's minute task would). The completion with the new letter then answers `200` in 5.0 s, the choice is `applied` (the lot 1,804 → 902) and the issue `closed`. A new game afterwards left 0 options and no extra analysis. So `OcuRush Choice`, on that `400`, starts a new analysis, stamps until `workflow` (bounded) and completes again. The re-choice reaches `applied` in about 1 s, not 0.5 s (inference from the measured steps; AD-17's target is for a first choice).
  - **Public text (veto) for 2.6d's `docs/api.md`:**
    - choice route: "If the server has not carried a choice out 15 seconds after it was made, its decision reads `failed`, and the scene can be chosen again with any of its options; the new choice replaces the failed one."
    - `choice-made` row: "…names another option than the one already chosen for the scene, while that choice is `pending` or `applied`."
    - scene `decision`: "`status` is `failed` when the choice was not carried out within 15 seconds; the scene then stays `ready`, and the day cannot advance until a new choice of it is `applied`."
    
    No new error code or status value: `failed` is already in the shape file's enum.
- Stated for the record, not new: no grant, role, resource, registry entry, store column, shape change or AD letter.

**For the lead (Rule 20, Rule 17):**
- Spine, "Product defects" (recommended): "Measured (Story 2.6c): after `completeissueworkflow` returns, a reported issue reads `closed` 0.15-0.45 s later (once 5.1 s); `WorkflowActionStatus` on a `closed` issue blocks 25 s and fails ('not in Workflow action triggered status'); `runissueanalysis` on an issue whose workflow task was completed answers `201` and runs the analysis process again with a new task, which needs the status stamp to reach `workflow`; `PATCH issues/<uid>` `{status: closed}` closes an issue in `workflow action error` and leaves its analysis."
- DW-68: a new occurrence. `OcuRush Choice`'s confirmation stops silently on a reset or another run.
- DW-81 (terminal, `wontfix-theoretical`, "real if…"): this stage saw its stray issue again. Evidence is in the frontmatter `deferred:` for harvest.

**Ledger (Rule 17):**
- DW-10: addressed. Its semantics are defined above within AD-3 as written, and the re-choice after a completed task is measured. Its build is proposed as sibling Story 2.6d, a veto item. On acceptance the lead re-owns DW-10 to 2.6d. If the split is refused, this spec returns to `draft` to take it in.
- DW-86 (`wontfix-accepted`, reopen_if "2.6c stages an issue in `workflow action error`"): not reopened. No test stages that status; the repair's skip is pinned by the pure `RepairOf` test.

**Integration ACs (Rule 1):** AC 1 (the state, the consumer, reads what `OcuRush Choice` wrote: `productStatus` and the cache; the chain is the route → `OcuRush Entry` → `OcuRush Choice` → the product → the store → `GET /state`) and AC 3 (`POST /day/advance` consumes the decision's `actionError` and the cache and has the product close the issue). Both run against a real instance.

**Consumed-by:**
- 2.6d: the re-choice is confirmed by the same poll and starts from the cache; the 15 s rule reads `ChosenAt`.
- 2.7: the play-through can assert `confirmed` before a reset (DW-52's measurement after the last completion) and reports `actionError`.
- 4.1: the page shows `productStatus` as the quiet indicator.

**Consumes:**
- `Issues.CompleteWorkflow`, `Dataset.ListRecords`, `Analysis.ReportAction` (2.6, 2.6b);
- `Store.Decision`, `Store.IssueCache` (2.6), `ChoiceOperation.Refuses`, `Reset.Run`, `Reset.InProgress`, `Advance.Now`;
- `Engine.State.CachedIssue` (2.5b, 2.6);
- `Test.ApiCase`, `Test.Choice`, `Test.ChoiceApplied` and `Test.SceneResponse` helpers.

**Extend, don't copy (Rule 2):**
- `MarkProduct` and `Note` follow `Decision.Claim`'s SQL shape (one `UPDATE`, the row count).
- `Engine.Choice.MarkApplied` is not reused, on purpose. It is private, runs under the lock and makes "not exactly one row" an error, whereas the product status changes with no lock and 0 rows is normal (a reset, another run, a status already final).
- `Repair` follows `Settle` (the rows by SQL first, then each product call outside the lock).
- `ProductStatusOf` sits beside `Refuses`, and `RepairOf` beside the `Advance` rules `AdvanceRule` tests.
- `ApiCase.ReadUntilApplied` gains parameters, not a copy. `Test.Choice.WaitConfirmed` sits beside `WaitCompleted`. The tests stage the `Apply` error the way `Test.SceneResponse` does.

**Size.** One implement pass, smaller than 2.6b:
- no new source class; seven changed source files plus the docs;
- two new test classes (4 tests) and three new tests in existing classes;
- about six changed test files.

## Verification

Run every command from `/Users/jbrandt/git/contests/contest-50/OcuRush`. Each runs in the foreground with `timeout: 600000`, one test class or batch per call, and finishes in under 150 s. At most two `ocr-*` projects exist at once. State-changing work runs only on `ocr-2-6c-*` stacks, never on the dev slot. If the harness moves an image build to the background, do not start a second build: wait for it in short foreground checks, never with `Monitor`.

**Commands:**
- (once per source change, before `up`) In a call of its own: `OCURUSH_WEB_PORT= OCURUSH_PROFILE=test docker compose -f docker-compose.yml -p ocr-2-6c-<purpose> build`. Then (loop) `bash ci/stack.sh up 2-6c <purpose>`. Expected: `project=ocr-2-6c-<purpose>`.
- (loop) On `ocr-2-6c-dev`, after a class change: `docker compose -f docker-compose.yml -p ocr-2-6c-dev cp <file> iris:/opt/ocurush/<same path>`, then `$SYSTEM.OBJ.Load(<path>,"ck")`. After a change to `ChoiceOperation`, `SceneProcess`, `Store.*`, `Engine.Advance` or `Analysis`, run `Do ##class(OcuRush.Product.Production).RestartProduction()` once, because a running job keeps the old code.
- (loop) One class per call, each under `OcuRush.Test.`: `ChoiceHosts`, `AdvanceRule`, `ChoiceConfirmed`, `ChoiceRepaired`, `Choice`, `ChoiceApplied`, `SceneResponse`, `Boundary`, `Reset`, `Clock`, `ProductMemberMap`, `StateRule`, `State`, `Advance`.

  `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:OcuRush.Test.<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-2-6c-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'`

  Expected: each method `passed`. Timings (inference): `ChoiceConfirmed` about 60 s (12 s, 30 s and 15 s tests); `ChoiceRepaired` about 55 s; `Choice` about 90 s. If `ChoiceConfirmed` passes 140 s, move `TestAResetDuringTheConfirmationStopsIt` into `ChoiceRepaired`.
- (once) `bash ci/stack.sh down ocr-2-6c-dev`. Then the shell suite, one file per call: `bash tests/ci/<name>.test.sh` for each of `build`, `gate`, `repo`, `stack`, `unit-test` and `workflow`. Then `OCR_STORY_KEY=2-6c bash ci/install-test.sh` in its own call. Expected: no `FAIL` line, and every script exits 0.
- (once) The unit gate on a fresh stack `ocr-2-6c-f1`, built and started as above, one call per batch: `OCR_UNIT_STACK=ocr-2-6c-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh`. The batches:
  - B1 `Advance AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild`;
  - B2 `CustomCubes CustomObjects Gateway`;
  - B3a `Generator Installer Issues Kit ProductMemberMap Production Reset ResetRegistry SeasonActivation ServiceUser`;
  - B3b `Routes`;
  - B4 `Scene WebApps World WorldLock WorldPlan WorldRule`;
  - B5 `ChoiceHosts ChoiceRule EffectRule KpiRead State StateRule`;
  - B6 `Choice`;
  - B7 `ChoiceApplied SceneResponse`;
  - B8 `ChoiceConfirmed`;
  - B9 `ChoiceRepaired`.
  
  Then `bash ci/stack.sh down ocr-2-6c-f1`. Expected: every batch passes. The declared counts sum to 330 plus the new `Test*` methods (7), which is 337.
- (once) Hermeticity, on a second fresh stack `ocr-2-6c-f2`: run `Test.ChoiceConfirmed` and `Test.Choice` in reverse method order (a scratch copy with the methods renamed, loaded from the scratchpad; then the repo file loaded again). Expected: all pass. After each class, `SELECT COUNT(*) FROM OcuRush_Store.Decision` is 0, `Analysis.WaitingProcessCount()` is 0 and `Unclean()` is "".
- (once) Mutations (Rule 19), one per AC at least. Each is loaded from a scratchpad copy on `ocr-2-6c-dev` (with the production restarted after a host or engine change), observed red, then the repo file loaded again. Afterwards `git status --short`, `git diff --stat` and the md5 of every changed file are as they were. The implement stage records each one here as `mutation: <change> → <test red>`, at least these:
  - AC 1: `ProductStatusOf` maps `closed` to "";
  - AC 1: `Complete` skips `Confirm`;
  - AC 2: `Confirm` never times out (or treats `workflow action triggered` as final);
  - AC 3: `Repair` not called from `Advance`;
  - AC 3: `RepairOf` gives `report` for `closed`;
  - AC 2: `Repair` without its `Status = 'applied'` condition (the `day-in-play` advance closes the issue);
  - AC 4: `Confirm` without its `Refuses` check;
  - AC 4: `MarkProduct` without its `from` condition;
  - AC 5: `IssueCache.Note` wrapped in `TSTART`/`TCOMMIT` (`Boundary` red).

**Mutations recorded (Rule 19), each applied from a scratchpad copy on `ocr-2-6c-dev`, observed red, then the repo file loaded again (the md5 of every changed file matched before and after):**
- mutation: `ProductStatusOf` maps `closed` to "" -> `ChoiceHosts:TestTheProductStatusOfEachIssueStatus` red (AC 1).
- mutation: `Complete` does not call `Confirm` -> `ChoiceConfirmed:TestTheProductConfirmsAChoiceAndTheStateThenReadsTheIssue` red (AC 1: no `confirmed`, no list reads).
- mutation: `Confirm` never times out (the 20 s test removed) -> `ChoiceConfirmed:TestAnIssueTheProductDoesNotCloseIsAnActionErrorAfterTwentySeconds` red (AC 2: no `actionError` within 28 s, reads go on).
- mutation: `Confirm` does not note the status it read in the cache -> `ChoiceConfirmed:TestAnIssueTheProductDoesNotCloseIsAnActionErrorAfterTwentySeconds` red (AC 2: the state and the cache row keep `workflow`).
- mutation: `Advance` does not call `Repair` -> `ChoiceRepaired:TestTheNextAdvanceRepairsAnActionErrorAndDoesNotWaitOnAnAwaitingChoice` red (AC 3: not `repaired`, cache and product not `closed`).
- mutation: `RepairOf` gives `report` for `closed` -> `AdvanceRule:TestTheRepairOfEachCachedIssueStatus` red (AC 3).
- mutation: `Repair` without its `Status = 'applied'` condition -> `ChoiceConfirmed:TestAnIssueTheProductDoesNotCloseIsAnActionErrorAfterTwentySeconds` red (AC 2: the `day-in-play` advance reports and closes the issue, the decision is `repaired`).
- mutation: `Confirm` without its `Refuses` check -> `ChoiceConfirmed:TestAResetDuringTheConfirmationStopsIt` red (AC 4: call-log rows of the old run after the new game).
- mutation: `MarkProduct` without its `from` condition -> `ChoiceHosts:TestTheProductStatusAndTheCacheChangeOnlyFromWhatTheyHold` red (AC 4).
- mutation: `IssueCache.Note` wrapped in `TStart`/`TCommit` -> `Boundary:TestTheProductionHostsOpenNoTransaction` red (AC 5).
- mutation: the confirmation's reads carry no `eventUid` -> `Choice:TestTheSameOptionAgainIsAcceptedAndAnotherIsRefused` red (the scene's calls hold the completion and no list read).
- mutation: `State.Read` treats `repaired` as unconfirmed (shows the cache) -> `Choice:TestTheStateShowsTheAppliedDecisionAndTheCachedIssueWithoutWaiting` red.
- mutation: `Repair` marks only for `report` (`If tDo = "report"` before `MarkProduct`) -> `ChoiceRepaired:TestTheRepairMarksADecisionWhoseCacheRowIsClosedWithoutCallingTheProduct` red (AC 3: the decision stays `actionError`, not `repaired`).
- mutation: `Repair` also selects `ProductStatus = 'awaiting'` decisions and reports each (`Set tDo = "report"`; with `RepairOf` kept, the cache says `workflow` for an awaiting choice and nothing is reported, so that part of the change is needed) -> `ChoiceRepaired:TestTheNextAdvanceRepairsAnActionErrorAndDoesNotWaitOnAnAwaitingChoice` red at its `awaiting` leg (AC 3: the day-3 advance took 25173 ms).
- Not pinned by a mutation: the scene process's `closed` note in `OnResponse`. With it removed, `Confirm`'s own note gives the same cache row in every test, so no test goes red; only a report that closes the issue after the confirmation gave up would show it.

**QA pass (bmad-qa-generate-e2e-tests, throwaway `ocr-2-6c-qa`, removed afterwards).** Reset-during-the-poll test run first on the fresh stack and three more times: 4 of 4 passed (9.9-11.4 s each). Two tests added, both real HTTP:
- `src/OcuRush/Test/ChoiceConfirmed.cls` (QA) `TestAWorkflowActionErrorOfTheProductIsAnActionErrorAtOnce`: the test reports an error action status for the staged issue, so the product puts it in `workflow action error`; the decision reads `actionError` within 3 s (measured 0.5 s), the cache and list say `workflow action error`, the state shows it, and no read follows. Pins the `docs/api.md` clause "when the product marks the issue's workflow action as an error" (ruling U-33), which only the pure `ProductStatusOf` test pinned before.
- `src/OcuRush/Test/ChoiceRepaired.cls` (QA) `TestAFailedReportOfTheRepairLeavesTheActionErrorAndDoesNotStopTheAdvance`: matrix "Repair", error handling "a failed report leaves `actionError`": the issue is closed behind the game's back while the cache says `workflow action triggered`; the advance answers 200 for day 2 after the product's 25 s refusal (measured 25.2 s, inside the 30 s client timeout), and the decision stays `actionError`, the cache `workflow action triggered`.
- mutation: `ProductStatusOf` without its `workflow action error` branch -> `ChoiceConfirmed:TestAWorkflowActionErrorOfTheProductIsAnActionErrorAtOnce` red (QA).
- mutation: `Repair` without `Continue` after a failed report (marks `repaired` anyway) -> `ChoiceRepaired:TestAFailedReportOfTheRepairLeavesTheActionErrorAndDoesNotStopTheAdvance` red (QA).
Each mutation was loaded from a scratchpad copy, observed red, and the repo file loaded again (md5 of `ChoiceOperation.cls` and `Advance.cls` unchanged). Both classes then passed through `ci/unit-test.sh` (ChoiceRepaired 3 of 3, ChoiceConfirmed 4 of 4). The declared count is 340.

**Code review (throwaway `ocr-2-6c-crdev` and `ocr-2-6c-f1`, both removed).** Each mutation was applied from a scratchpad copy, observed red, and then the repo file was loaded again. The md5 of `Advance.cls` and `ChoiceOperation.cls` matched before and after.
- mutation: `Repair` also reports for `mark` (`If tDo '= ""` in place of `If tDo = "report"`) -> `ChoiceRepaired:TestTheRepairMarksADecisionWhoseCacheRowIsClosedWithoutCallingTheProduct` red at "the product's list still says workflow action triggered: nothing was reported" (review).
- mutation: `Advance` calls `Repair` after the refusal check -> the same test red at "the repair ran before the refusal: the decision reads repaired" (review; design decision 8).
- mutation, run again after the review replaced the QA test's clock read: `ProductStatusOf` without its `workflow action error` branch -> `ChoiceConfirmed:TestAWorkflowActionErrorOfTheProductIsAnActionErrorAtOnce` red at the 12-round bound (round 12).
- The unit gate after the last patch ran on `ocr-2-6c-f1`, freshly built from the final tree, in batches B1 to B9. 340 of 340 declared tests passed (B1 78, B2 30, B3a 111, B3b 13, B4 50, B5 33, B6 11, B7 7, B8 4, B9 3). `ChoiceRepaired` took 112 s and `ChoiceConfirmed` 58 s.

**Shared surfaces:**
- the decision's `productStatus` after the completion: `Test.Choice` (the state test's SQL-set loop and `AssertCached`), `Test.ChoiceApplied` (the cached `workflow` after the completion);
- the `IssueCache` row's status, which now follows the product;
- the scene's `real.calls`, which gain the confirmation's list reads (`Test.Choice:TestTheSameOptionAgain…`, `TestTheStateShows…`);
- `OcuRush Choice`'s job, now busy until the confirmation ends (5-10 s plus up to 0.5 s, up to 20 s more on failure; pool 4 on the fixture);
- `Engine.Advance`'s first steps (`Test.Advance`, `Test.Routes`, `Test.State` via the advance route);
- the `Test.Boundary` scan lists;
- the declared `Test*` count (337).

Every test added or changed passes on a fresh environment, in either order. A test that makes a real choice ends only once its completion has answered, its scene process has ended and its decision's product status is final.

**Manual checks:**
- `docs/api.md`: every passage matches the code. No sentence claims a `failed` decision, a re-choice or the repair of `workflow action error`.
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-6c-*`.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** `OcuRush Choice` now confirms each choice: after the completion it reads the issue by the list read every 0.5 s for at most 20 s, keeps each status in the issue cache, and records `confirmed` (closed) or `actionError` (workflow action error or the 20 s up). The scene process notes `closed` after its OK report. `Advance` runs a private `Repair` after `Settle`: an applied decision in `actionError` is re-reported when its cache row shows `workflow action triggered` and marked `repaired` when the row shows `closed`; `awaiting` decisions are left alone.

**Files changed.**
- `src/OcuRush/Production/ChoiceOperation.cls`: `Confirm`, `ProductStatusOf`, poll parameters.
- `src/OcuRush/Production/SceneProcess.cls`: notes `closed` after an OK report.
- `src/OcuRush/Store/Decision.cls`, `src/OcuRush/Store/IssueCache.cls`: `MarkProduct`, `Note`, status parameters.
- `src/OcuRush/Engine/Advance.cls`: `Repair`, `RepairOf`.
- `src/OcuRush/Product/Analysis.cls`, `src/OcuRush/Engine/State.cls`: doc comments.
- `docs/api.md`: the four ruled passages.
- Tests: new `ChoiceConfirmed` (3), `ChoiceRepaired` (2); changed `ChoiceHosts`, `AdvanceRule`, `Choice`, `ChoiceApplied`, `ApiCase`, `Boundary`.

**Review.** 33 findings from four layers: 1 medium patched (the repair's mark branch now has a real-HTTP test), 5 low patched (awaiting-leg mutation line, 15 s read assertion, two hermeticity waits, State doc wording), 2 deferred (the scene process's closed note unpinned; the docs wording of the `actionError` trigger, ruled text), the rest rejected with reasons in the triage log. Follow-up review recommended: false (one medium patched, no high).

**Verification.** Full unit gate on a fresh stack, batches B1 to B9: 338 of 338 declared passed (337 plus the one patch test). Shell suites build 19, gate 8, repo 46, stack 53, unit-test 13, workflow 33, all 0 failed; `OCR_STORY_KEY=2-6c bash ci/install-test.sh` ok. Mutations are recorded under Verification (11 from the implement pass plus 2 from the patch pass). No `ocr-2-6c-*` container, volume, network or image remains.

**Residual risks.** The scene process's closed note has no pinning test; a report later than the 20 s confirmation would show it (deferred). The docs say `actionError` follows 20 s, while `workflow action error` sets it at once (deferred, ruled text).
