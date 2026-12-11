---
title: "Story 6.3: Epic 6 burn-down"
type: 'bugfix'
created: '2026-12-11'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: ['oversized']
owned_ledger: ['DW-199', 'DW-200', 'DW-205', 'DW-215', 'DW-221']
deferred: []
---

<intent-contract>

## Intent

**Problem:** When the product's minute task (`SC.Tasks.MasterTask`) syncs its cubes at the same moment as a reset or a supplier click, OcuRush's cube sync (`OcuRush.Product.Cubes.CheckEventRows`, which `SynchProductCubes` and `SynchIssueCube` use through `SynchAllCubes`) reads the minute task's half-written `synch` row as a lost lock. `RetryOnLock` then waits 2 s. Code review measured this as a reset of 2.49 s against its 2 s limit (DW-215) and a board sync of 2.069 s (DW-205's 2.316 s click). Epic 6 also leaves one flaky test (DW-221) and two checks that no test pins (DW-199, DW-200).

**Approach:** After the product's synchronous task returns, every row that task wrote is finished. So `CheckEventRows` ignores a row with no finish time: it belongs to another process. A row of our own that lost its lock is still retried. Measure the change before and after, with the real minute task started inside a reset and beside the board's sync, and on the click path with the click probe. Make `Advance.TestRerunningPhaseTwoChangesNothing` wait for its analyses to end instead of using `Hang 2`. Pin the good-lot day fault through `PlayThrough.DayFault` on the play-through's real path, and pin the reload's `dayZero` comparison with a reload in which only `dayZero` changed.

## Boundaries & Constraints

