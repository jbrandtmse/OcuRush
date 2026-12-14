---
title: 'Story 9.0: Epic 8 deferred cleanup'
type: 'chore'
created: '2026-12-14'
status: 'done'
review_loop_iteration: 0
baseline_revision: 'dd88fe708ad14bf19ec9bf1549c199d3d1ee41a2'
baseline_commit: 'dd88fe708ad14bf19ec9bf1549c199d3d1ee41a2'
followup_review_recommended: true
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

### Review Findings

Code review 2026-12-14 (first full review; four layers, 34 rows, 19 entries after grouping: high 0, medium 3, low 16; 7 rows rejected). Fields: severity, fix-risk, footprint, spec-status.

- [x] [Review][Decision] README IPM caveats (owner-ruled words, U-170) understate what the install and a rerun change (medium, fix-risk low, in-story, spec-bound by D3) — "Running the command again changes no setting" holds only while no number was changed by hand. A rerun writes every number back to the profile's (`Config.cls:156-163` `StoreSeat`, called by `Installer.cls:264-273` `StepConfig`) and rotates the service user's password (`Installer.cls:278-281`). The list leaves out the roles (`Product/Security.cls` `EnsurePlayerRole`, `EnsureEngineAccess`), the stored interoperability credential and the kit and season rows. Every claim the paragraph does make holds at its anchor: service user `:278`, web applications without sign-in `:432-450` with `Security.cls:419` (`AutheEnabled` 64), production items `:389`, KPIs (`ActivateSeason` → `EnsureKpis`), cubes `:365` and `:1122`, the kit download `:1072-1081`, the stop at `:1104`, no uninstall (`module.xml` holds one `Invoke`, Activate phase). The shared sign-in phrase is the same in the README and both installer package lines. Resolved: the words are the owner's and were not rewritten → DW-280 `decision-pending` (human=owner; veto U-172).
- [x] [Review][Patch] The §10 player-during-flood row clicked after a fixed `sleep 0.5`, with no sign the flood was refusing (medium, Rule 19 readiness, fix-risk low, in-story) [ci/demo-test.sh:444-490] — it now probes 127.0.0.4 until 200, starts the flood, probes until 429, then clicks, and fails if the flood had ended before the last read.
- [x] [Review][Patch] `TestAConfigFallbackTheFullLogRefusedIsLoggedByALaterRead` assumed no leftover marker (medium, Rule 19 hermeticity, fix-risk low, in-story) [src/OcuRush/Test/EngineLog.cls:386] — it kills the key before it stores "x".
- [x] [Review][Patch] The fallback row's text was never checked for the value given (low, fix-risk low, in-story) [src/OcuRush/Test/SeatRule.cls:404-407] — the row for 'x' must name `"x"`.
- [x] [Review][Patch] "The earlier bad value logs again" could not fail alone: the marker held "" when 'x' came back (low, fix-risk low, in-story) [src/OcuRush/Test/SeatRule.cls:404-417] — 'x' is logged before the reads in range, so the second row needs the clear.
- [x] [Review][Patch] "cannot delay the seated player on another address" overclaims: each request the zone admits still takes the world lock (`Seat.cls:124`) (low, fix-risk low, in-story) [deploy/nginx-ocurush.conf:19-21, docs/handoff/demo-deploy.md:27, ci/demo-test.sh:416] — reworded to what the code and §10 show.
- [x] [Review][Patch] The aged-log section said nothing was excluded after naming the warm-up run it left out (low, fix-risk low, in-story) [docs/handoff/platform-facts.md:554].
- [x] [Review][Patch] "about 0.04 s to a new game and to a handover, which is the purge's own time" was an unmarked inference, and the handover's difference of means is 0.03 s (low, fix-risk low, in-story) [docs/handoff/platform-facts.md:554].
- [x] [Review][Patch] The README's "starts a new game" on a rerun was checked only as text (low, fix-risk low, in-story) [ci/ipm-test.sh:329-331] — the second install's `Game:` line must name a higher run (live: run 1, then run 2).
- [x] [Review][Patch] `page_pace_agrees` typed 0.2 where it claims to derive 1000 / SLOW (low, fix-risk low, in-story) [tests/ci/demo.test.sh:126,137].
- [x] [Review][Patch] The §10 floods counted only 200 and 429, so 5xx or 000 answers passed; the background flood was unbounded (low, fix-risk low, in-story) [ci/demo-test.sh:420,425,452,479-481] — the totals must be 100 with no other code, and each flood curl is bounded by `timeout 10` and `--max-time 5`.
- [x] [Review][Patch] The two 100-read floods were sequential, so answers of about 80 ms or more could keep the bucket under its burst (low, fix-risk low, in-story) [ci/demo-test.sh:417,422] — now `--parallel --parallel-max 25` (live: 21 x 200 and 79 x 429 each).
- [x] [Review][Patch] The three 429 action cases' last assertion passed before the second answer arrived, because `act()` clears the action line on the press (`main.js:320-323`) (low, fix-risk low, in-story) [tests/e2e/phases.spec.js] — the line is read 500 ms after the second request.
- [x] [Review][Patch] AC7 had no `mutation:` line (low, Rule 19, in-story) [## Verification] — recorded under "Code review" below.
- [x] [Review][Defer] GET, HEAD, PUT and OPTIONS of `/ocurush/api/seat`, and pages under `/ocurush/`, reach the instance in no zone (low, fix-risk med, in-story, the 8.2c seat location the spec keeps) [deploy/nginx-ocurush.conf:44-48,69] — deferred: DW-281 `wontfix-accepted`; GET `/seat` answers `NotFound` without the world lock.
- [x] [Review][Defer] No test makes `Log.Notice` fail with an error, so the "failed save leaves the marker unset" branch is unpinned (low, fix-risk med, in-story) [src/OcuRush/Engine/Config.cls:91] — deferred: DW-282 `wontfix-accepted`; it needs a failure double in `Log`; the full-log half is pinned.
- [x] [Review][Defer] `Seat.Status`'s "takes no lock, writes nothing" and `Api.Game.Health`'s "with no write" are stale: through `Config.Whole` they now try a log row and a marker. Under the health route's read-only role the write fails (low, fix-risk med, out-of-footprint) [src/OcuRush/Engine/Seat.cls:345, src/OcuRush/Api/Game.cls:77] — deferred: DW-283 `wontfix-accepted`. The fix is an engine edit that would need both reports regenerated; the lead routes non-HIGH engine findings.
- [x] [Review][Defer] `Config.Whole`'s check-then-write is unlocked, and the lots route and gateway jobs read outside the world lock, so simultaneous reads can each log a new bad value (low, in-story, spec-bound) [src/OcuRush/Engine/Config.cls:89-91] — deferred: DW-284 `by-design`. Decided in-stage accepts the duplicate; its "Gate's reads run one at a time" premise does not cover these readers.
- [x] [Review][Defer] The marker follows `Notice` OK and `Full()` 0, not a saved row, so a `log-full` row left under the cap would log one row per read (low, in-story) [src/OcuRush/Engine/Config.cls:91] — deferred: DW-285 `wontfix-theoretical`; only `Log.Purge` deletes rows on a live instance.

Rejected:
- `low` (acceptance, blind) `pace.spec.js`'s replay pins the burst, not the rate. Task 5 defines a two-day play: the rate is pinned statically by `page_pace_agrees` and the page by `peak <= 9`. A live check of the rate needs a longer play.
- `low` (blind) "at most 4 reads a second" is not a strict bound. After an action the page schedules `FAST` (`main.js:341`). Immediate reads only follow a 423 or a seat change, and the measured peak is 6 of 9.
- `false` (blind) the marker `Set` could throw after the row is saved. The row and the marker live in one database (`%DB_SC`), so a caller that can save the row can set the marker.
- `low` (blind) the spec's status fields and the pre-QA totals. The fix would edit the spec under review; the frontmatter `status` is build-auto's state, and QA's section holds the new totals.
- `low` (blind) `TESTONLY` is only checked to be non-empty. It is a repository constant, and a shape guard adds code for no reachable case.
- `false` (gap) the exact counts race with the stack's healthcheck. The health route runs as `OcuRushPlayer` (`%DB_SC:R`, `Product/Security.cls:19`) and never gains the engine role (only `Turn.Route` adds it, `Engine/Turn.cls:163`), so it writes no row and no marker.
- `maybe-false` (edge) §10's POST `/seat` could answer queued, or the advance 409, after `Seat.Clear`. That would only be low. Settling it needs a run where POST `/seat` after `Seat.Clear` answers queued.
- Parts of other rows: `SeatRule`'s teardown restores the value but not a marker (low, throwaway stacks only); a marker the read-only health route cannot clear keeps a re-broken value silent (the marker semantics the implement review decided, blind 3); `ACTIONS=5` and the peak of 9 are D1's design constants (AD-15: three scenes a day).

## Spec Change Log

- 2026-12-14, implement stage. The Verification mutation "`FAST` = 25 in `main.js` → `pace.spec.js` red" is contradicted by the code: with `FAST` = 25 the page still reads only as fast as one answer comes back (about 13 requests in its busiest second, 50 reads over a 7-s play, greatest excess 4.74 of the burst of 20), so the replay through `rate=10r/s burst=20 nodelay` refuses nothing. `pace.spec.js` therefore also asserts that the peak count in any 1-s window is at most 9, the worst second that D1 and the conf's comment state (4 reads and 5 actions); the same mutation then goes red on that assertion. The assertion makes the test stricter, never more tolerant. The unmutated page's peak is 6 (23 to 25 requests, 16 to 18 reads, 7 actions, greatest excess 0.7 to 0.8 of 20).
- 2026-12-14, implement stage. `ci/demo-test.sh` §7 counts the `config-default-used` rows with `SUM(CASE WHEN Subject = ? ...)`, not `MIN(Subject)`: the `Subject` column compares and sorts without regard to case, so `MIN` returned `QUEUEIDLESECONDS`.
- 2026-12-14, implement stage. Counts after the change: `tests/ci/repo.test.sh` has 73 `check` lines (65 before) and prints 99 results, because some checks loop; `tests/ci/demo.test.sh` prints 50 (42 before: one `has_api_limit` check, six broken copies of it, one note broken copy); `tests/ci/package.test.sh` prints 23 (the two script checks and their two broken copies are new). The "65 checks" and "42 checks" in the Code Map count what they counted when written; no AC changes.

- 2026-12-14, review stage. `tests/ci/build.test.sh` runs `ci/install-test.sh` from a scratch tree with no `src/`; the new `TESTONLY` read failed there ("the install test says the install passed its limit" red under `ci/gate.sh shell`). The scratch tree now gets `Installer.cls`. A shared surface (the install script's inputs) the plan did not list.
- 2026-12-14, review stage. `Test.Clock` allows a clock read only in listed members; the aged-log test's `$ZHorolog` was outside the list. The handover timing moved into `Test.EngineLog:TimedHandover`, listed as "call timing" in `Test.Clock`'s `Allowed`.
- 2026-12-14, review stage. `Config.Whole`'s marker is now set only when `Log.Notice` answers OK and `Log.Full()` is 0: a log at its cap drops rows with an OK status, so the status alone does not say a row was written. `phases.spec.js` gains one case (the page's read after a 429 that is not JSON), so the browser total is 220 + 2, not the 219 + 2 the spec expected.

## Review Triage Log

### 2026-12-14 - Review pass
- verdicts: 26 rows (the findings of the four layers, where one defect was reported by more than one layer it shares a row) - high 0, medium 3, low 16, false 5, maybe-false 2
- findings:
  - `[low]` `[patch]` (blind 1, edge 1, edge 9) the config marker was set before the row, so a row the log refused was never retried - `Config.Whole` now sets the marker only when `Log.Notice` returns OK and `Log.Full()` is 0 (a full log drops rows with an OK status); new `Test.EngineLog` test and mutation line.
  - `[low]` `[reject]` (blind 2, edge 3) two readers at the same instant may each write a row - decided in-stage in Design Notes (reads run one at a time under the world lock in `Gate`); the spec's accepted risk.
  - `[low]` `[reject]` (blind 3) the marker outlives its purged row - by design: the marker is the "value last logged" the matrix specifies; a log purge is not a change of value; fix would add a purge hook.
  - `[medium]` `[patch]` (blind 4, edge 5, gap 4) `grep -q` after a `docker exec curl` pipe under `pipefail` can fail by SIGPIPE - `ci/demo-test.sh` captures the codes first, as its sibling floods do.
  - `[false]` `[reject]` (blind 5) the `peak <= 9` assertion can fail on jitter - reads are at least 250 ms apart plus the answer time, and a half-open 1 s window holds at most 4 reads; D1 states 9 as the worst second; 3 runs measured 6.
  - `[low]` `[reject]` (blind 6) a flooder behind the same address as a seated player refuses that player too - true of the 8.2c zones as well; the shared-address case is stated in D1 and the conf; no per-user identity exists to key on (AD-13).
  - `[low]` `[reject]` (blind 7) no `Try` in the aged-log test - `OnAfterOneTest` puts the log back and no assertion throws; a thrown error is a red test.
  - `[low]` `[patch]` (blind 8) platform-facts gaps - the purge row now says "part of a reset", the first-run exclusion names its reason as an inference, and the section says the numbers are arm64 and not the amd64 demo host.
  - `[low]` `[reject]` (blind 9) no end-to-end check or operator note for the raised floors - D2 and the spec's decision; `heartbeat.spec.js` proves 40 live; the notice row names a rejected value.
  - `[low]` `[reject]` (blind 10) README does not say what a part-way stop leaves - the caveat words are owner-ruled (U-170).
  - `[low]` `[reject]` (edge 2) a digit string of over 300 digits can overflow `+tValue` - the old `Whole` did the same; a reachable value needs an operator to store 300 digits; no user path.
  - `[maybe-false]` `[reject]` (edge 4) a transaction that rolls back after the marker is set - `Whole` runs under `Gate`'s world lock outside a transaction by the code read here; would need a transaction around a gated read; a low even if true.
  - `[low]` `[patch]` (edge 6) the player-on-127.0.0.5 wait loop blamed a missing scene when the phase was never reached - one more line in `ci/demo-test.sh` names the phase.
  - `[false]` `[reject]` (edge 7) the reports are not regenerated - task 17 runs once on the final tree, after review.
  - `[low]` `[reject]` (edge 8) "never throws" claim covers only the Try - the old method had the same shape; see edge 2.
  - `[medium]` `[patch]` (gap 1) the 429 recovery the conf and `demo-deploy.md` promise was unpinned - new `phases.spec.js` case and mutation line.
  - `[medium]` `[patch]` (gap 2) the "a kill of the key clears its marker" assertion could not fail (`Kill` removes descendants) - it now stores 'x' again after the kill and expects one more row; mutation line.
  - `[low]` `[reject]` (gap 3) `SeatRule` counts rows above a mark on a log that may be full - tests run one at a time and the log tests put the log back.
  - `[low]` `[reject]` (gap 5) sub-rows of the live checks have no mutation line of their own - one demonstrated mutation per AC, as Rule 19 says; AC1 and AC3 each have two.
  - `[false]` `[reject]` (gap 6) AC7 and task 17 are not in the diff - they run after review, once.
  - `[low]` `[reject]` (gap 7) `ci/unit-test.sh` still types the test folder - out of the story's scope (DW-277 names two scripts).
  - `[low]` `[reject]` (gap 8) `reads_testonly` reads source text only - the two scripts run in `install-test.sh` and `ipm-test.sh`, which pass.
  - `[low]` `[patch]` (intent) the "never show the fallback row in a route reply" boundary had no assertion at the reply - `ci/demo-test.sh` section 7 keeps both reply bodies and fails if either holds `config-default-used`.
  - `[false]` `[reject]` (intent, pace through nginx) the page-pace spec runs against the stack directly and replays through a model - the spec's task 5 says so; the live flood rows cover nginx itself.
  - `[false]` `[reject]` (intent, no baseline run) the flood test has no run without the zone - the demo mutation `burst=200` is the baseline.
  - `[maybe-false]` `[reject]` (intent) a `config-default-used` row could reach the play-through reports - the reports hold counts of rows the run wrote; no config key is stored out of range in a gate run; settled by the regeneration passing.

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
  - mutation: the `~* ^/ocurush/api/` block moved before the seat location in `deploy/nginx-ocurush.conf` → `bash tests/ci/demo.test.sh` 49 passed, 1 failed ("the API location does not come after the seat and lots locations"); reverted, `cmp` identical.
  - mutation: `burst=20` → `burst=200` in the API location, run through the real §7 and §10 snippets of `ci/demo-test.sh` (nginx 1.28.0 in the namespace of the throwaway stack `ocr-9-0-u1`; the whole script is a (once) run for the spawning agent) → "100 quick reads of /ocurush/api/state from one address answered 100 x 200 and 0 x 429; expected at least 20 (the burst) and 1"; reverted, `cmp` identical.
- AC2: `FAST` = 25 in `main.js` → `pace.spec.js` red.
  - mutation: `FAST` = 25 in `web/js/main.js` → `pace.spec.js` red on the peak assertion (peak 13 in any 1-s window, 50 reads, 0 refused, greatest excess 4.74 of 20; "Expected: <= 9, Received: 13"); reverted, `cmp` identical. The replay alone stays green with `FAST` = 25 (see the Spec Change Log).
  - mutation (review patch): `|| outcome === 'error'` removed from `delayFor` in `web/js/main.js` → `phases.spec.js` red on "a read the proxy refuses with a 429 that is not JSON shows the read notice and the next read comes after 5 s" (gap 254 ms, expected at least 4500); reverted, `cmp` identical, `git status --short web` clean.
- AC3: the `logged` check removed from `Whole` → `SeatRule` "one row per new value" red. `QueueIdle` low back to 1 → `SeatRule` 14-row red.
  - mutation: the `logged` condition in `Config.Whole` replaced by `If 1` → `SeatRule` red ("queueCap stored as '0': one row for the new value, none for the repeated reads (failed)" and the same for '101', 'x' and '1.5'); reverted, `cmp` identical, class loaded again, `SeatRule` 26 passed.
  - mutation: `QueueIdle`'s low bound 15 → 1 → `SeatRule` red ("queueIdleSeconds stored as '14' reads its default 120 (failed)", and "stored as '14': one row for the new value" failed); reverted, `cmp` identical, `SeatRule` 26 passed.
  - mutation (review patch): the marker moved out of the key's subtree in `Config.Whole` (`^OcuRush.Config(key, "logged")` to `^OcuRush.ConfigLogged(key)`, all four uses) → `SeatRule` red on every key's "a kill of the key cleared its marker, so the same value 'x' logs again" (25 passed, 1 failed); reverted, `cmp` identical, class loaded again.
  - mutation (review patch): the `'##class(OcuRush.Engine.Log).Full()` guard removed from `Config.Whole` → `Test.EngineLog` red on `TestAConfigFallbackTheFullLogRefusedIsLoggedByALaterRead` ("and no marker says the value was logged", "and, with room in the log, writes the row"; 15 passed, 1 failed); reverted, `cmp` identical, class loaded again, `EngineLog` 16 passed.
- AC4: the old :105 sentence restored → `repo.test.sh` red. The installer line's old wording → `Test.Viewer` and the shared-phrase check red.
  - mutation: "Running the command again changes no setting and starts a new game." → "changes nothing." in `README.md` → `repo.test.sh` 97 passed, 2 failed (the IPM sentences check and the new "no longer says changes nothing" check); reverted, `cmp` identical.
  - mutation: the package closing line of `Installer.ClosingLines` back to "sign in with an account of this instance that may open /csp/sc." → `repo.test.sh` 98 passed, 1 failed (the shared sign-in phrase check) and `Test.Viewer` red ("one dashboard line asks for an administrator account of the instance (failed)"); reverted, `cmp` identical, class loaded again, `Viewer` 5 passed.
- AC5: `"src/OcuRush/Test"` restored in `ci/ipm-test.sh` → `package.test.sh` red.
  - mutation: `src/OcuRush/'"$TESTONLY"'` → `src/OcuRush/Test` in `ci/ipm-test.sh` → `bash tests/ci/package.test.sh` 22 passed, 1 failed ("ci/ipm-test.sh reads TESTONLY from Installer.cls and names no test folder"); reverted, `cmp` identical.
- AC6: `Hang 2.1` in `Log.Purge` → `Test.EngineLog` aged-log test red.
  - mutation: `Hang 2.1` at the start of `Log.Purge`'s `Try` → `Test.EngineLog` red on `TestAResetOverAFullAgedLogTakesAtMostTwoSeconds` ("the new game took 2.369 s less the settle wait; the limit is 2 s" and "the handover took 2.376 s ..."); reverted, `cmp` identical, class loaded again, `EngineLog` 15 passed.
- AC7: covered by `ci/gate.sh content` on the regenerated reports.

**QA stage (2026-12-14).** Files created or changed by QA (marked `(QA)`):
- `src/OcuRush/Test/SeatRule.cls` (QA): new `TestAnEmptyOrNonNumericFirstValueIsLoggedOnce` (an empty, non-numeric or fractional value as the first bad value of a key with no marker logs one row, repeated reads none, a different bad value one more, an absent key none). `SeatRule` is 27 tests now (26 before).
- `tests/ci/demo.test.sh` (QA): new `page_pace_agrees`, which derives the API limit's arithmetic from `web/js/main.js` (`FAST`, `SLOW`), `Config.cls` (`QUEUECAP`) and the zone's rate and burst, and reads the figures in the conf's comment and in `demo-deploy.md`; five broken copies; header. 56 results (50 before).
- `tests/e2e/phases.spec.js` (QA): three tests for a 429 that is not JSON on an action the API zone limits (a choice, Next day, New game): the action line, the control usable again, a second press sent. 84 tests in the file (81 before).
- Totals after QA: unit 815 (814 + 1), browser 223 + 2 (220 + 3 + 2).
- mutation (QA): `If '($Data(...logged...) # 2) || (... '= tValue)` in `Config.Whole` replaced by `If $Get(^OcuRush.Config(key, "logged")) '= tValue` (an empty first bad value looks already logged) → only `TestAnEmptyOrNonNumericFirstValueIsLoggedOnce` red (26 passed, 1 failed; no other `SeatRule` test notices); the same condition replaced by `If 1` → both it and `TestOutOfRangeConfigValuesFallBackToTheirDefaults` red (25 passed, 2 failed). Scratch copies loaded into a throwaway unit stack, the repository copy loaded back, tree untouched. AC3.
- mutation (QA): `If '(tCutoff ] ...) Quit` in `Log.Purge` changed to also quit past id 9990 (the purge leaves 10 aged rows) → `Test.EngineLog` red on "every aged row is gone after the new game" and "after the handover" in `TestAResetOverAFullAgedLogTakesAtMostTwoSeconds` (13 passed, 3 failed); scratch copy loaded, repository copy loaded back. AC6.
- mutation (QA): `limit_req_status 429;` of the API location changed to 503 in `deploy/nginx-ocurush.conf` → `bash tests/ci/demo.test.sh` 55 passed, 1 failed ("the API location has no limit_req with burst 20, nodelay and status 429"); `git checkout` restored the file, status and diffstat identical. AC1.
- mutation (QA): the zone's `rate=10r/s` to `1r/s` and `burst=20` to `5` in `deploy/nginx-ocurush.conf` → `pace.spec.js` red ("replayed through rate=1r/s burst=5 nodelay: 11 refused, greatest excess 4.98 of 5"; Expected 0, Received 11); `git checkout` restored the file. The rate alone at `1r/s` stays green (greatest excess 15.76 of 20: the burst absorbs a page's 23 requests), so the burst is what the replay pins; the peak assertion (at most 9) guards the page. AC2.
- mutation (QA): the sentence "There is no uninstall: to remove OcuRush, remove the instance." removed from `README.md` → `tests/ci/repo.test.sh` 98 passed, 1 failed ("IPM section: it does not say 'There is no uninstall: ...'"); `git checkout` restored the file. AC4.
- mutation (QA): the literal `Test` put back in place of `$TESTONLY` in the `docker cp` line of `ci/install-test.sh` → `tests/ci/package.test.sh` 22 passed, 1 failed ("ci/install-test.sh reads TESTONLY from Installer.cls and names no test folder"); `git checkout` restored the file. AC5.
- mutation (QA): `FAST` 250 to 100 in `web/js/main.js` → `tests/ci/demo.test.sh` red on `page_pace_agrees` ("a seated page and 20 queued pages send 14 requests a second, not under the rate of 10"); `git checkout` restored the file. The conf's pace figures.
- mutation (QA): the `else if (!r.ok) actionNotice = ...` line removed from `act` in `web/js/main.js` (served from a scratch copy copied into a throwaway stack) → the three new `phases.spec.js` cases red, and "choice refused (409 and 400)" red too; the repository copy copied back (same md5). The 429 recovery for actions.
- `git status --short` and `git diff --stat` were identical before and after each mutation of a tree file.

