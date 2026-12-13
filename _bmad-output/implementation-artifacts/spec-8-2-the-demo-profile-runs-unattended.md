---
title: 'Story 8.2: The demo profile runs unattended'
type: 'feature'
created: '2026-12-13'
status: 'done'
baseline_revision: '23276b78becb3c06013e13550db9463adc153788'
baseline_commit: '23276b78becb3c06013e13550db9463adc153788'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/docs/handoff/platform-facts.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-8-context.md'
warnings: [oversized, multiple-goals]
deferred: []
---

<intent-contract>

## Intent

**Problem:** The demo cannot run a week with nobody watching. A restart keeps the old game, seat and queue. The engine log never purges, so once full it stays full, and health does not say so. Journals keep two days. Health reports only the version. A stuck forecast claim quietly stops live weather for the run. Reset fails once the product holds 1000 issues. Anyone can grow the call log without limit. `/ocurush` has no Content-Security-Policy. A visible tab can hold the seat forever while others wait. The images carry `OcuRush.Test`, and they carry `ocurushsvc`'s working password: measured in `scsecondary` and in the build's journal (P5).

**Approach:** Add a start duty. It runs once per production start, and an instance start is also a production start. It gives `ocurushsvc` a new password, clears the seat and queue, resets a game that has left its start, and purges the engine log. Health gains `ready`, `weatherMode`, `seat`, `queue` and `logFull`, and the compose healthcheck waits for `ready`. The Docker build seals the service password, so the image holds none that signs in, and it leaves `Test` out of `local` and `demo`. Each remaining item gets the smallest fix in the app:
- the log purge
- the journal setting
- the claim expiry
- the paged issue read
- the public call cap
- the CSP header
- the idle rule
- the teaser link

Add a demo compose override, an nginx proxy sample, a `demo` gate suite on a throwaway stack and a handoff note for the Planner.

## Boundaries & Constraints

