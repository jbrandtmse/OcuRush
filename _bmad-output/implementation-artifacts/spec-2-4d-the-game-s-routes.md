---
title: "Story 2.4d: The game's routes"
type: 'feature'
created: '2026-12-04'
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

## Spec Change Log

## Review Triage Log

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

## Auto Run Result

Status: ready-for-dev
Blocking condition: none

Planned only (halt after planning). Measured on the throwaway `ocr-2-4d-measure` (removed); a fresh full unit run on `ocr-2-4d-plan-unit` (removed) passed 233 of 233 in 252 s. The dev slot was not used. Veto-window items for the lead's ruling are listed under Design Notes: DW-39 privileges (P1 recommended), the AD-13 and AD-5 readings, the turn lock in the Concurrency convention, and the new public texts.
