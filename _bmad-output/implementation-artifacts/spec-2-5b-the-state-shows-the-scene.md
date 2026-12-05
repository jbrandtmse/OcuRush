---
title: 'Story 2.5b: The state shows the scene (second child of the 2.5 split: GET /state and its written contract)'
type: 'feature'
created: '2026-12-04'
status: 'done'
baseline_revision: '8136403ffda27c4feff291479e8ecb2abc0bf2ef'
baseline_commit: '8136403ffda27c4feff291479e8ecb2abc0bf2ef'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/docs/handoff/platform-facts.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** Story 2.5 puts a composed scene in `Store.Scene.View` and marks it `ready`, but no route shows it. A scene becomes `ready` only when something calls `Advance.Settle`, and today only the next advance does. The page (4.1) and the play-through (2.7) need one read of the game and today's scenes, with the `real` block of AD-8. AD-9 says that read must be written down twice: `docs/api.md` for people and `tests/contract/state-shape.json` for machines. Neither exists, and `tests/contract/` holds only `.gitkeep`.

**Approach:**
- Add `GET /ocurush/api/state` to `Api.Game`. It goes through a new `Turn.State`, which works like the other actions: the engine role for this call only, the turn lock, and `busy` after a 5 s wait.
- Under the turn, the route runs `Advance.Settle()`, which may mark scenes `ready` or `failed`. Then a new engine class, `OcuRush.Engine.State`, builds the reply from the store. Its `real` block comes from the product through the gateway: the issue, the raising KPI's value and thresholds, the figures with their sources, and the call log.
- Write the JSON Schema shape file and a subset checker for tests. Document the route and the shape in `docs/api.md`.
- Show over real HTTP that advance to every scene `ready`, read only through `GET /state`, takes at most 2 s.

## Boundaries & Constraints

**Always:**
- **Route.** `<Route Url="/state" Method="GET" Call="State"/>` goes before the catch-all `GET /(.*)`. `State()` calls `Turn.State(.reply)` and answers through the existing `Answer`: `200` with `reply.state`, `409` for a refusal, and otherwise `500 server-error` with `SERVERTEXT`. It reads no body and sets no cookie.
- **Turn.** `State(Output reply)` returns `Serve("state", .reply)`. The reply gains a `state` key, `""` unless the action is `state`. In `Serve`, `reset-in-progress` now applies only to `advance`. For `state`, `Serve` does not refuse a reset in progress: it calls `Advance.Settle()`, which does nothing unless the day is `open`, and then `Engine.State.Read(.state, .code, .message)`. A `code` becomes `refusal`/`message`, as an advance's does. `Serve` does not run `Advance.Raise`: only an advance (and 2.6's choice) reruns phase 2. As today: `New $ROLES`, `AddRoles` only when the process cannot write `%DB_SC`, `TurnLock.Take` (`busy` and nothing run on timeout), and the lock released on every path.
- **`Engine.State.Read`.** It takes no lock and reads no clock. It reads the store by SQL, never through an object the process may still hold (see the `%Reload` convention), and runs product reads only through gateway methods. Each product read carries the context `{run}` only, so it is logged with no day and no event uid. It writes nothing.
  - No game row: `code` `no-game`, `message` `NOGAMETEXT` "There is no game yet.", state `""`.
  - Otherwise the state is `{seat: null, game: {season, day, date, phase}, scenes, board: null, result: null}`, with `season`, `day` and `date` from the game row.
  - Game `resetting`: phase `resetting`, `scenes` `[]`, and no product call.
  - Otherwise `scenes` holds every `Store.Scene` row of `Reset.Run()` and the game's day, in `SceneId` order.
- **`phase`**, the pure `State.Phase(gameStatus, day, dayCount, sceneStatuses)`. `dayCount` = `Season.Active.Copy(.s)`'s `s.days.Count()`.
  - `resetting` → `resetting`;
  - `ready` (day 0) or `raising` → `dayStart`;
  - `open` with a scene `raising` or `raised` → `dayStart`;
  - `open` with no such scene and at least one `ready` → `scenes`;
  - `open` with every scene `failed`, or no scene → `seasonEnd` when `day >= dayCount`, else `outcome`;
  - any other game status is an error that names it.

  `queue` is never answered yet (4.2).
- **A scene** is `{id, kind, status, message, art, mood, text: {situation, stakes, recommendation}, options: [{id, letter, label}], decision: {status, productStatus, outcome}, real}`.
  - `id` is the `SceneId`. `status` is the row's (`raising`, `raised`, `ready`, `failed`), and `message` the row's `Message`.
  - `art`, `mood`, `text` and `options` come from `View`, and are `null` while `View` is `""`. `options` keeps the view's order, and no option carries its `outcome`.
  - `decision`'s three members are `null`: no choice exists before 2.6.
- **`real`** is `{issue, kpi, figures, calls, dayCalls}`:
  - `issue`: `null` while `IssueId` is `""`. Otherwise one `Dataset.ListRecords("issues", …, {run}, {"uid": IssueId})` gives `{uid, status, kpi}`: `status` is the row's `status` and `kpi` its `triggerObjectId`. When the product holds no such issue, both are `null`.
  - `kpi`: `null` when `issue.kpi` is `null`. Otherwise `{name, value, watchingThreshold, warningThreshold}`: `value` comes from the new `Issues.KpiValue` (`null` when the answer has no entry labeled `kpi`), and the thresholds from the new `Issues.KpiDefinition`. Each KPI is read at most once per request.
  - `figures`: the view's `figures` exactly as stored (`[]` with no view). A figure whose `source` is `{rule, from}` is a labeled game rule (AD-8's "game rules used").
  - `calls`: the call-log rows of the run and day whose `EventUid` is the scene id, in `ID` order, as `{method, path, status, ms}`. These are the scene's own calls: phase 2's find, read and start, the composer's reads and the settling reads.
  - `dayCalls`: the call-log rows of the run and day with no event uid, in `ID` order, in the same form. These are the day's calls that name no scene: the world step's reads, the KPI raise and the scene process's issue lookup.
  - The state route's own reads (context `{run}`) are logged but appear in neither list, so reading the state never grows them.
- **Gateway.** `ROUTES` gains `GET /api/SC/scbi/v1/kpi/values/{name}`. Both methods are documented REST, with no letter, in `Product.Issues`:
  - `KpiDefinition(name, Output definition, context = "", Output httpStatus)` is the GET that `EnsureKpiDefinition` already makes, extracted so that `EnsureKpiDefinition` calls it.
  - `KpiValue(name, Output value, context = "")` gives the `value` of the `values` entry labeled `kpi`, `""` when there is none. A non-2xx answer is an error.
- **Shape file** `tests/contract/state-shape.json`, JSON Schema draft 2020-12, using only these keywords: `$schema`, `$id`, `$comment`, `title`, `description`, `type` (a string or an array), `required`, `properties`, `items` and `enum`. It has no `additionalProperties` (keys may be added) and no `$ref`.
  - It requires every key above, at every level.
  - Enums: `phase` the six of AD-9; `kind` `supplier`, `expiry`, `humidity`; scene `status` the four; `letter` `A`, `B`, `C`; `decision.status` `pending`, `applied`, `failed`; `productStatus` `awaiting`, `confirmed`, `actionError`, `repaired`. Each decision member also allows `null`.
  - Nullable: `seat`, `board`, `result`, `art`, `mood`, `text`, `options`, `real.issue`, `real.kpi`, `issue.status`, `issue.kpi` and `kpi.value`.
  - A figure's `value` is a string or a number. `day`, a call's `status` and the thresholds are numbers (`day` and `status` integers).