**Always:**
- One installer (AD-15): Docker, IPM and the stacks call `Installer.Run`. The two- and three-argument calls behave as today.
- Profile differences are config values, plus the image contents (DW-46) and the demo journal days (AD-18).
- Test-only is `Installer.TESTONLY`, read from `Installer.cls` exactly as `tests/ci/package.test.sh:23` reads it.
- A start duty never runs during an install, and it runs at most once per production start.
- No secret is printed, logged or written by any new code, test or script. Tests compare passwords by digest or by a sign-in.
- The idle rule's numbers (5 min, 60 s) are the owner's (U-107). They are config defaults, never other values.
- Business logic reads `Clock.Today()` (AD-19). The real clock is used only for the log purge (provenance), the claim expiry (call timing) and the seat rules.
- Stacks are named `ocr-8-2-*` (`ocr-8-2p-*` was planning's), at most two `ocr-*` at once, each removed by its starter. The dev slot `c50-rush-a` / `ocurush-slot-a` / `SC` is for loading and compiling only.
- Gating play-throughs run in recorded weather (AD-19).
- Every new line a player or judge reads uses the exact words in Design Notes P1 to P4.

**Never:**
- Never change any pool, poll period, limit or queue of the product's own items, including the `Run Issue Analysis` pool (tracker issue 59). Never raise an AD-17 number.
- Never take an item that 8.2b owns: DW-173 (motion control), DW-206, DW-212, DW-213, DW-222, DW-225, DW-227, DW-228, or retro item 38 (per-address `/seat` limits, the hidden-seat cue, the turn-lock try, config range checks, the `data:` favicon, a second browser).
- Never take 8.3's README work beyond what this spec names.
- Never widen `OcuRushPlayer`, never change a shipped account, and never compile the product's production class.
- Never add a production item: AD-15 lists the items.
- Never amend the spine. The lead does that (Design Notes, "For the lead").
- Never publish, deploy or touch DNS. The Planner deploys.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|---|---|---|---|
| Instance restart | Demo stack, a player seated on day 2, one visitor queued; `docker restart` | After the healthcheck passes: health shows `ready` true, `seat` `free` and `queue` 0. The old token's `GET /state` shows seat `none`. The next `POST /seat` is seated at day 0 with a run above the one before the restart, and the world is at the starting fingerprint. The service password digest changed, and the gateway still signs in | The duty failed: a `restart-failed` engine-log row, `ready` stays false, and it is tried again 30 s later |
| Production restart | `Ens.Director.StopProduction`, then `StartProduction` | The same as the row above | as above |
| Untouched start | The first start of a container from a fresh image (game day 0, not `resetting`) | New password, seat cleared, log purged. No reset runs, so the install is not slowed | as above |
| During an install | `Run` adds `OcuRush Entry` while the build's production runs | The duty does nothing. `Run`'s last step records the current production start as done | |
| Health | `GET /ocurush/api/health` | 200 `{"status":"ok","version":"0.1.0","ready":true,"weatherMode":"live","seat":"taken","queue":2,"logFull":false}`. `seat` is `free` or `taken`, judged by the seat's idle rules with no write | Still not activity (AD-10) |
| Image contents (DW-46) | `local`, `demo` and `test` builds | `local`/`demo`: no `/opt/ocurush/src/OcuRush/Test` in any layer, 0 `OcuRush.Test.*` classes, no `/ocurush-test-probe`. `test`: the folder and classes are there | |
| Bad profile | `OCURUSH_PROFILE=prod` build | Fails before `iris session` with P2's words | |
| Sealed image (DW-40) | A fresh container of the `demo` image, IRIS not started (`--entrypoint`) | No file in the image holds the running container's password (count check). The build's last password does not sign in | |
| Pair kept (DW-40) | `EnsureServiceUser`, its credential write forced to fail | Returns the error. The user and the credential still hold the same working password | |
| Log purge | Rows older than `logKeptDays` (3), oldest-first ids, a `log-full` marker, span at `ROWMAX` | The purge deletes the rows older than the kept days, oldest first, stopping at the first newer row. It deletes the marker once the span is below `ROWMAX`. New rows are written again and `logFull` is false | A log still full within the kept days keeps its marker, and health shows `logFull` true |
| Journals | Demo install | `Config.Journal` `DaysBeforePurge` 1. `local`, `test` and IPM installs keep the instance's own value (2 measured, P4) | |
| Live fallback | Demo, `weatherUrl` unreachable, advance | The day's reading names its fallback code. The page shows the stand-in text. Health `weatherMode` stays `live` | as today |
| Stuck claim (DW-157) | A forecast row claimed, no outcome, older than `CLAIMSECONDS` (60) | `Needs` treats it as finished. A new fetch is armed, and the reading's fallback code is `forecast-expired`, not `no-series` | |
| Many issues (DW-106) | The product holds more than 1000 issues, game issues on later pages | Reset deletes every game issue through `ListAllRecords` (pages of 1000, at most 50) | Over 50 pages: reset fails naming it, as today's full-page error does |
| Public flood (DW-127) | `publicCallCap` reads of `GET /lots/next/...` in one run, then more | Every read is answered. Rows stop at the cap, and one `call-log-full` engine-log row is written for the run. A new game clears the count | |
| Proxy (DW-127, AD-18) | nginx sample in front of the demo stack | TLS. `/ocurush/...` passes and `/ocurush` gets a 301. `/csp/sc/`, `/csp/sys/...`, `/api/...`, `..` forms and `/ocurushx` answer 404. `lots/next` answers 429 past 5 r/s with a burst of 10 per address | |
| CSP (DW-166) | Any `/ocurush` file or its 404 | `Content-Security-Policy: default-src 'self'; img-src 'self' data:` | |
| Idle notice (DW-180) | Seated, someone queued, no game action for 300 s | The next seated reply carries `seat.idleNotice: {"passesIn": 60}` and starts the 60 s. The page shows P1 and reads again at `passesIn` | |
| Idle pass | 60 s after the notice, no game action, someone still waiting | The seat ends. The queue head is handed over (reset, then admitted) | as today's handover |
| Not cut off | A game action (`POST /game`, `/day/advance`, `/scenes/.../choice`) before the pass, or the queue empties | Notice cleared, clock restarted. Heartbeats and `GET /state` never clear it | |
| Alone | Nobody waiting | No notice and no pass, whatever the action clock says | |
| Teaser | A queued visitor, `demo` (`teaserLink` set) | The queue view's `teaser` holds the URL. The page shows P3 under the queue line. In `local`/`test` it is `null` and nothing is shown | |

</intent-contract>

## Code Map

- `Dockerfile` -- one `RUN` (:17-27): `iris start`, Load Installer, `Run("/opt/ocurush/","${PROFILE}")`. `COPY src` (:14) puts `Test` in a layer, so the exclusion needs a source stage. `.dockerignore` is shared by all profiles: leave it alone.
- `docker-compose.yml` -- the healthcheck (`qlist` + `UtilHome.csp`). Pinned by `tests/ci/repo.test.sh:138-141` (needs "qlist" and "curl") and `tests/ci/stack.test.sh:189-206` (stubbed iris/curl fail).
- `src/OcuRush/Install/Installer.cls` -- `STEPS` :19, `SEASONS` :22, `TESTONLY` :34 (no code reads it; `Walk` :211-228 loads whatever exists), `Run` :42-69, `Check` :88-99, `StepConfig`, `StepServiceUser` :274-281, `StepWeather` :378-389, `StepViewer`, warm-up `LastId`/`RemoveAfter` :500-533, final reset :705.
- `src/OcuRush/Engine/Config.cls` -- `^OcuRush.Config(key)` :34-43, `PROFILES` :12, `VERSION` :19, `StoreSeat(profile)` :76 (all profiles store the defaults), `StoreInstance` :111. `dashboardLink` :88 is the per-profile-link sibling for `teaserLink`.
- `src/OcuRush/Product/ServiceUser.cls` -- `EnsureServiceUser` :25-37. It makes the password (:29), sets the user through `Security.EnsureAccountInSys`, then `Ens.Config.Credentials.SetCredential` (:32). Every call rotates. Tests: `Test/ServiceUser.cls` (`TestStepRunsTwiceAndTheUserStillSignsIn` :63 compares `passwordDigest`, `TestThePasswordIsNeverShown` :263, `LogHoldsPassword` :249).
- `src/OcuRush/Production/DecisionAdapter.cls` -- `OnTask`: a pass every 0.02 s, skipped while `Reset.InProgress()`, runs as `_Ensemble`. Its doc says it makes no product call; that changes with the start duty. `OcuRush Entry` pool is 1 (P7).
- `src/OcuRush/Product/Production.cls:205` -- `ProductionStartedAt()` reads `^Ens.Configuration("csp","Activity",<prod>,"started")`. It changes on every start (P6). Its doc says "test support"; it becomes runtime.
- `src/OcuRush/Engine/Seat.cls`:
  - `^OcuRush.Seat` layout :6-18. `("seat")` = `$LB(hash, admittedAt, lastActive)` in `$ZHorolog` seconds. The doc at :16-18 says clearing at a restart is 8.2's.
  - `Now()` :34, `ViewOf` :71-84, `Gate(token,.view,.handover)` :109-140 (idle rule :119-120, activity stamp :122-132, handover flag :134), `Handover` :210-252, `Admit` :255-266, `Expire` :282-292, `QueueView` :305-312, `Clear` :316 (tests only today), `Age` :325.
- `src/OcuRush/Engine/Turn.cls` -- `Route` :100, `Join` :110, `Leave` :117, `NextLot` :136, `Serve` :156 (seated branch :188-224), `Gated` :266-312, `HandOver` :331-344, `Hold`/`Free` :62-71.
- `src/OcuRush/Api/Game.cls` -- `UrlMap` :63-73, `Health` :77-82 (`{status, version}` today; P2), `Join`/`Leave` :92-116, `State` :145-154, `NextLot` :184.
- `src/OcuRush/Api/Page.cls` -- `Serve` :37-59 sets only ContentType/CharSet (:53-56). Also add the CSP header in its not-found answer. `web/index.html:7` favicon `data:,`; no inline script or style anywhere (investigated).
- `src/OcuRush/Engine/Log.cls`:
  - `ROWMAX` 10000 :27, `CAPSOURCE` :30.
  - `LoggedAt` (UTC ISO, real clock) is indexed (`LoggedAtIdx` :78).
  - `Save` :197-212 writes the `log-full` marker at the span cap (:205-206) and drops entries after it (:204).
  - `Rows()` :218-223 is the id span. `RemoveAfter` :236-243 deletes from the top only.
  - The engine role holds no SQL `DELETE`; delete by object or global.
- `src/OcuRush/Store/CallLog.cls` -- no index. The only writer is `Gateway.Rest` (`Product/Gateway.cls:102`, row at :154; a failed save makes the call an error, :156-157). Public reads: `Turn.NextLot`, then `Lots.NextInStock` (`Engine/Lots.cls:75`, `ListRecords` at :92, context `{"run": Reset.Run()}`). These rows have no `Day`, so the player's view never shows them (`State.cls:253-266`). `Reset.ClearStore` :560-578 deletes `WHERE Run IS NOT NULL` (:571).
- `src/OcuRush/Engine/Reset.cls`:
  - `NewGame` :105, `Reset` :118, `Execute` steps :125-150. `ClearWork` runs twice (:132, :146).
  - `DeleteIssues` :499-510 has the 1000-row `ListRecords` (DW-106). `ANALYSISWAIT` 3 :68.
  - `RestoreTables` :241-251 also reads 1000-row pages. Its tables are bounded by the snapshot, so it stays.
  - `Product/Dataset.cls`: `ListAllRecords(apiName,.rows,context,filter,maxPages=50)` :148-165, `PAGEMAX` 1000 :13, the full-page error :136-138. Paging tests: `Test/DatasetPaging.cls` with `DatasetPageDouble`.
- `src/OcuRush/Engine/Weather.cls`:
  - `FETCHSECONDS` 3 :35.
  - `Needs` :254-263: a row with no outcome blocks refetch at :259. `WeatherRule.cls:208` `TestARefreshIsAskedOnlyWhenNothingCoversTheNextDay` pins it and must change with it.
  - `Choose` :269-284 (codes). `Prefetch` :352-430. `Make` :435-474, which writes the `weather-fallback` log row (:471).
  - `Store/WeatherCall.cls` has no time column. `Store/Queue.cls:42` `Claim`.
- `src/OcuRush/Product/Analysis.cls` -- `ClearSceneWork` :120-157 (`CLEARSECONDS` 30 :21, each locked delete about 10 s): the DW-239 bound.
- `web/js/main.js` -- timers :15-18 (`HEARTBEAT` 30 s), `takeSeat` :61-74, `render` status term :90-95, `delayFor` :124-149.
- `web/js/view.js` -- `WORDS` :38-49 (seat words), `seatNodes` :361-378 (queued :369-372).
- `tests/contract/state-shape.json` -- `seat` :6-43 (`status`, `position`; keys may be added :4). No `health`.
- `docs/api.md` -- seat :31-47, answers :20-26.
- `tests/ci/api-docs.test.sh` -- `numbers_agree` :230-245 regex-reads the seat sentences against `Config`.
- `ci/install-test.sh` -- `local`. It calls `OcuRush.Test.ServiceUser.LogHoldsPassword` :243, `Test.Production.WorkflowRoleInstalled` :458 and `Test.SynchDouble` :539/546. It also re-runs `Run` inside the container and compares, and the `Classes:` line names classes with no file under `/opt/ocurush/src`.
- `ci/stack.sh` -- the default profile is `test` (:43), so unit and e2e stacks keep `Test`. `PROFILES` :33. A restart gives a new host port when `OCURUSH_WEB_PORT` is empty (P6).
- `ci/gate.sh` -- `SUITES` and `suite_*`. `tests/ci/repo.test.sh` and `tests/ci/gate.test.sh` pin them.
- `ci/ipm-test.sh` -- `:255-278` checks Test absence on a package install: the model for the image checks.
- `.github/workflows/amd64-install.yml:36-43` -- `local`, live weather, with no weather assertion (retro item 27).
- `src/OcuRush/Test/` siblings to extend:
  - `SeatRule.cls` (in-process, `Age`; `TestTheSeatEndsAfterThreeMinutesWhileSomeoneWaits`)
  - `SeatHandover.cls` (HTTP; `TestAnIdleSeatIsHandedOverToTheWaiter`)
  - `EngineLog.cls`
  - `Routes.cls` (health :381, the log-cap burst :595)
  - `NextLot.cls`
  - `Reset.cls` (`TestAResetThatCannotClearTheIssuesStaysResetting` :311)
  - `WeatherAhead.cls` (`TestAStalledForecastDoesNotHoldTheAdvance` :206, `TestAFailedForecastIsNamedInTheFallback` :269)
  - `ServiceUser.cls`, `Installer.cls`, `InstallerFactsDouble.cls`
  - `Clock.cls` (`TestNoClassReadsTheClockOutsideTheAllowedUses` :245, with an XData `Uses` allow-list)
- `tests/e2e/seat-fixtures.spec.js` -- fixture routes plus `page.clock`, the model for the notice and teaser specs. `tests/e2e/heartbeat.spec.js` keeps its premise, because the action clock (300 s) is longer than its 75 s.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Engine/Config.cls`:
  - New keys with accessors: `seatActionIdleSeconds` 300, `seatNoticeSeconds` 60, `logKeptDays` 3, `publicCallCap` 1000, and `teaserLink` (demo `https://www.youtube.com/watch?v=Ejkxns9Mv6c`, else ""). Store them like `StoreSeat` and `dashboardLink`.
  - Add `DemoJournalDays` 1.
- `src/OcuRush/Engine/Restart.cls` (new) -- the start duty:
  - `Due()` makes no write. It returns 1 when `^OcuRush.Start("done")` is defined, differs from `Production.ProductionStartedAt()`, and no failure happened in the last 30 s.
  - `Run()` runs under `Turn.Hold`/`Free`; if the turn is held, it returns and the next pass tries again. In order it:
    1. calls `ServiceUser.EnsureServiceUser`;
    2. calls `Seat.Clear`;
    3. calls `Reset.NewGame` unless the game is at day 0 and not `resetting`;
    4. calls `Log.Purge`;
    5. sets `done` to the current start;
    6. writes one `restart` record row.
  - On an error it writes a `restart-failed` failure row and stamps the retry time.
  - `Ready()` returns `done` = the current start.
- `src/OcuRush/Production/DecisionAdapter.cls` -- `OnTask` calls `Restart.Due()` and, when it is due, `Restart.Run()` before its pass. Update the class doc.
- `src/OcuRush/Product/Production.cls` -- `ProductionStartedAt` doc: a runtime read now.
- `src/OcuRush/Product/ServiceUser.cls`:
  - `EnsureServiceUser` writes the user and the credential so that a failed second write leaves both on the old working password. P10 measured that a rolled-back `Security.Users.Modify` is undone; confirm with a committed control. The order and mechanism are the implementer's.
  - New `Seal()`: the user gets a random password that is never kept, and the credential is deleted.
- `src/OcuRush/Install/Installer.cls`:
  - `Run(root, profile, package = 0, image = 0)`.
  - A `StepJournal`: profile `demo` sets `Config.Journal` `DaysBeforePurge` to `Config.DemoJournalDays()` in `%SYS` (`New $NAMESPACE`). Other profiles change nothing.
  - The last step records `^OcuRush.Start("done")` = the current start. With `image` 1 it then calls `ServiceUser.Seal()`.
  - Store the new config keys.
- `Dockerfile`:
  - Add a `source` stage `FROM` the same pin. It `COPY src` and, unless `PROFILE` is `test`, removes `src/OcuRush/<TESTONLY>`. `TESTONLY` is read with the `package.test.sh` `sed`.
  - The final stage copies `src` from it.
  - The install `RUN` first checks `PROFILE` against `Installer.PROFILES` (read the same way) and prints P2 on failure.
  - The `RUN` calls `Run("/opt/ocurush/","${PROFILE}",0,1)`.
  - Update the header comment.
- `docker-compose.yml` -- the healthcheck also requires `"ready":true` from `curl -s http://localhost:52773/ocurush/api/health`. Update its comment.
- `docker-compose.demo.yml` (new) -- only `restart: unless-stopped` on `iris`, plus a comment naming `OCURUSH_PROFILE=demo` and the command `docker compose -f docker-compose.yml -f docker-compose.demo.yml up -d --build --wait`.
- `deploy/nginx-ocurush.conf` (new):
  - `listen 443 ssl` with cert paths `/etc/nginx/tls/fullchain.pem` and `privkey.pem`.
  - `location = /ocurush` returns 301 to `/ocurush/`.
  - `location ^~ /ocurush/api/lots/next/` has `limit_req zone=ocurush_lots` (`$binary_remote_addr`, 5r/s, burst 10, nodelay, status 429).
  - `location ^~ /ocurush/` proxies to `http://127.0.0.1:52773` with `proxy_read_timeout 120s`, above the code bound and the measured maximum (Design Notes M1).
  - `location /` returns 404.
  - Comments carry DW-239 (the measured maximum and the bound), DW-235 (a new game or handover within about 5 s of a choice waits about 4.8 s) and the outside check on `/ocurush/api/health` (`ready`, `logFull`).
  - Plain US English.
- `src/OcuRush/Api/Game.cls` -- `Health` adds `ready`, `weatherMode`, `seat`, `queue` and `logFull` (matrix). `seat` and `queue` come from a new pure-read `Seat.Status()`.
- `src/OcuRush/Api/Page.cls` -- send the CSP header on every answer, including the not-found one.
- `src/OcuRush/Engine/Log.cls`:
  - `Purge(keptDays)` deletes rows whose `LoggedAt` is older than now minus the kept days, in id order from the first id, stopping at the first newer row. It then deletes every `log-full` marker row when `Rows()` < `ROWMAX`.
  - `Full()` returns 1 while a marker row exists.
  - Update the class doc ("nothing purges it").
- `src/OcuRush/Engine/Reset.cls`:
  - `DeleteIssues` uses `Dataset.ListAllRecords("issues", ...)`.
  - The reset's finish calls `Log.Purge(Config.LogKeptDays())`.
  - `ClearStore` also kills the public-read counter.
- `src/OcuRush/Engine/Lots.cls` (`NextInStock`) -- count public reads in `^OcuRush.PublicCalls(run)` (`$Increment`). Past `publicCallCap`, call the gateway with `context.log` = 0 and write a `call-log-full` failure row once per run.
- `src/OcuRush/Product/Gateway.cls` -- `Rest` writes no call-log row when `context.log` is 0, and only then.
- `src/OcuRush/Store/WeatherCall.cls` -- add `ArmedAt` (UTC text, provenance clock), set when a row is made.
- `src/OcuRush/Engine/Weather.cls`:
  - `Parameter CLAIMSECONDS = 60`.
  - `Needs` and `Choose` treat a row with no outcome whose `ArmedAt` is older than that as expired: refetch armed, code `forecast-expired`.
  - Pass "now" in so both stay pure.
- `src/OcuRush/Engine/Seat.cls`:
  - `("seat")` becomes `$LB(hash, admittedAt, lastActive, lastAction, noticeAt)`. `Admit` sets `lastAction` = now.
  - `Gate(token, .view, .handover, action = 0)`: a seated request with `action` 1 stamps `lastAction` and clears `noticeAt`.
  - With a waiter and `now - lastAction >= SeatActionIdle()`, a seated request sets `noticeAt` = now if it is empty.
  - Any request ends the seat when `noticeAt` is set, a waiter remains and `now - noticeAt >= SeatNotice()`.
  - With no waiter, `noticeAt` is cleared.
  - `ViewOf` adds `idleNotice` (`{passesIn}` or null) for the seated view. `QueueView` adds root `teaser` (`Config.TeaserLink()` or null).
  - `Age` moves the new times too. Add `Status()`. Update the doc at :6-18 and `Clear`'s doc.
- `src/OcuRush/Engine/Turn.cls` -- `Gated` passes `action` 1 for `newgame`, `advance` and `choose`.
- `web/js/view.js`, `web/js/main.js`:
  - `WORDS.idleNotice` (P1) is shown in `#status` while `seat.idleNotice` is set, and a read is scheduled at `passesIn` + 0.5 s.
  - The queued view shows the P3 teaser link when `teaser` is set: `target="_blank"`, `rel="noopener noreferrer"`, no embed.
- `tests/contract/state-shape.json` -- optional `seat.idleNotice` (null or `{passesIn: integer}`) and root `teaser` (string or null).
- `docs/api.md` -- health keys, the idle rule sentence (5 minutes, 60 seconds), `idleNotice` and `teaser`.
- `tests/ci/api-docs.test.sh` -- `numbers_agree` also pins the new sentence against `Config`.
- `ci/install-test.sh`:
  - After the build, assert there is no `Test` folder, no `OcuRush.Test.` class and no `/ocurush-test-probe` (the model is `ipm-test.sh:255-278`).
  - Then copy `src/OcuRush/Test` into the container's `/opt/ocurush/src/OcuRush/Test` and compile it before the steps that call those helpers. Keep the second-run comparison valid: the `Classes:` line must not change.
- `ci/demo-test.sh` (new) -- builds `OCR_STACK_PROFILE=demo` `ocr-<key>-demo` with the override. It starts the proxy `nginx:1.28.0-alpine@sha256:30f1c0d78e0ad60901648be663a710bdadf19e4c10ac6782c235200619158284` with `--network container:<iris>`, the committed config, and a self-signed cert generated into `mktemp`. It checks AC1 to AC5, AC6's demo part (its `local` part is `ci/install-test.sh`'s; the unit stacks run the `test` image), AC7, AC9 and AC11's demo part as written, plus the container reading 53274 (DW-193), prints `elapsed=`, and removes the stack and the proxy on every exit.
- `ci/gate.sh` -- add suite `demo` (`bash ci/demo-test.sh`). Update `tests/ci/repo.test.sh` and `tests/ci/gate.test.sh` where they pin `SUITES`.
- `tests/ci/demo.test.sh` (new, static):
  - `docker compose -f docker-compose.yml -f docker-compose.demo.yml config` differs from the base file's only in `restart`.
  - The proxy file has no `location` that forwards a path outside `/ocurush/`, and it has the `limit_req`, `ssl` and a `proxy_read_timeout` of at least 120 s.
  - The Dockerfile reads `TESTONLY` and `PROFILES` from `Installer.cls` and has no literal `Test` folder name.
  - `docs/handoff/demo-deploy.md` names the same `proxy_read_timeout` as the sample and the December 15 amd64 action item.
  - Each check is also run against a broken copy.
