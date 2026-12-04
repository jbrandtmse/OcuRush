# Epic 2 Context: One game day, end to end

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Through the API and a scripted play-through, a player starts a new game on the three-day fixture season and advances a day. The day's event is raised by the product as its own issue and written into that issue's analysis as a scene. The player chooses, sees the choice accepted at once, carried out on the product's data and confirmed behind it, and finds the next day changed. The epic builds the engine that every later epic is tested through: the content schema and loader, the generator's kit passthrough, season activation and the snapshot, new game and a real reset, the two-phase advance, the scene process, the choice pipeline, and the play-through that gates content. Milestone: one day plays end to end in real code by Tuesday, December 8.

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
- Day 0 equals the supplied data: 122,783 units in 120 lots; 8 expired lots with 5,091 units; 54 lots with 64,569 units expiring within 21 days; each supplier's on-time share; the next-expiring lot per item. Tests check these against figures computed independently from the kit's files.
- Every scene is a product issue raised by an issue-raising KPI, and the engine never creates an issue. Event kinds are a closed list (`supplier`, `expiry`, `humidity`). This epic wires `expiry` end to end.
- A choice answers `202` at once. The same option posted again also answers `202`; a different option answers `409`. The product's confirmation follows in the background.
- Timing on a warm instance:
  - advance to all scenes ready: at most 2 s
  - click to outcome shown: at most 0.5 s (the test bound for `applied` is 2 s)
  - reset: at most 1 s
  - activation: at most 30 s

  The play-through records each timing and fails past twice the target.
- Determinism: the same season, seed and choices give the same days. The generator reads no clock and gives byte-identical files for the same kit, design and seed. Gating tests use recorded weather and run on throwaway `ocr-*` stacks, never on the dev slot. Generated datasets stay inside the container and are never committed.
- A season whose hash has no committed passing play-through fails the gate.

## Technical Decisions

- **Built on (Epic 1, 2.0 and 2.1, `src/OcuRush/`)**:
  - `Install.Installer.Run` runs these steps: config, service user, BI, kit fetch, kit load, custom objects, late cubes, production, web apps. The dashboard, `ActivateSeason` and reset-to-day-0 steps are still to add. `LoadClasses` compiles every file under `src/OcuRush/` except `BI/Late/`, so a new class needs no installer step.
  - `Install.ProductionItems` is the one item list. So far it holds only `OcuRush Workflow` and the 1 s `Queue Issue Analysis` interval.
  - `Engine.Config` (`^OcuRush.Config`, with `Root()`), `Store.CallLog`, and `Api.Game` (`%CSP.REST`, no session, only `/health`, the JSON error shape).
  - `BI/Late` cubes over the three custom objects. Each object has `uid`, `run`, `day` and `gameDate`. `RushEvent` adds `kind` and `payload`. `RushLedger` has one row per ledger line, and `HumidityReading` one row per run and day.
  - Tests: `Test.Boundary` (package-wide letter test), `Test.ScratchCase` (scratch and call-log cleanup), `Test.ProductMemberMap`, `Test.ContentReaders` (only the loader reads content files), `Test.ContentVocabulary` (verbs equal the verb classes) and `Test.ContentLoader`.
  - `content/fixture-3day/` and `content/art-ids.json` exist. `content/rush-week/`, `content/weather/` and `tests/contract/` are empty.
- **Gateway**: the `OcuRush.Product` package is the gateway.
  - `Product.Gateway` is the base class. It holds `Rest` (documented loopback REST as `ocurushsvc`, with the `Refusal` check, a call-log row, and device output captured), the private credential read `ServiceCredential` (i), and the credential test probes.
  - Six concern classes extend it without copying its code: `Dataset` (c: kit load, table counts), `Cubes` (c and d), `DataModel` (custom objects over REST), `Production` (h), `Security` (i: BI flag, player role, web apps) and `ServiceUser` (i, extends `Security`).
  - Put each new lettered method in the matching concern class, or in a new class that extends `Gateway`.
  - The privileged application `OcuRushCredentialRead` lists only Gateway's routine. Never override `ServiceCredential`, and never add a subclass routine to that application without a ruling.
- **AD-1 letters**: only `OcuRush.Product.*` calls `SC.*`, `Ens*` or `Security.*`. Product operations go through documented REST. Each in-process exception is one method that names its letter in its doc comment:
  - (a) cube sync and analysis-status stamping
  - (b) writing analysis content in the scene process
  - (c) the dataset load
  - (d) our own cubes
  - (e) the day's world writes: one typed method per `SC_Data` write, declaring its table and columns, checked against the reset registry
  - (f) `WorkflowActionStatus`
  - (g) reset's deletions
  - (h) production config
  - (i) security setup and the credential read
  - (j) conditional: raising KPI issues in-process through `KpiIssueUtil.updateIssuesForKpi`, in one gateway method. Use it only if `kpiissues` is measured unable to raise the issues and the cause cannot be fixed within REST (for example by a role for the service user). `OcuRushPlayer` gains no new access for it.

  Test-support methods carry only (h) or (i), and only tests call them. Test classes get no exemption. The gateway writes nothing in Store except the call log, and nothing to the device.
