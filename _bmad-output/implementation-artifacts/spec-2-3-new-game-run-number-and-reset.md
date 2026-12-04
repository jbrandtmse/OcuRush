---
title: 'Story 2.3: New game, run number and reset'
type: 'feature'
created: '2026-12-03'
status: 'done'
baseline_revision: '8a0583f0daaa4734ecd7628ffe8cf9accbeca67b'
baseline_commit: '8a0583f0daaa4734ecd7628ffe8cf9accbeca67b'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** There is no game yet. Nothing counts runs, nothing says which game day it is, and nothing can put the warehouse back to day 0 after a game has changed it. Every later story (advance, scene, choice, play-through, the seat) needs a new game that starts exactly where the season starts. Also, an install re-run cannot resume an `ActivateSeason` that stopped after its rows loaded (DW-51).

**Approach:**
- Add the run number (`^OcuRush.Run`), the game row (`OcuRush.Store.Game`), the one game clock (`OcuRush.Engine.Clock`), the reset registry (`OcuRush.Engine.ResetRegistry`), the starting snapshot with its fingerprint (`OcuRush.Engine.Snapshot`), and reset and new game (`OcuRush.Engine.Reset`).
- `ActivateSeason` keeps its record right after its rows load (DW-51) and takes the snapshot as its last step.
- The installer gains its AD-15 step "reset to day 0" as a new game.
- The parts of AD-5's reset whose artifacts do not exist yet (issues, analyses, options, workflow tasks, scene processes, the OcuRush queues) move to the stories that create them (Design Notes, for the lead's ruling).

## Boundaries & Constraints

**Always:**
- `^OcuRush.Run` is the run number (0 when unset). Only `NewGame` changes it, by exactly one (AD-5).
- `OcuRush.Store.Game` is one row: `Season`, `Day` (0 at a new game), `Date` (ISO `YYYY-MM-DD`), `Status` (`resetting` or `ready`). `Clock.Today()` returns its `Date`, or "" when there is no row. No other method gives "today" (AD-19).
- `Reset(oldRegistry As %Boolean = 0)`, in this order. On any error it returns the error, and `Status` stays `resetting`. The next `Reset` or `NewGame` runs in full, which is how a stopped reset recovers.
  1. Precondition, changing nothing when it fails: a season is active, and `Snapshot.Matches(Active.Dataset())` is true. That means the snapshot's dataset equals the active dataset and its registry signature equals the current registry. With `oldRegistry` 1, which only `ActivateSeason` passes, the dataset alone must match.
  2. Under `^OcuRush.Lock("world")` (10 s timeout; an error if the lock is not taken): set `Status` to `resetting`, creating the row if there is none, then release the lock.
  3. Outside the lock, through the gateway's documented REST (passing `context` `{"run": <current run>}`), for each registry table in order:
     - list its rows (`ListRecords`);
     - `DELETE` every row whose `uid` starts `OCR-`;
     - for a table the snapshot holds rows for, `PATCH` every row whose values differ from its snapshot row's, comparing and sending only the keys the snapshot row holds.
     
     For those tables, stop with an error naming the table and uid when a snapshot row is missing, or when a row is neither `OCR-` nor in the snapshot.
  4. Sync the cubes: the product's cubes (`Cubes.SynchProductCubes`, new, letter (a)) and OcuRush's three cubes (`Cubes.BuildOwnCubes` with `CustomObjects.List().cubes`, letter (d)).
  5. Under the lock:
     - clear the store: every `OcuRush.Store.*` class's rows except `Store.Game`, but in `Store.CallLog` only the rows whose `Run` is not empty;
     - set `Game` to `Season` = `Active.Id()`, `Day` 0, `Date` = the active copy's `dayZero`, `Status` `ready`.
  
  `Reset` never changes `^OcuRush.Run`.
- `NewGame(Output run)` is `Reset` with one difference: in phase 2, under the same lock, it also does `$Increment(^OcuRush.Run)`. It returns the new run.
- `InProgress()` is 1 while `Status` is `resetting`. It is the check that later mutating routes answer `409 reset-in-progress` from (AD-5).
- No lock holder waits on a REST call or the production (Conventions, Concurrency): the REST work runs between the two locked phases.
- `Snapshot.Take(dataset)`:
  - for each registry table that has columns, keeps each row's listed columns as JSON text, keyed by uid, read through `ListRecords`;
  - refuses, writing nothing, when any registry table holds an `OCR-` row;
  - then stores the starting fingerprint and the registry signature;
  - writes the dataset last, so a stopped take is no snapshot.
- The fingerprint (`Snapshot.Fingerprint`) is read through documented REST and the cube event log:
  - `tables`: for each registry table in registry order, `rows`, plus `units` and `dollars` as sums of the registry's named columns where the entry names them;
  - `ledgerCubeFacts` (`LatestCubeBuild("OcuRushLedgerCube").size`);
  - `issues` (the size of `ListRecords("issues")`).
  
  Equality is `%ToJSON()` equality.
- `ActivateSeason`'s order becomes:
  1. Load the content.
  2. Check the kit.
  3. Generate.
  4. Decide the load. These first four are unchanged.
  5. When it loads: `Config.SetProductCubesBuilt(0)`, then `LoadKit`.
  6. **`Keep`** (DW-51).
  7. `CheckSeasonCounts`.
  8. Rebuild the product cubes when it loaded, when the season was not recorded before, or when `Config.ProductCubesBuilt()` is 0.
  9. Snapshot. If `Snapshot.Matches(dataset)`, take nothing and print `Snapshot: dataset <12 hex> already taken`. Otherwise:
     - if the old snapshot's dataset equals `dataset` (the registry changed), run `Reset(1)` first, which restores what the old snapshot holds;
     - then `Take`;
     - then print `Snapshot: taken for dataset <12 hex> (SC_Data.ProductInventory <n> rows)`, listing each table with snapshot rows.
  10. Print the `Season:` line, with its text unchanged and its time covering the whole activation.
- The installer appends `StepNewGame` after `StepActivateSeason`, for every profile. It prints `Game: new game, run <n>, day 0 (<dayZero>) in <s.s> s`. The seconds are a call timing (AD-19).
- Product access only through `OcuRush.Product.*` (AD-1). Documented REST needs no letter. No class runs SQL on `SC_Data`, test classes included. The tests write game rows only through the documented data API.
- Destructive work (reset, new game, the tests that use them) runs only on throwaway `ocr-2-3-*` stacks, never on the dev slot.

**Never:**
- No route in this story. `POST /ocurush/api/game` and the `409` answers belong to 2.4 (Design Notes).
- No deletion of issues, analyses, options or workflow tasks, no queue purge and no process abort here. They move with their artifacts (Design Notes).
- No change to `^OcuRush.Season`'s layout (lead's DW-51 ruling), to `irislib/`, `irissys/`, `_bmad/`, `.claude/`, `CLAUDE.md`, the spine or `epics.md`.
- No REST call and no production wait while holding `^OcuRush.Lock("world")`.
- Never snapshot a game's state: `Take` refuses `OCR-` rows, and a registry change resets before it retakes.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Install | Clean build, `test` profile | Build log: `Snapshot: taken for dataset <H> (SC_Data.ProductInventory 120 rows)`, then the `Season:` loaded line, then `Game: new game, run 1, day 0 (2026-12-11) in <s> s`. `Clock.Today()` = `2026-12-11` | No error expected |
| Repeat install | Same instance, `Run` again | `Snapshot: dataset <H> already taken` and `Game: new game, run 2, day 0 (2026-12-11) …`. Counts and `Active.Report()` unchanged | No error expected |
| Reset after a game | `OCR-<run>-` rows in all four registry tables; two kit lots PATCHed; the ledger cube built with 1 fact; a call-log row with the run and one without | ≤ 1 s warm. Fingerprint = `Snapshot.Starting()`. The lots are back. `^OcuRush.Run` is unchanged. A new `synch` row with `FactsUpdated` ≥ 1 for `PRODUCTINVENTORYCUBE`. The run's call-log row is gone and the other is kept. `Game` is day 0, `ready` | No error expected |
| Snapshot row missing | A kit lot deleted through REST | Error naming `SC_Data.ProductInventory` and the uid. `InProgress()` = 1. Once the lot is POSTed back, `Reset` succeeds | Status stays `resetting` |
| No or stale snapshot | `^OcuRush.Snapshot` killed, or its signature differs | `NewGame` and `Reset` refuse, naming the cause and "run the installer again". Run and store are unchanged | Refused before the mark |
| Repeat activation mid-game | A lot PATCHed, then `ActivateSeason` | `already taken`. The snapshot keeps the original value, and `Reset` restores it | — |
| Registry changed | Snapshot signature edited; a lot PATCHed; `ActivateSeason` | Resets with the old snapshot, retakes, and the lot is restored. `Matches` is true | — |
| Game row at take | An `OCR-` row exists; `Take` | Error. The snapshot is unchanged | Refused |
| DW-51 resume | First activation stopped by a held cube lock after its rows loaded | Record kept, no snapshot. `Installer.Run` resumes with `Kit: already loaded; the product cubes are not built yet`, `Kit: product cubes built`, the Season `already loaded` line, `Snapshot: taken …` and `Game:` | Run succeeds |

