# Epic 3 Context: The three problems bite

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Late suppliers, expiring stock and damp weather each raise their own scenes, and each scene stands on its contest task. Late suppliers use the supplier on-time KPI (task 1), expiring stock uses the next-expiring-lot API (task 2), and humidity uses weather ingestion with a humidity KPI (task 3). Choices come back as consequences on later days, and the season ends with a board and a result whose figures the product computes. Before that, the epic closes what Epic 2 left open: an engine log for every refusal, the owner's security conditions pinned by tests, every scene reaching a final state so that no day blocks for good, and a stale or repeated completion refused before it does harm. After this epic the engine is complete. Every later epic (the page, Rush Week, the dashboard, the demo) renders or reuses it, so the milestone is the engine complete by Sunday, December 13.

## Stories

- Story 3.0: Epic 2 Deferred Cleanup (engine log, boundary-scan gap, owner security conditions, platform facts)
- Story 3.0b: Every scene reaches a final state
- Story 3.0c: Stale completions and the repair, hardened and pinned
- Story 3.1: The supplier on-time KPI (task 1)
- Story 3.1b: Trucks from late suppliers slip
- Story 3.1c: A late truck is a supplier scene
- Story 3.2: The next-expiring-lot API (task 2)
- Story 3.2b: The expiry scene names the next good lot
- Story 3.3: Humidity readings from the weather service (task 3)
- Story 3.3b: Damp weather is a humidity scene
- Story 3.4: Choices come back on later days
- Story 3.4b: The day's board and the season's result

Story keys in `sprint-status.yaml` run `3-0-…` to `3-4b-…`. Spec file names must match their story keys (Epic 2 had two specs named after pre-split titles).

## Requirements & Constraints

- **Task 1 (supplier on-time):**
  - A Business KPI for on-time delivery by supplier over the product's supply shipment cube. It is created through the documented KPI API by the installer or `ActivateSeason`, and it returns each supplier's share with no zero-denominator error.
  - At day 0, each supplier's share read from the KPI equals a reference computed independently from the kit's files. The kit has six suppliers, with shares from about 60% to 97%.
  - The share moves as trucks land across the fixture's days.
  - The reset fingerprint gains the task-1 KPI value per supplier.
  - The day step uses the KPI to decide which in-transit trucks slip: a supplier under the season's threshold slips by the season's rule. There is one rule for late trucks (DW-8): the season design's slips and the KPI-threshold slips are reconciled into one.
  - The supplier detector proposes the late-truck event with the most at stake. The scene quotes the KPI's figures through slots.
  - At least three supplier verbs (for example wait, reorder elsewhere, expedite), each writing ledger rows and changing only product rows declared in the reset registry.
  - Every issue-raising KPI description is 128 characters or fewer, pinned by a test (DW-80). A longer one is accepted, but then the product raises nothing and reports no error.
- **Task 2 (next-expiring lot):**
  - `GET /ocurush/api/lots/next/<itemId>?asOf=<date>&minDays=21` is public: no seat token is needed.
  - It answers `200` with the in-stock lot that expires next and is neither expired nor expiring within `minDays` of `asOf`, or `404` with a plain message when there is none.
  - `asOf` defaults to the current game date, or to day 0's date when no game runs. `minDays` defaults to 21.
  - At day 0 the answer equals a reference computed from the kit's files for every item. Day 0's figures: 122,783 units in 120 lots; 8 expired lots with 5,091 units; 54 lots with 64,569 units expiring within 21 days.
  - Packing, the expiry detector and the API use one engine function. The expiry scene names the next good lot through slots.
  - At least three expiry verbs exist (for example pack first, mark down, donate or write off). Today there are two.