**Code review (2026-12-14).** Files changed by the review's patches: `ci/demo-test.sh`, `ci/ipm-test.sh`, `deploy/nginx-ocurush.conf`, `docs/handoff/demo-deploy.md`, `docs/handoff/platform-facts.md`, `src/OcuRush/Test/EngineLog.cls`, `src/OcuRush/Test/SeatRule.cls`, `tests/ci/demo.test.sh`, `tests/e2e/phases.spec.js`. Nothing under `src/OcuRush` outside `Test/` changed, so both reports stand (`bash ci/gate.sh content` PASS). Runs: shell suites demo 56, platform-facts 7, repo 99, package 23; `SeatRule` 27 and `EngineLog` 16 on `ocr-9-0cr-u1`, then `EngineLog SeatRule` in one batch 43; `ci/demo-test.sh` rc 0, `elapsed=150` (the floods 21 x 200 and 79 x 429 each; the player's choice applied in 0.152 s with the flood refusing before the click and running after the last read); `ci/ipm-test.sh` rc 0, `elapsed=48 second=21` (new game: run 1, then run 2); `phases.spec.js` 84 passed. Every stack was removed.
- mutation (code review): one comment line appended to `src/OcuRush/Engine/Clock.cls` (the engine hash) → `bash ci/gate.sh content` red on both seasons ("the report's engine hash d095ac64... is not the source's b93a6aad..."); the copy put back, `cmp` identical, status and diffstat identical. AC7.
- mutation (code review): the value dropped from `Config.Whole`'s notice text (`"The stored value of the setting "`) in a scratch copy loaded into `ocr-9-0cr-u1` → `SeatRule` red only on "<key>'s row names the value given, "x"" for all nine keys (26 passed, 1 failed). AC3.
- mutation (code review): the in-range `Kill` of the marker removed from `Config.Whole` in a scratch copy loaded into `ocr-9-0cr-u1` → `SeatRule` red on "<key>: the earlier bad value 'x', which the marker held, logs again after a read in range" (and on the clear check), 26 passed, 1 failed; the repository copy loaded back, `SeatRule` 27 passed. AC3.
- mutation (code review): `burst=20` → `burst=200` in the API location of `deploy/nginx-ocurush.conf`, then the whole `ci/demo-test.sh` with the parallel floods → red, "100 quick reads of /ocurush/api/state from one address answered 100 x 200 and 0 x 429; expected at least 20 (the burst) and 1, and no other code"; the copy put back, `cmp` identical, status and diffstat identical. AC1.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** All five Epic 8 items are done. DW-276: the proxy sample has a per-address zone for the API routes (`ocurush_api`, 10 r/s, burst 20, 429, any letter case, after the `/seat` and `lots/next` locations), tested statically, through nginx with real floods, and by the new `pace.spec.js`. DW-274: `Config.Whole` writes one `config-default-used` notice per new bad value, and the three lower bounds are 15, 40 and 40. DW-265: the README caveats and the shared sign-in wording. DW-277: the two install scripts read `TESTONLY`. DW-278: the aged-log reset and handover are pinned at 2 s and written up with measured numbers. Both play-through reports were regenerated once on the final `src/OcuRush` tree. Nothing was raised, excluded or made more tolerant; `deferred:` stays empty.