- **Content (built in 2.1)**:
  - Files: `content/<season-id>/season.json`, `scenes/<scene-id>.json`, and `playthrough.json` (written by 2.7). `season.json` lists the scene order. A scene's trigger is `on: {kind, when: [{condition, value}]}`. Slots are `{camelCase}`. `"literal": true` on an object exempts its text from the digit rule. Effects are flat: `{"verb": ..., <params>}`.
  - Schema: the `OcuRush.Content.*` classes `Season`, `Day`, `Design`, `Rules`, `Scene`, `Trigger`, `Condition`, `Option` and `Effect`. Each extends `%JSON.Adaptor`, refuses unknown fields, and declares `NARRATIVE` and `SLOTTED` for the text checks. Ids are at most 64 characters (this matches `RushLedger.optionId`), and narrative text is at most 1000. `Design` holds only `seed` and `idPrefix`, and `Rules` only `maxScenesPerDay`.
  - `Loader.Load(contentDir, seasonId, Output season, Output faults) As %Status` is the only reader of content files. The caller passes `contentDir`, because content depends on nothing of ours. It collects every fault as `{file, path, message}` (file relative to `contentDir`; path such as `$.options[1].effects[0].verb`) and accepts nothing on any fault. On success, `season.sceneObjects` holds the scenes in declared order.
  - `Content.Vocabulary` (XData) provides `Get()`, `Conditions(kind)` and `Slots(kind)`. It lists the kinds, the moods (`calm`, `tense`, `urgent`) and the conditions:
    - `day-at-least` and `day-at-most`, for every kind. Game day 1 is the first day after day 0, and both bounds are included.
    - `units-at-least` and `days-left-at-most`, for expiry.

    It also lists the slots (`date` for every kind; for expiry `item`, `lot`, `units`, `expiresOn`, `daysLeft`, `value`), the verbs with their params, and the `percent` type (1 to 100). A new entry is an engine story, never a content change.
  - Verbs: each is one class `OcuRush.Engine.Effect.<Verb>` extending the abstract `OcuRush.Engine.EffectVerb` (`Parameter VERB`). They declare only their verb so far: `sell-lot` sells `share`% of the event's lot at `price`% of its unit price, and `write-off-lot` removes `share`% of it from stock.
  - Fixture: day 0 is 2026-12-11; the days are Mon to Wed, Dec 14 to 16; `seed` 1214; `idPrefix` `FX`; `maxScenesPerDay` 3. It has two expiry scenes: `expiry-whole-lot` (`units-at-least` 1000, three options) and the catch-all `expiry-short-dated` (two options). Between them they use both verbs.
  - No class holds a day count, a date or a season fact.
- **Season**: `OcuRush.Season.Generator` (Embedded Python, standard library only) takes the design from the loader's copy, plus the kit CSVs. It keeps every kit row and adds only post-snapshot rows, which carry the season's id prefix. `Installer.ActivateSeason(id)` is the only way to activate a season. It loads the content, generates the dataset, loads it into the product and checks counts, creates the KPI definitions from the rules, syncs cubes and takes the snapshot.
- **Run and reset**:
  - `^OcuRush.Run` increments only on new game.
  - Inserted rows carry `OCR-<run>-` uids. Events use `OCR-<run>-D<day>-<kind>-<seq>`.
  - Every asynchronous unit carries its run, and work from a stale run is refused under the lock.
  - `Engine.ResetRegistry` lists every table and column the engine touches.
  - Reset marks the game `resetting`, and mutating calls then answer `409 reset-in-progress`. It purges the OcuRush queues and aborts waiting scene processes. It deletes the game's product artifacts and `OCR-` rows, and restores the registry columns from the snapshot. It clears the store, ledger and score, and syncs cubes. The result must match the starting fingerprint exactly.
- **Advance**:
  - Phase 1 runs under `^OcuRush.Lock("world")` (10 s timeout), in one transaction. It applies the world writes, writes the event rows, and picks each event's scene: the first scene in declared order whose trigger matches. The same trigger evaluator serves the play-through. It writes `Store.Scene` rows with `sceneId` = the event uid and sets the day to `raising`.
  - Phase 2 runs outside the lock and is idempotent: sync, raise, analyze, then the day is `open`.
  - A scene that has not reached `workflow` 10 s after phase 2 becomes `failed` and does not block the day. No lock holder waits on the production or on a REST call.