- **Task 3 (humidity):**
  - `OcuRush Weather` is a production item with no polling, added to the installer's item list. The day step calls it synchronously, once per advance, with run, day and mode.
  - Live mode fetches the National Weather Service hourly forecast with Embedded Python, standard library only. The `User-Agent` is a generic application name only, and coordinates are rounded to 4 places.
  - Live mode falls back to the day's recorded sample on any error or after 3 s, and the scene says so. Recorded mode always uses the sample. Every gating test runs in recorded mode.
  - The call runs before phase 1, outside the advance lock, and is run-stamped. Phase 1 detects humidity from readings already written (DW-3).
  - One `HumidityReading` row per run and game day is written whether or not the day is wet: uid `OCR-<run>-D<day>-humidity-1`, which is also the event uid and `sceneId`; the game date; `fetchedAt`, the real fetch time; `source`; `mode`; `peakHumidity`; `peakAt`; and a payload holding the hourly series, the rounded coordinates and any fallback reason.
  - The installer checks that the warehouse's coordinates resolve at the forecast service, and otherwise sets recorded mode.
  - At least two recorded samples (one wet, one dry) are committed under `content/weather/`. Each is a real NWS forecast for the warehouse, listed in `ASSETS.md` (which does not exist yet) with its source, fetch time and US-government public-domain status.
  - At or above the season's threshold, the humidity KPI raises the issue. The scene shows the reading's real time, source and mode. Below the threshold no issue is raised and the day says so plainly.
  - At least two humidity verbs, each writing ledger rows.
- **Consequences, board and result:**
  - An effect verb may schedule a consequence for a later day. That day's advance applies it in phase 1, shows it in the overnight summary, and ledgers it with the decision that caused it.
  - Before 3.4 is built, DW-109 records where scheduled consequences are stored, their vocabulary term and how the reset registry covers them.
  - `GET /state`'s `board` (end of day) and `result` (season end) carry figures read through the gateway from KPIs over the `RushLedger` cube and from the task-1 KPI. The score uses the season's rule constants and is never computed by the page.
  - Before 3.4b is built, DW-108 records the score rule (accounts, constants, how they combine) in the season's rules.
  - Reset syncs the issue cube the board reads (DW-107). Today no OcuRush class calls `SynchIssueCube`.
- **Timing (warm instance):**
  - advance to every scene ready: at most 2 s;
  - click to outcome: at most 0.5 s;
  - reset: at most 1 s;
  - activation: at most 30 s.

  The play-through fails a timing past twice its target. A timing test checks that the busiest fixture day answers every scene within 3 s, and that each decision is `applied` within 2 s of its click. The committed fixture report already shows `clickToApplied` 0.554 s, inside the gate but over target (DW-85, the scene pool).
- **Every scene reaches a final state:**
  - A `raising` scene for which the product holds no issue after the scene time becomes `failed`, and the day can advance.
  - A `ready` scene whose issue has left the product's list, or whose `Apply` errors on every attempt, becomes `failed`.
  - The day gate counts only scenes that are not `failed`.
- **Determinism:** the same season, seed and choices give the same days. Business logic reads no clock (see AD-19 under Technical Decisions). Any variation draws from a generator seeded with the season seed and the day.
- **Owner security conditions (Story 3.0 pins them; existing tests count where they already show it):**
  - The service password appears in no file, log, trace, global or REST reply.
  - The elevated access is gone after the one credential read, and a player request without the privileged routine cannot read the credential (U-8, U-9).
  - Every player route has a real-HTTP test as the unprivileged web user. A request outside the allowlist is refused with no write, and a test shows the role is dropped after the call. `OcuRushPlayer` is never widened to fix a later failure (U-22).
  - A `ci/` script may read product tables read-only, for diagnostics only, and only on a throwaway or CI stack, never the demo host. A check shows `ci/content-gate.sh`'s capture prints no secret and refuses any stack that is not throwaway or CI (U-36).
- **Public and content text:** the season's text is original plain US English and names no real company or person (U-16). Numbers, dates and counts come from slots; narrative text holds no ASCII digit unless marked `"literal": true`. The only external requests are the kit fetch at install and the weather fetch.

## Technical Decisions

### Decisions that govern this epic

- **Every scene is a product issue (AD-2, AD-16):**
  - An event exists only as a `RushEvent` row (`supplier` or `expiry`, with a JSON `payload`) or as the day's `HumidityReading` row.
  - One issue-raising KPI per event kind raises the issue. The engine never creates an issue. A new event kind is an engine story.
  - Detectors propose candidates `{kind, facts}`. The day step chooses each event's scene with the one trigger evaluator (`Engine.Scenes.Choose`: the first scene in declared order whose kind matches and whose conditions all hold). At most `rules.maxScenesPerDay` events are kept, in vocabulary kind order, and like events are grouped into one with a payload list.
  - A scene whose issue has not reached `workflow` 10 s after phase 2 is `failed` and never blocks the day.
