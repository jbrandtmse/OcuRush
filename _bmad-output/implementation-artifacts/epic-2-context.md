# Epic 2 Context: One game day, end to end

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Through the API and a scripted play-through, a player starts a new game on the three-day fixture season and advances a day. The product raises the day's event as its own issue, and that issue's analysis carries it as a scene. The player chooses and sees the choice accepted at once. The choice is carried out on the product's data and confirmed in the background, and the next day is different because of it. The epic builds the engine that every later epic is tested through: the content schema and loader, the generator's kit passthrough, season activation, new game with a snapshot and a real reset, the two-phase advance, the scene process, the choice pipeline, and the play-through that gates content. Milestone: one day plays end to end in real code by Tuesday, December 8.

## Stories

- Story 2.0: Epic 1 Deferred Cleanup (split the product gateway by concern)
- Story 2.1: The content schema, the loader and the fixture
- Story 2.2: Season activation and the generator's kit passthrough
- Story 2.3: New game, run number and reset
- Story 2.4: An advance raises the day's issue
- Story 2.5: The scene appears
- Story 2.6: A choice is carried out at once and confirmed behind it
- Story 2.7: The play-through and the content gate

## Requirements & Constraints

- New game returns the warehouse to day 0 (Friday, December 11, 2026) with nothing left of an earlier game: no issues, analyses, options, workflow tasks, waiting processes, changed rows, ledger or score. Two games in a row raise the same issues.
- Day 0 equals the supplied data: 122,783 units in 120 lots; 8 expired lots with 5,091 units; 54 lots with 64,569 units expiring within 21 days; the next-expiring lot for each of the 16 items. The day-0 rules:
  - expired: expiry before day 0;
  - within 21 days: day 0 to day 0 + 21, both ends included;
  - next lot per item: quantity above 0 and expiry after day 0 + 21, earliest expiry first, then lowest uid.
  
  Each supplier's on-time share at day 0 is tested in 3.1.
- Every scene is a product issue raised by an issue-raising KPI. The engine never creates an issue. Event kinds are a closed list (`supplier`, `expiry`, `humidity`), and this epic wires `expiry` end to end.
- A choice answers `202` at once, and so does the same option posted again. A different option answers `409`. The product's confirmation follows in the background.
- Timing on a warm instance:
  - advance to all scenes ready: at most 2 s;
  - click to outcome shown: at most 0.5 s (the test bound for `applied` is 2 s);
  - reset: at most 1 s;
  - activation: at most 30 s.
  
  The play-through records each and fails past twice the target.
- Determinism: the same season, seed and choices give the same days.
- Destructive and gating tests run on throwaway `ocr-*` stacks with recorded weather, never on the dev slot. Generated datasets stay inside the container and are never committed.
- A season whose hash has no committed passing play-through fails the gate.

## Technical Decisions

- **Installer**: `Install.Installer.Run` runs these steps, in order: config, service user, BI, kit fetch, kit load, custom objects, late cubes, production, web apps, `StepActivateSeason`, `StepNewGame`.
  - The dashboard step is still to add (Epic 7).
  - Every `Run` starts a new game, so the run goes up by one each time. It prints `Game: new game, run <n>, day 0 (<date>) in <s> s`.
  - `SEASONS` maps every profile to `fixture-3day` until 6.1.
  - `LoadClasses` compiles everything under `src/OcuRush/` except `BI/Late/`.
  - `Install.ProductionItems` is the one item list. It holds only `OcuRush Workflow` and the 1 s `Queue Issue Analysis` interval.