- **Checker** `OcuRush.Test.Shape` (test support, pure). `Check(value, schema, Output faults As %DynamicArray)` returns the number of faults. Each fault is one sentence naming the JSON path (`$.scenes[0].real.kpi.value`) and what misfits. An unknown keyword anywhere in the schema is a fault, so the file cannot quietly use a keyword that is not checked.
- **Image.** The Dockerfile copies `tests/contract` to `/opt/ocurush/tests/contract` in a step after the install `RUN`, so a change to the shape file does not rerun the install. `.dockerignore` admits `tests/contract` and nothing else under `tests/`. Tests read the shape file from there.
- Destructive work runs only on throwaway `ocr-2-5b-*` stacks bound to 127.0.0.1. Read-only probing of the dev slot `c50-rush-a` uses profile `ocurush-slot-a` with the namespace named on every call.

**Never:**
- No new role, resource, grant or `ENGINEGRANTS` clause: the state's SQL reads only `OcuRush_Store`, which is already granted. `OcuRushPlayer` is unchanged.
- No stored-data change: no new property, index or table.
- No seat, queue or `423` (4.2). No choice route, `Decision` or issue cache (2.6). No `board` or `result` content (3.4). No page (4.1).
- No phase-2 rerun from `GET /state`, no world-lock take in `Engine.State`, and no clock read outside test timing.
- No option outcome before a choice. No figure computed or reworded in `Engine.State`: figures are passed through.
- No change to `irislib/`, `irissys/`, `_bmad/`, `.claude/`, `CLAUDE.md`, the spine or `epics.md`.

## I/O & Edge-Case Matrix

Measured on `ocr-2-5b-measure` (Design Notes). All rows are read over real HTTP.

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Ready scene | New game; `POST /day/advance`; `GET /state` until ready | 200, fits the shape. `game` `{fixture-3day, 1, 2026-12-14, scenes}`. One scene `OCR-<run>-D1-expiry-1`, `expiry`, `ready`, art `short-dated-shelf`, mood `urgent`, `text` the view's filled texts, options A to C with no `outcome`, `decision` all `null`. `real.issue` `{<IssueId>, workflow, OcuRushExpiry}`; `real.kpi` `{OcuRushExpiry, 1, 0, 1}`; `real.figures` = the view's; `calls` = the scene's call-log rows (with `products/PART010` and the `runissueanalysis` POST); `dayCalls` holds `POST …/kpiissues` and no row of the scene. `seat`, `board`, `result` `null` | — |
| Reads do not grow the lists | The ready scene, read twice more | `calls` and `dayCalls` are unchanged. The call log gained the state's reads with the run, no day and no event uid | — |
| Within 2 s | Warm; timer from just before `POST /day/advance`; `GET /state` every 0.25 s | Every scene `ready` (phase `scenes`) at most 2 s after the timer started (AD-17) | Fails past 2 s |
| Day 0 | New game | `dayStart`, day 0, `2026-12-11`, `scenes` `[]` | — |
| Stopped reset | Game row `resetting` | 200, `resetting`, `scenes` `[]`, and no new call-log row | — |
| Not composed yet | Scene item disabled live; advance | `dayStart`; the scene `raised`, `art`/`mood`/`text`/`options` `null`, `real.issue.status` `open`, `real.figures` `[]` | — |
| Failed scene | The day's one scene set `failed` with `FAILEDTEXT` | `outcome`; the scene `failed` with that message. With the game row put at day 3: `seasonEnd`, `scenes` `[]` | — |
| Issue gone | The ready scene's issue deleted over REST | `real.issue` `{uid, null, null}`, `real.kpi` `null` | — |
| No game | Game extent killed | `409` `{"error":{"code":"no-game","message":"There is no game yet."}}` | — |
| Busy | Another job holds the turn | `409 busy` after about 5 s; game and scenes unchanged | — |
| Roles | Probe app like `/ocurush/api`, `GET /engine/state` | The state is read; roles after = roles before; cannot write `%DB_SC` after | — |

</intent-contract>

## Code Map

- **New** `src/OcuRush/Engine/State.cls` (extends `%RegisteredObject`):
  - `Read(Output state, Output code, Output message) As %Status`;
  - the pure `Phase(...)`;
  - `NOGAMETEXT`;
  - private helpers `Scenes`, `Real` and `Calls(run, day, eventUid)`. `eventUid` `""` means the rows with no event uid; `CallLog.Record` stores `""`, so match `EventUid IS NULL OR EventUid = ''`.

  Scene rows by SQL on `OcuRush_Store.Scene` (`SceneId, Kind, Status, Message, IssueId, View`; filter like `Store/Scene.cls:59` `ForDay`). Game row: `Store.Game.Current()` (`Store/Game.cls:23`). Run: `Reset.Run()`. Day count: `Season.Active.Copy`.
- **Changed** `src/OcuRush/Engine/Turn.cls`: class doc (l.1-12) adds `State` and the reply's `state`; new `State(Output reply)`; `Serve` (l.43-81): reply init (l.45) adds `"state": ""`, the reset guard (l.57) applies to `advance` only, and a `state` branch.
- **Changed** `src/OcuRush/Api/Game.cls`: class doc (l.1-11), `UrlMap` (l.25-33), new `State()` shaped like `AdvanceDay` (l.56-64).
- **Changed** `src/OcuRush/Product/Issues.cls`: `KpiDefinition` extracted from `EnsureKpiDefinition` (GET at l.23, 404 branch at l.31), and new `KpiValue`, both on `BIPATH` (l.8).
- **Changed** `src/OcuRush/Product/Gateway.cls:43` `ROUTES`: `,GET /api/SC/scbi/v1/kpi/values/{name}`.
- **New** `tests/contract/state-shape.json` (replaces nothing; `.gitkeep` stays).
- **Changed** `Dockerfile` (after the `RUN`, l.16-25): `COPY --chown=irisowner:irisowner tests/contract /opt/ocurush/tests/contract`; its header comment. **Changed** `.dockerignore`: `!tests/contract` (and its first comment line).
- **Changed** `docs/api.md`, as planned under Design Notes, "Public text".
- **Tests:**
  - **New** `src/OcuRush/Test/ApiCase.cls` (abstract, extends `GameCase`, no `Test` method). It gets these from `Test/Routes.cls`, unchanged: `PROBEAPP`, `API` (l.18-21), `OnAfterOneTest` (l.30-36), `Request` (l.41-62). `Post` (l.66-71) becomes `Send(verb, path, .body, .ms)`, the one `$ZHorolog` read, with `Post` and a new `Get` calling `Send`.
  - **Changed** `Test/Routes.cls`: it extends `ApiCase`, the moved members are gone, and the class doc is unchanged in substance.
  - **New** `src/OcuRush/Test/State.cls` (extends `ApiCase`): one test per matrix row group (Tasks).
  - **New** `src/OcuRush/Test/Shape.cls`: the checker, plus `Load(path, Output schema)`.
  - **New** `src/OcuRush/Test/StateRule.cls` (extends `%UnitTest.TestCase`, like `Test/ComposerRule.cls`; pure, apart from reading the shape file).
  - **Changed** `Test/PlayerProbe.cls`: route `/engine/state` → `EngineState`. `EngineGame` (l.48-56) and `EngineState` share one private `EngineCall(method)` that takes the roles around `$ClassMethod("OcuRush.Engine.Turn", method, .reply)`. `EngineState` also returns `phase`.
  - **Changed** `Test/Clock.cls` `Allowed` (l.54): `OcuRush.Test.Routes:Post` becomes `OcuRush.Test.ApiCase:Send` (stale entries fail).
  - **Changed** `Test/Gateway.cls:261` `TestRestSendsOnlyTheListedRoutes`: adds `GET /api/SC/scbi/v1/kpi/values/OcuRushExpiry`.
  - **Changed** `Test/ProductMemberMap.cls`: l.33 `Issues|M|` adds `KpiDefinition,KpiValue`; the total (l.81) goes from 65 to 67; the class doc and the assertion text name Story 2.5b.
  - **Changed** `tests/ci/build.test.sh` (l.46-90): the scratch context gets `tests/contract/state-shape.json` and `tests/ci/x.sh`. Check that the first is in the image and the second is not, and update the header comment's allow-list.