- **Season content (AD-4, AD-6):**
  - Every threshold, fee, rate, score constant and slip rule is game-rule content in `season.json`. No class holds a day count, a date, a threshold or a season fact.
  - The generator alone designs what lies after the snapshot (arrivals, slips, the weather sample per day). Day 0 equals the supplied data, and any designed change to a day-0 figure is a listed exception.
  - New verbs, slots, conditions and event kinds are engine stories: one `OcuRush.Engine.Effect.<Verb>` class per verb, and the vocabulary must match the classes.
  - The schema classes refuse unknown fields. Today `Content.Rules` holds only `maxScenesPerDay` and `Content.Design` holds `seed`, `idPrefix` and `forecasts`, so each new rule or design field is a schema change.
- **Where figures come from (AD-8):**
  - Every figure fills a slot that resolves through the gateway to a value with its source (KPI name, record, or REST path), or is labeled as a game rule. Every gateway call is logged with run, day and event uid.
  - A scene's `real` block also carries the KPI value and thresholds, and for humidity the weather mode and fetch time.
  - A value the product computes from the real clock is shown as "computed by the product as of <real date>".
- **The tasks are features the game uses (AD-14):**
  - Task 1 also decides which trucks slip.
  - Task 2's single engine function backs the API, packing and the expiry scenes. The README's `curl` line passes `asOf`.
  - Task 3 writes readings before phase 2. The KPI raises the issue at the season's threshold.
  - The board and result read the same KPIs as Epic 7's dashboard (a later test checks that board and dashboard give the same score).
- **One gateway (AD-1):**
  - Only `OcuRush.Product.*` calls `SC.*`, `Ens*` or `Security.*`. This includes tests: a test class that needs the product calls a lettered gateway method.
  - Product operations use documented loopback REST as `ocurushsvc`. The in-process exceptions are letters (a) to (j), one method each, naming its letter. (e) covers the day's `SC_Data` world writes, each one typed method declaring `Writes <table>: <cols>` or `Inserts <table>`, checked against the reset registry.
  - Story 2.6 refused a new letter (k) for `Ens.Director.CreateBusinessService` and used a polling inbound adapter instead. So 3.3's synchronous call to `OcuRush Weather` needs a path within the existing letters, or it goes to the owner.
- **Replay and reset (AD-5):**
  - Every inserted row has a `uid` starting `OCR-<run>-`. Every asynchronous unit carries its run. Stale-run work is refused under the engine lock and logged (the log arrives in 3.0).
  - The reset registry lists every table and column the engine writes. The fingerprint holds rows plus unit and dollar sums per registry table, the ledger cube's fact count, and zero issues, analyses, tasks, waiting processes and ledger rows. 3.1 adds the task-1 KPI per supplier.
  - Tests:
    - a full game, then a new game, returns the fingerprint exactly;
    - two games in a row raise the same issues;
    - a reset 100 ms after a choice, checked 15 s later, returns the fingerprint.
- **Security (AD-13):**
  - `/ocurush/api` runs only as `OcuRushPlayer`: `%DB_SC:R`, no SQL privilege, no credential access, never `%All`.
  - A player request's engine writes are granted for that call only, through the privileged routine application `OcuRushEngine` (routine `OcuRush.Engine.Turn`). Roles after the call equal roles before.
  - A request path that writes a new table or column adds its clause to `Product.Security.ENGINEGRANTS` and shows it in a route test. Today's grants cover the store schema, `ProductInventory` (`INSERT`, `SELECT (uid, quantity)`, `UPDATE (quantity)`), `INSERT` on `RushEvent`, and reads for reset and stamping. There is **no** grant on `RushLedger` or `HumidityReading`, and none on shipments. Ledger lines are written today only by the scene process, which runs as `_Ensemble` with `%All`.
