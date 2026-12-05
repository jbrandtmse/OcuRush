---
title: "Story 2.4d: The game's routes"
type: 'feature'
created: '2026-12-04'
status: 'done'
baseline_revision: '763806fc884aa7087f6e460c55e91d71b29a58cf'
baseline_commit: '763806fc884aa7087f6e460c55e91d71b29a58cf'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** The engine can start a new game (2.3) and advance a day (2.4c), but no route reaches them. A request to `/ocurush/api` runs as `OcuRushPlayer` (`%DB_SC:R`), so it cannot write the run, the game row, the store or the call log: measured, `NewGame` fails with `<PROTECT>` (DW-39). Nothing serializes advance, new game and reset, so a second request can overlap phase 2 (DW-69). `Gateway.Refusal` accepts any `/api/SC/` path (DW-43). The full unit suite failed once on a fresh stack and its failure text was lost (DW-74).

**Approach:** Add `POST /ocurush/api/game` and `POST /ocurush/api/day/advance` to `Api.Game`. Both call a new engine entry, `OcuRush.Engine.Turn`. For that one call, `Turn` adds the role `OcuRushEngine` through a new privileged routine application, built the way the credential read's is (DW-39 option P1, measured). It also takes a new turn lock, so these requests run one at a time (DW-69). The gateway sends only the method and path pairs on an allowlist (DW-43). Game tests start from a reset whose clean state they check and describe. `ci/unit-test.sh` prints the text of each failure and can run batches of classes on one stack (DW-74).

## Boundaries & Constraints

**Always:**
- **Routes** (`Api.Game`, unauthenticated, no session; AD-9, Conventions "API JSON"). No body is read.
  - `POST /game` → `Turn.NewGame(.reply)` → `200` `{"run": <n>, "game": {"season", "day": 0, "date": "<dayZero>"}}`. It runs also while `Reset.InProgress()`, because a new game is the only recovery from a stopped reset (DW-58).
  - `POST /day/advance` → `Turn.Advance(.reply)` → `200` `{"run", "game": {"season", "day", "date"}, "events": [{"id", "kind"}]}`.
  - A `reply.refusal` code gives `409` with `{"error": {"code": <refusal>, "message": <reply.message>}}`. The codes are `reset-in-progress`, `no-game`, `season-over`, `day-in-play`, `game-moved-on` (the engine's ruled texts, U-21) and `busy`.
  - Any other error gives `500` with the code `server-error` and the existing text "The server could not answer." No engine or product text reaches the reply.
- **`OcuRush.Engine.Turn`** is the only class in the new application's `Routines`. It has public `NewGame(Output reply)` and `Advance(Output reply)`, which share one private `Serve(action, Output reply)`. `Serve` does, in order:
  1. `New $ROLES`. It adds `OcuRushEngine` through `$SYSTEM.Security.AddRoles` only when the process cannot write `%DB_SC`. The added role ends when `Serve` returns, on every path.
  2. `TurnLock.Take()`. On a timeout it sets `refusal` `busy`, runs nothing and returns an error.
  3. For every action except `newgame`: while `Reset.InProgress()`, `refusal` `reset-in-progress` with the generic text, and nothing runs.
  4. The engine call: `Reset.NewGame`, or `Advance.Advance`, whose `summary.refusal` and status text become `refusal` and `message`.
  5. `run` and `game` are read while the role is held; `events` come from the summary.
  6. `TurnLock.Release()` on every path after a successful take.

  It writes nothing to the device and reads no clock.
- **Turn lock.** `OcuRush.Engine.TurnLock` extends `Engine.WorldLock` with `NAME` `^OcuRush.Lock("turn")`, `SECONDS` 5 and `LABEL` `"engine turn"`. `WorldLock`'s `Take`, `Release` and `Held` use `..#NAME` by indirection, and its text uses `..#LABEL` (`"world lock"`, so today's texts are unchanged). Only `Turn` takes the turn. The order is always turn, then world: no holder of the world lock takes the turn. REST calls under the turn are allowed. The world lock's rules are unchanged.
- **Engine access (DW-39, P1, measured).** Role `OcuRushEngine`: resources exactly `%DB_SC:RW`, no granted role, and no credential-store access (`%DB_SCSECONDARY`, `%Ens_Credentials`). In namespace `SC` it holds exactly these SQL privileges (one list, `Product.Security.ENGINEGRANTS`):
  - `SELECT` on `%DeepSee_CubeManager.CubeEvent` and on `%Dictionary.CompiledClass`;
  - `SELECT`, `INSERT`, `UPDATE`, `DELETE` on schema `OcuRush_Store`;
  - `SELECT` on `SC_Core_Data_Internal.IssueAnalysis` and on `SC_Data.Issue`;
  - `INSERT` on `SC_Data.ProductInventory`, `SELECT (uid, quantity)` and `UPDATE (quantity)` on it;
  - `INSERT` on `SC_Data.RushEvent`.

  Application `OcuRushEngine`: type 4, enabled, no resource, `MatchRoles` `:OcuRushEngine`, `Routines` `OcuRush.Engine.Turn:SC:1` (the class, the `SC` routine database read from `Config.Namespaces`, flag 1). `Installer.StepWebApps` ensures the role, the application and the grants (exception (i)), and its `Web:` lines stay as they are. `OcuRushPlayer` stays exactly `%DB_SC:R`, with no SQL privilege and no standing write access.
- **Allowlist (DW-43).** `Gateway.Refusal` also refuses any method and path pair that does not match an entry of `Gateway.Routes()`, which returns the parameter `ROUTES`. Placeholders: `{api}` = `1.L`; `{uid}` = letters, digits, `-`, `_`, `.`; `{name}` = `1.AN`. Only the list route takes a query: `&`-joined `key=value` pairs, where a key starts with a letter and has letters and digits, and a value has letters, digits, `-` and `_`. The entries are:
  - `GET /api/SC/scdata/v1/{api}[?query]`;
  - `GET`, `PATCH` and `DELETE` on `/api/SC/scdata/v1/{api}/{uid}`;
  - `GET` and `POST` on `/api/SC/scmodel/v1/objects`;
  - `GET /api/SC/scmodel/v1/objects/{name}`;
  - `POST /api/SC/scmodel/v1/attributes/{name}`;
  - `POST /api/SC/scbi/v1/kpi/definitions`;
  - `GET` and `PUT` on `/api/SC/scbi/v1/kpi/definitions/{name}`;
  - `POST /api/SC/scbi/v1/kpiissues`;
  - `POST /api/SC/scbi/v1/runissueanalysis/{uid}`.

  The refusal text says the route is not one the game sends, and ends "Nothing was sent." as today.
