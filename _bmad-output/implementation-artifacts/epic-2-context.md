# Epic 2 Context: One game day, end to end

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Through the API and a scripted play-through, a player starts a new game on the three-day fixture season, advances a day, sees the day's event raised by the product as its own issue and written into that issue's analysis as a scene, chooses, sees the choice accepted at once, carried out on the product's data and confirmed behind it, and finds the next day changed. The epic builds the engine every later epic is tested through: content schema and loader, the generator's kit passthrough, season activation and snapshot, new game and real reset, the two-phase advance, the scene process, the choice pipeline and the play-through that gates content. Milestone: one day plays end to end in real code by Tuesday, December 8.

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

- New game returns the warehouse to day 0 (Friday, December 11, 2026) with nothing of an earlier game left (issues, analyses, options, workflow tasks, waiting processes, changed rows, ledger, score). Two games in a row raise the same issues.
- Day 0 equals the supplied data: 122,783 units in 120 lots; 8 expired lots, 5,091 units; 54 lots, 64,569 units expiring within 21 days; each supplier's on-time share; next-expiring lot per item. Tested against figures computed independently from the kit's files.
- Every scene is a product issue raised by an issue-raising KPI; the engine never creates an issue. Event kinds are closed (`supplier`, `expiry`, `humidity`); this epic wires `expiry` end to end.
- A choice answers `202` at once (same option again `202`, different option `409`); the product's confirmation follows in the background.
- Warm-instance timing: advance to all scenes ready ≤ 2 s; click to outcome shown ≤ 0.5 s (test bound for `applied` 2 s); reset ≤ 1 s; activation ≤ 30 s. The play-through records them and fails past twice the target.
- Determinism: same season, seed and choices give the same days; the generator reads no clock and gives byte-identical files for the same kit, design and seed. Gating tests use recorded weather. Generated datasets stay inside the container, never committed.
- The loader reports every fault with file and JSON path and accepts nothing on any fault; a season whose hash has no committed passing play-through fails the gate.

## Technical Decisions

