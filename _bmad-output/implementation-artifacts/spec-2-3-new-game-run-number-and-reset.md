---
title: 'Story 2.3: New game, run number and reset'
type: 'feature'
created: '2026-12-03'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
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

## Spec Change Log

## Review Triage Log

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

Status: ready-for-dev
Blocking condition: none
