---
title: 'Story 2.6b: The choice is carried out (effects under the lock, ledger rows, the action status, applied)'
type: 'feature'
created: '2026-12-04'
status: 'done'
baseline_revision: '7222e1f4e29ff5fe92ed8ad0cadab6487b2a67bb'
baseline_commit: '7222e1f4e29ff5fe92ed8ad0cadab6487b2a67bb'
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

**Problem:** Since 2.6 a choice is recorded, sent and completed in the product, but nothing is done with it: the scene process's `OnResponse` returns at once, the decision stays `pending`, the issue stays at `workflow action triggered`, the scene stays `ready` and holds the day for ever (DW-72), and no ledger row exists. This is Story 2.6b (sprint key `2-6b-the-choice-is-carried-out`). The product's confirmation polling, the repair and the 15 s rule are 2.6c.

**Approach:** When the product completes the task, `OnResponse` (completion key `decision`) calls a new engine entry, `Engine.Choice.Apply`. It reads the option's facts from the product before the lock. Then, under the world lock and in one transaction, it refuses stale or reset work (AD-5). Otherwise it applies the option's effects through the verbs' new apply contract (`SellLot`, `WriteOffLot`), writes the lot and the `RushLedger` rows through (e) methods, and marks the scene and then the decision `applied`. After the commit and outside the lock, the process reports the action status through a new (f) method, which waits until the completion returns (about 5 s) and closes the issue. The state shows the decision's `outcome`; an `applied` scene releases the day.

## Boundaries & Constraints