- **Reuse:**
  - `Test/Scene.cls:377`: the live disable of the scene item, `Production.DriftSceneItem("", "", 0, 1)`. `ApiCase.OnAfterOneTest` puts it back.
  - `Test/Routes.cls:173-200`: the turn holder (`Test.WorldLock.StartHolder("OcuRush.Engine.TurnLock")`).
  - `Test/Routes.cls:343-358`: killing the game row, then `Reset`.
  - `Test/Reset.cls:393`.
  - `Advance.FAILEDTEXT`.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Product/Issues.cls`, `Product/Gateway.cls` -- `KpiDefinition`, `KpiValue` and the route -- AD-1, AD-8.
- `src/OcuRush/Engine/State.cls` -- the state and its `real` block -- AD-8, AD-9, AD-16, AD-19.
- `src/OcuRush/Engine/Turn.cls`, `src/OcuRush/Api/Game.cls` -- the `state` action and `GET /state` -- AD-9, AD-13, Concurrency.
- `tests/contract/state-shape.json`, `Dockerfile`, `.dockerignore`, `tests/ci/build.test.sh` -- the machine contract in the image -- AD-9.
- `docs/api.md` -- the routes and the state shape -- AD-9, Public text.
- `src/OcuRush/Test/ApiCase.cls`, `Test/Routes.cls`, `Test/Clock.cls`, `Test/PlayerProbe.cls`, `Test/Gateway.cls`, `Test/ProductMemberMap.cls` -- the shared helpers and the shared surfaces.
- `src/OcuRush/Test/Shape.cls`, `Test/StateRule.cls` -- pure tests:
  - `TestThePhaseOfEachGameAndSceneState`: every rule of `Phase`, including an unknown status as an error;
  - `TestTheShapeFileUsesOnlyCheckedKeywordsAndTheArchitecturesEnums`: the file parses and has no keyword fault; top-level `required` is exactly `seat, game, scenes, board, result`; the phase, kind and decision enums are AD-9's and AD-3's values;
  - `TestAStateThatFitsTheShapeHasNoFault`: a literal day-0 state and a literal ready-scene state;
  - `TestEachMisfitIsNamedWithItsPath`: a missing key, a wrong type, a value outside its enum, an array item that misfits, `null` where it is not allowed, and an unknown keyword in a schema; each fault names its path.
- `src/OcuRush/Test/State.cls` -- real HTTP (Rule 3):
  - `TestTheStateOfAReadySceneMatchesTheContract` (matrix rows "Ready scene" and "Reads do not grow the lists");
  - `TestEverySceneIsReadyThroughTheStateWithinTwoSeconds`;
  - `TestTheStateAtDayZeroAndDuringAStoppedReset`;
  - `TestASceneNotYetComposedShowsItsStatusAndNoView`;
  - `TestAFailedSceneMakesTheDayAnOutcomeAndTheLastDayTheSeasonEnd`;
  - `TestAGoneIssueShowsNoStatusAndNoKpi`;
  - `TestTheStateWithNoGameIsRefusedNoGame`;
  - `TestTheStateWaitsItsTurnAndHoldsTheEngineRoleForThatCallOnly`.

  Every reply that should be 200 also passes `Shape.Check` against the file.

**Acceptance Criteria:**
- AC 1 (AD-9, AD-8): Given a ready scene, when `GET /ocurush/api/state` is read, then it answers 200 and fits `tests/contract/state-shape.json`. The reply has the game (season, day, date, phase `scenes`) and the scene (id, kind, status, art, mood, text, options with no outcome, decision, and `real` with the issue and its status, the raising KPI with its value and thresholds read from the product, every figure with its source, the scene's calls and the day's calls). A second read adds no row to either list (`Test.State:TestTheStateOfAReadySceneMatchesTheContract`).
- AC 2 (AD-17, AD-16): Given a warm instance, when a day is advanced and only `GET /state` is read afterwards, every 0.25 s, then every scene of the day is `ready` at most 2 s after the advance started (`TestEverySceneIsReadyThroughTheStateWithinTwoSeconds`).
- AC 3 (phase): Given day 0, a stopped reset, a scene not yet composed, a failed scene, or the last day with no scene waiting, when the state is read, then `phase` is `dayStart`, `resetting`, `dayStart`, `outcome` or `seasonEnd`, and the scene fields are as in the matrix. A resetting state makes no product call (the `Test.State` phase tests and `Test.StateRule:TestThePhaseOfEachGameAndSceneState`).
- AC 4 (edge): Given the scene's issue is gone, when the state is read, then `real.issue` keeps its uid with `null` status and KPI, and `real.kpi` is `null` (`TestAGoneIssueShowsNoStatusAndNoKpi`). Given no game row, then `409 no-game` "There is no game yet." (`TestTheStateWithNoGameIsRefusedNoGame`).
- AC 5 (AD-13, Concurrency): Given another job holds the turn, when the state is read, then `409 busy` comes after about 5 s and nothing changes. Given a request under an application like `/ocurush/api`, when it reads the state through `Turn`, then its roles after equal its roles before, and it cannot write `%DB_SC` afterwards (`TestTheStateWaitsItsTurnAndHoldsTheEngineRoleForThatCallOnly`; `Test.WebApps` unchanged and green).
- AC 6 (contract): Given the shape file, when the pure tests run, then it uses only the checked keywords and carries AD-9's and AD-3's enums, and the checker names each kind of misfit by its path (`Test.StateRule`). `docs/api.md` describes `GET /health`, `POST /game`, `POST /day/advance`, `GET /state`, the state shape, the phases and the errors, and claims only what the routes do (manual check).
- AC 7 (Integration, Rule 1): Given an installed instance, when `GET /ocurush/api/state` is sent after an advance, then `Api.Game` consumes `Turn.State`, which consumes `Advance.Settle`, `Engine.State` and the gateway (`Issues.KpiValue`, `Issues.KpiDefinition`, `Dataset.ListRecords`). The observable effects are the scene `ready` in `Store.Scene` with no other caller, and the reply's `real` values equal to what the product answers (`TestEverySceneIsReadyThroughTheStateWithinTwoSeconds`, `TestTheStateOfAReadySceneMatchesTheContract`).
- AC 8 (static): Given the tree, when `Test.Boundary`, `Test.Reset`, `Test.Clock`, `Test.Gateway`, `Test.ProductMemberMap` and `Test.WebApps` run, then they pass: no new clock read outside `ApiCase:Send`, no lock in `Engine.State`, the new product calls are documented REST on the allowlist, and the engine role is unchanged. Every `tests/ci/*.test.sh` file and `ci/install-test.sh` exit 0, and every unit batch passes.

### Review Findings

Code review 2026-12-04 (full mode, four layers: blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor). Every patch was applied in the review pass and run on the throwaway stack `ocr-2-5b-cr` (removed). No high finding; no AD violation.

- [x] [Review][Patch] (med, Rule 2) The shape file's loader was copied: `Test.State.Schema()` and `Test.StateRule.Schema()` were the same method, and the path was spelled a third time; now one `Test.Shape.LoadState` with `STATEFILE` [src/OcuRush/Test/Shape.cls:19]
- [x] [Review][Patch] (med, Rule 19) Two "the turn is given back" assertions could not fail: `TurnLock.Held()` answers for the calling process, and the turn was taken by the web server's job; now `ApiCase.TurnFree()` reads the lock's owner (also `Test.Routes`, the HTTP-only check of the scene test) [src/OcuRush/Test/ApiCase.cls:65]
- [x] [Review][Patch] (med) No read of a day still `raising`: "no phase-2 rerun from `GET /state`" (AD-2) and `real.issue` `null` without an issue were unpinned; new `TestADayStillRaisingIsDayStartAndTheReadRaisesNothing` [src/OcuRush/Test/State.cls:211]
- [x] [Review][Patch] (med) The shape file's nested `required` lists were unpinned (dropping `calls` from `real.required` left every test green); new `StateRule:TestEveryKeyOfAFullStateIsRequired` [src/OcuRush/Test/StateRule.cls:102]
- [x] [Review][Patch] (low) `docs/api.md` claimed more than the route does: the `reset-in-progress` row covered `GET /state`, and the `resetting` phase said "running", which a read never sees (it waits its turn) [docs/api.md:30]
- [x] [Review][Patch] (low) `docs/api.md`: figures are one per slot of the kind (not "the figures the texts use"); settling reads come only from `raised` scenes; `real.kpi` is `null` also with no issue [docs/api.md:82]
- [x] [Review][Patch] (low) `Turn.Serve`'s reset guard named `advance` only, so a new action (2.6's choice) would run during a stopped reset; now every action but `newgame` and `state` is refused (same behavior today) [src/OcuRush/Engine/Turn.cls:67]
- [x] [Review][Patch] (low) The 10-second test passed with a 6-second timeout (`tPolls >= 5`); now timed from just before the advance [src/OcuRush/Test/State.cls:353]
- [x] [Review][Patch] (low) AC 5's roles check ran only on a day-0 read with no settle and no product call; the second probe now reads day 1 and checks the read asked the product [src/OcuRush/Test/State.cls:295]
- [x] [Review][Patch] (low) `AdvanceDay`'s failure report could itself throw and named no production state; now in a `Try`, with the scene item's live jobs (DW-81) [src/OcuRush/Test/ApiCase.cls:86]
- [x] [Review][Patch] (low) `Engine.State`'s class doc said "writes nothing"; its gateway reads write call log rows [src/OcuRush/Engine/State.cls:11]
- [x] [Review][Patch] (low) `Engine.State`: a fetch error on the game row read as `no-game`, and `Calls` did not check `%SQLCODE` after its loop as `Rows` does [src/OcuRush/Engine/State.cls:32]
- [x] [Review][Patch] (low) The shape file fixed `decision.outcome` as an object, a choice 2.6 has not made; now string, object or `null` [tests/contract/state-shape.json:191]
- [x] [Review][Patch] (low) The route test's two `200` replies were not checked against the shape file (Tasks: every 200 reply is) [src/OcuRush/Test/State.cls:395]
- [x] [Review][Patch] (low) Poll loops raised `<INVALID OREF>` on an error body instead of polling on or asserting [src/OcuRush/Test/State.cls:37]
- [x] [Review][Patch] (low) `Test.StateRule` credited the event kinds to AD-3; they are AD-2's [src/OcuRush/Test/StateRule.cls:63]
- [x] [Review][Patch] (low) No unit run was recorded after QA's files: this review ran `Boundary`, `Clock`, `Gateway`, `ProductMemberMap`, `KpiRead`, `StateRule`, `State`, `Routes` and `WebApps` on the fresh stack, all green (Verification)
- [x] [Review][Ledger] DW-81 closed `wontfix-theoretical`: a fifth fresh first run of `Test.State` (on `ocr-2-5b-cr`) passed; real if `AdvanceDay` fails again, and its report now carries the cause

Rejected:
- `busy`'s words say "Another change" while a state read can hold the turn (blind, auditor): low; a read holds the turn for tens of milliseconds, and new words are public text that needs a ruling. wontfix-accepted, reopen_if a `GET /state` is seen holding the turn past 5 s.
- The Auto Run Result and the triage log are stale after QA (blind, edge, auditor): the fix edits the spec under review; QA's paragraph and these findings supersede them (`KpiValue` branches, the cookie, each KPI read once and the `/state` 405 row are now tested).
- `KpiDefinition` OK with no object gives `<INVALID OREF>` (edge): low; the answer is `500` either way and no detail is sent. wontfix-theoretical, real if the product answers a 2xx definition read with no JSON object.
- `Serve` runs an advance for an unknown action (edge): false; `Serve` is private and its three callers pass `newgame`, `advance` and `state` (the guard's default is patched above).
- A scene settled between `Settle` and `Read` shows `raised` beside an issue at `workflow` (edge): by-design; the scene status is the game's stored one and the issue status the product's live one (Design Notes 8), and the next read agrees.
- Dropping the throw on `KpiValue` in `Engine.State` would show `null` (verification-gap): low; pinning it needs an injection point in product code. wontfix-accepted, reopen_if `Engine.State`'s product reads gain one or a state shows `kpi.value` `null` while the product answers a value.
- `mutation:` lines missing for AC 3's not-composed row, AC 6's docs half and AC 8's allowlist (verification-gap): false; Rule 19 asks one demonstrated mutation per AC, and AC 1 to AC 8 each have one.

## Spec Change Log

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 36 findings — high 0, medium 2, low 34, false 0, maybe-false 0 (plus one observation of this pass's own test run, `maybe-false`, deferred)
- findings:
  - `[medium]` `[patch]` Blind: AC 8's "no lock in `Engine.State`" has no test (verification-gap, pre-verified) — `Test.Boundary:TestTheSceneProcessTakesNoLock` now scans `OcuRush.Engine.State`; mutation line added, red observed on `ocr-2-5b-rv`.
  - `[medium]` `[patch]` verification-gap: the stopped-reset assertions pass without the `resetting` guard (no scene row held) — `TestTheStateAtDayZeroAndDuringAStoppedReset` now advances, marks the game `resetting` by SQL with the scene row held, and asserts `[]` and no new call-log row; mutation `If 1` red.
  - `[low]` `[patch]` Edge: docs said reading the state "does not change" the call lists, but the settle that precedes it can add the scene's own reads while a scene is `raising`/`raised` — `docs/api.md` sentence corrected.
  - `[low]` `[patch]` Blind: the `busy` row says "still changing the game", but a state read can also be what waits — cause column now says "still using the game".
  - `[low]` `[patch]` verification-gap: AC 7 and AC 8 lack `mutation:` lines — added (AC 7 by the AC 1/AC 2 mutations, AC 8 by the lock mutation).
  - `[maybe-false]` `[defer]` Observed on the first run of `Test.State` on a fresh stack: `TestASceneNotYetComposedShowsItsStatusAndNoView` got a non-200 advance once; three later runs and the earlier gates passed — recorded in `deferred:` (unverified, medium if real).
  - `[low]` `[reject]` Blind: the call log grows with every state read — spec-bound (reads are logged with the run only, by design), reset clears the log, and the text claims nothing about its size.
  - `[low]` `[reject]` Blind, Edge, verification-gap: a product failure (issue list, KPI value or definition) or a `Settle` error makes `GET /state` answer `500 server-error` (five rows: Blind 2, Edge 1-3, verification-gap) — the spec orders `500` for other failures and the text claims nothing else; degrading would show data the product did not give. wontfix-accepted, reopen_if the product is seen failing one read in play.
  - `[low]` `[reject]` Blind, Edge: a missing threshold shows `0`, a non-numeric KPI value breaks `%Set` (three rows) — the definition is written by the installer with both thresholds and the product answers numbers; theoretical.
  - `[low]` `[reject]` Blind, verification-gap: `KpiValue` has no test for the no-`kpi`-entry and non-2xx branches — needs a gateway double and a new `Test*` method (about 40 lines): not a two-way door, wontfix-accepted, reopen_if `KpiValue` changes its selection.
  - `[low]` `[reject]` Blind: `Issue` does not compare the returned uid with the one asked for and asks for a page of 1000 — the product's `uid` filter is the documented call and the gone-issue test shows it filters; a guard adds code for a case not shown.
  - `[low]` `[reject]` Blind, Edge: `ORDER BY SceneId` is a text order, wrong from ten scenes of a kind on — the spec orders by `SceneId`, and a day has at most a few scenes in the fixture season.
  - `[low]` `[reject]` Blind: the 2 s test counts poll granularity and may be flaky on a slow runner — AC 2 as written; measured 0.5 s.
  - `[low]` `[reject]` Blind: `source` and `date` are not pinned by the shape file — the spec allows only the listed keywords; the docs describe them.
  - `[low]` `[reject]` Blind: the build test's decoy covers `tests/ci` only — the Code Map names `tests/ci/x.sh`, and `.dockerignore`'s `tests/*` rule is what it exercises.
  - `[low]` `[reject]` Blind: `GET /state` writes through `Settle` — stated in the route's docs row and in Design Notes 1.
  - `[low]` `[reject]` Edge: a stored view that is malformed or has null members, a scene status outside the four, two game rows, a scalar root for `Shape.Check` (five rows) — the engine writes the view, 2.6 extends the scene statuses, the game table holds one row and the checker is test support; theoretical.
  - `[low]` `[reject]` Edge: an assertion failure inside the no-game test leaves no game row — every test of the class starts from a reset game, so the next test recovers.
  - `[low]` `[reject]` Edge: `Engine.State`'s class doc says its product reads appear in neither list — true of its own reads; the docs sentence that overstated it is patched above.
  - `[low]` `[reject]` Edge: the shape file is copied after the install step, so install cannot read it — nothing in the install reads it.
  - `[low]` `[reject]` verification-gap: the 2 s test does not warm the instance; the shape file needs the image's copy; a silent `Return` after a failed holder start; no `/state` row in the 405 list; AC 6's docs half is a manual check (five rows) — each is covered by the matrix wording or a failed assertion earlier in the test, and none is user-reachable.
  - `[low]` `[reject]` Intent: `GET /state` sets no cookie is not asserted, and "each KPI at most once per request" is not exercised by the one-scene fixture (two rows, descriptive) — wontfix-accepted, reopen_if a second scene per day or a cookie is added to the page.

## Design Notes

**Governing ADs:**
- AD-9 (the route list, the state shape, the two contract files, keys only added);
- AD-8 (the `real` block from the gateway, figures with sources, calls with ms);
- AD-13 and Conventions "Player-request privileges" (the engine role for one call, no new grant);
- AD-16 (scene statuses, `failed` at 10 s, the day gate);
- AD-17 (advance to ready ≤ 2 s);
- AD-19 (no clock in the engine);
- AD-2 (phase 2 is rerun only by a mutating call);
- AD-3 (decision enums; the issue cache comes with 2.6);
- AD-1 (documented REST, the allowlist).

Conventions: API JSON, Concurrency (turn before world; state takes only the turn), Public text, Output, Engine state (the `%Reload` rule: read rows by SQL).

**Measured while planning** (throwaway `ocr-2-5b-measure`, 2026-12-04, removed; the dev slot was not used; a scratch gateway subclass added the values route on the stack only):
- `GET /api/SC/scbi/v1/kpi/values/OcuRushExpiry` as the service user gives 200 `{"kpiName":"OcuRushExpiry","values":[{"label":"kpi","value":0}]}` at day 0 and `value` 1 after day 1. It took 36 ms cold and 6 ms warm. Unlike `kpi/listings`, it works for our custom-object KPI.
- `GET …/kpi/definitions/OcuRushExpiry` (4 ms) gives `watchingThreshold` 0 and `warningThreshold` 1.
- The issue list row has `uid`, `triggerType` `KPI`, `triggerObjectId` `OcuRushExpiry`, `impactedObjectId`, `processName`, `severity` 2 and `status` `workflow` once the scene is ready.
- Call log of day 1, run 1:
  - with run and day and no event uid: the four world-step reads, `POST kpiissues`, and the scene process's issue lookup (`issues?uid=`);
  - with the scene's event uid: phase 2's `issues?impactedObjectId=`, `GET issues/<uid>` and `POST runissueanalysis`, the composer's four reads, and the settling reads.
- In-process, as `%All`, polling every 0.25 s with `Settle` plus the issue, KPI-value and KPI-definition reads, the scene was seen `ready` 0.50, 0.76 and 1.39 s after the advance started. Each poll took 20-22 ms, and the advance took 0.20-0.25 s. (Inference: over HTTP under the engine role it stays under 2 s; the timing test measures it.)
- Composed view of day 1: art `short-dated-shelf`, mood `urgent`, options `whole-lot-markdown`/`-donate`/`-keep` (A to C), and seven figures (`date`, `item`, `lot`, `units`, `expiresOn`, `daysLeft`, `value`), three of them game rules.

**Decided in-stage (small, reversible, inside this story):**
1. `GET /state` goes through `Turn`, holding the turn and the engine role, because `Settle` writes (`MarkScene`) and stamps (`Ens.MessageHeader`). A state read that waits more than 5 s answers `busy` like the other routes.
2. `GET /state` does not rerun phase 2 (AD-2: mutating calls do). A day left `raising` by a phase-2 error shows `dayStart` until the next advance.
3. The phase rules in Boundaries. `outcome` covers an open day with nothing left to choose before the last day; 2.6 extends it to a chosen scene, 3.4 fills `board` and `result`, and 4.2 adds `queue`.
4. `text` is an object `{situation, stakes, recommendation}`. Options carry no outcome: AD-9 puts the outcome in `decision`, which is shown after a choice.
5. `decision` is always an object, with `null` members before a choice, so the page reads `decision.status` without a null check. `seat`, `board` and `result` are `null` until their stories.
6. Every scene of the day is listed, with `status` and `message` added (adding keys is allowed). The view fields are `null` until the view is written.
7. `real.calls` is the scene's call-log rows, and `real.dayCalls` the day's rows with no event uid, a superset of AD-8's "the day's raise calls" with no path filter. The state's own reads carry `{run}` only, so polling never grows either list.
8. The issue status and the KPI value are read fresh on each state read. Measured cost: about 15 ms a scene. 2.6 must switch the issue read to the issue cache while a decision's `productStatus` is not final (AD-3).
9. A gone issue shows `null` status and KPI rather than an error: text claims only what the product holds.
10. The shape file is a JSON Schema subset, so 4.1 can check its fixtures with a standard validator. The ObjectScript checker refuses any keyword it does not check.
11. The shape file reaches tests through the image (`/opt/ocurush/tests/contract`), copied after the install step. The other option, a copy made by the test runner, would make the contract test fail on any stack the runner did not prepare.
12. The HTTP helpers move to an abstract `Test.ApiCase` shared by `Test.Routes` and `Test.State`. Extending `Test.Routes` would rerun its tests.
13. No-game is `409 no-game`, the code the advance already uses, with words that fit a read.

**Lead rulings (2026-12-04, unattended, veto window — inbox U-25):** accepted as planned: the `docs/api.md` texts incl. `409 no-game` "There is no game yet.", and the state keys beyond AD-9's list (`status`, `message`, the parts of `text`, `real.kpi`, `real.calls`, `real.dayCalls`). `GET /state` settles through `Turn.State` with no new grant. Story 2.6 gains an acceptance bullet: `GET /state` reads the issue cache while a choice is unconfirmed (AD-3).

**For the lead's ruling (veto window; planned in full, recommended as written):**
- **Public text** (`docs/api.md`, US English, plain words):
  - The routes table gains `GET /state` | "Reads the game and today's scenes. It first settles the day's scenes: a scene whose issue the product has taken into its workflow becomes `ready`, and one whose issue did not get there within 10 seconds becomes `failed`." | `200` the state.
  - "A `GET` to any path other than `/health` and `/state` answers `404`".
  - "Requests that change or read the game are served one at a time; `GET /state` waits its turn and may answer `busy`."
  - The errors table gains a row: `409` `no-game` | `GET /state` when there is no game | "There is no game yet."
  - A new section "The state" lists every key and its meaning, as in Boundaries, and the phases with their rules. It says that `queue` is not answered yet and that `seat`, `board`, `result` and the decision's members are `null` in this version. It names `tests/contract/state-shape.json` as the machine-readable form and gives a trimmed example of fixture day 1.
- **API surface:** the state's added keys (`status`, `message`, the members of `text`, `real.kpi`, `real.calls`, `real.dayCalls`). Once published, keys are only added (AD-9).
- **Not in the veto window, stated for the record:** no new grant, role or resource (the engine role is unchanged); no stored-data change. The new allowlisted product read (`kpi/values`) is documented REST that AD-1 lists ("reading KPI values").

**Integration ACs (Rule 1):** AC 7. Within this story the consumers are `Api.Game` → `Turn.State` → `Engine.State` → the gateway, over real HTTP.

**Consumed-by:**
- 2.6: `decision`'s members (and the scene status `applied` added to the enum); the issue read switches to the issue cache while `productStatus` is not final (AD-3); the choice route goes through `Turn` like `state`.
- 2.7: the play-through reads the state, or the engine directly, to assert `ready` within AD-17's bound.
- 3.4: `board`, `result` and the `outcome` and `seasonEnd` phases with figures.
- 4.1: the page renders only this reply; its fixtures satisfy the shape file, and its contract test checks live replies.
- 4.2: `seat`, the `queue` phase, `423`, and the rule that only the seated player reads the state.

**Consumes:** `Engine.Turn`, `TurnLock`, `Advance.Settle`, `Reset.Run`/`InProgress`, `Season.Active.Copy`, `Store.Game`, `Store.Scene` (`View`, `Status`, `Message`, `IssueId`), `Store.CallLog`, `Product.Dataset.ListRecords`, `Product.Issues`, `Test.GameCase`, `Test.WorldLock` holders, `Test.PlayerProbe`, `Product.Production.DriftSceneItem`.

**Extend, don't copy (Rule 2):**
- `KpiDefinition` is extracted from `EnsureKpiDefinition`, not written again.
- `Turn.State` is one more `Serve` action.
- `Api.Game.State` uses `Answer`.
- `ApiCase` takes `Test.Routes`' helpers instead of a second copy.
- `PlayerProbe`'s two engine routes share `EngineCall`.
- `Engine.State` calls `Settle` and never repeats its rules.
- `Shape` is new: IRIS has no JSON Schema checker (`irislib/%JSON` holds none).

**Ledger (Rule 17):** inbox empty. DW-68 (logging) is not touched; the state's refusals are returned, not logged.

**Size.** About 2.4d's size: one new engine class, two small product methods, a route and a turn action, one contract file and its checker, docs, two new test classes (12 tests) and six changed test or CI files.

## Verification

All commands run from `/Users/jbrandt/git/contests/contest-50/OcuRush`, each in the foreground with `timeout: 600000`, one test class or batch per call, and each finishing under 150 s. At most two `ocr-*` projects exist at once. State-changing work runs only on `ocr-2-5b-*` stacks, never on the dev slot.

**Commands:**
- (once per source change, before `up`) `OCURUSH_WEB_PORT= OCURUSH_PROFILE=test docker compose -f docker-compose.yml -p ocr-2-5b-<purpose> build`. A source change reruns the install layer, so the build gets a call of its own. Then (loop) `bash ci/stack.sh up 2-5b <purpose>`. Expected: `project=ocr-2-5b-<purpose>`.
- (loop) On `ocr-2-5b-dev`, after a class change: `docker compose -f docker-compose.yml -p ocr-2-5b-dev cp <file> iris:/opt/ocurush/<same path>` and `$SYSTEM.OBJ.Load(<path>,"ck")`. After a shape-file change, the same `cp` into `/opt/ocurush/tests/contract/`.
- (loop) One class per call, `StateRule`, `State`, `Routes`, `Gateway`, `ProductMemberMap`, `Clock`, `Boundary`, `Reset`, `Issues` and `WebApps`, each under `OcuRush.Test.`: `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:OcuRush.Test.<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-2-5b-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'`. Expected: each method `passed`.
- (once) `bash ci/stack.sh down ocr-2-5b-dev`. Then the shell suite one file per call, `bash tests/ci/<name>.test.sh` for each of `build`, `gate`, `repo`, `stack`, `unit-test` and `workflow` (the files `ci/gate.sh shell` runs), and then `OCR_STORY_KEY=2-5b bash ci/install-test.sh` in its own call, since it builds from the changed Dockerfile. Expected: no `FAIL` line, and every script exits 0.
- (once) The unit gate on a fresh stack `ocr-2-5b-f1` (built and started as above). One call per batch: `OCR_UNIT_STACK=ocr-2-5b-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh`, with:
  - B1 `Advance AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild`;
  - B2 `CustomCubes CustomObjects Gateway`;
  - B3a `Generator Installer Issues Kit ProductMemberMap Production Reset ResetRegistry SeasonActivation ServiceUser`;
  - B3b `Routes`;
  - B4 `Scene WebApps World WorldLock WorldPlan WorldRule`;
  - B5 `State StateRule`.

  Then `bash ci/stack.sh down ocr-2-5b-f1`. Expected: every batch passes, and the declared counts sum to 279 plus the new `Test*` methods (12).
- (once) Hermeticity: on a second fresh stack `ocr-2-5b-f2`, run `Test.State` and `Test.Routes` in reverse method order. Use a scratch copy with the methods reordered, loaded from the scratchpad, and load the repo file again afterwards. Expected: all pass.
- (once) Planned mutations (Rule 19). Load each from a scratchpad copy, observe red, load the repo file again, and confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation:`:
  - AC 1: `Engine.State` leaves `decision` out of the scene → `TestTheStateOfAReadySceneMatchesTheContract` red (shape fault);
  - AC 1: `Calls` drops the event-uid filter → the same test red (calls ≠ the scene's rows);
  - AC 1: `KpiValue` returns "" → the same test red (`kpi.value` 1);
  - AC 1: the state's reads carry `{run, day, eventUid}` → the same test red (the second read grows `calls`);
  - AC 2: the `Settle` call removed from the `state` branch → `TestEverySceneIsReadyThroughTheStateWithinTwoSeconds` red;
  - AC 3: `Phase` gives `dayStart` for an open day with every scene failed → `Test.StateRule:TestThePhaseOfEachGameAndSceneState` and `TestAFailedSceneMakesTheDayAnOutcomeAndTheLastDayTheSeasonEnd` red;
  - AC 3: `Read` ignores `resetting` → `TestTheStateAtDayZeroAndDuringAStoppedReset` red;
  - AC 4: a gone issue throws → `TestAGoneIssueShowsNoStatusAndNoKpi` red;
  - AC 4: no-game answered 200 → `TestTheStateWithNoGameIsRefusedNoGame` red;
  - AC 5: `Turn.State` reads before `TurnLock.Take` → `TestTheStateWaitsItsTurnAndHoldsTheEngineRoleForThatCallOnly` red; `New $ROLES` removed from `Serve` → the same test red on the roles;
  - AC 6: `Shape.Check` ignores `enum` → `TestEachMisfitIsNamedWithItsPath` red; the `Dockerfile` `COPY` removed (fresh build) → `TestTheShapeFileUsesOnlyCheckedKeywordsAndTheArchitecturesEnums` red;
  - AC 8: a `$ZHorolog` read in `Engine.State` → `Test.Clock` red.

Observed (throwaway `ocr-2-5b-dev`; each mutation loaded from a scratchpad copy, then the repo file loaded again; `git status --short` and `git diff --stat` unchanged afterwards):
- mutation: AC 1, `Engine.State` leaves `decision` out of the scene → `Test.State:TestTheStateOfAReadySceneMatchesTheContract` red (and the other `Read`-checking tests, by the shape fault).
- mutation: AC 1, `Calls` drops the event-uid filter (`EventUid = ?` becomes `(EventUid = ? OR 1 = 1)`) → `TestTheStateOfAReadySceneMatchesTheContract` red, the only red.
- mutation: AC 1, `Issues.KpiValue` sets `value` to "" → `TestTheStateOfAReadySceneMatchesTheContract` red, the only red.
- mutation: AC 1, the state's reads carry `{run, day, eventUid}` → `TestTheStateOfAReadySceneMatchesTheContract` red, the only red.
- mutation: AC 2, the `Settle` call removed from the `state` branch of `Turn.Serve` → `TestEverySceneIsReadyThroughTheStateWithinTwoSeconds` red (also `TestTheStateOfAReadySceneMatchesTheContract` and `TestAGoneIssueShowsNoStatusAndNoKpi`).
- mutation: AC 3, `Phase` answers `dayStart` for an open day with every scene failed → `Test.StateRule:TestThePhaseOfEachGameAndSceneState` and `Test.State:TestAFailedSceneMakesTheDayAnOutcomeAndTheLastDayTheSeasonEnd` red.
- mutation: AC 3, `Read` ignores `resetting` (`If tStatus '= "resetting"` becomes `If 1`) while the day's scene row is held → `TestTheStateAtDayZeroAndDuringAStoppedReset` red (scenes not `[]`, call log row written), the only red.
- mutation: AC 4, `Issue` throws when the product lists no issue → `TestAGoneIssueShowsNoStatusAndNoKpi` red, the only red.
- mutation: AC 4, no game row answered 200 with a state → `TestTheStateWithNoGameIsRefusedNoGame` red, the only red.
- mutation: AC 5, the turn lock skipped for `state` → `TestTheStateWaitsItsTurnAndHoldsTheEngineRoleForThatCallOnly` red; `New $ROLES` removed from `Serve` → the same test red, the only red.
- mutation: AC 6, `Shape.Check` skips `enum` → `Test.StateRule:TestEachMisfitIsNamedWithItsPath` red; the `Dockerfile` `COPY` of `tests/contract` removed (scratch repo copy, fresh image `ocr-2-5b-mut`) → `Test.StateRule:TestTheShapeFileUsesOnlyCheckedKeywordsAndTheArchitecturesEnums` red (with the other two tests that read the file).
- mutation: AC 8, `Set tNow = $ZHorolog` in `Engine.State.Calls` → `Test.Clock:TestNoClassReadsTheClockOutsideTheAllowedUses` red, the only red.
- mutation: AC 8, `Lock +^OcuRush.Lock("state")` in `Engine.State.Read` → `Test.Boundary:TestTheSceneProcessTakesNoLock` red, the only red.
- mutation: AC 7, the same mutations as AC 1 (`KpiValue` returns "") and AC 2 (`Settle` removed from the `state` branch): the consumer chain is pinned by `TestTheStateOfAReadySceneMatchesTheContract` and `TestEverySceneIsReadyThroughTheStateWithinTwoSeconds`, both red.

Hermeticity (`ocr-2-5b-f2`): `Test.State` (8) and `Test.Routes` (13), each test renamed in a scratchpad copy so the run order is the reverse, all passed; the repo files were copied back. Unit gate on `ocr-2-5b-f1`: B1 76, B2 30, B3a 110, B3b 13, B4 50, B5 12, total 291 = 279 + 12, all passed.

QA stage (2026-12-04; throwaway stacks `ocr-2-5b-f1` to `f4`, all removed; the dev slot was not used). Test files added `(QA)`: `src/OcuRush/Test/KpiRead.cls` (4 tests), `src/OcuRush/Test/KpiRestDouble.cls` (double, no tests); changed `(QA)`: `src/OcuRush/Test/State.cls` (+3 tests, 11 in all; its four advances go through the new `ApiCase.AdvanceDay`), `src/OcuRush/Test/ApiCase.cls` (`AdvanceDay`, `LastCalls`, `GameIssues`). The declared count is 291 + 7 = 298.
- DW-81 (the flake on a fresh stack's first `Test.State` run): not reproduced. First runs on fresh stacks `f1`, `f2`, `f3` (8 of 8 passed each) and on `f4` built from the QA files (11 of 11); 15 more runs of the 8-test class on `f3` (4 of them with 8 CPU burners running in the container); a loop of 50 advance, reset, issue-check cycles in a session across two minute boundaries of the product's task showed no failed advance, no failed reset and no stray issue, at once or 1.5 s later. No cause was found, so no product or teardown change was made. A recurrence now reports itself: `AdvanceDay` puts the answer, the game, the last six call log rows and the product's game issues into the failed assertion's text.
- mutation: AC 1, `KpiValue` takes the first entry of `values` whatever its label (`If $IsObject(tEntry) {`) → `Test.KpiRead:TestTheValueIsTheEntryLabeledKpi` and `TestAnAnswerWithNoKpiEntryGivesAnEmptyValue` red.
- mutation: AC 1, `KpiValue` ignores a non-2xx answer (the `If $$$ISERR(tSC) Return tSC` line removed) → `Test.KpiRead:TestAnAnswerThatIsNotSuccessIsAnError` red.
- mutation: AC 1, `KpiDefinition` drops the context it was given → `Test.KpiRead:TestTheDefinitionComesBackWithItsHttpStatus` red.
- mutation: AC 1 ("each KPI read at most once per request"), `Engine.State.Kpi` rereads the KPI for every scene (`If 1 {`) → `Test.State:TestEachSceneOfTheDayIsListedInIdOrderAndEachKpiIsReadOnce` red (3|3|3 reads).
- mutation: AC 1 (scenes in the order of their ids), `Engine.State.Rows` orders by `ID` → the same test red.
- mutation: AC 2 / docs row "10 seconds become failed", the `Settle` call replaced by `$$$OK` in the `state` branch of `Turn.Serve` → `Test.State:TestASceneTheProductNeverTakesUpFailsThroughTheStateAfterTenSeconds` red (scene stays raised; also the AC 2 test and four others).
- mutation: AC 6 (docs: no session, no cookie), `Api.Game` `UseSession = 1` → `Test.State:TestTheStateRouteTakesOnlyGetAndSetsNoCookie` red.
- mutation: AC 6 (docs: 405 for other methods), a `POST /state` route added to `Api.Game`'s `UrlMap` → the same test red.
- Each mutation was loaded from a scratchpad copy and the repo file loaded again; the repo files were never edited, and `git rev-parse HEAD` is unchanged. `Test.State` also passes with its methods renamed to run in reverse order, and `docs/api.md`'s example fits `tests/contract/state-shape.json` (`Shape.Check`: 0 faults).
- Not pinned (residual): `Engine.State.Kpi` shows `null` for a KPI value of "" (the product gives an entry on every real read, so it cannot be reached over HTTP; the product-side half is pinned by `Test.KpiRead`).

Code review (2026-12-04, throwaway `ocr-2-5b-cr`, removed; each mutation loaded from a scratchpad copy, the repo file loaded again, the working tree untouched by it). Before the patches, on the fresh stack: `Test.State` 11 of 11 on its first run (DW-81 not reproduced), `KpiRead`, `StateRule`, `Clock`, `Boundary`, `ProductMemberMap` 26, `Gateway` 15, `Routes` and `WebApps` 28. After them: `State` 12, `StateRule` 5, `KpiRead` 4, `Routes`, `Clock`, `Boundary`, `ProductMemberMap`, `WebApps` 46, all passed; `tests/ci/repo.test.sh` 46 passed. The declared count is 298 + 2 = 300.
- mutation: AC 3 (no phase-2 rerun from `GET /state`, AD-2), the `state` branch of `Turn.Serve` calls `Advance.Raise()` before `Settle` → `Test.State:TestADayStillRaisingIsDayStartAndTheReadRaisesNothing` red (phase, scene, call log, game status).
- mutation: AC 1 (`real.issue` `null` with no issue), `Engine.State.Issue` answers `{uid: "", status: null, kpi: null}` for no issue → the same test red; the shape check alone stays green.
- mutation: AC 1 (the shape file requires every key at every level), `calls` taken out of `real.required` in the image's shape file → `Test.StateRule:TestEveryKeyOfAFullStateIsRequired` red, the only red.
- mutation: docs row "within 10 seconds becomes failed", `Advance.SCENESECONDS` 10 → 6 → `Test.State:TestASceneTheProductNeverTakesUpFailsThroughTheStateAfterTenSeconds` red (failed at 6.5 s); before this review the same mutation left it green.
- mutation: AC 5, `New $ROLES` removed from `Serve` → `TestTheStateWaitsItsTurnAndHoldsTheEngineRoleForThatCallOnly` red on both probes (the second now reads day 1, with product calls).
- `ApiCase.TurnFree`: with another process holding the turn, `TurnLock.Held()` answered 0 and `TurnFree()` 0; once it let go, `TurnFree()` 1. The replaced `Held()` checks could not fail after HTTP-only calls.

**Shared surfaces:**
- `Api.Game`'s routes and the 404/405 lists (`Test.Routes:TestOtherMethodsAndPathsAreRefusedPlainly`, `ci/install-test.sh`);
- `Turn`'s reply keys and its reset guard (`Test.Routes`, `Test.PlayerProbe`);
- the gateway's `ROUTES` (`Test.Gateway:TestRestSendsOnlyTheListedRoutes`);
- the `ProductMemberMap` totals;
- `Test.Clock`'s `Allowed`;
- `Test.Routes`' helpers (moved to `ApiCase`);
- the call log (`Test.Scene` and `Test.Routes` count rows by path, run and day; the state's reads carry no day);
- the build context (`tests/ci/build.test.sh`, `.dockerignore`);
- `docs/api.md`;
- the declared `Test*` count.

The implement stage searches `src/OcuRush/Test`, `ci/` and `tests/` for each and updates every assertion of the old shape. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- `docs/api.md`: every route that `Api.Game`'s `UrlMap` serves is listed, every key of a live state reply is described, and no sentence claims behavior the routes lack (no seat, queue, choice, board or result content).
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-5b-*`.
- On a fresh stack, `Security.RoleResources("OcuRushPlayer")` = `%DB_SC:R`, and the engine role's privileges are unchanged (`Test.WebApps` green).

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** `GET /ocurush/api/state` answers the game and the day's scenes through `Turn.State` (the turn lock and the engine role for that call only, `Advance.Settle`, then `Engine.State.Read`), with the `real` block read from the product through two new documented-REST gateway methods (`Issues.KpiValue`, `Issues.KpiDefinition`, the latter extracted from `EnsureKpiDefinition`). No new grant, role, resource or stored-data change. The contract is written twice: `docs/api.md` and `tests/contract/state-shape.json` (copied into the image after the install step), checked by the new `Test.Shape`.

**Files changed.**
- `src/OcuRush/Engine/State.cls` (new): the state, `Phase`, `NOGAMETEXT`.
- `src/OcuRush/Engine/Turn.cls`, `src/OcuRush/Api/Game.cls`: the `state` action and the `/state` route.
- `src/OcuRush/Product/Issues.cls`, `Product/Gateway.cls`: `KpiDefinition`, `KpiValue`, the `kpi/values/{name}` route.
- `tests/contract/state-shape.json`, `Dockerfile`, `.dockerignore`, `tests/ci/build.test.sh`: the machine contract in the image.
- `docs/api.md`: the route, the `no-game` row and "The state".
- `src/OcuRush/Test/ApiCase.cls` (new), `Routes.cls`, `Clock.cls`, `PlayerProbe.cls`, `Gateway.cls`, `ProductMemberMap.cls`, `Boundary.cls`: shared HTTP helpers and shared surfaces.
- `src/OcuRush/Test/Shape.cls`, `StateRule.cls`, `State.cls` (new): the checker, 4 pure tests, 8 real-HTTP tests.

**Review.** 36 findings from the four layers: 2 medium patched (lock scan of `Engine.State` in `Test.Boundary`; the stopped-reset test now holds a scene row), 3 low patched (docs sentence on the call lists, the `busy` cause wording, `mutation:` lines for AC 7 and AC 8), 31 low rejected with their reasons in the Review Triage Log. Deferred: one unreproduced advance failure on the first `Test.State` run of a fresh stack (medium, unverified).

**Follow-up review recommended: true.** Two medium findings were patched on a first pass. Unverified risk: the reworked `TestTheStateAtDayZeroAndDuringAStoppedReset` and the lock scan were run on one throwaway stack only, and the one-off advance failure is unexplained.

**Verification performed.** Implement stage: unit gate B1 to B5 on a fresh stack (291 tests, 279 + 12), reverse-order run of `Test.State` and `Test.Routes`, the six `tests/ci/*.test.sh` files and `ci/install-test.sh` exit 0, every planned mutation red. Review pass, on `ocr-2-5b-rv` (removed): `Test.State` (8) green on three of four runs, the first run showing the deferred one-off failure; `Test.Boundary` (13) green; the two new mutations red and reverted; `tests/ci/repo.test.sh` 46 passed. No `ocr-2-5b-*` container, volume, network or image remains. The dev slot `c50-rush-a` was used by the implement stage only to load and compile.

**Residual risks.** A product failure while building the state answers `500 server-error` (accepted: the spec orders it, and the text claims nothing else). `KpiValue`'s no-entry and non-2xx branches have no test. Each state read adds a few call-log rows with the run only.
