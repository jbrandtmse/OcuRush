# Epic 2 Context: One game day, end to end

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Through the API and a scripted play-through, a player starts a new game on the three-day fixture season, advances a day, sees the day's event raised by the product as its own issue and written into that issue's analysis as a scene, chooses, sees the choice accepted at once, carried out on the product's data and confirmed behind it, and finds the next day changed. The epic builds the engine that every later epic is tested through: the content schema and loader, the generator's kit passthrough, season activation and the snapshot, new game and a real reset, the two-phase advance, the scene process, the choice pipeline and the play-through that gates content. Milestone: one day plays end to end in real code by Tuesday, December 8.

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
- Day 0 equals the supplied data: 122,783 units in 120 lots; 8 expired lots with 5,091 units; 54 lots with 64,569 units expiring within 21 days; each supplier's on-time share; the next-expiring lot per item. These are tested against figures computed independently from the kit's files.
- Every scene is a product issue raised by an issue-raising KPI, and the engine never creates an issue. Event kinds are a closed list (`supplier`, `expiry`, `humidity`); this epic wires `expiry` end to end.
- A choice answers `202` at once. The same option posted again also answers `202`; a different option answers `409`. The product's confirmation follows in the background.
- Timing on a warm instance: advance to all scenes ready ≤ 2 s; click to outcome shown ≤ 0.5 s (the test bound for `applied` is 2 s); reset ≤ 1 s; activation ≤ 30 s. The play-through records each one and fails past twice the target.
- Determinism: the same season, seed and choices give the same days. The generator reads no clock and gives byte-identical files for the same kit, design and seed. Gating tests use recorded weather, and run on throwaway `ocr-*` stacks, never on the dev slot. Generated datasets stay inside the container and are never committed.
- The loader reports every fault with its file and JSON path, and accepts nothing if there is any fault. A season whose hash has no committed passing play-through fails the gate.

## Technical Decisions

- **Built on (Epic 1 and 2.0, `src/OcuRush/`)**:
  - `Install.Installer.Run` runs these steps: config, service user, BI, kit fetch, kit load, custom objects, late cubes, production, web apps. The dashboard, `ActivateSeason` and reset-to-day-0 steps are still to add. `LoadClasses` compiles every file under `src/OcuRush/` except `BI/Late/`, so a new class needs no installer step.
  - `Install.ProductionItems` is the one item list. So far it holds only `OcuRush Workflow` and the 1 s `Queue Issue Analysis` interval.
  - `Engine.Config` (`^OcuRush.Config`) and `Store.CallLog`.
  - `Api.Game`: `%CSP.REST`, no session, only `/health`, and the JSON error shape.
  - `BI/Late` cubes over the three custom objects. Each object has `uid`, `run`, `day` and `gameDate`. `RushEvent` adds `kind` and `payload`. `RushLedger` has one row per ledger line, and `HumidityReading` one row per run and day.
  - `Test.Boundary` (the package-wide letter test), `Test.ScratchCase` (scratch and call-log cleanup) and `Test.ProductMemberMap` (pins the members of each concern class).
  - The `content/` season folders and `tests/contract/` are empty.
- **Gateway, as split by 2.0**: the `OcuRush.Product` package is the gateway.
  - `Product.Gateway` is the base class. It holds `Rest` (documented loopback REST as `ocurushsvc`, with the `Refusal` check, a call-log row and device output captured), the private credential read `ServiceCredential` (i), and the credential test probes.
  - Six concern classes extend it, and none copies its code: `Dataset` (c: kit load and table counts), `Cubes` (c and d: product cube rebuild with lock retry, our own cubes), `DataModel` (custom objects over REST), `Production` (h: items and settings), `Security` (i: BI flag, player role, web apps) and `ServiceUser` (i), which extends `Security`.
  - Put each new lettered method (2.2 and 2.3 for (c) and (g); 2.4 for (a), (e), (f) and (g)) in the matching concern class, or in a new class that extends `Gateway`.
  - The privileged application `OcuRushCredentialRead` lists only Gateway's routine. A `Rest` call reached through a subclass still elevates for one read (measured). Never override `ServiceCredential`, and never add a subclass routine to that application without a ruling.
- **AD-1 letters**: only `OcuRush.Product.*` calls `SC.*`, `Ens*` or `Security.*`. Product operations go through documented REST. The in-process exceptions are one method each, and each names its letter in its doc comment:
  - (a) cube sync and analysis-status stamping
  - (b) writing analysis content in the scene process
  - (c) the dataset load
  - (d) our own cubes
  - (e) the day's world writes: one typed method per `SC_Data` write, declaring its table and columns, checked against the reset registry
  - (f) `WorkflowActionStatus`
  - (g) reset's deletions
  - (h) production config
  - (i) security setup and the credential read

  Test-support methods carry only (h) or (i), and only tests call them. Test classes get no exemption. The gateway writes nothing in Store except the call log, and nothing to the device.
- **Content**: the `OcuRush.Content.*` classes extend `%JSON.Adaptor` and refuse unknown fields. `OcuRush.Content.Loader` is the only reader of content files, and it walks them itself. It checks:
  - ids are unique and references resolve
  - each scene has 2 or 3 options
  - every value is in its closed vocabulary (`OcuRush.Content.Vocabulary`; art ids in `content/art-ids.json`)
  - no day produces more than `maxScenesPerDay` scenes
  - narrative text has no ASCII digit unless marked `"literal": true`

  Each effect verb is one class, `OcuRush.Engine.Effect.<Verb>`, tested against the vocabulary. No class holds a day count, a date or a season fact.