- `tests/ci/stack.test.sh` -- add a case: the healthcheck fails when health is not ready.
- Unit tests:
  - `Test/SeatRule.cls` (5): the notice after 300 s with a waiter, none alone, a game action clears it, the pass 60 s after the notice and not before, heartbeats and `state` never clear it.
  - `Test/SeatHandover.cls` (1): the idle pass over HTTP with the reply key.
  - `Test/EngineLog.cls` (3): purge order, purge clears the marker and rows are written again, a full log within the kept days stays full.
  - `Test/Routes.cls` (2): health keys, and the CSP header on a file and on a 404.
  - `Test/NextLot.cls` (1): the cap and its one marker.
  - `Test/Reset.cls` (1): game issues on a second page are deleted (a paging double).
  - `Test/WeatherRule.cls` (2, and update :208): expired-claim `Needs` and `Choose`.
  - `Test/ServiceUser.cls` (2): pair kept on a failed write, `Seal` leaves no signing-in password.
  - `Test/Installer.cls` (2): the demo journal days and `local` untouched, `done` recorded by `Run`.
  - `Test/Restart.cls` (new, 5): `Due` cases, an install never due, the duty clears seat and queue and resets a day-2 game, an untouched day-0 start runs no reset, a failure is logged and retried after 30 s.
  - Add `Clock.cls` `Uses` entries for the new real-clock reads.
- `tests/e2e/seat-fixtures.spec.js` -- add: the notice words shown while `idleNotice` is set and a read at `passesIn`, the teaser link shown in the queued view only when `teaser` is set. `tests/e2e/phases.spec.js` -- no `securitypolicyviolation` event and no console CSP error while it plays.
- `content/rush-week/playthrough.json`, `content/fixture-3day/playthrough.json` -- regenerate on fresh stacks (the engine hash changes): `rush-week` on `local` with 2 CPUs, `fixture-3day` on `test`.
- `docs/handoff/demo-deploy.md` (new):
  - The override command and `.env` `OCURUSH_PROFILE=demo`.
  - The proxy sample, its certificate paths and its rate limit.
  - The measured DW-239 maximum and the code bound, and the timeout to set.
  - DW-235.
  - Health keys for the outside check (`ready`, `logFull`).
  - DW-193: verify at deploy that `docker compose up` accepts the sysctl and that `/proc/sys/net/ipv4/ip_local_reserved_ports` lists 53274.
  - The amd64 check at the first demo deployment, no later than December 15, is the Planner's action item.
  - A restart starts a new game.
  - Plain US English, no other project named.
- `docs/handoff/platform-facts.md` -- add `## The demo profile (measured, Story 8.2)` with P1 to P10 and M1 to M3, outside the tracker section (which stays at six facts).

**Acceptance Criteria:**
- AC1. Given a demo stack with a player seated on day 2 and a visitor queued, when the container restarts and, separately, when the production is stopped and started, then after each the healthcheck passes with `ready` true, `seat` `free` and `queue` 0. The old token reads seat `none`, a new visitor is seated at day 0 with a higher run, at the starting fingerprint, the service password digest changed and the gateway signs in (`ci/demo-test.sh`).
- AC2. Given the demo stack, when the forecast URL is unreachable and the day advances, then the reading names its fallback code and health's `weatherMode` stays `live`. Given a claimed forecast with no outcome older than 60 s, when the next day advances, then it arms a fetch and the code is `forecast-expired` (unit and `ci/demo-test.sh`).
- AC3. Given rows older than the kept days and a full log, when a new game starts (or the start duty runs), then the old rows go oldest first, the marker goes, health `logFull` is false and a new row is written. A log full of newer rows keeps `logFull` true. Given a demo install, when it finishes, then `DaysBeforePurge` is 1; a `local` install leaves 2.
- AC4. Given any profile, when `GET /ocurush/api/health` is called, then it answers 200 with the matrix keys, and `ci/health-check.sh` still passes.
- AC5. Given the override and the proxy sample in front of the demo stack, when `ci/demo-test.sh` probes it, then TLS answers. `/ocurush/` passes, and `/csp/sc/`, `/csp/sys/UtilHome.csp`, `/api/SC/...`, both `..` forms and `/ocurushx` answer 404. `tests/ci/demo.test.sh` shows the override changes only the restart policy.
- AC6. Given the Dockerfile (DW-46), when `local`, `demo` and `test` images are built, then `local` and `demo` have no `Test` folder in any layer (`docker history`/`docker save` of the image holds no `OcuRush/Test/` path), no `OcuRush.Test` class and no probe app. `test` keeps them. A build with `OCURUSH_PROFILE=prod` fails before `iris session` with P2.
- AC7. Given the demo image (DW-40), when it is built, then the service user's password is changed to a random value that is never kept, and its credential is deleted, in the same `RUN` step as the install (unit and Dockerfile checks); when a fresh container's files are searched for the running container's password, then there are 0 hits; the build's throwaway password may remain in the image's data and journal files and signs in nowhere. [AMENDED 2026-12-13 lead: restated at the surface that can be checked, see Spec Change Log; veto U-157] When the credential write in `EnsureServiceUser` is forced to fail, then the pair still signs in. `ci/install-test.sh` (`local`, one command) passes, and its `elapsed=` (two runs) is not higher than the base tree's (two runs) on the same host.
- AC8. Given more than 1000 product issues with game issues on a later page (DW-106), when a reset runs, then every game issue is deleted and the game is `ready`.
- AC9. Given a seated player mid-day (DW-127), when `GET /lots/next/...` is flooded past the cap directly and through the proxy, then the call log holds at most `publicCallCap` public rows for the run, with one `call-log-full` row. Through the proxy the excess answers 429, and a seated player's click during the flood is applied within AD-17's 1 s limit.
- AC10. Given a stack of this tree (DW-166), when the page loads and plays a day in Chromium, then every `/ocurush` answer carries the CSP header, and a day plays with no CSP violation. The dashboard link is served by the product under `/csp/sc` and is not covered (local only).
- AC11. Given a seated holder and a queued waiter (DW-180), when the holder makes no game action, acts, or the queue empties, then each Idle row of the matrix holds: in-process (`SeatRule`), over HTTP (`SeatHandover`), and in the page (fixture spec: P1 shown, read at `passesIn`). In the demo suite a waiter is seated after the pass, with the config lowered for the test and restored after.
- AC12. Given the demo stack, when a visitor is queued, then the queue view carries the teaser URL and the page shows P3. Given `local` or `test`, `teaser` is null.
- AC13. Given `docs/handoff/demo-deploy.md`, when it is read, then it states the measured DW-239 maximum with its method, the code bound, the 120 s timeout, DW-235, DW-193's check, the December 15 amd64 action item and the health keys. `tests/ci/platform-facts.test.sh` still passes.
- AC14. Given the final tree, when the content gates run on fresh stacks, then both reports pass first time with AD-17's limits, and `ci/gate.sh content` passes.

### Review Findings

Code review 8-2-cr-1 (2026-12-13, first full review; four layers on the same model; 62 rows, 25 entries after grouping: high 0, medium 7, low 18). `[patch]` entries are applied in the working tree; the ledger ids are in `deferred-work.md`.

