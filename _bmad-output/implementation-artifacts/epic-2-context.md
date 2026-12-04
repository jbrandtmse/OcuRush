# Epic 2 Context: One game day, end to end

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Through the API and a scripted play-through, a player starts a new game on the three-day fixture season and advances a day. The product raises the day's event as its own issue, and that issue's analysis carries it as a scene. The player chooses and sees the choice accepted at once. The choice is carried out on the product's data and confirmed in the background, and the next day is different because of it. The epic builds the engine that every later epic is tested through: the content schema and loader, the generator's kit passthrough, season activation, new game with a snapshot and a real reset, the product's issue raise, the world step, the two-phase advance and its routes, the scene process, the choice pipeline, and the play-through that gates content. Milestone: one day plays end to end in real code by Tuesday, December 8.

## Stories

- Story 2.0: Epic 1 Deferred Cleanup (split the product gateway by concern)
- Story 2.1: The content schema, the loader and the fixture
- Story 2.2: Season activation and the generator's kit passthrough
- Story 2.3: New game, run number and reset
- Story 2.4: The product raises an event's issue, and reset removes it
- Story 2.4b: The day's world step
- Story 2.4c: An advance raises the day's issue
- Story 2.4d: The game's routes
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
- Destructive and gating tests run on throwaway `ocr-*` stacks with recorded weather, never on the dev slot. Each test makes and removes its own event rows, issues and analyses with its own uids (`OCR-<run>-D1-<kind>-<n>`), and leaves a game at day 0 with the starting fingerprint. Generated datasets stay inside the container and are never committed.
- A season whose hash has no committed passing play-through fails the gate.

## Technical Decisions

- **Installer**: `Install.Installer.Run` runs these steps, in order: config, service user, BI, kit fetch, kit load, custom objects, late cubes, production, web apps, `StepActivateSeason`, `StepNewGame`.
  - The dashboard step is still to add (Epic 7).
  - Every `Run` starts a new game, so the run goes up by one each time. It prints `Game: new game, run <n>, day 0 (<date>) in <s> s`.
  - `SEASONS` maps every profile to `fixture-3day` until 6.1.
  - `LoadClasses` compiles everything under `src/OcuRush/` except `BI/Late/`. The install's first act compiles only the installer class, so an installer method must not take a parameter typed with another OcuRush class (`EnsureKpis` takes `%RegisteredObject`).
  - `Install.ProductionItems` is the one item list. It holds only `OcuRush Workflow` and the 1 s `Queue Issue Analysis` interval.
- **Gateway** (`OcuRush.Product`): `Gateway` is the base class. It holds:
  - `Rest(method, path, body, .reply, context, .httpStatus)`: documented loopback REST as `ocurushsvc`, with the `Refusal` check, a call-log row and the device output captured. `httpStatus` is 0 when no answer came. An error's text falls back to the reply's `summary` when it has no `Message`;
  - the private credential read `ServiceCredential` (i), which no class overrides.

  Concern classes extend it:
  - `Dataset`: `LoadKit` (c), `KitTableCounts`, and documented REST through `ListRecords(api, .rows, pageSize=1000, context, filter)`, `DeleteRecord(api, uid, context)` and `PatchRecord(api, uid, body, context)`. `ListRecords` errors on a full page and does not page (DW-53). Its optional `filter` (a dynamic object) adds `&key=value` per member: keys letters and digits (not `pageSize`/`pageIndex`), values letters, digits, `-` and `_`; anything else (a date-time, a range) is refused and nothing is sent;
  - `Cubes`: `BuildOwnCubes` (d), `SynchProductCubes` (a), and `LatestCubeBuild(cube, event="build")`. `SynchProductCubes` runs `SynchAllCubes` through `RetryOnLock`; it and `RebuildAllCubes` share `CheckEventRows`, which reads every `synch`/`build` row after the noted ID: no row is an error, a non-lock failure returns at once, and lock failures or an unfinished row are retried (DW-55);
  - `Issues`: `EnsureKpiDefinition(definition, .change)` (REST: GET, then POST on 404 or PUT only when a key differs; `change` is `created`/`updated`/`unchanged`), `RaiseKpiIssues(kpiName, .result, context)` (REST `POST /api/SC/scbi/v1/kpiissues`), and (g) `DeleteGameAnalyses(.count)` and `AnalysisCount()`;
  - `Security` (i): adds `EnsureKpiListingAccess(cube)` and the test probe `KpiRoleState`; `ServiceUser` (i): `SERVICEROLES` holds the three product API roles plus `OcuRushKpiRead`;
  - `DataModel` and `Production` (h);
  - `World` (e): the world writes, `InsertLot(uid, productId, siteLocationId, quantity, expirationDate, storageDate)` (`Inserts SC_Data.ProductInventory`; uid must start `LOTPREFIX` `OCR-`, whole quantity above 0, a duplicate uid fails) and `SetLotQuantity(uid, before, after)` (`Writes SC_Data.ProductInventory: quantity`; re-reads only that row and updates only while it still holds `before`, else an error naming the lot, planned and found quantity).

  Put each new lettered method in the matching class, or in a new class that extends `Gateway`. `Test.ProductMemberMap` lists every member.