- **Built on (Epic 1, `src/OcuRush/`)**: `Install.Installer.Run` through the web-apps step (dashboard, `ActivateSeason` and reset-to-day-0 steps still to add); `Install.ProductionItems`, the one item list (so far only `OcuRush Workflow` and the 1 s `Queue Issue Analysis` poll); `Engine.Config` (`^OcuRush.Config`); `Store.CallLog`; `Api.Game` (`%CSP.REST`, no session, only `/health`, the JSON error shape); `BI/Late` cubes over the three custom objects (shapes fixed in the spine: `uid`, `run`, `day`, `gameDate` on each; `RushEvent.kind` and `payload`; one `RushLedger` row per ledger line; one `HumidityReading` per run and day); a single large `Product.Gateway` (`Rest` with its refusal check signs in with the stored credential); `Test.Boundary` (package-wide letter test); `Test.ScratchCase` (scratch and call-log cleanup). The `content/` season folders are empty.
- **Gateway**: only `OcuRush.Product.*` calls `SC.*`, `Ens*` or `Security.*`; product operations use documented loopback REST as `ocurushsvc`. In-process exceptions, one lettered method each: (a) cube sync and analysis-status stamping, (b) writing analysis content in the scene process, (c) dataset load, (d) our cubes, (e) the day's world writes, one typed method per `SC_Data` write declaring table and columns (checked against the reset registry), (f) `WorkflowActionStatus`, (g) reset's deletions, (h) production config, (i) security setup and the credential read. Test-support methods carry only (h) or (i), called only from tests. The gateway writes nothing in Store but the call log, and nothing to the device.
- **Content**: `OcuRush.Content.*` classes extend `%JSON.Adaptor` and refuse unknown fields; `OcuRush.Content.Loader` is the only reader of content files and walks them itself. It checks unique ids, resolved references, 2 or 3 options per scene, closed vocabularies (`OcuRush.Content.Vocabulary`; art ids in `content/art-ids.json`), `maxScenesPerDay`, and no ASCII digit in narrative text unless `"literal": true`. One class per effect verb, `OcuRush.Engine.Effect.<Verb>`, tested against the vocabulary. No class holds a day count, date or season fact.
- **Season**: `OcuRush.Season.Generator` (Embedded Python, standard library) takes the design from the loader's copy plus the kit CSVs, keeps every kit row, adds only post-snapshot rows with the season's id prefix. `Installer.ActivateSeason(id)` is the only activation: load, generate, product-load and count, KPI definitions from rules, cube sync, snapshot.
- **Run and reset**: `^OcuRush.Run` increments only on new game. Inserted rows carry `OCR-<run>-` uids (`OCR-<run>-D<day>-<kind>-<seq>` for events); every async unit carries its run, and stale-run work is refused under the lock. `OcuRush.Engine.ResetRegistry` lists every table and column touched. Reset marks `resetting` (`409 reset-in-progress`), purges OcuRush queues, aborts waiting scene processes, deletes the game's product artifacts and `OCR-` rows, restores columns from the snapshot, clears store, ledger and score, syncs cubes, and must hit the starting fingerprint exactly.
- **Advance**: phase 1 under `^OcuRush.Lock("world")` (10 s) in one transaction: world writes, event rows, scene choice (first scene in declared order whose trigger matches; one trigger evaluator shared with the play-through), `Store.Scene` rows with `sceneId` = event uid, day `raising`. Phase 2 outside the lock, idempotent: sync, raise, analyze, day `open`. A scene not at `workflow` 10 s after phase 2 is `failed` and does not block the day. No lock holder waits on the production or REST.
- **Scene process**: `OcuRush Scene` (pool ≥ 3; `WorkflowActionStatus` blocks 5–10 s) finds its scene by the issue's record uid, fills every slot through the gateway with its source, writes situation, stakes, recommendation and options, waits on a task to `OcuRush Workflow`; never chooses content and never opens the issue object before reporting the action status.
- **Choice**: `Decision.status` `pending`→`applied`|`failed` (set only by the scene process); `productStatus` `awaiting`→`confirmed`|`actionError`→`repaired` (set only by `OcuRush Choice` and repair). Requests go via `OcuRush Entry` to `OcuRush Choice` (pool ≥ 3), which calls `completeissueworkflow` (~5 s; completes the task at its start) and polls the issue every 0.5 s for ≤ 20 s; until final, reads use the issue cache. The next advance repairs earlier `actionError`s and never waits on `awaiting`.
- **State contract**: `GET /state`, `POST /game`, `POST /day/advance`, `POST /scenes/<sceneId>/choice`; `/state` is `{seat, game:{season, day, date, phase}, scenes:[{id, kind, art, mood, text, options, decision:{status, productStatus, outcome}, real}], board, result}`. `real` holds the issue, raising KPI and thresholds, each figure with its source, the calls made (method, path, ms) and labelled game rules. `docs/api.md` and `tests/contract/state-shape.json` define it; keys may be added, never renamed or removed without changing both.
- **Clock**: `OcuRush.Engine.Clock.Today()` is the only "today"; no real-clock reads except provenance times, call timings and the seat timeout (a test searches the source).
- **Product defects**: insert into `SC_Data` without `recordCreatedTime`/`lastUpdatedTime` and check `SQLCODE` each time; guard percentage KPIs against zero denominators; no ISO date-time or text date-range data-API searches; take close times from our ledger; retry cube builds that lose their lock.

## Cross-Story Dependencies

- 2.0 first (no behavior change): 2.4 adds letters (a), (e), (f), (g). Then 2.1 → 2.2 → 2.3 → 2.4 → 2.5 → 2.6 → 2.7.
- 2.2: define how a repeat install recognizes a loaded season (extra kit-table rows read as partial and stop it, DW-29); measure the product loader on a second load of every kit row (DW-7).
- 2.2/2.3 tests name the task-1 KPI and next-expiring lot that fully arrive in 3.1/3.2: create them earlier or test what exists and extend later (DW-2).
- 2.4: record the world-step rule (DW-1) and what the first advance does with the weekend before day 1, plus the fixture's dates (DW-9). Open risk: documented `kpiissues` answered 500 over a custom-object cube (DW-41); an in-process raise needs a new letter, an owner decision still pending. Test `Rest` under an `OcuRushPlayer` request and add a method-and-path allowlist (DW-39, DW-43).
- 2.5: production-item setup must converge on class, pool size and enabled flag (DW-44). 2.6: state the 15 s pending-to-failed rule and re-choice vs `409` (DW-10). 2.7: add the play-through to the amd64 workflow (DW-33).
- Epic 3 adds the other kinds; its weather call runs before phase 1, outside the lock.