- **Season**: `OcuRush.Season.Generator` (Embedded Python, standard library only) takes the design from the loader's copy plus the kit CSVs. It keeps every kit row and adds only post-snapshot rows, which carry the season's id prefix. `Installer.ActivateSeason(id)` is the only way to activate a season. It loads the content, generates the dataset, loads it into the product and checks counts, creates the KPI definitions from the rules, syncs cubes and takes the snapshot.
- **Run and reset**:
  - `^OcuRush.Run` increments only on new game.
  - Inserted rows carry `OCR-<run>-` uids; events use `OCR-<run>-D<day>-<kind>-<seq>`.
  - Every asynchronous unit carries its run, and work from a stale run is refused under the lock.
  - `OcuRush.Engine.ResetRegistry` lists every table and column the engine touches.
  - Reset marks the game `resetting` (mutating calls answer `409 reset-in-progress`). It purges the OcuRush queues, aborts waiting scene processes, deletes the game's product artifacts and `OCR-` rows, restores registry columns from the snapshot, clears the store, ledger and score, and syncs cubes. It must match the starting fingerprint exactly.
- **Advance**:
  - Phase 1 runs under `^OcuRush.Lock("world")` (10 s timeout) in one transaction. It applies the world writes, writes the event rows, and chooses each event's scene: the first scene in declared order whose trigger matches. One trigger evaluator is shared with the play-through. It writes `Store.Scene` rows with `sceneId` = the event uid and sets the day to `raising`.
  - Phase 2 runs outside the lock and is idempotent: sync, raise, analyze, then the day is `open`.
  - A scene that has not reached `workflow` 10 s after phase 2 becomes `failed` and does not block the day.
  - No lock holder waits on the production or on a REST call.
- **Scene process**: `OcuRush Scene` (pool ≥ 3) finds its scene by the issue's record uid and fills every slot through the gateway, with its source. It writes the situation, stakes, recommendation and options, then waits on a task to `OcuRush Workflow`. It never chooses content, and never opens the issue object before reporting the action status. `WorkflowActionStatus` blocks for 5–10 s.
- **Choice**:
  - `Decision.status` goes `pending`→`applied` or `failed`, and only the scene process sets it.
  - `productStatus` goes `awaiting`→`confirmed` or `actionError`→`repaired`, and only `OcuRush Choice` and repair set it.
  - Requests go through `OcuRush Entry` to `OcuRush Choice` (pool ≥ 3). `OcuRush Choice` calls `completeissueworkflow` (about 5 s), then reads the issue every 0.5 s for at most 20 s. Until `productStatus` is final, reads use the issue cache.
  - The next advance repairs earlier `actionError`s and never waits on `awaiting`.
- **State contract**: the routes are `GET /state`, `POST /game`, `POST /day/advance` and `POST /scenes/<sceneId>/choice`.
  - `/state` returns `{seat, game:{season, day, date, phase}, scenes:[{id, kind, art, mood, text, options, decision:{status, productStatus, outcome}, real}], board, result}`.
  - `real` holds the issue, the raising KPI and its thresholds, each figure with its source, the calls made (method, path, ms) and the game rules, labeled as such.
  - `docs/api.md` and `tests/contract/state-shape.json` define the contract. Keys may be added; renaming or removing one means changing both.
- **Clock**: `OcuRush.Engine.Clock.Today()` is the only "today". Nothing reads the real clock except provenance times, call timings and the seat timeout, and a test searches the source for it.
- **Product defects**:
  - Insert into `SC_Data` without `recordCreatedTime` or `lastUpdatedTime`, and check `SQLCODE` after every statement.
  - Guard percentage KPIs against zero denominators.
  - Never search the data API with ISO date-times or text date ranges.
  - Take close times from our ledger.
  - Retry cube builds that lose their lock.

## Cross-Story Dependencies

- 2.0 is done and changed no behavior. Stories 2.1 → 2.2 → 2.3 → 2.4 → 2.5 → 2.6 → 2.7 build on its concern classes. 2.2 uses `Dataset` and `Cubes`; 2.3 and 2.4 add (g); 2.4 adds (a), (e) and (f); 2.5 uses `Production`.
- 2.2:
  - Define how a repeat install recognizes a loaded season: extra kit-table rows currently read as a partial load and stop the install (DW-29).
  - Measure what the product loader does on a second load of every kit row (DW-7).
- 2.2/2.3: the tests name the task-1 KPI and the next-expiring lot, which fully arrive only in 3.1 and 3.2. Either create them earlier, or test what exists and extend the tests later (DW-2).
- 2.4:
  - Record the world-step rule (DW-1), what the first advance does with the weekend before day 1, and the fixture's dates (DW-9).
  - Open risk: the documented `kpiissues` call answered 500 over a custom-object cube (DW-41). An in-process raise needs a new AD-1 letter, which is an owner decision still pending.
  - `Rest` under an `OcuRushPlayer` request is now measured. It signs in and its output capture leaves the JSON intact, but its call-log write fails with `<PROTECT>`, because the player role reads the SC database only (DW-39). Fixing it means either a ruled privileges change or moving the log write behind the privileged routine.
  - Add a method-and-path allowlist to `Refusal` (DW-43).
- 2.5: production-item setup must converge on class, pool size and enabled flag (DW-44).
- 2.6: state the 15 s pending-to-failed rule, and how a re-choice differs from the `409` (DW-10).
- 2.7: add the play-through to the amd64 workflow (DW-33).
- Epic 3 adds the other event kinds. Its weather call runs before phase 1, outside the lock.