- **AD-1 letters**: only `OcuRush.Product.*` calls `SC.*`, `Ens*` or `Security.*`. Product operations go through documented REST. Each in-process exception is one method that names its letter:
  - (a) cube sync and analysis-status stamping;
  - (b) writing analysis content in the scene process;
  - (c) the dataset load;
  - (d) our own cubes;
  - (e) the day's world writes (today `Product.World`'s two). Each is one typed method per `SC_Data` write that re-reads only the row it writes, whose doc comment holds `Writes <SC_Data.Table>: <col>[, <col>]` or `Inserts <SC_Data.Table>` lines. `ResetRegistry.CheckDeclarations` checks them against the registry, and `Test.ResetRegistry` fails on an unregistered table or column, or on an (e) method with no declaration;
  - (f) `WorkflowActionStatus`;
  - (g) reset's in-process deletion of analyses and their options (no documented call), and the analysis count that checks it; workflow tasks and processes join in 2.5. Issues and registry rows are deleted over documented REST, with no letter;
  - (h) production config;
  - (i) security setup and the credential read;
  - (j) unused: the `kpiissues` 500 (DW-41) was fixed within REST, so no in-process KPI raise exists.

  `Test.Boundary` flags SQL on any `SC_<word>.` schema (not only `SC_Data`) outside a lettered method. Test classes get no exemption. Apart from the call log, the gateway writes nothing in Store, and it writes nothing to the device.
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
    8. `EnsureKpis(season)`;
    9. rebuild the product cubes when needed;
    10. `EnsureSnapshot`;
    11. print the `Season:` line.
  - `EnsureKpis` takes each distinct `trigger.kind` of `sceneObjects` in declared order and resolves every kind in `Install.KpiDefinitions` first: a kind with no entry is an error naming it, and nothing is sent. Then for each kind it calls `Security.EnsureKpiListingAccess(cube)` and `Issues.EnsureKpiDefinition`.
  - The product's loader only inserts. Kit counts leave out `OCR-` rows and rows with the active prefix.