- [x] [Review][Patch] (medium) U-156's owner changes were not applied: the teaser note now reads ": made by the author with Google Gemini (Veo), AI-generated." (`web/js/view.js`, `tests/e2e/support.js`, P3); the nginx sample carries the commented `set_real_ip_from <the terminator's address>;` and `real_ip_header X-Forwarded-For;` with one sentence on when to switch them on, also in the handoff note; the note states the upstream `127.0.0.1:52773` from `docker-compose.yml`, the `OCURUSH_WEB_PORT` rule and the 443/TLS sentence [`deploy/nginx-ocurush.conf`, `docs/handoff/demo-deploy.md`]
- [x] [Review][Patch] (medium) QA's `Test.Restart` log helpers copied `Test.EngineLog`'s (Rule 2), and the copy's `$ZTimeStamp` read had no `Clock` allow-list entry, so `Test.Clock` was red: the helpers are now `GameCase.SetLogAside`, `PutLogBack`, `LogAgo`, `PutLogRow` and `LogCount`, used by both classes, and the allow-list names `GameCase:LogAgo` [`src/OcuRush/Test/GameCase.cls`, `EngineLog.cls`, `Restart.cls`, `Clock.cls`]
- [x] [Review][Patch] (medium) AC11's "the queue empties: notice cleared, clock restarted" was half done (the notice was cleared, the game-action clock kept running): `Seat.Gate` now stamps `lastAction` on every gated request that finds nobody waiting, so the 300 s count only while a place waits (AD-10's "while someone is waiting ... for 5 minutes"; the docs' sentence already says so); new `Test.SeatRule.TestTheGameActionClockCountsOnlyWhileSomeoneWaits` [`src/OcuRush/Engine/Seat.cls`, `src/OcuRush/Test/SeatRule.cls`]
- [x] [Review][Patch] (medium) `Turn.Gated`'s game-action flag had no pin (no test sends a game action through a route while a notice runs): new `Test.SeatHandover.TestAGameActionOverHttpClearsTheNoticeAndKeepsTheSeat` [`src/OcuRush/Test/SeatHandover.cls`]
- [x] [Review][Patch] (medium) The duty's reset of a day-0 game still `resetting` had no pin: new `Test.Restart.TestADayZeroGameStillResettingGetsANewGame` [`src/OcuRush/Test/Restart.cls`]
- [x] [Review][Patch] (medium) `ci/demo-test.sh` read `Ens.Config.Credentials...Password` and called `Ens.Director` itself (AD-1's ci clause, U-36), with no check that it prints no secret: it now uses the lettered test-support methods `ServiceUser.StoredPassword` (only into a count of files), `ServiceUserState().passwordDigest` and `Production.RestartProduction` (status checked), and `tests/ci/demo.test.sh` checks it with three broken copies [`ci/demo-test.sh`, `tests/ci/demo.test.sh`]
- [x] [Review][Patch] (low) The sealed-image search could count 0 without searching (an empty password read, or files the exec user cannot read): it runs as root and fails on an empty read; its mutation is now shown (below) [`ci/demo-test.sh`]
- [x] [Review][Patch] (low) The demo suite's production stop and start statuses were unchecked [`ci/demo-test.sh`]
- [x] [Review][Patch] (low) The measured DW-239 maximum was stale: QA's re-measure through the final sample (23.77 s) is in the sample, the note and `platform-facts.md` M1; P5 there now records QA's 3 leftover files [`deploy/nginx-ocurush.conf`, `docs/handoff/demo-deploy.md`, `docs/handoff/platform-facts.md`]
- [x] [Review][Patch] (low) The FROM pin checks read only the first FROM line (the source stage): `repo.test.sh` now requires every FROM line to be the pin [`tests/ci/repo.test.sh`]
- [x] [Review][Patch] (low) The sample and note said only `/ocurush/` is forwarded, but the `~*` lots location also forwards `/OCURUSH/api/lots/next/...` (the same route, limited the same way): both now say so [`deploy/nginx-ocurush.conf`, `docs/handoff/demo-deploy.md`]
- [x] [Review][Patch] (low) No committed check that the final stage takes `src` only from the source stage (AC6's "any layer"): added to `tests/ci/demo.test.sh` with a broken copy
- [x] [Review][Patch] (low) `state-shape.json` let `idleNotice` be `{}`: a non-null notice now requires `passesIn` [`tests/contract/state-shape.json`]
- [x] [Review][Patch] (low) `Test.Installer`'s two start tests restored only `("done")` (the step kills `("retry")`): both put back the whole `^OcuRush.Start` [`src/OcuRush/Test/Installer.cls`]
- [x] [Review][Patch] (low) QA's duty purge test could stay green if a new game ran (its finish purges too): it asserts the run is unchanged [`src/OcuRush/Test/Restart.cls`]
- [x] [Review][Patch] (low) Wording: the demo suite's idle ok line said 5 s (the config is 4 s), its header claimed a 2-minute claim and "every /ocurush answer" for the CSP probe of three page paths; two check names in `local-paths.test.sh` and `api-docs.test.sh` were stale [`ci/demo-test.sh`, `tests/ci/local-paths.test.sh`, `tests/ci/api-docs.test.sh`]
- [x] [Review][Patch] (low) The triage log's G3 entry implied the demo suite pins the re-arm; corrected from QA's measurement (it pins `Needs`' expiry)
- [x] [Review][Patch] (low) AC7's restated "0 hits" clause had no demonstrated red: shown with a constant `NewPassword` (mutation line below)
- [x] [Review][Defer] (medium) DW-248 escalated owner=burndown: the spine text of AD-1 (h)/(i), AD-8, AD-14, AD-15's step list, AD-18 ("resets the world") and AD-19 (gating tests recorded) lags this story's decisions; the code follows the spec and the epic; the lead's Rule 20 call
- [x] [Review][Defer] (low) DW-249 wontfix-accepted: a failed log purge fails the whole duty (`Reset.Finish` only logs it)
- [x] [Review][Defer] (low, unverified) DW-250 wontfix-theoretical: `ready` could read the previous start before the production's auto-start; not reproduced in 3 restarts (the first health answer came after the duty)
- [x] [Review][Defer] (low) DW-251 wontfix-accepted: `Seat.Status` restates `Gate`'s and `Expire`'s end conditions; a test pins their agreement
- [x] [Review][Dismiss] (low) The build's throwaway password in 3 image files (DW-40's residual): by design under the restated AC7 (veto U-157); no cheap, safe change removes all three copies (see the review's decisions)

Rejected (20):
- (low) A visitor seated between a start and the duty loses the seat: in 3 instance restarts the duty's `restart` row came about 0.05 s after the production's start and health answered only after it, so the window is a fraction of a second; a guard on every route adds refusals and words.
- (low) A held turn makes each `OcuRush Entry` pass wait up to 5 s while the duty is due: only right after a production restart with a request holding the turn, and the duty then resets that game.
- (low) `Seat.Clear` kills the seat without the world lock after a 10 s wait: the duty holds the turn, so no advance or reset holds the world lock that long.
- (low) `logKeptDays` 0 or blank purges the whole log: only an operator's config write; config range checks are Story 8.2b's (retro item 38).
- (low) The first reset after many aged rows deletes up to 10,000 rows: each reset purges only the rows that crossed the line since the last one; the demo host's timings are Story 8.2b's.
- (low) `publicCallCap` changed in the middle of a run gives no marker or two: only an operator's change mid-run.
- (low) Issues added between page reads shift the pages: P8 measured no growth of the product's issues, and the reset stops the game's own work first.
- (low) A re-armed claim whose first request is still queued fetches twice: a request is still queued after 60 s only with the item stopped; the fetch has a 3 s bound.
- (low) A future `armedAt` never expires: needs the real clock stepped back past the claim; the fix is a guard branch.
- (low) The Dockerfile's message when `PROFILES` cannot be read: needs a reformatted `Parameter` line, which `tests/ci/demo.test.sh` and `package.test.sh` read the same way.
- (low) A `PROFILE` given as a comma list passes the Dockerfile's check: the build still fails, in `Installer.Check`, with the installer's words.
- (low) `wait_ready` counts tries, not seconds: `OCR_DEMO_LIMIT` bounds the whole run.
- (low) `install-test.sh` counts rows whose code is not `restart`: `Record` always sets a code, and the test makes one start.
- (low) An IPv6 client rotating addresses in its /64 gets a fresh limit each: the engine's per-run cap bounds the call log whatever the address; per-address `/seat` limits are Story 8.2b's.
- (low) A re-install that starts while a duty runs: needs an install started within the duty's second after a production start.
- (false) The removed single-page issue read let any count reset: it failed at 1000 issues; the paged read fails only past 50 pages.
- (low) The duty's 30 s retry reads the seat clock: it reads `Seat.Clock` as the handover's retry does; no new clock read.
- (low) `ServiceUser.SignIn` calls the API without a call-log row: test support under letter (i), called only by `Test.ServiceUser`.
- (low) AC1's demo-suite half proves less than the QA block says: the fix is an edit of the spec's QA record; `Test.Restart` pins the duty's reset.
- (false) `Test.SeatRule` sees only a null teaser: `ci/demo-test.sh` section 8 and the fixture spec pin the string case.

## Spec Change Log

- 2026-12-13, review finding E4 (the capitalized `api` segment bypassed the lots limit; verified on a throwaway stack: `/ocurush/API/lots/next/x` is answered by the lot lookup). Amended: the Task for `deploy/nginx-ocurush.conf` named `location ^~ /ocurush/api/lots/next/` and `location ^~ /ocurush/`. Built as `location ~* ^/ocurush/api/lots/next/` (the limit) and a plain-prefix `location /ocurush/`, because a `^~` prefix keeps nginx from trying a regular expression. Known-bad state avoided: a limit that holds only for the lowercase path. KEEP: the 5 r/s, burst 10, 429 and one `proxy_read_timeout` of 120 s; `tests/ci/demo.test.sh` and `ci/demo-test.sh` pin the form and the capitalized probe.
- 2026-12-13, lead (QA finding on AC7's image clause): "the build's last password does not sign in" cannot be checked on an image, because the first production start rotates the password, and QA measured the throwaway build password still in 3 image files (`mgr/journal/20261213.002`, `mgr/IRIS.WIJ`, `mgr/sc/data/scsecondary/IRIS.DAT`), where it signs in nowhere because `Seal` changed the password and deleted the credential in the same `RUN` step. Amended: AC7 states that surface (QA's wording). KEEP: AD-13's "no image holds a password that signs in"; the running password in 0 files of a fresh container; the failed-credential-write pair. Reported to the owner as veto U-157.
- 2026-12-13, code review, owner answer U-156: P3's text was ": made by the owner with Google Gemini (Veo), AI-generated."; it is now ": made by the author with Google Gemini (Veo), AI-generated." (reader-facing text names "the author"), changed in `TEASER.note` of `web/js/view.js` and its copy in `tests/e2e/support.js`. KEEP: the link words "Teaser (30 s)", the URL, the new tab, no embed, demo only. `docs/handoff/teaser-asset.md` is a handoff note, not visitor text, and keeps its words.
- 2026-12-13, public words: P1 to P4 are used as written. "Teaser (30 s)" is held as `TEASER` in `web/js/view.js` and `tests/e2e/support.js`, outside `WORDS`, because `tests/ci/web.test.sh` forbids digits in `WORDS`; the page text is P3 exactly.

## Review Triage Log

### 2026-12-13 -- Review pass
- verdicts: 39 findings -- high 0, medium 9, low 25, false 5, maybe-false 0
- findings (blind-hunter `B`, edge-case-hunter `E`, verification-gap `G`, intent-alignment `A`; a gap finding arrives pre-verified):
  - `[low]` `[reject]` B1 `Log.Full` walks the log back from the newest row on every health call -- the log is purged to 3 days at every reset and start, so it is small in practice; at its 10,000-row worst the walk is a few milliseconds of global reads. A bounded or flagged read adds state or changes "a marker row exists" (spec). reopen_if: a health poll measures above 50 ms.
  - `[low]` `[reject]` B2 `Purge` frees exactly one row of a full log, so the marker stays and `Save` writes a second marker -- needs a span of exactly `ROWMAX` after the purge; the extra marker is harmless and both go at the next purge.
  - `[low]` `[reject]` B3a a holder can keep the seat with refused game actions -- spec D7 and AD-10 count any request to a game-action route as activity, also when refused (U-107); the 3-minute and 30-minute limits still end a seat that only sends heartbeats.
  - `[low]` `[patch]` B3b `docs/api.md` says a refused game action counts, and also that a 400 bad-request choice does not -- the sentence of the idle rule now says "also when it is refused after the seat is checked (a choice answered 400 bad-request does not count)". Fix applied.
  - `[low]` `[reject]` B4 `ServiceUser.StoredPassword` and `SignIn` are test support in a product class -- the demo suite runs against an image that holds no test class, so its digest and sign-in checks need them in the product; no route reaches them and `Boundary` pins the exception list (exception (i)).
  - `[low]` `[reject]` B5 the CSP has no `frame-ancestors`, `base-uri` or `form-action`, and the sample sets no HSTS -- the spec gives the exact header (D10); more headers are hardening outside this story.
  - `[low]` `[reject]` B6 the sample limits only `lots/next` -- the per-address limits of `/seat` belong to 8.2b (retro item 38, the spec's Never list); nginx's body limit is its default 1 MB.
  - `[low]` `[reject]` B7 the teaser link and its caption are fixed -- the link is the spec's `teaserLink` and the words are P3 (veto window U-155, U-156 filed with "keep").
  - `[low]` `[reject]` B8 `ci/health-check.sh` does not check `ready` -- AC4 says it still passes; the outside alarm is the Planner's poll of the keys the note names.
  - `[low]` `[reject]` B9 a failed `Run` leaves `done` removed, so `ready` stays false -- by design: a half-installed instance is not ready, the failure is loud (the healthcheck never passes) and a successful `Run` repairs it.
  - `[low]` `[patch]` B10 the note says `ci/demo-test.sh` asserts the sysctl "on a test stack" -- it is a demo stack: the note now says "throwaway demo stack". The other gaps (nginx reload, log rotation, rollback) are outside AC13's list.
  - `[medium]` `[patch]` B11 the sealed-image check proves less than it claims -- see G1.
  - `[low]` `[reject]` E1 an install that fails after `Kill ^OcuRush.Start("done")` never becomes ready -- same as B9.
  - `[low]` `[reject]` E2 `Ready` is true while the production is stopped -- the spec defines `Ready` as `done` equal to the current start (D3); a stopped production is seen by the Planner's own checks.
  - `[low]` `[reject]` E3 `Full` scans the log per health call -- same as B1.
  - `[medium]` `[patch]` E4 the lots limit is case-sensitive -- verified on a throwaway test stack: `/ocurush/API/lots/next/x` is answered by the lot lookup, so a capitalized `api` bypassed `limit_req`. The sample's lots location is now `~*` and the general one a plain prefix; `ci/demo-test.sh` probes the capitalized path (429 expected) and `tests/ci/demo.test.sh` checks the form, each red on the case-sensitive form.
  - `[low]` `[reject]` E5 a forecast row armed before this change has no `ArmedAt` and never expires -- every reset clears the rows and the start duty resets the game at every restart, so no such row outlives the deploy (S3).
  - `[low]` `[reject]` E6 the idle notice hides a read-error or refusal line for up to 60 seconds -- one status line carries one message and the notice is the time-critical one.
  - `[low]` `[reject]` E7 the Dockerfile exits 1 with no message when TESTONLY cannot be read -- needs a changed `Parameter` line, which `tests/ci/demo.test.sh` and `package.test.sh` read the same way.
  - `[medium]` `[patch]` E8 the demo suite's sealed-image count passes with no `Seal` -- see G1.
  - `[false]` `[reject]` E9 both `playthrough.json` reports are stale -- they are regenerated from gate runs on the final tree (`ci/gate.sh content` PASS).
  - `[low]` `[patch]` E10 `docs/api.md` says a choice counts when refused -- same as B3b.
  - `[medium]` `[patch]` G1 DW-40 sealed image: the demo suite searches a never-started container for the password the first start makes, which is absent with or without `Seal` -- fixed where it can be: `Test.Installer.TestTheImageFlagSealsTheServiceUser` (the image flag seals), `tests/ci/demo.test.sh` (the Dockerfile passes the flag, red on `,0,0)`), with `Test.ServiceUser.TestSealLeavesNoPasswordThatSignsIn`. A sign-in with the build's last password is not possible on a never-started container (the first production start rotates it). Residual risk in `## Auto Run Result`.
  - `[medium]` `[patch]` G2 `Seat.Status` is tested only for a fresh and an empty seat -- `Test.SeatRule.TestTheStatusFollowsTheIdleRulesAndWritesNothing` ages the seat past each limit and the notice's pass and a place past its idle time; red when `Status` reports `taken` for any seat row.
  - `[medium]` `[patch]` G3 DW-157 live path: the writers of `ArmedAt` and the re-arm are unpinned and the demo suite's "armed" count is always 1 -- `Test.WeatherAhead.TestAClaimWithNoOutcomeExpiresAndIsArmedAgain` (a fresh claim blocks, a 2-minute claim is armed again and gets an outcome; red when the re-arm is off) and the demo suite now counts rows armed after 2000. [Corrected 2026-12-13 code review, from QA's measurement: that count pins `Needs`' expiry (once the stuck row counts as expired, `Ahead` arms the next day's row), not the re-arm of the stuck row; the re-arm line alone does not turn the demo suite red, and only the unit test pins it.]
  - `[medium]` `[patch]` G4 "a new game forgets the count" cannot fail -- the test now asserts the old run's `^OcuRush.PublicCalls` node is gone; red when the `Kill` is removed.
  - `[low]` `[patch]` G5a `ci/demo-test.sh` "the notice did not count down" compares 3 with 3 -- it now waits one second and expects at most 2.
  - `[low]` `[reject]` G5b the new `EngineLog` tests set the log aside and assert whole-log content -- they hold the global's content they assert on and restore it; a concurrent writer in that window is theoretical (the production writes the log only on a failure or a start).
  - `[low]` `[reject]` G5c `Routes` health asserts `logFull` 0 for state it does not create -- the base class removes the rows after each test's mark, the marker included (`GameCase.OnAfterOneTest`), and the class passes alone and in the full run.
  - `[low]` `[reject]` G5d mutation lines missing for the page-side specs and for the demo-suite halves of AC5 and AC9 -- every AC has one demonstrated mutation on its pinning test (Rule 19); AC9's proxy half now has an observed red (E4).
  - `[low]` `[reject]` Go1 `Log.Full` scan -- same as B1.
  - `[low]` `[reject]` Go2 a failed re-install leaves `ready` false -- same as B9.
  - `[medium]` `[patch]` A1 divergence 1, the sealed check at the image -- same as G1.
  - `[low]` `[reject]` A2 divergence 2, the CSP is on the page class only -- the Task and the matrix name `Page` (a file or its 404); the API answers JSON, which a CSP does not govern. No document claims more.
  - `[false]` `[reject]` A3 divergence 3, the demo suite plays its first days in the demo's live mode -- the spec's rule is for gating play-throughs (the content gates, which ran recorded); the restart cases check the seat, queue and reset, and AC2 needs the live mode.
  - `[medium]` `[patch]` A4 divergence 4, the stuck-claim path is exercised only in the demo suite -- same as G3.
  - `[false]` `[reject]` A5 divergence 5, the purge also runs at every reset's finish -- the spec's Task for `Reset` says so ("the reset's finish calls `Log.Purge`") and AC3 says "when a new game starts".
  - `[false]` `[reject]` A6 divergence 6, the duty is reached only through the production's adapter -- spec D1 chooses that; `Test.Restart` drives `Run`, and `ci/demo-test.sh` drives the adapter through two real restarts.
  - `[false]` `[reject]` A7 divergence 7, the page reads at `passesIn` plus 0.5 s -- the Task says "a read is scheduled at `passesIn` + 0.5 s".