**Always:**
- Every AD-17 number stays as it is: advance 2 s target and 4 s limit, click 0.5 s and 1 s, reset 1 s and 2 s, the 3 s settle wait (`Reset.ANALYSISWAIT`), activation 30 s and install 180 s. `RetryOnLock`'s attempts and pauses (5 attempts, 2 s apart), `BuildOwnCubes`' 5 and 2 s, the pools, the cap, `maxScenesPerDay` 6, the `Queue Issue Analysis` poll and the choice path all stay as they are (U-138, U-139).
- A cube build or sync whose own row lost its lock (a finished row with error 20005, or the task's own 20005 status) is still retried, as before.
- The fix stays inside `OcuRush.Product.Cubes` (AD-1 exceptions (a), (c) and (d)) and takes no new lock (Concurrency convention).
- Each number is labeled measured (with its stack) or (inference). A red gate or a measured miss is evidence. Record it with its probe and never rerun it to green. On a hosted run, a click over 1 s is a defect (U-138 (3)).
- Tests wait for a state, never for a fixed time.

**Never:**
- Change a pause, a wait, a retry count, a pool, a limit or the settle wait. Never "fix" by tolerance. Never take or wait on the product's `^DeepSee.Build` locks from OcuRush code.
- Change the choice path, a scene, the season's design, rules or weather, the page, or AD text. Never edit the spine, `epics.md`, `.claude/`, `_bmad/` or `deferred-work.md`.
- Touch `irislib/` or `irissys/` beyond reading, or paste their source.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Another process's unfinished row (DW-215) | the task's own rows are OK; a row of the same kind that has no `FinishTime` was written after the mark | `SynchAllCubes` (and `RebuildAllCubes` for `build`) returns OK on the first attempt; `RetryOnLock` makes 1 attempt and does not pause | none |
| Own lost lock beside an unfinished row | a finished row with error 20005, plus an unfinished row | counted as a lock failure, so `RetryOnLock` retries; after the last attempt, its "locked on all N attempts" error | as today |
| Only unfinished rows | every row after the mark has no `FinishTime` | the task wrote no row of its own: the existing "wrote no synch row" (or "built no cube") error, not retried | not retried |
| Board's sync beside another process (Integration) | a second process keeps writing unfinished `synch` rows while `Reset.SyncCubes([ledger cube])` runs (the call `Board.Close` makes in a supplier click's state read) | returns OK in under 1 s; the writer wrote rows while it ran | before the fix: about 8 s and an error (5 attempts) |
| Re-read after the rerun (DW-221) | `Advance.TestRerunningPhaseTwoChangesNothing` after its rerun of phase 2 | waits until `GameCase.AnalysesStarted()` reads 1 (the issue's analyses of the missing process have ended), then reads the issue's `status` through the list (`Issues.IssuesOf`), which answers 200 in every state: `open` | the wait running out is a red assertion, not a 500 |
| Good-lot fault through the game (DW-199, Integration) | `PlayThroughGameDouble` mode `no-good-lot`: on day 1 the double adds a part that has no lot in stock to the `lots` of the day's `expiry` scene facts in the store, then calls the engine's own `DayFault` | `Game` is an error naming "has a lot crossing the expiry line and no good lot left."; `Run` ends `fail` with that fault first and writes no report (`PlayThroughFault.CheckFault`) | none |
| `dayZero` alone changed (DW-200) | a reload of `fixture-3day` from a scratch copy whose `dayZero` differs and nothing else | `ReloadContent` takes the activation path: it prints a `Season:` line and no "scenes and rules loaded" line, and the accepted copy holds the new `dayZero` | none |

</intent-contract>

## Code Map

The source is 6.2c's final tree (HEAD `c551be4`).

- `src/OcuRush/Product/Cubes.cls`: `SynchProductCubes` :38 (its doc at :31-37 says an unfinished row costs a retry; make it true to the new rule), `SynchIssueCube` :52, `SynchAllCubes` :64 (`LastCubeEventId` mark at :66, then the task, then `CheckEventRows(tLast, "synch")`), `RebuildAllCubes` :85 (the same for `build`). `CheckEventRows` :106: the doc at :99-105 and the branch at :119-121 (`FinishTime = ""` adds a 20005 lock status). `tRows` :112/:128 counts every row. `RetryOnLock` :171 is read only: it retries on 20005 and `Hang pauseSeconds`. Added in 2.4's review (commit `64e29ce`; `spec-2-4-…` Review Findings: "`CheckEventRows` returned another process's unfinished event row as a failure at once").
- Product behavior, read from `%DeepSee.Utils` (cite by name only, never paste): `%SynchronizeCube` takes `^DeepSee.Build(<cube>,"SYNC")` with a 30 s timeout *before* it saves its `synch` row ("Synchronize In Progress"). It sets `FinishTime` on every exit path, so a sync waits on the real lock and its own row is finished when it returns. `%BuildCube` saves its `build` row first and then tries its lock for 1 s; a lost lock finishes that row with `NoCubeLock` (20005, `%occErrors.inc`). The product's `SC.Core.Tasks.SynchCube` is a deployed stub, and that it runs synchronously is an inference. Supporting measurement: a normal board sync took 0.043 to 0.053 s (6.2c CR), which could not happen if its own rows stayed unfinished.
- `src/OcuRush/Engine/Reset.cls`: `SyncCubes` :405 (`SynchProductCubes`, then `BuildOwnCubes`) is called by the reset (:129), phase 2 (`Advance.Find` :306) and `Board.Close` (`Board.cls` :131, ledger cube alone); read only.
- `src/OcuRush/Test/CubeBuild.cls` (10 tests; `ScratchCase`; the after hook :41 stops `SynchDouble` and calls `CubeTaskDouble.Reset`). `TestAnUnfinishedSynchRowIsRetried` :172 pins the old behavior and is rewritten. `TestALockedCubeIsBuiltOnRetry` :54 and `TestALockThatNeverClearsFailsNamingTheCube` :67 pin the real lost-lock retry (they hold the lock through `SynchDouble`) and must stay green unchanged.
- `src/OcuRush/Test/CubeTaskDouble.cls`: `Arm` modes (`mixed`, `error`, `unfinished`, `none`), `OnTask`, `WriteBuild(status, event, unfinished)`, and `Reset` (deletes the ids noted in `^||OcuRush.Test.CubeTaskRows`). `GatewayDouble.cls` routes `CUBETASK`/`SYNCHTASK` to it. `SynchDouble.cls` holds a real cube's SYNC lock from a job: its `Start`/`Hold`/`Stop` shape is the model for the writer job.
- `src/OcuRush/Test/Advance.cls`: `TestRerunningPhaseTwoChangesNothing` :188, with `Hang 2` at :211 and `GetRecord("issues", tIssue)` at :212-213. The double's analyses use `Issues.#NOPROCESS`, a process the product does not have (platform facts: `created`, then `failed` about 2 s later). `Advance` extends `GameCase`, whose `AnalysesStarted(rounds)` :343-354 polls `Product.Issues.UnsettledAnalysisCount()` every 0.1 s. `Test.Issues.IssuesOf(uid)` :90 reads through the list.
- `src/OcuRush/Engine/PlayThrough.cls`: `PlayDay` calls `DayFault` right after `Turn.Advance` (:503). `DayFault` :617 is `[ Private ]` and reads the day's `OcuRush_Store.Scene` rows (`Kind`, `Facts`), returns `""` when no `expiry` scene has `lots` (:638), then `GoodLotFaults` :672 over `ListRecords("productinventories")`. Fixture design has no slip range, so `SlipFault` and `ThreeKindFault` give "". Read only.
- `src/OcuRush/Test/PlayThroughGameDouble.cls`: subclass of the engine's play-through with process modes (`SetMode`). It already overrides private `PlayDay`, `PlayScene`, `DecisionStatus` and `Quiet`, and `Ready`. `src/OcuRush/Test/PlayThroughFault.cls` (9 tests): `CheckFault(mode, text)` :26 checks `Game` and `Run` for one fault.
- `src/OcuRush/Install/Installer.cls`: `ReloadHeld` :622, with the keep-path condition at :652 (`(tSeason.dayZero = tCopy.dayZero)` is DW-200's conjunct). Read only.
- `src/OcuRush/Test/SeasonReload.cls` (14 tests; `GameCase`): `Reload` :108, `EditedCopy(recommendation, threshold, maxScenes)` :115 (scratch copy of the active season's files), and the model `TestScenesAndRulesAreLoadedAndTheDatasetIsKept` :275. The class doc says its hooks load the installed fixture again when a test left another design or copy active. `fixture-3day`'s `dayZero` is 2026-12-11; its days are 2026-12-14 to 16.
- `docs/handoff/platform-facts.md` :348: "The reset's red" item (the CR's measured cause).
- Probe to reuse, scratch only: `/private/tmp/claude-501/s/278426687371/scratchpad/cr-6-2c/run/ZCRDW215.mac`. Its `Play()` plays one recorded game through `PlayThrough.Game`. `Reset(target, force)` times `PlayThrough.Reset` and jobs `SC.Tasks.MasterTask` `force` s after it begins, printing `settle`, the remainder and the expiry rows. `Sync(d, which)` times `Reset.SyncCubes` (`board` for the ledger cube alone) with the minute task jobbed `d` s after it begins. The CR's outputs are `t5.txt` (reset: hit at 0.21 s, 2.173 s `SyncCubes`) and `t7.txt` (board: hit at 0.01 s, 2.069 s). If the file is gone, rebuild it from this description.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Product/Cubes.cls`: in `CheckEventRows`, a row with no `FinishTime` is another process's row that is still being written. It is skipped: neither a lock failure nor a failure, and not counted as a row of the task's own (so "wrote no row" applies when only such rows exist). Nothing else changes. Correct the docs of `CheckEventRows` and `SynchProductCubes` to state the contract: the task's own rows are finished when it returns, a row it has not finished is another process's and is ignored, and a lost lock of its own is retried. No new member (the `ProductMemberMap` list stays as it is). Fixes DW-215 and DW-205.
- `src/OcuRush/Test/CubeTaskDouble.cls`: (1) `Arm` gains the modes `unfinished-locked` (a finished 20005 row plus an unfinished row) and `unfinished-only` (one unfinished row). `unfinished` keeps its rows (one OK, one unfinished). (2) A writer job modeled on `SynchDouble`: `StartWriter()` jobs `Write()`, which writes unfinished `synch` rows through `WriteBuild(…, "synch", 1)` about every 5 ms. It notes each id under `^OcuRush.Test.CubeTaskDouble("writer", n)`, sets `^OcuRush.Test.CubeTaskDouble("writer")` to "running" once its first row is written, and stops on `("writer","stop")` or after 20 s. `StartWriter` waits up to 10 s for "running", and `StopWriter()` waits up to 10 s for "stopped". `WrittenCount()` gives the rows so far. `Reset` also stops the writer and deletes the rows it noted. Docs updated. Supports DW-215.
- `src/OcuRush/Test/CubeBuild.cls`: (1) rename and rewrite `TestAnUnfinishedSynchRowIsRetried` as `TestAnotherProcesssUnfinishedRowIsNotALostLock`. With `GatewayDouble.RetryOnLock(…, "SynchAllCubes", 2, 0, .tAttempts)`: `unfinished` is OK with 1 attempt; `unfinished-locked` is not OK, with 2 attempts and "locked on all 2 attempts"; `unfinished-only` is not OK, with 1 attempt and "wrote no synch row"; `Arm("unfinished", "build")` through `RebuildAllCubes` is OK with 1 attempt. (2) New `TestTheBoardsSyncDoesNotWaitOnAnotherProcesssUnfinishedRows`: `StartWriter()`, note `WrittenCount()`, then time `Reset.SyncCubes([##class(OcuRush.Engine.Board).#CUBE])` with `$ZHorolog`. Note the count again and `StopWriter()`. Assert the status is OK, the seconds are below 1, and the count rose during the call (the overlap happened). The after hook removes the rows. Integration test for DW-215 and DW-205.
- `src/OcuRush/Test/Advance.cls`: in `TestRerunningPhaseTwoChangesNothing`, replace `Hang 2` and the single read (:211-213) with `Do $$$AssertTrue(..AnalysesStarted(), "the issue's analyses have ended")` and an assertion that `##class(OcuRush.Test.Issues).IssuesOf(tUid)`'s one row has `status` `open` ("the issue is still open after its analysis failed"). Update the method's doc. Fixes DW-221.
- `src/OcuRush/Test/PlayThroughGameDouble.cls`: new mode `no-good-lot` and parameter `NOLOTPART` (a part id no stock holds, for example `OCR-NO-SUCH-PART`). Override private `DayFault(day, record, reply)`. In that mode on day 1, it opens the store's `expiry` scene row of `record.run` and day 1, adds `{"item": NOLOTPART}` to its facts' `lots` and saves it. Then it returns `##super(day, record, reply)`, so the engine's own `DayFault` runs whole. In any other mode it only calls `##super`. Class doc lists the mode. Supports DW-199.
- `src/OcuRush/Test/PlayThroughFault.cls`: new `TestADayWhosePartHasNoGoodLotIsAFault`: `..CheckFault("no-good-lot", "the part " _ <double>.#NOLOTPART _ " has a lot crossing the expiry line and no good lot left.")`. Add the fault to the class doc's list. Fixes DW-199.
- `src/OcuRush/Test/SeasonReload.cls`: (1) `EditedCopy` gains a last argument `dayZero` (when not "", the copy's season file gets that `dayZero`), extended, not copied. (2) New `TestAChangedDayZeroActivatesTheSeasonAgain`: `EditedCopy("", "", "", "2026-12-10")`, then `Reload` succeeds. The output holds `"Season: " _ ..#SEASON _ " active"` and not "scenes and rules loaded". The accepted copy's `dayZero` is 2026-12-10, the game is at day 0 of the next run (`ready`), and `Unclean()` is "". The class's hooks put the installed fixture back. Class doc names the case. Fixes DW-200.
- `docs/handoff/platform-facts.md`: under "The reset's red" (:348), add a "Fixed (Story 6.3)" sentence with the rule (the product's sync waits on its real lock and finishes its own rows; another process's unfinished row is now ignored) and the before and after numbers of AC1 and AC2. Classes are cited by name only.
- Reports: regenerate both `content/*/playthrough.json` (the engine hash changes with `Cubes.cls`) on a fresh test-profile stack from the final tree; `bash ci/gate.sh content` gives `PASS content`.
- `## Verification` results: AC1 to AC5's numbers and one `mutation:` line per AC.

**Acceptance Criteria:**
- AC1 (DW-215, Integration): Given one fresh 2-CPU `local`-profile Rush Week stack with HEAD's `Cubes.cls` loaded ("before") and then the tree's ("after"), when the probe plays `Play()` and then `Reset(target, f)` for `f` = 0.19, 0.21, 0.23, 0.25, 0.27 and 0.29 s on each tree, then each reset's whole seconds, `settle`, remainder and `SyncCubes` step seconds are recorded. After the fix, no reset's remainder is over 1 s and no `SyncCubes` step is over 0.5 s at any offset. Before the fix, each offset whose `SyncCubes` passed 1.5 s is recorded as the reproduction; if none did, that is recorded, and AC2's integration test is the before-and-after evidence. Given the final tree, when `CubeBuild` runs, then `TestAnotherProcesssUnfinishedRowIsNotALostLock` and `TestALockedCubeIsBuiltOnRetry` pass.
- AC2 (DW-205, Integration, click path): Given the same stack, when the probe runs `Sync(d, "board")` for `d` = 0.000 to 0.040 s in 0.004 s steps on each tree, then each call's seconds and the minute task's span are recorded. After the fix, no board sync is over 0.5 s; before the fix, each call over 1.5 s is recorded. Given the after tree, when `ci/content-gate.sh rush-week` runs 6 times, then every run passes with no click over 1 s, and each slowest click's probe (`sent`, `completing`, `facts`, `read`, `settle`, `close`, `state`, `at`) is recorded. A click over 1 s is recorded with its probe and the second of the minute of its `at`. Given another process writing unfinished `synch` rows, when `CubeBuild.TestTheBoardsSyncDoesNotWaitOnAnotherProcesssUnfinishedRows` runs, then it passes, and with the old branch put back it is red. The lead adjudicates DW-205 from these numbers.
- AC3 (DW-221): Given a fresh stack, when `Advance` runs as the first class, then `TestRerunningPhaseTwoChangesNothing` passes, and the method holds no `Hang` with a fixed time.
- AC4 (DW-199, DW-200): Given the final tree, when `PlayThroughFault` and `SeasonReload` run, then `TestADayWhosePartHasNoGoodLotIsAFault` and `TestAChangedDayZeroActivatesTheSeasonAgain` pass, and each goes red under its mutation (Verification).
- AC5: Given the final tree, when the unit batches, both content gates, the install test and the shell suites run on fresh stacks, then all pass: 732 declared and 732 passed (729, plus one new test each in `CubeBuild`, `PlayThroughFault` and `SeasonReload`). Both reports are regenerated and `ci/gate.sh content` passes. The product targets (advance 2 s, click 0.5 s, reset 1 s) and limits (4 s, 1 s, 2 s) are unchanged: `git diff` touches no AD-17 number, `ANALYSISWAIT`, `RetryOnLock` pause, pool or poll.

## Spec Change Log

## Review Triage Log

## Design Notes

**The fix, and why this one (decided in-stage).**
- **A. Chosen.** Skip a row with no `FinishTime` in `CheckEventRows`. The product's sync takes the cube's SYNC lock (30 s wait) before it writes its row and finishes the row before it returns. A build writes its row first and finishes it with 20005 when it loses its 1 s lock. So once our synchronous task has returned, an unfinished row is never ours (inference from the method structure, supported by the measured 0.043 to 0.053 s normal sync). The rule covers both kinds in one place. A real lost lock of our own still reaches `RetryOnLock`, because it is either a finished 20005 row or the task's own 20005 status.
- **B. Rejected: wait on the real lock** (take `^DeepSee.Build(cube,"SYNC")` until the other process finishes, then read its row). It would put a product lock in OcuRush code, outside the Concurrency convention, and add a wait. It would also adopt another process's outcome as ours.
- **C. Rejected: tell rows apart by user or start time.** `CubeEvent` records no process. The minute task's rows interleave with ours in time and can carry the same user.
- Only unfinished rows counts as "the task wrote no row", the existing error, because the task's own row is missing. 2.4's case (another process's in-progress row returned as a failure) stays fixed: such a row is now ignored, not retried.

**What stays unexplained.** In the same window, the minute task's KPI raise can read the event cube before the reset rebuilds it. It then raises issues for the deleted rows, so the 3 s settle wait can run out (t5: `settle` 3.095 s). AD-17 (U-121) leaves that wait out of the reset's seconds, and DW-220 (`wontfix-accepted`) covers the gate not naming it. This story does not change it. After the fix, the t5 case should read about 0.45 s of remainder beside a 3 s settle (inference; AC1 measures it).

**DW-205.** The 2.316 s click was never probed, so its link to this retry is an inference. The CR measured the same 2 s retry in `Board.Close`'s sync (2.069 s). AC2 records the board sync before and after, and the click probe of 6 gates after. The ledger decision is the lead's at adjudication (U-138 (3): it stays open until explained, and a hosted occurrence is a defect).

**Decided in-stage.**
- The fix is option A above. No retry count, pause or wait changes.
- DW-199 goes through `PlayThroughGameDouble`, as every other play-through fault does (`CheckFault`): the double plants one store fact and the engine's `DayFault` runs whole, so `DayFault` stays private and no engine code changes for it.
- DW-221 reuses `GameCase.AnalysesStarted` (a wait for a state) and reads `status` through the list (platform facts: the list answers 200 in every state). A missing process's analysis never reaches `running custom bp` (inference from the measured `created` then `failed`).
- DW-200's copy changes `dayZero` by one day (2026-12-10), still before day 1. The loader requires only a real date.
- The integration test uses a writer job of unfinished rows for the double's cube key (`OCURUSHDOUBLECUBE`, no real cube), so the overlap is certain and nothing real is locked.
- The declared total becomes 732.
- The plan ran no stack: the CR's measurement on `ocr-6-2ccr-m1` stands, and the implement stage measures before and after.
- Split: not needed. One product rule (about 10 lines), test doubles and tests, one implement pass.

**Ledger (Rule 17).** Every owned entry is addressed: DW-215 (the fix, AC1), DW-205 (AC2), DW-221 (AC3), DW-199 and DW-200 (AC4). None is declined.

**Governing ADs.** AD-1 (the fix stays in the gateway's exceptions (a), (c) and (d); the test doubles read only through the gateway or their own rows). AD-5 step 4 (the reset still syncs every cube). AD-7 (`engineHash`: both reports are regenerated). AD-12 (throwaway stacks; the slot is read only). AD-15 (the install's cube builds keep their retry). AD-17 (every number unchanged; the settle wait is not counted, U-121). Conventions: Concurrency (no new lock, no product lock taken), Engine state (test globals only under `^OcuRush.Test.*`).

**Consumes / Consumed-by (Rule 1/2).** No new service: one rule changes in an existing gateway method. Consumers of `Cubes.CheckEventRows` through `SynchAllCubes` and `RebuildAllCubes`, tested against a real instance: `Reset.SyncCubes` by the reset (AC1, gates), by `Board.Close` (AC2, the integration test, gates) and by phase 2 (gates); the install's `BuildProductCubes` (`CubeBuild`, `ci/install-test.sh`). Extended, not copied: `CubeTaskDouble` (modes; the writer reuses `WriteBuild` and follows `SynchDouble`'s job shape), `PlayThroughGameDouble` (a mode, like its others), `SeasonReload.EditedCopy` (one more argument), `GameCase.AnalysesStarted` and `Test.Issues.IssuesOf` (reused), and the CR's probe `ZCRDW215` (reused, scratch only).

## Verification

Run every command from the repository root. First check that `git rev-parse --show-toplevel` equals the working directory the lead passes.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`, and nothing that changes a remote or starts CI. Never read or write `_bmad-output/unattended`, and never run `_bmad/scripts/unattended-inbox.sh`. Never read or grep `deferred-work.md`. Do not edit `epics.md`, the spine, `.claude/` or `_bmad/`. Never paste InterSystems reference source, and never load anything from `irislib/` or `irissys/`. Never `rm` a computed path (Rule 22). Read each document once (Rule 13). Never `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once. Pass all of this, with the working directory, to every subagent.
- Run every command in the foreground with `timeout: 600000`: one class, batch or gate per call, and never two test-runner calls in one message. A call the harness moves to the background is waited for in the same session. Never use `Monitor`.
- **Host guard:** before each `ci/stack.sh up`, time `docker ps`. If it takes over 10 s, start nothing.
- Write only to `ocr-6-3-*` stacks this run starts and removes, at most two at once. The dev slot (`c50-rush-a`, profile `ocurush-slot-a`) is read only. If MCP is used, call `iris_server_info` first.
- Scratch routines and the "before" copy of `Cubes.cls` (`git show HEAD:src/OcuRush/Product/Cubes.cls`) go in the scratchpad, never in the repo. Load them through `docker cp` and `$SYSTEM.OBJ.Load(<path>, "ck")`. Load the tree's file back the same way.
- 🔒 Never print a credential, a seat token, an engine-log row's text or a product error text. Send output to `<scratch>/impl-6-3/` and print only names, counts and seconds.

**Shared surfaces:**
- `CubeEvent` rows of the double's key: `CubeBuild`'s after hook (through `CubeTaskDouble.Reset`) removes the writer's rows as well as the task double's.
- `CubeTaskDouble` modes and `PlayThroughGameDouble` modes: only `CubeBuild` and `PlayThroughFault` use them.
- `SeasonReload.EditedCopy`'s signature: its callers in `SeasonReload` (the new argument is last and optional).
- The renamed `CubeBuild` test: no list, script or doc names it (searched `src`, `ci`, `docs`, `tests/ci`).
- Both `content/*/playthrough.json` (engine hash). The unit total goes from 729 to 732.

Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (loop) `OCR_UNIT_STACK=ocr-6-3-u1 OCR_UNIT_CLASSES='CubeBuild' bash ci/unit-test.sh > <scratch>/impl-6-3/u-<class>.txt 2>&1; echo rc=$?`, then `Advance`, `PlayThroughFault`, `SeasonReload`, `Kit` and `Reset`, one call each, on a fresh `ocr-6-3-u1`. Expected: all pass. Remove `u1` when the loop ends.
- (once) AC1, AC2: a fresh `OCR_STACK_PROFILE=local OCR_STACK_CPUS=2 bash ci/stack.sh up 6-3 m1`. Load `ZCRDW215` and the before `Cubes.cls`. Run AC1's six `Play()` + `Reset(t, f)` pairs and AC2's eleven `Sync(d, "board")` calls, one call per offset or a few per call, each inside 10 minutes. Load the tree's `Cubes.cls` and repeat. Then run `bash ci/content-gate.sh ocr-6-3-m1 rush-week > <scratch>/impl-6-3/k<i>.txt 2>&1; echo rc=$?` 6 times, one per call, with `git checkout -- content/rush-week/playthrough.json` after each. Expected: as AC1 and AC2 say. Record `advanceToReady.max`, `clickToApplied.max` and the slowest clicks' probes, and `reset.max` with its `settle`. Remove `m1`.
- (once) The full unit gate on a fresh `ocr-6-3-f1`: the batches, single classes and per-method runs of `spec-6-2-a-first-draft-of-rush-week-the-whole-week-and-the-result.md`'s `## Verification` (which extends `spec-4-2-…`'s; `CubeBuild` and `Kit` are in batches 1 and 2, and `PlayThroughFault`, `SeasonReload` and `Advance` run alone). Expected: 732 declared, 732 passed. Remove `f1`.
- (once) Hermeticity on a fresh `ocr-6-3-f2`: `CubeBuild`, `Advance`, `PlayThroughFault`, `SeasonReload`, one `unit-test.sh` call per class in that order. Then, on a new fresh `ocr-6-3-f3` (after removing `f2`), the reverse order. Expected: all green both ways. `Advance` runs first in neither order, so also run `Advance` alone as the first class on a fresh stack (this is AC3). Remove each stack.
- (once) Reports on a fresh test-profile `ocr-6-3-cg`: `bash ci/content-gate.sh ocr-6-3-cg fixture-3day`, then `bash ci/content-reload.sh <its iris container> rush-week`, then `bash ci/content-gate.sh ocr-6-3-cg rush-week`. Remove `cg`, then run `bash ci/gate.sh content`. Expected: `PASS content`. Record the timing maxima and probes.
- (once) `OCR_STORY_KEY=6-3 bash ci/install-test.sh > <scratch>/impl-6-3/install.txt 2>&1; echo rc=$?`. Expected: pass. Record the install step's seconds.
- (once, last, with no `ocr-*` stack up) one call each: `bash tests/ci/content-gate.test.sh`, `bash tests/ci/platform-facts.test.sh`, `bash tests/ci/repo.test.sh`, `bash ci/gate.sh paths`, `bash ci/local-paths.sh` and `bash ci/gate.sh shell`. Expected: `PASS`.
- Mutation lines (Rule 19). Apply each to a stack's copy, or put the file back byte for byte (`git status --short` unchanged). Planned:
  - AC1/AC2: `CheckEventRows`' skip of an unfinished row replaced by the old lock branch -> `CubeBuild.TestAnotherProcesssUnfinishedRowIsNotALostLock` red (2 attempts on `unfinished`) and `TestTheBoardsSyncDoesNotWaitOnAnotherProcesssUnfinishedRows` red (about 8 s, an error).
  - AC1 (the lock is still retried): the 20005 branch of `CheckEventRows` treated as OK -> `TestAnotherProcesssUnfinishedRowIsNotALostLock` red (`unfinished-locked` OK in 1 attempt).
  - AC3: `..AnalysesStarted()` given 1 round (no wait) -> `Advance.TestRerunningPhaseTwoChangesNothing` red ("the issue's analyses have ended").
  - AC4: `DayFault`'s `If '$IsObject(tLots) Return ""` made `Return ""` -> `PlayThroughFault.TestADayWhosePartHasNoGoodLotIsAFault` red; `ReloadHeld`'s `(tSeason.dayZero = tCopy.dayZero) &&` deleted -> `SeasonReload.TestAChangedDayZeroActivatesTheSeasonAgain` red.
  - AC5: HEAD's Rush Week report put back -> `ci/gate.sh content` `FAIL`.

**Manual checks:**
- Doc comments state the contract, not the history (Rule 14): the docs of `CheckEventRows`, `SynchProductCubes` and the doubles match the new rule and modes.

## Auto Run Result

Status: ready-for-dev
Blocking condition: none

Planned (halt after planning). The plan ran no stack: the 6.2c code review's measurement stands, and the implement stage measures before and after. Owned ledger: DW-199, DW-200, DW-205, DW-215 and DW-221 are all addressed, and none is declined. Governing ADs: AD-1, AD-5, AD-7, AD-12, AD-15 and AD-17, with no conflict. Declared unit total after the story: 732.
