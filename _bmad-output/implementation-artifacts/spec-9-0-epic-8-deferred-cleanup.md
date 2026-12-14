---
title: 'Story 9.0: Epic 8 deferred cleanup'
type: 'chore'
created: '2026-12-14'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
warnings: ['oversized', 'multiple-goals']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Epic 8's retrospective left five release items. The proxy sample has no per-address limit on the game's API routes, so one address flooding `GET /state` can delay the seated player (DW-276). The README's package-install section leaves out what the install does to an instance and says a rerun "changes nothing" (DW-265). A config value out of range falls back without a word, and two ranges accept values below the page's poll intervals (DW-274). Two install scripts type the test folder's name (DW-277). No timing covers a reset whose log purge deletes rows (DW-278).

**Approach:** Add one more `limit_req` zone to the proxy sample, sized from the page's measured pace, and test it live and statically. Add the owner-ruled caveats to the README, with one sign-in wording shared with the installer. Log one engine-log row per new out-of-range value and raise three lower bounds. Make the two scripts read `Installer.TESTONLY`. Pin and write down the reset and handover timings over a full aged log. Regenerate both play-through reports once at the end.

## Boundaries & Constraints

**Always:**
- AD-17's numbers stay as they are. No limit, pool, poll period, queue cap, config default or `maxScenesPerDay` changes. No gate becomes more tolerant. A timing past its limit is a defect recorded with its probe in the spec's `deferred:`. It is never a raised limit and never an excluded run.
- The 8.2c `/seat` limit (1 r/s, burst 5) and the `lots/next` limit (5 r/s, burst 10) stay as they are. Every request is counted in exactly one zone.
- Public text is plain US English in short sentences. It claims only what the code does, names no other project, and calls the planner "the Contest Planner" if it names the planner at all. Each README claim is verified at the code anchor the Code Map gives.
- Every number comes from the code or from a measurement on this branch. Stacks are named `ocr-9-0-*`, at most two `ocr-*` stacks exist at once, and each is removed by the agent that started it. The dev slot is read-only for this story.
- Both `content/*/playthrough.json` reports are regenerated once, after the last change under `src/OcuRush` outside `Test/`.