- **KPI definitions**: `Install.KpiDefinitions` (extends `ListData`, XData `{"kpis":[{kind, definition}]}`, `ForKind(kind)`) is the one list of issue-raising KPIs, one per event kind. Today it holds `expiry`: `OcuRushExpiry`, type `DeepSee`, `baseObject` `RushEvent`, `issueKpi` true, warning threshold 1, over `OcuRushEventCube` with `%COUNT` and the condition `[Kind].[H1].[Kind].&[expiry]`, and no `analysisService` yet. A new kind adds an entry; its cube's listing grant follows automatically.
- **Service-user privileges**: role `OcuRushKpiRead` has no resources and no granted roles; it holds only SQL `SELECT` on each issue-raising cube's listing table (today `OcuRush_BI_Late_EventCube.Listing`), granted by `EnsureKpiListingAccess`. `OcuRushPlayer` is unchanged (`%DB_SC:R`, no SQL privilege). No role gains credential-store access.
- **Run, game and reset** (2.3, 2.4, as built):
  - `^OcuRush.Run` holds the run number. Only `Engine.Reset.NewGame(.run)` changes it, by one, in its marking step. Inserted rows carry `OCR-<run>-` uids, and events use `OCR-<run>-D<day>-<kind>-<seq>`. A game issue is one whose `impactedObjectId` starts `OCR-` (`Issues.GAMEPREFIX` and `Snapshot.GAMEPREFIX`, pinned equal by a test). Every asynchronous unit carries its run, and stale-run work is refused under the lock (2.6).
  - `Store.Game` is one row (`Season`, `Day`, `Date` ISO, `Status` `resetting`/`ready`), read with `Current()`. `Engine.Clock.Today()` returns its `Date`. `Reset.InProgress()` is 1 while the status is `resetting`. Store holds only `Game` and `CallLog` so far.
  - `Engine.ResetRegistry` (XData `tables`: `table`, `api`, `columns`, optional `units`/`dollars`) lists `SC_Data.ProductInventory` (`quantity`) and the three custom objects `RushEvent`, `RushLedger` (units, amount) and `HumidityReading` (insert only). A story that writes a new table or column adds it here. The registry only grows, and any change alters `Signature()`.
  - `Engine.Snapshot` (`^OcuRush.Snapshot`): `Take(dataset)` keeps each registry row's listed columns by uid and refuses if any `OCR-` row exists. The starting fingerprint holds rows and unit and dollar sums per table, `ledgerCubeFacts`, `issues` and `analyses` (every issue analysis, orphans included), plus the registry signature. `Matches(dataset)` and `Problem(dataset)` check it against the active dataset and registry.
  - `Reset(oldRegistry=0)` and `NewGame` share one worker, in this order:
    1. `Precondition`: the snapshot matches, or `run the installer again` is the refusal.
    2. `Mark` `resetting` under the lock.
    3. `RestoreTables`, outside the lock, over REST with context `{run}`: delete `OCR-` rows and PATCH columns that differ from the snapshot. It stops on a row that is neither a game row nor in the snapshot.
    4. `SyncCubes`: sync the product cubes and rebuild OcuRush's cubes.
    5. `ClearIssues`, after the event cube is rebuilt empty so the product's minute task cannot re-raise a deleted issue: `DeleteGameAnalyses` (options first, then the analysis, for game and orphan analyses), then each game issue deleted over REST with the run context.
    6. `Finish`, under the lock: clear every persistent `OcuRush.Store.*` class except `Game` (call-log rows with no run stay), then set `Game` to day 0 and `ready`.

    An error at any step returns and leaves the game `resetting`; the next `Reset` or `NewGame` recovers it. `Reset` does not check the fingerprint; tests and the play-through do. Reset does not sync the product's `IssueCube`.
- **World step** (2.4b, as built; the rule is a Conventions row of the architecture):
  - Calendar: game day *d* covers every date after day *d−1*'s date (`dayZero` for *d* = 1) through day *d*'s date, from `Season.Active.Copy`. The fixture's day 1 covers Sat Dec 12 to Mon Dec 14; days 2 and 3 one date each.
  - Arrivals: a `Shipped` shipment (any case) lands on the first day whose window holds its `estimatedTimeOfArrival` date (overdue ones on day 1). A day's lines of one part at one location become one lot `OCR-<run>-D<d>-lot-<n>` (n in part, location order), stored on the game date, expiring after the part's shelf life (days from `dayZero` to its latest non-`OCR-` lot expiry; a part with none is an error). A landing below 1 unit makes no lot. Shipment rows are not written.
  - Packing: need per part and location = sum over covered dates and active demand-plan rows of `DailyDemand` × non-alternate BOM quantity, summed as exact fractions and rounded half up once per day; taken from good lots (new lots included) earliest expiry, then lowest uid. Shortfall is reported in the plan, never written. Expired and short-dated lots are never touched; expiry writes nothing. No sales order or shipment is written; late orders are derived (107 late at day 0).
  - `OcuRush.Engine.Lots.Good(lots, item, asOf, minDays=MINDAYS 21, location)` is the one good-lot rule (quantity > 0, expiry date after `asOf` + 21), pure, in packing order. The expiry detector and 3.2's API must use it.
  - `Engine.World.Plan(day, .plan)` runs before the lock: it refuses when this process holds the lock (read from `^$LOCK(..#LOCKNAME,"OWNER")`) or the day is outside 1..day count, and reads `supplyshipments` (filter `status=Shipped`), `demandplans`, `billofmaterials` and `productinventories` through `ListRecords` with context `{run, day}`, one page each. The plan is the step's summary: `run`, `day`, `date`, `covers`, `landed[]`, `packing[{productId, siteLocationId, need, packed, shortfall, takes[{uid, before, after}]}]`. Pure helpers (`Covers`, `Landings`, `ShelfLife`, `Need`, `Draw`, `Build`) are public for tests.
  - `Engine.World.Apply(plan)` runs under the lock, inside the caller's transaction: it refuses without the lock, a non-object plan, or a plan of another run; inserts the lots then sets each take, through `$ClassMethod(..#GATEWAY, ...)` (a test double may swap it), in its own `TSTART`. On error `TROLLBACK 1` undoes its writes at once and leaves the caller's level open. No REST, production or cube call; neither call takes or releases the lock. It writes only `ProductInventory` (already registered), draws no random number, and the same season, kit and day give the same writes.
  - A stale-run refusal is only returned; no `Engine.Log` exists (DW-68, escalated to the owner).