**Always:**
- **Scene process.** `SceneProcess.OnResponse` does nothing for a completion key other than `decision`. Otherwise it calls `Engine.Choice.Apply(..SceneId, ..Run, <the TaskResponse's %Action>, .result)`. When `result.applied` is 1, it then calls `Analysis.ReportAction(..IssueUid, $$$OK)` and returns that status. On an error from `Apply`, it returns the error and reports nothing. A refusal returns OK and reports nothing. It never reads or opens the issue (AD-2), and it names no lock and opens no transaction itself.
- **`Engine.Choice.Apply(sceneId, run, letter, Output result)`** gives `result` = `{applied, refusal}`. It runs in this order:
  1. **Look, no lock.** It reads the scene's `Decision` row (by `SceneId`), the scene row (`ContentId`, `Kind`, `Day`) and the option's effects from `Season.Active.Copy`, by SQL. With no decision row, `refusal` is `no-decision`. A decision whose `Letter` is not `letter` is an error that names both letters, and nothing is written.
  2. **Facts, no lock, only when the option has effects.** For kind `expiry`, it makes three gateway reads with context `{run, day, eventUid: sceneId}`: `rushevents/<sceneId>` (payload `lot`, `item`), `productinventories/<lot>` (`quantity`) and `purchaseorderlines?productId=<item>` (one page). The facts are `{lot, item, quantity, value, linesQuantity}`, where the cost comes from `Composer.PartCost`. Any other kind is an error that names it.
  3. **Effects, pure.** `Choice.Effects(effects, facts, Output take, Output lines)` asks each verb's class for its units and lines, in content order. Each effect takes from what the option's earlier effects left. `take` is `{uid, before, after}`, or "" when nothing is taken.
  4. **Carry, under the world lock, in one transaction.** These checks are authoritative and come first. The first that holds is the refusal, and nothing is written: `resetting` (`Reset.InProgress()`); `stale-run` (`Reset.Run()` is not `run`); `no-decision` (no decision of that scene with `Run` = `run` and `Status` `pending`); `not-ready` (no scene of that id and run that is `ready`, or a game that is not `open` at the decision's `Day`). Then it writes, in this order:
     1. the lot (`SetLotQuantity(uid, before, after)`, which fails when the lot changed since the read);
     2. each ledger line (`InsertLedger`);
     3. the scene `applied`;
     4. the decision `applied`, as the transaction's last write.

     The (e) methods are reached through `$ClassMethod(..#GATEWAY, …)` (`GATEWAY` = `OcuRush.Product.World`), as `Engine.World.Apply` does. It makes no product, REST, cube or production call under the lock. An error rolls everything back, and the lock is released on every path.
- **The verbs' apply contract.** `EffectVerb` gains these methods:
  - the abstract, pure `Lines(effect, facts, left, Output units, Output lines) As %Status`;
  - the pure helpers `Units(quantity, share, left)`, which is `min(left, (quantity × share + 50) \ 100)`, an exact half up;
  - `Dollars(units, facts, percent = 100)`, which is `$Number(units × value × percent / (linesQuantity × 100), 2)`, the rule of the scene's `value` figure;
  - `ClassOf(verb)`, which gives `OcuRush.Engine.Effect.<PascalCase>` and is an error for a verb with no compiled class.

  The two verbs:
  - `SellLot`: `units` from `share`; the lines are `stock` (units −n, amount −`Dollars(n)`) and `sales` (units null, amount +`Dollars(n, price)`);
  - `WriteOffLot`: `units` from `share`; one `stock` line.

  With 0 units there are no lines. A line is `{verb, account, amount, units, payload}`, and the payload is `{lot, item, share}` plus `price` for `sell-lot`. The engine adds the uid `<sceneId>-L<n>` (n counts from 1 in line order), the run, the day, the game date (`Clock.Today()`), the scene and the option.
- **Gateway.** There are two new methods:
  - `Product.World.InsertLedger(uid, run, day, gameDate, sceneId, optionId, verb, account, amount, units, payload)`, letter (e), `Inserts SC_Data.RushLedger`. It is shaped like `InsertEvent`: a uid that starts `OCR-`, a whole run, a day of at least 1, an ISO date written as the logical date, `amount` a number of at most two decimals, `units` whole or "", and a payload of at most `PAYLOADMAX`. It checks `SQLCODE` and that exactly one row was inserted.
  - `Product.Analysis.ReportAction(issueUid, status) As %Status`, letter (f), which calls `SC.Core.Util.IssueUtil.WorkflowActionStatus` with its device output captured.

  `Analysis.ClearSceneWork` (g) counts a scene process that is gone once its deletion returns (the process ended while the deletion waited) as cleared, not as an error. The registry is unchanged: `SC_Data.RushLedger` is already listed.
- **Day gate.** In `Advance.Refusal`, `day-in-play` now holds while any scene of the day is neither `failed` nor `applied` (AD-3, AD-16, DW-72).
- **Choice verdict.** `Verdict` treats an `applied` scene like a `ready` one for `same` and `choice-made`. An `applied` scene with no decision is `not-ready`.
- **State.** `DecisionView(status, productStatus, optionId, letter, outcome = "")` shows `outcome` (a string) only while `status` is `applied`, and `null` otherwise. The outcome is the chosen option's `outcome` text from the scene's stored view (`State.Scene`, and `Choice.Look` for `same`). The phase code is unchanged, since `applied` is none of `raising`, `raised` or `ready`; its doc comment says that an applied scene counts like a failed one. `real.issue` is still the cached copy while `productStatus` is `awaiting`.
- **Contract.** The shape file's scene `status` enum gains `applied`. `docs/api.md` changes as listed under Design Notes, "Public text".
- Destructive work runs only on throwaway `ocr-2-6b-*` stacks bound to 127.0.0.1. Read-only probing of the dev slot `c50-rush-a` uses profile `ocurush-slot-a`, with the namespace named on every call.

**Never:**
- No product-status polling, no change to `ProductStatus`, no repair, no 15 s rule and no re-choice (2.6c). No board, score or consequence (3.4). No seat (4.2).
- No world lock around a product, REST, cube or production call. No action status reported under the lock or before the commit. No action status reported after a refusal or an apply error.
- No new AD-1 letter, no new grant, role or resource (the scene process runs as the production's user), no registry change, no new custom-object attribute.
- No read of the chosen scene's issue from the product, from the scene process or from the state, while `productStatus` is `awaiting`.
- No change to `irislib/`, `irissys/`, `_bmad/`, `.claude/`, `CLAUDE.md`, the spine or `epics.md`.

## I/O & Edge-Case Matrix

Measured on the throwaway `ocr-2-6b-measure` with scratch copies of the planned classes (Design Notes). Every row runs over real HTTP after a new game and `POST /day/advance`, once the scene is `ready`.

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Markdown | `{"option": "whole-lot-markdown"}` (A, `sell-lot` 100 %, price 60) | `202`. Within 2 s, `GET /state` shows the scene `applied` and the decision `{applied, awaiting, "The whole lot is sold at a lower price.", {whole-lot-markdown, A}}`, with phase `outcome` (measured 67-161 ms warm, 417 ms for the first choice after a production restart). The lot `PART010` goes from 1,804 to 0 in the product. Two `RushLedger` rows: `stock` −1,804 / −9922.00, and `sales` null / +5953.20. Within 8 s the completion has answered `200`, the process has ended and the product lists the issue as `closed`. `real.issue` is still the cached `workflow` | — |
| Write off half | `whole-lot-donate` (B, `write-off-lot` 50 %) | Applied. The lot goes 1,804 → 902. One row: `stock` −902 / −4961.00 | — |
| Keep | `whole-lot-keep` (C, no effect) | Applied. No product read, no write, no ledger row | — |
| Next day | Applied B, then `POST /day/advance` | `200` day 2 (measured 198-385 ms, also while the action status still waits). On day 2 the lot holds 902 in the product, and the day-1 ledger row is listed by `sceneId` | — |
| Same / other option after applied | The same option, then another | `202` with the applied decision; `409 choice-made` | — |
| Stale run | `Apply` with `run − 1` (decision inserted `Sent` 1, so nothing completes it) | `refusal` `stale-run`; lot, ledger, decision and scene unchanged | silent (DW-68) |
| Resetting | The game row `resetting`, `Apply` with the current run | `refusal` `resetting`; nothing written | silent |
| Wrong letter | `Apply` with `C` for a decision of `A` | Error naming both letters; nothing written | returned |
| Reset 100 ms after a choice | Markdown; `POST /game` once the task is `Completed/A` | `200` after at least 3 s (measured 5.16-5.35 s). 15 s later `Unclean()` is `""`, with the lot restored and no ledger row (measured 5 of 5 with the `ClearSceneWork` fix; without it, `500` and the game left `resetting`, 5 of 5) | — |

</intent-contract>

## Code Map

- **Changed** `src/OcuRush/Production/SceneProcess.cls`: the class doc (l.1-6: "takes no lock" becomes "takes the world lock only through `Engine.Choice.Apply`"), and `OnResponse` (l.49-53).
- **Changed** `src/OcuRush/Engine/Choice.cls`:
  - the class doc (l.1-5);
  - new public `Apply`, private `Facts` (the reads, shaped like `Composer.ExpiryFigures` l.101-137) and `Carry` (under the lock, shaped like `Record` l.134-164);
  - new public pure `Effects`;
  - new parameter `GATEWAY`;
  - `Verdict` (l.59-67);
  - `Look` (l.97-125) also keeps the chosen option's `outcome`, and `Answer` (l.83-92) passes it to `DecisionView`.

  The look reuses `Look`'s SQL style. Facts read nothing when the option has no effects.
- **Changed** `src/OcuRush/Engine/EffectVerb.cls` (the contract and the helpers), and `Engine/Effect/SellLot.cls` and `WriteOffLot.cls` (`Lines`; replace "The ledger accounting is added with the apply contract" with the lines they write).
- **Changed** `src/OcuRush/Engine/Composer.cls`: extract the cost loop of `ExpiryFigures` (l.116-125) into a public, pure `PartCost(lines, Output quantity, Output value) As %Boolean`. `ExpiryFigures` calls it, so its error text stays the same.
- **Changed** `src/OcuRush/Product/World.cls`: `InsertLedger` after `InsertEvent` (l.19-56, the model), and the class doc (l.1-6).
- **Changed** `src/OcuRush/Product/Analysis.cls`:
  - `ReportAction`, using the capture of `StampAnalyses` (l.22);
  - `ClearSceneWork` (l.89-120): the delete at l.102-106 becomes "delete; on error, fail only if `%ExistsId` still finds the row", and its doc says why.
- **Changed** `src/OcuRush/Engine/Advance.cls`: `Refusal` l.338, and its docs at l.13-14 and l.317.
- **Changed** `src/OcuRush/Engine/State.cls`: `DecisionView` (l.58-65), `Scene` l.127 (passes the option's outcome), the `Phase` doc (l.67-72) and the class doc (l.6-8).
- **Changed** `src/OcuRush/Store/Scene.cls`: the doc of the class (l.1-6) and of `Status` (l.28) gain `applied`.
- **Changed** `tests/contract/state-shape.json`: the scene `status` enum (l.84-87) gains `applied`.
- **Changed** `docs/api.md`, as planned under Design Notes, "Public text":
  - l.12 (the choice route);
  - l.22 (Answers `decision`);
  - l.34 (`day-in-play`);
  - l.67-71 (phases);
  - l.80-82 (scene `status`, `decision`).
- **Unchanged:**
  - `Product/Security.cls` `ENGINEGRANTS` (the route writes nothing new, and the scene process runs as the production's user, which wrote both `SC_Data` tables and the store on `ocr-2-6b-measure`);
  - `Engine/ResetRegistry.cls`;
  - `Install/*`;
  - `Engine/Reset.cls` (its `ClearWork` calls the fixed `ClearSceneWork`).
- **Tests:**
  - **New** `src/OcuRush/Test/EffectRule.cls` (pure, extends `%UnitTest.TestCase` like `Test/ComposerRule.cls`).
  - **New** `src/OcuRush/Test/ChoiceApplied.cls` (extends `Test.ApiCase`; real HTTP plus direct `Apply` calls). It reads the product through `Dataset.GetRecord` and `ListRecords("rushledgers", …, {sceneId})`, since tests may not use SQL on `SC_` tables (`Test.Boundary`). Its waits are `Hang` loops, and its route timings come from `ApiCase.Send`'s `ms`.
  - **Changed** `Test/GameCase.cls` `InsertDecision` (l.237-243): it gains `optionId = "test"` and `sent = 0` (extended, not copied).
  - **Changed** `Test/Choice.cls`:
    - the class doc (l.1-10);
    - `WaitCompleted` (l.74) also waits, within the same 8 s, until `WaitingProcessCount()` is 0;
    - `TestAChoiceIsAcceptedAtOnce…` (l.121-170): within 1 s the task is `Completed/B` (the process end leaves the 1 s loop); the stored row is `…|applied|awaiting`; after the 7 s loop the process has ended;
    - `TestTheSameOptionAgain…` (l.174-198): compare `decision.option`. Once the state shows `applied`, the same option answers `202` with the applied decision, and another answers `409 choice-made`;
    - `AssertCached` (l.197-204) and `TestTheStateShows…` (l.210-243): no "still ready". The 6 s read shows the scene and decision `applied` with the outcome. The product list says `closed`; `confirmed` and `repaired` read `closed` live; `actionError` stays the cached `workflow`;
    - `TestAResetAHundredMilliseconds…` (l.389-412): the doc says that the first option has effects and that the new game must answer `200`.
  - **Changed** `Test/ChoiceRule.cls` (l.16-37): `Verdict` rows for `applied`, and a new test for `DecisionView`.
  - **Changed** `Test/StateRule.cls`:
    - `TestThePhaseOfEachGameAndSceneState` (l.38-62): rows `applied` → `outcome`, last day → `seasonEnd`, `ready`+`applied` → `scenes`, `applied`+`raised` → `dayStart`;
    - l.80: five scene statuses.
  - **Changed** `Test/Boundary.cls`:
    - l.656 (the issue-object scan): also `OcuRush.Engine.Choice`, `OcuRush.Engine.EffectVerb`, `OcuRush.Engine.Effect.SellLot` and `WriteOffLot`;
    - the docs of `TestTheSceneProcessTakesNoLock` (l.666-670) and `TestTheProductionHostsOpenNoTransaction` (l.687-691): the scene process's lock and transaction are `Engine.Choice.Apply`'s.
  - **Changed** `Test/World.cls`:
    - `TestNoProductReadRunsUnderTheLock` (l.545-547): four writes, adding `InsertLedger` / `Inserts SC_Data.RushLedger`;
    - `TestTheWorldWritesRefuseWhatTheyShouldNot` (l.443): the ledger guards.
  - **Changed** `Test/ProductMemberMap.cls`: `World|M` (l.29) adds `InsertLedger`, `Analysis|M` (l.33) adds `ReportAction`, and the totals (l.83-84) become 70 methods and 21 parameters. Update the docs (l.1-12, l.60-62).
  - `Test/Reset.cls` l.488: no code change (`Carry` is a seventh locked region). The scan forbids product classes, REST and cubes in it.
- **Reuse:**
  - `Test.ApiCase` `ReadyScene`, `Choose`, `Read`, `AssertFits`, `AdvanceDay` and `Post`;
  - `Test.Choice`'s `Requests`, `FirstTask` and `WaitCompleted` (call them as class methods, or move them up into `ApiCase` if a second class needs them, not a copy);
  - the SQL mark `resetting` of `Test/State.cls:183-210`;
  - `Analysis.Tasks()` and `WaitingProcessCount()`.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Product/World.cls` and `Product/Analysis.cls`: `InsertLedger` (e), `ReportAction` (f), and the `ClearSceneWork` fix (g) (AD-1, AD-5).
- `src/OcuRush/Engine/Composer.cls`, `EffectVerb.cls`, `Effect/SellLot.cls`, `Effect/WriteOffLot.cls`: `PartCost` and the apply contract (AD-6, AD-16 verbs).
- `src/OcuRush/Engine/Choice.cls`: `Apply`, `Facts`, `Effects`, `Carry`, the `Verdict` and `Look` changes (AD-2, AD-3, AD-5, Concurrency).
- `src/OcuRush/Production/SceneProcess.cls`: `OnResponse` (AD-1 (f), AD-2).
- `src/OcuRush/Engine/Advance.cls`, `Engine/State.cls`, `Store/Scene.cls`: the day gate, the outcome and the docs (AD-3, AD-16, AD-9).
- `tests/contract/state-shape.json` and `docs/api.md`: the contract (AD-9, Public text).
- Shared surfaces (see Verification): update every listed test, then search `src/OcuRush/Test`, `ci/` and `tests/` for each surface and update every assertion of its old shape.
- `src/OcuRush/Test/EffectRule.cls` (pure):
  - `TestEachVerbTakesItsShareRoundedHalfUpAndNoMoreThanIsLeft`;
  - `TestEachVerbWritesItsLedgerLines` (the fixture's numbers: 9922.00, 5953.20, 4961.00, from `value` 9,922.00 over 1,804 units);
  - `TestTheEffectsOfAnOptionTakeInTurnFromWhatIsLeft` (two effects in a row; no effects; an unknown verb is an error naming it);
  - `TestThePartCostCountsOnlyLinesAboveZero`.
- `src/OcuRush/Test/ChoiceApplied.cls`:
  - `TestAChoiceIsCarriedOutAndShownAppliedWithinTwoSeconds` (matrix "Markdown");
  - `TestTheNextDayReflectsTheChoice` (matrix "Write off half", "Next day");
  - `TestEffectWorkThatIsStaleResettingOrMismatchedChangesNothing` (matrix "Stale run", "Resetting", "Wrong letter", then the same `Apply` with the current run applies, as a positive control).

  Every state read is checked with `AssertFits`, and every test waits for its scene process to end.
- `src/OcuRush/Test/ChoiceRule.cls`: `TestTheDecisionShowsItsOutcomeOnlyOnceApplied`.

**Acceptance Criteria:**
- AC 1 (AD-3, AD-1 (e), AD-17, DW-14): Given a ready scene, when `POST /ocurush/api/scenes/<id>/choice` chooses `whole-lot-markdown`, then within 2 s of the click `GET /state` shows the scene `applied`, the decision `applied` with its outcome text and the phase `outcome`, and the reply fits the shape. The product holds the lot at 0, and `RushLedger` holds the `stock` (−1,804, −9922.00) and `sales` (+5953.20) rows with the run, the day, the scene, the option and the verb (`TestAChoiceIsCarriedOutAndShownAppliedWithinTwoSeconds`; `Test.EffectRule`).
- AC 2 (Integration, Rule 1; AD-1 (f), AD-2): Given that choice, when the product completes the workflow, then the scene process consumes `Engine.Choice.Apply` and then `Analysis.ReportAction`. Within 8 s of the click the completion has answered `200`, the scene process has ended and the product's issue list says `closed`, while `GET /state` still shows the cached `workflow` (the same test).
- AC 3 (DW-72, AD-16): Given an applied choice of `whole-lot-donate`, when `POST /day/advance` is sent, then it answers `200` with day 2, the product's lot holds 902 (not 1,804), and the day-1 ledger row (−902, −4961.00) is listed (`TestTheNextDayReflectsTheChoice`).
- AC 4 (AD-5): Given a pending decision that nothing completes, when `Apply` runs with an earlier run or while the game is `resetting`, then the refusal is `stale-run` or `resetting`, and the lot, the ledger, the decision and the scene are unchanged. A mismatched letter is an error that writes nothing, and the same call with the current run applies (`TestEffectWorkThatIsStaleResettingOrMismatchedChangesNothing`).
- AC 5 (AD-5, the 2.6 reset test with effects): Given a markdown choice whose completion is under way, when `POST /game` is sent, then it answers `200` after at least 3 s, and 15 s later `Unclean()` is `""` (`Test.Choice:TestAResetAHundredMillisecondsAfterAChoiceLeavesTheStartingFingerprint`).
- AC 6 (AD-3): Given an applied choice, when the same option is posted, then `202` with the applied decision; another option gets `409 choice-made` (`Test.Choice:TestTheSameOptionAgainIsAcceptedAndAnotherIsRefused`; `Test.ChoiceRule`).
- AC 7 (contract, static): Given the tree, when `Test.StateRule`, `Test.ChoiceRule`, `Test.Boundary`, `Test.Reset`, `Test.World`, `Test.ResetRegistry`, `Test.ProductMemberMap`, `Test.Clock`, `Test.ContentVocabulary` and `Test.WebApps` run, then they pass. That is:
  - the shape file has five scene statuses;
  - the letters stay (a) to (j), with `InsertLedger` (e) declared in the registry and `ReportAction` (f);
  - no product call sits in the `Carry` region;
  - the scene process and the classes it calls open no issue object;
  - the engine role's access is unchanged.

  `docs/api.md` claims only what the server does (manual check).

### Review Findings

Code review, 2026-12-04. Four layers ran at full-opus: blind 9 findings, edge 3, verification gap 4 plus 3 other, acceptance 8. Result: 0 decision-needed, 7 patch (all applied), 4 defer and 14 rejected. No high.

- [x] [Review][Patch] (medium) The lock-release assertion could not fail. `WorldLock.Take` is a re-entrant `Lock +` in the same process, and test teardown releases any leak. `ChoiceApplied` now asserts `'WorldLock.Held()` after every direct `Apply`: each refusal, the error, the apply and the repeat. [src/OcuRush/Test/ChoiceApplied.cls:163,222] (verification-gap)
- [x] [Review][Patch] (medium) `ReadUntilApplied` stopped on the scene's `applied`, which is the transaction's first status write, and the test then read the decision from the same answer. It now also waits for the decision `applied`, the last write, because IRIS SQL reads uncommitted rows. [src/OcuRush/Test/ApiCase.cls:175] (blind-hunter+acceptance-auditor)
- [x] [Review][Patch] (low) The AD-2 scan's count `> 30` still held with the four new classes left out, since the old four hold 32 methods. It is now `> 50` (55 are scanned). [src/OcuRush/Test/Boundary.cls:659] (verification-gap)
- [x] [Review][Patch] (low) `SceneResponse`'s refused and part-way tests passed against an `OnResponse` that never reaches `Apply`. Both now assert that the scene's call log gained the three facts reads. [src/OcuRush/Test/SceneResponse.cls] (verification-gap)
- [x] [Review][Patch] (low) `Test.Choice.WaitCompleted` takes a `rounds` parameter. `TestTheSameOptionAgain…` calls it with 70 rounds in place of a copied loop (Rule 2), and its two unasserted callers now assert it. [src/OcuRush/Test/Choice.cls:77,209,342,476] (edge-case-hunter+blind-hunter)
- [x] [Review][Patch] (low) `InsertLedger`'s whole-run check had no refusal row. One was added to `World:TestTheWorldWritesRefuseWhatTheyShouldNot`. [src/OcuRush/Test/World.cls:485] (blind-hunter)
- [x] [Review][Patch] (low) Three doc comments were stale. `OnResponse` now says "about 5 seconds and sometimes 10", and the docs of `EffectRule.BASE` and of `ChoiceApplied.MARKDOWN` and `DONATE` were corrected. [src/OcuRush/Production/SceneProcess.cls:54, src/OcuRush/Test/EffectRule.cls:20, src/OcuRush/Test/ChoiceApplied.cls:14-18] (blind-hunter)
- [x] [Review][Defer] (medium, unverified) The `OcuRush Scene` pool is max(3, maxScenesPerDay + 1), 4 on the fixture. `OnResponse` now holds a pool job for 5-10 s in `ReportAction`, so quick choices on consecutive days could delay `applied` (inference). [src/OcuRush/Production/SceneProcess.cls:63] — deferred: DW-85, routed to 2-7. 2.7's AD-17 timing test (every decision `applied` within 2 s of its click) settles it.
- [x] [Review][Defer] (low) `docs/api.md` has text beyond U-30's ruled wording. The `not-ready` row (l.40) still says "the scene is not `ready`", although an `applied` scene with a decision answers `202` or `409 choice-made`. The implement review also reworded two sentences (the `POST /game` wait and the repeated choice), both measured true. [docs/api.md:10,12,40] — deferred: DW-87, decision-pending as a veto-window public-text item. The recommended l.40 wording is "the scene is neither `ready` nor `applied`".
- [x] [Review][Defer] (low) No test shows `OnResponse` returning `ReportAction`'s error. [src/OcuRush/Production/SceneProcess.cls:63] — deferred: DW-86, closed wontfix-accepted, with reopen_if = 2.6c stages an issue in `workflow action error`. (verification-gap+blind-hunter)
- [x] [Review][Defer] (medium) AD-5 says "refused, logged", but `Apply`'s refusals are silent. [src/OcuRush/Engine/Choice.cls:188] — deferred: DW-68 is escalated to the owner and already holds the 2.6b occurrence. (acceptance-auditor)

Rejected:
- (edge 1, false) `ClassOf` maps a malformed verb to a real class. `Content.Loader` rejects any verb outside the closed vocabulary (`Loader.cls:573`), and `Apply` reads effects only from the loader's accepted copy.
- (edge 2, false) A lot reads 0 before the lock but holds units at commit. A game's lots only lose units (packing and choices). Arrivals insert new lots, and a reset that restores lots is refused under the lock.
- (blind 3, by-design) The docs do not say what happens when a choice is not carried out. 2.6c owns that surface (the 15 s rule and the repair), and U-30 ruled the route's wording.
- (blind 4 and acceptance 2, false) "A reset in the 10 s keep window is unmeasured." It was measured in review on `ocr-2-6b-cr`: a keep choice, then `POST /game` once the task read `Completed/C`. In 6 of 6 runs the answer was `200`: five in 5.04-5.39 s and one in 10.28 s. `Unclean()` read `""` 15 s later each time.
- (blind 5b, false) `InsertLedger`'s doc opens "Exception (e), the day's world writes", which is AD-1's own name for letter (e).
- (blind 5c, low) `SetLotQuantity`'s error says "the plan took it from" when `Carry` calls it. `World:TestALotChangedSincePlanningFailsTheStep` (2.4b) pins that text. A rewording failed that test in review and was reverted.
- (blind 6) The spec's counts read 327, not 330. The fix would edit the spec. The full gate was re-run in review instead (see Verification): 330 declared and 330 passed.
- (blind 8a, low) `WaitCompleted` counts every waiting scene process. The fixture has one scene a day, and `TestTheNextDayReflectsTheChoice` does not call it. A per-scene count would add a query for no current caller.
- (acceptance 1, product side, wontfix-theoretical) `/state` can show the scene `applied` microseconds before the decision commits. A rollback after the scene's update needs the decision's update to fail on a decision checked `pending` under the same lock. It becomes real if 4.1's page keys on the scene status and such a rollback is observed.
- (acceptance 5, false) `Refusal` checks the scene's `Day`, not the decision's. `Accept` records a decision only for a scene of the game's day, so the two are equal.
- (acceptance 6) `Seen` also refuses a missing scene and errors on a missing option before the lock. Neither writes anything, and the authoritative checks stay under the lock.
- (acceptance 7, low) AC 2's 8 s window starts after the `applied` read, about a second after the click at most. The completion was measured at 5.0-5.2 s, so the bound holds with margin.
- (acceptance 8 and verification other, false) `deferred: []` and DW-84 still `open`. The lead harvested both deferrals (DW-84 and a DW-52 occurrence), and DW-84 is adjudicated after code review.
- (verification other, test count) Same as blind 6.

## Spec Change Log

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 26 findings from four layers (rows below group findings with one root cause; ids name the layer's numbered findings) — high 0; patched 4 entries, deferred 2 (one maybe-false), the rest rejected
- findings:
  - `[medium]` `[reject]` (Blind 1, Edge 1) An error from `Apply` leaves the scene `ready` and the day blocked — Design Notes decision 9 and the Boundaries section make this the spec'd safe side; 2.6c's 15 s rule fails a decision still `pending` (Consumed-by). Spec-bound, closed `by-design`.
  - `[medium]` `[reject]` (Blind 2, Edge 6) No retry when `ReportAction` fails after the commit — the repair that re-reports is 2.6c (Consumed-by); the intent excludes it. Spec-bound.
  - `[medium]` `[patch]` (Blind 3, Gap 1) Rollback, lock release and conditional lot write of `Carry` untested — added `ChoiceApplied:TestAnErrorPartWayThroughTheEffectsRollsEverythingBack` with `Test.ChoiceStepDouble` and `Test.LedgerGatewayDouble`; mutation recorded and red.
  - `[low]` `[reject]` (Blind 4, Gap 5) No test for non-`expiry` effects, no-cost part — the fixture has only the `expiry` scene; 3.2/3.3 add the kinds and extend `Facts` (Consumed-by). Not worth a fixture now.
  - `[low]` `[patch]` (Blind 5, Edge 8, Edge 9) The docs said a new game waits "within about 5 seconds" and the repeat answers "the same" — measured: the action status sometimes returns after 10 s (keep option), and the repeat answers the decision as it then stands. Fixed `docs/api.md` (two sentences) and two doc comments in `Product/Analysis.cls`.
  - `[low]` `[reject]` (Blind 6) Timing-dependent assertions — the 5.0 to 5.2 s completion of an effect option was measured 12 of 12; the asserted state (the process still waits right after `applied`) holds with a 5 s margin.
  - `[low]` `[reject]` (Blind 7) The `real.issue` cached-copy rule is not in the docs — the doc already says `productStatus` stays `awaiting` and the class doc names the cache; the finding's other half (class doc wording) is accurate as written.
  - `[low]` `[reject]` (Blind 8) `outcome` shows "" if the option is missing from the stored view — the stored view is what the choice was accepted against, so the miss is unreachable.
  - `[low]` `[reject]` (Edge 2) A reset between `Seen` and `Facts` makes `Apply` error instead of refuse — the reset clears the work anyway and nothing is written or reported; an error text in a log is the only effect.
  - `[low]` `[reject]` (Edge 3) A verb class that does not override `Lines` leaves units unset — `Lines` is abstract and `ClassOf` only names compiled verb classes; theoretical.
  - `[low]` `[reject]` (Edge 4) Fractional lot quantity or a share outside 1-100 — the content loader checks shares and the product's quantities are whole; theoretical.
  - `[low]` `[reject]` (Edge 5) More than 1,000 purchase order lines for a part — the one-page read follows `Composer.ExpiryFigures` and the spec says one page.
  - `[maybe-false]` `[defer]` (Edge 7) A reset may fail if a scene process outlasts the deletion's wait (10 s keep case) — unverified; recorded in `deferred:` with what would settle it.
  - `[medium]` `[patch]` (Gap 2) The locked `not-ready` refusals have no test — added two rows (scene `failed`, game on another day) to `TestEffectWork…`; mutation recorded and red.
  - `[medium]` `[defer]` (Gap 3) `OnResponse`'s report-only-after-applied branches are unobserved — recorded in `deferred:`.
  - `[low]` `[reject]` (Gap 4) The "row still there" half of the `ClearSceneWork` fix has no test — a deletion that fails with the row remaining cannot be staged deterministically.
  - `[low]` `[patch]` (Gap 6) The `InsertLedger` refusals have no positive control — added an accepted baseline line to `World:TestTheWorldWritesRefuseWhatTheyShouldNot`; mutation recorded and red.
  - `[low]` `[reject]` (Gap 7, Gap other 1, other 2, mutation lines for AC 7 and AC 4 remainder) Duplicate waits, wasted pre-lock reads, a defensive duplicate stale-run label, and partial mutation coverage inside AC 4 and AC 7 — the assertions are harmless or still caught by the cited tests.
  - `[low]` `[reject]` (Intent auditor) Descriptive report: the diff exercises the surfaces the intent names; the test-file-per-row differences and the 10 s keep case are covered above.

## Design Notes

**Governing ADs:**
- AD-3: `applied` set only by the scene process after the effects; the issue cache while `awaiting`; the day gate.
- AD-2: the scene process takes the world lock only to apply effects and never opens the issue object before `WorkflowActionStatus`.
- AD-1, as written:
  - (e): `InsertLedger`, and the reuse of `SetLotQuantity`;
  - (f): `ReportAction`;
  - (g): the `ClearSceneWork` fix;
  - no new letter.
- AD-5: the run on the effect work and the refusal under the lock; the reset with effects.
- AD-6 and AD-16: one class per verb, and the vocabulary unchanged.
- AD-9: the shape enum and the docs.
- AD-13 and "Player-request privileges": no new grant.
- AD-17: a 2 s test bound for `applied`, against the 0.5 s target.
- AD-19: no clock read; the game date comes from `Clock.Today()`.

Conventions: Concurrency (no product call under the lock, re-read under the lock), Custom objects (`RushLedger` shape), World step (the `GATEWAY` indirection), Product defects (`SQLCODE`, the logical date, the measured 5 s and `WorkflowActionStatus` facts), Output (capture), Public text.

**Measured while planning** (on the throwaway `ocr-2-6b-measure`, 2026-12-04, built from HEAD and started and removed by this stage; the dev slot was not used). Scratch copies were loaded on the stack only: `SceneProcess.OnResponse`, an apply class shaped as planned, `Advance.Refusal` and `Analysis.ClearSceneWork`.
- **Click to applied.** Over HTTP, from the `POST` until a `GET /state` (polled every 10 ms) showed `applied`: 67, 73, 125, 154 and 161 ms warm, and 417 ms for the first choice after a production restart (inference: the first load of the classes). In the engine, from `OnResponse` to the commit took 24-26 ms warm (102 ms cold): the three product reads take about 24 ms during the completion, and the locked writes under 1 ms. The 0.5 s target holds, so DW-14 needs no escalation.
- **Action status.** `WorkflowActionStatus(uid, OK)` called after the commit returned 5.00-5.50 s after `OnResponse` started (it waits for the completion). The issue was then `closed`, and the process ended about 0.1 s later. The task stayed `Completed/<letter>`.
- **Uncommitted reads.** With the decision written before the scene, one `GET /state` showed the decision `applied` and the scene still `ready`: IRIS SQL reads uncommitted rows. So the decision is the last write.
- **Reset after a choice.**
  - Without the fix: `ClearSceneWork`'s `%DeleteId` of the process running `OnResponse` waits until the process ends (about 5 s while the action status waits), then fails with `ERROR #5810` (Object to Delete not found). The new game answered `500` and left the game `resetting`: 3 of 3 over HTTP and 2 of 2 in the engine, including one run where the apply was refused under the lock as stale (`resetting`, run 17 against 16).
  - With the fix (a deletion that fails on a gone row counts as cleared): new games 62, 107, 114, 307 and 317 ms after the click answered OK in 0.35-5.35 s, and 15 s later the fingerprint was the starting one, with no decision, scene or ledger row and no waiting process or task (5 of 5).
- **Next day.** An advance right after `applied`, while the action status still waited, answered day 2 in 385 ms. Another, after the process ended, took 198-202 ms. The lot stayed at its chosen quantity on day 2 (902 or 0); packing never takes from it (short-dated).
- **Data API.** `rushledgers?sceneId=<id>` lists the scene's rows. `gameDate` reads back as a `$Horolog` number, and the product fills `recordCreatedTime`.
- **Privileges.** The scene process (the production's user) wrote `SC_Data.ProductInventory`, `SC_Data.RushLedger` and the store with no grant added.

**Decided in-stage (small, reversible, inside this story):**
1. The choice is carried out by `Engine.Choice.Apply`, so one engine class accepts a choice and carries it out. The scene process stays a thin host. The engine already holds a locked region (`Record`).
2. The facts are read before the lock, and the writes happen under it. The lot write is conditional (`SetLotQuantity` with `before`), so a lot changed since the read fails the step and rolls it back. The facts are read only when the option has effects.
3. Every check that matters is made under the lock (AD-5's authoritative refusal). Before the lock, only a missing decision and a wrong letter are checked, so the stale-run test pins the locked check.
4. A share is a percentage of the lot's quantity when the choice is applied, rounded half up exactly. Each effect takes from what is left, and 0 units writes nothing.
5. `price` is a percentage of the part's unit cost, the rule of the scene's `value` figure (`Composer.PartCost`). The product has no unit price (measured, epic context).
6. The ledger lines are listed under "For the lead's ruling".
7. The decision is the last write (measured above).
8. Refusals are silent (status OK, nothing written), like the scene process's and `OcuRush Choice`'s exits (DW-68, with the owner).
9. After an apply error, no action status is reported. The issue stays at `workflow action triggered`, where a later report still works (measured in 2.6), while one in `workflow action error` can never be repaired (2.6 measurement). 2.6c's 15 s rule and repair take it from there. This is the safe, reversible side.
10. The action status is reported only for an applied decision, after the commit and outside the lock, from the scene process (AD-1 (f), AD-2). It blocks the process job for about 5 s; the pool is 4 on the fixture.
11. `outcome` is the chosen option's composed outcome text, a string, while `applied`. Figures belong to the board (3.4).
12. The scene status `applied` is a fifth value. Phase code needs no change, and `Verdict` treats `applied` like `ready` for `same` and `choice-made`.
13. The `ClearSceneWork` fix is in this story's footprint, because 2.6b's `OnResponse` is what makes the race common (measured).
14. The (e) writes go through `$ClassMethod(..#GATEWAY, …)`, as `Engine.World.Apply` does. This keeps product class names out of the locked region for `Test.Reset`'s scan and lets a test swap the gateway.

**Lead rulings (2026-12-04, unattended, veto window — inbox U-30):** accepted as planned: the ledger row format (a `stock` line per verb, plus a `sales` line for `sell-lot`; uid `<sceneId>-L<n>`; payload lot, item, share and price), the new scene status `applied`, and the `docs/api.md` wording for `applied`, the outcome, the phases, `day-in-play` and the choice route. The reset fix in `Analysis.ClearSceneWork` (a process that disappeared during the wait counts as cleared) is in scope. The Product defects sentence is written into the spine. DW-68 gets an occurrence.

**For the lead's ruling (veto window; plan written as recommended):**
- **Stored-data format, the `RushLedger` lines** (the object's attributes are unchanged):
  - For every verb, an `account` `stock` line with signed `units` (−n) and `amount` (−n × unit cost, to cents).
  - For `sell-lot`, a second line, `sales`: `units` null and `amount` +n × unit cost × price %.
  - `verb` is the verb; `payload` is `{lot, item, share[, price]}`; `uid` is `<sceneId>-L<n>`.
  - So the ledger's units sum is the stock change, and its dollars are the change in value at cost plus revenue. For the fixture: markdown −3,968.80 net, write off half −4,961.00, keep 0.
  - Alternative: one line per effect (`sales` +revenue, or `write-off` −cost). That is simpler, but it hides the stock at cost that a markdown gives up.
- **Stored-data format:** the `Store.Scene` status value `applied`.
- **Public text, `docs/api.md`** (US English, plain words):
  - Routes table, the choice route: append "A moment later the server carries the choice out on the warehouse, and the scene and its decision then read `applied` in the state."
  - Answers l.22: unchanged (a choice just made is still answered `pending`).
  - `day-in-play`: "`POST /day/advance` while a scene of the day has neither been carried out (`applied`) nor `failed`."
  - Phase `scenes`: "… and at least one scene is `ready` (waiting for a choice)." Phase `outcome` and `seasonEnd`: "every scene of it `applied` or `failed`, or it has none".
  - A scene, `status`: "`raising`, `raised`, `ready`, `applied` or `failed`" and "`applied` once the choice made for it has been carried out."
  - A scene, `decision`: replace "In this version a decision stays `pending`: the server records and sends a choice but does not carry it out yet." with "Once the server has carried the choice out on the warehouse, `status` is `applied` and `outcome` is the chosen option's outcome in plain words; until then `outcome` is `null`. In this version `productStatus` stays `awaiting`."
- Stated for the record, not new: no grant, role, resource, registry entry, custom-object attribute or AD letter.

**For the lead (Rule 20, Rule 17):**
- Spine "Product defects" (recommended): "Measured (Story 2.6b): a reset's deletion of a scene process waits while the process runs (its `OnResponse`, up to the completion's 5 s) and then finds it gone; IRIS SQL reads see uncommitted rows, so a transaction's last write is the one a reader keys on."
- DW-68: a new occurrence, `Engine.Choice.Apply`'s silent refusals (`stale-run`, `resetting`, `no-decision`, `not-ready`).

**Ledger (Rule 17):**
- DW-14 is addressed: the test bound is AD-17's 2 s (AC 1). Click to `applied` shown was measured at 67-161 ms warm against the 0.5 s product target, so no escalation is needed, and the target is untouched. The implement stage records its own measurement in Verification.
- DW-72 is addressed: `Refusal` releases the day on `applied` (AC 3, and AD-3's "every live scene of the day `applied`").

**Integration ACs (Rule 1):** AC 2. The chain runs `Api.Game` → `Engine.Choice.Accept` → `OcuRush Entry` → `OcuRush Choice` → the product → `SceneProcess.OnResponse` → `Engine.Choice.Apply` (`Effect.*` verbs, `Product.World` (e)) → `Analysis.ReportAction` (f) → the product closes the issue. It is observed through `GET /state`, the product's data API (lot, `rushledgers`, issues) and the call log, all against a real instance.

**Consumed-by:**
- 2.6c: `OcuRush Choice` polls the issue after the action status; the repair re-reports through `Analysis.ReportAction` from another job; the 15 s rule fails a decision still `pending` after an apply error.
- 2.7: the play-through asserts `applied`, reports effect errors, plays every option, and plays all three days with real choices.
- 3.2 and 3.3: new verbs implement `EffectVerb.Lines` and add their kind's facts to `Choice.Facts`.
- 3.4: the board reads the `RushLedger` lines through the ledger cube's KPIs.
- 4.1: the page polls until `applied` and shows `outcome`.

**Consumes:**
- `Engine.Choice` (`Look`, `DecisionView`) and `Store.Decision` and `Store.Scene` (2.6);
- `WorldLock`, `Reset.Run` and `InProgress`, `Clock.Today` and `Season.Active.Copy`;
- `Product.Dataset` (`GetRecord`, `ListRecords`) and `Product.World.SetLotQuantity`;
- `Composer` (the cost rule);
- `SceneProcess` (`IssueUid`, `SceneId`, `Run`);
- `Analysis.ClearSceneWork` (through reset);
- `Test.ApiCase`, `Test.GameCase` and `Test.Choice`'s helpers, and `Test.Shape`.

**Extend, don't copy (Rule 2):**
- `Apply`, `Carry` and `Look` live in `Engine.Choice`. `Carry` follows `Record`'s lock shape, and the facts reads follow `Composer.ExpiryFigures`.
- The cost loop moves into `Composer.PartCost`, which the composer and the effects share.
- `InsertLedger` follows `InsertEvent`, and `ReportAction` follows `StampAnalyses`' capture.
- The verbs share `EffectVerb.Units`, `Dollars` and `ClassOf`.
- `GameCase.InsertDecision` gains parameters.
- `Test.ContentVocabulary.Pascal` stays a copy on purpose: it is the test's independent oracle for `EffectVerb.ClassOf`.

**Implement-stage notes (small decisions, inside this story):**
- `EffectVerb` also holds `PACKAGE`, `Payload` and `Line`, which both verbs share (the lot, part and share payload, and the line object), so neither verb repeats them (Rule 2). `ClassOf` throws a status for a verb with no compiled class, and `Choice.Effects` returns it.
- `Choice` also holds the private `Seen` (the no-lock look), `Refusal` (the checks under the lock), `Holds` and `MarkApplied`. `Carry` marks the scene, then the decision, by one SQL `UPDATE` each that must change exactly one row, so no object this process may hold goes stale.
- `Look` keeps the outcome of the decision's own option, so `same` answers the applied decision with its outcome.
- An option with no effect calls `ReportAction` about a millisecond after `OnResponse` starts. Measured on the throwaway stack: in roughly half of the runs the product returned the action status 10 s after the choice, not 5 s, and the scene process ended then. The issue still closed, and the decision and scene were `applied` at once. An option with an effect never did this (12 of 12 runs ended at 5.0 to 5.2 s; its three reads add 25 to 40 ms before the call). `Test.Choice:TestTheSameOptionAgain…` chooses the keep option and so waits up to 14 s for the process to end. 2.6c's 20 s polling window holds both.
- `Test.Choice:TestTheStateShowsThePendingDecision…` is renamed `TestTheStateShowsTheAppliedDecision…` (same test count); `ApiCase.ReadUntilApplied` is the shared wait for `applied`.
- The declared `Test*` count is 327: 318, `EffectRule` 4, `ChoiceApplied` 4 (one added in review) and one `ChoiceRule` test.

**Size.** One implement pass, about 2.6's size or less:
- no new source class;
- eleven changed source files, the shape file and the docs;
- two new test classes (7 tests) and one new `ChoiceRule` test;
- about eight changed test files.

## Verification

Run every command from `/Users/jbrandt/git/contests/contest-50/OcuRush`. Each runs in the foreground with `timeout: 600000`, one test class or batch per call, and finishes in under 150 s. At most two `ocr-*` projects exist at once. State-changing work runs only on `ocr-2-6b-*` stacks, never on the dev slot. If the harness moves an image build to the background, do not start a second build: wait for it in short foreground checks, never with `Monitor`.

**Commands:**
- (once per source change, before `up`) In a call of its own: `OCURUSH_WEB_PORT= OCURUSH_PROFILE=test docker compose -f docker-compose.yml -p ocr-2-6b-<purpose> build`. Then (loop) `bash ci/stack.sh up 2-6b <purpose>`. Expected: `project=ocr-2-6b-<purpose>`.
- (loop) On `ocr-2-6b-dev`, after a class change: `docker compose -f docker-compose.yml -p ocr-2-6b-dev cp <file> iris:/opt/ocurush/<same path>` and `$SYSTEM.OBJ.Load(<path>,"ck")`. After a change to the shape file, use the same `cp` into `/opt/ocurush/tests/contract/`. After a change to `SceneProcess`, `Engine.Choice`, a verb or `Analysis`, run `Do ##class(OcuRush.Product.Production).RestartProduction()` once, because a running job keeps the old code.
- (loop) One class per call: `EffectRule`, `ChoiceRule`, `StateRule`, `ChoiceApplied`, `Choice`, `World`, `Boundary`, `Reset`, `ResetRegistry`, `ProductMemberMap`, `Clock`, `ContentVocabulary`, `Scene` and `WebApps`, each under `OcuRush.Test.`:

  `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:OcuRush.Test.<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-2-6b-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'`

  Expected: each method `passed`. Timings: `ChoiceApplied` about 35 s (inference: three games, two waits for the 5 s action status). `Choice` about 85 s (2.6 measured 72-75 s, plus up to 1 s a test for the process end).
- (once) `bash ci/stack.sh down ocr-2-6b-dev`. Then the shell suite, one file per call: `bash tests/ci/<name>.test.sh` for each of `build`, `gate`, `repo`, `stack`, `unit-test` and `workflow`. Then `OCR_STORY_KEY=2-6b bash ci/install-test.sh` in its own call. Expected: no `FAIL` line, and every script exits 0.
- (once) The unit gate on a fresh stack `ocr-2-6b-f1`, built and started as above, one call per batch: `OCR_UNIT_STACK=ocr-2-6b-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh`. The batches:
  - B1 `Advance AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild`;
  - B2 `CustomCubes CustomObjects Gateway`;
  - B3a `Generator Installer Issues Kit ProductMemberMap Production Reset ResetRegistry SeasonActivation ServiceUser`;
  - B3b `Routes`;
  - B4 `Scene WebApps World WorldLock WorldPlan WorldRule`;
  - B5 `ChoiceHosts ChoiceRule EffectRule KpiRead State StateRule`;
  - B6 `Choice`;
  - B7 `ChoiceApplied`.

  Then `bash ci/stack.sh down ocr-2-6b-f1`. Expected: every batch passes, and the declared counts sum to 318 plus the new `Test*` methods (9): 327.
- (once) Hermeticity, on a second fresh stack `ocr-2-6b-f2`: run `Test.ChoiceApplied` and `Test.Choice` in reverse method order (a scratch copy with the methods renamed, loaded from the scratchpad; then the repo file loaded again). Expected: all pass, and after each class `SELECT COUNT(*) FROM OcuRush_Store.Decision` is 0 and `Analysis.WaitingProcessCount()` is 0.
- (once) Mutations (Rule 19), one per AC at least, each loaded from a scratchpad copy on `ocr-2-6b-dev` (with the production restarted after a host or engine change), observed red, then the repo file loaded again. Afterwards `git status --short`, `git diff --stat` and the md5 of every changed file are as they were. The implement stage records each one here as `mutation: <change> → <test red>`, at least these:
  - AC 1: `SellLot.Lines` drops the `sales` line;
  - AC 1: `Carry` skips the lot write;
  - AC 2: `OnResponse` skips `ReportAction` (the issue is not `closed`);
  - AC 3: `Refusal` keeps `'= "failed"` only;
  - AC 4: `Carry` drops its run check (the stale test applies);
  - AC 5: `ClearSceneWork` throws on a gone row (`POST /game` `500`);
  - AC 6: `Verdict` keeps `sceneStatus '= "ready"` → `not-ready`;
  - AC 7: `applied` taken out of the shape enum;
  - AC 7: a `Dataset` read moved into `Carry` (`Test.Reset` red).

**Shared surfaces:**
- the scene `status` enum (`Test.StateRule`, `Test.State`, the docs);
- `decision.outcome` and `DecisionView`'s callers (`Engine.State`, `Engine.Choice`, `Test.Choice.PendingDecision`);
- the day gate `day-in-play` (`Test.Advance`, `Test.Routes`; their doubles still hold a `ready` scene, so they stay green);
- every `Test.Choice` assertion that a chosen scene stays `ready` or `pending`, that the scene process ended within 1 s, or that the product says `workflow action triggered`;
- the `Product.World` member list (`Test.World`, `Test.ProductMemberMap`, `Test.ResetRegistry`);
- the `Product.Analysis` members (`Test.ProductMemberMap`);
- `Test.Boundary`'s scene process scans;
- `Test.Reset`'s locked-region count;
- the `SC_Data.RushLedger` rows and the lot quantity in the fingerprint (`Test.GameCase.Unclean`, every `GameCase` test);
- `GameCase.InsertDecision`'s callers (`Test.Choice`, `Test.ChoiceHosts`);
- the scene's `real.calls`, which gain the three facts reads after an effectful choice;
- the declared `Test*` count (327).

Every test added or changed passes on a fresh environment, in either order. A test that makes a real choice ends only once its scene process has ended (`WaitCompleted`), so no `OnResponse` outlives it.

**Manual checks:**
- `docs/api.md`: every phase, status and error matches the code. No sentence claims a confirmation, re-choice, board or score.
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-6b-*`.

**Recorded (implement stage).** Each mutation was loaded from a scratchpad copy on `ocr-2-6b-dev` (production restarted after a host or engine change), observed red, then the repo file loaded again. Afterwards `git status --short`, `git diff --stat` and the md5 of every changed file were as before.
- mutation: `SellLot.Lines` drops the `sales` line (AC 1) → `EffectRule:TestEachVerbWritesItsLedgerLines`, `EffectRule:TestTheEffectsOfAnOptionTakeInTurnFromWhatIsLeft`, `ChoiceApplied:TestAChoiceIsCarriedOutAndShownAppliedWithinTwoSeconds` and `…TestEffectWorkThatIsStaleResettingOrMismatchedChangesNothing`
- mutation: `Carry` skips the lot write (AC 1) → `ChoiceApplied:TestAChoiceIsCarriedOutAndShownAppliedWithinTwoSeconds` ("the product holds the lot at 0"), `…TestTheNextDayReflectsTheChoice` and `…TestEffectWork…`
- mutation: `OnResponse` skips `ReportAction` (AC 2) → `ChoiceApplied:TestAChoiceIsCarriedOutAndShownAppliedWithinTwoSeconds` ("the product's list says the issue is closed")
- mutation: `Refusal` keeps `'= "failed"` only (AC 3) → `ChoiceApplied:TestTheNextDayReflectsTheChoice` (the advance answers `409 day-in-play`)
- mutation: `Carry` drops its run check (AC 4) → `ChoiceApplied:TestEffectWorkThatIsStaleResettingOrMismatchedChangesNothing` ("it is refused stale-run"; the refusal becomes `no-decision`, since the decision check is keyed on the run too, so nothing is applied)
- mutation: `ClearSceneWork` fails on a gone row, not only on a row still there (AC 5) → `Choice:TestAResetAHundredMillisecondsAfterAChoiceLeavesTheStartingFingerprint` (`POST /game` answers `500`, the game is left `resetting`)
- mutation: `Verdict` keeps `sceneStatus '= "ready"` → `not-ready` (AC 6) → `ChoiceRule:TestTheVerdictOfEachSceneDecisionAndOption` and `Choice:TestTheSameOptionAgainIsAcceptedAndAnotherIsRefused`
- mutation: `applied` taken out of the shape enum (AC 7) → `StateRule:TestTheShapeFileUsesOnlyCheckedKeywordsAndTheArchitecturesEnums` and `ChoiceApplied:TestAChoiceIsCarriedOutAndShownAppliedWithinTwoSeconds` (the state does not fit)
- mutation: a `Dataset.GetRecord` call moved into `Carry` (AC 7) → `Reset:TestNoCallToTheProductRunsUnderTheWorldLock`
- mutation: `DecisionView` shows `outcome` whatever the status (outcome rule) → `ChoiceRule:TestTheDecisionShowsItsOutcomeOnlyOnceApplied`
- mutation: `EffectVerb.Units` without the `+ 50` (the half-up rule) → `EffectRule:TestEachVerbTakesItsShareRoundedHalfUpAndNoMoreThanIsLeft`
- mutation: `Composer.PartCost` counts lines of quantity 0 → `EffectRule:TestThePartCostCountsOnlyLinesAboveZero`
- mutation: `InsertLedger` drops its two-decimals check → `World:TestTheWorldWritesRefuseWhatTheyShouldNot`
- mutation (review pass, on `ocr-2-6b-rv`): `Carry`'s `Catch` does not roll back (`If tStarted Quit`) → `ChoiceApplied:TestAnErrorPartWayThroughTheEffectsRollsEverythingBack` (the lot and first ledger line stay, and a transaction is left open)
- mutation (review pass): `Refusal` without its two `not-ready` lines → `ChoiceApplied:TestEffectWorkThatIsStaleResettingOrMismatchedChangesNothing` (the not-ready rows)
- mutation (review pass): `InsertLedger` refuses every line → `World:TestTheWorldWritesRefuseWhatTheyShouldNot` (the accepted baseline line). After each, the repo file was loaded again and the md5 of `Engine/Choice.cls` and `Product/World.cls` equalled the value before.

**Results (implement stage).**
- Unit gate on the fresh `ocr-2-6b-f1`: B1 77, B2 30, B3a 111, B3b 13, B4 50, B5 31, B6 11, B7 3 passed, none failed, each equal to its declared count; the sum is 326 (implement stage; the review pass then added one `ChoiceApplied` test, which passed on `ocr-2-6b-rv`, so the declared count is 327).
- Hermeticity on the fresh `ocr-2-6b-f2`: `ChoiceApplied` and `Choice` in reverse method order passed, and after each class the decision table was empty and no scene process waited.
- `tests/ci/{build,gate,repo,stack,unit-test,workflow}.test.sh` each exited 0 with no failing line; `OCR_STORY_KEY=2-6b bash ci/install-test.sh` exited 0.
- DW-14 measurement (over HTTP on a fresh stack, a `GET /state` poll every 20 ms after the 202): click to the scene shown `applied` took 88, 88, 119, 117 and 144 ms warm and 378 ms for the first choice of the stack. The test bound is 2 s.
- No `ocr-2-6b-*` container, volume, network or image is left.

**QA stage (DW-84).**
- (QA) `src/OcuRush/Test/SceneResponse.cls` (new, three tests; `Test.ApiCase` subclass; discoverable by the default suite, `ci/unit-test.sh` counts 3 declared and 3 passed, so the declared `Test*` count is 330). It drives the real `SceneProcess.OnResponse` in the production's own job over a refused or erroring `Engine.Choice.Apply`, and makes no host object in the test process (AD-1): it stages a ready scene with a decision row marked sent, then completes the scene's workflow task itself through `Product.Issues.CompleteWorkflow` (the call `OcuRush Choice` makes). A refusal is staged with the game marked `resetting`; an error with a letter that is not the decision's, and with a ledger line written under the uid `<sceneId>-L2` so that the second line of the markdown fails after the lot and the first line were written. Each test asserts the scene `ready`, the decision `pending`, the lot and the ledger as they were, the product's issue at `workflow action triggered` (not `closed`: no action status reported), and the count of error responses to the scene process (`Analysis.SceneRequestCount(8)`) unchanged for a refusal and raised for an error. Measured on `ocr-2-6b-qa`: the completion answers after about 5 s, the scene process ends within it, each test takes 5.5-6.5 s.
- mutation (QA): `OnResponse` reports the action status whatever `Apply` applied (`If tResult.applied` removed) → `SceneResponse:TestARefusedApplyLeavesTheSceneReadyAndReportsNothing` (the issue is `closed`)
- mutation (QA): `OnResponse` ignores `Apply`'s error and reports (`Do Apply(...)` then `ReportAction`) → all three `SceneResponse` tests (the issue is `closed` and no error response is counted)
- mutation (QA): `OnResponse`'s `Catch` returns OK instead of the error → `SceneResponse:TestAnErroringApplyLeavesTheSceneReadyAndReportsNothing` and `…TestAnApplyThatFailsPartWayWritesNothingAndReportsNothing` ("the error was returned")
- mutation (QA): `Choice.Carry`'s `Catch` commits instead of rolling back (`TRollback 1` to `TCommit`) → `SceneResponse:TestAnApplyThatFailsPartWayWritesNothingAndReportsNothing` (the lot and the first line stay)
- After each mutation the repo file was loaded again, the production restarted, and the md5 of `Production/SceneProcess.cls` and `Engine/Choice.cls` equalled the value before. Hermeticity: the class passed with its three methods in reverse order, and afterwards `OcuRush_Store.Decision` held 0 rows and `WaitingProcessCount()` was 0. `Test.Boundary` (14), `Test.ChoiceApplied` (4) passed with the new class loaded; `tests/ci/repo.test.sh` 46 and `tests/ci/unit-test.test.sh` 13 passed. The stack `ocr-2-6b-qa` was removed.
- (QA) Checked and already pinned, nothing added: AC 1 to AC 3 and matrix rows Markdown, Write off half and Next day (`ChoiceApplied`: the lot reads 902 on day 2 and the day-1 ledger line is listed; a skipped lot write and the `Refusal` mutation are red), Keep and Same/other (`Test.Choice:TestTheSameOptionAgain…`: no ledger row, no lot change, no facts reads), Stale run, Resetting, Wrong letter and the `not-ready` rows (`ChoiceApplied:TestEffectWork…`), Reset 100 ms after a choice (`Test.Choice`), AC 7 (static classes).

**Code review stage (2026-12-04).** Each mutation was loaded from a scratchpad copy on the throwaway `ocr-2-6b-cr` and observed red. The repo file was then loaded again and the production restarted. Afterwards the md5 of `Engine/Choice.cls`, `Test/Boundary.cls`, `Production/SceneProcess.cls` and `Product/World.cls` equalled the value before.
- mutation (code review): `Carry` gives back the world lock only after `TCommit`, so the error path keeps it → `ChoiceApplied:TestAnErrorPartWayThroughTheEffectsRollsEverythingBack` ("the world lock was released: this process holds none")
- mutation (code review): `OcuRush.Engine.Choice` dropped from the AD-2 scan list (AC 7, "the scene process and the classes it calls open no issue object") → `Boundary:TestTheSceneProcessNeverOpensTheIssueObject` (40 methods scanned, not more than 50)
- mutation (code review): `OnResponse` returns OK for every completion key, so it never reaches `Apply` → `SceneResponse:TestARefusedApplyLeavesTheSceneReadyAndReportsNothing` and `…TestAnApplyThatFailsPartWayWritesNothingAndReportsNothing` ("Apply ran"), and `…TestAnErroringApplyLeavesTheSceneReadyAndReportsNothing` (no error counted)
- mutation (code review): `InsertLedger` without its whole-run check → `World:TestTheWorldWritesRefuseWhatTheyShouldNot` ("a run that is not whole is refused")
- Measured (code review): a keep choice, then `POST /game` once the task read `Completed/C` (scratch probe, not committed), 6 runs. Every run answered `200`: five in 5.04-5.39 s and one in 10.28 s. `Unclean()` read `""` 15 s later each time.
- Full unit gate on the fresh `ocr-2-6b-f1`, built from the reviewed tree, one batch per call: B1 77, B2 30, B3a 50 + 61, B3b 13, B4 50, B5 31, B6 11, and B7 with `SceneResponse` 7. That is 38 classes, 330 declared and 330 passed, none failed. Both stacks were removed, and nothing named `ocr-2-6b-*` is left.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** `Engine.Choice.Apply` carries a completed choice out under the world lock in one transaction (lot, `RushLedger` lines, scene, then decision `applied`), and `SceneProcess.OnResponse` then reports the action status outside the lock. The day gate, the verdict, the state's `outcome`, the shape file and `docs/api.md` follow. `Analysis.ClearSceneWork` counts a scene process that ended during its deletion as cleared.

**Files changed.**
- Product: `Product/World.cls` (`InsertLedger`), `Product/Analysis.cls` (`ReportAction`, the `ClearSceneWork` fix).
- Engine: `Engine/Choice.cls` (`Apply`, `Seen`, `Facts`, `Effects`, `Carry`, `Refusal`, `Verdict`, `Look`), `Engine/EffectVerb.cls` and `Engine/Effect/SellLot.cls` and `WriteOffLot.cls` (the apply contract), `Engine/Composer.cls` (`PartCost`), `Engine/Advance.cls` (`Refusal`), `Engine/State.cls` (`outcome`), `Store/Scene.cls` (doc).
- Host: `Production/SceneProcess.cls` (`OnResponse`).
- Contract: `tests/contract/state-shape.json`, `docs/api.md`.
- Tests: new `Test/EffectRule.cls`, `Test/ChoiceApplied.cls`, `Test/ChoiceStepDouble.cls`, `Test/LedgerGatewayDouble.cls`; changed `ApiCase`, `Boundary`, `Choice`, `ChoiceRule`, `GameCase`, `ProductMemberMap`, `StateRule`, `World`.

**Review.** 26 findings from four layers: patches applied 4 entries (medium 2: the rollback test and the `not-ready` rows; low 2: the docs wording and the ledger positive control), deferred 2 (see `deferred:`), the rest rejected with reasons in the triage log. Follow-up review recommended: false (two medium patches, both test additions).

**Verification.** Implement stage: all eight unit batches on fresh stacks (326), hermeticity in reverse order, the six `tests/ci` scripts and `ci/install-test.sh` exit 0, thirteen mutations red. Review pass on `ocr-2-6b-rv` (removed): `ChoiceApplied` (4 tests), `World`, `Boundary`, `ProductMemberMap`, `ResetRegistry`, `WebApps`, `Reset`, `Routes`, `ChoiceRule` pass; three more mutations red, then restored; `tests/ci/repo.test.sh` 46 passed. No `ocr-2-6b-*` stack is left.

**Residual risks.**
- A keep choice's action status sometimes takes 10 s; whether a reset in that window is clean is unmeasured (deferred).
- After an apply error nothing marks the scene failed until 2.6c's 15 s rule; after a failed report nothing re-reports until 2.6c's repair.
- The spine "Product defects" sentence (Rule 20) and the DW-68 occurrence are the lead's to write.