- **Scene process**: `OcuRush Scene` (pool ≥ 3) finds its scene by the issue's record uid and fills every slot through the gateway, with its source. It writes the situation, stakes, recommendation and options, then waits on a task to `OcuRush Workflow`. It never chooses content, and never opens the issue object before reporting the action status. `WorkflowActionStatus` blocks for 5–10 s.
- **Choice**:
  - `Decision.status` goes `pending`→`applied` or `failed`, and only the scene process sets it.
  - `productStatus` goes `awaiting`→`confirmed`, or `actionError`→`repaired`. Only `OcuRush Choice` and repair set it.
  - A request goes through `OcuRush Entry` to `OcuRush Choice` (pool ≥ 3). It calls `completeissueworkflow` (about 5 s), then reads the issue every 0.5 s for at most 20 s. Until the status is final, reads use the issue cache.
  - The next advance repairs earlier `actionError`s and never waits on `awaiting`.
- **State contract**: the routes are `GET /state`, `POST /game`, `POST /day/advance` and `POST /scenes/<sceneId>/choice`. `/state` returns `{seat, game:{season, day, date, phase}, scenes:[{id, kind, art, mood, text, options, decision:{status, productStatus, outcome}, real}], board, result}`. `real` holds the issue, the raising KPI and its thresholds, each figure with its source, the calls made (method, path, ms) and the game rules, labeled as such. `docs/api.md` and `tests/contract/state-shape.json` define the contract. Keys may be added; renaming or removing one means changing both.
- **Clock**: `Engine.Clock.Today()` is the only "today". Nothing else reads the real clock, apart from provenance times, call timings and the seat timeout. A test searches the source for this.
- **Product defects**:
  - Insert into `SC_Data` without `recordCreatedTime` or `lastUpdatedTime`, and check `SQLCODE` after every statement.
  - Guard percentage KPIs against zero denominators.
  - Never search the data API with ISO date-times or text date ranges.
  - Take close times from our ledger.
  - Retry cube builds that lose their lock.

## Cross-Story Dependencies

- 2.0 and 2.1 are done. 2.2 → 2.3 → 2.4 → 2.5 → 2.6 → 2.7 build on them.
- 2.2:
  - `ActivateSeason` calls `Loader.Load(Config.Root() _ "content/", id)`, keeps the accepted copy (2.2 decides where), and hands `season.design` to the generator as JSON.
  - It adds the `Design` fields the generator needs, with fixture values.
  - It defines how a repeat install recognizes a loaded season (DW-29) and measures the product loader's second load of every kit row (DW-7).
- 2.2/2.3: the tests name the task-1 KPI and the next-expiring lot, which fully arrive only in 3.1 and 3.2. Either create them earlier, or test what exists and extend the tests later (DW-2).
- 2.3 and 2.4 add letter (g). 2.4 also adds (a), (e) and (f).
- 2.4:
  - The trigger evaluator reads `sceneObjects` order, `trigger.kind`, `trigger.when` and `rules.maxScenesPerDay`, using `Vocabulary.Conditions`.
  - 2.4 decides what an event of a kind with no scene does.
  - It records the world-step rule (DW-1) and the weekend between day 0 and day 1 (DW-9).
  - `kpiissues` answered 500 over a custom-object cube (DW-41). 2.4 diagnoses this first and fixes it within REST if possible; only then does it fall back to letter (j). If the cause is a product defect, it writes a minimal reproduction for the Contest Planner.
  - `Rest` under `OcuRushPlayer`: the call-log write fails with `<PROTECT>` (DW-39). Fixing it needs a ruled privileges change, or moving the log write behind the privileged routine. Add a method-and-path allowlist to `Refusal` (DW-43).
- 2.5:
  - It fills slots from `Vocabulary.Slots(kind)`, adds `OcuRush Scene` through `Production`, and production-item setup must converge on class, pool size and enabled flag (DW-44).
  - The fixture's "{daysLeft} days left" reads "1 days left" (DW-50, reopen if seen).
- 2.6:
  - It adds the apply contract to `EffectVerb` and implements `SellLot` and `WriteOffLot`, with ledger rows.
  - It states the 15 s pending-to-failed rule and how a re-choice differs from the `409` (DW-10).
- 2.7:
  - The play-through lists `literal` objects from the loaded copy. The season-folder SHA-256 must come from a new loader method.
  - Add the play-through to the amd64 workflow (DW-33).
- Epic 3 adds the other event kinds and their vocabulary entries; recheck DW-48 and DW-49 when it does. Its weather call runs before phase 1, outside the lock.
