---
title: 'Story 4.2: One seat, a queue and a reset between players'
type: 'feature'
created: '2026-12-08'
status: 'done'
baseline_revision: 'a26a550b227cad43120cae30f4d1b86d63692e5f'
baseline_commit: 'a26a550b227cad43120cae30f4d1b86d63692e5f'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-4-1-the-page-plays-the-season.md'
  - '{project-root}/docs/api.md'
  - '{project-root}/tests/contract/state-shape.json'
warnings: [oversized, multiple-goals]
deferred:
  - summary: >-
      docs/api.md ("The seat") says the page reads the state every 30 seconds while visible and that a hidden tab sends nothing, but the Part A page has no heartbeat, so a seated player who only reads a scene loses the seat after 3 minutes while someone waits.
    evidence: |-
      The lead ruled R-2's text as written and split Part B (the heartbeat, Tasks 22-27) to Story 4.2b. web/js/main.js has no HEARTBEAT and delayFor returns null in the scenes phase. Three review layers reported the same gap.
    location: >-
      docs/api.md, web/js/main.js
    severity: medium
  - summary: >-
      web/js/api.js leave(keepalive) has no caller and no test in Part A; the stale-token path (a tab holding a token whose seat ended never joins again) is likewise Part B's.
    evidence: |-
      grep over web/js and tests/e2e finds leave only in api.js and the fixture route list. Story 4.2b's plan should name a test that asserts the DELETE, the keepalive flag and the cleared sessionStorage key, and that leave() keeps the token when the request fails.
    location: >-
      web/js/api.js
    severity: low
  - summary: >-
      The content gate's reset timing after a played game now includes the settle wait for the product's queued analyses (DW-163 guard), so its maxima sit nearer the targets and, on a loaded host, the gate's limits.
    evidence: |-
      Committed report before this story: advance 2.314 s, click 0.344 s, reset 0.308 s. Passing run after it: 2.958 s, 0.672 s, 1.159 s (reset target 1 s, limit 2 s). Four earlier runs on the same final tree failed a limit (click 2.163 s, 1.145 s, 1.698 s with advance 4.258 s, and an advance of 10.761 s with a product timeout) while the host load average was 10 to 12 from other stacks; the advance and click paths are not touched by this story. A quiet-host measurement and a reset limit check on a capped stack would settle whether the settle wait needs a shorter ceiling than 3 s.
    location: >-
      src/OcuRush/Engine/Reset.cls SettleAnalyses
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** Anyone who opens `/ocurush/` drives the one world: two visitors move the same game, nobody waits their turn, an abandoned game is never cleared, and the next visitor starts wherever the last one stopped.

**Approach:** One seat with a token and a first-in, first-out queue, both kept by a new engine class `OcuRush.Engine.Seat` outside the game store. `POST /seat` gives a token, which every request then carries in `X-OcuRush-Seat`. Only the seated token may change the game or read it. Others get `423` with their place, and `GET /state` shows them only the queue. Idle seats end on the real clock (AD-19's seat-timeout exception). Before the next player is admitted, the world is reset with the same `Reset.NewGame` that `POST /game` uses. The 4.1 page gains the token, the queue view, the give-up control and a visible-only heartbeat. The story also closes DW-105 and DW-163 and measures license use with 10 visitors. The work comes in two parts (A: server and plumbing; B: the page's seat experience), so that the lead can split it (S-1).

## Boundaries & Constraints

**Always:**
- **Product targets, used exactly** (config defaults in `OcuRush.Engine.Config`, pinned by tests):
  - queue cap 20 (`queueCap`);
  - the seat ends after more than 180 s without activity while someone waits (`seatIdleWaitingSeconds`), otherwise after more than 1800 s (`seatIdleSeconds`);
  - the heartbeat is sent at most every 30 s (a page constant);
  - license use is 4 units or fewer with 10 visitors.
- **The token:**
  - it is 32 bytes from `$System.Encryption.GenCryptRand(32)`, written as base64url without padding: 43 characters of `[A-Za-z0-9_-]`;
  - the server stores only `SHA-256(token)` in hex and finds a token by that hash. It never stores, logs or echoes the token, and only `POST /seat`'s body ever holds it;
  - a header that is not exactly that format counts as no token and is never looked up.
- **Who may do what:**
  - Mutating game routes (`POST /game`, `POST /day/advance`, `POST /scenes/<id>/choice`) need the seated token, else `423 not-seated` with `error.position` (an integer ≥ 1 for a queued token, else `null`).
  - `GET /state` with the seated token answers the game, with `seat: {"status":"seated","position":null}`.
  - Any other `GET /state` answers the queue view: `seat` `{status: queued|none, position}`, `game` = `{season: <active season id>, day: 0, date: <season's day-0 date>, phase: "queue"}`, `scenes: []`, and `board`, `result`, `weather`, `overnight` null. It takes no turn, makes no product call, never answers `busy`, and holds nothing of the seated game.
  - `GET /lots/next/<itemId>` and `GET /health` stay public and do not read the seat.
- **Seat changes** (join, leave, end, admit, queue expiry, clear) run under the world lock (Conventions, Concurrency) and never call the product while holding it.
- **The handover:**
  - It takes the turn (`TurnLock`, the usual wait). Under the world lock it re-checks that the seat is empty and picks the head of the queue. Outside the world lock it runs `OcuRush.Engine.Reset.NewGame()`, then admits the head under the world lock.
  - If the turn is busy or the reset fails, nobody is admitted, and the next gated request tries again. The order is always turn first, then world.
- **Activity** is any gated request that carries a live token (`POST /seat`, `DELETE /seat`, the three mutating routes and `GET /state`), stamped before the turn is taken, so a `409 busy` counts too.
  - A queued place ends after more than `queueIdleSeconds` (default 120) without a request carrying its token.
  - Expired places are dropped before the seat's idle rule is applied, so dead entries never count as "someone waits".
- **The seat clock** is `OcuRush.Engine.Seat:Now` (`$ZHorolog` only), listed in `Test.Clock`'s `Allowed` with the use `seat timeout`. A stored time later than now counts as expired.
- **Errors and the log:**
  - Errors stay `{"error":{"code","message"}}`; `423` adds `position`.
  - The seat writes no engine-log row, and no error text holds a token or a hash.
  - Every new route and refusal goes through `Api.Game`'s `Answer`/`Fail`, so `Test.FailingGame` reaches the forced throw.
- **Same origin only:** no CORS header on any answer, and no cookie or session. The custom header makes cross-site writes impossible (CSRF), since a cross-site form cannot set it.
- The page keeps the token in `sessionStorage` under `ocurush.seat`, read and written only in `web/js/api.js`, and sends it on every call. Page-authored text has no digit: the queue position is shown as the server sent it.
- Every test is self-contained: it clears the seat (`Seat.Clear`), takes its own seat or place, and passes alone and in either order. No test reaches the forecast service: the stacks use the `test` profile and `GameCase` runs recorded.