- **Timing (AD-17)** is described under Requirements & Constraints.
- **One clock (AD-19):** `Engine.Clock.Today()` (the game row's date) is the only "today". A real-clock read is allowed only for provenance (for example `fetchedAt`), call timing or the seat timeout, and each must be listed in `Test.Clock`'s `Allowed` XData. The elapsed counter is `Advance.Now()`. Every KPI, cube filter, detector and query takes the game date or filters on dates the engine stamped.
- **Conventions:**
  - Concurrency:
    - The world lock `^OcuRush.Lock("world")` (10 s) is taken only through `Engine.WorldLock`. No holder calls REST, a cube or the production.
    - The turn lock `^OcuRush.Lock("turn")` (5 s) is taken only through `Engine.TurnLock` by `Turn`, always before the world lock, and may be held across REST.
    - Code that reads a store row and then writes it under the lock `%Reload`s it there.
  - Output: no engine, gateway or Api code writes to the device. Logging goes to `OcuRush.Engine.Log` once 3.0 builds it.
  - API errors are `{"error":{"code","message"}}`.
  - Money is in dollars to 2 decimals and units are integers. Game dates are ISO `YYYY-MM-DD`; real times are ISO UTC with `Z`.
  - Custom-object attributes may be added, never changed or removed. There are no Boolean or DateTime attributes.
  - KPI and cube names start `OcuRush`, and production items start `OcuRush `.
  - Content files: `content/<season>/season.json`, `scenes/<id>.json`, `playthrough.json`; recorded weather under `content/weather/`.

### The code as it stands after Epic 2

- **Gateway (`OcuRush.Product`)**:
  - `Gateway.Rest` sends documented REST with an allowlist (`ROUTES`). An off-list pair is refused with nothing sent, so a new product call adds its pair (a KPI-values read is already listed).
  - Concern classes:
    - `Dataset`: `ListRecords(api, .rows, pageSize=1000, context, filter)` errors on a full page and does not page. Also `GetRecord`, `PatchRecord`, `DeleteRecord`.
    - `Issues`: `EnsureKpiDefinition`, `KpiDefinition`, `KpiValue`, `RaiseKpiIssues`, `StartAnalysis`, `CompleteWorkflow`, plus (g) deletes and counts.
    - `Analysis`: (a) `StampAnalyses`, (b) `WriteScene`, (f) `ReportAction`, (g) `ClearSceneWork`.
    - `Cubes`: (a) `SynchProductCubes`, (d) `BuildOwnCubes`, `LatestCubeBuild`.
    - `World` (e): `InsertLot`, `SetLotQuantity`, `InsertEvent`, `InsertLedger`.
    - `Security`, `ServiceUser`, `DataModel` and `Production`: (h) and (i).
  - `Test.ProductMemberMap` lists the gateway's members, so a new member updates it.
- **Engine turn (`Engine.Turn`)**:
  - `NewGame`, `Advance`, `State` and `Choose` go through `Serve`, which adds the engine role only when the process cannot write `%DB_SC` and takes the turn. A timeout gives `busy`.
  - Every action but `newgame` and `state` is refused `reset-in-progress` while resetting.
  - The installer and tests call the engine directly. A new player route goes through `Turn`.
- **Routes (`Api.Game`, `%CSP.REST`, `UseSession` 0)**:
  - `GET /health`, `POST /game`, `POST /day/advance`, `GET /state` and `POST /scenes/:sceneId/choice`, then a catch-all `GET /(.*)` → 404. A new `GET` route must come before it.
  - `RefusalStatus` maps codes to HTTP: `not-found` 404, `bad-request` and `no-such-option` 400, everything else 409. Any other error becomes 500 `server-error` with no engine text.
  - `docs/api.md` and `tests/contract/state-shape.json` are the contract. Keys may be added; renaming or removing one changes both files together.
- **Advance (`Engine.Advance.Advance`)**, in order:
  1. `Raise` if the day is still `raising`.
  2. `Settle`.
  3. `Repair`.
  4. The refusal check (codes `reset-in-progress`, `no-game`, `season-over`, `day-in-play`, `game-moved-on`).
  5. `World.Plan(day+1)` with no lock.
  6. Detection. Today only `Expiry.Detect(stock, previousDate, date)` pushes a candidate; new detectors add their own.
  7. `Events`, which is pure.
  8. `Commit`, phase 1: under the world lock, one transaction, `World.Apply`, `InsertEvent`, `Store.Scene` rows `raising`, game `raising`.
  9. `Raise`, phase 2, outside the lock: `Reset.SyncCubes`, `RaiseKpiIssues` per kind present, exactly one issue per scene found by `impactedObjectId`, an analysis started when the kind's KPI names an `analysisService`, then `MarkOpen`.

  Known gaps:
  - `Raise` **throws** when the product holds anything but one issue, so the day stays `raising` for good (R1, 3.0b).
  - `Settle`'s 10 s rule covers `raised` scenes only, and nothing moves a `ready` scene to `failed` (R3, 3.0b).
  - A retried advance on a day with no scenes can play a second day (R11, 3.0c).
  - `Repair` trusts the issue cache alone, with no attempt cap. On a closed issue the report blocks 25 s (R6, 3.0c).
  - The weather call (3.3) and consequences (3.4) slot in before phase 1 and inside phase 1 respectively.
- **World step (`Engine.World`)**:
  - `Plan` reads `supplyshipments?status=Shipped` (110 in transit, one page), the demand plans, the bill of materials and the stock. Arrivals land on the first game day on or after their ETA date as `OCR-<run>-D<d>-lot-<n>` lots. Packing takes good lots, earliest expiry first.
  - `Apply` writes only `ProductInventory`. **Shipment rows are not written.** A story that writes them (3.1/3.1b, so that the task-1 KPI moves and trucks slip) amends the World step convention, adds (e) methods, registry entries and grants, and must page: the kit holds 1,777 shipments, and `ListRecords`, `Snapshot.Take`, `Snapshot.Fingerprint` and `Reset.RestoreTables` each read one 1,000-row page and error on a full one (DW-53).
- **Good stock**: `Engine.Lots.Good(lots, item, asOf, minDays=21, location)` is the one pure good-lot rule (quantity above 0, expiry date after `asOf` + `minDays`), in packing order (expiry, then uid). 3.2's API and 3.2b's scene must use it.
- **Scene process (`Production.SceneProcess`, item `OcuRush Scene`)**:
  - `OnRequest` reads the issue through the list (never the single read or the issue object), finds the `Store.Scene` by `impactedObjectId`, and checks only the run (R7: it does not skip settled scenes or check that the issue is the scene's own; fixed in 3.0c).
  - Then `Composer.Compose`, `Store.Scene.KeepView`, `Analysis.WriteScene`, and an async task to `OcuRush Workflow`.
  - `OnResponse` calls `Engine.Choice.Apply`, then `ReportAction`, then `IssueCache.Note(closed)`.
- **Composer (`Engine.Composer`)**:
  - `Figures` resolves exactly `Vocabulary.Slots(kind)`. Only `expiry` has a resolution (`ExpiryFigures`); any other kind is an error, so 3.1c and 3.3b each add one.
  - `Fill` is pure. Field limits: situation and stakes 512, recommendation 128, label 64, outcome 512. Text is never cut short.
- **Choice path**:
  1. `Choice.Accept` records a `Decision` (`pending`/`awaiting`, with a new `ChosenAt`) under the lock, and the route answers 202.
  2. `OcuRush Entry`'s 0.1 s polling adapter claims it and sends a `ChoiceRequest` (`Run`, `Day`, `SceneId`, `IssueId`, `Letter`, but **no `ChosenAt`**: R2, 3.0c).
  3. `OcuRush Choice` calls `CompleteWorkflow`, re-analyzes on a 400 "not in workflow status", then confirms by polling the issue list every 0.5 s for up to 20 s.

  - The scene process's `Choice.Apply` runs `Seen` (a letter mismatch **throws**: R2), then `Facts` (**only kind `expiry`**; any other kind is an error), then the pure `Effects`, then `Carry` under the lock with the authoritative refusals (`resetting`, `stale-run`, `no-decision`, `not-ready`, `expired`).
  - A `pending` decision reads `failed` 15 s after `ChosenAt` (`DecisionStatus`) and may be chosen again.
  - Refusals by `Apply`, `OcuRush Choice`, the confirmation and the scene process are silent today (DW-68, 3.0).
  - `Store.Game.Current` returns "" on an SQL error (fails open: R12, 3.0c).
- **Effect verbs**:
  - Today there are two, `sell-lot` and `write-off-lot`, both expiry-only. They extend `EffectVerb` and implement the pure `Lines(effect, facts, left, .units, .lines)`.
  - Shared helpers: `Units`, `Dollars`, `ClassOf`, `Payload`, `Line`.
  - Ledger format: every taking verb writes a `stock` line (−units, −cost). `sell-lot` adds a `sales` line. A verb that takes 0 units writes nothing.
  - Ledger line uid is `<sceneId>-L<n>`.
- **KPIs and production items**:
  - `Install.KpiDefinitions` is the one list of issue-raising KPIs, one per kind. Today it holds only `expiry` (`OcuRushExpiry` over `OcuRushEventCube`, `%COUNT`, condition `[Kind].[H1].[Kind].&[expiry]`, `analysisService` `OcuRush Scene`).
  - `Installer.EnsureKpis` applies the kinds a season's scenes use, granting the service user `SELECT` on each cube's listing table. Without that grant, `kpiissues` answers 500.
  - Our cubes `OcuRushEventCube`, `OcuRushLedgerCube` (Account, Verb, Scene, Run, Day; Amount, Units) and `OcuRushHumidityCube` (Run, Day, Mode, PeakHumidity, with a MAX measure) are rebuilt only when the game rebuilds them.
  - `Install.ProductionItems` lists `OcuRush Workflow`, `OcuRush Scene`, `OcuRush Entry` and `OcuRush Choice`. The pools of Scene and Choice are `max(3, maxScenesPerDay+1)`. There is no `OcuRush Weather` yet.
  - `Engine.Config` holds only root, profile, version and the cubes-built flag. There is no weather mode yet (AD-18: the profile sets it).
  - `Installer.SEASONS` maps every profile to `fixture-3day`.
- **Reset (`Engine.Reset`)**:
  1. Precondition.
  2. `Mark` `resetting`.
  3. `ClearWork`.
  4. `RestoreTables`.
  5. `SyncCubes`.
  6. `ClearIssues`: analyses and options first, then game issues, including ones with no `impactedObjectId` raised by one of our KPIs. These issues come from the product's `noLongerValid` re-raise, and `KpiNames` reads `KpiDefinitions`, so a new kind's KPI is covered automatically.
  7. `ClearWork` again.
  8. `Finish`.

  The cube sync comes before the issue clearing on purpose (pinned in 3.0c). It does not sync the issue cube (DW-107, 3.4b). The installer's `NewGame` and `EnsureSnapshot` reset outside the turn lock (routed to 5.1).
- **Reset registry and snapshot**:
  - `Engine.ResetRegistry` lists `ProductInventory` (`quantity`, units), `RushEvent`, `RushLedger` (units, amount) and `HumidityReading` (insert only). Any change alters `Signature()`. `ActivateSeason` restores an older-registry snapshot (`Reset(1)`) before retaking it.
  - `Engine.Snapshot.Fingerprint` counts **all** product issues, not only the game's.
- **Content and season**:
  - `Content.Loader` is the only reader of content files. Engine code reads the season only through `Season.Active.Copy` (`dayZero`, `days`, `rules`, `sceneObjects`).
  - Vocabulary today:
    - kinds: `supplier`, `expiry`, `humidity`;
    - conditions: `day-at-least` and `day-at-most` for every kind, plus `units-at-least` and `days-left-at-most` for expiry;
    - slots: `date`, plus `item`, `lot`, `units`, `expiresOn`, `daysLeft` and `value` for expiry; **supplier and humidity have none**;
    - verbs: `sell-lot` and `write-off-lot`.
  - The fixture `fixture-3day`:
    - day 0 is 2026-12-11, and the game days are December 14 to 16;
    - seed 1214, prefix `FX`, `maxScenesPerDay` 3;
    - **only two expiry scenes**: `expiry-whole-lot` and `expiry-short-dated`.

    Supplier and humidity scenes must be added to the fixture, and its play-through rerun and recommitted.
  - `content/rush-week/` and `content/weather/` are empty.
- **Play-through and content gate**:
  - `Engine.PlayThrough.Run(seasonId, .report, contentDir)` plays whole games through `Turn`, picking the least-taken option, until every option of every scene that occurred is covered (at most 10 games).
  - It refuses if the season is not active or the snapshot does not match.
  - It reports unreachable scenes (`Unreachable`, using `Scenes.Choose`), faults, literal fields, AD-17 timings (fail past 2× target), the most rows per registry table, and the fingerprint after every reset.
  - On a pass it writes `content/<season>/playthrough.json` with the season folder's SHA-256 (`Loader.Hash`, which equals `ci/season-hash.sh`).
  - The committed fixture report: pass in 3 games; `advanceToReady` 1.225 s, `clickToApplied` 0.554 s, `reset` 0.522 s; `ProductInventory` 154 rows, `RushEvent` 3, `RushLedger` 3, `HumidityReading` 0.
  - `ci/content-gate.sh <ocr-stack> <season>`:
    - refuses any other target (`.` only on GitHub Actions);
    - requires `POST /game` and the first advance to answer 200, and on failure prints the error log, production log and call log;
    - runs `PlayThrough.Run`, checks that the report hash equals the host hash, and copies the passing report back;
    - is bounded by `OCR_CONTENT_GATE_TIMEOUT` (default 300).
  - `ci/gate.sh content` only compares the committed hash with the season folder. It **does not replay** after an engine change, and `content/weather/` lies outside the season folder's hash.
- **Test bases and doubles**:
  - `Test.ScratchCase` gives scratch folders.
  - `Test.GameCase` (fixture active):
    - before each test: release the locks, clear the double switches, roll back and fail on an open transaction, `Reset`, then `Unclean()` must be "", meaning no foreign lock, game at day 0 `ready`, no store rows or options, and the fingerprint equal to `Starting()`;
    - helpers: `Count`, `InsertDecision`, `AgeDecision`, `InsertCache`, `DeleteDecisions`.
  - `Test.ApiCase` (extends `GameCase`) sends real unauthenticated HTTP: `Request`, `Post`, `Get`, `Choose`, `AdvanceDay`, `ReadUntilScenes`, `ReadUntilApplied`, `AssertFits` against the shape file. `Test.PlayerProbe` shows the roles before and after.
  - Doubles swap a class through a parameter or an override: `AdvanceDouble` (`SCENESECONDS` 0), `WorldStepDouble`, `WorldGatewayDouble`, `LedgerGatewayDouble`, `ResetWorkDouble`, `KpiRestDouble` (canned KPI answers, nothing sent), `GatewayOpenDouble` (test-only routes), and the `PlayThrough*Double` family.
  - Pure rules are tested with no instance (`*Rule` classes).
  - The suite has 373 `Test*` methods in 45 classes. A new `Test*` method updates the declared count.
  - A test never `%New`s a production host. Decision rows a test inserts use run − 1 and are deleted afterwards, because the poll is always running.
- **Throwaway stacks (AD-12)**:
  - `ci/stack.sh up <story-key> <purpose>` / `down <name>` / `names`: projects `ocr-<key>-<purpose>`, at most two at once, on 127.0.0.1, default profile `test`.
  - `ci/unit-test.sh` (`OCR_UNIT_CLASSES` for short names, `OCR_UNIT_STACK` to reuse a stack, `OCR_STORY_KEY`) prints `FAIL <class>.<method>: …` after a red or short run. Run it in batches under 150 s; the long classes (`Choice`, `ChoiceRepaired`, `ChoiceAgain`, `SceneResponse`, `ChoiceConfirmed`) run alone.
  - `ci/gate.sh` runs the suites `shell unit install content`.
  - Other scripts: `ci/install-test.sh` (the README block, verbatim), `ci/health-check.sh`, `ci/bounded.sh` (`run_bounded`), `ci/season-hash.sh`.
  - The dev slot (`c50-rush-a`, profile `ocurush-slot-a`) is for loading, compiling and trying only, never gate evidence. Pass `server` on every IRIS MCP call.

### Measured product behavior to step around

- Guard percentage KPIs against a zero denominator.
- Never search the data API with ISO date-times or text date ranges.
- `SC_Data` Date columns take the logical date in SQL; insert without `recordCreatedTime`/`lastUpdatedTime` and check `SQLCODE` plus the row count.
- Never use `kpi/listings` for a custom-object KPI. `GET kpi/values/<name>` works.
- The product raises one issue per KPI and record, only once; a recurring event needs a new row.
- Judge a raise by the issues held, never by `newIssue`, because the minute task may raise first.
- `GET issues/<uid>` answers 500 while a custom analysis runs; use the list.
- `completeissueworkflow` answers only after 5 s. `WorkflowActionStatus` on a `closed` issue blocks 25 s and fails.
- Production jobs run as `_Ensemble` with `%All`.
- Deleting an event row while the event cube still counts it makes the product close that issue and raise a stray one with no `impactedObjectId`.

### Rules for every stage (Epic 2 lessons)

- **QA-written tests get no AD-1 exemption and read no clock.** Three of Epic 2's four HIGH findings were QA tests that built production hosts in-process, read the clock, or read `Ens.MessageHeader` by SQL. QA runs `Test.Boundary` and `Test.Clock` on its new tests before handing off. Never pass SQL on `Ens*`/`SC_*` tables as a string to a helper such as `GameCase.Count`: the scan misses it until 3.0 closes DW-96.
- **Rerun the content gate** (`ci/content-gate.sh` on a throwaway stack) in every story that changes `src/OcuRush/Engine`, `Content` or `Production`, or the fixture or weather samples. The hash check alone passes a season the engine broke. On any non-2xx answer, capture the server's error record and the production log before removing the stack.
- Split specs carry file names that match their story keys.
- An escalated ledger entry goes to the owner at its second occurrence, not at epic close.
- One wait helper with a named bound per product timing is preferred over new hand-rolled `Hang` loops.
- A spec's run record must reflect its code review's findings. If the review patched a HIGH, the record cannot say "no high".

## UX & Interaction Patterns

- The page is a pure renderer of `GET /state`, `{seat, game:{season, day, date, phase}, scenes, board, result}`. Phases are `dayStart`, `scenes`, `outcome` and `seasonEnd` (plus `queue` and `resetting`). The page computes and rewords nothing.
- 3.4b fills `board` and `result`, which are `null` today. New keys are added to `docs/api.md` and the shape file together.
- The overnight summary shows consequences applied in phase 1.
- A humidity scene shows the reading's real time, source and mode, and says when the recorded sample stood in.
- A dry day says plainly that no issue was raised.
- Supplier scenes quote the on-time KPI.
- Expiry scenes name the next good lot by the same rule the API serves.

## Cross-Story Dependencies

- **3.0 → everything:**
  - `OcuRush.Engine.Log` (DW-68) is where every refusal and unexpected route error goes. Later stories log through it.
  - `Test.Boundary`'s string-SQL check (DW-96).
  - The measured facts of 2.6 and 2.7 move to `docs/handoff/platform-facts.md`, and the lead trims the spine's Product defects row.
- **3.0b and 3.0c before the new kinds:** final scene states and stale-request refusals touch `Advance`, `SceneProcess`, `Choice` and `ChoiceOperation`, which 3.1c, 3.2b and 3.3b extend.
- **3.1 → 3.1b → 3.1c:**
  - The KPI (with the fingerprint entry and the day-0 reference) comes first.
  - Then slips through the world step (shipment writes, registry, grants, paging).
  - Then the supplier detector, KPI entry, composer figures, `Apply` facts, verbs and fixture scenes.
- **3.2 → 3.2b:** the route wraps `Lots.Good`. It needs the engine role for its call, because a gateway read writes a call-log row that `OcuRushPlayer` cannot write, but not necessarily the turn lock or the seat. It goes before the catch-all and is documented in `docs/api.md`. The expiry detector and scene then reuse that function.
- **3.3 → 3.3b:**
  - `OcuRush Weather` (item, recorded samples, config weather mode, installer coordinate check, provenance clock entry, (e) insert of `HumidityReading`) comes first.
  - Then the humidity KPI from the season's threshold and its listing grant, the composer figures, the verbs and the fixture scenes.
- **3.4 → 3.4b:**
  - Consequence storage and its registry coverage (DW-109) and phase-1 ledger writes (a `RushLedger` grant on the request path).
  - Then the score rule in content (DW-108), board and result KPIs over the ledger cube plus task 1, the issue-cube sync in reset (DW-107), the fixture playing to `seasonEnd`, and the timing test.
- **Later epics:** Epic 4 renders this state, and 4.2 adds the seat and `queue` phase through `Turn`. 5.1 reloads seasons, resets under the turn and takes a new snapshot after a reset. 6.x designs `rush-week` (its `maxScenesPerDay` sets the pools). 7.1's dashboard must show the same score as the board. 8.2 runs the demo unattended (and pages reset's issue list).