</intent-contract>

## Code Map

- **New** `src/OcuRush/Store/Game.cls` -- `%Persistent`, one row (`Season` MAXLEN 64, `Day` `%Integer`, `Date` MAXLEN 10, `Status` MAXLEN 16). `ClassMethod Current() As OcuRush.Store.Game` (the row or ""). The compiler writes Storage. `git rm src/OcuRush/Store/.gitkeep`.
- **New** `src/OcuRush/Engine/Clock.cls` -- `Today() As %String`.
- **New** `src/OcuRush/Engine/ResetRegistry.cls`:
  - `Extends OcuRush.Install.ListData` (as `CustomObjects` and `ProductionItems` do);
  - `XData Items` `{"tables": [...]}` (entries in Design Notes);
  - `Tables() As %DynamicArray`, `Entry(table)`, `Signature() As %String` (the `%ToJSON` of the tables with their columns);
  - `CheckDeclarations(classes As %DynamicArray, Output faults As %DynamicArray, Output checked As %Integer)`, with the grammar in Design Notes.
- **New** `src/OcuRush/Engine/Snapshot.cls` -- `^OcuRush.Snapshot`:
  - layout: `("dataset")`, `("signature")`, `("fingerprint")` (JSON), `("rows", <table>, <uid>)` (JSON of the columns);
  - methods: `Take(dataset)`, `Dataset()`, `Matches(dataset) As %Boolean`, `Row(table, uid) As %DynamicObject`, `Fingerprint(Output fp) As %Status`, `Starting() As %DynamicObject`, `RowCounts(Output byTable)`, which the `Snapshot:` line uses.
- **New** `src/OcuRush/Engine/Reset.cls` -- `Run() As %Integer`, `NewGame(Output run) As %Status`, `Reset(oldRegistry As %Boolean = 0) As %Status`, `InProgress() As %Boolean`. A private worker carries the "new run" flag, so `NewGame` and `Reset` share every step. The store clear finds the `OcuRush.Store.*` classes through `%Dictionary.CompiledClass` (persistent, not abstract), so a later Store class is cleared with no change here.
- `src/OcuRush/Product/Dataset.cls`:
  - `ListRecords` gains an optional `context` (passed to `Rest`);
  - **new** `DeleteRecord(apiName, uid, context)` and `PatchRecord(apiName, uid, body, context)`, documented REST with no letter, sending `DELETE` or `PATCH` to `DATAPATH _ apiName _ "/" _ uid`. Validate `apiName` (`1.L`) and `uid` as `ListRecords` validates its name.
- `src/OcuRush/Product/Cubes.cls`:
  - **new** `SynchProductCubes() As %Status`, Exception (a), on-demand cube synchronization. It runs `SC.Core.Tasks.SynchCube`'s `OnTask` through `RetryOnLock`, with the output captured (it prints a line per cube; measured);
  - `LatestCubeBuild(cube, event As %String = "build")` reads the latest row of that event kind and adds `facts` (`FactsUpdated`). Existing callers are unchanged.
- `src/OcuRush/Install/Installer.cls`:
  - `ActivateSeason` (lines 290-385) is reordered as in Boundaries, and its doc list is updated;
  - **new** `StepNewGame(root, profile)`, the `StepActivateSeason` shape with `StepError`;
  - `STEPS` appends `StepNewGame`, and the `STEPS` doc says where;
  - `BuildProductCubes` and `LoadKitFrom` are unchanged (the flag is reused).
- `src/OcuRush/Engine/Config.cls` -- the `ProductCubesBuilt` doc covers the season rows too. No code change.
- **New** tests (each `Extends OcuRush.Test.ScratchCase` unless noted): `src/OcuRush/Test/Reset.cls`, `src/OcuRush/Test/ResetRegistry.cls`, `src/OcuRush/Test/Clock.cls` (`%UnitTest.TestCase`), and `src/OcuRush/Test/WorldWriteDouble.cls` (no tests; it holds the (e) declaration samples).
- Changed tests:
  - `src/OcuRush/Test/Generator.cls` `TestReadsNoClock` uses the shared scan helper from `Test.Clock` and keeps its own stricter `XData Clock`;
  - `src/OcuRush/Test/Installer.cls` `TestStepOrder`;
  - `ci/install-test.sh`.