**Files changed.**
- `deploy/nginx-ocurush.conf`, `docs/handoff/demo-deploy.md`, `tests/ci/demo.test.sh`, `ci/demo-test.sh`: the API zone, its note and its checks (static, §10 floods, §7 fallback row through a real request).
- `tests/e2e/pace.spec.js` (new), `tests/e2e/phases.spec.js`: the page's pace against the conf's numbers; the page's read after a 429.
- `src/OcuRush/Engine/Config.cls`, `src/OcuRush/Engine/Log.cls`, `src/OcuRush/Test/SeatRule.cls`, `src/OcuRush/Test/EngineLog.cls`, `src/OcuRush/Test/Clock.cls`: the fallback row, the bounds, the tests.
- `README.md`, `src/OcuRush/Install/Installer.cls`, `src/OcuRush/Test/Viewer.cls`, `ci/ipm-test.sh`, `tests/ci/repo.test.sh`: caveats and the shared sign-in phrase.
- `ci/install-test.sh`, `ci/ipm-test.sh`, `tests/ci/package.test.sh`, `tests/ci/build.test.sh`: `TESTONLY`.
- `docs/handoff/platform-facts.md`: the aged-log section.
- `content/fixture-3day/playthrough.json`, `content/rush-week/playthrough.json`: regenerated.