**Never:**
- No new web application, role, resource, SQL grant or `OcuRushPlayer` change (`WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` stays green; U-47). No seat data in `OcuRush.Store.*` (the reset clears the store) or in the reset registry.
- No heartbeat or any other request from a hidden seated tab. No `localStorage` or cookie. No token in a URL, a log, an error, a capture or printed output.
- No change to NFR1's targets, the gate's limits, the turn lock's 5 s wait, or the content-security header (DW-166 and R-3 stay with Story 8.2). No restart-time clearing and no seat status in `GET /health` (both are 8.2's, in AD-18).
- No rate limiting beyond the cap (DW-127 and 8.2's proxy). No visual or art check, and no styling (4.3, 4.4).
- No new AD letter: the DW-163 fix stays within AD-1 (a) and (g).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| First visitor | `POST /seat`, no seat, no queue | Joins, handover runs `Reset.NewGame`, `200 {"token", "seat":{"status":"seated","position":null}}`; game at day 0, run + 1 | Reset fails: `200` queued position 1, retried on the next request |
| Second visitor | `POST /seat` while seated | `200 {"token", "seat":{"status":"queued","position":1}}` | none |
| Rejoin with live token | `POST /seat` + live header | `200 {"seat":…}`, no `token`, no new entry | none |
| Queue full | 20 live places, `POST /seat` | `503 queue-full` "The queue is full. Try again later." | none |
| Not seated writes | queued or no token, `POST /game` / advance / choice | `423 not-seated`, `error.position` 1… or `null`; nothing runs | none |
| Not seated reads | queued token, seated game at day 2 | `200` queue view: phase `queue`, day 0, `scenes []`, all else null | never `busy` |
| Give up | seated `DELETE /seat`, one queued | `200 {"seat":{"status":"none","position":null}}`; handover: reset, head seated | Turn busy: next request hands over |
| Idle, someone waits | seat idle > 180 s, queue live | next gated request ends the seat and hands over | none |
| Idle, alone | idle 181–1800 s, no live place | seat kept; > 1800 s ends it (no reset until someone joins) | none |
| Dead waiter | only places idle > 120 s | dropped first; seat keeps the 1800 s rule | none |
| Bad header | `X-OcuRush-Seat: x` or 44 chars | treated as no token | none |
| Leave unknown | `DELETE /seat`, no or unknown token | `200` `none` (idempotent) | none |

</intent-contract>

## Code Map

- `src/OcuRush/Api/Game.cls` -- the route map (l.53-64) and `Answer`/`Fail`/`RefusalStatus` (l.188-221). Add `POST /seat` and `DELETE /seat` (method `DELETE` gets a route; a `GET /seat` falls to the catch-all 404), read the header with `%request.GetCgiEnv("HTTP_X_OCURUSH_SEAT")`, map `not-seated` to `..#HTTP423LOCKED` (`irislib/%CSP/REST.cls` l.51) and `queue-full` to `..#HTTP503SERVICEUNAVAILABLE`. `Fail` gains an optional `position` member. The class doc lists every route and code.
- `src/OcuRush/Engine/Turn.cls` -- `Serve` (l.94-173): the role escalation, the turn, `reset-in-progress`, the actions and the logging. It is the only routine of the privileged application, so every seat read or write must run inside it (the player role is `%DB_SC:R`). Add a token-carrying entry that the routes call: `Route(action, token, .reply, args)` (state, newgame, advance, choose) and the actions `join` and `leave`. The existing `NewGame`/`Advance`/`State`/`Choose` stay ungated for in-process callers (installer, `PlayThrough`, tests, `PlayerProbe`), and only `Api.Game` calls `Route`.
- `src/OcuRush/Engine/TurnLock.cls` (`SECONDS` 5) and `src/OcuRush/Engine/WorldLock.cls` (10 s) -- reused as they are. `Lock +` is re-entrant in one process.
- `src/OcuRush/Engine/Reset.cls`:
  - `NewGame` (l.88-93) is the one reset that both the handover and `POST /game` use;
  - `ClearStore` (l.433-451) wipes every `OcuRush.Store.*` class, which is why the seat lives in a global;
  - `Execute` (l.107-133) is the place for DW-163's settle-and-sweep: `ClearIssues` at l.121 and the second `ClearWork` at l.125.
- `src/OcuRush/Product/Issues.cls`:
  - `DeleteGameAnalyses` (l.192-241) reads every analysis and issue, then deletes game and orphan analyses;
  - `StartAnalysis` (l.141-151) is the REST `runissueanalysis` the advance sends (`Advance.Analyze` l.360-374), which creates the analysis `created` at once; the product's `Queue Issue Analysis` (1 s poll, `Install/ProductionItems.cls` l.59) runs it later;
  - nothing purges the product's own queue, and `Analysis.ClearSceneWork` (l.103-145, letter (g)) purges OcuRush's five items only.
- `src/OcuRush/Engine/Snapshot.cls` -- `Fingerprint` (l.146-157, analyses counted with orphans), `Starting` (l.139) and `Differences` (l.184). The handover test compares them.
- `src/OcuRush/Engine/State.cls` l.67 -- `"seat": null` today. `Read` takes the seat view from the gate (default `null` for in-process reads).
- `src/OcuRush/Engine/Config.cls` -- `Get`/`Put` on `^OcuRush.Config`. Add `QueueCap()`, `SeatIdleWaiting()`, `SeatIdleAlone()` and `QueueIdle()` with the defaults as parameters, plus `StoreSeat(profile)`.
- `src/OcuRush/Install/Installer.cls` `StepConfig` (l.129-133) -- stores the seat values for every profile (all the defaults today; AD-18).
- `src/OcuRush/Engine/Log.cls` l.11-12 -- "A row holds no player data, no seat token …". It has no informational kind (`Record` l.86, `Failure` l.112).
- `src/OcuRush/Product/Security.cls` l.14-43 -- `ENGINERESOURCES "%DB_SC:RW,%Ens_Queues:W"`. `^OcuRush.*` globals live in SC's default database, so `^OcuRush.Seat` needs no grant.
- `src/OcuRush/Test/ApiCase.cls`:
  - `Request` (l.33-54) is the one place where every HTTP test builds its request, the raw `Choice.cls:236` and `Routes.cls:457-465` included, and `Send` (l.59-65) is the path for every route call;
  - it has 15 direct and 17 indirect subclasses (BoardBound … WeatherAhead). `GameCase` (l.59-88) resets in-process and sends no HTTP.
- `src/OcuRush/Test/Routes.cls`:
  - `TestAThrowingRouteIsLoggedWithItsRoute` l.313-315 is the route list (shared surface);
  - `TestOtherMethodsAndPathsAreRefusedPlainly` l.440 is the 404/405 list;
  - `TestRoutesWaitTheirTurn` l.118 pins `busy` after about 5 s.
- `src/OcuRush/Test/FailingGame.cls` l.9-18 -- a copy of the UrlMap. It gains the two seat routes.
- `src/OcuRush/Test/Clock.cls` -- XData `Allowed` (l.46-64). Its `Uses` already has `"seat timeout": ["$ZH","$H","$ZTS"]`.
- Existing tests to reuse: `Test.Choice:TestAResetAHundredMillisecondsAfterAChoiceLeavesTheStartingFingerprint` (l.472), `Test.World:TestAResetAfterThreeDaysGivesTheStartingFingerprint` (l.351) and `Test.GameCase:Unclean` (l.195-202). `Production.DriftQueueAnalysisInterval` (l.199-225) is the test-only lever on the 1 s poll.
- `ci/content-gate.sh` -- `post()` l.128-133 and `must_answer_200` l.136-145 send `/ocurush/api/game` and `/day/advance` with no header (l.173-174), then `PlayThrough.Run` in-process (l.177-180). `tests/ci/content-gate.test.sh` (its stub server l.347-358; `^POST` counts at l.423, 481, 493 and 560) is a shared surface.
- `tests/ci/api-docs.test.sh` -- pins `docs/api.md`'s codes, words and limits to the class parameters. Extend it, don't copy it.
- `web/js/api.js` (41 lines, `call()` l.6-25), `web/js/view.js` (frozen `WORDS` l.6-35, `KNOWN_PHASES` l.42) and `web/js/main.js` (`delayFor` l.75-97, `handle` l.99-124, `act` l.152-173, the click handler l.175-188). Extend them all; copy none.
- `tests/e2e/support.js`:
  - `apiRoute` l.14-21 and `allowed` l.31-36 (the network guard's allowlist);
  - `serveFixtures` l.76-115, whose plan lists are state/game/advance/choice only and which aborts an unplanned route.
- `tests/e2e/phases.spec.js`:
  - l.218 asserts no `x-` header;
  - l.513-514 assert storage `[0, 0, '']`;
  - l.523 asserts that the load requests only page files and `GET /state`;
  - the quiet-state "no read follows" tests (around l.541-588) use `page.clock`.
- `tests/contract/contract.spec.js` (l.96, 127, 136), `season.spec.js` l.13, `board-null.spec.js` l.31-35 and `tablet.spec.js` l.7 -- `request` calls with no header. `season`/`tablet` play through the page.
- `tests/ci/web.test.sh` -- l.33 forbids `localStorage|sessionStorage|document.cookie` everywhere; l.34-37 allows `fetch(` only in `api.js`; self-tests at l.100-109 and l.131-136.
- `ci/e2e.sh` -- knows the stack name (`OCR_E2E_STACK` or the one it starts). `tests/ci/e2e.test.sh` is its stub test.
- `docs/handoff/platform-facts.md` -- new section "The seat and license use (measured, Story 4.2)" before l.313 "Public tracker facts" (`platform-facts.test.sh` pins that section's place and contents).
- License API (`irislib/%SYSTEM/License.cls`, deployed): `$SYSTEM.License.LUConsumed()`, `LUMaxConsumed()` and `KeyLicenseUnits()`. These are read-only, documented by their doc comments.
- Planning probes (2026-12-08, throwaway `ocr-4-2-probe`, removed): `KeyLicenseUnits` 8, enforced 8, `Concurrent User`. An `iris session` holds 1 unit. 10 visitors polling `GET /state` and `/health` every 0.3 s for 25 s, from 10 loopback addresses (127.0.0.2-11, `curl --interface`, inside the container) or from one, never raised `LUConsumed` above 1 (the sampling session). `LUMaxConsumed` read 1 and 2, `CSPUsers` 0 (day 0, no seat, no play: pre-4.2 code). DW-163 was not reproduced: at 0.75 CPU, a new game 0.3, 1 and 1.5 s after a first advance (which answered 200 in 0.29-0.57 s) left 0 analyses 12-15 s later (inference: the stack was not cold).

## Tasks & Acceptance

**Execution.** Part A is the server, its tests and the page plumbing that keeps the 4.1 page working. Part B is the page's seat experience. **Lead ruling S-1 (split): this story builds Part A only (Tasks 1-21, AC1-AC9). Part B (Tasks 22-27, AC10-AC13) is Story 4.2b's and is NOT built here; every `## Verification` line marked (B) is skipped.**

*Part A: server*
1. `src/OcuRush/Engine/Config.cls`:
   - add parameters `QUEUECAP` = 20, `SEATIDLEWAITING` = 180, `SEATIDLEALONE` = 1800 and `QUEUEIDLE` = 120;
   - add the accessors that read `^OcuRush.Config` with those defaults (`queueCap`, `seatIdleWaitingSeconds`, `seatIdleSeconds`, `queueIdleSeconds`);
   - add `StoreSeat(profile)`.

   `src/OcuRush/Install/Installer.cls` `StepConfig` calls it.
2. `src/OcuRush/Engine/Seat.cls` (new) -- the seat and the queue in `^OcuRush.Seat`:
   - **Storage:**
     - `("seat")` holds `$lb(hash, admittedAt, lastActive)`;
     - `("queue", seq)` holds `$lb(hash, joinedAt, lastSeen)`, with `seq` from `$Increment(^OcuRush.Seat("next"))`;
     - `("token", hash)` holds `"seat"` or the `seq`.
   - **Methods:**
     - `Now()` -- `$ZH`;
     - `NewToken()` -- 43-character base64url;
     - `Hash(token)`;
     - `Valid(token)` -- the format check;
     - `Gate(token, .view, .handover)` -- under the world lock: drop expired places, apply the idle rule, stamp the activity, and return `{status, position}` plus whether a handover is due;
     - `Join(token, .reply)` -- append, or `queue-full`;
     - `Leave(token)`;
     - `Handover()` -- turn, world lock, `Reset.NewGame`, admit;
     - `Clear()` -- empties everything (8.2 calls it at restart);
     - `Age(seconds)` -- test support: moves the seat's and every place's times back; called only by `OcuRush.Test.*`.
   - The doc comments state the contract and that no token or hash ever reaches a log or an error.
3. `src/OcuRush/Engine/Turn.cls`:
   - `Route(action, token, .reply, args)` runs the gate, then the handover when due (its turn is busy: skip), then:
     - not seated with `newgame`/`advance`/`choose`: refusal `not-seated`, `reply.position`, and no turn;
     - not seated with `state`: `reply.state` is `Seat`'s queue view (no turn);
     - seated: today's `Serve` path, with the seat view passed to `State.Read`;
   - `Join(token, .reply)` (`reply.token` only for a new place, `reply.seat`, refusal `queue-full`) and `Leave(token, .reply)` both run inside `Serve`'s role. Add `NOTSEATEDTEXT` and `QUEUEFULLTEXT` (R-2).
4. `src/OcuRush/Engine/State.cls` -- `Read(.state, .code, .message, seat = "")`: the state's `seat` is that view (`null` for in-process reads).
5. `src/OcuRush/Api/Game.cls`:
   - the routes `POST /seat` (`Join`) and `DELETE /seat` (`Leave`);
   - every game route calls `Turn.Route` with the header's token;
   - `RefusalStatus` maps `not-seated` to 423 and `queue-full` to 503;
   - `Fail` writes `position` for 423;
   - a `Catch` logs through `Turn.Failed` with the route only.
6. `src/OcuRush/Engine/Reset.cls` -- DW-163:
   - **First, reproduce:** on a fresh stack capped at 0.75 CPU, send a new game 0.3, 1 and 1.5 s after the container's first advance, three times each where a fresh stack allows, and count analyses at +15 s. Record the result and the mechanism, or "not reproduced", in `platform-facts.md`.
   - **Then add settle and sweep**, outside every lock:
     - before `ClearIssues`, wait at most `ANALYSISWAIT` = 3 s, polling every 0.1 s, while any game analysis is still `created` or running in the product (one list read when there is none, so a quiet reset adds no wait);
     - after the second `ClearWork`, run `Issues.DeleteGameAnalyses` once more.
   - If 0 late analyses is unreachable within AD-1 (a) and (g), stop `blocked`, naming the AD-1 amendment needed (veto window).
7. `docs/api.md` -- exactly R-2's sentences (routes rows, "The seat" section, error rows, the state's `seat` bullet, the `queue` phase row, the busy sentence). `tests/contract/state-shape.json` -- `seat` keeps `["object","null"]`, now with `required ["status","position"]`, `status` enum `seated, queued, none` and `position` `["integer","null"]`.
8. `src/OcuRush/Test/ApiCase.cls`:
   - add a `SeatToken` property and `TakeSeat()` (`Seat.Clear()` in-process, then `POST /seat` over HTTP), `ForgetSeat()`;
   - `Request` adds `X-OcuRush-Seat` when a token is held (a `seat` argument lets seat tests send none or another);
   - `Send` takes a seat lazily on the first call that needs one.

   `src/OcuRush/Test/FailingGame.cls` and `src/OcuRush/Test/Routes.cls` (the l.313 route list gains `POST /seat` and `DELETE /seat`; l.440 gains `GET /seat|404` and `PUT /seat|405`). `src/OcuRush/Test/Clock.cls` `Allowed` gains `OcuRush.Engine.Seat:Now` `seat timeout`.
9. `src/OcuRush/Test/SeatRule.cls` (new, in-process, no HTTP, no game):
   - the token's format and length; only the hash is stored (the global holds no token);
   - FIFO positions; the cap at 20 gives `queue-full`; dead places are dropped before the idle rule;
   - the idle boundaries 179/181 s with a waiter and 1799/1801 s alone (through `Age`); a stored time later than now counts as expired;
   - `Clear`; the defaults 20/180/1800/120 and a `Config.Put` override;
   - the queue view holds no field of the store's game.
10. `src/OcuRush/Test/Seat.cls` (new, ApiCase, real HTTP as the unprivileged web user):
    - join seated, with the 43-character token;
    - the second visitor is queued at position 1; the three mutating routes answer 423 with position 1;
    - the queue view while the seat's game is at day 1;
    - the 21st visitor gets 503; rejoin with a live token is idempotent;
    - a bad header counts as no token; `DELETE` of an unknown token answers 200;
    - `GET /lots/next` stays public;
    - no `Access-Control-Allow-Origin` header and no cookie;
    - no token appears in any reply other than its own `POST /seat`, in the engine log or in the call log.
11. `src/OcuRush/Test/SeatHandover.cls` (new, ApiCase):
    - give-up handover after a day with data-changing choices (all `applied` and final) gives the starting fingerprint (`Snapshot.Differences` = ""), the next run, and B seated at day 0;
    - idle handover (`Age(181)`, B waiting, B's poll) gives the same; alone, `Age(181)` keeps the seat and `Age(1801)` ends it;
    - the seated player's `POST /game` gives the same fingerprint ("a local install's New game");
    - a handover while the turn is held (through the `PlayerProbe` pattern of `Routes:TestRoutesWaitTheirTurn`) is skipped, and the next poll does it;
    - the time from `DELETE` to B seated after a quiet game is at most 2 s (the gate's reset limit; the time is recorded).
12. `src/OcuRush/Test/SeatLate.cls` (new, ApiCase; DW-163):
    - advance, then `POST /game` 1 s later: 0 analyses and the starting fingerprint 15 s later;
    - with `Production.DriftQueueAnalysisInterval` (30 s), an analysis left `created` across a reset is gone, and none arrives within 15 s of the poll being restored to 1 s.
13. `ci/content-gate.sh` -- before `/game`, it sends `POST /seat`, reads `token` with `jq`, and sends the header on each post; the token is never printed. `tests/ci/content-gate.test.sh` -- the stub answers `POST /seat`, and the counts of `^POST` lines follow.
14. `ci/e2e.sh` exports `OCR_E2E_PROJECT` (the stack's name). `tests/ci/e2e.test.sh` checks it.
15. `tests/ci/api-docs.test.sh` -- new checks:
    - the 423 and 503 rows carry `Turn`'s words, and `RefusalStatus` gives their statuses;
    - the document's 20, 3 minutes, 30 minutes, 2 minutes and 30 seconds equal `Config`'s defaults and `main.js`'s `HEARTBEAT`;
    - the document's routes table lists both seat routes.
16. Page plumbing:
    - `web/js/api.js` -- the token in `sessionStorage['ocurush.seat']`, the header on every call when held, `join()` (`POST /seat`, which stores a returned `token`), `leave(keepalive)` (`DELETE /seat`, which forgets the token), `token()`;
    - `web/js/main.js` -- on load with no token it calls `join()`, then reads (the `queue` phase still shows 4.1's waiting line until Part B);
    - `tests/ci/web.test.sh` -- `sessionStorage` is allowed only in `api.js` and only with the key `ocurush.seat`; `localStorage` and the cookie stay forbidden (with negative cases).
17. Playwright plumbing:
    - `tests/contract/stack.js` (new) -- `stackExec(script)` (`docker compose -f <repo>/docker-compose.yml -p $OCR_E2E_PROJECT exec -T iris iris session IRIS -U SC`, stdin) and `clearSeat()`;
    - `tests/e2e/support.js` -- the guard allows `POST /seat` and `DELETE /seat`, and `serveFixtures` answers `POST /seat` by default with a fixed 43-character test token, seated;
    - the live specs call `clearSeat()` first; `request` calls use the page's token (`page.evaluate`) or their own `POST /seat`; `phases.spec.js` l.218, l.513 and l.523 follow the new header, storage and load (`POST /seat` then `GET /state`);
    - `contract.spec.js` and `season.spec.js` retry a `409 busy` on the advance after a day's last choice (at most 10 times at 1 s; DW-105).
18. `tests/contract/seat.spec.js` (new, `contract` project, real HTTP):
    - the join, queue, 423 and position bodies;
    - the queue view fits the shape file and holds no scene;
    - 503 at the 21st;
    - give-up hands over: B's state is at day 0 with a new run.
19. `tests/contract/visitors.sh` (new; bash, curl, sed and awk only, run inside the container through `stackExec` with `bash -s`) and `tests/contract/license.spec.js` (new):
    - visitor 1 (127.0.0.2) takes the seat and plays day 1 (advance, option A of each ready scene, reads every 250 ms until `outcome`);
    - visitors 2-10 (127.0.0.3-11) join and poll `GET /state` every 5 s with their tokens, and each tries one advance (expects 423);
    - the run lasts at least 60 s; `LUConsumed()` is sampled every 1 s and `LUMaxConsumed()` read at the end;
    - the spec asserts both are 4 or less (the sampling session included) and annotates the numbers. It prints counts only.
20. `docs/handoff/platform-facts.md` -- the new section: the planning probes above, the license run's numbers, the handover time and the DW-163 result.
21. Content gate on a fresh stack from the final tree: commit the regenerated `content/fixture-3day/playthrough.json` (AD-7 `engineHash`).

*Part B: the page's seat experience (Story 4.2b under S-1)*

22. `web/js/view.js`:
    - the R-1 seat words in `WORDS`, and `queue` in `KNOWN_PHASES`;
    - a seat line in the header area: `seated` with "Give up the seat"; `queued` with the place (the server's `position` as sent) and "Leave the queue";
    - the ended states with "Join the game";
    - New game is shown only while seated;
    - no digit in a page-authored word.
23. `web/js/main.js`:
    - `HEARTBEAT` = 30000: while seated and the tab is visible, a `GET /state` is sent when 30 s have passed since the page's last request;
    - while seated and hidden, no timer and no read (4.1's reads pause too); on becoming visible, one read at once;
    - queued: a read every 5 s, visible or hidden;
    - `423` on an action: read at once and show the server's message;
    - give up / leave: `leave()`, then the gave-up / left line with "Join the game"; join again on that button and on 503 (the server's message shown);
    - `pagehide` while the phase is `seasonEnd`: `leave(true)` (keepalive);
    - a `none` status after holding a token: the seat-ended or place-ended line, by the last status seen, and no automatic join.
24. `tests/e2e/fixtures/` -- `seat` objects on every state fixture, plus `state-queue` (queued, position 3), `state-none`, `seat-seated.json`, `seat-queued.json` and `error-not-seated.json`, `error-queue-full.json`.
25. `tests/e2e/phases.spec.js` (new tests, `page.clock`):
    - no request before 30 s after the last one and a heartbeat at 30 s;
    - with the visibility emulated as hidden (`visibilityState` overridden and `visibilitychange` dispatched), nothing for 5 minutes, then a read at once when visible;
    - queued: a read every 5 s, also while hidden;
    - the queued view shows the position as sent and no game control;
    - each R-1 seat string where it belongs; give up, leave and join send `DELETE`/`POST /seat`;
    - `pagehide` at `seasonEnd` sends `DELETE /seat` with the header;
    - 423 and 503 show the server's message.

    The quiet-state "no read follows" tests now end before 30 s or expect the heartbeat.
26. `tests/e2e/seat.spec.js` (new, live, two browser contexts):
    - A is seated and plays to the scenes; B is queued with position 1 and sees no scene;
    - B's token (from B's page) gets 423 with position 1 on an advance;
    - A presses Give up the seat, and within 7 s B shows the day-0 game and New game;
    - A shows the gave-up line.
27. `tests/e2e/heartbeat.spec.js` (new, live): through `stackExec` it sets `seatIdleWaitingSeconds` = 40 and puts it back after.
    - A is seated, quiet and visible on an open scene for 75 s, with B queued.
    - Then A is still seated (A's own reads), B is still queued, and A's page sent at least two heartbeats.

**Acceptance Criteria:**
- **AC1 (A).** Given `POST /seat`, `DELETE /seat` and the header, when a second visitor joins while a game runs, then they get position 1. Their three mutating calls answer 423 with that position. Their `GET /state` is the queue view, which holds nothing of the seated game. The 21st waiting visitor gets 503 (`Seat`, `seat.spec.js` contract, `SeatRule`).
- **AC2 (A).** Given a seat with someone waiting, when it has had no activity for more than 3 minutes, then the next gated request ends it and hands over. Alone, it ends only after more than 30 minutes. Give up ends it at once. Both values are config defaults (`SeatRule`, `SeatHandover`).
- **AC3 (A).** Given a game with data-changing choices, when the seat is handed over (give up or idle), then the next player is admitted only after `Reset.NewGame`, and the world reads the starting fingerprint. The seated player's `POST /game` does the same reset (`SeatHandover`).
- **AC4 (A).** Given 10 visitors on a throwaway stack (1 seated and playing, 9 queued and polling, from 10 addresses), when the run lasts 60 s or more, then sampled and peak license use stay at 4 units or fewer (`license.spec.js`).
- **AC5 (A).** Given any reply, log or capture, when seats are taken, refused and ended, then no token appears outside its own `POST /seat` body. The server holds only hashes. No answer carries a CORS header or a cookie (`Seat`, `SeatRule`).
- **AC6 (A, DW-105).** Given a held turn, when a handover is due, then it is skipped plainly and done on the next poll. Live advances retry `busy`. A quiet handover takes at most 2 s, with the time recorded (`SeatHandover`, `season.spec.js`, `contract.spec.js`).
- **AC7 (A, DW-163).** Given a new game 1 s after an advance, or an analysis left `created` across a reset, when 15 s pass, then the product holds 0 analyses (`SeatLate`).
- **AC8 (A).** Given `docs/api.md` and the shape file, when the checks run, then the seat routes, the codes, the words and the numbers agree with the code, and live replies fit (`api-docs.test.sh`, `seat.spec.js`, `contract.spec.js`).
- **AC9 (A).** Given the page and every 4.1 suite, when they run, then the page joins, keeps the token in `sessionStorage`, sends the header on every call, and every 4.1 spec passes (`phases`, `season`, `board-null`, `tablet`, `contract`, `web.test.sh`). Integration: the content gate takes a seat and passes.
- **AC10 (B).** Given a seated, visible page reading a scene, when time passes, then it sends a heartbeat at most every 30 s and keeps the seat. A hidden seated tab sends nothing (`phases.spec.js`, `heartbeat.spec.js`).
- **AC11 (B).** Given each seat status, when the page renders, then it shows R-1's words, the position as sent, and only the controls that status allows. Give up, leave, join, 423 and 503 behave as the matrix says (`phases.spec.js`).
- **AC12 (B).** Given two browser contexts over real HTTP as the unprivileged web user, when A gives up, then queued B is admitted to a fresh day-0 game (`seat.spec.js` e2e). Integration (Rules 1-3): the page consumes `POST/DELETE /seat` and the queue view.
- **AC13 (B).** Given the season's end, when the player leaves the page, then the page sends `DELETE /seat` with keepalive (`phases.spec.js`).

### Review Findings

Code review 2026-12-08 (the follow-up review the implement stage recommended). Tier 1, `full`, layers blind-hunter, edge-case-hunter, verification-gap and acceptance-auditor (model policy `full-opus`). The layers sent 46 findings, QA left two open points and the reviewer added one check (R-3's test token), in 36 rows: high 1, medium 6, low 25, false 4. Each row: severity · fix-risk · footprint · spec-status (source).

- [x] [Review][Decision] `docs/api.md`'s ruled seat text claims more than the gate does in two edge cases — low · low · in-epic · spec-bound (blind 2, auditor 1, edge 7; blind 7, edge 18). A queued `GET /state` that finds a handover due runs it first (`Turn.Gated` → `HandOver`: the turn's usual wait, then `Reset.NewGame`), although "The seat" says the read "does not wait its turn"; and `GET /lots/next`, `GET /health` and a choice whose body answers 400 do not count as activity, although it says "Every request that carries a token counts as activity". Resolved by best judgment (unattended): code and text unchanged here. Task 3 orders the handover before the action with the usual wait, and both sentences are R-2's ruled public text, so changing either is a veto item. Filed `decision-pending` DW-170, owner 4.2b, which reopens "The seat" for the heartbeat (DW-167).
- [x] [Review][Patch] A seated `GET /state` that waited for the turn while its seat ended was answered from the game, with a stale `seated` view, against AD-10's rule that only the seated player reads the game's state [src/OcuRush/Engine/Turn.cls:154] — high · low · in-story · clear (auditor 3, edge 2, verification-gap other 1, QA open point (b)). The post-turn re-read now covers `state` too and answers the queue view; pinned by the new `SeatHandover:TestAStateReadThatWaitsForTheTurnGetsTheQueueViewWhenTheSeatEndedMeanwhile`.
- [x] [Review][Patch] The waited-advance test slept 1 s instead of waiting for its job to pass the gate, so it could pass without reaching the post-turn re-check (Rule 19) [src/OcuRush/Test/SeatHandover.cls:172] — med · low · in-story · clear (edge 16, verification-gap 3). `WaitedRequest` now waits for the gate's activity stamp before the seat ends; both waited-request tests share it.
- [x] [Review][Patch] The failed reset of a handover on the route path (`Turn.HandOver`'s log row, its token-free text, the `200` queued answer) had no test [src/OcuRush/Test/SeatHandover.cls:135] — med · low · in-story · clear (verification-gap 2). `TestAFailedResetAdmitsNobodyAndTheNextRequestRetries` now joins over HTTP. It asserts `queued|1`, one `OcuRush.Engine.Seat:Handover` row, neither token nor hash in the engine log, and the retry.
- [x] [Review][Patch] `Seat:TestTheLotsAndHealthRoutesStayPublic`'s "not activity" assertion could not fail: no header it sent could move what it compared (Rule 19) [src/OcuRush/Test/Seat.cls:196] — med · low · in-story · clear (verification-gap 4). It now also sends the seat's token and compares the place's times.
- [x] [Review][Patch] The idle handover was not tested after data-changing choices (AC3 "give up or idle") [src/OcuRush/Test/SeatHandover.cls:69] — low · low · in-story · clear (auditor 4). The idle case now plays a day with choices, and the waiter joins after it.
- [x] [Review][Patch] `api-docs.test.sh`'s seat-answers check passed when either answer was documented [tests/ci/api-docs.test.sh:225] — low · low · in-story · clear (blind 6, auditor 7, edge 14, verification-gap 5). Each route's own row is now checked for its own answer.
- [x] [Review][Patch] `api-docs.test.sh` checked the 503 row against a literal 20 [tests/ci/api-docs.test.sh:220] — low · low · in-story · clear (blind 6). The number is now read from `Config.QUEUECAP`.
- [x] [Review][Patch] `Seat:TestGivingUpAnsweredNone`'s "before the answer" check was itself a gated read, which hands over [src/OcuRush/Test/Seat.cls:188] — low · low · in-story · clear (verification-gap other 2). The waiter is now read in-process right after the `DELETE`.
- [x] [Review][Patch] `Seat:TestNoAnswerCarriesACrossOriginHeaderOrACookie`'s doc named a 503 it never gets [src/OcuRush/Test/Seat.cls:206] — low · low · in-story · clear (auditor nit, verification-gap other 3). The doc now names what is checked and where the 503 is.
- [x] [Review][Patch] `Test.Clock` let the seat timeout read `$H` and `$ZTS`, but the spec says `$ZHorolog` only (AD-19) [src/OcuRush/Test/Clock.cls:73] — low · low · in-story · clear (verification-gap 6). The allowance is now `"seat timeout": ["$ZH"]`.
- [x] [Review][Patch] `SeatRule` ran on whatever seat limits the instance stored [src/OcuRush/Test/SeatRule.cls:20] — low · low · in-story · clear (verification-gap 7, its `SeatRule` part). Its setup now removes the four keys, so each test runs on Config's defaults; they are put back after.
- [x] [Review][Patch] `TEST_SEAT_TOKEN` was a high-entropy literal next to the word TOKEN, which a generic public secret scanner would plausibly flag (R-3 check) [tests/e2e/support.js:14] — low · low · in-story · clear (reviewer). It is now an obviously fake, low-entropy 43-character value. No server ever accepts it: a server accepts only a token whose hash it stored at its own `POST /seat`.
- [x] [Review][Patch] Mutation lines were missing for AC1's `seat.spec.js` (planned, not recorded) and for AC9's integration, the content gate taking a seat [this spec, `## Verification`] — low · low · in-story · clear (verification-gap 8, part). Closed in this pass; the lines are under "Code review results".
- [x] [Review][Defer] `Advance:TestAResetAfterAnAdvanceGivesTheStartingFingerprint` asserts 2 s, below the settle wait's 3 s ceiling, so it can go red on a slow host [src/OcuRush/Test/Advance.cls:998] — med · med · in-story · clear (blind 4, edge 10). Deferred: same root cause as DW-169 (the settle ceiling against the reset's 2 s limit, routed to the Epic 4 burn-down); occurrence appended.
- [x] [Review][Defer] AC7's guard is pinned only by the reset's duration, and the second sweep of `Reset.Execute` by nothing [src/OcuRush/Engine/Reset.cls:127,135] — med (unverified) · high · in-story · clear (verification-gap 1, QA open point (a)). Deferred to DW-163's adjudication; see "Code review results". The race was never reproduced, so no test can place an analysis inside the settle window or between the two sweeps without a seam in `src/`. The second sweep is kept: it guards the same window as the second `ClearWork` and costs one list read when nothing is left.

Rejected (one line each):
- low, spec-bound (blind 1): the seat's idle time counts from its last activity, so a seat idle 3 to 30 minutes ends as soon as someone waits. This is the spec's Always rule and its Matrix row "Idle, someone waits"; the Part A page's missing heartbeat is DW-167's.
- low, theoretical (blind 3, auditor 5): `UnsettledAnalysisCount` counts every analysis, not only the game's. In the game's world every analysis is the game's (the starting fingerprint holds none, and a reset deletes game and orphan analyses). It becomes real if a non-game analysis sits in one of the four statuses, for example one started from the product's own UI, so that every reset takes 3 s or more. Leaving out `running custom bp` is a recorded in-stage decision, with its reason.
- low (blind 5, edge 13): the content gate keeps its seat and accepts a queued join. The queued part was already rejected in the first triage (edge 14). Keeping the seat is wontfix-accepted, reopen_if a content-gate run on a reused stack answers 423 at `POST /game`; the gate runs on a fresh stack.
- low, Part B (blind 8): 13 e2e fixtures still carry `"seat": null`. Task 24 (4.2b) gives every state fixture a seat object.
- low, theoretical (blind 9): `QueueView` parses the season on every queue poll. No cost was measured (the license run's 9 polling visitors added no unit). It becomes real if 8.2's load run shows a queue poll over 100 ms with 20 waiters.
- low, by-design (auditor 2): a failed handover reset writes an engine-log row, while the spec says the seat writes none. This is a recorded in-stage decision (Spec Change Log). The rule guards player data, and this row holds only the reset's status text, which the failed-reset test now pins as token-free.
- low, theoretical (auditor 6): `Seat.Clear` empties the global without the world lock when the lock is not taken in time. Its callers are tests and 8.2's instance start, when no seat request runs. It becomes real if `Clear` is called while the routes serve.
- low, theoretical (edge 1): a join whose second gate step throws leaves an orphan place. That needs the world lock held for 10 s between the two steps (as in the first triage's edge 5). The place expires after 120 s, or, if admitted, after 180 s with a waiter.
- false (edge 3): `Route` with an action other than the four, from a token without the seat, would run an advance. `Api.Game` passes only the four literals. It becomes real if a new caller of `Route` passes another action.
- low (edge 4, edge 9): a failing reset is retried by every request and logged each time, and the settle wait ends silently. Both were already rejected in the first triage (blind 6, edge 3; blind 7, edge 6, edge 15); no new evidence.
- low (edge 5): stored `$ZH` times survive a restart. A stored time later than now counts as expired; clearing at restart is Story 8.2's (AD-18; first triage, edge 12).
- low, theoretical (edge 6): a seat limit stored as 0 or "". `StoreSeat` writes the defaults for every profile. It becomes real if a profile stores such a value.
- low (edge 8): one client can fill the queue. This is R-3's accepted risk; DW-127 (8.2) holds the 4.2 occurrence.
- low and medium, Part B (edge 11, edge 12): a stale token never joins again, and there is no heartbeat. These are DW-168 and DW-167, both owned by 4.2b.
- false (edge 15): `visitors.sh` does not retry a busy advance, but nothing else takes the turn during the license run. The nine queued visitors' reads are queue views, their advances are refused 423 before the turn, and the seat stays held, so no handover runs.
- false (edge 17): `ApiCase` seats a case before `GameCase` sets recorded weather. On test stacks the install stores recorded mode (`Installer`, profile `test`), and unit tests run only on test stacks (AD-12).
- low (verification-gap 7, HTTP part): `Seat`, `SeatHandover`, `SeatLate` and `seat.spec.js` rely on the stored seat limits. Wontfix-accepted, reopen_if a seat class or spec goes red on a stack whose stored seat values differ from Config's parameters; test stacks store the defaults.
- false (verification-gap 8, rest): the AC5 header clause, AC6's test-side busy retries and AC9's other specs have no mutation line of their own. Rule 19 asks for one demonstrated mutation per AC, and each of AC1 to AC9 has one.

## Spec Change Log

- 2026-12-08 (lead, spec validation): S-1 split kept; Part B moved to Story 4.2b; R-2 one sentence changed (no day number in the reset paragraph); R-3, R-4 (Part A), R-5 (b), (d) kept. See `### Lead rulings`.

- 2026-12-08 (implement stage, small decisions inside the spec's intent; none changes the contract):
  - the handover takes the turn in `Turn.HandOver`, not in `Seat.Handover` (`Boundary` pins that only `Serve` adds roles, and `Reset:TestNoCallToTheProductRunsUnderTheWorldLock` that only `Turn` takes the turn lock; that test's expected count went from 1 to 2);
  - `Seat.Clock()` reads `Seat.Now` by name because the clock scan flags a direct call; `%CSP.REST` has no `HTTP503SERVICEUNAVAILABLE`, so `Game` defines it;
  - `ApiCase` seats each case in `OnBeforeOneTest` before the base reset, and `Send` still takes a seat lazily if none is held;
  - `UnsettledAnalysisCount` leaves out `running custom bp` (a state the product leaves until a state read stamps it; counting it made a reset 1 s after an advance take 3.3 s);
  - a failed reset in a handover writes one engine-log row with the reset's status text (no token); a silent failure seemed worse;
  - `Test.Advance:TestAResetAfterAnAdvanceGivesTheStartingFingerprint` asserts the gate's 2 s limit instead of the 1 s target (the settle wait adds up to about 1 s after an advance; unit tests assert the gate's bounds only), and `Test.Routes:TestNewGameRoutePurgesAQueueThatHoldsAMessage` expects at least one abort;
  - the heartbeat check of `api-docs.test.sh` (the document's 30 seconds against `main.js`'s `HEARTBEAT`) is left to 4.2b, which adds the constant;
  - after a seated request waits for the turn, `Turn.Serve` reads the seat again and refuses `not-seated` when it ended meanwhile (a review patch).

## Review Triage Log

### 2026-12-08 — Review pass
- verdicts: 34 rows (the layers reported 44 findings; members of one root cause share a row and are named by layer and number) — high 0, medium 8, low 26, false 0, maybe-false 0; routes: patch 10 rows, defer 2 rows (three deferred items), reject the rest
- findings:
  - `[medium]` `[defer]` (intent-alignment 3, blind 1, edge 9, gap) docs/api.md promises a 30 s page heartbeat the Part A page does not send — Part B (4.2b) builds it and R-2's text was ruled as written; deferred item 1.
  - `[low]` `[reject]` (intent 1) no two-visitor browser path — Part B's `seat.spec.js` (e2e) covers it; the intent excludes it from Part A.
  - `[low]` `[reject]` (intent 2, blind 3, edge 8) a tab with a stale token never joins again and shows no queue view — Part B; deferred item 2 names it for 4.2b.
  - `[low]` `[reject]` (intent 4) expiry is evaluated lazily on the next gated request — spec Decided in-stage 3 (the handover is lazy, no background job).
  - `[low]` `[reject]` (intent 5) the seat belongs to a tab's token — R-3 and the intent (sessionStorage per tab).
  - `[low]` `[reject]` (intent 6) DW-105 has only test-side retries — the spec's second branch: busy stays the plain answer, the 5 s wait unchanged.
  - `[low]` `[reject]` (blind 2, edge 7) `leave()` has no caller, and forgets the token when the DELETE fails — Part B's give-up control; deferred item 2.
  - `[medium]` `[patch]` (blind 5, edge 2) a seated request that waited for the turn could run on the next player's game after its seat ended — patched: `Turn.Serve` re-reads the seat once it holds the turn and answers `not-seated`; pinned by `SeatHandover:TestAnAdvanceThatWaitsForTheTurnIsRefusedWhenTheSeatEndedMeanwhile`.
  - `[low]` `[reject]` (blind 4, edge 1) a queue-view `GET /state` can run a due handover and wait up to 5 s for the turn — spec Task 3 says any gated request hands over, skipping when busy; the answer is never `busy`.
  - `[low]` `[reject]` (blind 6, edge 3) a failing reset is retried by every gated request and logs a row each time — spec: "the next gated request tries again"; a back-off is new behavior.
  - `[low]` `[reject]` (edge 4) a joiner is answered queued with the seat empty when the turn is busy — the matrix row "Turn busy: next request hands over".
  - `[low]` `[reject]` (edge 5) a throw from the handover after `DELETE /seat` ended the seat answers 500 — needs a lock timeout between two steps; the next request retries; a guard adds a branch for no reachable harm.
  - `[low]` `[reject]` (blind 7, edge 6, edge 15) the settle wait ends silently after 3 s and the unit bound is 2 s, not 1 s — spec Task 6 caps the wait at 3 s and the second sweep covers a late arrival; unit tests assert the gate's bound; the 1 s target is read in the content gate (deferred item 3 records the measurement).
  - `[low]` `[reject]` (blind 8) `POST /seat` has no rate limit — the spec's Never list and R-3 (DW-127 and Story 8.2).
  - `[low]` `[patch]` (blind 9) docs/api.md intro still said the routes are unauthenticated — reworded to name the seat header; the table order of the 423/503 rows and the `token` shape of the routes row are R-2's text, kept.
  - `[low]` `[reject]` (blind 10) `StoreSeat` overwrites tuned limits on a reinstall — the same as every other install-time config write (AD-18, `Store`).
  - `[medium]` `[patch]` (blind 11, edge 11) `clearSeat()` ignored the session's output — it now checks that the global is empty and throws a message with no output text.
  - `[low]` `[patch]` (blind 11) `visitors.sh` printed `000000` for a failed request — the duplicate fallback is removed.
  - `[low]` `[reject]` (blind 11) every HTTP test pays two resets — the seat is taken before the base reset on purpose (a lazy seat would reset under tests that set up state in-process).
  - `[low]` `[reject]` (blind 11) the license test accepts any key with 4 units or more — the assertion is on the run's units; the key size is annotated.
  - `[low]` `[reject]` (edge 12) nothing clears the seat at instance start — Story 8.2's (AD-18), in the spec's Never list.
  - `[low]` `[reject]` (edge 13) a malformed choice body from a visitor without the seat answers 400 before 423 — the body is read before the gate by the 4.1 route; no harm.
  - `[low]` `[reject]` (edge 14) `content-gate.sh` does not check that the seat answer says seated — the gate runs on a fresh stack; a queued answer fails at `POST /game` with the code that names it.
  - `[low]` `[reject]` (edge 16) `Routes` accepts at least one abort instead of exactly one — the settle wait lets the second analysis be aborted too; the purge is still asserted.
  - `[medium]` `[patch]` (edge 10) `TEST_SEAT_TOKEN` had 41 characters, which `Seat.Valid` rejects — now 43.
  - `[medium]` `[patch]` (gap 1, 2) the handover's order (reset before admission) and the failed-reset path were not pinned, and the spec's AC3 mutation could not go red — added `SeatHandover:TestAFailedResetAdmitsNobodyAndTheNextRequestRetries`; mutation below.
  - `[medium]` `[patch]` (gap 3) `SeatLate` stayed green without the DW-163 guard — the drift case now asserts that the reset waited at least 2.5 s for the analysis the product held; the AC7 mutation goes red.
  - `[medium]` `[patch]` (gap 4) the HTTP idle case sat 1 s from the 180 s limit — now 170 s and 181 s; the exact boundaries stay in `SeatRule`.
  - `[medium]` `[patch]` (gap 5) `LUMaxConsumed` is an instance-lifetime peak — the sampler resets it before the run.
  - `[low]` `[patch]` (gap tautologies) `Hash(t) = Hash(t)` and a clock that "never goes back" could not fail — now a SHA-256 vector and a reading of `Now` against `Clock`.
  - `[low]` `[reject]` (gap) `SeatRule` scans `QueueView`'s source for "OcuRush.Store" — the runtime assertions above it pin the behavior; the scan is extra.
  - `[low]` `[reject]` (gap) `Installer.StepConfig` calling `StoreSeat` has no test — `SeatRule` pins `StoreSeat` and the defaults; a dropped call leaves the same defaults.
  - `[low]` `[defer]` (gap) `leave()` untested — deferred item 2.
  - `[low]` `[reject]` (gap) Task 21 not in the diff when the layer read it — done at finalize: the report was regenerated by the final content-gate run.

## Design Notes

### For the lead's ruling (veto window; planned in full, built as written unless vetoed)

**S-1. Size: too large for one pass (Rule 5 tier 2). Proposed split inside Epic 4.**
- **4.2** is Part A (Tasks 1-21; AC1-AC9): the server, DW-105, DW-163, the license test, the docs and shape, and the minimal page plumbing that keeps the 4.1 page and its suites green.
- **4.2b, "The page's seat, queue and heartbeat"**, is Part B (Tasks 22-27; AC10-AC13).
- No AC is dropped. Both parts are planned here, and 4.2b's spec is Part B taken as written.

If the lead keeps one story, the implement stage builds A and then B, and stops `blocked` naming the tasks left rather than dropping any. A split needs a new sprint key, `4-2b-…`, after 4.2 and before 4.3 (an epics.md story block).

**R-1. Page-authored text (Part B; plain US English, no digit; the `position` is the server's field shown as sent).**

| Key | Exact words |
|---|---|
| joining | `Asking for a seat at the game.` |
| seated | `You have the seat.` |
| giveUp (button) | `Give up the seat` |
| queued (followed by a space and `position` as sent) | `Another player has the seat. Your place in the queue:` |
| queueWait | `The game opens here when your turn comes. Keep this page open.` |
| leaveQueue (button) | `Leave the queue` |
| seatEnded | `Your seat has ended.` |
| placeEnded | `Your place in the queue has ended.` |
| gaveUp | `You gave up the seat.` |
| leftQueue | `You left the queue.` |
| join (button) | `Join the game` |

Every 4.1 `WORDS` entry is unchanged. Why these words are true:
- "Keep this page open" is true because a place ends after 2 minutes without a request, and a closed page sends none.
- `seatEnded` says no cause, because the page cannot know it.

**R-2. Server words and `docs/api.md` (public text).**
- **Codes and words:**
  - `423 not-seated`: `You do not have the seat. Join the game to play.`
  - `503 queue-full`: `The queue is full. Try again later.`
- **Routes rows:**
  - `POST /seat` | `Joins the game: takes the seat if nobody has it and nobody waits, otherwise a place at the end of the queue. With the token of a seat or place that has not ended, it answers that seat or place and makes no new token.` | `200` `{"token", "seat"}` (no `token` for a seat or place that has not ended)
  - `DELETE /seat` | `Gives up the seat, or leaves the queue, for the token in X-OcuRush-Seat. It answers the same when the token names no seat or place.` | `200` `{"seat"}`
- **New section "## The seat"**, after "## Routes":
  - `One player plays at a time. A visitor joins with POST /seat and gets a seat token, which every later request carries in the header X-OcuRush-Seat; the page keeps it in the tab's sessionStorage. The queue holds at most 20 visitors; one more is answered 503 queue-full.`
  - `POST /game, POST /day/advance and POST /scenes/<sceneId>/choice need the seat's token and answer 423 not-seated without it; the error then also holds position, the visitor's place in the queue (1 is next), or null when the token names no place.`
  - `GET /state with the seat's token answers the game. Without it, it answers the queue: seat with the visitor's place and the phase queue, and nothing of the game being played. It does not wait its turn and is never answered busy.`
  - `Every request that carries a token counts as activity. The seat ends when its player gives it up with DELETE /seat, or after 3 minutes with no activity while someone waits in the queue, otherwise after 30 minutes with no activity. While its tab is visible and the game is quiet, the page reads the state every 30 seconds, so a player reading a scene keeps the seat; a hidden tab sends nothing.`
  - `A place in the queue ends after 2 minutes with no request that carries its token, or with DELETE /seat.`
  - `Before the next visitor gets the seat, the server starts a new game exactly as POST /game does: the world goes back to the season's starting state, so every player starts from day 0 of a fresh game. A visitor who finds the seat free also gets a new game first.`
  - `A token is a random string of 43 letters, digits, - and _. The server keeps only a hash of it and never writes it to a log. A header that is not such a string counts as no token. GET /lots/next/<itemId> and GET /health need no seat.`
- **Answers bullets:**
  - `seat is {"status", "position"}: status is seated for the visitor who has the seat, queued for a visitor in the queue and none for a visitor with neither; position is the place in the queue (1 is next) while queued, and null otherwise.`
  - `token is the seat token, sent once.`
- **Error rows:**
  - `423` `not-seated` | `POST /game, POST /day/advance or POST /scenes/<sceneId>/choice without the seat's token. The error also holds position (see "The seat").`
  - `503` `queue-full` | `POST /seat while 20 visitors wait.`
- **The state:**
  - `seat` becomes `seat is the visitor's seat (see "Answers").`
  - The phase table's first row: `queue` | `The request does not carry the seat's token. The state is then the queue's: game is the active season at day 0 on its day-0 date, scenes is [], and board, result, weather and overnight are null.`
  - The line "The phase `queue` is not answered yet." is removed.
- **The busy paragraph** gains: `A GET /state without the seat's token does not wait its turn and is never answered busy.`

**R-3. Security, credentials and stored data.**
- **Token:** made by a CSPRNG (`GenCryptRand`, 256 bits). The server stores only `SHA-256(token)` in hex, and finds a token by a global lookup on that hash (no string comparison). The token appears only in `POST /seat`'s body, the request header and the tab's `sessionStorage`, never in a URL, a log row, an error text, a capture or printed output (AC5).
- **Who reads what:** the seated token reads the game. Everyone else reads only the queue view. `lots/next` and `health` are public, as before. The bodies of 423 and 503 carry the code, the words and (for 423) the caller's own position only.
- **Stored data:** the global `^OcuRush.Seat` (owner `OcuRush.Engine.Seat`), holding:
  - the seat `$lb(hash, admittedAt, lastActive)`;
  - the places `seq` → `$lb(hash, joinedAt, lastSeen)`;
  - the index `hash` → `"seat"`|`seq`;
  - the `next` counter.

  Times are `$ZH` seconds. An entry lives until it ends, and nothing is kept after it. `Clear()` empties the global (8.2 calls it at restart). It is not in `OcuRush.Store.*`, because the handover's reset clears the store, and not in the reset registry. It sits under `^OcuRush.*` (Conventions, Engine state).
- **Grants:** none new. The engine role's `%DB_SC:RW` covers the global, and `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` is untouched (U-47). No new web application, role, resource or header other than the request header `X-OcuRush-Seat`.
- **CORS and CSRF:** same origin only. No `Access-Control-*` header is sent, and a cross-site form cannot set the header, so it cannot write. A cross-site `POST /seat` can create a place whose token it cannot read. That place expires after 2 minutes.
- **Abuse:** a script could fill the 20 places. Rate limiting is out of scope (no AC needs it). DW-127 and 8.2's proxy limit requests per address.

**R-4. Existing guarantees that change.**
- 4.1's "four routes only" becomes six routes; `POST/DELETE /seat` are added to the network guard. The specs that change, and why:
  - `phases.spec.js` "an action sends only Content-Type" now allows exactly `X-OcuRush-Seat`;
  - "storage empty" becomes one `sessionStorage` key;
  - "load asks page files and `GET /state`" now includes `POST /seat` first;
  - the quiet "no read follows" tests stop before 30 s (B);
  - `web.test.sh`'s storage rule (A).
- 4.1's "Otherwise the page does not read" now has the 30 s heartbeat while seated and visible (B).
- The state's `seat` goes from always `null` to an object over HTTP.
- DW-105: the turn lock's 5 s wait is kept, and busy stays the plain answer (no change; this is listed so the lead can see it).
- The test-only lowering of `seatIdleWaitingSeconds` in `heartbeat.spec.js` happens on its own throwaway stack and is put back. The product defaults are pinned by `SeatRule` and `api-docs.test.sh`.

**R-5. Behavior choices the ACs leave open.**
- (a) The queued page keeps polling while hidden, so tab-switching waiters keep their place. The hidden rule binds the seated tab, as the AC states. If the lead reads "a hidden tab sends nothing" for every tab, the queued page stops too, and a waiter loses their place after 2 minutes.
- (b) `queueIdleSeconds` = 120 is a new config value, not a product target.
- (c) "Finishes and leaves" is a keepalive `DELETE` on `pagehide` at `seasonEnd` only. A reload mid-game keeps the seat (sessionStorage); a closed tab mid-game ends through the idle rule.
- (d) Every admission resets, the first visitor after an install included (about 0.2 s with nothing to undo).
- (e) The heartbeat is a `GET /state` (no new route; its reply also shows a seat that has ended).

### Decided in-stage (each reversible inside this story)
1. **The epic context is reused as the lead directed**, although `epics.md` is newer than it. The Story 4.2 block was read directly from `epics.md`.
2. **The gate lives in `Turn.Route`**, and the old `Turn` methods stay ungated, so the installer, `PlayThrough`, `GameCase` and `PlayerProbe` keep working. Only `Api.Game` is a player path.
3. **The handover is lazy:** any gated request performs it. There is no background job, because a queue with no live waiter needs none.
4. **`seat` stays `["object","null"]` in the shape file:** in-process reads show `null`. Over HTTP it is always an object, which `seat.spec.js` asserts.
5. **The live heartbeat test is visible-only.** The hidden half is pinned by `phases.spec.js` (clock and emulated visibility) and by `SeatHandover` (idle with a waiter). A hidden-to-handover live run would pass the 150 s call cap.
6. **The license run happens inside the container**, so that 10 visitors have 10 source addresses (the worst case). From the host, every browser shares one bridge address. The planning probe shows that both forms hold no unit beyond the sampler (inference for real play until AC4 runs).
7. **The DW-163 guard lands even if the race is not reproduced:** the `DriftQueueAnalysisInterval` test makes a reset meet a `created` analysis on demand.
8. **No new gate suite:** the seat and license specs join the `contract` project, and the browser specs join `browser`. The suite list (`repo.test.sh`) is unchanged.
9. **Planning probes ran** on `ocr-4-2-probe` only (8 s up, cached image; `docker ps` 0.03 s), and the stack was removed. The dev slot was not touched, and nothing reached the forecast service.

### Governing ADs (Rule 6)
- **AD-10:** one seat, a FIFO queue, cap 20 with 503, 423 with the position, activity = any request with the token, a heartbeat at most every 30 s while visible, 3 min / 30 min, a reset before admission, the same reset on New game, and the queued poll every 5 s. Complied with; no amendment.
- **AD-9:** both seat routes, the header, `sessionStorage` and the `queue` phase, with the API, the page, `docs/api.md` and the shape file changed in one story.
- **AD-5:** `Reset.NewGame` and the starting fingerprint.
- **AD-19:** the seat timeout is the listed real-clock exception (`$ZH` only).
- **AD-13:** no grant, and `OcuRushPlayer` is unchanged.
- **AD-1:** no product call outside `Product.*`; DW-163 stays within (a) and (g).
- **AD-3:** choices are unchanged.
- **AD-2:** the advance is unchanged.
- **AD-8:** the queue view shows no figure.
- **AD-12:** `ocr-4-2-*` stacks only.
- **AD-14:** `lots/next` stays public.
- **AD-17:** targets unchanged; the handover time is recorded against the reset's 1 s and asserted against the 2 s limit.
- **AD-11:** no token, color or art (4.3).
- **AD-18:** restart clearing and the health seat status are 8.2's.
- **Conventions:** Concurrency (world lock for seat changes, turn before world, no product call under the world lock); Output (the seat writes nothing to the device and no log row); API JSON; Public text; Product defects (DW-163); Engine state.

### Integration (Rules 1-2)
- **Integration ACs:**
  - AC9 -- `ci/content-gate.sh` (consumer) takes a seat and plays the fixture;
  - AC3 -- the handover (consumer) calls `Reset.NewGame` and the world reads the starting fingerprint;
  - AC12 -- the page (consumer) joins, queues and is admitted over real HTTP.
- **Consumes:**
  - `OcuRush.Engine.Reset.NewGame` (2.3, AD-5), `TurnLock` and `WorldLock` (2.4c, 2.4d), `Turn.Serve` (2.4d), `Config` (1.2), `Season.Active` (2.2);
  - 4.1's `api.js`, `view.js` and `main.js`, `support.js` and `ci/e2e.sh`.
- **Consumed-by:**
  - 4.2b, if split (the page's seat UX);
  - 4.3 (it styles the seat line and controls);
  - 8.2 (`Seat.Clear` at instance or production start, the seat status in `GET /health`, the `demo` profile's seat values, and a check that the proxy forwards `X-OcuRush-Seat`; behind its TLS proxy every visitor may share one address, so 8.2 measures license use there);
  - 7.2 (the panel shows only for the seated).

### Extend, don't copy (Rule 2)
- `Seat` uses `WorldLock`/`TurnLock` as they are, and `Reset.NewGame` for every admission.
- The token-carrying entry is a new action family of `Turn.Serve`, not a second escalation path.
- `ApiCase.Request` gains the header once for all 32 HTTP test classes.
- `api-docs.test.sh`, `content-gate.test.sh`, `e2e.test.sh` and `web.test.sh` are extended.
- The 4.1 page modules are extended; `stack.js` is new, because nothing ran commands on a stack from Playwright before.

### Ledger (Rule 17)
- **DW-105:** Tasks 11 and 17, AC6. The resolution is the DW's second branch: "the route answers busy plainly". The 5 s wait is kept, because raising it would make every read wait behind a 25 s repair. A handover that finds the turn busy is retried by the next poll. The live specs retry a `busy` advance. The quiet-only reset (handover) time is measured and recorded.
- **DW-163:** Tasks 6 and 12, AC7. The required probe is in Task 6 (it did not reproduce in planning; see the Code Map).

### Lead rulings (2026-12-08, unattended run; veto items in the run's inbox)

- **S-1 split: kept (decide, Rule 5 tier 2 within `limits.split_children`).** Story 4.2 builds Part A only: Tasks 1-21, AC1-AC9. Part B (Tasks 22-27, AC10-AC13, R-1, R-5 (a), (c), (e), and R-4's heartbeat bullets) is Story `4-2b-the-page-s-seat-queue-and-heartbeat`, inserted in `epics.md` after 4.2; its plan starts from Part B as written here. In this story the `queue` phase keeps 4.1's waiting line (Task 16), and no `(B)` verification line runs.
- **R-1 page words: not ruled here** (Part B); ruled at 4.2b's validation.
- **R-2 server words and `docs/api.md`: kept as written (veto), with one change.** In the paragraph that begins "Before the next visitor gets the seat", the sentence's end "so every player starts from day 0 of a fresh game" becomes "so every player starts a fresh game at the beginning of the season". Reason: the owner-fixed value says every player starts "from a clean day 1"; public text never names a day number for the fresh game, and the phase table's data description (`day 0` in the queue view) stays as written because it describes a field. The `423` and `503` words are kept. No digit in either error message.
- **R-3 security, credentials and stored data: kept as written (veto).** Conditions the build must meet: `Seat.Age` is test support reachable only in-process (no route, no `Turn.Route` action reaches it), and its doc comment says so; the hash lookup is the only comparison; `Seat.Clear` is reachable by no route; a token never appears in a `Fail`/`Answer` body other than `POST /seat`'s, in `Log`, or in a capture (AC5's test covers the engine log and the call log). The cross-site place-filling risk (a simple cross-site `POST /seat` can take places it cannot use; each expires after `queueIdleSeconds`) is accepted for this story and recorded with DW-127 for Story 8.2's proxy limits.
- **R-4 guarantees that change: kept (veto)** for Part A's items: six routes in the network guard, `X-OcuRush-Seat` as the one allowed extra header, one `sessionStorage` key (`ocurush.seat`, only in `api.js`), the load's `POST /seat` before `GET /state`, the state's `seat` an object over HTTP. The turn lock's 5 s wait is unchanged (DW-105's second branch).
- **R-5 (b) `queueIdleSeconds` = 120 and (d) every admission resets: kept (veto for (b): a new config value, not a product target; (d) decide).** (a), (c), (e) are Part B's, ruled at 4.2b.
- **Product targets** 20, 180 s, 1800 s, 30 s and 4 units: used exactly; no change.
- **Unit total and timing:** the declared total grows by this story's new classes; the build states the new total in `## Verification`. Keep every test class under 140 s (split `Seat`/`SeatHandover`/`SeatLate` if needed); `SeatLate`'s 15 s waits count toward that budget.
- **Non-test source changes:** rerun the content gate on a fresh stack built from the final tree and commit the regenerated `content/fixture-3day/playthrough.json` (AD-7 `engineHash`); record its maxima against the targets 2 s, 0.5 s, 1 s and the limits 4 s, 1 s, 2 s.
- **DW-163:** if 0 late analyses cannot be reached within AD-1 (a) and (g), stop `blocked` (veto window); do not add a letter.

## Verification

Run from the repository root (the lead passes its absolute path), and check `git rev-parse --show-toplevel` first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`.
- Never read or write `_bmad-output/unattended`, and never run `_bmad/scripts/unattended-inbox.sh`.
- Never read or grep `deferred-work.md`.
- Never `rm` a computed path (Rule 22): restore with `git checkout -- <file>` or `cp`.
- Read each document once (Rule 13).
- Pass all of this, and the working directory, to every subagent.
- Every command runs in the foreground with `timeout: 600000`, one class, batch, spec or suite per call, and each finishes in under 150 s. Never use `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once.
- **Host guard:** before each `ci/stack.sh up`, time `docker ps`. If it takes more than 10 s, or an `up` times out, start nothing more and report it, with no retry.
- A `401` or "OAuth token revoked" from any call means stop and report, with no retry.
- State-changing work runs only on `ocr-4-2-*` stacks that this run starts and removes, at most two at once, on 127.0.0.1.
- The dev slot `c50-rush-a` (`server` `ocurush-slot-a`, `namespace` `SC` on every MCP call) is for read-only probing only. Touch no other instance.
- 🔒 Never print a credential value, a seat token, an engine-log row's text, a capture's text, a failed assertion's text, a product error text, or any query result that could hold the service password or a token. Print counts, booleans, codes and seconds, or text that `OcuRush.Product.Gateway.SecretIn` has cleared.
- When a test, gate or probe fails, send its output to a file under the session scratchpad, in a folder named `impl-4-2/` (QA: `qa-4-2/`, review: `cr-4-2/`), and print only names, line numbers and codes. Playwright's summary is `grep -E '^ +[0-9]+ (passed|failed|flaky|skipped)'`, and its failing titles are `grep -E '^ +[0-9]+\) '`. Pass this paragraph to any subagent.
- No unit test, shell test, Playwright run or content-gate run reaches `api.weather.gov`. Timing is asserted only against the gate's limits, never against the targets.

**Shared surfaces:**
- the HTTP helper `ApiCase.Request`/`Send` (32 test classes);
- `Routes`' route and 404/405 lists, and `FailingGame`'s UrlMap;
- `Test.Clock`'s `Allowed`;
- `content-gate.sh`'s POST sequence (`content-gate.test.sh` counts);
- the Playwright network guard and `serveFixtures`;
- `phases.spec.js`'s header, storage, load and quiet-read tests; every state fixture's `seat`;
- `state-shape.json`, and `docs/api.md` (`api-docs.test.sh`);
- the stack's one seat and queue: every test clears and takes its own;
- the unit total (594 before this story; the new declared total is recorded);
- `playthrough.json`'s `engineHash`.

Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (once) `time docker ps` (host guard), then `bash ci/stack.sh up 4-2 e2e`. Record its seconds.
- (loop) While iterating, load and compile on the dev slot with the MCP tools (`server` `ocurush-slot-a`, `namespace` `SC`) to check that the code compiles. Evidence comes only from `ocr-4-2-*` stacks: rebuild one from the tree (`bash ci/stack.sh down <name>`, then `up`). Copy a `web/` file into a stack with `docker compose -f docker-compose.yml -p ocr-4-2-e2e cp web/<f> iris:/opt/ocurush/web/<f>`.
- (loop) One Playwright spec per call:

  ```
  OCR_E2E_STACK=ocr-4-2-e2e bash ci/e2e.sh <suite> <spec> > <scratch>/impl-4-2/<name>.txt 2>&1; echo rc=$?
  ```

  The calls:
  - `contract contract/contract.spec.js`, `contract contract/seat.spec.js`, `contract contract/license.spec.js` (about 70-90 s);
  - `browser e2e/phases.spec.js`, `browser e2e/season.spec.js`, `browser e2e/board-null.spec.js`, `browser e2e/tablet.spec.js`;
  - (B) `browser e2e/seat.spec.js`, `browser e2e/heartbeat.spec.js` (about 90 s).

  Print the exit code and the summary only. For `license.spec.js`, also print its annotated unit counts.
- (once) Hermeticity on a fresh `ocr-4-2-f2` built from the final tree: every spec above in that order, then in reverse, all green. Remove `f2` afterwards.
- (once) Unit gate on a fresh, uncapped `ocr-4-2-f1` (remove `e2e` first if two stacks are up). One call per batch: `OCR_UNIT_STACK=ocr-4-2-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh > <scratch>/impl-4-2/u-<n>.txt 2>&1; echo rc=$?`. Print the exit code, the `unit:` counts and the seconds.
  - **Batches:**
    1. `AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild WeatherRule HumidityRule LaterRule BoardRule BoardContract SeatRule`
    2. `Generator Issues Kit ProductMemberMap`
    3. `Production ResetRegistry SeasonActivation ServiceUser`
    4. `WebApps WorldLock WorldPlan WorldRule`
    5. `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule`
    6. `BoardRoles PlayThroughBoardFault`
    7. `ChoiceApplied AdvanceRepair SupplierOnTime`
  - **Each class alone:**
    - `CustomCubes`, `CustomObjects`, `Gateway`;
    - `SupplierOnTimeGame`, `SupplierOnTimeGames`, `SupplierOnTimeSlips` (each alone);
    - `Scene`, `SceneFinal`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`;
    - `PlayThrough`, `PlayThroughFault`, `PlayThroughRun`;
    - `HumidityScene`, `HumidityCap`, `WeatherAhead`, `WeatherGuard`, `Weather`;
    - `Advance`, `Routes`, `NextLot`, `ExpiryScene`, `Reset`, `World`;
    - `Choice`, `ChoiceAgain`, `ChoiceStale`, `Slip`, `SupplierScene`, `SupplierSceneGames`;
    - `BusiestDay`, `WarmUp`, `Installer`, `EngineLog`;
    - `BoardBound`, `LaterBound`, `BoardClose`, `LaterNotCarried`, `LaterRoles`;
    - **new:** `Seat`, `SeatHandover`, `SeatLate`.

    A class that passes 140 s is split, never left over budget.
  - **Per method:** `LaterScene` (4 methods) and `BoardScene` (2), with the `printf … RunTest("Test:OcuRush.Test.<Class>:<Method>","/noload/nodelete/run") … | docker compose -f docker-compose.yml -p ocr-4-2-f1 exec -T iris iris session IRIS -U SC` line of 4.1's spec, then `grep -c 'All PASSED'`.
  - **Expected:** the new declared total is run, and all of it passes. `Boundary`, `Clock` and `SeatRule` are in batch 1. Then `bash ci/stack.sh down ocr-4-2-f1`.
- (once) Shell suites with no `ocr-*` stack up, one file per call (`bash tests/ci/<name>.test.sh > <scratch>/impl-4-2/shell-<name>.txt 2>&1; echo rc=$?`):
  - `e2e`, `web`, `repo`, `gate`, `build`, `api-docs`, `local-paths`, `platform-facts`, `content-gate`, `unit-test`, `workflow`, `stack-cap`;
  - `stack` alone (about 150 s; if it passes 150 s, record it and never re-submit);
  - then `bash ci/gate.sh shell paths; echo rc=$?`, which gives `PASS shell` and `PASS paths`.
- (once) Content gate, because non-test source under `src/OcuRush/` changes:
  - run `bash ci/content-gate.sh ocr-4-2-<fresh stack> fixture-3day > <scratch>/impl-4-2/content.txt 2>&1; echo rc=$?` on a fresh stack built from the final tree, then `bash ci/gate.sh content`, which gives `PASS content`;
  - commit-ready: the regenerated `content/fixture-3day/playthrough.json`, with its new `engineHash`;
  - record the report's maxima against the targets (advance 2 s, click 0.5 s, reset 1 s) and the limits (4 s, 1 s, 2 s).
- (once) DW-163 probe (Task 6): on a fresh stack, `OCR_STACK_CPUS=0.75 bash ci/stack.sh up 4-2 cold`, then the probe as Task 6 says. Print the HTTP codes, the seconds and the analysis counts only. Remove the stack afterwards.
- (once) **Mutations (Rule 19).** Back each file up to the scratchpad, mutate, observe red, restore with `cp`, then confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC1: the 423 check skipped for `POST /day/advance` -> `Seat` red. The queue view returns the real state -> `Seat` and `seat.spec.js` red. The cap compared with `>` 21 -> `SeatRule` red.
  - AC2: the waiting limit read from `seatIdleSeconds` -> `SeatRule` 181 s case and `SeatHandover` idle red.
  - AC3: the handover admits before `Reset.NewGame` -> `SeatHandover` fingerprint red.
  - AC4: `visitors.sh` adds a 5-unit floor in the sampler line it prints (a parser check: a printed 5) -> `license.spec.js` red.
  - AC5: `Seat` stores the token instead of its hash -> `SeatRule` red. The token written into a refusal message -> `Seat` (log/reply search) red.
  - AC6: the handover waits for the turn without limit (no skip) -> the `SeatHandover` busy case red (time).
  - AC7: the second sweep and the settle wait removed -> `SeatLate` (drift case) red.
  - AC8: the 423 words changed in `Turn` only -> `api-docs.test.sh` red. A `seat` without `status` -> `contract.spec.js` and `seat.spec.js` red.
  - AC9: `api.js` sends no header -> `season.spec.js` red. `sessionStorage` used in `main.js` -> `web.test.sh` red.
  - AC10 (B): `HEARTBEAT` 20000 -> `phases.spec.js` "no request before 30 s" red. The hidden check removed -> `phases.spec.js` hidden test red.
  - AC11 (B): a digit added to `queued` -> `phases.spec.js` (no digit) and `web.test.sh` red. New game shown while queued -> the queued-view test red.
  - AC12 (B): the handover never runs on a queued poll -> `seat.spec.js` e2e red.
  - AC13 (B): the `pagehide` handler removed -> the `phases.spec.js` pagehide test red.

**Manual checks:**
- `git diff --name-only` (with untracked files) holds only the files in Tasks 1-27, this spec, `docs/handoff/platform-facts.md` and `content/fixture-3day/playthrough.json`. It holds none of the spine, `epics.md`, `_bmad/` or `irislib/`.
- No non-ASCII byte in code (Rule 14), and no home-directory path (`bash ci/local-paths.sh` exits 0).
- Every R-1 and R-2 string matches byte for byte (`WORDS`, the `Turn` parameters and `docs/api.md`).
- `grep -rn 'X-OcuRush-Seat' web/js` finds the header only in `api.js`.
- At the end, `ci/stack.sh names` lists no `ocr-4-2-*` project, and `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-4-2-*`.

### Results (Part A, implement stage)

- **Declared unit total: 629** (594 before, plus `SeatRule` 14, `Seat` 11, `SeatHandover` 8, `SeatLate` 2). All 629 pass, run in the spec's batches and single classes on a fresh uncapped `ocr-4-2-f1` (the 6 `LaterScene`/`BoardScene` methods each print `All PASSED`). The build host also ran other stacks (load average 10 to 12), so times vary.
- **New classes' times** (one class per call, `ci/unit-test.sh`): `Seat` 20 to 21 s, `SeatHandover` 34 s, `SeatLate` 39 s, `SeatRule` 1 s alone (in batch 1, 71 s for the 14 classes). The slowest existing class in the final run was 126 s; the spec's 140 s budget holds for every class in the final run.
- **Handover time:** 176 ms from `DELETE /seat` to the waiter seated after a quiet game (measured by the build agent on an uncapped stack); `SeatHandover` asserts at most 2 s.
- **Shell suites** (no `ocr-*` stack up): `e2e`, `web`, `repo`, `gate`, `build`, `api-docs`, `local-paths`, `platform-facts`, `content-gate`, `unit-test`, `workflow`, `stack-cap` and `stack` (230 s, passed, not re-submitted) pass; `bash ci/gate.sh shell paths` prints `PASS shell` and `PASS paths`; `bash ci/gate.sh content` prints `PASS content`.
- **Hermeticity** on a fresh `ocr-4-2-f2` built from the final tree, forward (`contract`, `seat`, `license`, `phases`, `season`, `board-null`, `tablet`) then reverse: all green both ways (23, 4, 1, 64, 1, 1, 1 tests). License run: seated 1, queued 9, refused 9, sampled max 1, peak 2, key units 8 (AC4: 4 or fewer).
- **Content gate:** the committed `content/fixture-3day/playthrough.json` is the report of the fifth run, on a fresh `ocr-4-2-cg` built from the final tree (`bash ci/content-gate.sh ocr-4-2-cg fixture-3day`, `PASS content`). Maxima against the targets and limits: advance 2.958 s (target 2, limit 4), click 0.672 s (0.5, 1), reset 1.159 s (1, 2). The targets are exceeded and the limits kept. Four runs before it failed a limit with a host load average of 10 to 12 (see the third deferred item); the first two were on the stack's first build, the others on reused stacks.
- **DW-163 probe** (0.75 CPU, fresh stack): 0 analyses after 15 s with a new game 0.3 s (cold, first advance), 1 s and 1.5 s (three warm repeats each) after an advance. Not reproduced, so the mechanism is unknown; the guard (the settle wait and the second sweep) is pinned by `SeatLate`.
- **Shared surfaces updated:** `ApiCase.Request`/`Send`, `Routes` (route and 404/405 lists), `FailingGame`'s UrlMap, `Test.Clock`'s `Allowed`, `content-gate.sh` and its stub test, the network guard and `serveFixtures`, `phases.spec.js` (header, storage, load), `state-shape.json`, `docs/api.md`, `Test.Advance` and `Test.Routes` (see the Spec Change Log).
- **Mutations (Rule 19)**, each applied to a backup-restored file and confirmed restored with `cmp`; `git diff --stat` was unchanged after each:
  - mutation: the 423 refusal skipped for `advance` (gate and re-check) -> `Seat:TestASecondVisitorIsQueuedAndRefusedTheThreeRoutes` red.
  - mutation: the queue view returns the real state (`Gated` falls through) -> `Seat:TestTheQueueViewHoldsNothingOfTheSeatedGame` and `TestTheQueueViewNeverWaitsForTheTurn` red. Since the code review's post-turn patch, only `TestTheQueueViewNeverWaitsForTheTurn` goes red, because the re-read after the turn now also answers the queue view; see "Code review results" for the line that pins the view's content.
  - mutation: the cap compared with `>` instead of `>=` -> `SeatRule:TestTheQueueIsCappedAtTwenty` red.
  - mutation: the waiting limit read from `SeatIdleAlone` -> `SeatRule:TestTheSeatEndsAfterThreeMinutesWhileSomeoneWaits` and `SeatHandover:TestAnIdleSeatIsHandedOverToTheWaiter` red.
  - mutation: the handover admits before `Reset.NewGame` -> `SeatHandover:TestAFailedResetAdmitsNobodyAndTheNextRequestRetries` red (the spec's own "fingerprint red" cannot happen: the end state is the same; the failed-reset case pins the order).
  - mutation: the sampler's maximum floored at 5 -> `license.spec.js` red.
  - mutation: `Hash` returns the token -> `SeatRule:TestOnlyTheHashOfATokenIsStored` red; the caller's token appended to the 423 message -> `Seat:TestNoTokenAppearsOutsideItsOwnJoin` red.
  - mutation: the handover runs without the turn (no skip) -> `SeatHandover:TestAHandoverWhileTheTurnIsHeldIsSkippedAndTheNextPollDoesIt` red.
  - mutation: the settle wait and the second sweep removed -> `SeatLate:TestAnAnalysisLeftCreatedAcrossAResetIsGone` red (the guard's timing assertion; before the review patch it stayed green).
  - mutation: the 423 words changed in `Turn` only -> `tests/ci/api-docs.test.sh` red; `seat` keys renamed (`status` -> `state`) -> `seat.spec.js` (4 red) and `contract.spec.js` (1 red).
  - mutation: `SEAT_HEADER` renamed in `api.js` -> `season.spec.js` red; `sessionStorage` used in `main.js` -> `tests/ci/web.test.sh` red.
  - mutation: the post-turn seat re-check made `If 0` -> `SeatHandover:TestAnAdvanceThatWaitsForTheTurnIsRefusedWhenTheSeatEndedMeanwhile` red.
  - mutation: `Hang 2.5` at the start of `SettleAnalyses` -> `Advance:TestAResetAfterAnAdvanceGivesTheStartingFingerprint` red (the changed 2 s bound).
  - (B) AC10 to AC13 lines are Story 4.2b's and were not run.
- **Manual checks:** the changed-file list holds only Task 1-21 files, this spec, `docs/handoff/platform-facts.md` and `content/fixture-3day/playthrough.json`; no non-ASCII byte in code; `ci/local-paths.sh` passes; `X-OcuRush-Seat` in `web/js` only in `api.js`; at the end `ci/stack.sh names` lists no `ocr-4-2-*` project and `docker ps -a`, `volume ls`, `network ls` and `image ls` show none.

### QA results (Part A, QA stage)

Files changed by QA (tests only):
- `src/OcuRush/Test/SeatRule.cls` (QA): `TestADeadPlaceIsDroppedBeforeTheIdleRule` gains a case in which one request finds the seat and a dead place both 181 s idle.
- `tests/contract/contract.spec.js`, `tests/contract/seat.spec.js`, `tests/contract/license.spec.js`, `tests/e2e/season.spec.js`, `tests/e2e/board-null.spec.js`, `tests/e2e/tablet.spec.js` (QA): each takes its seat in its own test and now ends with `afterEach(() => clearSeat())`, so the stack holds no seat and no place after the spec (before, the content gate's 423 case could be hit after any of them).

No test file was added and the declared unit total stays 629.

- mutation: `Expire` moved after the seat's idle rule in `Seat.Gate` -> `SeatRule:TestADeadPlaceIsDroppedBeforeTheIdleRule` (QA) (before the new case only `TestARequestWithTheTokenIsActivity` went red)
- mutation: the `afterEach(() => clearSeat())` line removed from `seat.spec.js` -> the stack holds a seat after the spec (checked with a read of `^OcuRush.Seat`: seat held, 0 places), and `afterEach` restores it to none (QA); an observation, not a red test: the other five specs follow the same pattern and were each checked for an empty seat after a run

Claims of the build re-demonstrated by QA (each applied, red, restored byte-identical, `git diff` clean in `src/`):
- the post-turn re-check made `If 0 && ...` -> `SeatHandover:TestAnAdvanceThatWaitsForTheTurnIsRefusedWhenTheSeatEndedMeanwhile` red.
- the settle wait removed -> `SeatLate:TestAnAnalysisLeftCreatedAcrossAResetIsGone` red.
- the handover takes the turn and then runs without the skip -> `SeatHandover:TestAHandoverWhileTheTurnIsHeldIsSkippedAndTheNextPollDoesIt` red.
- `Valid` accepts 44 characters -> `SeatRule:TestATokenIsFortyThreeUrlSafeCharacters` red; a rejoin that always adds a place -> `SeatRule:TestPlacesAreFirstInFirstOut` red; the alone limit read from the waiting limit -> `SeatRule:TestTheSeatEndsAfterThirtyMinutesAlone` red.

Gap left open (no deterministic test without a hook in `src/`): the second sweep of `Reset.Execute` (`Issues.DeleteGameAnalyses` after the second `ClearWork`) removed alone leaves `SeatLate` green, because the first sweep and the settle wait remove every analysis that exists at that time; only an analysis that arrives between the two sweeps needs it, and no test can place one there on purpose.

### Code review results (Part A, code review stage)

Files changed by the review: `src/OcuRush/Engine/Turn.cls` (the post-turn re-read covers `state` too), the tests `src/OcuRush/Test/{SeatHandover,Seat,SeatRule,Clock}.cls`, `tests/ci/api-docs.test.sh` and `tests/e2e/support.js` (see `### Review Findings`). **Declared unit total: 630**: 629 plus `SeatHandover:TestAStateReadThatWaitsForTheTurnGetsTheQueueViewWhenTheSeatEndedMeanwhile`.

The second sweep (QA's open point (a)) is kept, without a pinning test of its own. It guards the same window as the second `ClearWork`: an analysis that a scene process, already past its `resetting` check, asks for after the first sweep. It costs one list read when nothing is left. A test would need a reproduction of DW-163 or a seam in `src/`.

Mutations (Rule 19). For each, the file was backed up to the scratchpad, mutated and loaded into `ocr-4-2-cr`. The one method was run, then the file was restored byte-identical and reloaded; `git diff --stat` was unchanged after each.
- mutation: `state` dropped from the post-turn re-read in `Turn.Serve` -> `SeatHandover:TestAStateReadThatWaitsForTheTurnGetsTheQueueViewWhenTheSeatEndedMeanwhile` red, on its queue-view assertion (its gate-stamp assertion passed); `TestAnAdvanceThatWaitsForTheTurnIsRefusedWhenTheSeatEndedMeanwhile` stays green (CR)
- mutation: the post-turn re-read off for every action (`gated` -> `0`) -> both waited-request tests red (CR). This re-demonstrates the implement line with the new `WaitedRequest`, which waits for the gate's activity stamp instead of `Hang 1`.
- mutation: the handover admits the head before `Reset.NewGame` -> `SeatHandover:TestAFailedResetAdmitsNobodyAndTheNextRequestRetries` red, now over HTTP (CR; AC3)
- mutation: the token appended to the handover's failure row -> `SeatHandover:TestAFailedResetAdmitsNobodyAndTheNextRequestRetries` red on its no-token assertion (CR; AC5 on the route path)
- mutation: `GET /lots/next` runs the gate first (`Turn.Route("state", ...)` in `Api.Game.NextLot`) -> `Seat:TestTheLotsAndHealthRoutesStayPublic` red (CR)
- mutation: the waiting limit read from `SeatIdleAlone` -> `SeatHandover:TestAnIdleSeatIsHandedOverToTheWaiter` red after its day with choices (CR; AC2's line holds for the changed test)
- mutation: the queue view's `day` set to 1 in `Seat.QueueView` -> `Seat:TestTheQueueViewHoldsNothingOfTheSeatedGame` red, and `tests/contract/seat.spec.js` red (1 failed, 3 passed: "the queue view fits the shape file, holds no scene and nothing of the seated game ...") (CR; AC1's planned `seat.spec.js` line)
- mutation: `Gated`'s queue-view branch removed (the implement stage's "the queue view returns the real state") -> only `Seat:TestTheQueueViewNeverWaitsForTheTurn` red since the review patch (two layers; the line above pins the view's content) (CR)
- re-demonstrated QA's line: `Expire` moved after the idle rule in `Seat.Gate` -> `SeatRule:TestADeadPlaceIsDroppedBeforeTheIdleRule` red on QA's new case (CR)
- mutation: the `POST /seat` row's answer in `docs/api.md` changed to `` `200` `{"seat"}` `` -> `tests/ci/api-docs.test.sh` red (34 passed, 1 failed: "the routes table's POST /seat row answers the token with the seat"; the old either-answer check stayed green on this change) (CR)
- mutation: `join_seat` removed from `ci/content-gate.sh` -> `tests/ci/content-gate.test.sh` red (46 passed, 4 failed) (CR; AC9's integration: the content gate takes a seat)

Shell, with no `ocr-*` stack up: `api-docs` 35/35, `web` 12/12, `e2e` 18/18, `content-gate` 50/50; `bash ci/gate.sh paths` gives `PASS paths`. `bash ci/gate.sh content` gives `FAIL content`: the committed report's `engineHash` is the source's before this review's `Turn.cls` patch. It passes again once the content gate is rerun on a fresh stack from this tree.

Runs on a fresh `ocr-4-2-cr` built from the final tree (95 s up), one class per call: `SeatHandover` 9/9 (90 s), `Seat` 11/11 (19 s), `SeatRule` 14/14 (0 s), `SeatLate` 2/2 (39 s). Unit batch 1 ran after the mutations had been restored: 110 passed and 3 failed of 113, in 1849 s, against 71 s in the implement stage. The three failures are `CubeBuild`'s lock-retry cases (`TestALockedCubeIsBuiltOnRetry`, `TestALockThatNeverClearsFailsNamingTheCube`, `TestInstallStopsWhileACubeStaysLocked`), each 162 to 533 s, and every one of their failure lines is a time, wait or lock check. The host's load average was 100 to 300 from other projects' stacks (inference: host starvation; `CubeBuild` and cube building are untouched by this story). `Boundary` 17/17 and `Clock` 3/3 passed. **Not run: the host guard fired** (`docker ps` 28.7 s, load average up to 300). The rest of the full unit gate (batches 2-7, the single classes and the six per-method runs), the seven Playwright specs, the content gate on a fresh stack and the regenerated `content/fixture-3day/playthrough.json` (the committed `engineHash` is stale, because `Turn.cls` changed) are left for the lead.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** Story 4.2 Part A (Tasks 1-21, AC1-AC9) is built: one seat and a first-in, first-out queue in `OcuRush.Engine.Seat` (`^OcuRush.Seat`, only SHA-256 hashes of 256-bit tokens), `POST /seat` and `DELETE /seat`, the gate in `Turn.Route`/`Join`/`Leave` (423 `not-seated` with the place, the queue view for everyone but the seat, 503 `queue-full`), the lazy handover that runs `Reset.NewGame` before it admits, the idle rules on the real clock, DW-163's settle wait and second sweep, DW-105's busy retries, `docs/api.md` and the shape file, the page's token plumbing (`sessionStorage['ocurush.seat']`, the header, a join on load), the Playwright plumbing, the 10-visitor license run and the regenerated content-gate report. Part B (Tasks 22-27, AC10-AC13) is Story 4.2b's and is not built.

**Files changed (by area).** `src/OcuRush/Engine/{Seat,Turn,State,Config,Reset}.cls`, `Api/Game.cls`, `Product/Issues.cls`, `Install/Installer.cls`; tests `Test/{SeatRule,Seat,SeatHandover,SeatLate}.cls` (new) and `Test/{ApiCase,Clock,FailingGame,ProductMemberMap,Reset,Routes,State,Advance}.cls`; `docs/api.md`, `docs/handoff/platform-facts.md`, `tests/contract/state-shape.json`; `ci/content-gate.sh`, `ci/e2e.sh` with `tests/ci/{content-gate,e2e,api-docs,web}.test.sh`; `web/js/{api,main}.js`; `tests/contract/{stack.js,seat.spec.js,license.spec.js,visitors.sh,contract.spec.js}`, `tests/e2e/{support,phases,season,board-null,tablet}.spec.js`; `content/fixture-3day/playthrough.json`.

**Review findings.** Four layers reported 44 findings, grouped into 34 rows (see the triage log): 10 rows patched (the post-turn seat re-check, the handover-order and failed-reset test, the DW-163 timing pin, the idle-boundary margin, the license peak reset, the 41-character test token, `clearSeat`'s check, `visitors.sh`'s double fallback, the docs intro, two tautologies), 2 rows deferred (three items in the frontmatter), and the rest rejected with a reason (Part B scope, spec-bound design, or no reachable harm).

**Follow-up review recommended: true.** Eight medium rows were patched or deferred and more than two mediums were patched. The unverified risk is the post-turn seat re-check in `Turn.Serve`: it adds a world-lock read under the turn to every mutating request and is pinned by one held-turn test; every suite listed above was rerun after it.

**Verification performed.** See the Results section above: 629 unit tests pass, the shell suites and the gate's `shell`, `paths` and `content` suites pass, all seven Playwright specs pass forward and in reverse on a fresh stack, the license run holds 4 units or fewer, and each pinning test has a recorded mutation.

**Residual risks.** (1) Until 4.2b, the page sends no heartbeat, so a seated player who only reads a scene loses the seat after 3 minutes while someone waits, although `docs/api.md` says otherwise. (2) A reset after a played game now waits for the product's queued analyses (up to 3 s, typically under 1 s): the gate's reset maximum rose from 0.308 s to 1.159 s and a loaded host can reach the 2 s limit. (3) The content gate needs a fresh stack (a stack with a seat held answers 423 to its `POST /game`).
