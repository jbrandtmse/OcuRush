---
title: 'Story 4.6: Epic 4 burn-down'
type: 'bugfix'
created: '2026-12-09'
status: 'done'
baseline_revision: '01a4658af280d060e7a0b7b50695f2584a60978b'
baseline_commit: '01a4658af280d060e7a0b7b50695f2584a60978b'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** Three ledger entries would ride into Epic 5: `SeasonActivation` failed on a fresh stack's first batch-3 run twice (DW-165), `PlayThroughBoardFault:TestASeasonWithNoResultIsAFault` flaked once (DW-171), and the reset tests assert the 2 s limit on a reset that may wait up to 3 s (`Reset.ANALYSISWAIT`) for the product's analyses (DW-169).

**Approach:** Test-side fixes only, each pinned. DW-165: `SeasonActivation` checks its fixture before every test and refuses a second session on the same instance, with counts-only instrumentation, so the next occurrence names its cause. DW-171: the board double waits (bounded) for the day-3 board to be kept before clearing its result, and fails loudly when its UPDATE misses. DW-169: each timed reset is bounded by the limit plus the settle the case allows: 2 s once the product has started the day's analyses, and 2 s + `ANALYSISWAIT` when it holds one back.

## Boundaries & Constraints

**Always:**
- Owner-fixed AD-17 values stay: targets advance 2 s, click 0.5 s, reset 1 s; limits 4 s, 1 s, 2 s. Tests read the limit as `OcuRush.Engine.PlayThrough` `#RESETTARGET * #LIMITFACTOR`, never a literal.
- `OcuRush.Engine.Reset` `ANALYSISWAIT` stays 3, and the DW-163 guard (`SettleAnalyses`, both `DeleteGameAnalyses` sweeps) is unchanged.
- Every wait added is bounded and signal-based: it reads a state (the unsettled-analysis count, `OcuRush.Store.Board.Has`, a lock), with no blind sleep and no retry of a test or an assertion.
- Failure and instrumentation text holds counts, booleans, codes and ids only, never product error text or credentials.
- Every test added or changed passes on a fresh `ocr-4-6-*` stack, in either order. A first run on a new stack is DW-165's failure condition.

**Never:**
- No non-test change under `src/OcuRush/` (Test excluded): `engineHash` and `content/fixture-3day/playthrough.json` stay as committed. No `web/`, `ci/`, `tests/`, `docs/`, `content/` or `_bmad/` change.
- No widened assertion: `fail|1`, the ruled fault texts and the fingerprint checks stay as they are.
- No new `$ZH`, `$H` or other clock read in a test: `OcuRush.Test.Clock`'s `Allowed` list stays the same.
- Do not lower `ANALYSISWAIT`. Any ceiling that fits under 2 s (1.3 s or less, measured) is shorter than day 1's natural settle (1.17 to 1.49 s), so it would cut DW-163's guard short.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Fixture intact | `fixture-3day` active, prefix `FX`, season counts match the generator, kit loaded | each `SeasonActivation` test starts as today | none |
| Season row gone | `FX-DP-001` deleted before a test starts | `OnBeforeOneTest` returns an error naming `SC_Data.DemandPlan`, with the SQL count, the generated count, the active id and prefix, and the count of other `%UnitTest` jobs | the test does not run, so no refusal test can leave another season active |
| Second session | a second job runs the class while the first holds the class lock | its `OnBeforeAllTests` refuses at once (no wait), naming "another session" | the first session is unaffected |
| No-result, board kept | the day-3 board exists when the double runs | report `fail|1`, first fault "The season did not end at seasonEnd with a result.", no report file, game clean | unchanged |
| No-result, board not kept yet | day-3 board absent when the double runs (forced by the new mode `no-result-unkept`) | the double reads `Turn.State` until `Store.Board.Has(run, 3)`, at most `Engine.Board.#ATTEMPTS` reads, then clears the result: `fail|1` with the same ruled text | no board after the reads: a distinct fault that names the double |
| Double's UPDATE misses | `%ROWCOUNT` of the UPDATE is not 1 | distinct fault that names the double | the run ends `fail` with that fault and the test goes red |
| Reset once analyses started | day 1 advanced, unsettled count reads 0 | the reset takes at most 2 s and gives the starting fingerprint | count not 0 within 10 s: a distinct assertion fails, and the timing is not read |
| Reset that waits for the product | analysis queue held at 30 s, an analysis `created` | `POST /game` 200, at least `SETTLEMIN` s and at most 2 + `ANALYSISWAIT` s, no analysis left | none |

</intent-contract>

## Code Map