**Review.** Four layers, 26 triage rows: patches applied 7 (high 0, medium 3, low 4), rejected 17 and false 5 with their reasons in the Review Triage Log, none deferred. Medium patches: the `grep -q` after a `docker exec` pipe under `pipefail`; the unpinned page reaction to a 429 read (new `phases.spec.js` case); the `Kill` marker assertion that could not fail. Low patches: the marker only after the row was written and the log has room; the platform-facts wording; the phase message in the player wait loop; the no-fallback-row-in-a-reply check.

**Follow-up review recommended: true.** Reason: three mediums were patched, and one of the patches (`Config.Whole` calling `Log.Full()` before it sets the marker) is unmeasured for its cost on a non-full 10,000-row log (inference: milliseconds, once per new bad value, under the world lock in `Gate`).

**Verification (final tree).**
- Unit: 814 declared, 814 passed (812 before, +2 in `Test.EngineLog`), in nine batches on a fresh `ocr-9-0-f1`; one batch (`Clock`) was red on the aged-log test's clock read and passed after the fix, `Clock` and `EngineLog` run again on the same stack with the two fixed classes loaded. Hermeticity: `SeatRule EngineLog Viewer` 47 passed, reversed 47 passed, each on a fresh stack.
- Browser: 172 + 48 desktop and tablet, + 2 dashboard (218 + 2 before; 220 + 2 now, the spec's planned +1 and the 429 case). `pace.spec.js` printed 24 to 25 requests (17 to 18 reads, 7 actions), peak 6 in any 1-s window, 0 refused, greatest excess 0.78 to 0.96 of 20. `pace.spec.js` with `heartbeat.spec.js` passed together; each also passed alone in a batch of the suite.
- Contract: 37 passed.
- `ci/demo-test.sh`: rc 0, `elapsed=158`. 429 counts: lots 11 x 200 and 49 x 429 in 60; `/seat` DELETE 14 x 429 of 20; `/state` 21 x 200 and 79 x 429 of 100 (capitals the same); the flood during the player's choice 100 x 200 and 79,100 x 429, choice 202, applied in 0.161 s; 10 reads from the address with spent budgets 10 x 200, no 429; POST `/seat` 6 x 200 and 14 x 429.
- `ci/install-test.sh`: rc 0, `elapsed=68`. `ci/ipm-test.sh`: rc 0, `elapsed=46 second=20` (rush-week 80 s, fixture-3day 42 s in its play-through).
- DW-278 on 2 CPUs (`cpus=2 cpu.max=200000 100000`, arm64): new game over a full aged log 0.244 to 0.249 s, over an empty log 0.203 to 0.217 s; handover 0.246 to 0.249 s and 0.201 to 0.241 s; `Log.Purge(3)` alone 0.038 to 0.040 s. Measured before the review patches; none of them touch the reset path.
- Content gate, `rush-week` (stack with `OCR_STACK_CPUS=2`): advanceToReady max 1.95 s (target 2, limit 4), clickToApplied max 0.306 s (0.5, 1), reset max 0.472 s (1, 2); report blob `52370890bea148c14296e7db7f9a08c770db7bda`. `fixture-3day`: 1.943 s, 0.308 s, 0.393 s; report blob `5b4f1eb6a97eb9a5336827e4bffbbeda4ffb2f74`. Both PASS first time; `ci/gate.sh content` PASS. Regenerated once, after the last change under `src/OcuRush` outside `Test/`.
- Gates: `ci/gate.sh shell` PASS (the first run failed in `tests/ci/build.test.sh`, fixed, see the Spec Change Log, then PASS), `ci/gate.sh paths` PASS, `ci/gate.sh content` PASS. Shell suites: demo 50, package 23, repo 99, platform-facts 7, build 19, forward and reversed.
- Mutations: the `mutation:` lines in `## Verification` (AC1 to AC6, plus three from review patches). AC7 rests on the content gate.

**What the code contradicted.** The spec's AC2 mutation (`FAST` = 25 turns `pace.spec.js` red) does not hold on the replay alone; `pace.spec.js` also asserts the peak is at most 9 (D1's worst second). The spec's "a read is never limited" check in section 10 was replaced as planned. The spec's list of shared surfaces missed `tests/ci/build.test.sh` and `Test.Clock`.

**Residual risks.** The review patches to `Config.Whole` and `phases.spec.js` came after the single `(loop)` runs; the (once) lines ran after them. The new section 10 player-during-flood check is a timing check (it applied in 0.161 s here). The numbers are from an arm64 host. Nothing was deployed, pushed or sent to the demo host.