- **Clean start (DW-74).** `Test.GameCase.OnBeforeOneTest` does, in order:
  1. releases any world or turn lock this process holds, and clears the doubles' switches (`AdvanceDouble.Fail(0)`, `SkipEarlyCheck(0)`, `ResetDouble.Clear()`);
  2. when `$TLevel` > 0, rolls back and fails the test;
  3. resets;
  4. checks the clean state through `Unclean()`.

  `Unclean() As %String` returns "" or one plain sentence naming every fault it finds:
  - a world or turn lock owned by another process (the owner's job number);
  - a game row that is missing, or not at day 0, `ready`, the active season and its `dayZero`;
  - any `Store.Scene` row;
  - a fingerprint other than `Starting()`, with the differing keys and each product issue's `uid`, `triggerObjectId`, `impactedObjectId` and `status`.

  The test fails with that sentence as its reason.
- Destructive work runs only on throwaway `ocr-2-4d-*` stacks bound to 127.0.0.1, never on the dev slot `c50-rush-a` (read-only probing with profile `ocurush-slot-a`, namespace on every call).

**Never:**
- No `GET /state`, settle-on-read or scene text (2.5); no choice route (2.6); no seat, queue or `423` (4.2, AD-10); no reset route.
- No change to `OcuRushPlayer`'s resources. No credential-store access for any role but `OcuRushCredentialRead`. No `%All`. No role added outside `Gateway.ServiceCredential` and `Turn.Serve`.
- No REST, cube or production call under the world lock. No `^OcuRush.Lock(` named outside `WorldLock`, except `TurnLock`'s `NAME` parameter.
- No engine or product error text in a reply. No write to the device from `Api`, `Engine` or `Product`. No new clock read outside tests.
- No change to `irislib/`, `irissys/`, `_bmad/`, `.claude/`, `CLAUDE.md`, the spine or `epics.md` (the lead makes the suggested edits).

## I/O & Edge-Case Matrix

Measured on `ocr-2-4d-measure` through a scratch unauthenticated application set up like `/ocurush/api` (see Design Notes).

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| New game | Game at day 1; `POST /ocurush/api/game`, no credentials | `200`, run + 1, `game` day 0, `2026-12-11`, `fixture-3day`; the game is `ready`; the fingerprint is `Starting()` (measured 54-241 ms) | — |
| Advance | New game at day 0; `POST /ocurush/api/day/advance` | `200`, `game` day 1 `2026-12-14`, `events` `[{"id": "OCR-<run>-D1-expiry-1", "kind": "expiry"}]`. The product holds one issue for it. The request wrote call-log rows with run and day for its `supplyshipments`, `demandplans`, `billofmaterials`, `productinventories`, `kpiissues` and `issues` calls. Within 2 s (measured 113-626 ms) | — |
| Too soon | Advance again at once | `409` `{"error": {"code": "day-in-play", "message": "Today's scenes are not settled yet, so the day cannot advance."}}` | Refusal |
| Stopped reset (DW-58) | Game left `resetting` by `ResetDouble` | `POST /day/advance` gives `409 reset-in-progress`. `POST /game` gives `200`, and the game is `ready` at day 0 | Recovery by new game |
| Busy (DW-69) | Another process holds the turn | `POST /day/advance` and `POST /game` each give `409 busy` after about 5 s; the run and the game row are unchanged. Once the holder lets go, `POST /game` gives `200` | Refusal |
| For that call only (AD-13) | A request under the probe application calls `Turn.NewGame` | OK. Roles before = roles after = `OcuRushPlayer`; `%DB_SC` not writable and `%DB_SCSECONDARY` not readable afterwards | — |
| Without the elevation | A request runs `NewGame` with `OcuRushPlayer` only | `<PROTECT>` on `^OcuRush.Store.GameD` (measured): this is the mutation that shows `AddRoles` is what makes the routes work | — |
| Unexpected error | No active season; `POST /game` | `500` `{"error": {"code": "server-error", "message": "The server could not answer."}}` | No internal text |
| Off-list route (DW-43) | `Gateway.Rest("POST", "/api/SC/scdata/v1/issues", {})`, `DELETE .../kpiissues`, `GET .../scmodel/v1/nosuchroute`, a query on a record path, an empty uid | Refused, "Nothing was sent.", no call-log row | Refusal |

</intent-contract>

## Code Map

- **New** `src/OcuRush/Engine/Turn.cls`: as in Boundaries.
  - Parameters `BUSYTEXT` "Another change to the game is still running; try again in a moment." and `RESETTEXT` "The game is being reset; try again when the reset has finished."
  - It reads the application name `##class(OcuRush.Product.Security).#ENGINEAPP` and the resource from `#ENGINERESOURCES`. Reading a parameter is not a product call.
  - The run comes from `Reset.Run()`, and the game from `Store.Game.Current()` (dynamic SQL, privilege-checked, so it is read under the role).
- **New** `src/OcuRush/Engine/TurnLock.cls`: parameters only, extending `WorldLock`.
- **Changed** `src/OcuRush/Engine/WorldLock.cls` (lines 9-36): new `Parameter LABEL = "world lock"`. `Take` and `Release` lock `@tName`, with `tName = ..#NAME`. The error text is `"The " _ ..#LABEL _ " was not taken within " _ ..#SECONDS _ " seconds."` (identical today). The class doc mentions the turn subclass. `..#PARAM` resolves per subclass: `AdvanceDouble`'s `SCENESECONDS` relies on this.
- **Changed** `src/OcuRush/Api/Game.cls`:
  - UrlMap (lines 14-20) gains `<Route Url="/game" Method="POST" Call="NewGame"/>` and `<Route Url="/day/advance" Method="POST" Call="AdvanceDay"/>`, before the GET catch-all.
  - New private `Answer(tSC, reply, body)` maps as in Boundaries and reuses `Fail` (line 38). Each route catches exceptions into a `500`.
  - The class doc lists the routes.
- **Changed** `src/OcuRush/Engine/Reset.cls`, doc only: `InProgress` (line 46) says that every mutating route answers `409` while it is 1, except `POST /game`, which is the recovery.
- **Changed** `src/OcuRush/Product/Gateway.cls`:
  - `Parameter ROUTES` (the list in Boundaries, comma separated, each `METHOD template`);
  - `ClassMethod Routes() As %String [ Private ]` returns it, so a test double can add routes;
  - `Refusal` (lines 158-178) adds the match after the existing checks, through a private `OnRoute(method, path) As %Boolean`. Its doc and the `Rest` doc (line 86) name the allowlist.
- **Changed** `src/OcuRush/Product/Security.cls`:
  - parameters `ENGINEROLE` "OcuRushEngine", `ENGINEAPP` "OcuRushEngine", `ENGINERESOURCES` "%DB_SC:RW", `ENGINECLASS` "OcuRush.Engine.Turn" and `ENGINEGRANTS` (`;`-separated clauses such as `SELECT (uid, quantity) ON SC_Data.ProductInventory`, each sent as `GRANT <clause> TO OcuRushEngine`);
  - the `PLAYERRESOURCES` doc (lines 16-17) no longer says it will gain write access;
  - new private `EnsureRoutineApplication(app, appDescription, role, roleDescription, resources, className, Output changed)`. It switches to `%SYS` and reads the `SC` routine database from `Config.Namespaces`. It ensures the role through `EnsureRoleInSys` (line 67), and the type-4 application through `EnsureApplicationInSys` (line 87) with `Routines` `<className>:<db>:1`;
  - new `EnsureEngineAccess(Output changed)`, Exception (i): `EnsureRoutineApplication`, then each grant in `APPNAMESPACE` through `%ExecDirect`, with `SQLCODE` checked, as in `EnsureKpiListingAccess` (line 133);
  - new test support, Exception (i): `EngineAccessState()`, shaped like `KpiRoleState` (line 159) and `CredentialAccessState`, with `roleExists`, `resources`, `grantedRoles`, `appExists`, `appType`, `appEnabled`, `appResource`, `appMatchRoles`, `appRoutines` and `privileges` (sorted `TYPE NAME PRIVILEGE` rows from `%SQL.Manager.CatalogPriv:RolePrivileges`);
  - new test support, Exception (i): `DriftEngineAccess()`, like `DriftCredentialAccess`: a second resource and a granted role on the role, and the application turned off with empty `Routines`.
- **Changed** `src/OcuRush/Product/ServiceUser.cls`: `EnsureCredentialAccess` (lines 42-62) calls `EnsureRoutineApplication`, and `CredentialRoutine` (lines 68-71) goes. The credential application ends exactly as today.
- **Changed** `src/OcuRush/Install/Installer.cls`, `StepWebApps` (lines 231-246): it calls `EnsureEngineAccess` after the two applications (error through `StepError`). Its change flag joins the others, and both `Web:` texts are unchanged (`ci/install-test.sh:139` greps one).
- **Changed** `src/OcuRush/Test/GameCase.cls`:
  - `OnBeforeOneTest` (lines 49-66), as in Boundaries;
  - new public `Unclean() As %String`;
  - new `ReleaseLocks()`, moved here from `Test.Advance.OnAfterOneTest` (lines 28-37), releases both locks;
  - `OnAfterOneTest` (lines 70-90) calls `ReleaseLocks()` and clears the switches first;
  - `PostBack` (line 99) posts through `Test.GatewayOpenDouble`.
- **New** `src/OcuRush/Test/GatewayOpenDouble.cls` extends `Product.Gateway`. Its `Routes()` adds `POST /api/SC/scdata/v1/{api}` (tests seed rows) and `GET /api/SC/scmodel/v1/{name}` (a route the product does not have, for 404 tests). No tests of its own. Test-only `POST` call sites switch to it, with no other change:
  - `Test/Advance.cls:483`;
  - `Test/Issues.cls:71,237`;
  - `Test/Reset.cls:40,257,266,285`;
  - `Test/CustomCubes.cls:75`;
  - `Test/CustomObjects.cls:350`;
  - `Test/SeasonActivation.cls:351,421`.
- **Changed** `src/OcuRush/Test/Gateway.cls`:
  - `TestRestEmptyBodyError` (125), `TestRestSendsTheBodyAsJson` (180), and the `nosuchroute` calls in `TestRestWithoutItsCallLogRowIsAnError` (229) and `TestRestWritesNothingToTheDevice` (252) send through `GatewayOpenDouble`. `GatewayLogDouble`'s case uses `GET /api/SC/scdata/v1/issues/<new uid>` (404), with the same assertions;
  - new `TestRestSendsOnlyTheListedRoutes`.
- **Changed** `src/OcuRush/Test/Boundary.cls` (lines 534-537): `TestOnlyTheCredentialReadAddsARole` is renamed `TestOnlyTheCredentialReadAndTheEngineTurnAddARole`. It expects `["OcuRush.Engine.Turn:Serve","OcuRush.Product.Gateway:ServiceCredential"]`, and the class doc (line 13) says the same.
- **Changed** `src/OcuRush/Test/Reset.cls`:
  - `TestNoCallToTheProductRunsUnderTheWorldLock` (lines 415-447) skips `OcuRush.Engine.TurnLock` as it skips `WorldLock`. It also asserts that no non-test class but `OcuRush.Engine.Turn` calls `TurnLock).Take(`, and that no world-lock region names `TurnLock`;
  - new `TestAnUncleanStartIsNamed`.
- **Changed** `src/OcuRush/Test/WorldLock.cls`:
  - `Hold(lockClass = "OcuRush.Engine.WorldLock")`, and `StartHolder(lockClass = …)` and `StopHolder()`, become class methods (lines 30-72), so `Test.Routes` can use them;
  - new `TestTheTurnIsALockOfItsOwn`.
- **Changed** `src/OcuRush/Test/PlayerProbe.cls`: new `GET /engine/game`, which calls `Turn.NewGame(.r)` and answers `{ok, refusal, rolesBefore, rolesAfter, canWriteAfter, credentialAfter}`.
- **Changed** `src/OcuRush/Test/WebApps.cls`: new `TestTheEngineRoleHoldsOnlyItsListedAccess` and `TestEnsureEngineAccessRepairsDrift`. `OnAfterOneTest` reruns `StepWebApps` after a test whose name holds `Repairs`.
- **New** `src/OcuRush/Test/Routes.cls` extends `GameCase`. It sends real HTTP with no credentials to `Gateway.#HOST`:`#PORT` `/ocurush/api/...` (the `Test.ServiceUser.ProbeAnswer` pattern, timeout 30). Its helper `Post(path, Output body, Output ms) As %Integer` returns the HTTP status. It deletes the probe application and stops the holder in `OnAfterOneTest`.
- **Changed** `src/OcuRush/Test/Clock.cls` `Allowed` (lines 42-56): `OcuRush.Test.Routes:Post`, `call timing`.
- **Changed** `ci/unit-test.sh` (lines 26-63):
  - optional `OCR_UNIT_CLASSES` (short class names, run in the order given, one `RunTest("Test:OcuRush.Test.<c>")` per class in one session; declared = the `Test*` methods of those files);
  - optional `OCR_UNIT_STACK` (an `ocr-*` project already up: neither started nor removed);
  - after a red or short run, a second session prints each failed `%UnitTest_Result.TestAssert` (`Status` 0) and each failed `TestMethod`/`TestCase` `ErrorDescription` of the instances the run made, as `FAIL <class>.<method>: <action> <description>`. The script header documents the two variables.
- **New** `docs/api.md`: `GET /health`, `POST /game`, `POST /day/advance`, the reply shapes and the error codes with their status and text.
- `docs/handoff/platform-facts.md`: the facts measured in Design Notes, under "The player path (measured, Story 2.4d)". Cite classes by name only.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Engine/WorldLock.cls`, `Engine/TurnLock.cls` -- parameterize the lock and add the turn -- one accessor pattern (DW-69).
- `src/OcuRush/Product/Security.cls`, `Product/ServiceUser.cls`, `Install/Installer.cls` -- engine role, application and grants; shared routine-application helper -- DW-39 P1.
- `src/OcuRush/Product/Gateway.cls`, `Test/GatewayOpenDouble.cls` and the listed test call sites -- the allowlist -- DW-43.
- `src/OcuRush/Engine/Turn.cls`, `Engine/Reset.cls` (doc) -- the elevated, serialized entry -- DW-39, DW-58, DW-69.
- `src/OcuRush/Api/Game.cls`, `docs/api.md` -- the two routes and their contract -- AD-9.
- `src/OcuRush/Test/GameCase.cls`, `Test/Advance.cls`, `ci/unit-test.sh` -- clean start, failure text, batches -- DW-74.
- `src/OcuRush/Test/Routes.cls` -- real HTTP tests (Rule 3), one per matrix rows 1-6 and 8:
  - `TestNewGameRouteStartsTheNextRun`;
  - `TestAdvanceRouteRaisesTheDaysIssue` (also call-log rows with run and day, reply JSON parses, ≤ 2 s; DW-43);
  - `TestAdvanceRouteRefusesADayInPlay` (exact error body);
  - `TestNewGameRouteRecoversAStoppedReset` (DW-58);
  - `TestRoutesWaitTheirTurn` (DW-69);
  - `TestARouteWritesThroughTheEngineForThatCallOnly` (probe `/engine/game`; `RoleResources(OcuRushPlayer)` still `%DB_SC:R`);
  - `TestAnUnexpectedErrorIsAPlainServerError` (`Kill ^OcuRush.Season`; GameCase restores it).
- `src/OcuRush/Test/Gateway.cls` (`TestRestSendsOnlyTheListedRoutes`), `WebApps.cls` (2 tests), `WorldLock.cls` (`TestTheTurnIsALockOfItsOwn`), `Reset.cls` (`TestAnUncleanStartIsNamed`, scan), `Boundary.cls` (rename), `PlayerProbe.cls`, `Clock.cls` -- as in the Code Map. New `Test*`: 12 (233 → 245).
- `docs/handoff/platform-facts.md` -- measured facts.

**Acceptance Criteria:**
- AC 1 (DW-58): Given an installed instance with a game at any day, or left `resetting`, when `POST /ocurush/api/game` is sent with no credentials, then it answers `200` with the next run and day 0 of the season, and the fingerprint is the starting one (`TestNewGameRouteStartsTheNextRun`, `TestNewGameRouteRecoversAStoppedReset`).
- AC 2: Given a new game, when `POST /ocurush/api/day/advance` is sent, then it answers `200` with day 1 and the day's event within 2 s, and the product holds its issue. A second request answers `409 day-in-play`, and every mutating route other than `POST /game` answers `409 reset-in-progress` while `InProgress()` (`TestAdvanceRouteRaisesTheDaysIssue`, `TestAdvanceRouteRefusesADayInPlay`, `TestNewGameRouteRecoversAStoppedReset`).
- AC 3 (DW-39, AD-13): Given a request to `/ocurush/api` (`OcuRushPlayer`, `%DB_SC:R`), when it writes the run, the game row, the store and the call log, then it succeeds through `OcuRushEngine`, added for that call only. Its roles before and after are equal, and afterwards it can neither write `%DB_SC` nor read the credential database. `OcuRushPlayer` holds exactly `%DB_SC:R`. `OcuRushEngine` holds exactly its listed resources and privileges, with no credential access, and its application lists only `OcuRush.Engine.Turn` (`TestARouteWritesThroughTheEngineForThatCallOnly`, `TestTheEngineRoleHoldsOnlyItsListedAccess`, `TestEnsureEngineAccessRepairsDrift`, `Test.WebApps:TestPlayerRoleHoldsOnlyTheListedResources`).
- AC 4 (DW-43): Given a player request that advances, when the gateway's `Rest` calls run inside it, then each writes its call-log row with the run and day, captures any output, and the route's JSON reply parses intact. Given a method and path pair not on the list, when `Rest` is called, then it is refused and nothing is sent (`TestAdvanceRouteRaisesTheDaysIssue`, `TestRestSendsOnlyTheListedRoutes`).
- AC 5 (DW-69): Given another process holding the engine turn, when either route is sent, then it answers `409 busy` and changes nothing. Advance, new game and reset through `Turn` never overlap (`TestRoutesWaitTheirTurn`, `TestTheTurnIsALockOfItsOwn`).
- AC 6 (Conventions "API JSON", "Public text"): Given an error that is not a refusal, when a route answers, then it is `500 server-error` with "The server could not answer." and no engine or product text (`TestAnUnexpectedErrorIsAPlainServerError`).
- AC 7 (DW-74): Given a game test, when it starts, then it starts from a reset and fails with a sentence naming every fault of an unclean start (`TestAnUncleanStartIsNamed`). Given a red unit run, `ci/unit-test.sh` prints each failure's text. Given three fresh stacks, the full unit suite passes on each, three runs in a row (Verification).
- AC 8 (Integration, Rule 1): Given an installed instance, when `Test.Routes` sends both routes through real HTTP, then `Api.Game` consumes `Engine.Turn`, which consumes `Reset.NewGame` and `Advance.Advance` on that real instance, and the product's issue and the starting fingerprint are the observable effects (`Test.Routes`).
- AC 9 (static): Given the tree, when `Test.Boundary`, `Test.Reset`, `Test.Clock` and `Test.ProductMemberMap` run, then:
  - only `Gateway.ServiceCredential` and `Turn.Serve` add a role;
  - only `Turn` takes the turn, and no world-lock region holds a product call;
  - the only new clock read is `Test.Routes:Post`.

  `gate.sh shell`, `unit` and `install` each print `PASS`, with unit declared 245.

### Review Findings

Code review 2026-12-04 (full mode; review tier `full-opus`: Blind Hunter, Edge Case Hunter, Verification Gap, Acceptance Auditor, each with no model override; 47 layer findings and 1 of the reviewer's own, 38 after grouping). Security checks: the `OcuRushEngine` grant set is exactly the listed set (no `%All`, `%Ens_Credentials` or `%DB_SCSECONDARY`); the application lists only `OcuRush.Engine.Turn`; roles after equal roles before on the success, `busy` and 500 paths (measured; the `busy` path is now pinned); no request input reaches the gateway, SQL or a lock name. The declared unit count after this review is 248 (AC 9 above says 245; QA added four and this review removed one).

- [x] [Review][Patch] (medium) A world lock held by another process fails `OnBeforeOneTest`'s reset before `Unclean()` runs, so its owner is never named (AC 7) [src/OcuRush/Test/GameCase.cls:62-66, src/OcuRush/Test/Reset.cls:TestAnUncleanStartIsNamed]
- [x] [Review][Patch] (medium, Rule 2) `Test.Routes.Privileges` copied `Security.EnginePrivileges`; one public `Security.RolePrivileges(role)` now serves the install, `EngineAccessState` and the test [src/OcuRush/Product/Security.cls:208, src/OcuRush/Test/Routes.cls]
- [x] [Review][Patch] (medium) `ci/unit-test.sh` without `OCR_UNIT_STACK` removed `ocr-<key>-unit` on every exit, also when it never started it (a refused class name, a failed start), which can be another run's stack [ci/unit-test.sh:42-50,76, tests/ci/unit-test.test.sh]
- [x] [Review][Patch] (medium) The allowlist made the two-dots, length and method refusals unpinned (`{uid}` fits `..`, and every pinned path is also off the list); listed-shape paths and `TRACE` now assert their own words [src/OcuRush/Test/Gateway.cls:TestRestSendsOnlyTheListedRoutes]
- [x] [Review][Patch] (medium) `TestRouteCallsGiveThePlayerRoleNothing`'s after-call comparisons could not fail (no request role can change the role setup); the test is removed and its one live check, no SQL privilege for the player role, joins `Test.WebApps:TestPlayerRoleHoldsOnlyTheListedResources` [src/OcuRush/Test/Routes.cls, src/OcuRush/Test/WebApps.cls:87]
- [x] [Review][Patch] (medium) The full-suite evidence predated QA's tests; the four batches passed on the final tree, 248 of 248, and `gate.sh shell` passed [spec ## Verification]
- [x] [Review][Patch] (low) No test showed the roles unchanged on a refusal path; `TestRoutesWaitTheirTurn` now calls the probe while the turn is held (`busy`, roles before = after, no write access) [src/OcuRush/Test/Routes.cls:TestRoutesWaitTheirTurn]
- [x] [Review][Patch] (low) The world-lock scan flagged `TurnLock` text but not a call to `OcuRush.Engine.Turn` under the lock [src/OcuRush/Test/Reset.cls:459]
- [x] [Review][Patch] (low, Rule 2) `Test.WorldLock.OnAfterOneTest` repeated `GameCase.ReleaseLocks()`'s two-lock loop [src/OcuRush/Test/WorldLock.cls:23]
- [x] [Review][Patch] (low) `EngineAccessState` read the privileges in the caller's namespace while its doc says `APPNAMESPACE` [src/OcuRush/Product/Security.cls:235]
- [x] [Review][Patch] (low) `EnsureEngineAccess`'s doc said `changed` reports privileges that "were not what the list says"; it compares before and after its grants and revokes nothing, and now says so [src/OcuRush/Product/Security.cls:178-183]
- [x] [Review][Patch] (low) `EnsureRoutineApplication`'s doc said "for a caller already in %SYS"; it switches to %SYS itself [src/OcuRush/Product/Security.cls:149]
- [x] [Review][Patch] (low) The `Test.WebApps` class doc said the drift methods only narrow; `DriftEngineAccess` also widens the engine role [src/OcuRush/Test/WebApps.cls:5-7]
- [x] [Review][Patch] (low) `docs/api.md` gave `"run": 3` as the answer at the start of `fixture-3day`; a fresh install's first `POST /game` answers run 2 [docs/api.md:21]
- [x] [Review][Patch] (low) `docs/api.md` did not say `GET /game` and `GET /day/advance` are 404; the 404 and 405 rows are reworded (`PATCH`, `DELETE /health`, `GET /` measured) [docs/api.md:13,35-36]
- [x] [Review][Patch] (low) `docs/api.md` said every answer is JSON; `OPTIONS` answers 401 and `HEAD` 405, both with no body (measured) [docs/api.md:13]
- [x] [Review][Patch] (low) `docs/api.md` said what a 409 leaves but not that a 500 may follow a change already made (an advance whose day moved before phase 2 failed, a new game that stopped) [docs/api.md:41]
- [x] [Review][Patch] (low) `docs/api.md`'s "events is empty on a day with no event" is true in the code (`Turn.Serve` and `Advance.Advance` start `events` as `[]`) but no shipped season has such a day to show it; the clause is removed, "one for each event of the day" stays [docs/api.md:19]
- [x] [Review][Patch] (low) `print_failures` was silent when the second session gave no `FAIL` line, which is the DW-74 loss again [ci/unit-test.sh:102-126, tests/ci/unit-test.test.sh]
- [x] [Review][Patch] (low) The `ci/unit-test.sh` header did not say batches on one stack run one at a time [ci/unit-test.sh:18-22]
- [x] [Review][Patch] (low) `whole_suite_runs_one_run_test` ignored `$RC` and accepted either total line, and a `stack\.sh` pattern in another check could never match [tests/ci/unit-test.test.sh]
- [x] [Review][Patch] (low, Rule 19) Missing `mutation:` lines for AC 1 (`TestNewGameRouteStartsTheNextRun`), AC 3 (`TestPlayerRoleHoldsOnlyTheListedResources`) and AC 9 (`Test.Clock`); demonstrated and recorded [spec ## Verification]
- [x] [Review][Defer] (low) The privilege-only branch of `EnsureEngineAccess`'s `changed` flag is seen by no test (`DriftEngineAccess` drifts the role and application too) [src/OcuRush/Product/Security.cls:199] — deferred: DW-75, wontfix-accepted (a test needs a privilege-only drift method in the product class)
- [x] [Review][Defer] (low) `print_failures`' SQL runs against IRIS in no automated test [ci/unit-test.sh:106-113] — deferred: DW-76, wontfix-accepted (needs a live instance in a shell test; the new notice makes a broken query visible)
- [x] [Review][Defer] (low) `tests/ci/unit-test.test.sh` never runs the default path that starts and removes its own stack [tests/ci/unit-test.test.sh:unit] — deferred: DW-77, wontfix-accepted (every real `gate.sh unit` run exercises it)

Rejected:
- (low, wontfix-theoretical; lead check (e)) `EnsureEngineAccess` grants and never revokes a privilege outside `ENGINEGRANTS`. A fresh install holds exactly the list (`TestTheEngineRoleHoldsOnlyItsListedAccess`), the role's resources and granted roles and the application are reset exactly, and `EnsureKpiListingAccess` follows the same grant-only pattern. Real when a clause leaves `ENGINEGRANTS` and the installer reruns over an instance that held it (AD-15 rerun): that story revokes it. The doc now says nothing is revoked.
- (low, wontfix-theoretical) A reset outside `Turn` starting between `Turn`'s check and `Advance`'s would answer `reset-in-progress` with `Advance`'s own words. No reset runs outside `Turn` while a request is served; real when 8.2's start-up reset can overlap a request.
- (low, wontfix-theoretical) A caller that can write `%DB_SC` but holds neither `%All` nor the grants skips `AddRoles` and fails its SQL. Requests hold `%DB_SC:R`; the installer and tests hold `%All`. Real if `/ocurush/api`'s role gains write access.
- (low, wontfix-theoretical) `Unclean`'s scene count would skip silently on an SQL error: our own table, read by a test process with `%All`.
- (low) `FingerprintDifferences` gives no reason when `ListRecords` fails: a product outage during a failed start already fails the test loudly, and the fix adds a branch.
- (low, wontfix-theoretical) More than ten holds of one lock in one process escape `ReleaseLocks`: no code nests holds.
- (low, wontfix-theoretical) `GameCase.OnAfterOneTest` does not roll back a transaction a test left open; the next test's start rolls it back and fails naming it. No test or engine path leaves one, and `TestAnUncleanStartIsNamed` asserts its own rollback.
- (low) A whitespace-only `OCR_UNIT_CLASSES` leaves the file list empty: unlikely, and the fix adds a guard.
- (low, wontfix-theoretical) Two runs on one `OCR_UNIT_STACK` would list each other's failures: Rule 18 forbids concurrent test runs, and the header now says so.
- (low, by-design) A failure in phase 2 after the day moved answers 500: the spec answers 500 for every error that is not a refusal; the doc now says a 500 may follow a change.
- (low) `TestAnUncleanStartIsNamed` names the turn lock by its literal: it pins the sentence's text, and `TestTheTurnIsALockOfItsOwn` pins the name.
- (false) The code differs from the Code Map and the Spec Change Log is empty: each difference is recorded in the implementation notes, and no behavior differs from an AC.
- (low, by-design) `TestNewGameRouteStartsTheNextRun` does not assert its timing: no AC bounds a new game over HTTP; AD-17's reset bound belongs to the play-through report (2.7).

## Spec Change Log

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 31 findings — high 0, medium 4, low 26, false 1, maybe-false 0 (one row per finding of each layer; the intent auditor's four rows are descriptive observations, graded low)
- findings:
  - Blind Hunter:
    - `[low]` `patch` docs/api.md 404/405 wording did not say which answers which — `GET` to an unknown path (and to `/game`) is 404, other methods on a non-route path 405; the doc now says so.
    - `[low]` `patch` the `reset-in-progress` row did not say how to leave a stopped reset — the row now names `POST /game`; the ruled message text is unchanged.
    - `[low]` `reject` every 500 is silent on the server — spec decision 2 puts the detail log in DW-68 (`Engine.Log`, with the owner).
    - `[low]` `reject` `EnsureEngineAccess` never revokes extra SQL privileges — a hand-added privilege needs an administrator, and a revoke pass is new behavior beyond the spec; the repair of a missing grant is pinned (see the patched gap below).
    - `[low]` `reject` `EnginePrivileges`/`EngineAccessState` hide a failed read — the exact-list test fails loudly on an empty list.
    - `[low]` `reject` `{api}` lets PATCH/DELETE through for any API name — ruled in the contract (`{api}` = `1.L`).
    - `[low]` `reject` a refusal's message comes from the engine status text — ruled engine texts (U-21), pinned by `Test.Routes`.
    - `[medium]` `patch` no test shows the turn is given back on refusal and failure paths — see the verification-gap row; the HTTP-level read could not fail, so the checks call `Turn` in the test process.
    - `[low]` `reject` `Test.WebApps.OnAfterOneTest` reruns the install only for names holding `Repairs` — a naming convention stated in the class; rerunning after every test would add time to 15 tests.
    - `[low]` `reject` Auto Run Result stale and no AC 8 mutation — the result is written at finalize; the AC 8 mutation line is added.
    - `[low]` `reject` the 2 s assertion may flake — it is the AC's own bound; measured 906 ms cold.
  - Edge Case Hunter:
    - `[low]` `reject` (twice) engine privileges never revoked — as above.
    - `[low]` `patch` docs/api.md "A 409 changes nothing" — an advance refusal may follow the finishing of the previous day (the `Advance` doc says so); the doc now says a 409 never moves the game to a new day.
    - `[low]` `reject` POST /game while a reset runs in another process — no route or caller starts a reset outside `Turn` yet (4.2 routes the handover reset through `Turn`); wontfix-theoretical.
    - `[low]` `reject` a read failing after a successful engine call answers 500 — theoretical (plain reads of rows just written).
    - `[low]` `reject` empty Catch in `Api.Game` drops the cause — DW-68, as above.
    - `[low]` `reject` (claim) 405 wording — the same doc patch as above.
    - `[low]` `patch` the `ROUTES` doc said "letters" for `{api}` — it now says lowercase letters (`1.L`).
    - `[false]` `reject` `FingerprintDifferences` raises when a table is absent — both fingerprints are built from the same table list (`Snapshot`), so no table is absent.
    - `[low]` `patch` `print_failures` printed nothing when the MARK line was missing — it now says so on stderr.
  - Verification Gap:
    - `[medium]` `patch` `OnBeforeOneTest` itself unpinned — `TestAnUncleanStartIsNamed` now calls it with a transaction and both locks held (rolled back, locks given back) and with a turn holder (the sentence names the owner); two mutations recorded.
    - `[medium]` `patch` revoked SQL privilege never repaired in a test — `DriftEngineAccess` also revokes `INSERT` on the event table and `TestEnsureEngineAccessRepairsDrift` asserts it returns; mutation recorded.
    - `[medium]` `patch` turn release on refusal and failure paths — see above; mutation recorded.
    - `[low]` `reject` `ci/unit-test.sh` has no automated test — the spec's Verification pins it by the recorded probes (a failed assertion and a method error); a stub-docker harness is new work and a rotted script shows at the next red run.
    - `[low]` `patch` AC 8 and AC 5 (second sentence) and the repair test had no `mutation:` line — written.
    - `[low]` `reject` wall-clock bounds, a constant compared with its literal, the web server premise — bounds are the ACs' own; the premise is the `ProbeAnswer` precedent.
  - Intent Alignment Auditor (descriptive; no defect claimed):
    - `[low]` `reject` the credential application's builder was rewritten into a shared helper — the Code Map names it (`EnsureRoutineApplication`, `CredentialRoutine` goes).
    - `[low]` `reject` test-seeding POSTs go through `GatewayOpenDouble` — named in the Code Map and Design Notes decision 6.
    - `[low]` `reject` the role is added only when the process cannot write `%DB_SC`, so a test process skips it — the contract says so; the HTTP tests reach the added branch.
    - `[low]` `reject` 409 codes `no-game`, `season-over`, `game-moved-on` not requested over HTTP — mapped by the same `Answer` as `day-in-play`; the engine's tests pin their causes.

## Design Notes

**Governing ADs:**
- AD-13 (the owner's condition; a request-time grant for one call);
- AD-1 (letter (i) for the engine access setup; REST for every product call; the allowlist narrows REST);
- AD-5 (`409 reset-in-progress`; new game = reset + run);
- AD-9 (the route list, `docs/api.md`);
- AD-2 and AD-3 (phase 2 is rerun by the next mutating call, which `Advance` does);
- AD-10 (the seat comes in 4.2);
- AD-17 (advance ≤ 2 s; reset ≤ 1 s);
- AD-19 (no clock in the engine).

Conventions: API JSON, Concurrency, Public text, Output.

**Measured while planning** (throwaway `ocr-2-4d-measure`, 2026-12-04, removed; the dev slot was not used). A scratch REST class and a scratch privileged entry (not committed) ran under an unauthenticated application set up like `/ocurush/api`:
- **Without elevation:** `NewGame` failed with `<PROTECT>` on `^OcuRush.Store.GameD`.
- **With the 2.4 grants only:** `NewGame` failed in `DeleteGameAnalyses` (SQLCODE -99 on `SC_Core_Data_Internal.IssueAnalysis`). It left the game `resetting`, and the next `NewGame` recovered it (DW-58 holds). Once `SELECT` on that table and on `SC_Data.Issue` was added, `NewGame` worked (54-66 ms, 234-241 ms after an advance).
- **Advance:** it failed on `InsertLot` (-99) and rolled back to day 0 `ready`. With `INSERT` on `SC_Data.ProductInventory`, the column grants `SELECT (uid, quantity)` and `UPDATE (quantity)`, and `INSERT` on `SC_Data.RushEvent`, days 1 to 3 advanced:
  - 626 ms cold and 113-118 ms warm;
  - an immediate repeat was refused `day-in-play` in 2.4 ms;
  - after 11 s the next day advanced;
  - a new game then gave the starting fingerprint.
- **Call log:** the request wrote every call-log row with run and day (supply shipments, demand plans, BOM, inventory, `kpiissues`, the issue search with its `eventUid`).
- **Roles:** before and after every call they were `OcuRushPlayer`, during it `OcuRushPlayer,OcuRushEngine`. `%DB_SC` was not writable afterwards, and `%DB_SCSECONDARY` was readable neither during nor after. Column privileges list as `TABLE SC_Data.ProductInventory.quantity UPDATE`.
- **Lock:** `Lock +^OcuRush.Lock("turn")` worked with `OcuRushPlayer` only (no write access needed).
- **Unit suite:** a full fresh `ci/unit-test.sh` took 252 s, with 233 of 233 passed. Per class on a warm stack: Advance 28 s, CubeBuild 61, CustomObjects 39, Gateway 60, Kit 9, SeasonActivation 9, WorldLock 10, Reset 7, World 8, Issues 3, each other ≤ 1.
- **This harness:** it moved a foreground call to the background at 180 s, although `timeout` was 600000. The batches below keep each call under 150 s.
- **Inference:** `Advance` is the first class in name order, so DW-74's red first run did not inherit state from an earlier class. The cause is more likely a condition of the fresh instance than a leak between tests. The clean start's sentence names it if it recurs.

**Decided in-stage (small, reversible, inside this story):**
1. Reply shapes: `{run, game: {season, day, date}}`, and for advance also `events: [{id, kind}]`. Keys may be added; `/state` (2.5) owns `phase`.
2. An unexpected error answers with the existing `500` text and no detail. Where the detail is kept waits for DW-68 (`Engine.Log`, with the owner). This is the safe default.
3. The turn is taken in `Turn`, the routes' entry, not inside `Reset`/`Advance`. The installer and tests call the engine directly in one process. Turn waits 5 s, longer than an advance (≤ 2 s) and a reset (≤ 1 s).
4. The `reset-in-progress` guard sits in `Turn` for every action but `newgame`, so a later route inherits it. For advance it runs before the engine's own identical check.
5. Grants are column-level where the engine writes one column (measured to work).
6. Test-only product routes go through `GatewayOpenDouble`, rather than widening the game's allowlist (least privilege).
7. Engine access is ensured in `StepWebApps`, the step that makes the player role. `SC_Data.RushEvent` exists by then, and the `Web:` lines stay unchanged.

**Lead rulings (2026-12-04, unattended, veto window — inbox U-22):** accepted as planned: P1 (`OcuRushEngine` per-call role and application); the AD-13 and AD-5 readings as compliance with no AD text change — recorded instead as the spine's new Conventions row "Player-request privileges"; the second lock `^OcuRush.Lock("turn")` (Concurrency row updated, "locks" in Engine state); the public texts and `docs/api.md`. The batched full-suite verification is accepted (the harness backgrounds foreground calls past 180 s).

**For the lead's ruling (veto window; planned in full, recommended as written):**
- **Privileges (DW-39):** recommended P1 as measured: role and application `OcuRushEngine`, with the resources and grant list in Boundaries, added only inside `Turn.Serve` for that one call. `OcuRushPlayer` keeps `%DB_SC:R` and gains neither credential access nor standing write access. Alternatives:
  - P2, widening `OcuRushPlayer` to `%DB_SC:RW` and the same grants, is simpler, but every request, file serving included, could then write;
  - P3, the engine in a production host, is unmeasured, and a message send itself writes the SC database.
- **AD-13 reading (comply):** "one application role ... holding only the resources the engine needs" stays true, since the application's one role is `OcuRushPlayer`, and the engine's write access is a per-call grant built like the credential read's. Suggested Rule 20 sentence: "The engine's writes for a player request are granted for that call only, through the privileged routine application `OcuRushEngine` (`OcuRush.Engine.Turn`), whose role holds `%DB_SC:RW` and listed SQL privileges and no credential access."
- **AD-5 reading (comply, DW-58):** `POST /game` is AD-5's "new game = reset", the recovery itself, not a mutating call made during a reset. Suggested parenthetical: "(mutating calls other than a new game answer 409 reset-in-progress)".
- **Concurrency convention:** a second lock, `^OcuRush.Lock("turn")` through `OcuRush.Engine.TurnLock`, serializes the engine work of player requests. It may be held across REST calls. It is always taken before the world lock, never under it. Suggested row text accordingly; "lock" becomes "locks" in "Engine state".
- **Public text:** `BUSYTEXT`, `RESETTEXT`, the allowlist refusal sentence and `docs/api.md`. The engine's refusal texts were ruled in U-21.

**Ledger (Rule 17):**
- DW-39: addressed (AC 3; matrix rows 6-7; P1 for the ruling above).
- DW-43: addressed (AC 4; matrix row 9).
- DW-58: addressed (AC 1; matrix row 4).
- DW-69: addressed (AC 5; matrix row 5). `MarkOpen` stays a no-op when the game moved on, as 2.4c pinned. Through `Turn` no reset can start during phase 2. `MarkFailed` needs no run check: a scene id carries its run, and a reset deletes the scenes.
- DW-74: addressed (AC 7; Verification `(once)` three fresh runs). If a run is red, the printed sentence names the cause, and the implement stage fixes it in this story when it is in a test's start or teardown, or in the engine. A cause outside that reach halts `blocked` with the text.

**Integration ACs (Rule 1):** AC 8. `Engine.Turn` is new, and its first consumer is `Api.Game` in this story.

**Consumed-by:**
- 2.5: `GET /state` goes through `Turn` (a read action that still holds the role, because `Settle` writes);
- 2.6: `POST /scenes/<id>/choice` goes through `Turn`, inheriting the guard and the turn, and calls `Advance.Raise` first while the day is `raising` (AD-2);
- 3.2: `GET /lots/next` needs the role for its call-log row, but not the turn;
- 3.3: a world write on the advance path adds its grant to `ENGINEGRANTS`, and its route test shows it;
- 4.2: the seat routes and the handover reset go through `Turn` (a `reset` action) and add the `423` check;
- 8.2: start-up calls `NewGame` directly, as a system job.

**Consumes:** `Engine.Reset` (`NewGame`, `InProgress`, `Run`), `Engine.Advance.Advance`, `Engine.WorldLock`, `Store.Game`, `Product.Security` (`EnsureRoleInSys`, `EnsureApplicationInSys`, `RoleResources`, `WebApplication`, `DeleteTestApplication`), `Test.GameCase`, `Test.ResetDouble`, `Test.ServiceUser` (`PROBEAPP`, the probe pattern), `Test.WorldLock` (the holder), `Test.PlayerProbe`.

**Extend, don't copy (Rule 2):**
- `TurnLock` extends `WorldLock` (the parameters are the only difference);
- `EnsureRoutineApplication` serves both privileged applications, and `CredentialRoutine` goes;
- `EngineAccessState` and `DriftEngineAccess` follow `KpiRoleState`/`CredentialAccessState` and `DriftCredentialAccess`;
- the grants follow `EnsureKpiListingAccess`;
- `GatewayOpenDouble` follows `GatewayDouble`;
- `Test.Routes` reuses `ProbeAnswer`'s request pattern, `Test.WorldLock`'s holder and `GameCase`;
- the lock release in `Test.Advance` moves up to `GameCase`;
- `Api.Game.Answer` reuses `Fail`.

**Size.** One implement pass, about 2.4c's size: two small engine classes, one route class change, security setup, the allowlist, one new test class with 7 tests and 5 tests elsewhere, about 12 mechanical test call-site edits, one shell script. No split is proposed: DW-74 is a priority the lead routed here, and the routes cannot be tested without DW-39.

## Verification

All commands run from `/Users/jbrandt/git/contests/contest-50/OcuRush`, each in the foreground with `timeout: 600000`, one test class or batch per call. At most two `ocr-*` projects exist at once. State-changing work runs only on `ocr-2-4d-*` stacks, never on the dev slot. A call this harness moves to the background is not left running: the batches below keep each call under 150 s.

**Commands:**
- (loop) `bash ci/stack.sh up 2-4d dev`. Expected: `project=ocr-2-4d-dev`. After a class change, `docker cp` the file and `$SYSTEM.OBJ.Load(<path>,"ck")`. After a `Product.Security` or `Installer` change, also run `##class(OcuRush.Install.Installer).StepWebApps("/opt/ocurush/","test")`.
- (loop) One class per call: `Routes`, `Gateway`, `WebApps`, `WorldLock`, `Reset`, `Boundary`, `Advance`, `Issues`, `ServiceUser`, `Clock`, `ProductMemberMap`, `CustomCubes`, `CustomObjects`, `SeasonActivation`, each under `OcuRush.Test.`. Use `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:OcuRush.Test.<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-2-4d-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'`. Expected: each method `passed`.
- (once) Host-side real HTTP against `ocr-2-4d-dev` (`web=` port):
  - `curl -s -X POST http://127.0.0.1:<port>/ocurush/api/game` → `200`, day 0;
  - `curl -s -X POST …/ocurush/api/day/advance` → `200`, day 1;
  - the same again → `409` with `"code":"day-in-play"`;
  - `curl -s …/ocurush/api/health` → `200`.
- (once) `bash ci/stack.sh down ocr-2-4d-dev`. Then, each in its own call, `OCR_STORY_KEY=2-4d bash ci/gate.sh shell` and `… install`. Expected: `PASS`.
- (once) DW-74 and the unit gate, three fresh full runs `k` = 1, 2, 3. For each run:
  1. `bash ci/stack.sh up 2-4d f<k>`;
  2. four calls, `OCR_UNIT_STACK=ocr-2-4d-f<k> OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh`, with:
     - B1 `Advance AdvanceRule Boundary Clock ContentLoader ContentReaders ContentVocabulary CubeBuild`;
     - B2 `CustomCubes CustomObjects Gateway`;
     - B3 `Generator Installer Issues Kit ProductMemberMap Production Reset ResetRegistry Routes SeasonActivation ServiceUser`;
     - B4 `WebApps World WorldLock WorldPlan WorldRule`;
  3. `bash ci/stack.sh down ocr-2-4d-f<k>`.

  Expected: every batch passes, and the declared counts sum to 245. On a harness whose cap is 600 s, `OCR_STORY_KEY=2-4d-f<k> bash ci/unit-test.sh` (measured 252 s before this story) is the same check. Record each run's result and any printed `FAIL` text here.
- (once) Failure text: add a failing `Do $$$AssertTrue(0, "dw74 probe")` to a scratch copy of `Test.WorldRule`, load it into a stack, and run `OCR_UNIT_STACK=… OCR_UNIT_CLASSES='WorldRule' bash ci/unit-test.sh`. Expected: a `FAIL OcuRush.Test.WorldRule.<method>: AssertTrue dw74 probe` line, and exit 1. Load the repo file again.
- (once) Planned mutations (Rule 19). Load each from a scratchpad copy, observe red, load the repo file again, and confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation:`:
  - AC 1: `Turn` guarding `newgame` too → `TestNewGameRouteRecoversAStoppedReset` red;
  - AC 2: `Api.Game` answering a refusal with `200` → `TestAdvanceRouteRefusesADayInPlay` red;
  - AC 3:
    - `AddRoles` removed from `Turn.Serve` → `TestAdvanceRouteRaisesTheDaysIssue` red (`500`, `<PROTECT>`);
    - `New $ROLES` removed → `TestARouteWritesThroughTheEngineForThatCallOnly` red;
    - `%DB_SCSECONDARY:R` added to `ENGINERESOURCES` → `TestTheEngineRoleHoldsOnlyItsListedAccess` red;
  - AC 4: the route check removed from `Refusal` → `TestRestSendsOnlyTheListedRoutes` red;
  - AC 5: `TurnLock.Take` skipped in `Turn` → `TestRoutesWaitTheirTurn` red;
  - AC 6: `Answer` putting the status text in `message` → `TestAnUnexpectedErrorIsAPlainServerError` red;
  - AC 7: `Unclean()` without the game-status check → `TestAnUncleanStartIsNamed` red;
  - AC 9:
    - a `TurnLock` take in `Engine.Advance` → `Test.Reset:TestNoCallToTheProductRunsUnderTheWorldLock` red;
    - an `AddRoles` call in `Api.Game` → `Test.Boundary:TestOnlyTheCredentialReadAndTheEngineTurnAddARole` red.

**Shared surfaces:**
- `Gateway.Refusal` (every test that sends an off-list path);
- `WorldLock`'s texts and parameters (`Test.WorldLock`);
- `Test.WorldLock`'s holder, now class methods;
- `GameCase`'s start and teardown (every game test);
- `Test.Boundary`'s role-adder list;
- `Test.Reset`'s lock scan;
- `Test.Clock`'s `Allowed`;
- `ServiceUser`'s credential application (`Test.ServiceUser:CheckCredentialAccess`);
- `StepWebApps`' output (`ci/install-test.sh:139`, `Test.WebApps:TestStepsReportUnchanged`);
- the call log;
- the declared `Test*` count.

The implement stage searches `src/OcuRush/Test`, `ci/` and `tests/` for each and updates every assertion of the old shape. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-4d-*`.
- `git ls-files '*.csv'` lists nothing new.
- `OcuRushPlayer` on a fresh stack: `Security.RoleResources("OcuRushPlayer")` = `%DB_SC:R`.

**Results (implement pass, 2026-12-04):**
- Loop, on `ocr-2-4d-dev`: every class named above passed, and so did `Test.WorldRule` after the failure-text probe (the repo file was loaded again).
- Host-side real HTTP on `ocr-2-4d-dev`: `POST /game` 200 day 0; `POST /day/advance` 200 day 1 (906 ms cold) with `OCR-<run>-D1-expiry-1`; the same again 409 `day-in-play`; `GET /health` 200. A `POST` to an unknown path and a `GET /game` answer 405 and 404 with the plain texts.
- Gates: `OCR_STORY_KEY=2-4d bash ci/gate.sh shell` PASS (33 passed); `install` PASS; `unit` PASS with `unit: 245 passed, 0 failed, 245 declared` in one full run.
- DW-74, three fresh stacks `ocr-2-4d-f1`, `-f2`, `-f3`, each with the four batches (63, 30, 113 and 39 passed, 245 in all): every batch passed on every stack, and no `FAIL` line was printed.
- Failure text: with `$$$AssertTrue(0, "dw74 probe")` in a scratch copy of `Test.WorldRule` the run printed `FAIL OcuRush.Test.WorldRule.TestGoodLotsComeInExpiryOrder: AssertTrue dw74 probe` and exited 1.
- Every mutation below was loaded from a scratchpad copy, never written into the tree; the tree was byte-identical before and after (`git status --short` and the md5 of the six mutated files unchanged), and the repo file was loaded again each time.

**Mutations (Rule 19):**
- mutation: AC 1 `Turn` guarding `newgame` too (`If ##class(OcuRush.Engine.Reset).InProgress()` with no action test) -> `Test.Routes:TestNewGameRouteRecoversAStoppedReset` red (the new game was refused, so the reset stayed in progress).
- mutation: AC 2 `Api.Game.Answer` answering a refusal with `..#HTTP200OK` -> `Test.Routes:TestAdvanceRouteRefusesADayInPlay` red (also `TestNewGameRouteRecoversAStoppedReset` and `TestRoutesWaitTheirTurn`).
- mutation: AC 3 `AddRoles` removed from `Turn.Serve` -> `Test.Routes:TestAdvanceRouteRaisesTheDaysIssue` red (no 200; the probe's `ok` was 0).
- mutation: AC 3 `New $ROLES` removed from `Turn.Serve` -> `Test.Routes:TestARouteWritesThroughTheEngineForThatCallOnly` red (roles after differ from roles before, and the request can write `%DB_SC` after).
- mutation: AC 3 `%DB_SCSECONDARY:R` added to `ENGINERESOURCES` -> `Test.WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` red (and `TestEnsureEngineAccessRepairsDrift`); the role it widened on the stack was put back by `StepWebApps` with the repo class.
- mutation: AC 4 the route check (`OnRoute`) removed from `Gateway.Refusal` -> `Test.Gateway:TestRestSendsOnlyTheListedRoutes` red (the unlisted routes reached the credential read).
- mutation: AC 5 `TurnLock.Take` skipped in `Turn.Serve` -> `Test.Routes:TestRoutesWaitTheirTurn` red (no `busy`, 203 ms instead of 5 s).
- mutation: AC 6 `Api.Game.Answer` putting the status text in `message` -> `Test.Routes:TestAnUnexpectedErrorIsAPlainServerError` red.
- mutation: AC 7 `GameCase.Unclean` without the game-status check -> `Test.Reset:TestAnUncleanStartIsNamed` red.
- mutation: AC 9 a `TurnLock.Take` in `Engine.Advance.Commit` -> `Test.Reset:TestNoCallToTheProductRunsUnderTheWorldLock` red (two assertions).
- mutation: AC 9 an `AddRoles` call in `Api.Game.NewGame` -> `Test.Boundary:TestOnlyTheCredentialReadAndTheEngineTurnAddARole` red.

**Mutations added in the review pass (Rule 19; each loaded from a scratchpad copy on a throwaway `ocr-2-4d-rv` stack, red observed, the repo file loaded again, the tree unchanged):**
- mutation: AC 5 (the turn given back on every path) `Turn.Serve` releasing only when the status is OK -> `Test.Routes:TestAdvanceRouteRefusesADayInPlay`, `TestNewGameRouteRecoversAStoppedReset` and `TestAnUnexpectedErrorIsAPlainServerError` red (the first version of these assertions read the lock table after the HTTP request, which could not fail because a web request frees its locks when it ends; they now call `Turn` in the test process).
- mutation: AC 5 (the turn is a lock of its own) `TurnLock.NAME` set to the world lock's name -> `Test.WorldLock:TestTheTurnIsALockOfItsOwn` red.
- mutation: AC 7 `GameCase.OnBeforeOneTest` without `ReleaseLocks()` -> `Test.Reset:TestAnUncleanStartIsNamed` red (locks still held).
- mutation: AC 7 `GameCase.OnBeforeOneTest` without the `Unclean()` check -> `Test.Reset:TestAnUncleanStartIsNamed` red.
- mutation: AC 3 (repair) `EnsureEngineAccess` with an empty grant loop -> `Test.WebApps:TestEnsureEngineAccessRepairsDrift` red (the revoked `INSERT` on the event table stays revoked).
- mutation: AC 8 `Turn.Serve` answering an advance without calling `Advance.Advance` -> `Test.Routes:TestAdvanceRouteRaisesTheDaysIssue` red (day, event, issue and call log rows).
- Failure text for a method error: a scratch `Test.WorldRule` method with `Set tX = 1 / 0` printed `FAIL OcuRush.Test.WorldRule.TestGoodLotsComeInExpiryOrder: ... <DIVIDE>` and exited 1; the repo file was loaded again.
- After the patches: the four batches (63, 30, 113 and 39 passed, 245 declared) passed on a fresh `ocr-2-4d-fin` stack, and `gate.sh shell` printed PASS (33 passed). No `ocr-2-4d-*` resource remains.

**QA pass (2026-12-04, throwaway `ocr-2-4d-qa`, removed; the dev slot was not used).** Gaps found by walking `docs/api.md`, the ACs and the matrix row by row, and closed:
- `src/OcuRush/Test/Routes.cls` (changed `(QA)`): `Request` takes an optional JSON body and returns the `Set-Cookie` header; new `Test*`: `TestOtherMethodsAndPathsAreRefusedPlainly` (404 `not-found` for a `GET` to a route's path, 405 `method-not-allowed` for another method, exact words, nothing changes), `TestTheRoutesReadNoBodyAndSetNoCookie` (a body that does not parse is answered as none; no cookie on 200 or 409), `TestTheOtherRefusalsOfAnAdvanceKeepTheirWords` (`season-over` and `no-game` over HTTP with their words; the `game-moved-on` words through phase 1, which no single request can reach), `TestRouteCallsGiveThePlayerRoleNothing` (AC 3: after a new game and an advance over HTTP the player role holds `%DB_SC:R` and no SQL privilege, the engine role, application and privileges are unchanged, `/ocurush/api` still matches `:OcuRushPlayer`). Declared `Test*` count 245 to 249.
- `tests/ci/unit-test.test.sh` (new `(QA)`; run by `gate.sh shell`, no Docker): `ci/unit-test.sh` against a stub docker, 11 checks: one `RunTest` per class in the given order with the declared count of those files, the whole suite in one `RunTest`, an `OCR_UNIT_STACK` neither started nor removed, a red run printing each failure once as `FAIL ...` from the second session with the run's mark and exiting 1, a short run, a missing `MARK` line, a session that cannot start, and the refusals (class not a test file or a path, stack not an `ocr-*` name, stack not running) before any docker call. This closes AC 7's second sentence, which had only the recorded probes.
- Pinned already, nothing added: `GET /health` 200 body, no cookie, `GET` unknown path 404 and `POST /health` 405 (`ci/install-test.sh`, lines 330-349); every route AC (1-6, 8) by `Test.Routes`; the allowlist rows of the matrix by `Test.Gateway:TestRestSendsOnlyTheListedRoutes`; AC 9 by the static tests.
- Not testable with the shipped season, so not pinned: `docs/api.md` says `events` "is empty on a day with no event", but every day of `fixture-3day` has one event and `Turn` has no hook to plan a day with none (the empty array is the reply's initial value in `Turn.Serve`).

**QA mutations (Rule 19; a scratchpad copy loaded into `ocr-2-4d-qa`, red observed, the repo file loaded again and byte-identical; for `ci/unit-test.sh` the file was edited in place and restored from a copy, `cmp` identical):**
- mutation: `Api.Game` UrlMap with `GET /game` routed to `NewGame` -> `Test.Routes:TestOtherMethodsAndPathsAreRefusedPlainly` red (a GET started a game: 200 instead of 404, state changed).
- mutation: `Api.Game` `UseSession` 1 -> `Test.Routes:TestTheRoutesReadNoBodyAndSetNoCookie` red (three cookie assertions; no other test red).
- mutation: `Api.Game.NewGame` parsing `%request.Content` -> `Test.Routes:TestTheRoutesReadNoBodyAndSetNoCookie` red (a body that does not parse gave 500).
- mutation: `Engine.Advance` words of `season-over`, of `no-game` and of `game-moved-on` each shortened (three loads) -> `Test.Routes:TestTheOtherRefusalsOfAnAdvanceKeepTheirWords` red each time.
- mutation: `GRANT SELECT ON SC_Data.Issue TO OcuRushPlayer` (revoked after; the role's privileges read empty again) -> `Test.WebApps:TestPlayerRoleHoldsOnlyTheListedResources` red ("the player role holds no SQL privilege"; the code review moved this check there from `Test.Routes`, whose test of it was removed). The player's `MatchRoles` drifted to "" is pinned by `Test.WebApps:TestApiApplication`.
- mutation: `ci/unit-test.sh` red branch without `print_failures` -> `tests/ci/unit-test.test.sh` two checks red (the red run and the missing `MARK` line).
- mutation: `ci/unit-test.sh` cleanup removing the external stack too -> `tests/ci/unit-test.test.sh` three checks red (the stack neither started nor removed, and the two refusals that must call no docker).
- After the pass: `Test.Routes` (11 of 11), `Test.Clock`, `Test.Boundary` and `Test.Reset` passed on `ocr-2-4d-qa`; `tests/ci/unit-test.test.sh` 11 passed, `repo.test.sh` and `gate.test.sh` passed. No `ocr-2-4d-*` resource remains.

**Code review pass (2026-12-04, throwaway `ocr-2-4d-cr`, IRIS 2026.1 Build 234U, port 127.0.0.1 only, removed; the dev slot was not used).** The review's patched classes were copied into the stack and compiled (`ckb`); every mutation below was loaded from a scratchpad copy, red observed, the repo file loaded again (container sources md5-identical to the tree after); the two `ci/unit-test.sh` mutations were edited in place and restored from a scratchpad copy (`cmp` identical).
- Full suite on the final tree, the four batches in order: 63, 30, 116 and 39 passed, 248 of 248 declared (QA's 249, less the removed `Test.Routes:TestRouteCallsGiveThePlayerRoleNothing`). `OCR_STORY_KEY=2-4d bash ci/gate.sh shell` PASS (`unit-test.test.sh` 13 passed), run after the stack was removed.
- Measured over HTTP through the probe application: a new game refused `busy` and one that failed (no active season) each left the request's roles `OcuRushPlayer` before and after, with no write access and no credential access after. `OPTIONS` answers 401 with no body and `HEAD` 405 with no body; `PATCH /game`, `PATCH /nosuch`, `DELETE /health` and `PUT /day/advance` answer 405, and `GET /` 404, each with the plain JSON body.
- mutation: AC 7 (a world lock held by another process) `GameCase.OnBeforeOneTest`'s reset-failure branch without the `Unclean()` sentence -> `Test.Reset:TestAnUncleanStartIsNamed` red (the text stops at the reset's failure; no owner).
- mutation: AC 4 (the shape check under the allowlist) `|| (path [ "..")` removed from `Gateway.Refusal` -> `Test.Gateway:TestRestSendsOnlyTheListedRoutes` red (three listed-shape paths reached the credential read).
- mutation: AC 3 (the refusal path) `New $ROLES` removed from `Turn.Serve` -> `Test.Routes:TestRoutesWaitTheirTurn` red (roles after `OcuRushEngine,OcuRushPlayer`, write access after).
- mutation: AC 1 `Turn.Serve` calling `Reset.Reset()` for `newgame` -> `Test.Routes:TestNewGameRouteStartsTheNextRun` red (the run is not one higher).
- mutation: AC 3 (player role) the `GRANT` line above -> `Test.WebApps:TestPlayerRoleHoldsOnlyTheListedResources` red.
- mutation: AC 9 (clock) a `$ZHorolog` read in `Turn.Serve` -> `Test.Clock:TestNoClassReadsTheClockOutsideTheAllowedUses` red.
- mutation: AC 9 (the turn under the world lock) `If 0 Do ##class(OcuRush.Engine.Turn).Advance(.r)` inside `Engine.Advance.Commit`'s world-lock region -> `Test.Reset:TestNoCallToTheProductRunsUnderTheWorldLock` red (before this review the scan matched only `TurnLock` text).
- mutation: AC 7 (failure text) `ci/unit-test.sh` without the empty-listing notice -> `tests/ci/unit-test.test.sh` "a red run whose second session gives no FAIL line says so" red; its cleanup on the old `[ -z "$EXTERNAL" ]` test -> "without OCR_UNIT_STACK, a refusal before the stack is started calls no docker and removes no stack" red.
- `Test.ProductMemberMap` is named in AC 9 as a static run with no clause of its own (the map is a floor for moved members); no mutation applies to it.

**Implementation notes for review:**
- `GatewayLogDouble`'s case in `TestRestWithoutItsCallLogRowIsAnError` sends `GET /api/SC/scdata/v1/nosuchapi`, not `.../issues/<new uid>`: the product's 404 for an issue holds `[<uid>]`, and `GetOneStatusText` cuts a status text at that bracket, so the "not written either" assertion could not see its own text. The assertions are the same.
- `TestRestSendsOnlyTheListedRoutes` sends through `Test.GatewayNoCredential`, so a listed route stops at the credential read and an unlisted one at the refusal, with no request sent. Through a port with no listener each of the 15 listed pairs took about 15 s, which made the class run for minutes.
- `Gateway` also defines the private helpers `SegmentsFit` and `QueryFits` next to `Routes` and `OnRoute` (`Test.Gateway:TestTheGatewayKeepsOnlyItsOwnMembers` lists all four); `{uid}` never matches the single segment ".".
- `EnsureEngineAccess` also reports `changed` when the role's SQL privileges differ before and after its grants; `Product.Security` holds the private `EnginePrivileges` for that and for `EngineAccessState`.
- `Test.ProductMemberMap` lost its `CredentialRoutine` entry (56 methods); `Test.Reset` has an `OnAfterOneTest` that stops the lock holder.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** `POST /ocurush/api/game` and `POST /ocurush/api/day/advance` work over real HTTP with no credentials. `OcuRush.Engine.Turn` adds the role `OcuRushEngine` for each call only (privileged routine application, `New $ROLES`), takes the new turn lock `OcuRush.Engine.TurnLock` (5 s, `busy` on timeout) and guards `reset-in-progress` for every action but a new game. `Gateway.Refusal` refuses any method and path pair not on `ROUTES`. Game tests start from a reset and fail with the `Unclean()` sentence; `ci/unit-test.sh` prints each failure and takes `OCR_UNIT_CLASSES` and `OCR_UNIT_STACK`. `docs/api.md` and the platform facts are written.

**Files changed.**
- `src/OcuRush/Engine/Turn.cls` (new), `Engine/TurnLock.cls` (new), `Engine/WorldLock.cls` (parameterized), `Engine/Reset.cls` (doc): the elevated, serialized entry and its lock.
- `src/OcuRush/Api/Game.cls`: the two routes, `Answer`, `SERVERTEXT`.
- `src/OcuRush/Product/Security.cls`, `Product/ServiceUser.cls`, `Install/Installer.cls`: engine role, application and grants; shared `EnsureRoutineApplication`; `StepWebApps` ensures the engine access.
- `src/OcuRush/Product/Gateway.cls`: the allowlist (`ROUTES`, `Routes`, `OnRoute`, `SegmentsFit`, `QueryFits`).
- `src/OcuRush/Test/Routes.cls` (new), `Test/GatewayOpenDouble.cls` (new), and changed `GameCase`, `Gateway`, `WebApps`, `WorldLock`, `Reset`, `Boundary`, `Clock`, `PlayerProbe`, `ProductMemberMap`, `Advance` and the call sites of the open double in `Issues`, `CustomCubes`, `CustomObjects`, `SeasonActivation`.
- `ci/unit-test.sh`, `docs/api.md` (new), `docs/handoff/platform-facts.md`.

**Review.** 31 findings from four layers (high 0, medium 4, low 26, false 1). Patched: the unpinned `OnBeforeOneTest`, the unrepaired revoked privilege, the unpinned release of the turn on refusal and failure paths (and the in-test assertion that could not fail), the 404/405, reset and 409 wording of `docs/api.md`, the `ROUTES` doc, a silent `print_failures`, and six missing `mutation:` lines. Deferred: none. Rejected with reasons are in the Review Triage Log.

**Follow-up review recommended: true** (four medium findings patched in one pass). The unverified risk: the new `Test.Reset` assertions call `GameCase.OnBeforeOneTest` from inside a test, and the new `Test.Routes` assertions call `Turn` in the test process; a reviewer should confirm neither leaves a lock or transaction behind for a later test (both passed with the whole suite, 245 of 245, on a fresh stack).

**Verification.** Three fresh full runs on `ocr-2-4d-f1` to `-f3` (four batches each, 245 in all) and, after the patches, one more on `ocr-2-4d-fin`: every batch passed and no `FAIL` line was printed. `gate.sh shell` PASS (33 passed); `gate.sh install` and `unit` PASS in the implement pass. Host-side curl: game 200, advance 200, repeat 409 `day-in-play`, health 200. Every planned and added mutation went red. The dev slot was not used; no `ocr-2-4d-*` resource remains.

**Residual risks.** The wait of 5 s for `busy` and the 2 s advance bound are wall-clock assertions. `EnsureEngineAccess` adds grants and does not revoke extras. A 500 leaves no log until DW-68.