## Design Notes

**Governing decisions:**
- AD-18: profiles, restart, log days, journals, health, override, proxy, the demo-profile suite.
- AD-10 as amended by U-113: activity, timeouts, and the idle rule DW-180.
- AD-13: no `%All`, secrets, the service user, `/ocurush` only through the proxy.
- AD-15: one installer, its steps, and the image call.
- AD-17: no timing may move.
- AD-5: the reset at restart and handover; a game never survives.
- AD-19: real clock only for provenance, call timing and the seat.
- AD-9: additive keys in the contract.
- AD-12: throwaway stacks and the new suite.
- AD-1 (g)/(h): product reads; the start read becomes runtime.
- AD-8 and AD-14: the call log, public task-2 reads and the weather.

No AC contradicts an AD's Rule. Notes for the lead are below.

**For the lead (Rule 20; this spec does not amend the spine):**
1. AD-13: `ocurushsvc` gets a new password at every production start. An image built by the Dockerfile holds none that signs in (`Seal`).
2. AD-15: `Run` gains `image` (the Dockerfile passes 1). The Deferred note's "one `RUN` step" now has a `source` stage before it, which only copies and filters files.
3. AD-18: besides `Config`, profiles differ in the image contents (`Test` only in `test`) and in the demo's journal days. "On start" is implemented as the first `OcuRush Entry` pass after a production start, and an instance start is also a production start.
4. Stack row: nginx 1.28.0 (BSD-2-Clause), test and sample only (veto window, below).
5. Engine State convention: new globals `^OcuRush.Start` and `^OcuRush.PublicCalls`.

**Consumes:**
- The seat (4.2), the reset (2.3, 7.2), the weather (3.3c), the gateway and call log (1.3, 3.2), the installer (1.2, 8.1), `TESTONLY` (8.1).

**Consumed-by:**
- 8.2b: measures this demo profile on the demo host.
- 8.3: the README states that a restart starts a new game, the one-command install (unchanged), the teaser and the IPM note.
- The Planner: the deploy note.

**Integration ACs:** AC1 (consumer: `OcuRush Entry`'s pass, which reads `Restart.Due` and produces a cleared seat and a reset world, observed over HTTP), AC5 and AC9 (consumer: the nginx sample, which reads the app's routes and produces 404 and 429), and AC11 (consumer: the page, which reads `seat.idleNotice` and produces P1).

**Ledger inbox:**
- DW-40 by AC7.
- DW-46 by AC6.
- DW-106 by AC8. The long-running count is P8; 8.2b re-reads it on the demo host after its run.
- DW-127 by AC9 and AC5.
- DW-157 by AC2.
- DW-166 by AC10.
- DW-180 by AC11.
- DW-193 by AC13: the handoff note, plus `ci/demo-test.sh` asserting that the container reads 53274.
- The engine log U-41 (c) and U-46 (1), (2) by AC3 and AC4.
- The teaser by AC12.
- Epic 3 retro item 27, addressed: the live-weather path gets its assertion in the `demo` suite (AC2: a live reading or its named fallback, with `weatherMode` `live`). The amd64 workflow stays on `local`, which proves the judge's install. Nothing is declined.

**Extend, don't copy:**
- The image checks copy `ipm-test.sh:255-278`'s three reads into `install-test.sh` and `demo-test.sh` (inline helpers, as 8.1 decided).
- `Seat` extends `Gate`/`ViewOf`/`Age`.
- `Log.Purge` is the front-end sibling of `RemoveAfter`.
- `teaserLink` follows `dashboardLink`.
- `Restart.Run` follows the installer's reload pattern (`Turn.Hold`, `Seat.Clear`, `Reset.NewGame`).
- The reset uses the existing `ListAllRecords`.
- `demo-test.sh` follows `ipm-test.sh` (stack cap, `elapsed=`, removal on every exit).

### Measured (plan stage, arm64 Mac, 2026-12-13, throwaway stack `ocr-8-2p-demo` built from f5c74c0 with the demo profile, plus probe container `ocr-8-2p-proxyprobe`, both removed)

- **P1.** The stack was healthy, the production was running, and `weatherMode` was `live` (api.weather.gov reachable).
- **P2.** Health answered `{"status":"ok","version":"0.1.0"}`. `/ocurush/` answered 200 with `Content-Type` and `CACHE-CONTROL: no-cache`, and no CSP header.
- **P3.** `Config.Journal`: `DaysBeforePurge` 2, `BackupsBeforePurge` 2, `FileSizeLimit` 1024, `CompressFiles` 1. Tasks `Switch Journal` and `Purge Journal` exist.
- **P4.** Journal size and growth:
  - The image's journal folder held 64 MB after the build.
  - Five Rush Week games through `PlayThrough.Run` took 81 s, passed, and wrote 42.6 MB of journal (about 8.5 MB a game).
  - So at the default two days, a busy demo keeps about twice a day's games' journal.
- **P5.** The 32-character service password, checked by count only and never printed, is in `mgr/sc/data/scsecondary/IRIS.DAT` and in the build's journal file. Both are in the image.
- **P6.** `docker restart`:
  - Healthy in 8 s. The production auto-started, and `ProductionStartedAt` changed (08:39:53.008 to 08:43:14.161).
  - `$ZHorolog` restarted at 4.8 s. `^OcuRush.Seat("seat")` survived, and the old token read seat `none` only because its stored times (188 s) were past the new uptime.
  - The run and the world were unchanged.
  - The stack's host port changed (`ci/stack.sh` leaves `OCURUSH_WEB_PORT` empty), so `demo-test.sh` re-reads the port after a restart.