- **Concurrency**: the world lock is `^OcuRush.Lock("world")` with a 10 s timeout, still a literal in `Reset`'s `Mark` and `Finish`; `Engine.World` names it in `LOCKNAME` only to read the lock table (DW-59: share an accessor when a second class takes it). No lock holder waits on REST or the production. `Test.Reset` follows same-class callees to check this.
- **Advance**: `World.Plan` (and Epic 3's weather call) run before the lock. Phase 1 runs under the lock, in one transaction, and refuses while `Reset.InProgress()` (DW-67: reset restores tables outside the lock):
  - `World.Apply` (any error rolls back the whole transaction) and the event rows;
  - each event's scene: the first in declared order whose trigger matches, from one evaluator shared with the play-through;
  - `Store.Scene` rows with `sceneId` = the event uid;
  - the day set to `raising`.

  Phase 2 runs outside the lock and is idempotent: sync, raise through `Issues.RaiseKpiIssues`, analyze, then the day is `open`. Judge a raise by the issues held, never by `newIssue`, because the product's minute task may raise them first. A scene not at `workflow` 10 s after phase 2 becomes `failed` without blocking the day.
- **Scene process**: `OcuRush Scene` (pool ≥ 3) finds its scene by the issue's record uid and fills every slot through the gateway, with its source. It writes the situation, stakes, recommendation and options, then waits on a task to `OcuRush Workflow`. It never chooses content, and it never opens the issue object before reporting the action status.
- **Choice**: two status fields track a decision.
  - `Decision.status` goes `pending`→`applied`/`failed`, and only the scene process sets it.
  - `productStatus` goes `awaiting`→`confirmed`, or `actionError`→`repaired`. Only `OcuRush Choice` and repair set it.

  Requests go `OcuRush Entry` → `OcuRush Choice` (pool ≥ 3), which calls `completeissueworkflow` and reads the issue every 0.5 s for at most 20 s. Until the status is final, reads use the issue cache. The next advance repairs earlier `actionError`s and never waits on `awaiting`.
- **State contract**: the routes are `GET /state`, `POST /game`, `POST /day/advance` and `POST /scenes/<sceneId>/choice` under `/ocurush/api` (`Api.Game`, which today serves only `GET /health`).
  - `/state` returns `{seat, game:{season, day, date, phase}, scenes:[{id, kind, art, mood, text, options, decision:{status, productStatus, outcome}, real}], board, result}`.
  - `real` holds the issue, the raising KPI and its thresholds, each figure with its source, the calls (method, path, ms) and labeled game rules.
  - `docs/api.md` and `tests/contract/state-shape.json` define it. Keys may be added, never renamed or removed alone.
- **Clock**: `Clock.Today()` is the only "today". `Test.Clock` scans every member kind for clock reads. Each read must be listed in its `Allowed` XData with a use (`provenance`, `call timing`, `seat timeout`). A new timing read needs an entry.
- **Tests**: `Test.GameCase` (abstract, extends `ScratchCase`, no `Test` method, DW-61) holds the game setup and teardown; game tests such as `Test.Reset`, `Test.Issues` and `Test.World` extend it. Pure rules are tested with no instance (`Test.WorldRule`, `Test.WorldPlan`). Doubles (`WorldGatewayDouble`, `WorldStepDouble`) swap a class through its parameter. A test that takes the world lock does so itself; `Test.Reset`'s lock scan skips test classes. `Test.ProductMemberMap` counts 55 methods.
- **Measured product behavior**:
  - Insert into `SC_Data` without `recordCreatedTime`/`lastUpdatedTime`, and check `SQLCODE`. Guard percentage KPIs against zero denominators. Never search the data API with ISO date-times or text date ranges. Take close times from our ledger. Retry cube builds that lose their lock, and check each cube's latest build row.
  - The data API returns 100 rows unless you pass `pageSize`, which is capped at 1,000 (`pageIndex` counts from 0). `?uid=` does not prefix-match; `?status=` ignores case. Dates list as `YYYY-MM-DDTHH:MM:SSZ` text (compare the first ten characters); an SQL date written `'YYYY-MM-DD 00:00:00'` lists that way. A demand-plan and BOM `productId` is the basket, the BOM `itemId` and stock rows name the part. The kit's lots are all at `LOC-WARE-001`. A duplicate uid insert gives SQLCODE -119. A listed custom-object Date column reads back as a `$Horolog` number, though POST takes ISO. `PUT` cannot carry `uid`, so use `PATCH`. Warm REST calls take about 10 ms.
  - An issue-raising KPI over one of our cubes needs the service user to hold `SELECT` on that cube's listing table; without it `kpiissues` answers 500 `<INVALID OREF>`.
  - Never use `kpi/listings` for a custom-object KPI (500 even for `%All`). `issueKpi` must be a JSON boolean. `PUT kpi/definitions/<name>` keeps keys it is not sent; a missing definition answers 404.
  - An issue lists `uid` (GUID), `triggerType` `KPI`, `triggerObjectId` (the KPI), `impactedObjectType` and `impactedObjectId` (the row's uid). The minute task raises issues for new rows on its own within a minute. With no `analysisService`, no analysis is made.
  - `DELETE issues/<uid>` leaves the issue's analyses (measured) and, by inference, their options.

## Cross-Story Dependencies

- 2.0 to 2.4b are done. Order: 2.4c → 2.4d, then 2.5 → 2.6 → 2.7.
- **2.4c**: needs 2.4b. Two-phase advance: `World.Plan` before the lock, `World.Apply` under it with a rollback of the whole transaction on its error, refused while `Reset.InProgress()` (DW-67); the trigger evaluator reads `sceneObjects`, `trigger.kind`, `trigger.when` and `maxScenesPerDay`; adds `Store.Scene`; raises through `Issues.RaiseKpiIssues("OcuRushExpiry")` with a first next-good-lot rule built on `Lots.Good`. The game day order and a stale plan are 2.4c's to handle. If it adds a lock taker, settle DW-59.
- **2.4d**: needs 2.4c. Add `POST /game` through `NewGame`, never refused while `InProgress()` (DW-58); other mutating routes answer `409 reset-in-progress`. DW-39: a player request fails with `<PROTECT>` on the store; the privileged routine application option (an `OcuRushEngine` role with `%DB_SC:RW` and the needed SQL grants, no credential access) is ruled when 2.4d is planned. That role now also needs `SELECT` on `SC_Core_Data_Internal.IssueAnalysis` and `SC_Data.Issue`, which reset reads through privilege-checked SQL. DW-43: test `Rest` from a player request and add a method-and-path allowlist to `Refusal`.
- **2.5**:
  - Add `analysisService` `OcuRush Scene` to the expiry KPI definition, and the item through `Production` (DW-44: reconcile class, pool size and enabled flag).
  - Fill slots from `Vocabulary.Slots(kind)`.
  - Reset purges the OcuRush queues, aborts waiting scene processes and deletes their tasks under (g); the fingerprint counts zero tasks and processes.
  - Test that a reset after a scene leaves none of its options; the fingerprint does not count options, so the test counts them.
  - If an analysis can run during a reset, delete issues before analyses in `ClearIssues`.
  - Watch "1 days left" (DW-50).
- **2.6**: add the apply contract to `EffectVerb` and implement `SellLot` and `WriteOffLot` with ledger rows; refuse stale-run work; state the 15 s pending-to-failed rule and re-choice against `409` (DW-10); test a reset 100 ms after a choice with the fingerprint checked 15 s later.
- **2.7**: check `Active.Id()` and `Snapshot.Matches(Active.Dataset())`; compute the season-folder SHA-256 with a new loader method; report the fingerprint and test that two games raise the same issues; DW-52: measure reset after a full play-through against 1 s; DW-53: measure rows per registry table and page `ListRecords` if near 1000 (the stock read grows by about 11 lots a day; shipment and order tables already exceed a page, so a story that writes them pages first); add the play-through to the amd64 workflow (DW-33).
- **Later**:
  - 3.1 adds the supplier KPI entry through `ActivateSeason`, the day-0 on-time test and the KPI in the fingerprint; 3.2 reuses the day-0 lot rule.
  - 4.2's handover and 8.2's start-up call `NewGame`.
  - 5.1's `ReloadSeason` must reset before it takes a new snapshot (DW-54).
  - 6.1 designs `rush-week`.
  - 7.1: if a board or dashboard reads the product's `IssueCube`, reset syncs it after `ClearIssues`.
  - Epic 3's weather call runs before phase 1, outside the lock.
