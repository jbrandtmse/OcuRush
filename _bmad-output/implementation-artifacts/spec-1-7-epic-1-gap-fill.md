---
title: 'Story 1.7: Epic 1 gap-fill'
type: 'bugfix'
created: '2026-12-03'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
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

**Acceptance Criteria:**
- Given a fresh install whose cube rebuild loses a cube's lock to another process, when the lock clears within the retries, then the install finishes with every cube's latest build row OK; when it never clears, then the install stops with a plain message naming the cube and never prints "Install: done" (DW-34; matrix rows 1-3).
- Given `OcuRush.Test.Production`, when it runs 10 times on one stack up at least 5 minutes, then all 10 runs pass and `TestDriftedSettingIsCorrected` stops no job (DW-31).
- Given the full gate, when `ci/gate.sh` runs `shell`, `unit` and `install`, then each prints `PASS` and the unit total equals the declared `Test*` count.

## Spec Change Log

## Review Triage Log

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
- One class per call (loop, `timeout: 600000`), for each of `OcuRush.Test.CubeBuild`, `OcuRush.Test.Kit`, `OcuRush.Test.Production`: `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-1-7-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)[A-Za-z0-9.]+ (passed|failed)$'` -- expected: every line `passed` (CubeBuild 3 tests).
- DW-31 repeat (loop, two calls of 5 sequential runs each, `timeout: 600000`): the Production command above in `for i in 1 2 3 4 5`, on `ocr-1-7-dev` up at least 5 minutes (record `docker inspect -f '{{.State.StartedAt}}' ocr-1-7-dev-iris-1`) -- expected: 10 of 10 `OcuRush.Test.Production passed`. Baseline before the change: 2 of 5 failed.
- `bash ci/stack.sh down ocr-1-7-dev` before the gate.
- `OCR_STORY_KEY=1-7 bash ci/gate.sh shell`, then `... unit`, then `... install` (once, each its own call, `timeout: 600000`) -- each `PASS`; unit total = declared.
- `uv run --no-cache .claude/skills/bmad-architecture/scripts/lint_spine.py --workspace _bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03` (once) -- `"ok": true`.
- Planned mutations (Rule 19; record each as `mutation:`): AC 1 -- `RebuildAllCubes` returns `OnTask`'s status without reading the rows → `TestALockedCubeIsBuiltOnRetry` and `TestInstallStopsWhileACubeStaysLocked` red; the give-up text without the last attempt's text → `TestALockThatNeverClearsFailsNamingTheCube` red. AC 2 -- `DriftQueueAnalysisInterval` calls `UpdateProduction(30)` after `%Save` → `TestDriftedSettingIsCorrected` red on the unchanged-job assertion.

**Shared surfaces:** the unit suite's declared `Test*` count (+3, counted by `ci/unit-test.sh`); the gateway's method list; `ProductCubesBuilt` in `^OcuRush.Config` (restored); the unit stack's cube event log and cube contents (rebuilt after a test); the saved `Queue Issue Analysis` `CallInterval` (restored by `OnAfterOneTest`); `^OcuRush.Test.SynchDouble` (killed after each test); the spine's Conventions table. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-1-7-*`.

## Auto Run Result

Status: ready-for-dev
Blocking condition: none