**Never:**
- Touching the live demo host or deploying the proxy sample. Redeploying is the Contest Planner's step.
- Season work (Epic 11). Editing the spine, `epics.md` or anything under `_bmad/` or `.claude/`.
- Showing the config-fallback row to a player or in any route reply.
- Writing a password, token or secret into a log row, a test message or the output.
- Reading or pasting InterSystems reference source.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| `/state` flood (DW-276) | Through the proxy, one address (A) sends at least 60 quick `GET /ocurush/api/state` | A gets at least 20 answers 200 (the burst) and at least one 429. The same holds with the api segment in capitals | 429 from nginx. The flood never reaches the game |
| Others play during the flood | While A floods, a seated player on another address (B) chooses an option through the proxy and reads the state at the page's pace (every 250 ms) | The choice answers 202 and every read by B answers 200. The decision reads `applied` within 1 s (AD-17's click limit) | Fails, naming the code or the seconds |
| One zone per request | An address whose `/seat` and `lots/next` budgets are spent sends 10 quick reads of `/state` (half the burst) | No 429 | -- |
| Page pace (DW-276, measured) | A seated browser page plays two days as fast as its controls allow. Each request under `/ocurush/api/` outside `/seat` and `lots/next` is timed | Replayed through the conf's own rate and burst, no request would be refused. The peak count in any 1-s window is printed | Fails, naming the peak |
| Config out of range (DW-274) | A key stored as a value outside its range, not a whole number, or `""`, then read many times | The accessor returns the default. The engine log gains exactly one `notice` row with code `config-default-used`, naming the key, the value given and the default used | Record never throws. A key with no stored value logs nothing |
| A new bad value | The same key, then stored as a different out-of-range value | One more row | -- |
| Back in range | The key stored in range, then out of range again with the earlier bad value | The in-range read logs nothing and clears the marker. The bad value logs one row again | -- |
| New lower bounds | `queueIdleSeconds` 14, `seatIdleWaitingSeconds` 39, `seatIdleSeconds` 39 | Each reads its default (120, 180, 1800) and logs one row. 15, 40 and 40 read as stored | -- |
| Aged-log reset (DW-278) | The engine log holds `ROWMAX` rows dated 5 days back, plus its `log-full` marker. Then a new game (`PlayThrough.Reset`'s measure) or a handover (`Seat.Handover` with the seat empty and one place waiting) | Every aged row and the marker are gone. The seconds, less the settle wait, are at most 2 s (AD-17 limit) | A number past 2 s is a defect: it goes in `deferred:` with its probe |

</intent-contract>

## Code Map

- `deploy/nginx-ocurush.conf` -- comments :1-29, zones :31-40, terminator lines :49-52, locations :58-84. nginx takes the first regex location that matches, so the new `~* ^/ocurush/api/` location goes after the seat location (:58) and the lots location (:68).
- `tests/ci/demo.test.sh` -- header :5-7; `has_limit_req` :67, `limit_in_any_case` :70-76, `has_seat_limit` :78-87 (the siblings to extend); `reads_the_parameters` :108-112; `note_agrees` :145-148; broken copies :163-185. It has 42 checks now.
- `ci/demo-test.sh` -- header item 10 :20-23; `via` :366; the lots and `/seat` floods :380-411 (`--interface 127.0.0.2/.3`); :400-403 asserts "a read is never limited", which this story makes false; the click-during-flood pattern :322-355 (section 9) is the model for the player-during-flood check; TESTONLY sibling :105-106 and :143-146.
- `docs/handoff/demo-deploy.md` -- :24-28 (the forwarded paths, the lots and `/seat` limits, ":26 `GET /ocurush/api/state` ... is not limited", the terminator budgets).
- `web/js/main.js` -- `FAST`/`SOON`/`SLOW`/`HEARTBEAT` :16-19; `delayFor` :132-159 (queued: `SLOW`; seated: `FAST` while a decision is pending or a day starts; the heartbeat :139); one read at a time (`reading` :193); `act` :317-342 (one request per key in flight: `new-game`, `next-day`, `scene:<id>`).
- `tests/e2e/support.js` -- `openOnScene` :181, `nextDay` :140, `enabledOptions` :142, `newGameButton` :139. `tests/playwright.config.js:19-31`: the desktop project runs every `e2e/*` spec except `tablet.spec.js`. `tests/e2e/heartbeat.spec.js:1-3,41` stores `seatIdleWaitingSeconds` 40.
- `src/OcuRush/Engine/Config.cls` -- class doc :9 ("falls back ..., silently"); `Whole` :71-79; the range accessors :81-127 (`SeatIdleWaiting` :90, `SeatIdleAlone` :96, `QueueIdle` :102); `StoreSeat` :137-148 (defaults, unchanged).
- `src/OcuRush/Engine/Log.cls` -- class doc :1-15 (what a row is for); `Record` :92; `Notice` :118 (never throws, takes no lock, writes no device; holds rows while `$TLevel` > 0).
- `src/OcuRush/Engine/Seat.cls` -- `Gate` :124-171 reads `SeatIdleWaiting`/`SeatIdleAlone` under the world lock on every gated request, and `Expire` reads `QueueIdle`. So a fallback is read once per request. `Handover` :239-270 calls `Reset.NewGame`.
- `src/OcuRush/Test/SeatRule.cls` -- `TestTheLimitsAreTheDefaultsAndCanBeOverridden` :346-358 (uses 40 and `Age(41)`); `TestOutOfRangeConfigValuesFallBackToTheirDefaults` :360-404, whose rows :367-376 hold each key's low bound.
- `README.md` -- `## Install with IPM` :93-111; :105 "Running the command again changes nothing."; :111 "sign in with an administrator account of the instance".
- `src/OcuRush/Install/Installer.cls` -- `Run` doc :36-39 and `ClosingLines` :74-84 (:82, the package line, now "an account of this instance that may open /csp/sc"); `StepViewer` doc :467 and line :477. The README claims are verified here:
  - service user: `StepServiceUser` :279-286, which rotates the password on each run;
  - web apps without sign-in: `StepWebApps` :433-450, with `Product/Security.cls:409-419` (`AutheEnabled` 64);
  - production items: `StepProduction` :390;
  - KPIs: `ActivateSeason` :675, which calls `EnsureKpis` (:776, defined at :958);
  - cubes: `StepLateCubes` :366 and `BuildProductCubes` :1123;
  - kit download: `StepFetchKit` :1073-1081, with `Install/KitManifest.cls:21` `baseUrl` (raw.githubusercontent.com);
  - the stop on other rows: `LoadKitFrom` :1093, whose `partial` branch returns at :1104, with `Kit.cls` `Classify` :157-177 and `State` :191-202. Steps 1 to 5 have run by then;
  - rerun: `StepWarm` :527 and `StepNewGame` :598-610; `StepConfig` :265-273 rewrites the profile's values;
  - no uninstall: `module.xml` holds one `Invoke`, in the Activate phase.
- `src/OcuRush/Test/Viewer.cls:154,160` and `ci/ipm-test.sh:218-219` -- the exact installer lines.
- `tests/ci/repo.test.sh` -- `readme_ipm_sentences` :394-412 (its PIECES list), check :461, the broken-copy pattern :498-524. It has 65 checks now.
- `ci/ipm-test.sh` -- header :14; the literal folder :271, :291-293. `ci/install-test.sh` -- :240, :244, :248-251, :257-260 (`docker cp` and `LoadDir` of the literal folder). Siblings that already read the parameter: `Dockerfile:16-18`, `ci/demo-test.sh:105-106`, `tests/ci/package.test.sh:23`.
- `src/OcuRush/Engine/Reset.cls:563-567` -- `Finish` purges after the world lock is released, inside the call that `PlayThrough.Reset` times. `Log.cls` `Purge` :238-266 deletes in id order. `Engine/PlayThrough.cls:453-465` -- `Reset(record)`: `resetSeconds` is the total less the settle wait (`^||OcuRush.Settled`).
- `src/OcuRush/Test/EngineLog.cls` -- `Fill` :228-236, `SetLogAside`/`PutLogBack` (`OnAfterOneTest` :221), `LogAgo`, `LogCount`; `TestANewGamePurgesTheRowsOlderThanTheKeptDays` :302-317 (it times nothing).
- `docs/handoff/platform-facts.md` -- the 8.2c section :480; the new section goes before `## Public tracker facts (Story 4.0b)` :534. `tests/ci/platform-facts.test.sh` pins only the 4.0b section.
- `ci/content-gate.sh`, `ci/unit-test.sh` (`OCR_UNIT_STACK`, `OCR_UNIT_CLASSES`), `ci/stack.sh` (`OCR_STACK_PROFILE`, `OCR_STACK_CPUS`), `ci/gate.sh` (suites `shell`, `paths`, `content`).

## Tasks & Acceptance

**Execution:**
1. `deploy/nginx-ocurush.conf` -- DW-276. Add `limit_req_zone $binary_remote_addr zone=ocurush_api:10m rate=10r/s;`. Add `location ~* ^/ocurush/api/` after the seat and lots locations, holding `limit_req zone=ocurush_api burst=20 nodelay;`, `limit_req_status 429;` and the same proxy lines as its siblings. Rewrite the comments to fit: the forwarded paths; the new limit with its numbers and the shared-address case (D1); `/state` is limited by this zone and not by the seat zone; the terminator budgets.
2. `tests/ci/demo.test.sh` -- DW-276. Add `has_api_limit`. It checks the zone (keyed by `$binary_remote_addr`, 10 r/s), a case-insensitive `^/ocurush/api/` location with `burst=20 nodelay` and 429, and that this location comes after the seat and lots locations. Add a broken copy for each part: no zone, another rate, another burst, case-sensitive, 503, placed before the seat location. `note_agrees` also requires the note's API-limit sentence, with a broken copy. Update the header.
3. `ci/demo-test.sh` -- DW-276. In §10, replace the "a read is never limited" check (:400-403) with the matrix's three proxy rows: the `/state` flood from `127.0.0.4` (also with capitals); the seated player on `127.0.0.5` during a background flood from `127.0.0.4`, choosing and reading through the proxy; and the 10 reads from the address whose `/seat` and lots budgets are spent. Clean up the seat after. Update header item 10. Record `elapsed=`. DW-274, the real request: in §7, store `queueIdleSeconds` as `x`, then send two `GET /state` on the direct port. Both answer 200. The engine log then holds exactly one `config-default-used` row whose subject is `queueIdleSeconds`, which shows the row and its marker are written under the API's own roles. Put 120 back. Name the check in the header.
4. `docs/handoff/demo-deploy.md` -- DW-276. :24-28 name the API limit, its numbers and its shared-address case, the same as the conf. Remove "is not limited". Name the terminator's third budget.
5. `tests/e2e/pace.spec.js` (new) -- DW-276, the measurement. A seated page on the browser stack plays new game, advance, every option as soon as it is enabled, advance, and every option again. It records the time of each request under `/ocurush/api/` outside `/seat` and `lots/next`. It reads `rate` and `burst` of `zone=ocurush_api` from `deploy/nginx-ocurush.conf`. It replays the times through nginx's leaky bucket and asserts no refusal. It prints the peak count in any 1-s window and the read count. Each test that changes the seat puts the seat back.
6. `src/OcuRush/Engine/Config.cls` -- DW-274. `Whole` still returns the default for a value it does not use. When the stored value differs from the value last logged for that key, it writes one row through `OcuRush.Engine.Log.Notice` and records that value in `^OcuRush.Config(key, "logged")`. The row has source `OcuRush.Engine.Config:Whole`, code `config-default-used`, subject the key, and text naming the value given, the range and the default used. An in-range read kills that node when it exists. A key with no stored value logs nothing. Lower bounds: `QueueIdle` 15, `SeatIdleWaiting` 40, `SeatIdleAlone` 40 (D2). Upper bounds and every other range stay. Update the class doc and `Whole`'s doc: no "silently".
7. `src/OcuRush/Engine/Log.cls` -- DW-274. The class doc's list of what a row records names the config fallback. No code change.
8. `src/OcuRush/Test/SeatRule.cls` -- DW-274. The rows take the new low bounds. Extend the out-of-range test with the matrix rows. Each key's bad values log exactly one row each. Repeated reads of the same value add none. An in-range read adds none. The earlier bad value logs again after it. A killed key logs nothing. The rows' subject and text name the key, the value and the default. The test removes its rows (`Log.LastId`/`RemoveAfter`) and its `logged` nodes, and puts back every key it set.
9. `README.md` -- DW-265 (D3). At :105, "Running the command again changes nothing." becomes "Running the command again changes no setting and starts a new game." After the folder sentence (:103), add the caveat paragraph in the ruled words. The dashboard sentence (:111) keeps "sign in with an administrator account of the instance".
10. `src/OcuRush/Install/Installer.cls` -- DW-265. The package closing line (:82) ends "...on this instance's web port and sign in with an administrator account of the instance." The `StepViewer` package line (:477) and its doc (:467), and `Run`'s and `ClosingLines`' docs, use the same phrase.
11. `src/OcuRush/Test/Viewer.cls:154,160` and `ci/ipm-test.sh:218-219` -- DW-265. Expect the new lines exactly.
12. `tests/ci/repo.test.sh` -- DW-265. `readme_ipm_sentences` gains the caveat pieces and "changes no setting and starts a new game". A new check fails when the IPM section still says "changes nothing". A new check reads the phrase "sign in with an administrator account of the instance" in both the README's IPM section and `Installer.cls`'s package closing line. Each check gets a broken copy.
13. `ci/ipm-test.sh`, `ci/install-test.sh` -- DW-277. Read `TESTONLY` with the same `sed` as `ci/demo-test.sh:105`, and fail when it is empty. Every folder path and `find` pattern that names the test folder uses `$TESTONLY`: ipm :271 and :292; install :244, :248, :257 and :258. Their echo and comment lines name it through the variable or as "the test-only folder". The `OcuRush.Test.` class prefix stays, as in `ci/demo-test.sh`.
14. `tests/ci/package.test.sh` -- DW-277. A check that each of `ci/ipm-test.sh` and `ci/install-test.sh` holds the `TESTONLY` `sed` and names no literal test folder (`OcuRush/Test` or `/Test` followed by a non-letter, as `reads_the_parameters` reads them). A broken copy of each with the literal folder put back fails. Update the header.
15. `src/OcuRush/Test/EngineLog.cls` -- DW-278. A test that sets the log aside and fills it with `ROWMAX` rows from `LogAgo(5)` plus the marker. It runs `PlayThrough.Reset`, then asserts no filler row, `Full()` 0, and `resetSeconds` ≤ 2. It refills the log, makes the seat empty with one place waiting, and runs `Seat.Handover`. It asserts `done` 1, no filler row, and the seconds less the settle wait ≤ 2. It puts the seat and the log back.
16. `docs/handoff/platform-facts.md` -- DW-278. A new section `## The reset over an aged engine log (measured, Story 9.0)` before the 4.0b section. It gives the method (D4), the machine (`OCR_STACK_CPUS=2`, `host:`-style lines), three trials each of the new game and the handover over a full aged log and over an empty log, the purge alone, and each number against AD-17's 1 s target and 2 s limit. A number past the limit also goes in `deferred:` with its probe.
17. `content/fixture-3day/playthrough.json`, `content/rush-week/playthrough.json` -- after the last `src/OcuRush` change, regenerate both on fresh stacks (Verification). Each must pass first time.

**Acceptance Criteria:**
- AC1 (DW-276). Given the proxy sample in front of a demo stack, when `ci/demo-test.sh` runs, then the matrix's three proxy rows hold and the 8.2c lots and `/seat` checks still pass. `tests/ci/demo.test.sh` passes, and each of its broken copies fails.
- AC2 (DW-276, integration). Given a seated page on a live stack, when `pace.spec.js` plays two days at full speed, then the page's API requests, replayed through `ocurush_api`'s rate and burst read from the conf, see no refusal.
- AC3 (DW-274). Given the out-of-range test, when it runs, then the config matrix rows hold: one row per new bad value, none per repeated read and none for an absent key. Through a real request, `ci/demo-test.sh` §7 sees one row for two reads. `heartbeat.spec.js` still holds the seat with 40.
- AC4 (DW-265). Given the README and `Installer.cls`, when `tests/ci/repo.test.sh` runs, then the IPM section holds the ruled caveats and the rerun sentence, and no longer holds "changes nothing". The README and the installer's package line share the sign-in phrase. `Test.Viewer` and `ci/ipm-test.sh` read the installer's new lines.
- AC5 (DW-277). Given the two install scripts, when `tests/ci/package.test.sh` runs, then each reads `TESTONLY` and names no test folder, and the literal copies fail. `ci/install-test.sh` and `ci/ipm-test.sh` pass.
- AC6 (DW-278). Given a full log of aged rows, when a new game and a handover run, then the matrix's aged-log row holds in `Test.EngineLog`, and `platform-facts.md` holds the measured numbers.
- AC7 (common bar, AD-7, AD-17). Given the final tree, when the content gates run on fresh stacks, then both regenerated reports pass first time within AD-17's limits, and `ci/gate.sh content` passes. The full unit, browser, contract and shell suites are green.

## Spec Change Log

## Review Triage Log

## Design Notes

**Governing decisions:**
- AD-7: the engine hash; both reports are regenerated.
- AD-9: the API routes the page calls.
- AD-10: the seat, the queue, and the poll pace (queued at most every 5 s, seated at most every 250 ms, heartbeat at most every 30 s); the idle limits are config values.
- AD-12: throwaway stacks.
- AD-13: the posture; the demo exposes only `/ocurush`; a package install makes no viewer.
- AD-15: one installer; `TESTONLY` is the one test-only definition.
- AD-17: the reset's 1 s target and 2 s limit, and the settle wait that is not counted.
- AD-18: the proxy, `Config` and the engine log's 3 days.
- Convention "Output": logging goes to `OcuRush.Engine.Log`, never the current device.

No AC contradicts an AD's Rule.

**Ledger inbox (Rule 17):** DW-276 is tasks 1-5 (AC1, AC2). DW-265 is tasks 9-12 (AC4). DW-274 is tasks 6-8 (AC3). DW-277 is tasks 13-14 (AC5). DW-278 is tasks 15-16 (AC6). None is declined.

**Integration ACs (Rule 1):** The story adds no service. The proxy limit's consumer is the page: AC2 runs the real page against the conf's real numbers. `Consumes:` the proxy sample (8.2, 8.2c), `Config` and `Log` (8.2c), and `Installer` (8.1). `Consumed-by:` the Contest Planner's redeploy of the sample.

**Extend, don't copy (Rule 2):**
- `has_api_limit` follows `has_seat_limit` and `limit_in_any_case`.
- The live flood follows §10's lots and `/seat` floods and §9's click-during-flood check.
- The fallback row uses `Log.Notice`.
- The aged-log test reuses `EngineLog`'s `Fill`/`LogAgo`/`SetLogAside` and `PlayThrough.Reset`'s measure.
- The two scripts copy `ci/demo-test.sh:105-106`'s two lines.
- The package-suite check copies `reads_the_parameters` (`tests/ci/demo.test.sh:108-111`) for one parameter, as a 3-line function. Each shell suite is self-contained, so the copy is kept.

**D1. The API limit (DW-276).** Measured from `web/js/main.js`:
- The page sends one read at a time (`reading`), and the next read waits at least `FAST` = 250 ms after the answer. So a seated page reads at most 4 times a second.
- A queued page reads every `SLOW` = 5 s, which is 0.2 a second.
- The heartbeat reads at most every `HEARTBEAT` = 30 s.
- A "busy" answer brings the next read 1 s later.
- Actions are one in flight per control. A day raises at most three scenes (AD-15), so at most 5 actions are in flight: new game, next day and three choices.
- A fast seated page therefore peaks at about 4 reads and at most 5 actions in one second, and sustains 4 a second.

The limit is `rate=10r/s`, `burst=20 nodelay`, 429.
- For one page, 10 r/s is 2.5 times the sustained pace, and the burst of 20 is twice a page's worst second (9).
- Shared address: when the judges sit behind one address, the queue cap of 20 bounds the load at one seated page and 20 queued pages: 4 + 20 × 0.2 = 8 requests a second, under the rate of 10. A tab refused with 429 shows its read notice and reads again 5 s later (`delayFor('error')`).
- A flooding address gets 20 requests at once, then 10 a second. Each takes the world lock for a short read.

AC2 measures the real page against the conf's numbers.

**D2. Lower bounds (DW-274, retro R7).** A place or seat is stamped when `Seat.Gate` takes the world lock, which may wait up to 10 s.
- `QueueIdle`: the queued page reads every 5 s, so stamps can be 5 s plus a 10 s lock wait apart. The bound is 15.
- `SeatIdleWaiting` and `SeatIdleAlone`: the heartbeat reads at most every 30 s, plus the 10 s wait. The bound is 40, the value `heartbeat.spec.js` proves live.
- `SeatActionIdle` and `SeatNotice` count game actions, which no poll makes, so they keep 1 (`ci/demo-test.sh` stores 4 and 3).

**D3. README caveat paragraph (owner-ruled words, U-170).**
- The paragraph after :103 reads: "Install it on a fresh instance of the contest image. The install changes the instance: it adds a service user, web applications without sign-in, production items, KPIs and cubes. The kit load needs internet access. If the kit tables already hold other rows, the install stops part way. There is no uninstall: to remove OcuRush, remove the instance."
- :105 ends: "Running the command again changes no setting and starts a new game."
- The Code Map's installer anchors back each claim.
- "Changes no setting": a rerun stores the profile's same values. `ipm-test.sh` §4 compares the classes, config, items, apps, users, roles and kit counts and finds them equal.

**D4. Aged-log probe (DW-278), run by the plan on a throwaway `ocr-9-0p-logtime` test-profile stack (Apple M4 Max, 16 CPUs, not capped; removed).**
- Setup: the log emptied, 10,000 rows dated 5 days back inserted, then one entry that writes the `log-full` marker (10,001 rows).
- `PlayThrough.Reset`: 0.250 to 0.255 s in 4 trials, against 0.207 to 0.211 s on a log without aged rows. Settle wait 0. Every aged row and the marker were gone after each trial.
- `Log.Purge(3)` alone over 10,001 aged rows: 0.039 to 0.040 s.
- Handover (`DELETE /seat` with one visitor waiting): 0.125 to 0.134 s with the aged log, 0.129 to 0.131 s without.

These numbers are far under the 2 s limit, so no fix is planned. Task 16 records the implement stage's 2-CPU numbers.

### Decided in-stage

- The fallback row is a `notice` (the engine used a default on its own), with code `config-default-used` and run "". Its marker is the child node `^OcuRush.Config(key, "logged")`, so a `Kill` of the key clears it. Two requests that read a new bad value at the same instant may each write a row. That is accepted, and `Gate`'s reads run one at a time under the world lock.
- An empty or non-numeric stored value counts as a value given and is logged. An absent key is not.
- The API location is `~*`, like its siblings. `/OCURUSH/API/...` is now forwarded and limited, as `/OCURUSH/api/seat` already was.
- The shared sign-in phrase is the README's "an administrator account of the instance", the wording `ci/ipm-test.sh` §4c proves (U-153). The installer's untested "may open /csp/sc" goes.
- `pace.spec.js` is a new browser spec in the desktop project: +1 test.

### Decided in-stage (veto window)

- **Security posture:** the per-address API limit, its numbers and its shared-address reasoning (D1); the three lower bounds (D2); the fallback row's content (key, value, default; no player data).
- **Public text:**
  - the README paragraph and sentence (D3, owner-ruled words);
  - the installer's two package lines;
  - the nginx comments;
  - `demo-deploy.md`'s bullets;
  - the platform-facts section;
  - the class docs.

  All of it is plain US English, names no other project, and claims only what the code does or what was measured.

### Size

Five small items, all release work, in one story by owner decision U-171 (Epic 9 holds 9.0 only). Splitting it would add a story to the epic, which is the owner's call, so no split is proposed. The engine items (tasks 6-8, 10, 15) share one regeneration of the reports.

## Verification

**Shared surfaces:**
- The nginx sample: `tests/ci/demo.test.sh` (42 checks before), `ci/demo-test.sh` §10, `demo-deploy.md`'s `note_agrees`, and `pace.spec.js`.
- The Config ranges and the engine log's rows: `SeatRule`, `heartbeat.spec.js` (40), `ci/demo-test.sh` (4, 3, 50, 1000), `NextLot`, and any test that counts engine-log rows.
- The installer's package lines: `Test.Viewer`, `ci/ipm-test.sh`.
- The README IPM section: `tests/ci/repo.test.sh` (65 checks before), `ci/install-test.sh` and `ci/ipm-test.sh`, which run the README's blocks verbatim. The blocks do not change.
- The test-folder reads: `tests/ci/package.test.sh` (13 checks before).
- The totals: unit 812 before (`SeatRule` and `EngineLog` change), browser 218 + 2 before (+1 planned), contract 37.
- The engine hash: both `playthrough.json` reports.

Every test added or changed passes on a fresh environment, in either order.

Every command runs in the foreground with `timeout: 600000`, its output in a file under the session scratchpad. If the harness moves a call to the background, wait for its notice, never start a second copy, and never end the turn while it runs. Stacks are `ocr-9-0-*`, at most two `ocr-*` at once, each removed by its starter. A unit stack runs the classes built into it, so after a source change, rebuild it or load the changed classes. After every gate run before the final regeneration, run `git checkout -- content/<season>/playthrough.json`.

**Commands:**
- (loop) `bash ci/stack.sh up 9-0 u1`, then one call per class: `OCR_UNIT_STACK=ocr-9-0-u1 OCR_UNIT_CLASSES='<c>' bash ci/unit-test.sh` for `SeatRule`, `EngineLog`, `Viewer`, `SeatHandover`, `NextLot`, `Reset`. Expected: all passed.
- (loop) `bash tests/ci/demo.test.sh`, `bash tests/ci/package.test.sh`, `bash tests/ci/repo.test.sh`, `bash tests/ci/platform-facts.test.sh`. Expected: pass.
- (loop) `OCR_STORY_KEY=9-0 bash ci/e2e.sh browser e2e/pace.spec.js e2e/heartbeat.spec.js`. Expected: pass; record the printed peak.
- (once) `OCR_STORY_KEY=9-0 bash ci/demo-test.sh`. Expected: rc 0 with the three new proxy probes; record `elapsed=` and the 429 counts.
- (once) `OCR_STORY_KEY=9-0 bash ci/install-test.sh`, then, in its own call, `OCR_STORY_KEY=9-0 bash ci/ipm-test.sh`. Expected: rc 0.
- (once) Task 16's measurement: `OCR_STACK_CPUS=2 bash ci/stack.sh up 9-0 lt`, the D4 probe (three trials each), then `bash ci/stack.sh down ocr-9-0-lt`.
- (once) Regeneration (task 17):
  - `OCR_STACK_PROFILE=local OCR_STACK_CPUS=2 bash ci/stack.sh up 9-0 rw`, then `bash ci/content-gate.sh ocr-9-0-rw rush-week`;
  - `bash ci/stack.sh up 9-0 cg`, then `bash ci/content-gate.sh ocr-9-0-cg fixture-3day`;
  - remove both stacks, then `bash ci/gate.sh content`.
  - Expected: PASS first time. Record the maxima.
- (once) The browser suite in three calls:
  - `OCR_STORY_KEY=9-0 bash ci/e2e.sh browser e2e/art.spec.js e2e/frame.spec.js e2e/motion.spec.js e2e/phases.spec.js e2e/real.spec.js e2e/pace.spec.js`;
  - `OCR_STORY_KEY=9-0b bash ci/e2e.sh browser e2e/board-null.spec.js e2e/heartbeat.spec.js e2e/season.spec.js e2e/seat-fixtures.spec.js e2e/seat.spec.js e2e/tablet.spec.js`;
  - `OCR_STORY_KEY=9-0d OCR_STACK_PROFILE=local bash ci/e2e.sh browser e2e/dashboard.spec.js`.
  - Expected: pass; 219 + 2.
- (once) `OCR_STORY_KEY=9-0 bash ci/e2e.sh contract`. Expected: 37 pass.
- (once) The full unit suite on a fresh `ocr-9-0-f1` built from the final tree, in batches of about 100 tests, one call each: `OCR_UNIT_STACK=ocr-9-0-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh`. Expected: declared = passed = the new total.
- (once) Hermeticity:
  - `SeatRule EngineLog Viewer` on a fresh stack, then the reverse order on another;
  - `e2e/pace.spec.js` with `e2e/heartbeat.spec.js`, in both orders;
  - the shell suites forward and reversed.
  - Expected: all green.
- (once) `bash ci/gate.sh shell`, then `bash ci/gate.sh paths`, with no `ocr-*` stack up. Expected: PASS.

**Pinning mutations** (each run, observed red, reverted, the tree byte-identical, then recorded here as a `mutation:` line):
- AC1: the API location moved before the seat location → `demo.test.sh` order check red. `burst=200` → `ci/demo-test.sh` flood row red.
- AC2: `FAST` = 25 in `main.js` → `pace.spec.js` red.
- AC3: the `logged` check removed from `Whole` → `SeatRule` "one row per new value" red. `QueueIdle` low back to 1 → `SeatRule` 14-row red.
- AC4: the old :105 sentence restored → `repo.test.sh` red. The installer line's old wording → `Test.Viewer` and the shared-phrase check red.
- AC5: `"src/OcuRush/Test"` restored in `ci/ipm-test.sh` → `package.test.sh` red.
- AC6: `Hang 2.1` in `Log.Purge` → `Test.EngineLog` aged-log test red.
- AC7: covered by `ci/gate.sh content` on the regenerated reports.

## Auto Run Result

Status: ready-for-dev
Blocking condition: none
