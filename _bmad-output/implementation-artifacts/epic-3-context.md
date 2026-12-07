# Epic 3 Context: The three problems bite

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->
<!-- Recompiled after Story 3.4 (done; ruling U-61) and the spine's extended "Player-request privileges" and "Content files" rows. Stories 3.0 to 3.4 are done; only 3.4b remains. Focused on 3.4b. -->

## Goal

Late suppliers, expiring stock and damp weather each raise their own scenes on their contest task (task 1 supplier on-time KPI, task 2 next-expiring-lot rule, task 3 weather and humidity KPI), and choices now come back on later days as consequences applied overnight. What remains is the end of the loop: each day ends with a board and the season with a result, whose figures and score the product computes from the ledger and the task-1 KPI. After this epic the engine is complete; the page (Epic 4), Rush Week (Epic 6) and the dashboard (Epic 7) render or reuse it. Milestone: engine complete by Sunday, December 13.

## Stories

- Story 3.0: Epic 2 Deferred Cleanup (done)
- Story 3.0b: Every scene reaches a final state (done)
- Story 3.0c: Stale completions and the repair, hardened and pinned (done)
- Story 3.1: The supplier on-time KPI (task 1) (done)
- Story 3.1b: Trucks from late suppliers slip (done)
- Story 3.1c: A late truck is a supplier scene (done)
- Story 3.2: The next-expiring-lot API (task 2) (done)
- Story 3.2b: The expiry scene names the next good lot (done)
- Story 3.3: Humidity readings from the weather service (task 3) (done)
- Story 3.3c: The live forecast is fetched ahead of the advance (done)
- Story 3.3b: Damp weather is a humidity scene (done)
- Story 3.4: Choices come back on later days (done)
- Story 3.4b: The day's board and the season's result

Spec key: `3-4b-the-day-s-board-and-the-season-s-result`.

## Requirements & Constraints