- `src/OcuRush/Test/SeasonActivation.cls` -- DW-165. Hooks at :35 `OnBeforeAllTests`, :44 `OnBeforeOneTest`, :54 `OnAfterOneTest`; no `OnAfterAllTests` yet. Its own season-row delete and reload is `TestReloadsTheSeasonRowWhenTheRecordIsKeptAndTheRowIsGone` (:368, delete at :371; reuse that pattern). `TestRefusalsChangeNothing` (:523-572) leaves another season active when the FX count is 0, which is the recorded cascade. %UnitTest runs methods alphabetically (`%UnitTest.Manager`).
- `src/OcuRush/Install/Installer.cls` -- `CheckSeasonCounts(prefix, .generated)` (:594-612): SQL counts by uid prefix (`Product.Dataset.KitTableCounts`). The generated counts are in `^OcuRush.Season("generated")`. Kit state is read as `Kit.State(.d, prefix)` (:395-396).
- `src/OcuRush/Test/PlayThroughBoardDouble.cls` -- DW-171. The `no-result` branch of `CheckBoard` (:32-34) runs its UPDATE without checking `%ROWCOUNT`.
- `src/OcuRush/Engine/Turn.cls:169-171`, `src/OcuRush/Engine/Board.cls:97-98,151-156`, `src/OcuRush/Engine/Choice.cls:551-552`, `src/OcuRush/Engine/PlayThrough.cls:100-104,274,339` -- (read only) the race. `Turn.State` runs `Board.Close` (which keeps the board only when every scene is settled) and then `State.Read`. Another process marks the scene and the decision applied. `PlayScene` can see `applied` after `Close` kept nothing, so the double's UPDATE touches 0 rows, game 1 passes, and `Run` plays game 2: `fail|2`.
- `src/OcuRush/Test/PlayThroughBoardFault.cls` -- `CheckFault` (:21-35; the `fail|1` assertion is :27). New test here.
- `src/OcuRush/Test/GameCase.cls` -- base of Advance, Reset and ApiCase. `Timed` (:276). The new helper goes here.
- `src/OcuRush/Test/Advance.cls:985-1003` -- `TestAResetAfterAnAdvanceGivesTheStartingFingerprint`: literal `<= 2` at :998, and a doc comment that admits the 3 s wait.
- `src/OcuRush/Test/Reset.cls:583-598` -- `TestAResetSyncsTheIssueCube`: an advance, then an immediate timed reset against the limit read at :597. Same root cause as DW-169.
- `src/OcuRush/Test/SeatLate.cls:11-12,51-63` -- `SETTLEMIN` 2.5 and the held-queue case (lower bound only, at :59).
- `src/OcuRush/Engine/Reset.cls:56-57,375-388` -- (read only) `ANALYSISWAIT` 3 and `SettleAnalyses` (30 rounds of a count and `Hang 0.1`). `src/OcuRush/Product/Issues.cls:258` -- `UnsettledAnalysisCount()`.
- `ci/unit-test.sh` -- runs batches on a named stack. Batches on one stack must run one at a time, which DW-165's inferred cause broke.

## Tasks & Acceptance

