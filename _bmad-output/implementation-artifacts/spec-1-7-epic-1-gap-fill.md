---
title: 'Story 1.7: Epic 1 gap-fill'
type: 'bugfix'
created: '2026-12-03'
status: 'done'
baseline_revision: '9b946a86cd3514bb51c5d8203d8060528fc7e545'
baseline_commit: '9b946a86cd3514bb51c5d8203d8060528fc7e545'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
warnings: [multiple-goals, oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** Two known flakes make a red gate meaningless. DW-34: the product's rebuild-all-cubes task returns success when one cube's build lost its lock to the product's minute synch, so the install can print "Install: done" with a product cube unbuilt (measured, see Code Map). DW-31: `OcuRush.Test.Production:TestDriftedSettingIsCorrected` restarts the `Queue Issue Analysis` host and then asks the just-started job to stop; `UpdateProduction` then sometimes fails with `ErrJobNotStopped` (measured: 2 of 5 runs on a stack up 5 to 10 minutes).

**Approach:** DW-34: the gateway checks the cube event log after each run of the product's rebuild task and treats a cube whose build row failed as a failed attempt, so `RetryOnLock` retries a lost lock and otherwise the install stops with a plain message naming the cube. DW-31: the test drifts the setting in the saved configuration only (a new test-support gateway method), so the running host is never restarted and no job is ever asked to stop; the test pins that the host keeps its job.

## Boundaries & Constraints

**Always:**
- Only `OcuRush.Product.Gateway` calls the product, `Ens*` or reads `%DeepSee_CubeManager.CubeEvent`; each new method's doc comment names its AD-1 letter: (c) for the cube build and its log read, (h) for the production drift and job read. Test support methods say "Never part of an install", like the existing `Drift*` methods.
- `RetryOnLock` keeps its rule (retry only when the status's error codes include 20005; any other error returns at once). Its give-up message also carries the last attempt's text without an `ERROR #` prefix, so it names the locked cube.
- `BuildProductCubes(maxAttempts = 5, pauseSeconds = 2, Output attempts)`: the defaults are what the installer uses; output stays captured.
- Tests are self-contained (Rule 19): every test releases any lock it caused, rebuilds the product cubes if it left one unbuilt, restores `ProductCubesBuilt` and the listed production configuration, and waits for a written ready signal before acting.
- Stacks: throwaway `ocr-1-7-*` from `ci/stack.sh`, at most two, removed before the stage ends. The dev slot (`ocurush-slot-a`, namespace `SC`) is only for loading and compiling.

**Never:**
- No change to `README.md`, the Dockerfile, compose, `ci/install-test.sh`'s checks, the installer's step list or its printed lines.
- Never compile the product's production class; never edit `irislib/`/`irissys/`.
- The test never calls `UpdateProduction` right after a host start; no sleep-based "wait until ready" guess.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| DW-34 lock lost once | Another process holds `SalesShipmentCube`'s synch lock during the first rebuild, then releases it | `BuildProductCubes` succeeds; `attempts` >= 2; the cube's latest `build` row is OK with size = `SC_Data.SalesShipment` rows | none |
| DW-34 lock never clears | The lock is held through every attempt | Error after `maxAttempts`; text names `SALESSHIPMENTCUBE` and "locked on all N attempts"; no `ERROR #` | returned to the caller |
| DW-34 install surface (integration) | Kit loaded, `ProductCubesBuilt` 0, the lock held through every attempt; `Installer.StepLoadKit` runs | Error status naming the cube and "not built"; "Kit: product cubes built" not printed; `ProductCubesBuilt` stays 0, so `Run` returns before "Install: done" | install stops |
| DW-34 other failure | A build row fails with a code other than 20005 | Returned at once (one attempt), the product's text kept | returned |
| DW-34 task built nothing | No `build` row written by the attempt | Error "the product's cube task built no cube" | returned |
| DW-31 drift corrected | Saved `CallInterval` drifted to 30 by the test-support method | `EnsureProductionItems` reports exactly `Queue Issue Analysis Adapter CallInterval 30 -> 1`; saved value back to 1; the host's job numbers are unchanged | none |
| DW-31 repeated | `OcuRush.Test.Production` run 10 times on one stack up >= 5 minutes | 10 of 10 pass | the story is not done |

</intent-contract>

## Code Map

- `src/OcuRush/Product/Gateway.cls` -- `BuildProductCubes` (85-94) calls `RetryOnLock(..#CUBETASK, "OnTask", 5, 2)`; `RetryOnLock` (96-119) does `$ClassMethod(class, "%New")` then `$Method(obj, method)`, so the retried unit can be an instance method of the gateway (it extends `%RegisteredObject`). `FindItem` (250) and `SetItemSetting` (262) are the helpers the drift method reuses. `DriftWebApplication`/`DriftPlayerRole`/`DriftProductBI` (425-464) are the test-support pattern to follow. `CaptureStart`/`CaptureStop` (489-509).
- `src/OcuRush/Install/Installer.cls` -- `StepLoadKit` (185-212) and `BuildProductCubes` (216-225) already turn a gateway error into "... The kit is loaded but the product cubes are not built; running the install again builds them." and skip `SetProductCubesBuilt(1)`; `Run` (25-43) returns before "Install: done" on a step error. No change expected.
- `src/OcuRush/Engine/Config.cls` 52/58 -- `ProductCubesBuilt()` / `SetProductCubesBuilt()`.
- `src/OcuRush/Test/Kit.cls` -- `RetryOnLock` doubles and tests (325-369; `TestRetryOnLockGivesUpWithAPlainMessage` must stay green); `TestBuildProductCubesWritesNothingToTheCurrentDevice` (202); `TestLoadStepBuildsCubesAnEarlierRunLeftUnbuilt` (211).
- `src/OcuRush/Test/KitDouble.cls` -- the double pattern (no tests of its own) for the new synch double.
- `src/OcuRush/Test/Production.cls` -- `TestDriftedSettingIsCorrected` (93-105); `OnAfterOneTest` (29-33) restores the list; `SettingValue`/`FindEntry` helpers.
- `src/OcuRush/Test/ScratchCase.cls` -- `CallText` captures a call's output (for the installer-surface test).
- `ci/unit-test.sh` -- counts declared `Test*` methods from `src/OcuRush/Test/*.cls`; new tests join with no edit.
- Reference (read-only, cite by name): `%DeepSee.Utils` `%BuildCube` saves the `build` row ("Build In Progress") before `Lock +^DeepSee.Build(<CUBEKEY>):1`, and on failure stores #20005 (`$$$NoCubeLock`) as `EventStatus` with no `CubeSize`; `%SynchronizeCube` holds `^DeepSee.Build(<CUBEKEY>,"SYNC")` (30 s wait). `Ens.Job` query `Enumerate` (Job, ConfigName, ..., State). `Ens.Director.UpdateProduction` stops only items whose saved configuration differs from the running one. `SC.Core.Tasks.BuildCubes` is deployed without source.
- Measured while planning (2026-12-03, throwaway `ocr-1-7-probe`, removed): the rebuild task builds 8 cubes in order (SalesOrder, SalesOrderLine, SalesShipment, SupplyShipment, ConsolidatedInventory, PredictedInventory, ProductInventory, Issue) in about 4 s, each writing one `build` row. With `^DeepSee.Build("SALESSHIPMENTCUBE","SYNC")` held by another session, `RetryOnLock("SC.Core.Tasks.BuildCubes","OnTask",3,2)` returned OK after 1 attempt; the row read `ERROR #20005: Unable to obtain the lock on cube 'SALESSHIPMENTCUBE' required by '%BuildOneCube'` with empty `CubeSize`; the other 7 cubes built. DW-34's cause is confirmed. The current `OcuRush.Test.Production` failed 2 of 5 runs (`ErrJobNotStopped: Job '2527' failed to stop within 30 seconds`). Drifting `CallInterval` to 30 with `Ens.Config` `%Save` only, then `EnsureProductionItems`: change reported, 8 ms, `ProductionNeedsUpdate` 0 afterwards, and the host's job (658) unchanged.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Product/Gateway.cls` -- (1) `BuildProductCubes(maxAttempts As %Integer = 5, pauseSeconds As %Integer = 2, Output attempts As %Integer)`: `RetryOnLock($CLASSNAME(), "RebuildAllCubes", ...)` inside the capture. (2) New `Method RebuildAllCubes() As %Status` (c): note the highest `%DeepSee_CubeManager.CubeEvent` ID, run `..#CUBETASK`'s `OnTask`, return its error if any; then read the `build` rows with a higher ID: none → error; any failure whose codes lack 20005 → return those failures at once; else any #20005 failures → return them combined (so `RetryOnLock` retries); else OK. (3) `RetryOnLock`'s give-up text ends with "; the last attempt said: <GetOneStatusText of the last status>". (4) New `LatestCubeBuild(cube) As %DynamicObject` (c, read): the latest `build` row of the cube (key upper-cased): `found`, `id`, `size`, `ok`, `message` (no prefix). (5) New `DriftQueueAnalysisInterval() As %Status` (h, test support): sets the shipped value 30 on `Queue Issue Analysis` Adapter `CallInterval` in the saved configuration and `%Save`s, without `UpdateProduction`; reuses `FindItem`/`SetItemSetting`. (6) New `HostJobs(name) As %String` (h, read): the sorted, comma-joined job numbers `Ens.Job:Enumerate` lists for that config name; "" when none.
- `src/OcuRush/Test/SynchDouble.cls` -- new double (no tests), standing in for the product's minute synch: `Start(cube, releaseAfterOneFailure As %Boolean, seconds)` jobs `Hold` and waits up to 10 s for `^OcuRush.Test.SynchDouble(cube)="held"` (error otherwise); `Hold` takes `^DeepSee.Build(<CUBEKEY>,"SYNC")`, notes `LatestCubeBuild(cube).id`, sets "held", and releases when `Stop` asks, when `seconds` pass, or (if `releaseAfterOneFailure`) when the cube's latest build row is newer and not OK; then sets "released". `Stop(cube)` asks, waits up to 10 s for "released", and kills the global.
- `src/OcuRush/Test/CubeBuild.cls` -- new, extends `ScratchCase`, on `SalesShipmentCube`. `OnBeforeAllTests`: the kit must be loaded. `OnBeforeOneTest` saves `ProductCubesBuilt`; `OnAfterOneTest` stops the double, rebuilds the product cubes if `LatestCubeBuild` is not OK, restores the flag. Tests: `TestALockedCubeIsBuiltOnRetry` (`Start(cube,1,60)`, `BuildProductCubes(5,1,.n)` OK, n >= 2, latest row OK, size = `KitTableCounts` of `SC_Data.SalesShipment`); `TestALockThatNeverClearsFailsNamingTheCube` (`Start(cube,0,120)`, `BuildProductCubes(2,0,.n)` not OK, n = 2, text has `SALESSHIPMENTCUBE` and "locked on all 2 attempts", no `ERROR #`); `TestInstallStopsWhileACubeStaysLocked` (`Start(cube,0,120)`, flag 0, `CallText` of `Installer.StepLoadKit` with the stored root and profile: not OK, text has the cube and "not built", output lacks "Kit: product cubes built", flag still 0).
- `src/OcuRush/Test/Production.cls` -- `TestDriftedSettingIsCorrected`: read `HostJobs("Queue Issue Analysis")` (not empty), `DriftQueueAnalysisInterval()` OK, saved value 30, `EnsureProductionItems(List)` OK with exactly one change `Queue Issue Analysis Adapter CallInterval 30 -> 1`, saved value 1, `HostJobs` equal to before ("no job was restarted"). Update the class doc if it describes the old drift.
- `_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md` (Rule 20) -- Conventions "Product defects": replace "retry a cube build that fails on its lock" with "retry a cube build that fails on its lock; the product's rebuild-all task reports success when a cube's build lost its lock, so check each cube's latest build row"; refresh `updated:`; `memlog.py append --type decision --text "Conventions: the product's cube rebuild hides a lost lock; check each cube's build row (DW-34, AD-1 (c))"`; `lint_spine.py` must say `"ok": true`.
- Review patches (pass 1; matrix rows 4 and 5 and AC 1 need these tests):
  - `src/OcuRush/Test/CubeBuild.cls` and a new double class `src/OcuRush/Test/CubeTaskDouble.cls` (plus, if needed, a gateway subclass in `src/OcuRush/Test/` that overrides `CUBETASK` with the double; the double has no tests of its own, like `KitDouble`) -- `TestANonLockFailureIsReturnedAtOnce` (matrix row 4): `RebuildAllCubes` on the subclass, with a task double whose `OnTask` writes one failed `build` row with an error code other than 20005 for a cube key of its own; expect not OK, the product's text kept, no `ERROR #` doubling, and, through `RetryOnLock` on the same subclass, `attempts` = 1. `TestATaskThatBuildsNothingFails` (row 5): a task double whose `OnTask` writes no row; expect not OK with the text "built no cube". Each test removes any log row its double wrote and leaves the real cubes' latest rows untouched; each is self-contained and passes in either order.
  - `src/OcuRush/Test/CubeBuild.cls` -- `TestInstallSucceedsWhenALockClears` (AC 1, first half, through the installer's own defaults): `SynchDouble.Start(cube,1,60)`, `ProductCubesBuilt` 0, `CallText` of `Installer.StepLoadKit` as in the existing install test: OK, output has "Kit: product cubes built", `ProductCubesBuilt` is 1, `LatestCubeBuild(cube).ok`.
  - `src/OcuRush/Product/Gateway.cls` `HostJobs` -- list only rows whose `State` column is `Alive` (the query also lists dead jobs with their old numbers, and `TestDriftedSettingIsCorrected`'s wait and its "no job was restarted" comparison must read live jobs only); doc comment says so.
  - For each new test add its `mutation:` line to `## Verification` (name the mutation, apply it, observe red, revert, tree byte-identical): rows 4 and 5 (classify every failure as a lock failure; drop the "built no cube" return), AC 1 (default `maxAttempts` 1), `HostJobs` (drop the `Alive` filter, where a dead row is staged by the test only if it can be staged without touching the production's state; otherwise record why it cannot).

**Acceptance Criteria:**
- Given a fresh install whose cube rebuild loses a cube's lock to another process, when the lock clears within the retries, then the install finishes with every cube's latest build row OK; when it never clears, then the install stops with a plain message naming the cube and never prints "Install: done" (DW-34; matrix rows 1-3).
- Given `OcuRush.Test.Production`, when it runs 10 times on one stack up at least 5 minutes, then all 10 runs pass and `TestDriftedSettingIsCorrected` stops no job (DW-31).
- Given the full gate, when `ci/gate.sh` runs `shell`, `unit` and `install`, then each prints `PASS` and the unit total equals the declared `Test*` count.

### Review Findings

Code review 2026-12-03 (first review; tier full-opus; layers blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor; 28 raw findings, 19 entries after grouping: high 0, medium 0, low 19). Rule 3: the install surface is exercised on a real instance by `ci/install-test.sh` and by `Test.CubeBuild`'s two `StepLoadKit` tests. Rule 6: AD-1, AD-12, AD-15 and AD-17 hold. Every new in-process method names its letter; the spine edit is a Conventions row only.

- [x] [Review][Patch] The give-up message runs into the installer's next sentence: it ended with the product's #20005 text, which has no period, so the install printed "...required by '%BuildOneCube' The kit is loaded..." (low, fix-risk low; acceptance-auditor + blind-hunter). It now closes with a period unless the text has one. Pinned by `TestInstallStopsWhileACubeStaysLocked` [src/OcuRush/Product/Gateway.cls:189]
- [x] [Review][Patch] The task's own error branch of `RebuildAllCubes` had no test (low, fix-risk low; verification-gap + blind-hunter). Added the "error" mode to `CubeTaskDouble` and `TestATaskErrorIsReturnedAtOnce` [src/OcuRush/Test/CubeBuild.cls:139]
- [x] [Review][Patch] `RebuildAllCubes` is public and ran the product's task without capturing its output, against the gateway's "Nothing here writes to the current device" (low, fix-risk low; blind-hunter). It now captures the task's output itself, exception-safe. The double prints a line, and `TestATaskThatBuildsNothingFails` asserts that nothing reaches the device [src/OcuRush/Product/Gateway.cls:108]
- [x] [Review][Patch] `TestDriftedSettingIsCorrected` asserts exactly one change but never checked its starting state (low, fix-risk low; verification-gap). It now starts with `CheckListedConfiguration("before the drift")`, a read that restarts nothing [src/OcuRush/Test/Production.cls:98]
- [x] [Review][Patch] The measured behavior of the sourceless `SC.Core.Tasks.BuildCubes` (success after a lost lock) and the `UpdateProduction` just-started-job race were not in the handoff that CLAUDE.md sends agents to for stubs (low, fix-risk low; blind-hunter). Added to `docs/handoff/platform-facts.md`, as Story 1.2 did [docs/handoff/platform-facts.md:12]
- [x] [Review][Patch] AC 3 had no `mutation:` line (low, Rule 19; verification-gap). Applied, observed red, reverted; the line is under `## Verification`.
- [x] [Review][Defer] `RebuildAllCubes` reads every `build` row after its start ID, so the product's own midnight rebuild (`SC_SCDailyTask` runs `SC.Core.Tasks.BuildCubes` at 00:00) overlapping an install or unit run is read as this run's. An in-progress row (5001) fails at once; a 20005 row costs a retry; it is never a false pass (low, fix-risk med: the log has no writer column, and skipping unfinished rows is unproven for the product's own failure path; acceptance-auditor + edge-case-hunter + verification-gap) [src/OcuRush/Product/Gateway.cls:116] — deferred: DW-38 wontfix-accepted, reopen_if an install or unit run fails in `RebuildAllCubes` near 00:00 container time
- [x] [Review][Defer] `OcuRush.Test.GatewayDouble` inherits every gateway method under a Test class name (low, by-design: Spec Change Log, review patch pass 1; acceptance-auditor) [src/OcuRush/Test/GatewayDouble.cls:4] — deferred: occurrence on DW-26 (owner 1-3), so 1.3's letter test sets its scope for gateway subclasses in `OcuRush.Test`

Verification by the review: gate `shell` PASS (33), `unit` PASS (53 passed, 53 declared), `install` PASS (31 s) on the patched tree; `OcuRush.Test.CubeBuild` 3 of 3 runs passed (7 of 7 tests each) on `ocr-1-7-dev` with the product's minute synch running. On the dev slot the product's minute task wrote only `synch` rows, 6 cubes in about 25 ms a minute, so the `CubeEvent = 'build'` filter excludes them and the double's 8 s lock wait is never approached. DW-31 repeat after the review's change to `TestDriftedSettingIsCorrected`: `OcuRush.Test.Production` 10 of 10 passed, one run per session, 16:02:33Z to 16:02:38Z, on `ocr-1-7-dev` started 15:57:27Z (more than 5 minutes up); no `ErrJobNotStopped`. Every `ocr-1-7-*` resource is removed.

Rejected (19 entries in all; these 11 are not patched or deferred):
- low, by-design: `CubeTaskDouble` writes and deletes cube event log rows outside the gateway. It stands in for the product's task, which writes those rows; recorded in the Spec Change Log. `%DeepSee` is the platform, not the product, `Ens*` or `Security.*` (acceptance-auditor + blind-hunter).
- low, wontfix-theoretical: a cube that fails before `%DeepSee.Utils` saves its build row, or that the task skips, passes. It needs a product cube class that cannot be built, which the shipped image does not have. `ci/install-test.sh` keeps its per-cube size check, and the spine row's wording asks for at least what the code does (acceptance-auditor + edge-case-hunter + blind-hunter).
- low, wontfix-theoretical: a build row that `%OpenId` cannot open is counted and skipped. It was selected a statement earlier, and only `CubeTaskDouble.Reset` deletes rows (edge-case-hunter).
- low, by-design: `HostJobs` and `DriftQueueAnalysisInterval` use letter (h), whose text says "at install". This follows 1.4's lettered reads (`WorkflowRoleExists`) and the lead's DW-26 ruling for test-support methods; it is the same scope question as U-2 (acceptance-auditor).
- low, by-design: "never prints Install: done" rests on `Run`'s unchanged step loop. The Design Notes decided the install-level tests call `StepLoadKit` (verification-gap).
- low, wontfix-theoretical: `LastCubeEventId` returns 0 when the `MAX(ID)` query fails, so the whole log is read. That is a loud failure on a `%`-class table every namespace has. The triage note's premise is corrected here, not in the log (edge-case-hunter).
- low, wontfix-theoretical: `maxAttempts` below 1. No caller passes it (edge-case-hunter).
- low, no user harm: no unit test now runs `EnsureProductionItems` against a running host whose value differs. The install runs that path and fails on an error, and the shipped container restarts after the build, so the running value is the saved one (edge-case-hunter + blind-hunter).
- low, no harm: `Ens.Job:Enumerate` marks dead jobs as a side effect, as the product's own monitor does when it lists jobs (edge-case-hunter).
- low: `HostJobs`'s `Alive` filter has no red test. Without it a dead row could only end the wait early and fail the test, never hide a restart. A seam to stage one adds surface (blind-hunter).
- low, by-design: `HostJobs` is not marked test support (the spec says read, as 1.4's reads), uses `%ResultSet`, and ignores `Execute`'s status. A failed query fails the test's first assertion (blind-hunter).

## Spec Change Log

- Implementation, small decisions within the intent: `LatestCubeBuild` also returns `codes` (the row's error numbers), because the product's in-progress build row is itself an error status ("Build In Progress"), so `SynchDouble` releases on error number 20005 rather than on "not OK". `TestDriftedSettingIsCorrected` first waits up to 30 s for `HostJobs` to list a job (a signal read from the product, not a guess), because the test before it in a repeated run restarts the production. The give-up message is not given a closing period, so it reads as the spec words it.
- Review patch pass 1: the task double is swapped in by `OcuRush.Test.GatewayDouble` (a Test-side subclass of the gateway that overrides `CUBETASK`; no production change beyond `HostJobs`). In its "mixed" mode `OcuRush.Test.CubeTaskDouble` writes two failed build rows for a cube key of its own (`OCURUSHDOUBLECUBE`), one that lost its lock (20005) and one that did not, because with a lone non-lock row "classify every failure as a lock failure" returns the same status and cannot turn the test red; mixed, a wrong classification makes `RetryOnLock` retry. Its "none" mode writes no row. The double is the one test-side writer of the cube event log and deletes its rows in `Reset`, called from `CubeBuild.OnAfterOneTest`. `HostJobs` lists only `Alive` rows.

## Review Triage Log

### 2026-12-03 — Review pass
- verdicts: 32 findings — high 0, medium 2, low 27, false 3, maybe-false 0
- findings:
  - `[low]` `[reject]` Blind: `RebuildAllCubes` could count a build row from another process or one still running — the task is synchronous so none of its own rows is in progress, the product's synch writes `synch` rows (filtered out by `CubeEvent = 'build'`), and a second concurrent installer is not a supported case; a guard adds branches for a case not shown reachable.
  - `[medium]` `[patch]` Blind + Verification-gap: matrix rows 4 (non-lock failure) and 5 (task built nothing) have no test — added `TestANonLockFailureIsReturnedAtOnce` and `TestATaskThatBuildsNothingFails` over `CubeTaskDouble` and `GatewayDouble`; mutations recorded.
  - `[false]` `[reject]` Blind: `TestDriftedSettingIsCorrected` passes with no job — `AssertTrue(tJobs '= "")` records a failure when the wait ends with none, so the test goes red.
  - `[low]` `[reject]` Blind: restart check reads `HostJobs` right after `EnsureProductionItems` — the drift is in the saved configuration only, so no restart is asked for; measured 8 ms, jobs unchanged; 10 of 10 runs pass.
  - `[low]` `[reject]` Blind: `SynchDouble` stale "held" state, `Start` not checking an earlier holder, no Try/Catch in `Hold` — a holder dies only on an unexpected error in a test double; `Stop` reports it with a clear message; no everyday path.
  - `[low]` `[reject]` Blind: `maxAttempts` below 1, and the retry cost is undocumented — the only caller passes 5 or a test's own value; a guard adds a branch for no reachable call. The retry cost is in the spec's AD-17 note.
  - `[low]` `[reject]` Blind: the spine "Product defects" row is long and mixes styles — cosmetic, and the spec task states the wording.
  - `[low]` `[reject]` Edge: an in-progress row with empty `EventStatus` makes a blank status — same non-reachable concurrency as the first Blind row.
  - `[low]` `[reject]` Edge: a fetch error mid-loop could give a partial read — theoretical, a failed SQL fetch on a local table; the added guard is a new branch.
  - `[low]` `[reject]` Edge: a failed `MAX(ID)` query returns 0 — theoretical (the same table was readable a statement earlier).
  - `[low]` `[reject]` Edge: a row with 20005 plus another code counts as a lock failure — the spec's rule is "codes include 20005 retries", the same as `RetryOnLock`; by design.
  - `[low]` `[reject]` Edge: `maxAttempts` below 1 — same as the Blind row.
  - `[low]` `[reject]` Edge: the give-up text names only the first lock failure — the spec says the last attempt's text via the first error text; it names a locked cube, which is the AC.
  - `[low]` `[reject]` Edge: `SynchDouble` orphan holder when `Start` times out — narrow window, test-only, and the holder's own `seconds` bounds it.
  - `[low]` `[reject]` Edge: `Stop` with a stale state — same as the Blind `SynchDouble` row.
  - `[low]` `[reject]` Edge: a concurrent `UpdateProduction` during the drift — theoretical; the unit stack runs one test at a time.
  - `[low]` `[reject]` Edge: `Ens.Job:Enumerate` execute failure reads as no jobs — the first assertion (`the host has a job`) fails, so a failure is not hidden.
  - `[low]` `[reject]` Edge claim: each cube's row is not checked, so a cube the task skips passes — decided in-stage in Design Notes (status of the rows the task wrote covers the measured failure; `ci/install-test.sh` keeps its size check); by design.
  - `[low]` `[reject]` Edge claim: `Hold` releases only on 20005 — decided in the Spec Change Log; releasing on "not OK" would let go on the in-progress row; by design.
  - `[low]` `[reject]` Edge claim: mixed-code classification — same as the mixed-code row above.
  - `[medium]` `[patch]` Verification-gap: nothing runs the install step with a lock that clears and the installer's own defaults, so AC 1's first half has no install-level pin — added `TestInstallSucceedsWhenALockClears`; mutation (default `maxAttempts` 1) turns it red.
  - `[low]` `[patch]` Verification-gap: `HostJobs` lists dead jobs (`State` Dead, old numbers), so the wait and the unchanged-job comparison could read a dead row — `HostJobs` now lists only `Alive` rows. No red test can stage a dead row without writing the product's job table; the reason is recorded under `## Verification`.
  - `[low]` `[reject]` Verification-gap other: the lock holder is time-bound (120 s) while the install test needs about 28 s — a 4x margin, measured by the 10-run and gate passes.
  - `[low]` `[reject]` Verification-gap other: a slow holder start could leak the lock — same as the `SynchDouble` orphan row.
  - `[false]` `[reject]` Verification-gap other: no recorded run results — `## Auto Run Result` is written at finalize; the gate and repeat results are recorded there.
  - `[low]` `[reject]` Intent audit: the lock holder is a double, not the product's own synch — the product's synch cannot be staged on demand; the double takes the same lock the product's code takes (`^DeepSee.Build(<KEY>,"SYNC")`), measured at planning.
  - `[low]` `[reject]` Intent audit: the install test calls `StepLoadKit`, not `Run` — decided in-stage in Design Notes; `Run` reloads and compiles every class.
  - `[false]` `[reject]` Intent audit: `EnsureProductionItems` still calls `UpdateProduction` — it does so only when a running host's setting differs, and with a saved-only drift the running value matches, so no job stops (measured, 10 of 10).
  - `[low]` `[reject]` Intent audit: "job listed" as the ready signal is not a start-up signal — with the `Alive` filter it is a written signal from the product's job table; no sleep guess.
  - `[low]` `[reject]` Intent audit: the spine row is an edit the intent did not ask for — it is the spec's own Rule 20 task.
  - `[low]` `[reject]` Intent audit: the 10-run repeat and "install up at least 5 minutes" are not in the diff — they are verification commands, run and recorded below.
  - `[low]` `[reject]` Intent audit: `TestRestartKeepsConfig` still restarts the production — it is unchanged by design and is not the flaky test.


## Design Notes

**Governing decisions:** AD-1 (letters (c) cube build and its log read, (h) production drift and job read; tests reach product state only through the gateway or doubles), AD-12 (throwaway `ocr-1-7-*` stacks, the local gate), AD-15 (one idempotent installer; a step error stops `Run` before "Install: done"; a re-run builds cubes an earlier run left unbuilt), AD-17 (timing: retries cost nothing normally; worst case about 5 x 4 s + 4 x 2 s = 28 s on lock contention, inside the 360 s install-test limit; install measures about 30 s). Convention "Product defects".

**Ledger inbox (Rule 17):** DW-34 → Gateway tasks (1)-(4), `SynchDouble`, `Test.CubeBuild`, matrix rows 1-5, AC 1. DW-31 → Gateway tasks (5)-(6), `Test.Production`, matrix rows 6-7, AC 2.

**Decided in-stage:**
- DW-34 checks each cube's build row status, not sizes against table counts (the epic context's earlier idea): the status is what the measured failure sets, and it covers all 8 cubes, including ones with no kit table; `ci/install-test.sh` keeps its size check. A lost lock retries the whole product task (about 4 s) rather than one cube with `%DeepSee.Utils`: one build path, the product's own.
- DW-31 is restructured, not given a readiness wait: no documented signal says a just-started job will honor a stop, and removing the restart removes the race. The restart path stays covered by the install (StepProduction changes 30 -> 1 on the running production; `ci/install-test.sh` checks the line) and by `TestRestartKeepsConfig`. No install guarantee or README claim changes, so no veto-window item.
- The lock holder is a test double (`OcuRush.Test.SynchDouble`, like `KitDouble`): it stands in for the product's minute synch and takes the same lock; it reads the log only through `Gateway.LatestCubeBuild`.
- The retried unit is an instance method of the gateway, so `RetryOnLock` is reused unchanged in shape (Rule 2).
- The install-surface test calls `Installer.StepLoadKit`, not `Run`: `Run` reloads and compiles every class, which a unit test must not do; a step error returning before "Install: done" is `Run`'s existing loop (Installer.cls 33-38). Lock contention cannot be staged inside `docker build`, so the install test is not changed.

**Integration ACs:** consumer `OcuRush.Install.Installer.StepLoadKit` calls `Gateway.BuildProductCubes` and stops the install with the cube named (`TestInstallStopsWhileACubeStaysLocked`, real instance, real lock).
**Consumes:** 1.2's `Installer`, `Gateway.RetryOnLock`, `Engine.Config`; 1.4's `EnsureProductionItems`, `ProductionItems`, `Test.Production`; 1.1's stacks and gate.
**Consumed-by:** 1.6 (the `BI/Late/` cube builds through `RetryOnLock`; `LatestCubeBuild` can check them); 2.5, 2.6, 3.3 (add production items; their tests can use `HostJobs`); every later story's unit gate.
**Extend, don't copy (Rule 2):** `RetryOnLock` and `BuildProductCubes` are extended; `DriftQueueAnalysisInterval` follows the `Drift*` siblings and reuses `FindItem`/`SetItemSetting`; `SynchDouble` follows `KitDouble`.

**Observation for the lead (inference):** the same just-started-job race could hit any future code that calls `UpdateProduction` seconds after a production or host start; the install's single update runs well after start.

## Verification

**Commands:**
- `bash ci/stack.sh up 1-7 dev` (loop, `timeout: 600000`) -- a stack of the current tree; after a code change, `bash ci/stack.sh down ocr-1-7-dev` then up again.
- One class per call (loop, `timeout: 600000`), for each of `OcuRush.Test.CubeBuild`, `OcuRush.Test.Kit`, `OcuRush.Test.Production`: `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-1-7-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)[A-Za-z0-9.]+ (passed|failed)$'` -- expected: every line `passed` (CubeBuild 7 tests).
- DW-31 repeat (loop, two calls of 5 sequential runs each, `timeout: 600000`): the Production command above in `for i in 1 2 3 4 5`, on `ocr-1-7-dev` up at least 5 minutes (record `docker inspect -f '{{.State.StartedAt}}' ocr-1-7-dev-iris-1`) -- expected: 10 of 10 `OcuRush.Test.Production passed`. Baseline before the change: 2 of 5 failed.
- `bash ci/stack.sh down ocr-1-7-dev` before the gate.
- `OCR_STORY_KEY=1-7 bash ci/gate.sh shell`, then `... unit`, then `... install` (once, each its own call, `timeout: 600000`) -- each `PASS`; unit total = declared.
- `uv run --no-cache .claude/skills/bmad-architecture/scripts/lint_spine.py --workspace _bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03` (once) -- `"ok": true`.
- Planned mutations (Rule 19; record each as `mutation:`): AC 1 -- `RebuildAllCubes` returns `OnTask`'s status without reading the rows → `TestALockedCubeIsBuiltOnRetry` and `TestInstallStopsWhileACubeStaysLocked` red; the give-up text without the last attempt's text → `TestALockThatNeverClearsFailsNamingTheCube` red. AC 2 -- `DriftQueueAnalysisInterval` calls `UpdateProduction(30)` after `%Save` → `TestDriftedSettingIsCorrected` red on the unchanged-job assertion.
- mutation: `RebuildAllCubes` returns `OnTask`'s status without reading the rows -> `TestALockedCubeIsBuiltOnRetry` (attempts 1, latest row not OK) and `TestInstallStopsWhileACubeStaysLocked` (step returns OK) red, and `TestALockThatNeverClearsFailsNamingTheCube` red too; reverted, the tree is byte-identical (ran on `ocr-1-7-dev`, 2026-12-03).
- mutation: the give-up text without "; the last attempt said: ..." -> `TestALockThatNeverClearsFailsNamingTheCube` and `TestInstallStopsWhileACubeStaysLocked` red on the cube-name assertion; reverted.
- mutation: `DriftQueueAnalysisInterval` calls `UpdateProduction(30)` after `%Save` -> `TestDriftedSettingIsCorrected` red on "no job was restarted"; reverted.
- mutation: `RebuildAllCubes` treats every failed row as a lock failure (`If 1 {` for the lock-code test) -> `TestANonLockFailureIsReturnedAtOnce` red (the text is the lock text and `attempts` is 5, not 1); reverted, the gateway file is byte-identical (checked by `shasum`; ran on `ocr-1-7-dev`, 2026-12-03).
- mutation: `RebuildAllCubes` without the "built no cube" return -> `TestATaskThatBuildsNothingFails` red (status OK); reverted, byte-identical.
- mutation: `BuildProductCubes` default `maxAttempts` 1 instead of 5 -> `TestInstallSucceedsWhenALockClears` red (step error "locked on all 1 attempts", cubes not recorded as built, cube's latest row not OK); the other five `CubeBuild` tests stayed green because they pass their attempts; reverted, byte-identical.
- mutation: `HostJobs` without the `Alive` filter -> `OcuRush.Test.Production` stayed green, so there is no test for it, by design. A dead row cannot be staged without touching the production: `Ens.Job:Enumerate` lists a dead job only from a `Z` subscript of the product's own job table (`^IRIS.Temp.EnsJobStatus`), which only a crashed job leaves (a measured production restart leaves none), so a test would have to write that table, outside the gateway, or kill a job of the running production. The filter is read from the query's `State` column as documented in `Ens.Job`'s `EnumerateFetch`.
- mutation (code review): `RetryOnLock`'s give-up text without its closing period -> `TestInstallStopsWhileACubeStaysLocked` red ("...required by '%BuildOneCube' The kit is loaded..."); reverted, byte-identical (`shasum`; gate `unit` on `ocr-1-7-unit`, 2026-12-03).
- mutation (code review): `RebuildAllCubes` without `If $$$ISERR(tSC) Return tSC` after the task -> `TestATaskErrorIsReturnedAtOnce` red ("the task's own error is returned"); reverted, byte-identical.
- mutation (code review): `RebuildAllCubes` without its `CaptureStart`/`CaptureStop` -> `TestATaskThatBuildsNothingFails` red ("nothing reached the current device"); reverted, byte-identical.
- mutation (code review, AC 3): `OcuRush.Test.CubeBuild.OnBeforeAllTests` always returns its error -> gate `unit` FAIL "only 46 of 53 declared Test* methods ran"; reverted, byte-identical.

**Shared surfaces:** the unit suite's declared `Test*` count (+7, counted by `ci/unit-test.sh`); the gateway's method list; `ProductCubesBuilt` in `^OcuRush.Config` (restored); the unit stack's cube event log and cube contents (rebuilt after a test); the saved `Queue Issue Analysis` `CallInterval` (restored by `OnAfterOneTest`); `^OcuRush.Test.SynchDouble` (killed after each test); the spine's Conventions table. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-1-7-*`.

## Auto Run Result

Status: done
Blocking condition: none

**Summary:** DW-34: `BuildProductCubes` now retries `RebuildAllCubes`, which runs the product's cube task and reads the new `build` rows of the cube event log, so a lost cube lock (error 20005) is retried and any other failure or a task that wrote no row is returned; `RetryOnLock`'s give-up text ends with the last attempt's text, naming the cube. DW-31: `TestDriftedSettingIsCorrected` drifts `CallInterval` in the saved configuration only (`DriftQueueAnalysisInterval`), reads live job numbers with `HostJobs`, and pins that the host keeps its job. The spine's "Product defects" convention names the hidden lost lock.

**Files changed:**
- `src/OcuRush/Product/Gateway.cls` -- `BuildProductCubes` arguments, `RebuildAllCubes`, `LastCubeEventId`, `LatestCubeBuild`, `DriftQueueAnalysisInterval`, `HostJobs`, `RetryOnLock` message.
- `src/OcuRush/Test/CubeBuild.cls` (new) -- six tests on `SalesShipmentCube` and a double task.
- `src/OcuRush/Test/SynchDouble.cls` (new) -- stands in for the product's minute synch lock.
- `src/OcuRush/Test/CubeTaskDouble.cls`, `src/OcuRush/Test/GatewayDouble.cls` (new) -- a cube task and a gateway subclass for matrix rows 4 and 5.
- `src/OcuRush/Test/Production.cls` -- `TestDriftedSettingIsCorrected` restructured.
- `_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md` -- Conventions "Product defects" row; memlog entry; lint `"ok": true`.

**Review findings:** 32 findings; patches applied 3 (two medium: the row 4 and 5 tests, the install-level success test; one low: `HostJobs` live jobs only); deferred 0; rejected 29, each with its reason in the Review Triage Log.

**Follow-up review recommended:** true. Two medium patches landed, and one patch has no red test: the `HostJobs` `Alive` filter, because a dead job row cannot be staged without writing the product's job table. The new double-based tests (rows 4 and 5) are pinned by recorded mutations.

**Verification performed (after the last patch):** `OCR_STORY_KEY=1-7 bash ci/gate.sh shell` PASS (33 checks); `unit` PASS (52 passed, 52 declared); `install` PASS (32 s); `lint_spine.py` `"ok": true`; `OcuRush.Test.CubeBuild` 6 of 6 passed (twice, and once in each order with `Production`), `OcuRush.Test.Kit` passed; the DW-31 repeat: `OcuRush.Test.Production` 10 of 10 passed, one run per call, 15:19:02Z to 15:19:33Z on `ocr-1-7-dev`, which started at 2026-12-03T15:13:56Z (5 minutes or more); the earlier implement pass also passed 10 of 10 on a different stack. Mutations recorded in `## Verification`. Every `ocr-1-7-*` container, volume, network and image is removed.

**Residual risks:** `TestInstallStopsWhileACubeStaysLocked` takes about 28 s (five real attempts). `SynchDouble` waits up to 8 s for its lock, so the product's own minute synch holding that cube at that moment could fail a test's start with a clear error. The DW-31 pass bar rests on 10 runs on one stack.