- **P7.** Pools: `OcuRush Entry` 1, `Scene` 12, `Choice` 12, `Weather` 2, `Workflow` 1.
- **P8.** `SC_Data.Issue` held 0 rows 3 minutes after the start, after the five games (each reset deletes its game's issues), and about 10 minutes into the instance's life. The product's own issues did not grow in that time. 8.2b re-reads the count on the demo host.
- **P9.** Proxy probe: nginx 1.28.0-alpine in the iris container's network namespace, TLS 8443, the sample's locations.
  - `/ocurush/` and `/ocurush/api/health` answered 200, and `/ocurush` 301.
  - `/csp/sc/`, `/csp/sys/UtilHome.csp`, `/api/SC/scdata/v1/issues`, `/ocurush/../csp/sys/...`, `/ocurush/%2e%2e/...`, `/ocurushx` and `/ocurush-test-probe/` answered 404.
  - A burst from one address passed 6 requests, then answered 429. Another address (127.0.0.2) had its own allowance.
- **P10.** A `Security.Users.Modify` of `ocurushsvc`'s password inside `TSTART`, then `TROLLBACK`, left the credential's password signing in (200). One observation with no committed control: the implement stage confirms it.
- **M1, for the implement stage: the DW-239 maximum.**
  - Code bound: the turn lock (5 s), plus two `ClearWork` calls of at most 30 s each plus the last locked delete (about 10 s each), plus `ANALYSISWAIT` (3 s). That is about 88 s.
  - Method: 7.2's recipe on a test-profile stack through the proxy sample. The issue is closed over the data API 0.5 s after a choice, so the scene process waits inside the product's 25 s check. Then `POST /game`, and `DELETE /seat` with a waiter, 10 trials each. Record the maximum, which the note and the sample comment carry.
- **M2.** The demo suite's `elapsed=`.
- **M3.** `ci/install-test.sh` `elapsed=`, base tree and this one on one host.
- **Measured while implementing (arm64 Mac, 2026-12-13, stacks `ocr-8-2-*`, all removed):**
  - **M1, the DW-239 maximum: 23.75 s.** Through `deploy/nginx-ocurush.conf` (nginx 1.28.0 in the stack's network namespace, TLS) on a test-profile stack: a seated player advanced to day 1 and chose the expiring-stock scene's first option, a job closed its issue over the data API 0.5 s later, and, once the choice read `applied` and the issue cache was noted as triggered, `POST /game` took 23.60 to 23.75 s (10 trials) and `DELETE /seat` with a visitor waiting 23.60 to 23.67 s (10 trials); the scene process was still held in all 20. The code's bound stays about 88 s; the sample's `proxy_read_timeout` is 120 s.
  - **M2, `ci/demo-test.sh`: `elapsed=77` and `elapsed=76`.**
  - **M3, `ci/install-test.sh`: `elapsed=69` and `elapsed=74` on this tree; 72 and 73 on the base tree.** `ci/ipm-test.sh` read 47 s and 21 s.
  - **Declared unit total: 795** (770 before, 25 added: SeatRule 5, SeatHandover 1, EngineLog 3, Routes 2, NextLot 1, Reset 1, WeatherRule 2, ServiceUser 2, Installer 3, Restart 5).

### Decided in-stage

- **D1. The start duty runs in `OcuRush Entry`'s adapter pass.** That pass runs only once the production runs, as `_Ensemble`, every 0.02 s. The other options:
  - `%ZSTART` is a routine in `%SYS`, outside our package.
  - A host's `OnInit` runs before the production is up, and once per pool job.
  - A new item would change AD-15's list.
  
  `^OcuRush.Start("done")` compared with `ProductionStartedAt` makes the duty once per start. The installer recording `done` keeps installs out.
- **D2. An untouched day-0 game is not reset at start.** It is at the starting fingerprint already, so the first container start does not slow the install.
- **D3. The healthcheck waits for `ready`.** Tests and judges then never race the start duty, and the one command returns when the game is playable.
- **D4. The engine log keeps 3 days in every profile.** It is purged at every new game and at every start. A log full of newer rows stays full and says so (U-46 (1)).
- **D5. The public call-log cap is a per-run counter with one marker.** Reads past it are answered and not logged. A new game resets the count. The other option, deleting the oldest row, needs an index on a table with none.
- **D6. The claim expiry is 60 s.** That is 20 times `FETCHSECONDS`.
- **D7. The idle notice's 60 s start when a seated reply first carries it,** so the holder always has the whole minute. A hidden tab never reads and is ended by the 3-minute rule as today. Any request to a game-action route with the token counts as a game action, even if refused, as AD-10 counts activity.
- **D8. The override sets only `restart: unless-stopped`.** The base file already binds `127.0.0.1:52773`, where the host proxy points.
- **D9. The proxy timeout is 120 s, above M1's bound.** The `lots/next` limit is 5 r/s with a burst of 10, which is plenty for a person trying task 2.
- **D10. CSP is set in the app,** so every install gets it. It is `img-src 'self' data:` for today's favicon; 8.2b owns the favicon change.
- **D11. `install-test.sh` copies `Test` in after checking the image has none.** The `local` checks it makes need those helpers, and the image stays clean.

### Decided in-stage (veto window)

- **S1. Credential handling (DW-40, U-11).**
  - The Docker build seals the password: a random value that is never kept, and the credential is deleted.
  - Every production start sets a new password in both places.
  - A judge's `local` install is still `docker compose up -d --build --wait`, and it returns once health is `ready` (about a second after the instance starts).
  - README for 8.3: nothing about passwords. It says that a restart starts a new game, and that the game is ready when the command returns.
- **S2. Security posture.**
  - The CSP header (D10).
  - The proxy forwards only `/ocurush/` and rate-limits `lots/next` per address (D9).
  - Health now shows publicly whether the seat is taken and the queue length.
- **S3. Stored data.**
  - New `WeatherCall.ArmedAt`. The rows are run-scoped and cleared by every reset, so nothing migrates.
  - `^OcuRush.Seat("seat")` gains two list items. `^OcuRush.Start` and `^OcuRush.PublicCalls` are new.
  - Retention: the engine log keeps 3 days (D4), journals 1 day on the demo.
- **S4. New test and sample dependency:** `nginx:1.28.0-alpine`, BSD-2-Clause, pinned by digest. It is not shipped in the image. Caddy (Apache-2.0) was rejected because it has no built-in rate limit.
- **Public text, exact words:**
  - **P1** (idle notice): "Someone is waiting for the seat. To keep it, choose an option, press Next day or press New game within one minute."
  - **P2** (build refusal): "OcuRush install: PROFILE must be local, demo or test, not '<value>'."
  - **P3** (queue view, demo only): a link "Teaser (30 s)", then the text ": made by the author with Google Gemini (Veo), AI-generated." It opens in a new tab and never plays on the page. [AMENDED 2026-12-13 code review, owner answer U-156: "the author", not "the owner"]
  - **P4:** the handoff note and the proxy sample's comments. They are plain US English, name no other project and claim only measured behavior.
  - After a pass, the page keeps today's "Your seat has ended."

### Size

This plan covers eight ledger items, the engine-log gates and the demo ACs. It is above one comfortable implement pass. If the lead wants a split, the proposal is:
- 8.2: the start duty, health, DW-40, DW-46, DW-106, the log and journals, DW-157, the override, proxy and demo suite, DW-166, and the handoff.
- 8.2c, planned next: DW-180's idle rule and notice, DW-127's app cap (the proxy limit stays in 8.2), and the teaser link.

Both parts change the engine hash.

## Verification

**Shared surfaces:**
- The health reply: `ci/health-check.sh`, `Routes`, `Seat`, `ApiCase`, `seat.spec.js`, `ci/e2e.sh`, `ci/ipm-test.sh`.
- `state-shape.json`: `seat.idleNotice` and `teaser`.
- `docs/api.md`'s seat numbers (`api-docs.test.sh`).
- `^OcuRush.Seat`'s list shape (`SeatRule`, `SeatHandover`, `seat.spec.js` `ageSeat`).
- Config keys (the `Installer` tests).
- The compose healthcheck (`stack.test.sh`, `repo.test.sh`).
- `gate.sh` `SUITES` (`repo.test.sh`, `gate.test.sh`).
- The Dockerfile (`build.test.sh`).
- `Weather.Needs` (`WeatherRule:208`).
- `Reset.DeleteIssues` (the `Reset` tests).
- The call log (`NextLot`, `Gateway`).
- The engine log's marker (`Routes:595`, `EngineLog`).
- The `Clock` allow-list.
- `install-test.sh`'s Test helpers.
- The engine hash (both `playthrough.json`).
- The unit total: 770 before, about 797 planned (27 tests). The implement stage states the declared total.

Every test added or changed passes on a fresh environment, in either order.

Every command runs in the foreground with `timeout: 600000`, its output in a file under the session scratchpad. A run that could pass the harness's foreground limit is split, never detached. Stacks are `ocr-8-2-*`, at most two at once, each removed by its starter.

**Commands:**
- (loop) `bash ci/stack.sh up 8-2 u1`, then one call per class: `OCR_UNIT_STACK=ocr-8-2-u1 OCR_UNIT_CLASSES='<c>' bash ci/unit-test.sh`. Classes: `SeatRule`, `SeatHandover`, `Seat`, `EngineLog`, `Routes`, `NextLot`, `Reset`, `WeatherRule`, `WeatherAhead`, `ServiceUser`, `Installer`, `Restart`, `Clock`, `Boundary`, `Gateway`. Expected: all passed.
- (loop) `bash tests/ci/demo.test.sh`, `bash tests/ci/repo.test.sh`, `bash tests/ci/gate.test.sh`, `bash tests/ci/api-docs.test.sh`, `bash tests/ci/build.test.sh`, `bash tests/ci/platform-facts.test.sh` -- expected: pass.
- (loop) `OCR_STORY_KEY=8-2 bash ci/demo-test.sh` -- expected: rc 0; record `elapsed=` (M2).
- (once) `OCR_STORY_KEY=8-2 bash ci/install-test.sh` -- expected: rc 0 and `elapsed=` against the base tree's on the same host (M3). Then `OCR_STORY_KEY=8-2 bash ci/ipm-test.sh` -- expected: rc 0.
- (once) `bash tests/ci/stack.test.sh` -- expected: pass.
- (once) M1: the DW-239 measurement through the proxy sample (10 trials each). Write it into the note and the sample comment.
- (once) Fresh `test` stack `ocr-8-2-cg`: `bash ci/content-gate.sh ocr-8-2-cg fixture-3day`. Fresh `local` 2-CPU `ocr-8-2-rw`: `bash ci/content-gate.sh ocr-8-2-rw rush-week`. Then `bash ci/gate.sh content` -- expected: PASS, first time.
- (once) `OCR_STORY_KEY=8-2 bash ci/e2e.sh contract`, then `OCR_STORY_KEY=8-2 bash ci/e2e.sh browser` -- expected: pass, with no CSP violation.
- (once) The full unit gate on a fresh, uncapped `ocr-8-2-f1`, one call per class or batch (as in 8.1) -- expected: declared = passed.
- (once) Hermeticity: `SeatRule SeatHandover EngineLog Restart Reset` on a fresh stack, then in reverse -- expected: all green.
- (once) `bash ci/gate.sh shell`, then `bash ci/gate.sh paths`, with no `ocr-*` stack up -- expected: PASS.

**Pinning mutations** (each to run and record as a `mutation:` line):
- AC1: `Due` always 0 → `ci/demo-test.sh` red on the restart checks and `Test.Restart` red.
  mutation: `Restart.Due` made to return 0 first -> `Test.Restart` red (4 of 5 tests: the failure and its retry, the untouched start, and more) and `ci/demo-test.sh` red: the demo stack never gets healthy, because `ready` stays false ("the demo stack did not come up", with `OCR_STACK_READY_TIMEOUT=60`).
- AC2: `Needs` ignores `ArmedAt` → the expired-claim test red.
  mutation: `Weather.Expired` made to return 0 first -> `Test.WeatherRule` `TestAnExpiredClaimAsksForANewFetch` and `TestAnExpiredClaimIsNamedForecastExpired` red; the re-arm of `Weather.Ahead` made `Set tMade = 0` -> `Test.WeatherAhead` `TestAClaimWithNoOutcomeExpiresAndIsArmedAgain` red ("a claim 2 minutes old is armed again" and the wait for an outcome).
- AC3: `Purge` deletes newest first, or keeps the marker → `EngineLog` red. `StepJournal` skips demo → the `Installer` test red.
  mutation: (a) the marker block of `Log.Purge` turned off -> `Test.EngineLog` `TestThePurgeRemovesTheMarkerAndRowsAreWrittenAgain` red; (b) `Purge` started from the newest id -> the same test and `TestThePurgeRemovesTheOldRowsOldestFirstAndStopsAtTheFirstNewerRow` red; (c) `StepJournal` made to return before it reads the profile -> `Test.Installer` `TestTheJournalSettingIsTheDemosAndNoOthers` red.
- AC4: `Health` drops `ready` → `Routes` red and the healthcheck never passes.
  mutation: `Health` made to remove `ready` from its answer -> `Test.Routes` `TestHealthAnswersItsKeysAndTheSeatAndQueueWithoutCountingAsActivity` red (the keys and the values); on a stack the healthcheck then never passes (the `ready` check of the compose healthcheck reads the key). `Seat.Status` made to report `taken` for any seat row -> `Test.SeatRule` `TestTheStatusFollowsTheIdleRulesAndWritesNothing` red ("alone at 1801 seconds" and "with a live place the seat is free after 180 seconds without activity").
- AC5: the proxy forwards `location /` → `tests/ci/demo.test.sh` and `demo-test.sh` red.
  mutation: `location /` of `deploy/nginx-ocurush.conf` made to `proxy_pass http://127.0.0.1:52773;` -> `tests/ci/demo.test.sh` "the proxy sample forwards only /ocurush/ and has a catch-all that forwards nothing" red. `ci/demo-test.sh` reads 404 for `/csp/sc/`, `/csp/sys/UtilHome.csp`, `/api/SC/scdata/v1/issues`, both `..` forms and `/ocurushx`, and would fail on the first of them; that run was not made.
- AC6: the source stage keeps `Test` → the `install-test.sh` image check red.
  mutation: the Dockerfile's `rm` of the test folder made to run for the profile `nosuch` only -> `ci/install-test.sh` red ("the local image holds test code; its reads: test-classes=170 test-folder=1 probe-apps=0") and `ci/demo-test.sh` red ("the local profile's source stage holds the test folder").
- AC7: no `Seal` → the image search finds the password. `EnsureServiceUser` writes the credential with no guard → the pair test red.
  mutation: (a) `Seal` made to return OK first -> `Test.ServiceUser` `TestSealLeavesNoPasswordThatSignsIn` red (the old password still signs in, the credential is still there); (b) the `TRollback 1` of `EnsureServiceUser` made a `TCommit` -> `TestAFailedCredentialWriteKeepsThePairOnItsOldWorkingPassword` red ("and the user still signs in with it"). (c) the `image` branch of `Installer.StepStart` made `If 0` -> `Test.Installer` `TestTheImageFlagSealsTheServiceUser` red ("the user remains and the credential is gone"); (d) the Dockerfile's `,0,1)` made `,0,0)` -> `tests/ci/demo.test.sh` "the Dockerfile calls the installer with the image flag" red (its broken copy). The image search of `ci/demo-test.sh` reads the running container's password, which the first start makes new, so it does not go red without `Seal`: the clause "the build's last password does not sign in" is pinned at the unit surface by (a), (c) and (d) (see `## Auto Run Result`).
- AC8: `ListRecords` single page again → the paging reset test red.
  mutation: `DeleteIssues` made to call `ListRecords` with a page of 1000 -> `Test.Reset` `TestEveryGameIssueOnALaterPageIsDeleted` red (the full-page error, no deletion of the 3 game issues of the third page).
- AC9: the counter is never read → `NextLot` red.
  mutation: the cap test of `Lots.NextInStock` made `If 0` -> `Test.NextLot` `TestTheReadsPastTheCapAreAnsweredAndWriteNoCallLogRowAndOneMarker` red; the `Kill ^OcuRush.PublicCalls` of `Reset.ClearStore` removed -> the same test red ("it forgets the count of the run before"); the proxy sample's lots location and general location made `^~` (the case-sensitive form) -> `ci/demo-test.sh` red ("60 quick reads of /ocurush/API/lots/next/ ... answered no 429") and `tests/ci/demo.test.sh` "the proxy sample limits the lots path whatever the case of the api segment" red.
- AC10: no header → `Routes` red.
  mutation: the `SetHeader` of `Api.Page.Page` removed -> `Test.Routes` `TestEveryAnswerOfThePageCarriesTheContentSecurityPolicy` red for the page, its script and its 404.
- AC11: `action` stamps every route → "heartbeats never clear it" red.
  mutation: `Seat.Gate` made to stamp the last game action for every request (`If action` removed) -> `Test.SeatRule` `TestAGameActionClearsTheNoticeAndTheQueueEmptyingDoesToo` and `TestHeartbeatsAndStateReadsNeverClearTheNotice` red (4 tests of the class).
- AC12: `teaserLink` set for `local` → the profile test red.
  mutation: `Config.StoreSeat` made to store the teaser link for every profile but `test` -> `Test.Installer` `TestEachProfileStoresItsTeaserLinkAndTheNewLimits` red ("the local profile stores no teaser link").
- AC13: the handoff note's timeout made different from the sample's `proxy_read_timeout` → `tests/ci/demo.test.sh` red (it checks that the two agree and that the note names the December 15 action item).
  mutation: the timeout of `docs/handoff/demo-deploy.md` made 90 s -> `tests/ci/demo.test.sh` "the handoff note names the sample's proxy_read_timeout, ..." red ("the note does not name proxy_read_timeout 120s").
- AC14: a `src/OcuRush` change with the old reports → `ci/gate.sh content` red on the engine hash.
  mutation: this tree changes `src/OcuRush` and the committed reports are the old ones -> `ci/gate.sh content` red on the engine hash (observed: both reports name the engine hash d4e7edb1..., the source now hashes ddee436b..., and the suite prints FAIL content).

**QA pass (8-2-qa, on the tree of 8cfd21f).**

Files (QA):
- `src/OcuRush/Test/EngineLog.cls` (QA): `TestANewGamePurgesTheRowsOlderThanTheKeptDays` and the helper `CountOf`. Pins the purge at a new game's finish (AC3, "when a new game starts"), which no test pinned.
- `src/OcuRush/Test/Restart.cls` (QA): `TestTheDutyPurgesTheLogRowsOlderThanTheKeptDays` and the helpers `SetLogAside`, `PutLogBack`, `PutLogRow`, `CountOf`. Pins the purge step of `Restart.Run` (AC3, "or the start duty runs"), which only the demo suite pinned.
- Declared unit total: 800 (798 and 2 added). Nothing else pins the total: `ci/unit-test.sh` counts `Test*` methods in the files.

Runs (QA, throwaway stacks `ocr-8-2-qa-*`, all removed):
- Full unit suite on a fresh stack, 97 classes in five foreground calls: 87, 184, 171, 172 and 184 tests, all passed, 798 of 798 (before the two QA tests). After them: `EngineLog` 14 of 14 and `Restart` 6 of 6.
- Hermeticity on a fresh stack, `SeatRule SeatHandover EngineLog Restart Reset`: 84 of 84 forward and 84 of 84 in reverse (the two changed classes are in it).
- `ci/demo-test.sh`: rc 0, `elapsed=140` on the final tree (the two later passing runs read 143). It restarts the container (`docker restart`) and the production (`Ens.Director` stop and start), and in each case (`restart_case`, lines 214 to 250) checks health `ready` true with the seat `free` and the queue 0 (line 241), the old token's seat `none` (242), the service password's digest changed (243 and 244), the gateway signs in (245), the next visitor seated at day 0 (246 and 247), a higher run (248) and the starting fingerprint (249); a production restart with a full log (lines 285 to 294) checks `logFull` true before it and false after it, and the purge of the old rows. No check is unit-only.
- `ci/e2e.sh contract`: 37 passed. `ci/gate.sh shell`: 37 passed. `ci/gate.sh paths`: PASS. `ci/gate.sh content`: PASS.
- Rush Week gate (`ci/content-gate.sh` on `local`, 2 CPUs, first run): pass, 5 games; advanceToReady max 1.995 s (target 2, limit 4), clickToApplied max 0.302 s (limit 1), reset max 0.479 s (limit 2). The regenerated report was restored with `git checkout`.
- DW-239 through the final `deploy/nginx-ocurush.conf` (nginx 1.28.0, TLS, in the stack's network namespace; test-profile stack; the recipe of the Measured section: a player advanced to day 1, the expiry scene chosen, a job closes its issue over the data API 0.5 s later, the issue cache noted as triggered, the request sent 1.5 s after; the scene process was held in every trial): `POST /game` 23.65, 23.64 and 23.77 s (maximum 23.77 s; an extra first trial read 23.67 s); `DELETE /seat` with a visitor waiting 23.69, 23.69 and 23.70 s (maximum 23.70 s); all answered 200. Before the nginx change: 23.75 s and 23.67 s over 10 trials each. The maxima agree within 0.1 s; the 120 s timeout stands.
- nginx probes through the final sample (40 quick reads each from one address, 4 s apart; direct answers of the product in brackets): `/ocurush/api/lots/next/PART010` 11 x 200 and 29 x 429 [200]; the same path with the `api` segment as `API` or `Api` [200] and with the whole path in other cases or with `//`, `/./`, `%6E` or `%2F` forms [200 or 404]: every one 11 x (200 or 404) and 29 x 429, so the plain prefix serves no `lots/next` path that the `~*` location did not limit. Outside the API: `/ocurush/` 200, `/ocurush/js/main.js` 200, `/ocurush/missing.js` 404, `/ocurush/api/health` 200, `/ocurush` 301, and 60 quick reads of `/ocurush/api/health` and of `/ocurush/js/main.js` all 200 (not limited). Observation: the product also answers `/OCURUSH/api/lots/next/...` [200], and the `~*` location forwards it, limited (11 x 200, 29 x 429); every other `/OCURUSH/...` path answers 404 at nginx.
- Image (AC7, DW-40), read from `docker history` and an unpacked `docker save` of the `demo` image, with a measurement image that differed from the Dockerfile only in that it wrote the password to a file inside the throwaway image just before `Seal` (never printed; counts only): (a) the install is one `RUN` layer (555 MB), so the password is set and sealed in the same step and no layer holds the unsealed state by itself; that layer is the only one that writes `scsecondary` and the journal files (`mgr/journal/20261213.001z` and `.002`, `IRIS.WIJ`, `mgr/sc/data/scsecondary/IRIS.DAT`); no layer holds a path with `OcuRush/Test` or `test-probe`. (b) Yes: the last throwaway build password is still in the image, in 3 files (`mgr/journal/20261213.002`, `mgr/IRIS.WIJ` and `mgr/sc/data/scsecondary/IRIS.DAT`; the compressed `.001z` was not searched). It no longer signs in, because `Seal` set the user's password to a random value after it, and the credential is deleted. So "no file holds a password that signs in" is true, and "no file holds the build's password" is false. No cheap image-level check exists that is neither racy nor weaker than the unit pins: the sign-in clause needs a started instance, whose production start rotates the password within seconds (the first `OcuRush Entry` pass), and the build's password is known only inside the build. The pins stay `Test.ServiceUser.TestSealLeavesNoPasswordThatSignsIn`, `Test.Installer.TestTheImageFlagSealsTheServiceUser` and the Dockerfile flag check in `tests/ci/demo.test.sh`; `ci/demo-test.sh` section 2 proves the running password is in no file of a fresh container (control: 1 file in the running one).
- Proposed AC7 wording for the lead (not applied): "Given the demo image (DW-40), when it is built, then the service user's password is changed to a random value that is never kept, and its credential is deleted, in the same `RUN` step as the install (unit and Dockerfile checks); when a fresh container's files are searched for the running container's password, there are 0 hits; the build's throwaway password may remain in the image's data and journal files and signs in nowhere. When the credential write in `EnsureServiceUser` is forced to fail, then the pair still signs in."

mutation: (QA, each shown red on the stack named, then restored; the tree was byte-identical afterwards, `git status --short` and `git diff --stat` unchanged; unit mutations were loaded into the throwaway stack from a copy in the session scratchpad and the installed original loaded back)
- AC1: `Restart.Due` returns 0 first -> `Test.Restart` red (5 of 6 tests).
- AC2: `Weather.Expired` returns 0 first -> `Test.WeatherRule` `TestAnExpiredClaimAsksForANewFetch` and `TestAnExpiredClaimIsNamedForecastExpired` red; the re-arm of `Weather.Ahead` set to `Set tMade = 0` -> `Test.WeatherAhead` `TestAClaimWithNoOutcomeExpiresAndIsArmedAgain` red; `Weather.Needs` made to ignore the expiry (`If (tRow.outcome = "") Return 0`) -> `ci/demo-test.sh` red, "no forecast fetch was armed after the stuck claim (rows armed after 2000: 0)". The re-arm line alone does not turn the demo suite red (the day's new row is made by `Ahead`, which also arms a fetch); the unit test pins the re-arm.
- AC3: the cutoff of `Log.Purge` made `now - 0 days` -> `Test.EngineLog` `TestThePurgeRemovesTheOldRowsOldestFirstAndStopsAtTheFirstNewerRow`, `TestAFullLogWithinTheKeptDaysStaysFull` and `TestANewGameKeepsTheLog` red. The purge call at the finish of `Reset` made `$$$OK` -> green in `EngineLog`, `Restart` and `Reset` before the QA tests (a gap); now `Test.EngineLog.TestANewGamePurgesTheRowsOlderThanTheKeptDays` red. The purge step of `Restart.Run` removed -> green in `Restart` before the QA tests (pinned only by the demo suite); now `Test.Restart.TestTheDutyPurgesTheLogRowsOlderThanTheKeptDays` red.
- AC4: `Health` without `ready` -> `Test.Routes` `TestHealthAnswersItsKeysAndTheSeatAndQueueWithoutCountingAsActivity` red; `Seat.Status` reporting `taken` for any seat row -> `Test.SeatRule` `TestTheStatusFollowsTheIdleRulesAndWritesNothing` red.
- AC5: `location /` of the sample made `proxy_pass http://127.0.0.1:52773;` -> `tests/ci/demo.test.sh` red; the lots location and the general location made `^~` -> `tests/ci/demo.test.sh` "limits the lots path whatever the case" red and `ci/demo-test.sh` red on the capitalized probe.
- AC6: the source stage's `rm` made to run for the profile `nosuch` -> `ci/demo-test.sh` red, "the local profile's source stage holds the test folder".
- AC7: `Seal` returns OK first -> `Test.ServiceUser.TestSealLeavesNoPasswordThatSignsIn` red; `TRollback 1` of `EnsureServiceUser` made `TCommit` -> `TestAFailedCredentialWriteKeepsThePairOnItsOldWorkingPassword` red; `If image` of `Installer.StepStart` made `If 0` -> `Test.Installer.TestTheImageFlagSealsTheServiceUser` red; the Dockerfile's `,0,1)` made `,0,0)` -> `tests/ci/demo.test.sh` red.
- AC8: `DeleteIssues` reading one page of 1000 -> `Test.Reset.TestEveryGameIssueOnALaterPageIsDeleted` red.
- AC9: the cap test of `Lots.NextInStock` made `If 0` -> `ci/demo-test.sh` red, "the flood wrote 300 public call-log rows; expected 1 to 50"; the `Kill ^OcuRush.PublicCalls` of `Reset.ClearStore` removed -> `Test.NextLot.TestTheReadsPastTheCapAreAnsweredAndWriteNoCallLogRowAndOneMarker` red; the sample's `rate=5r/s` made `500r/s` -> `ci/demo-test.sh` red, "answered 60 x 200 and 0 x 429".
- AC10: the `SetHeader` of `Api.Page.Page` removed -> `Test.Routes.TestEveryAnswerOfThePageCarriesTheContentSecurityPolicy` red; the header tightened with `script-src 'none'` -> `e2e/phases.spec.js` red (24 tests before the run's 600 s limit, among them the CSP test, on the header equality); with that equality line removed in a scratch copy of the spec (deleted after) and the header `img-src 'none'`, the CSP test is red on `window.__violations` (expected 0, received 1), so the page's violation listener sees a violation.
- AC11: `Seat.Gate` stamping the last game action on every request -> `Test.SeatRule` `TestAGameActionClearsTheNoticeAndTheQueueEmptyingDoesToo` and `TestHeartbeatsAndStateReadsNeverClearTheNotice` red (5 failures); the pass after the notice made `ElseIf 0` -> `ci/demo-test.sh` red, "the waiter reads 'queued 0' after the pass; expected seated 0".
- AC12: `Config.StoreSeat` storing the teaser link for every profile -> `Test.Installer.TestEachProfileStoresItsTeaserLinkAndTheNewLimits` red.
- AC13: the note's timeout made 90 s -> `tests/ci/demo.test.sh` red.
- AC14: one added line in `src/OcuRush/Engine/Restart.cls` -> `ci/gate.sh content` red on both reports' engine hash.
- mutations_demonstrated=29.

**Code review pass (8-2-cr-1, on the tree of 29f8614 plus QA's and this review's uncommitted changes).**

Runs (throwaway stacks and containers `ocr-8-2cr-*`, all removed):
- Unit, on a fresh `test` stack `ocr-8-2cr-u1`, one class per call: `SeatRule` 25 of 25, `SeatHandover` 12 of 12, `Restart` 7 of 7, `EngineLog` 14 of 14, `Clock` 3 of 3, `Installer` 20 of 20, `Seat` 11 of 11, `Routes` 23 of 23; then `SeatRule SeatHandover Restart Installer EngineLog Clock` in one call, 81 of 81. Declared unit total: 803 (800 and 3 added: `SeatRule`, `SeatHandover` and `Restart` one each).
- `OCR_STORY_KEY=8-2cr bash ci/demo-test.sh`: rc 0, `elapsed=140`, every section ok (the flood's click applied in 0.175 s).
- `OCR_STORY_KEY=8-2cr bash ci/e2e.sh browser e2e/seat-fixtures.spec.js`: 34 passed, the teaser test among them.
- `tests/ci/demo.test.sh` 28 passed, `repo.test.sh` 50, `api-docs.test.sh` 45, `local-paths.test.sh` 23, `platform-facts.test.sh` 7; `ci/gate.sh shell` PASS (37 files).
- The nginx sample in `nginx:1.28.0-alpine@sha256:30f1c0d7...` (`nginx -t`, throwaway container, a self-signed certificate): syntax ok with the two real-IP lines commented, and with them on and the placeholder address 192.0.2.10.
- Start order, on `ocr-8-2cr-u1`, 3 `docker restart`s polling health inside the container every 0.05 to 0.1 s: the first answer came 70 to 110 ms after the new `ProductionStartedAt` and after the duty's `restart` row, and read `ready` true every time.
- This review changes `src/OcuRush/Engine/Seat.cls`, so the engine hash of both `playthrough.json` reports changes: the lead regenerates them.

mutation: (code review, each shown red on the stack or copy named, then restored; unit mutations loaded into `ocr-8-2cr-u1` from a scratch copy and the installed original loaded back; the tree byte-identical afterwards)
- AC11: both of `Seat.Gate`'s stamps of `lastAction` while nobody waits removed -> `Test.SeatRule.TestTheGameActionClockCountsOnlyWhileSomeoneWaits` red (7 assertions, from "a waiter joins: the holder's next request carries no notice"); `Turn.Gated` passing 0 as the action -> `Test.SeatHandover.TestAGameActionOverHttpClearsTheNoticeAndKeepsTheSeat` red ("and its seat carries no notice", "61 seconds later the waiter's poll still finds the seat held").
- AC1: `Restart.Run` resetting only a game past day 0 (the `resetting` test dropped) -> `Test.Restart.TestADayZeroGameStillResettingGetsANewGame` red (the run, the status, `InProgress`).
- AC7: `ServiceUser.NewPassword` returning a constant, in the tree for one run -> `ci/demo-test.sh` red in section 2, "5 file(s) of the demo image hold the running container's service password (expected 0)" (restored; `git status --short` and `git diff --stat` identical).
- AC6: the final stage's `COPY --from=source ... src` made a `COPY src` from the context -> `tests/ci/demo.test.sh` "the Dockerfile's final stage takes src only from the source stage" red (its broken copy).
- AD-13/U-36 for the demo suite: the pre-review `ci/demo-test.sh` (5 `Ens`/`Security` class calls, 3 password-field reads) and three broken copies fail "ci/demo-test.sh reads the service password only into a count of files and calls no Ens or Security class".
- The pin: a Dockerfile whose second FROM names another tag -> "every FROM line of the Dockerfile names the pinned image" red (the old first-line check stayed green).
- AD-9: a seat with `idleNotice: {}` -> the shape checker's fault "the key 'passesIn' is missing" (`tests/contract/shape.js`).

## Auto Run Result

Status: done
Blocking condition: none

**Summary of the change.** The demo profile runs unattended. A start duty (`OcuRush.Engine.Restart`, run by the first `OcuRush Entry` pass after a production start) gives `ocurushsvc` a new password, clears the seat and queue, starts a new game unless the game is an untouched day 0, and purges the engine log; an install never runs it, and `Installer.Run(root, profile, package, image)` records the current start as the last step. Health gains `ready`, `weatherMode`, `seat`, `queue` and `logFull`, and the compose healthcheck waits for `ready`. The Docker build uses a `source` stage that leaves the test folder out of `local` and `demo`, refuses an unknown profile with P2's words, and seals the service user (`ServiceUser.Seal`). The smaller items: `Log.Purge` and `Log.Full`, the demo journal day, the 60 s forecast claim expiry (`WeatherCall.ArmedAt`, `forecast-expired`), the paged issue read in the reset, the public call-log cap, the CSP header, the idle notice and pass, and the teaser link. New: `docker-compose.demo.yml`, `deploy/nginx-ocurush.conf`, `ci/demo-test.sh` (the `demo` suite of `ci/gate.sh`), `tests/ci/demo.test.sh` and `docs/handoff/demo-deploy.md`.

**Files changed** (63 against the baseline; the full list is `git diff --name-status` of the commit):
- `src/OcuRush/Engine/Restart.cls` (new, the start duty), `Seat.cls` (idle notice and pass, `Status`, teaser), `Log.cls` (`Purge`, `Full`), `Reset.cls`, `Lots.cls`, `Weather.cls`, `Config.cls`, `Turn.cls`; `Install/Installer.cls`, `Product/ServiceUser.cls`, `Product/Gateway.cls`, `Product/Production.cls`, `Production/DecisionAdapter.cls`, `Store/WeatherCall.cls`, `Api/Game.cls`, `Api/Page.cls`.
- `web/js/main.js`, `web/js/view.js`: the notice and the teaser link.
- `Dockerfile`, `docker-compose.yml`, `docker-compose.demo.yml`, `deploy/nginx-ocurush.conf`, `ci/demo-test.sh`, `ci/gate.sh`, `ci/stack.sh`, `ci/install-test.sh`, `ci/ipm-test.sh`; the `FROM` pin read in six scripts now takes the last `FROM` line.
- `docs/api.md`, `docs/handoff/demo-deploy.md` (new), `docs/handoff/platform-facts.md` (new section outside the six tracker facts), `tests/contract/*`, `tests/e2e/*`, `tests/ci/*`, `content/*/playthrough.json` (regenerated).
- Tests: `Test/Restart.cls`, `ServiceUserFailDouble.cls`, `ResetPagedDouble.cls` (new) and the classes the spec names.

**Review findings.** 39 findings from the four layers: 9 medium, 25 low, 5 false, 0 high. Patched (5 medium entries and 3 low): the sealed-image proof (G1, B11, E8, A1: `Test.Installer.TestTheImageFlagSealsTheServiceUser` and a Dockerfile image-flag check in `tests/ci/demo.test.sh`), the `Seat.Status` test (G2), the live stuck-claim re-arm test and the demo suite's armed check (G3, A4), the public-count reset assertion (G4), the case-insensitive lots limit in the nginx sample (E4), the vacuous countdown check (G5a), and three sentences of `docs/api.md` and the note (B3b, E10, B10). Deferred: none. Rejected with a recorded reason: 25 low findings (the log scan on health, a second marker, refused actions counting as activity (D7), test support in a product class, headers beyond the spec, limits owned by 8.2b, the fixed teaser, a failed install leaving `ready` false, `ready` while the production is stopped, no `ArmedAt` on old rows, the notice line precedence, the silent Dockerfile exit, test hermeticity worries, mutation lines for the page-side specs) and 5 false (stale reports, the demo suite's live days, the purge at a reset's finish, the adapter as the trigger, the 0.5 s read delay). See `## Review Triage Log`.

**Follow-up review recommendation: true.** Five medium entries were patched in this pass (two or more medium patched on a first pass). The unverified risks: the new nginx location pair (`~*` plus a plain prefix) was exercised by `ci/demo-test.sh` once, and DW-239's maximum was measured on the implement tree before this regex change (the change touches no engine path); the image-level sign-in clause of AC7 is pinned only at the unit surface (below).

**Verification performed** (all in the foreground; stacks `ocr-8-2-*`, none left):
- Unit totals: declared 798, passed 798, failed 0 (97 test classes, one call each, on a fresh stack `ocr-8-2-f1`). 770 before, 797 planned: 25 added by the implementation and 3 by the review patches.
- Hermeticity: `SeatRule SeatHandover EngineLog Restart Reset` 82 of 82 forward and 82 of 82 reversed on a fresh stack.
- `ci/demo-test.sh`: rc 0; `elapsed=75` (before the patches), `elapsed=78` (after). The implementation's two runs read 77 and 76.
- `ci/install-test.sh` (`local`, one command): rc 0. `elapsed` on the base tree 72 and 73 on this host; on this tree 75 and 69 (the implementation's runs 69 and 74). `ci/ipm-test.sh`: rc 0, `elapsed=49 second=21`.
- Image checks: the `local` and `demo` images hold no `OcuRush/Test` folder, 0 `OcuRush.Test.*` classes and no `/ocurush-test-probe`; the `test` image keeps them; `OCURUSH_PROFILE=prod` fails before `iris session` with P2's words. A fresh container of the demo image holds the running container's password in 0 files (control: 1 file in the running container). The service user's seal, its failed-write pair, and the build's old password giving 401 are pinned by `Test.ServiceUser` and `Test.Installer`.
- DW-239: the longest hold of `POST /game` and `DELETE /seat` with a waiter was 23.75 s, over 10 trials each through the nginx sample on a test stack: a player seated, advanced to day 1, the expiry scene chosen, its issue closed over the data API 0.5 s later, then the request timed once the choice read `applied` (the scene process still inside the product's 25 s wait in all 20 trials). The code bound is about 88 s; the proxy timeout is 120 s. DW-235 and DW-193's check are in `docs/handoff/demo-deploy.md`, with the December 15 amd64 action item (the Planner's).
- Gates: `ci/gate.sh content` PASS, both reports from fresh stacks, first time. `fixture-3day` on `test`: advanceToReady max 1.952 s (target 2, limit 4), clickToApplied max 0.34 s (limit 1), reset max 0.363 s (limit 2). `rush-week` on `local` with 2 CPUs: 2.004 s, 0.286 s, 0.474 s. `ci/gate.sh shell` PASS (37), `ci/gate.sh paths` PASS, `ci/e2e.sh contract` 37 passed, `ci/e2e.sh browser` 210 passed with no CSP violation. `tests/ci/*.test.sh` named in the spec pass, `stack.test.sh` 65 passed.
- Mutations: every AC has a `mutation:` line in `## Verification`; the new pinning tests of this pass were each shown red and restored byte-identical (`Seat.Status`, the re-arm, the count `Kill`, the image flag, the case-sensitive lots location through `ci/demo-test.sh`).
- No password was printed or stored by any new code, test or script; only counts and digests are compared.

**Residual risks.**
- AC7's clause "the build's last password does not sign in" cannot be checked on a never-started container (the first production start rotates it, so a search for the running password is empty with or without the seal). It is pinned by `Test.ServiceUser.TestSealLeavesNoPasswordThatSignsIn`, `Test.Installer.TestTheImageFlagSealsTheServiceUser` and the Dockerfile image-flag check. The lead may want to restate the AC at that surface.
- DW-239 was not measured again after the nginx location change.
- Any restart of the production starts a new game and rotates the service password (by design: AD-13, AD-18); a failed `Installer.Run` leaves `ready` false until a run succeeds.
- `Ready` is true while a stopped production still holds its last start (the spec's definition).
- The image proof was read from the merged filesystem and the build output, not from a `docker save` of every layer.