**Execution:**
1. `src/OcuRush/Test/SeasonActivation.cls` -- (a) Add `ClassMethod Claim() As %Status`: `Lock +^OcuRush.Test.SeasonActivation:0`. If it is not granted, return an error saying another session is running `OcuRush.Test.SeasonActivation` on this instance. `OnBeforeAllTests` calls it after its active-season check. A new `OnAfterAllTests` releases the lock (`Lock -`) and returns `##super`. (b) Add `ClassMethod Precondition() As %Status`: an error unless `Season.Active.Id()` is `fixture-3day`, `Prefix()` is `FX`, `Installer.CheckSeasonCounts("FX", .gen)` is OK (gen merged from `^OcuRush.Season("generated")`), and the kit reads `loaded`. The error text is counts and ids only: the FX row count of `SC_Data.DemandPlan` by SQL, the generated count, the active id and prefix, the kit state word, and the number of other jobs in `SC` whose routine is a `%UnitTest` one. `OnBeforeOneTest` returns that error before `MarkCallLog`. (c) Two tests. `TestAStartWithTheSeasonRowGoneIsRefused`: delete `FX-DP-001` the way :371 does, assert `..Precondition()` is not OK and its text contains `SC_Data.DemandPlan`, then reload with `ActivateSeason` as :368 does and assert `Precondition()` is OK. `TestASecondSessionIsRefused`: `JOB` a class method that runs `..Claim()` and stores only `$$$ISERR` and whether the text contains "another session" under `^OcuRush.Test.SeasonActivation("probe", $Job)`. Wait for it (at most 10 s, reading the node every 0.1 s), assert both are 1, then kill the probe node. The job ends, so it holds nothing. Update the class doc comment.
2. `src/OcuRush/Test/PlayThroughBoardDouble.cls` -- `no-result` (day 3): read `OcuRush.Engine.Turn.State` until `OcuRush.Store.Board.Has(+record.run, 3)`, at most `OcuRush.Engine.Board.#ATTEMPTS` reads with no sleep. With no board after that, return the fault "The board double found no board of day 3 to clear." Run the UPDATE, and unless `%ROWCOUNT` = 1 return "The board double cleared <n> boards of day 3, not 1.". Add the mode `no-result-unkept`: delete the day-3 board first (as `no-board` deletes day 1's), then follow the `no-result` path. Update the class doc comment.
3. `src/OcuRush/Test/PlayThroughBoardFault.cls` -- add `TestANoResultSeasonWhoseBoardIsNotKeptYetIsAFault`: `..CheckFault("no-result-unkept", "The season did not end at seasonEnd with a result.")`. `CheckFault` and the existing tests stay unchanged.
4. `src/OcuRush/Test/GameCase.cls` -- add `Method AnalysesStarted(rounds As %Integer = 100) As %Boolean`: reads `OcuRush.Product.Issues.UnsettledAnalysisCount()` until it reads 0, with `Hang 0.1` between reads, at most `rounds` reads (about 10 s), and returns whether it reached 0. It is a counted loop with no clock read.
5. `src/OcuRush/Test/Advance.cls` -- in the test at :992, after the fingerprint-changed assertion: `If '$$$AssertTrue(..AnalysesStarted(), "the product started the day's analyses within 10 s") Return`. Then the timed reset is bounded by the limit read from `PlayThrough` (no literal 2). Rewrite the doc comment at :989-991: once the product has started the day's analyses, the reset takes at most the gate's limit. The wait for unstarted analyses is bounded in `SeatLate`.
6. `src/OcuRush/Test/Reset.cls` -- `TestAResetSyncsTheIssueCube`: the same `AnalysesStarted` assertion before `tBefore` is read. Its doc comment says so.
7. `src/OcuRush/Test/SeatLate.cls` -- `TestAnAnalysisLeftCreatedAcrossAResetIsGone`: after the `SETTLEMIN` assertion, assert `tMs <= ((RESETTARGET * LIMITFACTOR) + Reset.#ANALYSISWAIT) * 1000`, all three read from their parameters, with the ms in the message. Update the class and method doc comments and the `SETTLEMIN` comment: the reset waits at most `ANALYSISWAIT` for the product, and on top of that stays within the gate's limit.

**Acceptance Criteria:**
- AC1 (DW-165): Given `FX-DP-001` is missing, when a `SeasonActivation` test starts, then `OnBeforeOneTest` refuses with text naming `SC_Data.DemandPlan` and the counts, and no refusal test runs (pin: `TestAStartWithTheSeasonRowGoneIsRefused`).
- AC2 (DW-165): Given one session holds the class lock, when a second job claims it, then it is refused at once, naming another session (pin: `TestASecondSessionIsRefused`).
- AC3 (DW-165): Given a fresh `ocr-4-6-f1` built from the final tree, when batch 3 (`Production ResetRegistry SeasonActivation ServiceUser`) is the stack's first unit run, then all of it passes, with 48 declared (46 + 2).
- AC4 (DW-171): Given the no-result mode, when the day-3 board is kept or not yet kept as the double starts, then the run reports `fail|1` with the ruled text and leaves the game clean. When the double's UPDATE misses, the run fails with the double's own fault, never `pass` or `fail|2` (pin: the new test, and `TestASeasonWithNoResultIsAFault` unchanged).
- AC5 (DW-169): Given day 1 advanced and the product has started its analyses, when the reset is timed in `Advance` and `Reset:TestAResetSyncsTheIssueCube`, then it is at most 2 s (read from `PlayThrough`) and the fingerprint is the starting one.
- AC6 (DW-169): Given an analysis held `created`, when `POST /game` resets, then it took at least `SETTLEMIN` and at most 2 + `ANALYSISWAIT` seconds, and no analysis is left (pin: `SeatLate`).
- AC7: Given the final tree, when `bash ci/gate.sh content` runs, then it gives `PASS content`. `git diff` shows no non-test `src/OcuRush/` file, and `ANALYSISWAIT`, the AD-17 targets and the limits are unchanged.
- AC8: Given fresh stacks, when the changed classes run forward on `f1` and in reverse on `f2`, then every test passes both ways. The declared total is 634 (631 + 3).

### Review Findings

Code review 2026-12-09 (Tier 1, review mode full, four layers): 40 rows, 13 entries after grouping (high 1, medium 6, low 6), 17 rows rejected.

- [x] [Review][Patch] (high, AD-1) `Precondition` counts `SC_Data.DemandPlan` with its own `%ExecDirect`, so `Boundary:TestRealTreeHasNoFindings` reports a test class reaching into the product; count through `OcuRush.Product.Dataset.KitTableCounts` [src/OcuRush/Test/SeasonActivation.cls:76]
- [x] [Review][Patch] (medium) the count of other unit-test jobs reads only `%UnitTest` routines (a second session is mostly inside `OcuRush.Test` or product code) and reports 0 when its query fails; count `OcuRush.Test` routines too, `unread` on a failed read [src/OcuRush/Test/SeasonActivation.cls:78]
- [x] [Review][Patch] (medium, AC1) the pin does not check the counts the refusal names, and its first assertion cannot fail (the hook has run `Precondition` already); assert "holds 0 rows of FX, the generator wrote 1" and drop the redundant assertion [src/OcuRush/Test/SeasonActivation.cls:420]
- [x] [Review][Patch] (medium, AC2) the probe calls `Claim`, not `OnBeforeAllTests`, so the hook could drop the refusal with AC2 green; the probe starts the class through `OnBeforeAllTests` [src/OcuRush/Test/SeasonActivation.cls:411]
- [x] [Review][Patch] (medium, AC4) no test reaches the double's `%ROWCOUNT` fault; the mode `no-result-vanished` deletes the board the double found before its UPDATE, and a test expects "The board double cleared 0 boards of day 3, not 1." [src/OcuRush/Test/PlayThroughBoardDouble.cls:51]
- [x] [Review][Patch] (low) `AnalysesStarted`'s doc and its callers' messages say "started", while the count's 0 means no analysis is queued or running in the product's engine [src/OcuRush/Test/GameCase.cls:283]
- [x] [Review][Patch] (low) `PlayThroughBoardFault`'s class doc names only the two engine faults, not the not-kept case and the double's own faults [src/OcuRush/Test/PlayThroughBoardFault.cls:1]
- [x] [Review][Patch] (low, AC5) `Reset:TestAResetSyncsTheIssueCube` does not assert the starting fingerprint after its timed reset [src/OcuRush/Test/Reset.cls:589]
- [x] [Review][Patch] (low) `Reset:TestAResetPutsTheLandedTrucksBack` bounds its reset with a literal 2, not the limit read from `PlayThrough` [src/OcuRush/Test/Reset.cls:577]
- [x] [Review][Patch] (low) no recorded seconds for `SeasonActivation` against the 140 s class budget now that every test runs `Precondition` [Verification]
- [x] [Review][Patch] (low, Rule 19) AC7 has no `mutation:` line; AC3 and AC8 are run records, not pins [Verification]
- [x] [Review][Defer] (medium) no test times a reset whose wait for the product ends partway (an analysis that settles during `SettleAnalyses`): `Advance` and `Reset` now time a settled reset, and `SeatLate`'s one-second case has no time bound [src/OcuRush/Engine/Reset.cls:382] - deferred: DW-178 escalated (a pin needs a controlled release of the held queue while a reset waits, or a bound under `ANALYSISWAIT` that is not a gate limit)
- [x] [Review][Defer] (medium) DW-177: `Production:TestADriftedItemIsReconciled` red once in QA's batch 3 [src/OcuRush/Test/Production.cls:159] - deferred: pre-existing, cause not found; re-owned to 5-1 with evidence and a counts-only diagnostic
- [x] [Review][Defer] (low) `World:TestAResetAfterThreeDaysGivesTheStartingFingerprint` and `SeatHandover.QUIETLIMIT` hold the literal 2 [src/OcuRush/Test/World.cls:366] - deferred: pre-existing, out of footprint, equal to the owner-fixed limit (DW-179 wontfix-accepted)

Rejected:
- `false` (edge) `AnalysesStarted` may read 0 before the day's analyses exist: `Advance.Raise` starts each analysis through `Issues.StartAnalysis` before `Advance` returns.
- `false` (edge) `AnalysesStarted` with `rounds` below 1 reads nothing: no caller passes it (100 and 3).
- `false` (edge) the double's three reads with no sleep leave the DW-171 race open: ruled (R-4); `Choice` marks the scene and the decision applied in one transaction, so a state read after it keeps the board.
- `low` (edge) a `Turn.State` error inside the double is reported as "no board": the run still ends red; a guard adds a branch for no reachable harm.
- `false` (edge) a failed setup DELETE or UPDATE in a mode falls back silently: the run's first fault then differs and `CheckFault` asserts the exact text.
- `false` (edge, auditor) the double hard-codes day 3: it serves the `fixture-3day` season only, as its tests do.
- `false` (edge) `SeatLate`'s 5 s ceiling flakes over the HTTP round trip: measured 3.25 s (R-3).
- `low`, by-design (blind, edge) the refusal does not name another table out of line: Task 1(b) fixes the text's fields, and the status text of `CheckSeasonCounts` can carry SQL error text (Output convention).
- `false` (edge) the season row stays gone if the reload fails: every later test is then refused with the counts, which is the loud stop the guard exists for.
- `low` (edge) a silent `DeleteRows` failure lets the hook mark the call log mid-test: that run is red already; a guard adds a branch.
- `low` (edge) `Job` without a timeout could hang if no process can start: real only at the stack's process limit; a guard adds a branch.
- `false` (edge) the double's doc overclaims a wait: it states "at most `ATTEMPTS` reads, no sleep".
- `low` (verification-gap) "refused at once" has no time bound: a round bound tight enough to tell `:0` from `:2` would flake under load, and a clock read is ruled out (AD-19).
- by-design (verification-gap) `SeatLate`'s ceiling moves with `ANALYSISWAIT`: Task 7 and R-3 read it from the parameters; `ANALYSISWAIT` is owner-fixed and any change to it is a non-test change the content gate's `engineHash` catches.
- `false` (verification-gap) tests depend on the queue polling every second: `ApiCase.OnAfterOneTest` restores it, and a missed restore fails loudly within 10 s.
- `false` (verification-gap) self-containment: the layer found every added or changed test self-contained.
- `false` (auditor) `Issues:TestResetDeletesTheGameIssuesAndAnalyses` times a reset after `StartAnalysis`: that analysis names a process the product lacks, so it fails at once and is never unsettled.

## Spec Change Log

- 2026-12-09 (lead, spec validation): R-1 to R-6 kept (veto U-105). See `### Lead rulings`.
- 2026-12-09 (implement): the AC6 mutation as planned (`ANALYSISWAIT` 3 -> 6) is green, because `SeatLate` reads the bound from the same parameter and the product starts the held analysis inside the longer window (inference). The mutation was changed to `Hang 4` in `SettleAnalyses`, which goes red at the upper bound. Decided small ambiguities: `Precondition` reads the kit state as `Kit.State()` with no arguments (it works and is enough); the test `TestAStartWithTheSeasonRowGoneIsRefused` also drives `OnBeforeOneTest`.

## Review Triage Log

### 2026-12-09 — Review pass
- verdicts: 14 findings (the four layers' points, grouped by shared root cause; members keep their rows) — high 0, medium 1, low 5, false 7, maybe-false 1
- findings:
  - `[medium]` `[patch]` (blind, verification-gap, edge-case) `TestAStartWithTheSeasonRowGoneIsRefused` asserted text every `Precondition` error carries, and no test went through `OnBeforeOneTest` — verified: the literal opens every refusal text. Patched: the test calls `OnBeforeOneTest` with the row gone and asserts it is an error, and the text assertion also requires "the season counts are off". Mutations: counts check skipped and hook return removed, both red.
  - `[low]` `[patch]` (verification-gap) `AnalysesStarted` has no test of its give-up path — patched: `SeatLate:TestAnAnalysisLeftCreatedAcrossAResetIsGone` asserts `AnalysesStarted(3)` is 0 while the product holds an analysis; mutation `Return 1` red.
  - `[false]` `[reject]` (blind, edge-case, verification-gap) the double's wait has no sleep and 3 reads, so the race stays open — the spec rules it (R-4: at most 3 reads, no sleep, "that is a precondition, not tolerance"); the failure is the double's own loud fault, not `fail|2`.
  - `[low]` `[reject]` (blind, edge-case) the double drops the `State` status and does not check the `unkept` DELETE's result — loud failure follows anyway (no board fault); a guard adds branches for no reachable harm.
  - `[low]` `[reject]` (verification-gap) the double's `'tKept` return has no test — reaching it needs a board that never appears; recorded under the mutation notes, not worth a seam.
  - `[false]` `[reject]` (blind, edge-case) `AnalysesStarted` returns early when the count reads 0 before the analyses exist, and has an off-by-one at the last round — `Advance` asserts the fingerprint changed (issue rows exist) first; a reset that sees a later analysis still waits for it, and the 2 s case in the spec is measured after the settle. `rounds < 1` is not a call the code makes.
  - `[false]` `[reject]` (blind) name "started" vs count 0 (finished too) — the count's 0 means no analysis is queued or running, which is what the reset's wait reads; the doc says so.
  - `[maybe-false]` `[reject]` (blind) the `SeatLate` 5 s ceiling over HTTP round trip may flake — measured 0.25 s + 3.0 s; a ruled bound (R-3). Low if true.
  - `[low]` `[reject]` (blind) the `SETTLEMIN` comment mixes minimum and maximum — it says what the parameter is (the fewest) and where the most comes from; no named harm.
  - `[false]` `[reject]` (blind) the lock covers only this class, `Precondition` costs per test, the cascade is named not stopped — by design (spec Task 1: the class is the only deleter; a refused start is the stop).
  - `[false]` `[reject]` (edge-case) a stale probe node can be read by a later run — the test kills the node before it starts the job.
  - `[false]` `[reject]` (edge-case) `OnAfterAllTests` releases a lock it may not hold — `Lock -` releases only the caller's own lock.
  - `[by-design]` `[reject]` (intent-alignment) the timed reset in `Advance`/`Reset` runs after the analyses started, and only `SeatLate` bounds the held case — the planned and ruled reading (R-2, R-3; veto U-105 kept).
  - `[low]` `[reject]` (intent-alignment, verification-gap) DW-165 pins are unit-level and its cause stays inference; the mutation lines are written by the lead after the layers — AC3/AC8 are the stack runs, recorded under Verification.


## Design Notes

### Lead rulings (spec validation, 2026-12-09, unattended run; policy d15df50a7)
- **R-1 to R-6 kept as planned** (veto U-105). The bounded wait in R-2 is not a weakening: the reset is still held to the 2 s limit, read from `PlayThrough`, after the analyses have started; the stress case (a held analysis) gets a new upper bound in `SeatLate`.


**Ledger inbox (Rule 17):** DW-165 → Task 1, AC1-AC3. DW-169 → Tasks 4-7, AC5-AC6. DW-171 → Tasks 2-3, AC4. No entry is declined.

**Diagnoses (planning probes on `ocr-4-6-p1` and `ocr-4-6-p2`, both removed):**
- **DW-165 (inference):** a second session wrote to the same stack at the same time. Measured: the season row was present and readable 8 to 63 s after `up`, and batch 3 as a fresh stack's first run passed 46 of 46. With the row deleted before the class started, only `TestActivatingAgainLoadsNothing` failed (its activation reloads the row), so the 6-test signature needs the row to vanish mid-class, between test 1 and test 7. Only test 9 deletes it. The 4.1 implement stage logged `protocol_violation ... two_test_runner_calls_in_one_message_x2` (cycle log, 2026-12-08T18:56:44Z), and the 4.0b occurrence fell during the Docker engine stall (2026-12-08T08:30Z), when a resubmitted call could overlap one that was still running. The guard (Task 1) turns the next overlap into a named refusal, and the precondition reports counts. That is how the next occurrence will be caught.
- **DW-171 (inference from the code, replayed and measured):** the race is in the Code Map. Forcing the board to be absent gave `fail|2` on today's code and `fail|1` with the fix. `no-board` mode is not exposed: it sets the day's scenes back to `ready`, so `Close` never keeps a board.
- **DW-169 (measured, host load 4.7 to 7.9):** an advance took 0.31-0.39 s. Unsettled analyses peaked at 2 and read 0 after 1.17-1.49 s. A reset right after the advance took 1.07-1.51 s, a reset after the settle took 0.23-0.29 s, and the content gate's reset max was 0.389 s. The worst case today is 0.389 + 3 = 3.39 s, over the 2 s limit. The content gate's resets follow played games with nothing unsettled, so the gate is not exposed.

**For the lead's ruling (veto window; planned in full, built as written unless vetoed):**
- **R-1, product timing values and ceilings: none change.** `ANALYSISWAIT` stays 3. Lowering it was measured and rejected (Never; tie-break 2: keep the safe behavior). It would also leave `SETTLEMIN` unable to tell a wait from no wait.
- **R-2, a changed guarantee and a test that waits:** `Advance` :992 and `Reset:TestAResetSyncsTheIssueCube` now time the reset after the product has started the day's analyses (a bounded wait of 10 s or less), where before they timed it right after the advance. Why this does not weaken them: the old bound contradicted the code's own 3 s ceiling, so it was flaky by construction. The 2 s limit still pins the reset's own work, in the state AD-17 and the content gate measure. The reset right after an advance keeps its fingerprint and no-late-analysis pin (`SeatLate:TestANewGameASecondAfterAnAdvanceLeavesNoLateAnalysis`), and gains a time bound it did not have (R-3).
- **R-3, a stricter guarantee:** `SeatLate` asserts that a reset which waits for the product stays within limit + ceiling (5 s). Measured today: 0.25 s + 3.0 s.
- **R-4, the double waits:** the `no-result` double waits for the board with at most 3 state reads and no sleep. That is a precondition in the double, not tolerance in the assertion: `fail|1` and the ruled text are unchanged, and the new `%ROWCOUNT` guard makes the double stricter.
- **R-5, `SeasonActivation` is stricter:** a precondition and a no-wait session lock. It never retries.
- **R-6, non-test `src/` change: none.** `engineHash` is unchanged, so no content-gate regeneration. The full unit gate is not run: only the changed classes and their batches.

**Decided in-stage (each reversible inside this story):**
1. The epic context was reused: it is valid, and no planning file is newer. Continuity is from 4.5b (`done`). Its scope (art) shares no file with this story.
2. The concurrency guard sits in `SeasonActivation` (the only class that deletes the season row), not in `ci/unit-test.sh`, which every gate uses (smaller, Rule 2).
3. The DW-169 helper sits in `GameCase`, the common base of `Advance`, `Reset` and `ApiCase`. It extends `Timed`'s file, and no copy is made.
4. `SettleAnalyses` keeps its round-count loop. 30 rounds of `Hang 0.1` plus a count on a small table measured about 3 s, inside the 5 s bound with margin. A wall-clock deadline would be a non-test change (R-6).
5. The probe node of `TestASecondSessionIsRefused` lives under the lock's own global name, as a subscript. Setting data takes no lock, so it does not collide with the lock.

**Governing ADs (Rule 6):** AD-4 (season activation, the fixture as the installed starting state); AD-5 (a real reset, with no late work in the next game); AD-7 (the content gate and `engineHash`); AD-10 (a reset between players); AD-12 (throwaway stacks only; the slot is read-only); AD-17 (targets and limits, unchanged); AD-19 (no new clock read in tests). Conventions: Output (counts only), Product defects (the analysis queue polls once per second).

**Integration (Rules 1-2):** No service is introduced. Consumes: `Reset`, `Turn.State`, `Store.Board.Has`, `Installer.CheckSeasonCounts`, `Issues.UnsettledAnalysisCount`, all unchanged. Consumers of the changed shared helper (`GameCase`): every `GameCase` and `ApiCase` subclass. The method is new and called only by `Advance` and `Reset`, so the others are unaffected. Their batches still run in QA's and review's regression.

## Verification

Run from the repository root (the working directory the spawn prompt names), and check first that `git rev-parse --show-toplevel` equals it.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`, and nothing that mutates a remote or triggers CI. Never read or write `_bmad-output/unattended`, never run `_bmad/scripts/unattended-inbox.sh`, and never read or grep `deferred-work.md`.
- Never `rm` a computed path (Rule 22); restore with `git checkout -- <file>` or `cp`. Read each document once (Rule 13).
- Every command runs in the foreground with `timeout: 600000`, one class, batch, spec or suite per call, and each call finishes under 150 s. Never send two test-runner calls in one message: concurrent runs on one stack are DW-165's inferred cause. Never use `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once. Pass all of this, with the working directory, to every subagent.
- **Host guard:** before each `ci/stack.sh up`, time `docker ps`. If it takes more than 10 s, or an `up` times out, start nothing more and report it, with no retry. A `401` or "OAuth token revoked" means stop and report.
- State-changing work runs only on `ocr-4-6-*` stacks this run starts and removes, at most two at once, on 127.0.0.1. The slot `c50-rush-a` (`server` `ocurush-slot-a`, `namespace` `SC`) is for read-only probing only. Touch no other instance.
- 🔒 Never print a credential value, a seat token, an engine-log row's text, a capture's text, a failed assertion's text or a product error text. Print counts, booleans, codes and seconds. Send each run's output to a file under `/private/tmp/claude-501/s/052536197376/scratchpad/`, in the folder `impl-4-6/` (QA: `qa-4-6/`; review: `cr-4-6/`), and print only names, line numbers and codes. For Playwright, print only `grep -E '^ +[0-9]+ (passed|failed|flaky|skipped)'` and the failing titles from `grep -E '^ +[0-9]+\) '`.
- No test or probe reaches `api.weather.gov`. Timing is asserted only against the gate's limits.

**Shared surfaces:** the active season `fixture-3day` and its row `FX-DP-001` (`SeasonActivation` deletes and restores its own); the new `^OcuRush.Test.SeasonActivation` lock and probe node; `GameCase` (new method only); the stack's analysis-queue interval (`SeatLate` restores it); the stack's one seat and queue (every test takes and clears its own); the unit total (631 → 634).

Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (loop) Iterate on `ocr-4-6-dev` (`time docker ps`, then `bash ci/stack.sh up 4-6 dev`). Copy a changed class in with `docker compose -f docker-compose.yml -p ocr-4-6-dev cp src/OcuRush/Test/<C>.cls iris:/opt/ocurush/src/OcuRush/Test/<C>.cls`, compile it in an `iris session IRIS -U SC` (`$System.OBJ.Load(<path>,"ck")`, printing only `$$$ISOK`), and run the class with `OCR_UNIT_STACK=ocr-4-6-dev OCR_UNIT_CLASSES='<C>' bash ci/unit-test.sh > <scratch>/impl-4-6/<C>.txt 2>&1; echo rc=$?`. Print rc and the `unit:` lines. Remove `dev` before the fresh runs.
- (once) Forward on a fresh `ocr-4-6-f1` built from the final tree, one call each, in this order, where batch 3 must be the stack's first unit run (AC3): `Production ResetRegistry SeasonActivation ServiceUser`; `BoardRoles PlayThroughBoardFault`; `Advance`; `Reset`; `SeatLate`. Each is `OCR_UNIT_STACK=ocr-4-6-f1 OCR_UNIT_CLASSES='<list>' bash ci/unit-test.sh > <scratch>/impl-4-6/f1-<n>.txt 2>&1; echo rc=$?`. Record each class's seconds (each under 140 s). Then `bash ci/stack.sh down ocr-4-6-f1`.
- (once) Reverse (hermeticity) on a fresh `ocr-4-6-f2`: `SeatLate`; `Reset`; `Advance`; `PlayThroughBoardFault BoardRoles`; `ServiceUser SeasonActivation ResetRegistry Production`. All green, then remove `f2`.
- (once) Browser regression on `ocr-4-6-e2e` (final tree), one spec per call: `OCR_E2E_STACK=ocr-4-6-e2e bash ci/e2e.sh browser e2e/<spec>.spec.js > <scratch>/impl-4-6/e2e-<spec>.txt 2>&1; echo rc=$?` for `frame`, `motion`, `phases`, `seat`, `season`, `board-null`, `tablet` and `heartbeat`. No contract spec is run, because no route or `state-shape.json` changes. Then remove `e2e`.
- (once) With no `ocr-*` stack up, one call each: `bash tests/ci/web.test.sh`; `bash ci/local-paths.sh`; `bash ci/gate.sh paths` (`PASS paths`); `bash ci/gate.sh content` (`PASS content`, with `engineHash` unchanged, AC7); last, `bash ci/gate.sh shell` (`PASS shell`, once, never re-submitted).
- (once) **Mutations (Rule 19).** Back up the file to the scratchpad, mutate it, rebuild or copy it into the stack, observe red, restore with `cp`, and check that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC1: `Precondition` skips `CheckSeasonCounts` -> `TestAStartWithTheSeasonRowGoneIsRefused` red.
  - AC2: `Claim` returns `$$$OK` without taking the lock -> `TestASecondSessionIsRefused` red.
  - AC4: the wait for the board in the double removed -> `TestANoResultSeasonWhoseBoardIsNotKeptYetIsAFault` red (`fail|2`, or the double's no-board fault). The UPDATE given `day + 1` -> `TestASeasonWithNoResultIsAFault` red with the double's `%ROWCOUNT` fault.
  - AC5: `Hang 2.5` added in `Reset.Finish` -> `Advance` :992 red at the limit.
  - AC6: `Reset.ANALYSISWAIT` 3 -> 6 -> `SeatLate` held case red at the new upper bound.
- At the end, `ci/stack.sh names` lists no `ocr-4-6-*` project, and `git diff --name-only` holds only the seven Task files and this spec.

**Recorded results (implement stage, 2026-12-09; fresh `ocr-4-6-f1`, `ocr-4-6-f2`, `ocr-4-6-e2e`, all removed):**
- Forward on `f1`: batch 3 as the first unit run 48/48 (46 + 2), `BoardRoles PlayThroughBoardFault` 5/5 (58 s), `Advance` 35/35 (83 s), `Reset` 28/28 (38 s), `SeatLate` 2/2 (39 s). Reverse on `f2`: `SeatLate` 2/2, `Reset` 28/28, `Advance` 35/35, `PlayThroughBoardFault BoardRoles` 5/5, `ServiceUser SeasonActivation ResetRegistry Production` 48/48. Declared total 634.
- Browser regression on `e2e`: frame 29, motion 5, phases 94, seat 3, season 1, board-null 1, tablet 1, heartbeat 1, all passed. `tests/ci/web.test.sh` 23/23, `ci/local-paths.sh` rc 0, `PASS paths`, `PASS content`, `PASS shell`.
- mutation: `Precondition` given `Set tCounts = $$$OK` (no `CheckSeasonCounts`) -> `TestAStartWithTheSeasonRowGoneIsRefused` red.
- mutation: `OnBeforeOneTest` without `If $$$ISERR(tSC) Return tSC` -> `TestAStartWithTheSeasonRowGoneIsRefused` red (the refusal is pinned through the hook, not only `Precondition`).
- mutation: `Claim` given `Set $TEST = 1` in place of the `Lock` -> `TestASecondSessionIsRefused` red.
- mutation: the double's wait loop reads 0 times and its no-board return removed -> `TestANoResultSeasonWhoseBoardIsNotKeptYetIsAFault` red (`TestASeasonWithNoResultIsAFault` stays green, since its board is kept).
- mutation: the double's UPDATE given `day + 1` -> `TestASeasonWithNoResultIsAFault` and `TestANoResultSeasonWhoseBoardIsNotKeptYetIsAFault` red (the `%ROWCOUNT` fault).
- mutation: `Hang 2.5` added at the start of `Reset.Finish` -> `Advance:TestAResetAfterAnAdvanceGivesTheStartingFingerprint` red at the limit.
- mutation: `Hang 4` added in `Reset.SettleAnalyses` (the planned `ANALYSISWAIT` 3 -> 6 stayed green: the bound is read from the same parameter, and the product's queue started the held analysis inside the longer window (inference), so the reset ended before 5 s) -> `SeatLate:TestAnAnalysisLeftCreatedAcrossAResetIsGone` red at the upper bound.
- mutation: `AnalysesStarted` given `Return 1` before its loop -> `SeatLate:TestAnAnalysisLeftCreatedAcrossAResetIsGone` red (the helper's give-up path is pinned there). `Reset:TestAResetSyncsTheIssueCube` carries the same guard as `Advance`; it has no mutation of its own.
- Not pinned, by decision: the double's `'tKept` fault return (no test makes `Has` stay false; the code path is a loud fault by construction). QA pinned it (see the next block).
- QA (4.6, one added test, `PlayThroughBoardFault:TestANoResultSeasonWhoseBoardIsNeverKeptIsTheDoublesFault` with the double's new mode `no-result-never-kept`, which deletes day 3's board and sets its scenes `ready`, so no state read keeps a board and the double returns its own "no board" fault with no sleep) (QA). Declared total 635 (634 + 1). Runs on fresh `ocr-4-6-q1-unit` (final tree), forward then reverse, one class per call: `SeasonActivation` 17/17, `PlayThroughBoardFault` 4/4, `Advance` 35/35, `Reset` 28/28, `SeatLate` 2/2, in both orders; batch 3 (`Production ResetRegistry SeasonActivation ServiceUser`) 48/48 on its third run, and 47/48 on its first run after those classes (`Production:TestADriftedItemIsReconciled` red once, not reproduced; `Production` alone 10/10; the stack had run 10 other class runs before it).
- mutation: `Claim` without the `Lock` (`If 0 {` in place of `If '$TEST {`) -> `SeasonActivation:TestASecondSessionIsRefused` red, 16/17 (QA)
- mutation: `Precondition` given `Set tCounts = $$$OK` -> `SeasonActivation:TestAStartWithTheSeasonRowGoneIsRefused` red, 16/17 (QA)
- mutation: `OnBeforeOneTest` without `If $$$ISERR(tSC) Return tSC` -> `SeasonActivation:TestAStartWithTheSeasonRowGoneIsRefused` red, 16/17 (QA)
- mutation: the double's board wait loop set to read 0 times (its no-board return kept) -> `PlayThroughBoardFault:TestANoResultSeasonWhoseBoardIsNotKeptYetIsAFault` red, 3/4; `TestASeasonWithNoResultIsAFault` stays green (QA)
- mutation: the double's no-board return `If 'tKept Return ...` removed -> `PlayThroughBoardFault:TestANoResultSeasonWhoseBoardIsNeverKeptIsTheDoublesFault` red, 3/4 (the UPDATE then clears 0 boards and the run's fault text differs) (QA)
- mutation: the double's UPDATE given `day + 1` (the `%ROWCOUNT` guard fires) -> `PlayThroughBoardFault:TestASeasonWithNoResultIsAFault` and `TestANoResultSeasonWhoseBoardIsNotKeptYetIsAFault` red, 2/4; the run never reports `pass` or `fail|2` (QA)
- mutation: `Hang 2.5` at the start of `Reset.Finish` (container copy only, the tree untouched) -> `Advance:TestAResetAfterAnAdvanceGivesTheStartingFingerprint` red at the limit, 34/35 (QA)
- mutation: the same `Hang 2.5` in `Reset.Finish` -> `Reset:TestAResetSyncsTheIssueCube` red at the limit (with `TestAResetPutsTheLandedTrucksBack` and `TestResetReturnsTheStartingFingerprint`), 25/28 (QA)
- mutation: `Hang 4` after the loop of `Reset.SettleAnalyses` (container copy only) -> `SeatLate:TestAnAnalysisLeftCreatedAcrossAResetIsGone` red at its upper-bound assertion, 1/2 (QA)
- mutation: `GameCase.AnalysesStarted` given `Return 1` before its loop -> `SeatLate:TestAnAnalysisLeftCreatedAcrossAResetIsGone` red (the give-up path), 1/2 (QA)
- The double's "cleared n boards, not 1" fault is pinned by `PlayThroughBoardFault:TestANoResultSeasonWhoseBoardVanishesIsTheDoublesFault` (mode `no-result-vanished` deletes the board the double found before its UPDATE, so the miss is forced with no sleep); see the code-review block below.
- After each mutation the throwaway `ocr-4-6-q2-unit` copy was re-synced from the tree; the working-tree files were not mutated, and `git diff --stat` showed only the two QA files. `q1` and `q2` were removed.
- After each mutation the file was restored with `cp` and `git status --short` and `git diff --stat` matched the pre-mutation capture.

**Recorded results (code review, 2026-12-09; fresh `ocr-4-6-cr-unit` built from the final tree, then removed):**
- One class per call, in this order: `SeasonActivation` 17/17 (17 s, inside the 140 s class budget with `Precondition` before every test), `PlayThroughBoardFault` 5/5 (64 s), `Advance` 35/35 (84 s), `Reset` 28/28 (37 s), `SeatLate` 2/2 (39 s), `Production` 10/10, then batch 3 (`Production ResetRegistry SeasonActivation ServiceUser`) 48/48 (16 s), then `Boundary` 17/17. Declared total 636 (634 + QA's 1 + the review's 1).
- With no stack up: `PASS paths`, `ci/local-paths.sh` rc 0, `PASS content` (no non-test `src/` change since the baseline).
- AC3 and AC8 are run records (smoke), not pins: batch 3 as a fresh stack's first run passed before the fix too (Diagnoses). DW-165's pins are AC1 and AC2.
- mutation: the pre-review `SeasonActivation` (its own `%ExecDirect` on `SC_Data.DemandPlan`) -> `Boundary:TestRealTreeHasNoFindings` red, 16/17 (AD-1; the count now goes through `OcuRush.Product.Dataset.KitTableCounts`) (review)
- mutation: `Precondition` counts `SC_Data.NoSuchTable` in place of `SC_Data.DemandPlan` (the count reads `unread`) -> `SeasonActivation:TestAStartWithTheSeasonRowGoneIsRefused` red, 16/17 (AC1's counts) (review)
- mutation: `OnBeforeAllTests` given `Do ..Claim()` and `Return $$$OK` in place of `Return ..Claim()` -> `SeasonActivation:TestASecondSessionIsRefused` red, 16/17 (AC2 through the hook; the probe now starts the class with `OnBeforeAllTests`) (review)
- mutation: the double's `%ROWCOUNT` guard line removed -> `PlayThroughBoardFault:TestANoResultSeasonWhoseBoardVanishesIsTheDoublesFault` red, 4/5 (AC4) (review)
- mutation: one comment line appended to `src/OcuRush/Engine/Reset.cls` -> `ci/gate.sh content` FAIL on `engineHash` (AC7) (review)
- Mutations M0 to M3 were made in the container only (the class copied in and compiled, the tree's version synced back after the run); M4 was restored with `cp`. `git status --short` and `git diff --stat` matched the capture taken before them.

**Manual checks:**
- Ledger adjudication evidence, for the lead: DW-165 is resolved by AC1-AC3 (guard and instrumentation; the cause stays an inference, and the next overlap is named by the refusal); DW-171 by AC4; DW-169 by AC5-AC6, with the planning measurements above.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** Test-side fixes for DW-165, DW-171 and DW-169. `SeasonActivation` takes a no-wait class lock (`Claim`, released in `OnAfterAllTests`) and checks its fixture before every test (`Precondition`, counts and ids only, other `%UnitTest` jobs counted). The board double waits for the day-3 board with at most `Board.#ATTEMPTS` state reads and fails loudly on a missed UPDATE, with a new `no-result-unkept` mode. `GameCase.AnalysesStarted` waits (bounded, no clock) for the product's analyses; `Advance` and `Reset` time the reset after it, `Advance` against `#RESETTARGET * #LIMITFACTOR`; `SeatLate` bounds the held case by the limit plus `ANALYSISWAIT`. No non-test file changed; `ANALYSISWAIT`, the AD-17 targets and limits are unchanged.

**Files changed** (all `src/OcuRush/Test/`): `SeasonActivation.cls` (Claim, Precondition, hooks, 2 tests), `PlayThroughBoardDouble.cls` (wait, ROWCOUNT guard, new mode), `PlayThroughBoardFault.cls` (1 test), `GameCase.cls` (`AnalysesStarted`), `Advance.cls`, `Reset.cls`, `SeatLate.cls` (bounds and one helper pin).

**Review.** Four layers, 14 findings: 2 patched (the vacuous refusal-text assertion with the unpinned `OnBeforeOneTest` hook, medium; the unpinned give-up path of `AnalysesStarted`, low), 0 deferred, 12 rejected with reasons in the Review Triage Log. Follow-up review recommended: false (one medium patched, no high; both patches were re-run in the final unit runs).

**Verification.** See `## Verification`, recorded results: 634 declared; forward and reverse fresh-stack runs green; batch 3 was the first unit run on `f1` (48/48); browser regression, `web.test.sh`, `local-paths`, `paths`, `content` and `shell` green; nine mutations observed red and restored.

**Residual risks.** DW-165's cause stays an inference; the guard names the next overlap. The planned AC6 mutation does not go red (see Spec Change Log). The double's `'tKept` fault is unpinned. Two static checks (`ci/local-paths.sh`, `ci/gate.sh paths`) were submitted in one message by mistake; neither touches a stack.