- **Board and result:** `GET /state`'s `board` (end of day) and `result` (season end) carry figures read through the gateway from KPIs over the `RushLedger` cube and from the task-1 KPI. The score uses the season's rule constants; the page never computes it. The board and Epic 7's dashboard read the same KPIs and must give the same score (7.1 tests it). Every board figure follows the figure rule: a value with its source (KPI name, record or REST path) or labeled a game rule.
- **DW-108 (decide in 3.4b's plan):** the score rule (which ledger accounts, which constants, how they combine) is recorded in the season's rules. Its public text is a veto item. Accounts written today: `stock`, `sales`, `fees`, `purchases`.
- **DW-107:** reset also syncs the issue cube the board reads. No OcuRush class calls the product's issue-cube sync today.
- **Play-through:** the fixture's three days play to `seasonEnd` with a result.
- **Timing test (AD-17):** on the busiest fixture day every scene is answered within 3 s, and each decision is `applied` within 2 s of its click. Gate targets on a warm instance: advance to every scene ready ≤ 2 s, click to outcome ≤ 0.5 s, reset ≤ 1 s (binding owner condition, U-47), activation ≤ 30 s. The gate fails past twice a target; unit tests assert the 2× limit, never the target.
- **Determinism:** the same season, seed and choices give the same days, scenes, ledger lines, board and score. Business logic reads no clock.
- **Owner security conditions:** the service password appears in no file, log, trace, global, engine-log row or REST reply; elevation is gone after the one credential read; every player route has a real-HTTP test as the unprivileged web user; an off-allowlist request is refused with no write; roles after equal roles before; `OcuRushPlayer` is never widened (U-8, U-9, U-22, U-41, U-47).
- **Public text:** original plain US English naming no real company or person; every number comes from a slot (no ASCII digit in narrative text unless `"literal": true`); ruled text changes only through the lead. No test, gate or probe reaches `api.weather.gov`.

## Technical Decisions

### The ledger and its cube

- `SC_Data.RushLedger` has one row per ledger line: `uid`, `run`, `day`, `gameDate`, `sceneId`, `optionId`, `verb`, `account`, `amount` (signed dollars, 2 decimals), `units` (signed integer), `payload` (JSON). Attributes may be added, never changed or removed; no Boolean or DateTime attributes.
- A choice's lines use the uid `<sceneId>-L<n>`. A later effect's lines (3.4) use `<sceneId>-later<seq>-L<n>`. They carry the due day's `day` and `gameDate` and the causing scene and option, and their payload adds `decidedDay`. So a board for day N counts the later lines applied on day N.
- Verbs and accounts: `sell-lot`/`sell-damp-lot` (`stock` −, `sales` +), `write-off-lot`/`donate-lot` (`stock` −), `dry-lot` (`fees`), `expedite-truck`/`cancel-truck` (`fees`), `reorder-elsewhere` (`stock` +, `purchases` −, `fees`). A 0 amount writes no line. The fixture's largest ledger count at a game's end is 9 rows.
- `OcuRushLedgerCube` has the dimensions Account, Verb, Scene, Run, Day and the measures Amount and Units. Our cubes (`OcuRushEventCube`, `OcuRushLedgerCube`, `OcuRushHumidityCube`) are rebuilt only when the game rebuilds them: `Reset.SyncCubes` runs `Product.Cubes.SynchProductCubes` (letter (a)) and then `BuildOwnCubes`. The advance's phase 2 calls it after phase 1. A test that steps days in-process calls `Reset.SyncCubes()` after each day.
- A later effect due after the last day stays `scheduled` in `OcuRush_Store.Consequence` until reset. 3.4b may report it in the result.

### KPIs and the gateway

- `Install.KpiDefinitions` has `kpis` (issue-raising, one per kind: `OcuRushExpiry`, `OcuRushSupplierLate`, `OcuRushHumidity`; `ForKind`) and `business` (no issue; `ForTask`; today only `supplier-on-time` → `OcuRushSupplierOnTime`). The product's master task raises every issue-raising KPI's issues each minute, so **a board KPI belongs in `business`**. KPI and cube names start `OcuRush`.
- Task 1: `OcuRushSupplierOnTime` is read through `Engine.Suppliers.OnTime`/`OnTimeById`, and its path is built by `Product.Issues.KpiValuesPath`. The fingerprint holds its value per supplier; slips land only through the world step, and a canceled truck never moves it.
- Measured product behavior: read values with `GET kpi/values/<name>`, never `kpi/listings`, for a KPI over a custom object. Guard a percentage KPI against a zero denominator (otherwise 500 `<DIVIDE>`). KPI values are whole percents rounded up, so compare counts, not only `value`. An issue KPI over one of our cubes needs `OcuRushKpiRead` to hold `SELECT` on that cube's listing table (`EnsureKpiListingAccess`). Whether a business KPI over `OcuRushLedgerCube` needs the same is unmeasured.
- Only `OcuRush.Product.*` calls `SC.*`, `Ens*` or `Security.*` (AD-1), tests included. A KPI definition, rule constant, written value, grant or public text is a veto item. Every gateway call is logged; a read that is not a scene's (such as the state) carries only the run.
- Score constants are game-rule content. They join `Content.Rules` (which holds `maxScenesPerDay`, `slip`, `humidity`) as a schema and loader change. No class holds a constant.

### State, reset and privileges

- `GET /state` (`Engine.State.Read`) returns `{seat, game:{season, day, date, phase}, scenes, board, result, weather, overnight}`. `board` and `result` are `null` today (`docs/api.md` says "in this version"). The phase is `seasonEnd` from the season's last day on, once every scene is `failed` or `applied` (or the day has none). `overnight` (3.4) is `null` at day 0 and while resetting, else `{day, date, consequences}`. Adding keys is allowed; renaming or removing one changes `docs/api.md` and `tests/contract/state-shape.json` together.
- Reset: `Mark`, `ClearWork`, `RestoreTables`, `SyncCubes`, `ClearIssues`, `ClearWork`, `Finish` (clears the store, consequences included). It clears the store, ledger and score, and it must sync every cube the game, board or dashboard reads (AD-5 step 4). DW-107 adds the issue-cube sync here. Reset ≤ 1 s is a binding owner condition: measure what the extra sync costs. The fingerprint includes the ledger cube's fact count, and zero ledger rows. A change to the registry changes `Signature()`.
- Privileges: `/ocurush/api` runs only as `OcuRushPlayer`. Request-path writes go through `OcuRushEngine` (routine `OcuRush.Engine.Turn`), whose `ENGINEGRANTS` now include `INSERT ON SC_Data.RushLedger` (U-61). `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` keeps an exact list. A new grant updates that list and needs a route test and a recorded mutation.

### Play-through, gate and timing as measured

- `Engine.PlayThrough.Run` plays whole games through `Turn` until every option is covered. The committed report (`content/fixture-3day/playthrough.json`) has 3 games, `later` (`whole-lot-keep`/`write-off-lot` and `damp-air-dry`/`dry-lot`, each applied once), and rows `RushEvent` 5, `RushLedger` 9 and `HumidityReading` 3. A timing-only change to it is restored byte for byte; a real change is kept. 3.4b adds the result at `seasonEnd`.
- Every fixture day has two scenes: day 1 expiry and humidity; days 2 and 3 expiry and supplier. Day 2 also applies due consequences.
- Committed timing maxima (gate limits): `advanceToReady` 2.248 s (4 s), `clickToApplied` 0.582 s (1 s), `reset` 0.742 s (2 s).
- Code review's fresh-stack gate runs: advance 2.501 s, click 0.663 s cold and 0.212 s warm, reset 0.811 s.
- The advance misses its 2 s target because the product starts one analysis per 1 s poll; DW-124 and DW-85 belong to 6.2. Reset on a real host is DW-121. Pools are `max(3, 2 × maxScenesPerDay)` (6 on the fixture), and a choice holds its job about 5.5 s.
- Tests: 548 declared. `ci/gate.sh` runs `shell unit install content`. `ci/content-gate.sh <stack> fixture-3day` reruns the play-through; rerun it in every story that changes `Engine`, `Content`, `Production` or the fixture.
- `ci/unit-test.sh` batches stay under 140 s a class. `LaterScene` (~160 s) runs per method, and `SupplierOnTimeGame` is at 151 s (DW-139). Game classes run alone.
- Stacks: `ci/stack.sh up <story-key> <purpose>`, at most 2 at once. The dev slot `c50-rush-a` (profile `ocurush-slot-a`) is never gate evidence.
- Test bases: `Test.GameCase` (recorded mode, `Reset` before each test, `Unclean` counts the store tables), `Test.ApiCase` (real HTTP), `Test.SupplierSceneCase` (`ChooseDay`, `Play`, `Ledger`). A test that plays day 1 to its end chooses the humidity scene; days 2 and 3, the supplier scene.

### Rules for every stage

- Never print an engine-log row, a capture, a failed assertion's text, product error text or a credential. Assertion messages carry codes, uids and counts; the password is checked only through `Gateway.SecretIn`. Scratch output goes to the scratchpad.
- QA-written tests get no AD-1 exemption and read no clock (`Test.Boundary`, `Test.Clock`). Shipment counts go through `Dataset.ListRecords`, never SQL.
- On any non-2xx answer, capture the server's error record, the production log and the engine log before removing the stack. Test helpers are shared, not copied.

## UX & Interaction Patterns

- The page purely renders `GET /state` and computes or rewords nothing. The flow: overnight summary, the scene, an instant result, the day's board, then the next day. The season ends with the result.
- The board and result are what Epic 4 shows at end of day and at `seasonEnd`. They must reach the page through the state contract with their figures and sources, so the "What is real here" panel can name each KPI.

## Cross-Story Dependencies

- **3.4 → 3.4b:** later-effect ledger lines are dated on their due day and carry `decidedDay`. Consequences still `scheduled` at the season's end exist for the result to report, if the plan chooses to.
- **3.4b → later epics:** Epic 4 renders `board`, `result` and `overnight`. 7.1/7.2's dashboard shows the same score (the test sits in 7.1), the task-1 figure, the humidity KPI and weather provenance. 6.x's Rush Week reuses the score rule and the board. 6.2 owns the timing debts (DW-85, DW-124). 8.2 runs the demo.