- Read-only context:
  - `Season.Active` (`Id`, `Dataset`, `Copy` → `dayZero`);
  - `Install.CustomObjects.List().cubes`;
  - `Test.Boundary` (`ClassNames`, `Text`, `StripComments`, `MethodLanguage`, `OtherMembers`, `Letters`);
  - `Test.ContentReaders.StripPython`;
  - `Test.SynchDouble` (`Start(cube, 0, 120)` holds a cube's build lock; `Stop`);
  - `ScratchCase` (`DeleteRows`, `CallText`, `MarkCallLog`, `DATAPATH`);
  - `Test.SeasonActivation` (its `Snapshot()` helper copies `^OcuRush.Season`, a different global; no rename needed);
  - `ci/unit-test.sh` counts `^Method Test`.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Store/Game.cls`, `src/OcuRush/Engine/Clock.cls` -- the game row and `Today()`; `git rm src/OcuRush/Store/.gitkeep`.
- `src/OcuRush/Engine/ResetRegistry.cls` -- the four entries, `Signature`, `CheckDeclarations`.
- `src/OcuRush/Product/Dataset.cls`, `src/OcuRush/Product/Cubes.cls` -- `DeleteRecord`, `PatchRecord`, `ListRecords` `context`, `SynchProductCubes` (a), and the `LatestCubeBuild` event kind.
- `src/OcuRush/Engine/Snapshot.cls`, `src/OcuRush/Engine/Reset.cls` -- as in Boundaries.
- `src/OcuRush/Install/Installer.cls` -- the `ActivateSeason` order (DW-51, snapshot), `StepNewGame` and `STEPS`.
- `src/OcuRush/Test/Reset.cls` -- `OnBeforeAllTests` stops with a plain message unless `Active.Id()` = `fixture-3day` and `Snapshot.Matches(Active.Dataset())`. `OnAfterOneTest` (best effort, also after a failure):
  - POSTs back any kit lot the test deleted;
  - runs `Reset`;
  - deletes the test's own run-less call-log row.
  
  Game rows use uids `OCR-<run>-D1-expiry-1`, `OCR-<run>-D1-ledger-1`, `OCR-<run>-D1-humidity-1` and `OCR-<run>-D1-lot-1`, with the GET shapes measured in Design Notes. Tests:
  - `TestNewGameStartsAtDayZero`: run r becomes r+1. `Game` is day 0, `Date` = `Active.Copy` `dayZero` (`2026-12-11`), `ready`. `Clock.Today()` = `2026-12-11`. `InProgress()` = 0.
  - `TestResetReturnsTheStartingFingerprint`: the Matrix row "Reset after a game". A warm-up `NewGame` comes first. The game's ledger row makes `BuildOwnCubes` report 1 ledger fact before the reset. The fingerprint differs before the reset and equals `Starting()` after. The `Reset` call is timed with `$ZHorolog` and must be ≤ 1 s.
  - `TestAResetThatCannotRestoreARowStaysResetting`: the Matrix row "Snapshot row missing". The lot's GET body is POSTed back without `recordCreatedTime`/`lastUpdatedTime`.
  - `TestNoSnapshotOrAStaleOneIsRefused`: the Matrix row, both causes. The run, `Game` and the call log are unchanged. `ActivateSeason` then prints the taken line, and `Matches` is true.
  - `TestARepeatActivationKeepsTheSnapshot` and `TestAChangedRegistryRetakesAfterAReset`: their Matrix rows.
  - `TestTakeRefusesAGameRow`: the Matrix row. The test deletes its row.
  - `TestTheStartingFingerprintIsTheKit`: `Starting()` is `SC_Data.ProductInventory` rows 120 and units 122783; `RushEvent`, `HumidityReading` rows 0; `RushLedger` rows 0, units 0, dollars 0; `ledgerCubeFacts` 0; `issues` 0.
- `src/OcuRush/Test/ResetRegistry.cls`:
  - `TestEveryWorldWriteIsInTheRegistry`: `CheckDeclarations` over every compiled `OcuRush.Product.*` class gives 0 faults, and `checked` equals the count of Product methods whose description names letter (e) (0 today).
  - `TestAnUnregisteredWriteIsAFault`: `CheckDeclarations(["OcuRush.Test.WorldWriteDouble"])` finds exactly 3 faults: an unregistered column, an unregistered insert table, and an (e) method with no declaration. Each names class:method. The registered sample is not a fault.
  - `TestEachEntryIsAReadableTable`: each `table` is a compiled `SC.Data` class, and `ListRecords(api)` succeeds for each.
- `src/OcuRush/Test/Clock.cls`:
  - `XData Reads`: the clock-read patterns. `XData Allowed`: `{member, use}`, where use is `provenance`, `call timing` or `seat timeout`. It is seeded from today's reads, and the implement stage confirms the list by running the scan:
    - call timing: `Product.Gateway:Rest`, `Install.Installer:ActivateSeason`, `Install.Installer:StepNewGame`, `Product.Production:RestartProduction`, `Test.SynchDouble`'s waits, and `Test.Reset`'s timing;
    - provenance: `Store.CallLog:Record` and `Test.CubeTaskDouble`'s event time. `XData Samples`: code snippets that must and must not be flagged. `ClassMethod Code(class)` is the shared per-method comment-stripped source walk (ObjectScript and Python).
  - `TestTheScanFindsEveryForm`: flags `$H`, `$Horolog`, `$ZH`, `$ZHorolog`, `$ZTS`, `$ZTimeStamp`, `NOW()`, `GETDATE()`, `CURRENT_TIMESTAMP`, `$System.SYS.TimeStamp()`, Python `datetime.now()`, `date.today()`, `time.time()`, `time.monotonic()`, `perf_counter()`. It does not flag `$ZHex(`, `datetime.date.fromisoformat(`, `timedelta(` or a comment holding `$H`.
  - `TestNoClassReadsTheClockOutsideTheAllowedUses`: over every OcuRush class Boundary's scan reads, every read is listed. Every listed member still reads, so the list is not stale. The scan read at least `OcuRush.Product.Gateway:Rest`.
- `src/OcuRush/Test/WorldWriteDouble.cls` -- four `ClassMethod`s with empty bodies, each doc comment naming `Exception (e)`: one registered `Writes SC_Data.ProductInventory: quantity`, one `Writes SC_Data.ProductInventory: expirationDate`, one `Inserts SC_Data.Location`, and one with no declaration.
- `src/OcuRush/Test/Generator.cls`, `src/OcuRush/Test/Installer.cls` -- the shared helper; `TestStepOrder` asserts that `StepNewGame` comes right after `StepActivateSeason` and is last.
- `ci/install-test.sh`:
  - the build log holds the Install row's lines: `Snapshot:` before the `Season:` line and `Game:` after it. A session prints `Clock.Today()` = `2026-12-11` and run 1;
  - the second run prints the Repeat-install lines (add `Snapshot|Game` to the step-prefix grep);
  - then the **DW-51 block**, all in one session:
    1. `SynchDouble.Start("SalesShipmentCube",0,120)`;
    2. `Gateway.Rest("DELETE", …"demandplans/FX-DP-001")`;
    3. `Kill ^OcuRush.Season, ^OcuRush.Snapshot`;
    4. `ActivateSeason("fixture-3day")` must fail;
    5. `SynchDouble.Stop`;
    6. `Active.Id()` = `fixture-3day` and `Snapshot.Dataset()` = "";
    7. then `Installer.Run("/opt/ocurush/","local")` must succeed with the DW-51 row's lines and `Game: new game, run 3`;
  - the row counts and `Active.Report()` equal the first install's;
  - the header comment says all of this.

**Acceptance Criteria:**
- AC 1: Given an installed instance with the fixture active, when `NewGame` runs, then `^OcuRush.Run` is one higher, the game is at day 0 on `2026-12-11` (`ready`), and `Clock.Today()` returns `2026-12-11` (`TestNewGameStartsAtDayZero`; install-test reads run 1 and the date after the build).
- AC 2: Given a game whose writes inserted `OCR-<run>-` rows into the registry tables and changed `ProductInventory.quantity`, when `Reset` runs, then it marks the game `resetting`, deletes the `OCR-` rows, restores the columns from the snapshot, clears the store (the game's call-log rows included), syncs the product cubes and rebuilds OcuRush's cubes, leaves `^OcuRush.Run` untouched, and the fingerprint equals the starting fingerprint exactly (`TestResetReturnsTheStartingFingerprint`).
- AC 3: Given a warm instance, when `Reset` runs after that game, then it takes at most 1 s (same test).
- AC 4: Given the source tree, when `OcuRush.Test.Clock` runs, then any OcuRush class that reads the real clock outside its allowed list fails it (AD-19). When `OcuRush.Test.ResetRegistry` runs, any (e) world-write declaration not in the registry fails it (AD-1 (e)).
- AC 5 (moved from 2.2): Given `ActivateSeason`, when it finishes, then the snapshot of the registry's columns and the starting fingerprint exist for its dataset. A repeat activation keeps them, and a registry change retakes them only after a reset (`TestARepeatActivationKeepsTheSnapshot`, `TestAChangedRegistryRetakesAfterAReset`, `TestNoSnapshotOrAStaleOneIsRefused`).
- AC 6 (Integration, DW-51): Given an activation stopped by a held cube lock after its rows loaded, when `Installer.Run` runs again, then it resumes: it rebuilds the product cubes, takes the snapshot, starts game run 3, and every row count and `Active.Report()` equals the first install's (`ci/install-test.sh`).
- AC 7 (Integration): Given a clean build, when the install's last step runs, then the installer starts a new game through `Engine.Reset` and prints the `Game:` line, after the `Snapshot:` and `Season:` lines (`ci/install-test.sh`).
- AC 8: Given the tree, when the gate suites `shell`, `unit` and `install` run, then each prints `PASS`, the unit total equals the declared count, and `Boundary` and `ContentReaders` report no finding.

### Review Findings

Code review 2026-12-04 (follow-up review, full mode, four layers: Blind Hunter, Edge Case Hunter, Verification Gap, Acceptance Auditor). 23 entries after grouping (high 0, medium 12, low 11), 13 rejected. Every patch was checked on the throwaway stack `ocr-2-3-cr`, and every changed pinning test has a `mutation:` line under `## Verification`.

- [x] [Review][Patch] (medium; blind-hunter+verification-gap) `Test.Reset` tests asserted starting values they did not create: a lot left changed by anything that ran before made `TestTheFingerprintSumsTheColumnsAndCountsTheCube` red (measured). `OnBeforeOneTest` now resets and requires the starting fingerprint, and otherwise stops the test with the reason [src/OcuRush/Test/Reset.cls:59]
- [x] [Review][Patch] (low; blind-hunter+verification-gap) After a failed test, the teardown could leave a kit lot deleted or a `STRAY-` row in place, and every later reset then failed quietly. `DeletedLots` is now cleared only after a successful post-back, and the stray uid is tracked and deleted in the teardown [src/OcuRush/Test/Reset.cls:276]
- [x] [Review][Patch] (medium; blind-hunter+edge-case-hunter) `ClearStore` did not check its `%Dictionary.CompiledClass` SELECT, so a failed SELECT cleared nothing and the game was still marked `ready`. It now returns an error and the game stays `resetting` [src/OcuRush/Engine/Reset.cls:233]
- [x] [Review][Patch] (low; blind-hunter) `Finish` read the season copy while holding the world lock. It now reads it before taking the lock [src/OcuRush/Engine/Reset.cls:208]
- [x] [Review][Patch] (low; acceptance-auditor) The `Reset` doc now says that it keeps the run, so work carrying the current run is not refused by its run, and that a game is started over with `NewGame`. Reset's REST phase running outside the world lock is the ruled design (decision 2) [src/OcuRush/Engine/Reset.cls:65]
- [x] [Review][Patch] (low; acceptance-auditor+blind-hunter+edge-case-hunter) The clock scan missed `$System.SYS.Horolog()`, `##class(%SYSTEM.SYS).TimeStamp()`, `%Library.UTC` `NowUTC`/`NowLocal`, `%Library.PosixTime` `CurrentTimeStamp`/`CurrentUTCTimeStamp`, `$$$timeUTC`/`$$$timeUTCH`/`$$$timeLocal`, and Python `perf_counter_ns`, `monotonic_ns`, `strftime` and `asctime`. Patterns and samples were added [src/OcuRush/Test/Clock.cls:15]
- [x] [Review][Patch] (medium; blind-hunter+edge-case-hunter) The clock scan read only method bodies, queries, triggers and compute code, so a clock read in a default argument, a property's initial expression, an expression parameter or an XData block (such as a cube's source expression) passed AC 4. `Code()` now reads all of them. `PATTERNDATA` leaves out the scanners' own pattern blocks, and `TestTheScanReadsEveryKindOfMember` pins each kind [src/OcuRush/Test/Clock.cls:147]
- [x] [Review][Patch] (medium; verification-gap) The clock test checked an allowed member's use only as a word, so a real-date read in a call-timing member passed. XData `Uses` now maps each use to its patterns, and every allowed member must stay within its use [src/OcuRush/Test/Clock.cls:61]
- [x] [Review][Patch] (medium; blind-hunter+edge-case-hunter+verification-gap) `TestNoCallToTheProductRunsUnderTheWorldLock` read only literal text inside one member. It now matches `Lock`/`L` in any case and follows the same class's `..Name(` callees to any depth (so `ClearStore` is read under `Finish`'s lock), and it also refuses `OcuRush.Engine.Snapshot` calls and `RestoreTable` [src/OcuRush/Test/Reset.cls:506]
- [x] [Review][Patch] (medium; verification-gap) `ResetRegistry.Signature()` was unpinned: a constant signature passed every test. `TestTheSignatureFollowsTheColumns` now compares it with a registry one column larger (`Test.ResetRegistryDouble`) [src/OcuRush/Test/ResetRegistry.cls:105]
- [x] [Review][Patch] (medium; verification-gap) The (e) check's "Writes an unregistered table" fault and its multi-column split were unpinned. `WorldWriteDouble` now holds six samples (`UnregisteredWriteTable` and `TwoColumns` are new), and `TestAnUnregisteredWriteIsAFault` expects 6 checked and 5 faults. This is more than the Tasks list's four samples and three faults, but the intent is the same [src/OcuRush/Test/ResetRegistry.cls:57]
- [x] [Review][Patch] (medium; verification-gap) `Take`'s refusal of game rows was pinned only for the table with kept columns. `TestTakeRefusesAGameRow` now also refuses a `RushEvent` game row [src/OcuRush/Test/Reset.cls:360]
- [x] [Review][Patch] (low; verification-gap) For `..`, `a..b`, `a b` and a body that is not an object, `TestARecordCallRefusesABadUidOrApiName` also passed on the gateway's own refusal. It now requires `RecordPath`'s or `PatchRecord`'s own message, and a positive case shows that a uid with `-`, `_` and `.` is sent [src/OcuRush/Test/Reset.cls:422]
- [x] [Review][Patch] (low; verification-gap) `TestTheFingerprintSumsTheColumnsAndCountsTheCube` said a column change moves "nothing else" but did not check it. It now compares the whole fingerprint [src/OcuRush/Test/Reset.cls:446]
- [x] [Review][Patch] (low; blind-hunter) Nothing checked that a custom object written over REST is in the registry. `TestEveryCustomObjectIsInTheRegistry` now does [src/OcuRush/Test/ResetRegistry.cls:91]
- [x] [Review][Patch] (medium; acceptance-auditor) The AC 8 gate evidence was taken before QA's four tests. `shell`, `unit` and `install` were run again on the reviewed tree: `shell` PASS (33 passed), `unit` PASS (172 passed, 0 failed, 172 declared), `install` PASS (the DW-51 resume to run 3) [ci/gate.sh]
- [x] [Review][Patch] (low; verification-gap) AC 8 had no `mutation:` line. It was closed in this pass (`## Verification`, Review additions) [ci/unit-test.sh]
- [x] [Review][Defer] (medium; edge-case-hunter) A reset that stops leaves the game `resetting`, and `NewGame` is its only recovery. If 2.4 answers 409 to `POST /game` while `InProgress()`, the seat is stranded [src/OcuRush/Engine/Reset.cls:46] — routed: DW-58, owner 2.4
- [x] [Review][Defer] (maybe-false, medium; edge-case-hunter) `Fingerprint` reads `issues` through the same `ListRecords` 1000-row cap [src/OcuRush/Engine/Snapshot.cls:158] — DW-53 occurrence (2.7 measures)
- [x] [Review][Defer] (maybe-false, medium; edge-case-hunter) The product's synch task covers only some product cubes, so a later registry table whose cube it skips would stay stale [src/OcuRush/Product/Cubes.cls:34] — DW-55 occurrence (2.4)
- [x] [Review][Defer] (low; blind-hunter) The world lock's name and timeout are literals in `Mark` and `Finish`, and `Reset.#CALLLOG` repeats `Gateway.#CALLLOG` [src/OcuRush/Engine/Reset.cls:111] — DW-59 wontfix-accepted, reopen_if a second class takes the lock with its own literal
- [x] [Review][Defer] (low; edge-case-hunter) `CheckDeclarations` ignores a malformed `Writes`/`Inserts` line when the method also holds a valid one [src/OcuRush/Engine/ResetRegistry.cls:83] — DW-60 wontfix-accepted, reopen_if such a line appears
- [x] [Review][Defer] (low; found by this review's AC 8 mutation) `ci/unit-test.sh` fails only when fewer tests ran than are declared. A `Test` method in the abstract `ScratchCase` ran once per subclass ("186 passed, 0 failed, 173 declared") and still gave PASS, so such a method could make up for a class that never started. The file is outside this story's footprint [ci/unit-test.sh:59] — DW-61 wontfix-accepted, reopen_if a base test class declares a Test method

**Rejected:**
- (false; edge-case-hunter) An empty uid causes a `<SUBSCRIPT>` in `RestoreTable`/`Take`. The reset then stops loudly, names the runtime error, and stays `resetting`. The product's records always carry a uid. wontfix-theoretical: it becomes real if the data API returns a row with no uid.
- (false; edge-case-hunter) `Clock.Today()` keeps the old date while the game is `resetting`. This is by design: `InProgress()` and 2.4's 409 guard that window, and `Today()` keeps the game's date until `Finish`.
- (low; edge-case-hunter) A foreign key between store classes would make `ClearStore` fail. No store class has one, and the failure is loud. wontfix-theoretical: it becomes real when a `Store` class gains a foreign key.
- (low; edge-case-hunter) An object or array registry column breaks `Kept`/`Differs`. Registry columns are scalar. wontfix-theoretical: it becomes real when a story registers such a column.
- (low; edge-case-hunter) A registry entry that is removed keeps its `OCR-` rows under `Reset(1)`. The registry only grows (Design Notes). wontfix-theoretical: it becomes real if a story removes an entry.
- (low; edge-case-hunter) If `CaptureStart` cannot open its file, the synch task prints to the device. wontfix-theoretical: it becomes real if a temp file cannot be opened within 5 s.
- (low; acceptance-auditor) The DW-51 resume runs in a second session. AC 6 holds, and a new process is the realistic resume. The fix would edit the spec's Tasks wording.
- (by-design; acceptance-auditor) Reset's REST phase runs outside the world lock. This is decision 2 and AD-5's `resetting` mark. The doc part of this finding was patched above.
- (false; acceptance-auditor+blind-hunter) The frontmatter `deferred: []` contradicts the text. The lead harvested those items into DW-53..57 (Rule 15 (a)), and the fix would edit the spec.
- (false; acceptance-auditor) `epics.md` changed despite a Never clause. Those are the lead's Rule 17 (1b) routing bullets, not implementation.
- (low; verification-gap) `TestEveryWorldWriteIsInTheRegistry` compares 0 with 0. This was already ruled (V7), and its `mutation:` line shows it going red.
- (low; verification-gap) AC 1's install read-back has no mutation of its own. AC 1 is pinned by `TestNewGameStartsAtDayZero` with two `mutation:` lines, and Rule 19 asks for one per AC.
- (low; blind-hunter) A bare Python `time()` after `from time import time` is not flagged. It cannot be told apart from other `time()` calls without false findings.

## Spec Change Log

## Review Triage Log

### 2026-12-03 — Review pass
- verdicts: 38 findings — high 0, medium 4, low 26, false 2, maybe-false 6
- findings (Blind Hunter B, Edge Case Hunter E, Verification Gap V; the Intent Alignment auditor's report was descriptive and raised no finding beyond the ones below):
  - `[maybe-false]` `[defer]` B1 a dataset change over a played game ends in a circle (Take refuses, Reset refuses) — needs a dataset change over game rows, which ReloadSeason (5.1) brings; ledgered in `deferred:`.
  - `[maybe-false]` `[defer]` B2 `SynchProductCubes` trusts the task's status — whether the synch task hides a lost lock is not measured; ledgered.
  - `[low]` `[reject]` B3 a failed `NewGame` has already added one to the run, and concurrent resets can interleave — the increment in the marking phase is the ruled decision 4 of the spec; one seat, so no concurrent resets.
  - `[low]` `[patch]` B4 the clock scan misses `CURRENT_DATE`, `SYSDATE`, `utcnow`, `datetime.today`, `time_ns` and kin — patched: patterns and samples added to `Test.Clock`.
  - `[maybe-false]` `[defer]` B5 `ListRecords` fails at 1000 rows, so a large game blocks reset — rows per game not measured; ledgered (ties to DW-52).
  - `[false]` `[reject]` B6 the CI regexes need `$FNumber` to print a leading zero — the install log shows `in 0.1 s`.
  - `[low]` `[reject]` B7 a 1 s wall-clock assertion and a silent teardown — the 1 s is the AC; the teardown is best effort by the spec.
  - `[low]` `[reject]` B8 coverage gaps (no game row `Today()`, lock timeouts, `Differs` types) — theoretical on today's paths; the `RecordPath` gap is patched under V1.
  - `[low]` `[patch]` B9 `GAMEPREFIX` defined twice, and the `Test.Reset` header claims a new game at day 0 — patched: `Reset` reads `Snapshot`'s constant; the header says "reset to day 0".
  - `[low]` `[reject]` B10 every `Installer.Run` starts a new game — ruled (decision 6 and the three install lines).
  - `[maybe-false]` `[defer]` E1 same root cause as B5.
  - `[low]` `[reject]` E2 concurrent resets — as B3.
  - `[low]` `[reject]` E3 a failed `NewGame` burns a run number — as B3.
  - `[low]` `[reject]` E4 a foreign row in a table with no snapshot rows survives — the spec's step 3 says "for those tables" only.
  - `[low]` `[reject]` E5 a column absent from a snapshot row — `quantity` is always present; theoretical.
  - `[low]` `[reject]` E6 `Take` while a reset reads the snapshot — one seat; theoretical.
  - `[false]` `[reject]` E7 an invalid `dayZero` — the accepted season copy is validated at activation.
  - `[low]` `[reject]` E8 `Game.Current` on an SQL error — theoretical.
  - `[low]` `[reject]` E9 `ClearStore` on a class not projected to SQL — none exists.
  - `[maybe-false]` `[defer]` E10 a take after the snapshot is lost mid-game records the game's values — `Take` refuses only `OCR-` rows, as ruled; ledgered.
  - `[maybe-false]` `[defer]` E11 same root cause as B1.
  - `[low]` `[patch]` E12 a uid of "." passes `RecordPath` — patched: refused, with `TestARecordCallRefusesABadUidOrApiName`.
  - `[low]` `[reject]` E13 a product uid outside the allowed characters stops the reset — the error names the uid; product uids are plain.
  - `[low]` `[patch]` E14 same root cause as B4.
  - `[low]` `[reject]` E15 `OnAfterOneTest` swallows errors — best effort by the spec.
  - `[low]` `[reject]` E16 `Keep` before the count check — the DW-51 ruling.
  - `[low]` `[reject]` E17 `Reset` does not compare fingerprints — decision 7.
  - `[medium]` `[patch]` V1 the `RecordPath` guard has no test — patched: `TestARecordCallRefusesABadUidOrApiName`, with a mutation line.
  - `[medium]` `[patch]` V2 the reset's own calls carrying the run is not pinned — patched: `TestResetReturnsTheStartingFingerprint` counts run-less call-log rows around the reset; mutation line.
  - `[medium]` `[patch]` V3 a snapshot of another dataset is not tested — patched: `TestASnapshotOfAnotherDatasetIsRefused`; mutation line.
  - `[medium]` `[patch]` V4 the stop on a row that is neither a game row nor in the snapshot is not tested — patched: `TestAResetStopsOnARowItDoesNotKnow`; mutation line.
  - `[low]` `[defer]` V5 the rebuild clause on an unset flag is pinned only through `Installer.Run` — a direct caller arrives with 5.1; ledgered.
  - `[low]` `[reject]` V6 `SynchProductCubes` writing to the device is not tested — cosmetic until a route captures the device.
  - `[low]` `[patch]` V7 `TestEveryWorldWriteIsInTheRegistry` compares 0 with 0 today — spec-ruled shape (a tripwire); a mutation line now shows it going red with an (e) method and no declaration.
  - `[low]` `[patch]` V8 tests without a `mutation:` line — patched: lines added for each (see `## Verification`).
  - `[low]` `[reject]` V9 `facts >= 1` could race the product's minute task and the 1 s bound is environment-sensitive — the window is a fraction of a second of a 60 s cycle, and the 1 s is the AC.
  - `[low]` `[reject]` V10 `MarkerRows(0) = 1` assumes no leftover row — only after a killed run; theoretical.
  - `[low]` `[reject]` V11 the teardown hides a failed reset — as E15.

## Design Notes

**Governing ADs:**
- AD-5: run number, registry, snapshot, reset, new game, fingerprint.
- AD-1: documented REST first; letters (a), (c), (d); the (e) check.
- AD-4: `ActivateSeason` takes the snapshot.
- AD-15: the "reset to day 0" step and the repeat install.
- AD-17: reset in at most 1 s.
- AD-19: one clock.
- AD-12: throwaway stacks.
- Conventions: Engine state, Concurrency, and Season load and kit check.

**Measured while planning** (throwaway `ocr-2-3-measure`, 2026-12-04 UTC, removed):
- The data API on a kit table:
  - `PATCH productinventories/<uid>` with `{"quantity":9}` changed only `quantity`, plus the product's `lastUpdatedTime`, in 13 ms;
  - `PUT` without `uid` answered 400 ("uid can not be updated or overwritten");
  - `POST` of a row with `uid` `OCR-9-T-1` took 10 ms, and `DELETE productinventories/OCR-9-T-1` took 11 ms (200). A second `DELETE` answered 404.
- Custom objects:
  - `rushevents`, `rushledgers` and `humidityreadings` list, POST and DELETE;
  - a listed `gameDate` reads back as a `$Horolog` number (`67918`), while POST takes ISO. No column of this story's registry has the type; 2.4 must mind it when it registers a Date column;
  - `?uid=OCR-9` does not prefix-match;
  - the first GET of each took 112-153 ms (cold); warm REST calls take 8-13 ms each.
- `GET productinventories?pageSize=1000` takes 20 ms (120 rows). `GET issues` read 0 issues.
- `BuildOwnCubes` of the three cubes took 0.15-0.26 s.
- `SC.Core.Tasks.SynchCube.OnTask` took 12-17 ms. It prints a line per cube and synchronizes five product cubes, `PRODUCTINVENTORYCUBE` among them. Each call writes a `synch` cube event row with `FactsUpdated`: 1 after a PATCH, 0 with no change.
- Reset budget for this story's test game, an inference from these figures: about 0.3-0.5 s. A full five-day game, with about 100 row calls at about 10 ms each, could pass 1 s (inference). The play-through (2.7) records it against AD-17's gate of 2 s.

**Registry (2.3):**
- `{"table": "SC_Data.ProductInventory", "api": "productinventories", "columns": ["quantity"], "units": "quantity"}` (changed by `SellLot` and `WriteOffLot`, 2.6, and by packing, 2.4);
- `{"table": "SC_Data.RushEvent", "api": "rushevents", "columns": []}`;
- `{"table": "SC_Data.RushLedger", "api": "rushledgers", "columns": [], "units": "units", "dollars": "amount"}`;
- `{"table": "SC_Data.HumidityReading", "api": "humidityreadings", "columns": []}`.

2.4 and later stories add entries and columns.

**(e) declaration grammar:** a method of `OcuRush.Product.*` whose description names `Exception (e)` holds one or more lines of the form `Writes <SC_Data.Table>: <col>[, <col>]` or `Inserts <SC_Data.Table>`. `CheckDeclarations` reports:
- an (e) method with no such line;
- a table not in the registry;
- a `Writes` column not in that table's `columns`.

**Decided in-stage:**
1. Reset's row deletions and column restores use documented REST (`DELETE`, `PATCH`; measured), so they need no AD-1 letter. AD-1 lists its in-process exceptions exhaustively, and (g) names only issues, analyses, options, workflow tasks and processes, so (g) arrives with 2.4.
2. The lock is held only to mark and to finish, so no holder waits on REST (Conventions, Concurrency). `resetting` guards the window between.
3. The mark is `Store.Game.Status`. A failed reset stays `resetting` and is recovered by the next `Reset` or `NewGame`.
4. `NewGame` increments the run in the marking phase, so stale-run work is refused from the start (2.6 checks it).
5. "Clears the store" keeps call-log rows that carry no run. Those are install and test calls, not a game's. The reset's own calls carry the run and go. This keeps `install-test.sh`'s count of the three object POSTs.
6. The install's "reset to day 0" step is a new game, so each install run adds one to the run.
7. `Reset` does not check the fingerprint itself, which keeps 1 s. Tests and the play-through check it.
8. DW-51: `Keep` moves to right after the load, before the count check, which is the earliest point the ruling allows. The resume reuses `Config.ProductCubesBuilt`: it is set to 0 before a load, and `StepLoadKit` already rebuilds when it is 0. The snapshot, written last, marks a finished activation.
   - Residual: a stop inside the product's loader itself still leaves rows with no record. That is outside the ruled scope.
   - A count-check failure now leaves a record. The next run's load decision then refuses, naming the table.
9. The snapshot carries the registry signature. A stale one is refused, and `ActivateSeason` resets with it before retaking, so a game's changes never become the target.
10. The fingerprint has no `analyses`, `tasks` or `processes` counts until 2.4 and 2.5 add those deletions. It has no task-1 KPI until 3.1.

**Decided in implement (small ambiguities, none changes the intent):**
1. `ResetRegistry.Signature()` is the `%ToJSON` of the whole `tables` array, so a change to `api`, `units` or `dollars` is a registry change too, not only a change of `columns`.
2. `Snapshot.Problem(dataset)` names the refusal's cause (no snapshot, another dataset, another registry); `Matches(dataset)` is `Problem(dataset) = ""`. `Snapshot.Uids(table)` lists a table's snapshot rows. "A table the snapshot holds rows for" means a table with at least one snapshot row, so an old-registry reset (`Reset(1)`) leaves a table that the old snapshot has no rows for alone, except for deleting its `OCR-` rows.
3. `DeleteRecord` and `PatchRecord` accept a uid of letters, digits, `-`, `_` and `.` (no `..`), and an API name of letters; anything else sends nothing.
4. `Reset` clears the store with `DELETE FROM <SqlQualifiedNameQ>` for each persistent, concrete `OcuRush.Store.*` class found in `%Dictionary.CompiledClass`, except `Store.Game`; for `Store.CallLog` the statement ends `WHERE Run IS NOT NULL`.
5. `NewGame` adds one to the run only when the mark's save succeeded. A reset that stops before the mark changes neither the run nor the game row.
6. `Test.Clock.Code(class)` returns each member as `{member, name, code}` (the methods, then queries, triggers and compute code), comments removed; `Test.Generator.TestReadsNoClock` reads its methods from it. The `Allowed` list names members as `<class>:<member>` in full. Its seeded entries held: `Installer:ActivateSeason` and `StepNewGame`, `Gateway:Rest`, `Production:RestartProduction`, `CallLog:Record`, `CubeTaskDouble:WriteBuild`, `Test.Reset:Timed` and `Test.SynchDouble:Start`, `Hold` and `Stop`; the scan found no other member.
7. `Snapshot:` line: each table is `<table> <n> row|rows`, joined by `, `.
8. `Test.Reset` keeps a copy of `^OcuRush.Snapshot` before each test and puts it back after it, so a test that damages the snapshot (or a mutation run) cannot leave the next test a wrong target.
9. In `ci/install-test.sh` the build log's lines carry the Docker build prefix, so the build-log checks for `Snapshot:`, `Season:` and `Game:` match without a line start; the session outputs match with one.

**Lead rulings (2026-12-04, unattended, veto window — inbox U-18):** accepted as planned: the stored formats (`^OcuRush.Run`, `^OcuRush.Snapshot`, `Store.Game`, the registry XData, the (e) declaration grammar), the AC moves (issue/analysis/option deletion and the `POST /game` route with `409` to 2.4; queue purge, process abort and task deletion to 2.5; the task-1 KPI fingerprint to 3.1), and the three install lines. `epics.md` is amended. The 1 s reset risk is ledgered as DW-52, routed to 2.7 to measure.

**For the lead's ruling (veto window):**
- Stored-data formats: `^OcuRush.Run`, the `^OcuRush.Snapshot` layout, `OcuRush.Store.Game`, the registry's XData shape, and the (e) declaration grammar. Recommended: accept.
- Moving AC parts out of 2.3 to where their artifacts first exist. Recommended: accept, because none can be tested here: nothing raises an issue or queues a message before 2.4 and 2.5. Suggested `epics.md` bullets:
  - 2.3, second AC: "…deletes the game's `OCR-` rows, restores…; the deletion of issues, analyses and options arrives with 2.4, and the queue purge, the abort of waiting scene processes and the deletion of workflow tasks with 2.5"; and the fingerprint loses "task-1 KPI per supplier, … analyses, tasks, processes" until those stories.
  - 2.4: "Reset deletes the game's issues, analyses and options (AD-1 (g)), and the fingerprint counts zero analyses (moved from 2.3)".
  - 2.5: "Reset purges the queue of every OcuRush production item that exists, aborts waiting scene processes and deletes their workflow tasks, and the fingerprint counts zero tasks and processes (moved from 2.3)".
  - 3.1 (another epic): "the reset fingerprint includes the task-1 KPI per supplier (DW-2)".
- Adding to 2.4: "`POST /ocurush/api/game` starts a new game through `Engine.Reset.NewGame`; mutating routes answer `409 reset-in-progress` while `Engine.Reset.InProgress()`". A player request cannot write the store, `^OcuRush.Run` or the call log under `OcuRushPlayer` (`%DB_SC:R`; DW-39 measured `<PROTECT>`), so the route needs DW-39's ruling and has no home here.
- Public text: the install lines `Snapshot: taken for dataset …`, `Snapshot: dataset … already taken` and `Game: new game, run <n>, day 0 (<date>) in <s> s`. Recommended: accept; they follow the style of the step lines.
- Risk (no action asked): reset over REST may pass AD-17's 1 s on a full five-day game (inference above). If 2.7 measures it over, the remedy is an AD-1 amendment that puts reset's `OCR-` deletes and restores under (g) as SQL. That is a re-architecture for the lead then, not now.

**Integration ACs (Rule 1):** AC 6 and AC 7. The installer's `StepNewGame`, its `ActivateSeason` snapshot step and its repeat `Run` consume `Engine.Reset` and `Engine.Snapshot` on a real instance.

**Consumed-by:**
- 2.4: `POST /game` and the `409` (`InProgress`); `Clock.Today()` for the day's game dates; registry entries for the world writes, checked by `CheckDeclarations`; issue deletion in `Reset`.
- 2.5: the `/state` `game` block reads `Store.Game`; the queue purge and process abort.
- 2.6: the run check, and the reset 100 ms after a choice with the fingerprint 15 s later.
- 2.7: the fingerprint in the report; two games raise the same issues.
- 3.1: the task-1 KPI in the fingerprint.
- 4.2: the handover reset.
- 5.1: `ReloadSeason`'s reset.
- 8.2: the reset at start (AD-18).

**Consumes:**
- `Season.Active` (`Id`, `Dataset`, `Copy`) and `Installer.ActivateSeason` (2.2);
- `Dataset.ListRecords`, `Gateway.Rest`;
- `Cubes.BuildOwnCubes`, `LatestCubeBuild`, `RetryOnLock`;
- `CustomObjects.List()`, `Config.ProductCubesBuilt`;
- `Test.SynchDouble`.

**Extend, don't copy (Rule 2):**
- `ResetRegistry` extends `ListData`.
- `DeleteRecord` and `PatchRecord` follow `ListRecords`, which gains `context` rather than a sibling.
- `LatestCubeBuild` gains an event kind rather than a sibling.
- `SynchProductCubes` follows `BuildOwnCubes`, with `RetryOnLock` and output capture.
- `StepNewGame` follows the `Step*` shape.
- The clock scan is one helper, shared by `Generator.TestReadsNoClock` and `Test.Clock`.
- The tests extend `ScratchCase` and use `SynchDouble`.

**Ledger (Rule 17):** DW-51 is addressed by the `ActivateSeason` order, the snapshot as the completion marker, the `ProductCubesBuilt` reuse, AC 6 and its install-test block, tested through `Installer.Run` with the `^OcuRush.Season` layout unchanged, as ruled.

## Verification

All commands run from `/Users/jbrandt/git/contests/contest-50/OcuRush`. Each call passes `timeout: 600000` and runs in the foreground. At most two `ocr-*` projects exist at once. Everything that creates, loads or deletes state runs on the throwaway stacks named here: `ocr-2-3-dev`, and the gates' own `ocr-2-3-unit` and `ocr-2-3-install`. It never runs on the dev slot `c50-rush-a`, which stays read-only.

**Commands:**
- (loop) `bash ci/stack.sh up 2-3 dev` -- expected: `project=ocr-2-3-dev`, with the build log holding the `Snapshot:` and `Game:` lines. After a class change, copy the file into that stack and load it with `$SYSTEM.OBJ.Load(<path>,"ck")`. After an installer change, run `down` and then `up`.
- (loop) One class per call, never two in one message: `Reset`, `ResetRegistry`, `Clock`, `Generator`, `SeasonActivation`, `Installer`, `CubeBuild`, `Kit`, `Boundary`, `ContentReaders`, each under `OcuRush.Test`. Use `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-2-3-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'` -- expected: each method `passed`.
- (once) `bash ci/stack.sh down ocr-2-3-dev`. Then, each in its own call: `OCR_STORY_KEY=2-3 bash ci/gate.sh shell`, `... unit` and `... install` -- expected: `PASS` each, with the unit total equal to the declared count, and the install's DW-51 block passing.
- (once) Planned mutations (Rule 19). The unit-level ones are each loaded into `ocr-2-3-dev` only, from a scratchpad copy. The AC 6 and AC 7 ones are written into the repo file with a scratchpad backup and run through `OCR_STORY_KEY=2-3 bash ci/gate.sh install` (stack `ocr-2-3-install`). Restore by loading or copying the repo file back, and confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation:`.
  - AC 1: `NewGame` without the increment → `TestNewGameStartsAtDayZero` red.
  - AC 2:
    - the PATCH loop skipped → `TestResetReturnsTheStartingFingerprint` red (units);
    - the `OCR-` DELETE skipped → red (rows);
    - `BuildOwnCubes` skipped → red (`ledgerCubeFacts` 1);
    - `SynchProductCubes` skipped → red (no new `synch` row);
    - the store clear skipped → red (the run's call-log row is kept);
    - `Reset` incrementing the run → red.
  - AC 3: `Hang 1.1` in `Reset` → the timing assertion red.
  - The mark: `Status` set to `ready` before the REST phase → `TestAResetThatCannotRestoreARowStaysResetting` red.
  - AC 4:
    - `Set x=$H` in `Clock.Today` → `TestNoClassReadsTheClockOutsideTheAllowedUses` red;
    - the `$ZTS` pattern removed → `TestTheScanFindsEveryForm` red;
    - `CheckDeclarations` ignoring columns → `TestAnUnregisteredWriteIsAFault` red.
  - AC 5:
    - `ActivateSeason` taking the snapshot every time → `TestARepeatActivationKeepsTheSnapshot` red;
    - `Matches` ignoring the signature → `TestAChangedRegistryRetakesAfterAReset` red.
  - AC 6:
    - `Keep` moved back after the rebuild, written into the repo file for the image build and restored from a scratchpad copy → `install-test.sh` red ("partly loaded");
    - `SetProductCubesBuilt(0)` removed → `install-test.sh` red (the "not built yet" line is missing).
  - AC 7: `StepNewGame` removed from `STEPS` → `install-test.sh` red (no `Game:` line) and `TestStepOrder` red.

**Mutations run (Rule 19; the unit-level ones loaded into `ocr-2-3-dev` from a scratchpad copy and the repo file loaded back; the AC 6 and AC 7 ones written into the repo file with a scratchpad backup and copied back, `git status --short` and `git diff --stat` unchanged after each):**
- mutation: AC 1, `Reset.Mark` without `$Increment(^OcuRush.Run)` (the run kept as it was) → `TestNewGameStartsAtDayZero` red ("the new game returns the run, one higher").
- mutation: AC 2, the PATCH loop skipped (`If 0 && ..Differs(...)`) → `TestResetReturnsTheStartingFingerprint` red (the fingerprint, and both lots not back).
- mutation: AC 2, the `OCR-` DELETE replaced by `Set tSC = $$$OK` → `TestResetReturnsTheStartingFingerprint` red (the fingerprint, its rows).
- mutation: AC 2, `BuildOwnCubes` replaced by `Set tSC = $$$OK` → `TestResetReturnsTheStartingFingerprint` red (the fingerprint, `ledgerCubeFacts` 1).
- mutation: AC 2, `SynchProductCubes` replaced by `Set tSC = $$$OK` → `TestResetReturnsTheStartingFingerprint` red (no new `synch` row, `FactsUpdated` 0).
- mutation: AC 2, `ClearStore` skipped → `TestResetReturnsTheStartingFingerprint` red ("the run's call log row is gone").
- mutation: AC 2, `Reset` calling the worker with the new-run flag → `TestResetReturnsTheStartingFingerprint` red ("the reset leaves the run as it is").
- mutation: AC 3, `Hang 1.1` before the cube sync → `TestResetReturnsTheStartingFingerprint` red ("the reset takes at most 1 s: 1.258392").
- mutation: the mark, `Status` set to `ready` before the REST phase → `TestAResetThatCannotRestoreARowStaysResetting` red ("the game stays resetting").
- mutation: AC 4, `Set tNow = $H` in `Clock.Today` → `TestNoClassReadsTheClockOutsideTheAllowedUses` red (names `OcuRush.Engine.Clock:Today`).
- mutation: AC 4, the `$ZTS` entry removed from `Test.Clock`'s XData `Reads` → `TestTheScanFindsEveryForm` red (`$ZTS` and `$ZTimeStamp` samples unflagged), and `TestNoClassReadsTheClockOutsideTheAllowedUses` red (`CallLog:Record` no longer reads).
- mutation: AC 4, `CheckDeclarations` ignoring columns (`If 0 && '..HasColumn(...)`) → `TestAnUnregisteredWriteIsAFault` red (two faults, not three).
- mutation: AC 5, `EnsureSnapshot` taking the snapshot every time (both its `Matches` and its same-dataset branch off) → `TestARepeatActivationKeepsTheSnapshot` red (no "already taken" line, the snapshot holds the changed quantity), and `TestAChangedRegistryRetakesAfterAReset` red.
- mutation: AC 5, `Snapshot.Problem` ignoring the signature (`If 0 {`) → `TestAChangedRegistryRetakesAfterAReset` red ("the snapshot is stale"), and `TestNoSnapshotOrAStaleOneIsRefused` red.
- mutation: AC 6, `Keep` moved back to after the rebuild (repo file) → `ci/install-test.sh` red at "the stopped activation did not leave the record kept and no snapshot".
- mutation: AC 6, `SetProductCubesBuilt(0)` removed (repo file) → `ci/install-test.sh` red ("did not say 'Kit: already loaded; the product cubes are not built yet'").
- mutation: AC 7, `StepNewGame` removed from `STEPS` → `TestStepOrder` red (loaded into `ocr-2-3-dev`), and, written into the repo file, `ci/install-test.sh` red ("no line 'Game: new game, run 1, day 0 (2026-12-11) in <n.n> s'").
- mutation: AC 1, `Finish` setting `Date` to "" → `TestNewGameStartsAtDayZero` red (date and clock assertions).
- mutation: AC 2, `RestoreTables({})` (the reset's own calls without the run) → `TestResetReturnsTheStartingFingerprint` red ("leaves no call log row without one").
- mutation: AC 4, `Test.Clock` `Reads` without the `CURRENT_DATE` pattern → `TestTheScanFindsEveryForm` red.
- mutation: AC 4, the `Exception (e)` words added to the `RecordPath` doc comment (no declaration) → `TestEveryWorldWriteIsInTheRegistry` red (one fault, named).
- mutation: AC 4, registry `api` `rushevents` changed to `rushevent` → `TestEachEntryIsAReadableTable` red (HTTP 404).
- mutation: AC 5, `Snapshot.Take` without its `OCR-` refusal → `TestTakeRefusesAGameRow` red.
- mutation: AC 5, `Snapshot.Problem` without its dataset check → `TestASnapshotOfAnotherDatasetIsRefused` red.
- mutation: AC 5, the starting fingerprint's `ledgerCubeFacts` edited to 1 in `^OcuRush.Snapshot` (data, restored afterwards) → `TestTheStartingFingerprintIsTheKit` red; no code mutation of `Fingerprint` can reach it, since the test reads what the snapshot holds.
- mutation: AC 2, `RestoreTable` without its stop on an unknown row → `TestAResetStopsOnARowItDoesNotKnow` red (a runtime error instead of the named table and uid).
- mutation: `RecordPath` without its `uid = "."` refusal → `TestARecordCallRefusesABadUidOrApiName` red ("nothing was sent").
- mutation: AC 7, `EnsureSnapshot` called after the `Season:` line (repo file, restored from a scratchpad copy) → `ci/install-test.sh` red ("does not hold the Snapshot, Season and Game lines in that order").

**QA additions (qa stage; four tests added to `src/OcuRush/Test/Reset.cls`, no new file; each mutation loaded into `ocr-2-3-dev` from a scratchpad copy of the class, the repo file loaded back, `git diff --stat` unchanged by the mutations):**
- mutation: AC 2, `Snapshot.Fingerprint` with `dollars` fixed at 0 → `TestTheFingerprintSumsTheColumnsAndCountsTheCube` red ("the ledger row is counted and its units and dollars summed"); every other test of the class stayed green, so the gap was real.
- mutation: AC 2, `Snapshot.Fingerprint` with `ledgerCubeFacts` fixed at 0 → `TestTheFingerprintSumsTheColumnsAndCountsTheCube` red ("the ledger cube's fact is counted"); every other test stayed green.
- mutation: AD-19 / Always (`Today()` is "" with no row), `Clock.Today` answering the day zero date when there is no row → `TestWithNoGameRowTheClockIsEmptyAndAResetMakesTheRow` red.
- mutation: AC 2 (step 2, the row is created when there is none), `Reset.Mark` without its `%New()` → `TestWithNoGameRowTheClockIsEmptyAndAResetMakesTheRow` red (`<INVALID OREF>`, no row).
- mutation: AC 2 (step 1, a season is active), `Reset.Precondition` without its empty-season check → `TestWithNoActiveSeasonAResetIsRefused` red (the refusal names the dataset, not the missing season).
- mutation: Never (no REST or product call under the world lock), a `ListRecords("issues")` call added inside `Reset.Mark`'s locked region → `TestNoCallToTheProductRunsUnderTheWorldLock` red (names `OcuRush.Engine.Reset:Mark`).
- mutation: AC 2 (the call-log row without a run is kept), `Reset.ClearStore` without `WHERE Run IS NOT NULL` → `TestResetReturnsTheStartingFingerprint` red ("the call log row without a run is kept"); already pinned by that test, run to confirm.

**Review additions (code-review stage, 2026-12-04; each mutation was loaded into the throwaway `ocr-2-3-cr` from a scratchpad copy, and the repo file was loaded back; the repo files were never changed by a mutation):**
- mutation: Never (no REST call under the world lock), `Do ##class(OcuRush.Engine.Snapshot).Fingerprint(.tProbe)` added inside `Reset.ClearStore` → `TestNoCallToTheProductRunsUnderTheWorldLock` red (names `OcuRush.Engine.Reset:Finish`, reached through its callee).
- mutation: Never (`Take` refuses `OCR-` rows), `If 'tEntry.columns.%Size() Continue` at the top of `Snapshot.Take`'s table loop → `TestTakeRefusesAGameRow` red (the `RushEvent` game row is not refused).
- mutation: AC 5 (a registry change is seen), `ResetRegistry.Signature()` returning `..Tables().%Size()` → `TestTheSignatureFollowsTheColumns` red (both assertions).
- mutation: AC 4 (e), `CheckMethod` checking only the first column of a `Writes` line → `TestAnUnregisteredWriteIsAFault` red (four faults; `TwoColumns` not named).
- mutation: AC 4 (e), `CheckMethod` without the fault for a `Writes` line whose table is not registered → `TestAnUnregisteredWriteIsAFault` red (`UnregisteredWriteTable` not named).
- mutation: AC 4 (AD-19 uses), `tDay = $ZDate($Horolog, 3)` added to `Installer.StepNewGame` → `TestNoClassReadsTheClockOutsideTheAllowedUses` red ("reads the clock only as a call timing does: [\"$H\"]").
- mutation: AC 4 (AD-19 member kinds), `Property Stamp As %String [ InitialExpression = {$ZDateTime($Horolog, 3)} ]` added to `Engine.Clock` → `TestNoClassReadsTheClockOutsideTheAllowedUses` red (names `OcuRush.Engine.Clock:Stamp`).
- mutation: AC 4 (AD-19 forms), `tNow = $System.SYS.Horolog()` added to `Clock.Today` → `TestNoClassReadsTheClockOutsideTheAllowedUses` red (names `OcuRush.Engine.Clock:Today`).
- mutation: `RecordPath` without its `uid [ ".."` refusal → `TestARecordCallRefusesABadUidOrApiName` red (`..` and `a..b` now refused by the gateway's message, not the record call's own).
- mutation: AD-5 (every table the engine inserts into is registered), the `SC_Data.HumidityReading` entry removed from the registry → `TestEveryCustomObjectIsInTheRegistry` red.
- mutation: AC 8 (every declared test runs), an `OnBeforeAllTests` returning an error added to `Test.ResetRegistry` (written into the repo file for the image build, then copied back from a scratchpad backup; `git status --short` and `git diff` unchanged) → `OCR_STORY_KEY=2-3 bash ci/gate.sh unit` FAIL ("unit: 167 passed, 0 failed, 172 declared"; "only 167 of 172 declared Test* methods ran"). A first try, a `Test` method in the abstract `ScratchCase`, stayed green (186 passed, 173 declared; DW-61).
- gates on the reviewed tree: `shell` PASS (33 passed); `unit` PASS (172 passed, 0 failed, 172 declared); `install` PASS (Snapshot, Season and Game lines in order, `Game: new game, run 1, day 0 (2026-12-11) in 0.2 s`, repeat run 2, the DW-51 resume to run 3, counts and `Active.Report()` unchanged). No `ocr-2-3-*` stack remains.
- probe (hermeticity, Rule 19): with one kit lot's quantity raised by 1 before the class, `TestTheFingerprintSumsTheColumnsAndCountsTheCube` was red under the old `OnBeforeOneTest` and green under the new one. With a stray `STRAYEV-1` `RushEvent` row left in place, the new setup stops `TestNewGameStartsAtDayZero` and names the fingerprint that differs.

**Shared surfaces:**
- the installer's `STEPS` (`TestStepOrder`) and its output (the `install-test.sh` step-prefix grep and second-run checks);
- `ActivateSeason`'s order and lines (`Test.SeasonActivation` asserts its lines and the record);
- `Config.ProductCubesBuilt` (`Test.CubeBuild` restores it);
- `Store.CallLog` (reset deletes rows with a run; `ScratchCase.MarkCallLog` clean-ups);
- the cube event log (`LatestCubeBuild` callers);
- `^OcuRush.Run` and `Store.Game` (new);
- the declared `Test*` count;
- `Boundary`'s scan, which covers the new Product methods;
- the clock token list (`Test.Generator`).

The implement stage searches the test trees and `ci/` for each of these and updates every assertion of the old shape. Every test added or changed passes on a fresh environment, in either order. Each test creates and removes its own game rows, lots and call-log rows, and leaves the instance at a new game at day 0 with the snapshot matching.

**Manual checks:**
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-3-*`.
- `git ls-files '*.csv'` lists nothing new.

## Auto Run Result

Status: done
Blocking condition: none

**Summary:** the run number (`^OcuRush.Run`), the game row (`Store.Game`), the game clock (`Engine.Clock`), the reset registry, the starting snapshot with its fingerprint, and reset and new game (`Engine.Reset`) are in. `ActivateSeason` keeps its record right after its rows load (DW-51), rebuilds the product cubes when the flag says they are not built, and takes the snapshot last. The installer ends with `StepNewGame`, which prints the `Game:` line.

**Files changed:**
- `src/OcuRush/Store/Game.cls`, `Engine/Clock.cls`, `Engine/ResetRegistry.cls`, `Engine/Snapshot.cls`, `Engine/Reset.cls`: new (`Store/.gitkeep` removed).
- `src/OcuRush/Product/Dataset.cls`: `DeleteRecord`, `PatchRecord`, `ListRecords` `context`, and a path guard.
- `src/OcuRush/Product/Cubes.cls`: `SynchProductCubes` (letter (a)) and the event kind of `LatestCubeBuild`.
- `src/OcuRush/Install/Installer.cls`: the `ActivateSeason` order, `EnsureSnapshot`, `StepNewGame`, `STEPS`.
- `src/OcuRush/Engine/Config.cls`: the `ProductCubesBuilt` doc.
- `src/OcuRush/Test/Reset.cls`, `ResetRegistry.cls`, `Clock.cls`, `WorldWriteDouble.cls`: new; `Test/Generator.cls` and `Test/Installer.cls` changed.
- `ci/install-test.sh`: the `Snapshot:`, `Season:`, `Game:` order, the clock and run read-back, the second-run lines and the DW-51 block.

**Review findings:** 38 from four layers (see the Triage Log). Patched: the `.` uid refusal, the clock scan's extra forms, one `GAMEPREFIX`, the `Test.Reset` header, and four new or extended tests (`TestARecordCallRefusesABadUidOrApiName`, `TestAResetStopsOnARowItDoesNotKnow`, `TestASnapshotOfAnotherDatasetIsRefused`, the run-less call-log count in `TestResetReturnsTheStartingFingerprint`), each with a `mutation:` line; patched by medium count: 4, high: 0. Deferred (frontmatter `deferred:`): the 1000-row read cap, the dataset-change circle, `SynchProductCubes` status trust, a take after a lost snapshot, the rebuild clause pinned only through `Installer.Run`. Rejected with reasons: the rest (spec-bound decisions, theoretical paths, two refuted claims).

**Follow-up review recommended:** true. Four medium findings were patched in this pass, all by adding tests and a guard, each demonstrated red against a mutation and green in the final gates; no specific unverified risk remains beyond the five ledgered items.

**Verification:** `ci/gate.sh shell` PASS (33 passed), `unit` PASS (165 passed, 165 declared), `install` PASS (DW-51 resume to run 3), all after the patches. The reset after a test game took about 0.17 s. Every planned and added mutation went red and was reverted byte-identical. No `ocr-2-3-*` container, volume, network or image remains. The dev slot was not used.

**Residual risks:** a full five-day game over REST may pass the 1 s reset target (DW-52, to 2.7); the five deferred items above.