- **Gateway** (`OcuRush.Product`): `Gateway` is the base class. It holds:
  - `Rest`: documented loopback REST as `ocurushsvc`, with the `Refusal` check, a call-log row and the device output captured;
  - the private credential read `ServiceCredential` (i), which no class overrides.

  Concern classes extend it:
  - `Dataset`: `LoadKit` (c), `KitTableCounts`, and documented REST through `ListRecords(api, .rows, pageSize=1000, context)`, `DeleteRecord(api, uid, context)` and `PatchRecord(api, uid, body, context)`. The uid and API name are validated, and `ListRecords` errors on a full page;
  - `Cubes`: `BuildOwnCubes` (d), `SynchProductCubes` (a, the product's sync task through `RetryOnLock`, output captured), and `LatestCubeBuild(cube, event="build")`, which adds `facts`;
  - `DataModel`, `Production` (h), `Security` (i) and `ServiceUser` (i).

  Put each new lettered method in the matching class, or in a new class that extends `Gateway`.
- **AD-1 letters**: only `OcuRush.Product.*` calls `SC.*`, `Ens*` or `Security.*`. Product operations go through documented REST. Each in-process exception is one method that names its letter:
  - (a) cube sync and analysis-status stamping;
  - (b) writing analysis content in the scene process;
  - (c) the dataset load;
  - (d) our own cubes;
  - (e) the day's world writes. Each is one typed method per `SC_Data` write, whose doc comment holds `Writes <SC_Data.Table>: <col>[, <col>]` or `Inserts <SC_Data.Table>` lines. `ResetRegistry.CheckDeclarations` checks them against the registry, and `Test.ResetRegistry` fails on an unregistered table or column, or on an (e) method with no declaration;
  - (f) `WorkflowActionStatus`;
  - (g) reset's deletion of issues, analyses, options, workflow tasks and processes. It is not used yet. Reset's row deletes and restores use documented REST and need no letter;
  - (h) production config;
  - (i) security setup and the credential read;
  - (j) conditional: raising KPI issues in-process through `KpiIssueUtil.updateIssuesForKpi`. Use it only if `kpiissues` is measured unable and REST cannot fix the cause. `OcuRushPlayer` gains nothing for it.

  Test classes get no exemption and run no SQL on `SC_Data`. Apart from the call log, the gateway writes nothing in Store, and it writes nothing to the device.
- **Content** (2.1, 2.2):
  - Files: `content/<season-id>/season.json`, `scenes/<scene-id>.json`, and `playthrough.json` (2.7).
  - The `OcuRush.Content.*` schema classes extend `%JSON.Adaptor` and refuse unknown fields.
  - `Loader.Load(contentDir, seasonId, .season, .faults)` is the only reader of content files, and it accepts nothing on any fault. `season.sceneObjects` holds the scenes in declared order.
  - `Content.Vocabulary` gives `Conditions(kind)` and `Slots(kind)`:
    - conditions: `day-at-least` and `day-at-most` for every kind (day 1 is the first day after day 0, bounds inclusive), plus `units-at-least` and `days-left-at-most` for expiry;
    - slots: `date`, plus `item`, `lot`, `units`, `expiresOn`, `daysLeft` and `value` for expiry.
  - Verbs are `OcuRush.Engine.Effect.<Verb>` classes extending abstract `EffectVerb`. `SellLot` (`share`%, `price`%) and `WriteOffLot` (`share`%) declare only their verb so far.
- **Fixture**:
  - day 0 is 2026-12-11, and the days are Mon to Wed, Dec 14 to 16;
  - `seed` 1214 and `idPrefix` `FX`, with one forecast that yields `FX-DP-001`;
  - `maxScenesPerDay` 3;
  - two expiry scenes: `expiry-whole-lot` (`units-at-least` 1000, three options) and the catch-all `expiry-short-dated` (two options).
  
  No class holds a day count, a date or a season fact.
- **Season**: `Season.Active` keeps the active season in `^OcuRush.Season`, outside Store, so reset keeps it. It offers `Id()`, `Prefix()`, `Dataset()`, and `Copy(.season)`, which gives `dayZero`, the days and `sceneObjects`. Engine code reads content only through `Copy`.
  - `Installer.ActivateSeason(id)` is the only way to activate a season. Its order:
    1. load the content;
    2. check the kit;
    3. generate;
    4. decide the load;
    5. when it loads, clear `ProductCubesBuilt`, then `LoadKit` the `additions/`;
    6. `Keep` the record (DW-51: a stopped activation resumes through `Run`);
    7. count check;
    8. rebuild the product cubes when needed;
    9. `EnsureSnapshot`;
    10. print the `Season:` line.
  - It still lacks the KPI-definition step.
  - The product's loader only inserts. Kit counts leave out `OCR-` rows and rows with the active prefix.
- **Run, game and reset** (2.3, as built):
  - `^OcuRush.Run` holds the run number. Only `Engine.Reset.NewGame(.run)` changes it, by one, in its marking step. Inserted rows carry `OCR-<run>-` uids, and events use `OCR-<run>-D<day>-<kind>-<seq>`. Every asynchronous unit carries its run, and stale-run work is refused under the lock (2.6).
  - `Store.Game` is one row (`Season`, `Day`, `Date` ISO, `Status` `resetting`/`ready`), read with `Current()`. `Engine.Clock.Today()` returns its `Date`. `Reset.InProgress()` is 1 while the status is `resetting`.
  - `Engine.ResetRegistry` (XData `tables`: `table`, `api`, `columns`, optional `units`/`dollars`) lists `SC_Data.ProductInventory` (`quantity`) and the three custom objects `RushEvent`, `RushLedger` (units, amount) and `HumidityReading` (insert only). A story that writes a new table or column adds it here. The registry only grows, and any change alters `Signature()`.
  - `Engine.Snapshot` (`^OcuRush.Snapshot`) records the starting state:
    - `Take(dataset)` keeps each registry row's listed columns by uid and refuses if any `OCR-` row exists;
    - it also keeps the starting fingerprint (rows and unit and dollar sums per table, `ledgerCubeFacts`, `issues`) and the registry signature;
    - `Matches(dataset)` and `Problem(dataset)` check the snapshot against the active dataset and the current registry.
  - `Reset(oldRegistry=0)` and `NewGame` share one worker:
    1. Precondition: the snapshot matches, or `run the installer again` is the refusal.
    2. Mark `resetting` under the lock.
    3. Outside the lock, over REST with context `{run}`: delete `OCR-` rows, and PATCH the columns that differ from the snapshot. It stops on a row that is neither a game row nor in the snapshot.
    4. Sync the product cubes and rebuild OcuRush's cubes.
    5. Under the lock, clear every persistent `OcuRush.Store.*` class except `Game`. Call-log rows with no run stay. Then set `Game` to day 0 and `ready`.
    
    A stopped reset stays `resetting`, and the next `Reset` or `NewGame` recovers it. `Reset` does not check the fingerprint; tests and the play-through do.
  - Pieces still to come:
    - in reset, deleting issues, analyses and options (2.4, letter (g)), and the queue purge, process abort and task deletion (2.5);
    - in the fingerprint, zero analyses (2.4), zero tasks and processes (2.5), and the task-1 KPI per supplier (3.1).
- **Concurrency**: the world lock is `^OcuRush.Lock("world")` with a 10 s timeout. It is still a literal in `Reset`'s `Mark` and `Finish` (DW-59: share an accessor when a second class takes it). No lock holder waits on REST or the production. `Test.Reset` follows same-class callees to check this.
- **Advance**: phase 1 runs under the lock, in one transaction:
  - the world writes and the event rows;
  - each event's scene: the first in declared order whose trigger matches, from one evaluator shared with the play-through;
  - `Store.Scene` rows with `sceneId` = the event uid;
  - the day set to `raising`.
  
  Phase 2 runs outside the lock and is idempotent: sync, raise, analyze, then the day is `open`. A scene not at `workflow` 10 s after phase 2 becomes `failed` without blocking the day.
- **Scene process**: `OcuRush Scene` (pool ≥ 3) finds its scene by the issue's record uid and fills every slot through the gateway, with its source. It writes the situation, stakes, recommendation and options, then waits on a task to `OcuRush Workflow`. It never chooses content, and it never opens the issue object before reporting the action status.
- **Choice**: two status fields track a decision.
  - `Decision.status` goes `pending`→`applied`/`failed`, and only the scene process sets it.
  - `productStatus` goes `awaiting`→`confirmed`, or `actionError`→`repaired`. Only `OcuRush Choice` and repair set it.
  
  Requests go `OcuRush Entry` → `OcuRush Choice` (pool ≥ 3), which calls `completeissueworkflow` and reads the issue every 0.5 s for at most 20 s. Until the status is final, reads use the issue cache. The next advance repairs earlier `actionError`s and never waits on `awaiting`.
- **State contract**: the routes are `GET /state`, `POST /game`, `POST /day/advance` and `POST /scenes/<sceneId>/choice`.
  - `/state` returns `{seat, game:{season, day, date, phase}, scenes:[{id, kind, art, mood, text, options, decision:{status, productStatus, outcome}, real}], board, result}`.
  - `real` holds the issue, the raising KPI and its thresholds, each figure with its source, the calls (method, path, ms) and labeled game rules.
  - `docs/api.md` and `tests/contract/state-shape.json` define it. Keys may be added, never renamed or removed alone.
- **Clock**: `Clock.Today()` is the only "today". `Test.Clock` scans every member kind for clock reads. Each read must be listed in its `Allowed` XData with a use (`provenance`, `call timing`, `seat timeout`) and stay within that use's patterns. A new timing read needs an entry.
- **Measured product behavior**:
  - Insert into `SC_Data` without `recordCreatedTime`/`lastUpdatedTime`, and check `SQLCODE`.
  - Guard percentage KPIs against zero denominators.
  - Never search the data API with ISO date-times or text date ranges.
  - Take close times from our ledger.
  - Retry cube builds that lose their lock.
  - The data API returns 100 rows unless you pass `pageSize`. `?uid=` does not prefix-match. A listed custom-object Date column reads back as a `$Horolog` number, though POST takes ISO.
  - Warm REST calls take about 10 ms. `PUT` cannot carry `uid`, so use `PATCH`.

## Cross-Story Dependencies

- 2.0 to 2.3 are done. 2.4 → 2.5 → 2.6 → 2.7 build on them.
- **2.4**:
  - In `ActivateSeason`: create or update the expiry KPI definition from the season's rules.
  - The trigger evaluator reads `sceneObjects`, `trigger.kind`, `trigger.when` and `maxScenesPerDay`.
  - Register every world-write table and column, with (e) declarations.
  - Record the world-step rule (DW-1) and the weekend between day 0 and day 1 (DW-9).
  - DW-41: `kpiissues` answered 500 over a custom-object cube. Fix it within REST first, use letter (j) only as a fallback, and write a minimal reproduction if it is a product defect.
  - DW-39/DW-43: `Rest` under `OcuRushPlayer` (a player request must write the run, the game row and the call log), and a method-and-path allowlist in `Refusal`.
  - Add `POST /game` through `NewGame`. The other mutating routes answer `409 reset-in-progress` while `InProgress()`, but `POST /game` never does (DW-58).
  - DW-55: after a reset or advance, check the product sync's synch rows as `BuildProductCubes` checks its build rows.
  - Reset deletes issues, analyses and options under (g), and the fingerprint counts zero analyses.
  - Adds letters (a), (e), (f) and (g).
- **2.5**:
  - Fill slots from `Vocabulary.Slots(kind)`.
  - Add `OcuRush Scene` through `Production`. Item setup reconciles class, pool size and the enabled flag (DW-44).
  - Reset purges the OcuRush queues, aborts waiting scene processes and deletes their tasks, and the fingerprint counts zero tasks and processes.
  - Watch "1 days left" (DW-50).
- **2.6**:
  - Add the apply contract to `EffectVerb`, and implement `SellLot` and `WriteOffLot` with ledger rows (`ProductInventory.quantity` is registered).
  - Refuse stale-run work.
  - State the 15 s pending-to-failed rule and re-choice against `409` (DW-10).
  - Test a reset 100 ms after a choice, with the fingerprint checked 15 s later.
- **2.7**:
  - Check `Active.Id()` and `Snapshot.Matches(Active.Dataset())`.
  - Compute the season-folder SHA-256 with a new loader method.
  - Report the fingerprint, and test that two games raise the same issues.
  - DW-52: measure reset after a full play-through against 1 s. If it is over, put reset's deletes and restores under (g) as SQL, which needs an AD-1 change.
  - DW-53: measure rows per registry table, and page `ListRecords` if near 1000.
  - Add the play-through to the amd64 workflow (DW-33).
- **Later**:
  - 3.1 adds the task-1 KPI through `ActivateSeason`, the day-0 on-time test and the KPI in the fingerprint.
  - 3.2 reuses the day-0 lot rule.
  - 4.2's handover and 8.2's start-up call `NewGame`.
  - 5.1's `ReloadSeason` must reset before it takes a new snapshot (DW-54).
  - 6.1 designs `rush-week`.
  - Epic 3's weather call runs before phase 1, outside the lock.
