---
title: "Story 8.2b: The demo's timings are measured and its gates hold"
type: 'feature'
created: '2026-12-13'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/docs/handoff/platform-facts.md'
  - '{project-root}/docs/handoff/demo-deploy.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-8-context.md'
warnings: [oversized, multiple-goals]
deferred: []
---

<intent-contract>

## Intent

**Problem:** AD-17's numbers are unmeasured where the demo runs. The amd64 install step reads over 180 s (DW-206). A hosted click once read 1.018 s, past the 1 s limit (DW-212). No gate plays a live day that raises all three problems (DW-213). A 6 s first advance is unexplained (DW-222). Four gates can pass when they should not: the content gate copies a report whose later effect was applied in no game and keeps the seat when killed (DW-225); no smoke pins the season a `local` install ships (DW-227); no test pins `Cubes.CheckEventRows`' premise (DW-228); and one `Advance` assertion counts rows, not starts (DW-252). The page and the proxy also have six open public-demo edges: DW-173 and Epic 4 retro item 38.

**Approach:**
- **Part A (timings and gates).**
  - Add one script, `ci/host-timings.sh`, that the Contest Planner runs on the demo host. It measures on a throwaway stack (owner conditions U-154), prints the timings and no secret, and removes what it started.
  - Measure on CI what AD-17 means: the base image is pulled in its own step, before the install step.
  - Write down the measured explanation of the slow hosted click.
  - Make the four gates fail when they should.
- **Part B (page and public-demo edges).**
  - A visible pause for the snow and the twinkle.
  - A handover that does not wait on the turn lock.
  - A title cue for a tab seated while hidden.
  - Per-address limits on `/seat` in the proxy sample.
  - Range-checked config values.
  - A same-origin favicon, so the CSP is `default-src 'self'` only.

## Boundaries & Constraints

**Always:**
- AD-17's numbers stay as they are (U-136, U-138, U-139): advance 2 s/4 s, click 0.5 s/1 s, reset 1 s/2 s, install 180 s. No click and no advance is ever excluded, and the queue wait is never subtracted from an advance.
- The host measurement is the story's last step, and nothing waits on it (U-154 (2)). The story is done when `ci/host-timings.sh` exists, has run here on a throwaway stack, and the handoff note says how to run it and what to send back.
- `ci/host-timings.sh` (U-154 (1), (4)):
  - It starts only its own compose project, `ocr-host-timings`, through `ci/stack.sh`. That project publishes nothing but a `127.0.0.1` port.
  - Its weather stub runs in that project's network namespace and publishes no port.
  - It never reads, stops or changes any other project, container, image or volume, the live demo included.
  - It removes its stack and stub on every exit (EXIT, INT, TERM).
  - It leaves the clone's files as it found them.
  - It never reads, prints, logs or stores a password or credential value.
- Every engine-log or call-log text that any script prints first passes `OcuRush.Product.Gateway.SecretIn`, as `ci/content-gate.sh` does (U-36).
- Gating play-throughs run in recorded weather (AD-19). The live three-kind day is a measurement in `ci/host-timings.sh`, not a gate.
- Stacks are named `ocr-8-2b-*` (planning used `ocr-8-2bp-*`), plus `ocr-host-timings` for the script's own test run. At most two `ocr-*` at once, each removed by its starter. The dev slot (`c50-rush-a`, MCP `ocurush-slot-a`, namespace `SC`) is for loading and compiling only.
- New visitor-facing words are exactly W1 to W3 (Design Notes). Plain US English. The holiday theme stays.

**Never:**
- Never change the pool, poll period, limit or queue of any product item, the `Run Issue Analysis` pool above all (tracker issue 59). Never change OcuRush's own pools either.
- Never raise or reword an AD-17 number. Never amend the spine: the lead does that.
- Never add a second Playwright browser without the owner's answer (Clarification Needed).
- Never touch the live demo or its data. Never deploy, publish or push. Never run a hosted CI run.
- Never take U-157 (the image leftover) or 8.3's README work.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|---|---|---|---|
| Host run | `bash ci/host-timings.sh` on a host with docker (compose plugin), curl and jq, from a clone | Prints these lines:<br>- `host:` lines: architecture, CPUs, CPU model, memory, free disk, load average<br>- `pull_seconds=`<br>- `install_seconds=`: `ci/stack.sh up` of a `demo`-profile stack, after the pull<br>- per gate run: advance, click and reset maxima, with their slowest probes<br>- per live trial: advance seconds, scenes, kinds, `call`, `queue`, reraised, the reading's mode and fallback code<br>- one `summary:` block with each number against its AD-17 target and limit<br>Exit 0 | A step that cannot measure prints `host-timings: <step> could not be measured: <reason>`, removes everything and exits 1 |
| Over a limit | Any advance over 4 s (gate or trial) | Prints that advance's probe and the engine-log rows written during it (id window), passed through `SecretIn`. The summary says `over-limit` | Rows that hold a secret are withheld with one line saying so |
| Cancelled | INT or TERM while a gate or trial runs | Stack and stub removed, `content/rush-week/playthrough.json` restored, exit 130 or 143 | |
| Stack cap | Two `ocr-*` projects already exist | Refuses before building, with the names, and exits 1. Removes nothing | |
| Not three kinds | A live trial's day 1 raises fewer than three kinds | Prints the kinds. The summary counts three-kind trials (`three_kind_trials=n of m`) | |
| Unapplied later effect (DW-225) | Content gate on a passing report whose `later[]` holds `applied: 0` | Prints `4. the later effect of the option <id> was applied in no game; nothing was copied` and exits 1. The seat is released once | |
| Gate killed (DW-225) | TERM (or INT under job control) during the play-through | Exactly one `DELETE /ocurush/api/seat` with the token. Nothing copied. No child left running | |
| Pause (DW-173) | Motion on, press the W1 button | Snow canvas cleared and no frames requested, bulbs not animated. The button reads W1b, and pressing it again resumes | Under `prefers-reduced-motion: reduce` the button is hidden |
| Handover, turn busy | A reset holds the turn lock, and a waiter's poll finds a handover due | Answers at once (under 1 s) with today's answer (queue view, 423 or 200 `none`). The next poll hands over | |
| Seated while hidden | A queued tab is hidden, and its read answers `seated` | `document.title` becomes W2. It goes back to `OcuRush` when the tab is visible | |
| `/seat` flood | More than 5 quick `POST`/`DELETE /ocurush/api/seat` from one address through the proxy | Excess requests answer 429, in any letter case of the path. Another address still gets 200. `GET /state` and the heartbeat are not limited | |
| Bad config | A stored numeric config value that is out of range, not a whole number, or empty | Its accessor returns the class default. In-range values are returned as stored | |
| Favicon | `GET /ocurush/favicon.svg` | 200 `image/svg+xml`. Every page answer carries `Content-Security-Policy: default-src 'self'` | |

</intent-contract>

## Code Map

**Part A**
- `ci/stack.sh` -- `up <key> <purpose>` → `ocr-<key>-<purpose>`, `127.0.0.1` port, `OCR_STACK_PROFILE` (default `test`; `demo` adds `docker-compose.demo.yml`, :44-45), two-stack cap (:30,177-182), `down` removes containers, volumes and the image. It sets `OCURUSH_WEB_PORT=` and `OCURUSH_PROFILE` in the environment, so a host `.env` does not override them.
- `ci/content-gate.sh`:
  - usage `<stack> <season>`, timeout `OCR_CONTENT_GATE_TIMEOUT` (420 s)
  - `join_seat` :152-170, with the token in `$HDRFILE` and the address in `$BASEFILE`
  - the hash checks :231-245, the result :246-249, the copy into the tree :252
  - `release_seat` :263-273, reached only on the normal ends :280-293
  - `main` runs under `run_bounded` (`ci/bounded.sh:25,41`). The only trap is `RETURN` (:192)
  - the engine-log, call-log and event-log captures with `SecretIn`: :130-138
- `ci/gate.sh:112-118` -- the later-effect check (`jq '(.later // [])[]? | select(.applied == 0) | .option'`). Both scripts source `ci/playthrough-report.sh` (gate.sh:35, content-gate.sh:54), and the test trees copy it (content-gate.test.sh:251,492; gate.test.sh:31).
- `tests/ci/content-gate.test.sh`:
  - the docker shim :503-541 (`SHIM_REPORT`, `SHIM_HANG`, `SHIM_COPYSRC`, `SHIM_STDIN`)
  - the stub web server's `requests.log` :583-636
  - `gate()` :643-650; the passing case :766-786 is the model
- `src/OcuRush/Engine/PlayThrough.cls`:
  - `PlayDay` :494-513: mark, timed `Turn.Advance` as `call`, `DayFault` (:618, `ThreeKindFault` :658 faults a three-kind day), `Ready`
  - `Ready` :524-545, `QueueSeconds` :572-596 (public; first POST per uid), the click probe :733-774
  - `Run` forces recorded weather (:121,142)
- `src/OcuRush/Engine/Config.cls` -- `SetWeather(mode,url,point)` :231. `src/OcuRush/Engine/Weather.cls`:
  - `Prefetch` :381, `Fetch` :577 (http or https, `Accept: application/geo+json`, 3 s)
  - `Parse` :535: `properties.periods[]` with `startTime` (with an offset) and `relativeHumidity.value` 0-100, at least 24 periods, keeps 168
  - A recorded sample with that shape: `content/weather/nws-2026-12-08.json`
- `ci/demo-test.sh` -- the pinned nginx sidecar `nginx:1.28.0-alpine@sha256:30f1c0d7...` with `--network container:<iris>` (the model for the stub). The proxy probes are §10 :356-391 (lots flood :375-386, the second address with `--interface 127.0.0.2` :379, the CSP check :389).
- `.github/workflows/amd64-install.yml:30-41` -- df, CPUs, `docker compose up -d --build --wait` (the README block), health, `ci/content-gate.sh . rush-week`. `tests/ci/workflow.test.sh:133-148` (`steps_match`) pins the step list. The base image pin is the Dockerfile's `FROM` (read as in `ci/install-test.sh:105`).
- `src/OcuRush/Product/Cubes.cls`:
  - `CUBETASK`, `SYNCHTASK` and `ISSUESYNCHTASK` :7-13
  - `BuildProductCubes` :23, `SynchProductCubes` :40, `SynchIssueCube` :54
  - `SynchAllCubes` and `RebuildAllCubes` :65-100 take `LastCubeEventId()` :138, then `CheckEventRows` :109, which skips rows with `FinishTime=""` at :118
  - The table is `%DeepSee_CubeManager.CubeEvent` (`ID`, `CubeKey`, `CubeEvent` build or synch, `StartTime`, `FinishTime`, `UserName`, `EventStatus`)
- `src/OcuRush/Test/CubeBuild.cls` -- existing double-based tests (for example :174). `Test/CubeTaskDouble.cls` `Arm("unfinished", ...)`.
- `src/OcuRush/Test/Advance.cls`:
  - `CallsTo(prefix, uid)` :117-127
  - the DW-252 assertion :174
  - the scene uids `tUid` and `tDamp.uid` are in scope
  - The call log is written in the same process (`Gateway.Rest`, `Store/CallLog.Record`). `Production/ChoiceOperation.cls:142` (`Reanalyze`) posts from another process (inference: a possible stray row).
- `tests/e2e/dashboard.spec.js` -- runs on a `local` stack in `ci/gate.sh` browser (:135). `playToSeasonEnd` :78-110 plays Rush Week to `seasonEnd` (test :154). The shape checker is `tests/contract/shape.js`, and the shape file is `tests/contract/state-shape.json`.
- `docs/handoff/demo-deploy.md` (the Planner's note), `docs/handoff/platform-facts.md` (`tests/ci/platform-facts.test.sh` pins the tracker section at six facts).

**Part B**
- `web/js/motion.js`:
  - `reduced` :10,24,27
  - `start` :141-153, `stop` :155-161, `apply` :164-172, the change listener :174-177
  - `frame` returns early while reduced (:136)
- `web/theme/motion.css` -- every rule sits under `:root[data-motion="on"]`. The twinkle is :26-40 and :53-61.
- `tests/ci/web.test.sh`:
  - `data-motion`, `dataset.motion` and `requestAnimationFrame` only in `js/motion.js` (:21-23, :141-152)
  - motion.css selectors start with `:root[data-motion="on"]` (:91)
  - no `localStorage` or cookie (:165, :270)
  - no digit in `WORDS` (:188-189)
  - no inline handler or style (:192-193), no `.style` writes (:164)
  - literal colors are scanned in every non-token file (:124-134)
  - `art_is_listed` :523-545
- `web/index.html` -- the header buttons :18-22 (`#new-game` :20), the favicon `data:,` :7, `<title>OcuRush</title>` :6.
- `web/js/view.js` -- `WORDS` :6-86 (voice: second person, plain, no digits), `TEASER` outside `WORDS` :107-108.
- `web/js/main.js`:
  - `takeSeat` :61-65, `schedule` returns for a hidden seated tab :110, the 5 s queued read :128
  - the click handler ignores unknown keys (:336-361), `visibilitychange` :364-368
- `tests/e2e/`:
  - `motion.spec.js` (:77, :144)
  - `frame.spec.js`: `TEXT_KINDS` :235-287, coverage both ways :307-308, focus lists :421, :473, noscript :72-84
  - `phases.spec.js`: `WORDS` equals `R1` :30-33, the icon line :40, the CSP :191
  - `support.js`: `R1` :244, `openClock`/`emulateVisibility`/`setVisibility` :209-223
  - `seat-fixtures.spec.js`: the hidden queued read :97-110
- `src/OcuRush/Engine/Turn.cls` -- `Gated` :266-312, `HandOver` :331-344 (its doc :327-330, the class doc :7-11). `WorldLock.Take` :21-29 waits `..#SECONDS`, and `TurnLock` has `SECONDS` 5 (:10). Pinned by `Test/SeatHandover.cls:185-206` (asserts `tMs >= 4500` at :195).
- `src/OcuRush/Engine/Config.cls`:
  - the parameters :22-45, `Get`/`Put` :54-63
  - the numeric accessors :72-117 (`+..Get(key, default)`)
  - writers: the installer (`StoreSeat` :127-138), and tests and CI through `Put` (values 3, 4, 40, 50, 60, 300, 1000)
- `src/OcuRush/Api/Page.cls` -- `CSP` :14 (`default-src 'self'; img-src 'self' data:`). `FilePath` :34-44 serves any file under `web/`. The type comes from `%CSP.StreamServer.FileClassify` (:59; only `json` is special-cased at :56).
- CSP pins: `Test/Routes.cls:618-622`, `phases.spec.js:191`, `ci/demo-test.sh:389`.
- `deploy/nginx-ocurush.conf`:
  - lots zone :27, real-IP comments :36-39
  - lots location `~*` :45-53, general `/ocurush/` :55-61
  - `src/OcuRush/Api/Game.cls:65-66`: `/seat` answers POST and DELETE only
  - `tests/ci/demo.test.sh` checks: `forwards_only_ocurush` :44-64, `has_limit_req` :66, `has_timeout` :81-86, broken copies :142-149, `note_agrees` :127
- `ASSETS.md` -- "Art drawn in this repository" table: a row per drawn file.

## Tasks & Acceptance

**Execution (Part A: timings and gates):**
- `src/OcuRush/Engine/PlayThrough.cls`:
  - Add `TimeAdvance(Output result As %DynamicObject) As %Status`, which:
    1. starts a new game (`Turn.NewGame`);
    2. waits at most 10 s for the day-1 forecast fetch to finish (its `WeatherCall` outcome);
    3. times one advance of day 1 exactly as `PlayDay` does (the same clock, `Ready` and `QueueSeconds`), without `DayFault`;
    4. returns `{seconds, call, queue, scenes, kinds:[...], reraised, run, day, mode, fallback, log:[...]}`.
  - `log` holds the engine-log rows written between the advance's two marks (`ID, Kind, Code, Source, Run, Day, Subject, Text`). When `Gateway.SecretIn` finds the password in them, `log` is `"withheld"`.
  - Factor the timing part of `PlayDay` into one private method that both call, rather than copying it.
- `ci/host-timings.sh` (new). Steps in order:
  1. Preflight: bash, docker, docker compose, curl, jq, and `sha256sum` or `shasum`, plus the stack cap. Print the `host:` facts (Linux `/proc/cpuinfo` and `/proc/meminfo`; macOS `sysctl`; `df -h .`; the load average).
  2. Print `pull_seconds=`: `docker pull` of the Dockerfile's `FROM` pin.
  3. Print `install_seconds=`: `OCR_STACK_PROFILE=demo bash ci/stack.sh up host timings`, timed.
  4. Save `content/rush-week/playthrough.json` to a `mktemp` folder. Then run `OCR_HOST_RUNS` (default 3) gate runs of `ci/content-gate.sh ocr-host-timings rush-week`, each with an engine-log mark, and print each run's timings from the report. When an advance is over 4 s, print that run's engine-log rows (guarded).
  5. Write a damp forecast to a `mktemp` file: at least 168 hourly periods from the current UTC hour, `relativeHumidity.value` 95, in `Parse`'s shape.
  6. Serve the forecast from the pinned nginx image, in the iris container's network namespace, on `127.0.0.1:18080`. Call `Config.SetWeather("live", <stub url>, <the stored point>)`.
  7. Run `OCR_HOST_LIVE` (default 5) trials of `PlayThrough.TimeAdvance` through `iris session IRIS -U SC`, printing each result.
  8. Print the `summary:` block and `three_kind_trials=`.
  - An EXIT/INT/TERM trap removes the stub and the stack, and restores the report file.
  - Header comment: usage, what it starts, what it never touches, and what to send back.
  - [Lead, 2026-12-13, the Contest Planner's host facts] The demo host is x86_64 with 3.9 GB of memory plus 2 GB of swap, and the live demo instance holds about 1.5 GB. The Planner stops the live demo before the run and starts it again after (the owner's option (a)); the script never stops, starts or touches any container, project, port or volume it did not start. In its preflight, before anything starts, it refuses with one plain line and exit 1 when another IRIS container is running (any running container whose image is the Dockerfile's `FROM` image or a build of it, outside its own project). The tree on the host is a `git archive` export of the release commit, so the script needs no git and no `.git` folder. Its `host:` lines include the CPU count and model and the total and available memory. `docs/handoff/demo-deploy.md`'s section gives the expected run time, measured on this Mac with the defaults.
- `.github/workflows/amd64-install.yml` -- add a step, "Pull the base image", between the CPUs step and the install step. It runs `docker pull` on the Dockerfile's `FROM` pin, so the install step measures AD-17's "after the image is pulled". The README block and every other step stay as they are.
- `tests/ci/workflow.test.sh` -- `steps_match` gains the pull step in that place. Add a check that the step pulls exactly the Dockerfile's pin.
- `ci/playthrough-report.sh` -- new `unapplied_later <report-json>` that prints the option ids. `ci/gate.sh:112-118` uses it, keeping its words.
- `ci/content-gate.sh`:
  - Between the result check and the copy, refuse a report for which `unapplied_later` prints anything, with the matrix line, and exit 1.
  - Add an INT/TERM/EXIT trap. It kills `main`'s process tree, sends `release_seat` once (a flag keeps it to one with the normal path), removes the temp files, and exits 130 or 143 on a signal.
  - Update the header.
- `tests/ci/content-gate.test.sh` -- two cases:
  - a report with `later=[{option:"o-b",applied:0}]`: rc 1, the line, no copy, one DELETE;
  - TERM during `SHIM_HANG`: one DELETE, no copy, ends within 10 s, no leftover `sleep` (`set -m`, or TERM only, as noted there).
- `tests/ci/host-timings.test.sh` (new, static). Each check also runs against a broken copy:
  - every compose project the script names is `ocr-host-timings`, through `ci/stack.sh`;
  - no `-p`/`--publish` port mapping, and the stub uses `--network container:`;
  - a trap on EXIT, INT and TERM calls `ci/stack.sh down`;
  - no read of `Credentials`, `Security.Users`, `StoredPassword` or a `Password` property;
  - the gate's report is saved and restored;
  - the nginx image is the digest pin `ci/demo-test.sh` uses.
- `tests/e2e/dashboard.spec.js` -- in the `local` play-through, assert `game.season` `rush-week` and 5 days, that `seasonEnd` is reached, and that every `GET /state` reply seen during the play passes `tests/contract/shape.js` against `state-shape.json`.
- `src/OcuRush/Test/CubeBuild.cls` -- new `TestTheRealSyncTasksFinishEveryEventRowTheyWrite`:
  - For each of `SynchProductCubes`, `SynchIssueCube` and `BuildProductCubes`, take `MAX(ID)` of `%DeepSee_CubeManager.CubeEvent` before and after the call.
  - Assert at least one row, and a `FinishTime` on every row in the window whose `UserName` is `$Username` and whose `CubeEvent` is the call's. Rows that fail are named by ID, CubeKey and StartTime.
  - Through a helper `UnfinishedRows(before, after, event)`, also assert that the helper reports 1 for `CubeTaskDouble.Arm("unfinished", "synch")`.
  - Record the product minute task's `UserName` on the stack (one line in Verification). If it equals the test's, filter by the call's cube keys instead.
- `src/OcuRush/Test/Advance.cls` -- replace the count at :174 with two checks:
  - the distinct `EventUid`s of `runissueanalysis` POSTs since the mark equal the set {`tUid`, `tDamp.uid`};
  - no such POST of another run exists.
  - On a mismatch, the message lists the rows (ID, Method, Path, Status, Run, Day, EventUid, At).
- `src/OcuRush/Test/PlayThroughRun.cls` -- new `TestTimeAdvanceTimesOneDayWithoutTheDayChecks` (recorded fixture): the keys, `scenes` 2, `seconds` ≥ `call`, `log` an array, and the game at day 1.
- `docs/handoff/demo-deploy.md` -- new section "## Measuring the host's timings":
  - Run from a fresh clone of the release commit, in a folder other than the live demo's, at a quiet time.
  - The time and the free disk it needs, measured here.
  - The one command.
  - What it starts and never touches.
  - What to send back: the `host:`, `pull_seconds=`, `install_seconds=` and `summary:` lines, and any `over-limit` block.
  - A number past a limit is a defect, for the Planner (U-139).
- `docs/handoff/platform-facts.md` -- new section "## Timings on slower CPUs (measured, Story 8.2b)", outside the tracker section. It holds M1 to M3 and this story's own measurements.
- `content/rush-week/playthrough.json`, `content/fixture-3day/playthrough.json` -- regenerate on fresh stacks (the engine hash changes): `rush-week` on `local` with 2 CPUs, `fixture-3day` on `test`.

**Execution (Part B: page and public-demo edges):** [MOVED to Story 8.2c by the lead's split, 2026-12-13, veto U-159: not built in this story; kept here as the 8.2c plan's starting point]
- `web/index.html`, `web/js/motion.js`, `web/js/view.js`, `web/theme/motion.css`:
  - A header button `#motion` (`data-key="motion"`, `hidden` in the HTML).
  - `motion.js` shows it only while `prefers-reduced-motion` is not `reduce`, keeps `paused` for the page load (no storage), and turns motion on only when not reduced and not paused (`stop()` clears the canvas).
  - The button reads W1 while motion runs and W1b while paused.
  - The words are in `WORDS` (`motionPause`, `motionPlay`). How motion.js gets them is the implementer's choice, with no import cycle.
- `web/js/main.js` -- when a read changes the status from `queued` to `seated` while `document.visibilityState` is `hidden`, set `document.title` to W2 (`WORDS.seatedTitle`). Set it back to `OcuRush` on `visibilitychange` to visible.
- `tests/e2e/support.js` (`R1`), `tests/e2e/motion.spec.js`, `tests/e2e/frame.spec.js`, `tests/e2e/seat-fixtures.spec.js`:
  - pause stops the canvas frames and the bulb animations, and a second press resumes;
  - under reduced motion the button is hidden;
  - `TEXT_KINDS` and the focus lists include the button;
  - a hidden queued tab that is seated gets W2, restored on show.
- `docs/art-direction.md` (Motion :57-62) -- one line: the page has a button that pauses the snow and the twinkle.
- `src/OcuRush/Engine/WorldLock.cls` -- `Take(seconds As %Numeric = "")` waits `seconds` when it is given, else `..#SECONDS`.
- `src/OcuRush/Engine/Turn.cls` -- `HandOver` calls `TurnLock.Take(0)`. Update the docs at :7-11 and :327-330.
- `src/OcuRush/Test/SeatHandover.cls:185-206` -- while the turn is held, a waiter's request returns in under 1000 ms with today's answer, and the next poll hands over.
- `src/OcuRush/Engine/Config.cls` -- one private helper, `Whole(key, default, low, high)`, used by the eight numeric accessors. A value that is not a whole number in `[low, high]` returns the default. Ranges are in Design Notes D6. `Put` is unchanged.
- `src/OcuRush/Test/SeatRule.cls` -- new `TestOutOfRangeConfigValuesFallBackToTheirDefaults`: each key at low-1, high+1, `"x"` and `""`, plus one in-range value. It restores the stored values.
- `deploy/nginx-ocurush.conf`:
  - a `map $request_method $ocurush_seat_key` (POST and DELETE to `$binary_remote_addr`, default empty);
  - `limit_req_zone $ocurush_seat_key zone=ocurush_seat:10m rate=1r/s`;
  - `location ~* ^/ocurush/api/seat$` with `limit_req zone=ocurush_seat burst=5 nodelay`, `limit_req_status 429`, the same proxy lines and `proxy_read_timeout 120s`;
  - comments in plain US English.
- `docs/handoff/demo-deploy.md` "The proxy" -- one bullet on the `/seat` limit.
- `tests/ci/demo.test.sh` -- a `has_seat_limit` check with its broken copy.
- `ci/demo-test.sh` §10:
  - 20 quick `DELETE /ocurush/api/seat` with no token, at least one 429, also with the path as `/ocurush/API/seat`;
  - `127.0.0.2` still gets 200;
  - the CSP check expects `default-src 'self'`.
- `web/favicon.svg` (new, original, no literal colors) -- `web/index.html:7` links `/ocurush/favicon.svg`. `src/OcuRush/Api/Page.cls:14` sets the CSP to `default-src 'self'`. `ASSETS.md` gets a row. `tests/ci/web.test.sh` needs a change only if its scans reject the file.
- `src/OcuRush/Test/Routes.cls:618-622` -- the CSP string, plus a new `TestTheFaviconIsServedAsSvg`. `tests/e2e/phases.spec.js:40,191` -- the icon line and the CSP.

**Acceptance Criteria:**
- AC1 (U-154; DW-206, DW-212, DW-213, DW-222).
  - Given a clone of the final tree, when `OCR_HOST_RUNS=1 OCR_HOST_LIVE=2 bash ci/host-timings.sh` runs here, then it prints every line of the matrix's "Host run" row, exits 0, prints no secret, and leaves no `ocr-host-timings` project and no stub container.
  - `git status --short` is unchanged.
  - Given a TERM during its gate run, then the same removals hold and it exits 143.
  - `tests/ci/host-timings.test.sh` passes.
- AC2 (DW-213). Given a stack whose weather is live and points at the damp stub, when `TimeAdvance` runs, then day 1 raises the supplier, expiry and humidity kinds, `mode` is `live` with no fallback code, and `seconds` is measured as the gate measures an advance (observed in AC1's run). `Test.PlayThroughRun` pins the method's shape in recorded weather.
- AC3 (DW-206). Given the workflow, when `tests/ci/workflow.test.sh` runs, then the steps are checkout, df, CPUs, the pull of the Dockerfile's pin, the README block, health, the content gate and diagnostics, in that order, and the README block is unchanged.
- AC4 (DW-212). Given `docs/handoff/platform-facts.md`, when it is read, then its new section states M1 to M3 with their methods: the click's time is CPU time on every probe step, and the hosted 1.018 s click lines up with this Mac's 0.35 to 0.5 CPU quota. The 1 s limit and every click stay as they are. `tests/ci/platform-facts.test.sh` passes.
- AC5 (DW-225). Given a passing report with an unapplied later effect, or a TERM mid-run, when `ci/content-gate.sh` runs, then each matrix row holds (`tests/ci/content-gate.test.sh`), and `ci/gate.sh content`'s words are unchanged (`tests/ci/gate.test.sh`).
- AC6 (DW-227). Given a `local`-profile stack, when `ci/gate.sh browser`'s dashboard run plays the season, then it asserts `rush-week`, 5 days, `seasonEnd`, and a valid shape for every state reply.
- AC7 (DW-228). Given a `test` stack, when `Test.CubeBuild` runs, then every event row written by the real sync and build calls has a finish time, and the helper reports the double's unfinished row.
- AC8 (DW-252). Given a fresh stack, when `Test.Advance` runs, then the day-1 test checks the set of uids started, not a row count, and names the rows on a mismatch.
- AC9 [MOVED to Story 8.2c by the lead's split, 2026-12-13, veto U-159: not built in this story; kept here as the 8.2c plan's starting point] (DW-173). Given the page with motion on, when the W1 button is pressed, then the matrix's "Pause" row holds in Chromium (`motion.spec.js`). With reduced motion the button is hidden, and `frame.spec.js` covers its text and focus.
- AC10 [MOVED to Story 8.2c by the lead's split, 2026-12-13, veto U-159: not built in this story; kept here as the 8.2c plan's starting point] (retro 38: the turn lock). Given a held turn, when a waiter's request finds a handover due, then it answers in under 1 s, and the next poll hands over (`Test.SeatHandover`).
- AC11 [MOVED to Story 8.2c by the lead's split, 2026-12-13, veto U-159: not built in this story; kept here as the 8.2c plan's starting point] (retro 38: the hidden cue). Given a hidden queued tab, when it is seated, then the title is W2 until the tab is shown (`seat-fixtures.spec.js`).
- AC12 [MOVED to Story 8.2c by the lead's split, 2026-12-13, veto U-159: not built in this story; kept here as the 8.2c plan's starting point] (retro 38: `/seat` limits). Given the proxy sample in front of a demo stack, when `/seat` is flooded, then the matrix's "`/seat` flood" row holds (`ci/demo-test.sh`), and `tests/ci/demo.test.sh` pins the limit.
- AC13 [MOVED to Story 8.2c by the lead's split, 2026-12-13, veto U-159: not built in this story; kept here as the 8.2c plan's starting point] (retro 38: config ranges). Given each numeric config key out of range, when its accessor is read, then it returns its default (`Test.SeatRule`). Every existing `Put` in `ci/`, `tests/` and `src/OcuRush/Test/` stays in range.
- AC14 [MOVED to Story 8.2c by the lead's split, 2026-12-13, veto U-159: not built in this story; kept here as the 8.2c plan's starting point] (retro 38: the favicon). Given any profile, when the page loads, then the icon is `/ocurush/favicon.svg`, the CSP is `default-src 'self'`, and a day plays with no CSP violation (`phases.spec.js`, `Test.Routes`, `ci/demo-test.sh`).
- AC15. Given the final tree, when the content gates run on fresh stacks, then both regenerated reports pass first time within AD-17's limits, and `ci/gate.sh content` passes.

## Spec Change Log

- 2026-12-13, lead (spec validation): split as the plan proposed (veto U-159); Part B and AC9 to AC14 move to Story 8.2c, planned after Story 8.3; retro item 38 part 6 parked for the owner (licence). Added the Contest Planner's host facts to `ci/host-timings.sh`'s task: the live demo is stopped by the Planner for the run, the script refuses while another IRIS container runs, needs no git, and records CPU and memory. KEEP: AC1 to AC8, AC15, U-154's conditions.

## Review Triage Log

## Design Notes

**Governing decisions:**
- AD-17: the timing numbers stay, and so does the gate's definition of an advance and a click.
- AD-12: throwaway stacks; one amd64 workflow that runs the README's command from a clean clone and gates no story.
- AD-18: the demo profile is what the host script builds, and the proxy sample is part of the demo.
- AD-19: gating plays in recorded weather; the live trial is not a gate.
- AD-13: no secret in output; ports on 127.0.0.1.
- AD-10: the seat, the handover and activity; the per-address limit does not change activity.
- AD-11: motion goes through one module; art is original and listed.
- AD-7: the content gate and its report.
- AD-15: the pull step does not change the installer.
- AD-9: no API key changes.

No AC contradicts an AD's Rule. For the lead (Rule 20, not amended here): the Stack row for nginx says "test and the demo proxy sample only", and the host script's stub is also test-only.

**Ledger inbox:**
- DW-173: AC9.
- DW-206: AC3 and AC1's `pull_seconds=` and `install_seconds=`. The basis is M2: AD-17's 180 s starts after the pull. The CI step held the pull, which took 55 to 75 s, and without it every measured run took 99 to 155 s. The limit is unchanged. The basis and the host number go to the Planner through the handoff note.
- DW-212: AC4 (the explanation, M1 and M3) and AC1 (the click on the host). It stays a defect: a hosted click over 1 s is a red. Nothing is excluded or raised.
- DW-213: AC1 and AC2. Correction from the logs: the 4.118 s of run 48683197354 was a recorded-weather content gate of an early Rush Week draft that had three-scene days, not a live day. 6.2c's live three-kind day read 2.79 s on 2 CPUs.
- DW-222: AC1. Every advance over 4 s prints its probe and its engine-log rows. No advance over 4 s appeared in the 4 plan runs (M1; the first advances read 2.0 to 3.7 s).
- DW-225: AC5.
- DW-227: AC6. The local play to `seasonEnd` already existed (7.1); the season and shape pins are new.
- DW-228: AC7.
- DW-252: AC8.
- epic-4-retro-item-38: AC10 (turn lock), AC11 (hidden cue), AC12 (`/seat` limits), AC13 (config ranges) and AC14 (favicon). The second browser is escalated: see Clarification Needed.
- The epic context's "scene pool on the busiest day": declined as a separate measure. 6.2b measured that a short pool shows as a click past 1 s (6 jobs: 1.286 s), so the host gate's click maximum answers it.
- DW-106's long-running issue count: not read. U-154 (4) forbids reading the live demo, and 8.2 resolved DW-106.

**Integration ACs:**
- AC1: consumer, the Contest Planner on the demo host. `ci/host-timings.sh` reads `PlayThrough.TimeAdvance`, `ci/content-gate.sh` and `ci/stack.sh`, and its effect is the printed summary.
- AC5: consumer, the amd64 workflow and `ci/gate.sh`. A bad report is refused, never copied.
- AC12: consumers, the nginx sample and visitors. A flood gets 429.

**Consumes:**
- 8.2's demo profile, health `ready`, nginx sample, demo suite and handoff note.
- 7.1's local dashboard play.
- 6.2c's probes (`call`, `queue`, click parts).

**Consumed-by:**
- The Planner: the host run and its numbers.
- 8.3: nothing new for the README, which says nothing about the pause button. "What is real here" is unchanged.

**Extend, don't copy:**
- `TimeAdvance` shares `PlayDay`'s timing through one factored private method.
- `unapplied_later` is shared by `gate.sh` and `content-gate.sh`.
- The host script calls `stack.sh` and `content-gate.sh`. Its nginx `docker run` line copies `demo-test.sh`'s pin and form, because the Planner runs the script alone: the two pins are checked equal by `host-timings.test.sh`.
- The `/seat` limit mirrors the lots limit.
- `Whole` serves all eight accessors.
- `Take(seconds)` extends the one lock method.

### Measured (plan stage, 2026-12-13)

- **M1, the click against the CPU the instance gets.**
  - Setup:
    - One stack, `ocr-8-2bp-cpu`: profile `local`, HEAD 79bfaac, this Mac (arm64, Docker 16 CPUs), removed afterward.
    - `ci/content-gate.sh` on Rush Week, once per quota, with `docker update --cpus` between runs.
    - `content/rush-week/playthrough.json` was restored with `git checkout` after each run.
  - Results, in seconds:

    | CPU quota | click max | sent | facts | read (close / state) | advance max (call / queue) | reset max | result |
    |---|---|---|---|---|---|---|---|
    | 2 | 0.302 | .037-.043 | .039-.107 | .112-.146 (.081-.112 / .031-.034) | 2.212 | 0.538 | pass |
    | 1 | 0.332 | .038-.043 | .085-.126 | .117-.163 (.083-.126 / .034-.037) | 2.513 (.33-.36 / 1.94-1.97) | 0.709 | pass |
    | 0.5 | 0.655 | .106-.151 | .102-.280 | .265-.364 (.173-.278 / .085-.095) | 2.904 | 1.705 | pass |
    | 0.35 | 1.099 | .109-.194 | .397-.584 | .378-.384 (.274-.282 / .100-.109) | 3.697 (.91-.97 / 1.96-2.00) | 3.389 | fail: click, reset |

  - Hosted run 49086815188, attempt 1 (an EPYC 7763 runner): 1.018 s. Its parts were sent .196, facts .353 and read .434 (close .316, state .116). The advance read 3.132 s and the reset 1.461 s.
  - Reading the table:
    - The click is CPU time on every step. Two CPUs against one changed little, so the click path runs one process at a time (inference).
    - The product's queue wait does not scale with CPU.
    - The hosted click lines up with a 0.35 to 0.5 quota on this Mac.
- **M2, the install step on the hosted runner.** Read from the step logs of 5 runs, nproc 2 on each:

  | Run | CPU model | Step | Pull | Build RUN | of which: install / Warm | Export | Up to healthy | Step without the pull |
  |---|---|---|---|---|---|---|---|---|
  | 49139064925 | 9V45 | 182.8 | 74.7 | 82.1 | 67.6 / 25.4 | 8.1 | 15.7 | 108.1 |
  | 49086815188 a2 | 9V45 | 170.5 | 71.1 | 79.4 | 65.2 / 23.8 | 7.6 | 10.7 | 99.4 |
  | 49086815188 a1 | 7763 | 209.7 | 54.7 | 135.0 | 122.9 / 31.1 | 11.5 | 6.8 | 155.0 |
  | 48928460913 | Xeon 6973P-C | 212.6 | 69.9 | 123.5 | 107.8 / 44.2 | 6.4 | 10.8 | 142.7 |
  | 48892684919 | 7763 | 192.1 | 56.3 | 116.4 | 104.4 / 28.7 | 10.7 | 6.3 | 135.8 |

  - The pull is about 1.6 GB downloaded in 12 to 23 s, then unpacked.
  - `ci/install-test.sh` already pulls before its clock (:5, :107).
- **M3, the hosted click by CPU model.** The slowest clicks:
  - 7763 (run 49086815188 a1): 1.018, 0.705 and 0.701 s.
  - 9V45 (run 49139064925): 0.534, 0.438 and 0.427 s.
  - The build's RUN step tracks the same split: about 80 s on 9V45, and 116 to 135 s on the 7763 and the Xeon.

### Decided in-stage

- **D1. One script for the host, built on the gate's own tools.** It uses `ci/stack.sh` (loopback port, the stack cap, removal) and `ci/content-gate.sh` (the gate's numbers, and the seat taken and released over HTTP), plus `PlayThrough.TimeAdvance` for the live day. It builds the `demo` profile, as the demo runs. Its stack is `ocr-host-timings`: `stack.sh` names have the form `ocr-<key>-<purpose>`, and the live demo's project is named after its folder.
- **D2. The live three-kind day uses a stub forecast.** A real damp week cannot be scheduled. The stub serves an NWS-shaped forecast with every hour at 95%, so day 1 is damp, and the advance follows the live path (fetch, parse, kept series). It runs `TimeAdvance`, not `PlayThrough.Game`, because `DayFault` faults a three-kind day before the advance is timed.
- **D3. The pull gets its own CI step.** AD-17 counts from a pulled image, so the CI step should measure that. The README command and the clean clone are unchanged.
- **D4. DW-212 is explained, not "fixed".** M1 shows no single wait to remove. The hosted limit stays a hard red, and the demo host's number comes from AC1.
- **D5. `/seat` gets 1 r/s with a burst of 5 per address, for POST and DELETE only.** The page sends one join and one leave. The heartbeat is a `GET /state`.
- **D6. Config ranges, as whole numbers.** The defaults are unchanged.

  | Key | Low | High |
  |---|---|---|
  | `queueCap` | 1 | 100 |
  | `seatIdleWaitingSeconds` | 1 | 3600 |
  | `seatIdleSeconds` | 1 | 86400 |
  | `queueIdleSeconds` | 1 | 3600 |
  | `seatActionIdleSeconds` | 1 | 3600 |
  | `seatNoticeSeconds` | 1 | 600 |
  | `logKeptDays` | 1 | 30 |
  | `publicCallCap` | 1 | 100000 |

  An out-of-range value falls back silently. A log row per read would flood the log.
- **D7. The pause lasts for the page load,** because `web.test.sh` forbids storage. Pausing also stops the hover lift and the fades, which goes beyond WCAG 2.2.2.
- **D8. The handover tries the turn once with no wait** and keeps today's answers. Only a seated request's own `Serve` still waits.

### Decided in-stage (veto window)

- **W1** (pause button, while motion runs): "Pause the snow and lights". **W1b** (while paused): "Play the snow and lights".
- **W2** (tab title, seated while hidden): "Your turn: OcuRush".
- **W3:** the handoff note's new section, the proxy sample's comments and `ci/host-timings.sh`'s printed lines. They are plain US English, name no other project, and claim only what was measured.
- **S1. Security posture:**
  - the per-address `/seat` limit (D5);
  - the CSP narrowed to `default-src 'self'`;
  - the host script's isolation (U-154 (4)): its own project, a loopback port, the stub in that project's namespace.
- **S2. CI measurement:** the install step no longer includes the pull (D3). The pull is still timed in its own step.
- **S3. Asset:** `web/favicon.svg`, original, MIT, listed in `ASSETS.md`.

### Size

**Lead decision (2026-12-13, veto U-159):** split as proposed. This story is Part A only: AC1 to AC8 and AC15. Part B (AC9 to AC14) and retro item 38 part 6 (parked for the owner: the second browser's licence) are Story 8.2c, planned after Story 8.3.


This plan holds two parts, and together they are more than one reviewed implement pass before the December 15 merge. The proposed split (the lead decides):
- **8.2b, Part A:** `ci/host-timings.sh` and `TimeAdvance`, the pull step, the DW-212 facts, DW-225, DW-227, DW-228 and DW-252 (AC1 to AC8, AC15). This is the U-154 deliverable.
- **8.2c, Part B:** DW-173 and retro item 38 parts 1 to 5 (AC9 to AC14, AC15), plus part 6 once the owner answers.

Both parts change the engine hash, so each one regenerates both reports.

## Clarification Needed

**Lead (2026-12-13): parked for the owner as U-160; it belongs to Story 8.2c, not to this story. The implement stage does nothing with it.**

- **Retro item 38, part 6: a second browser in the Playwright run (owner-only: licence).**
  - Playwright's other engines are Firefox (MPL-2.0) and WebKit (LGPL-2.1 and BSD). Neither licence is in `licences_allowed`. Even as a test-only download, that is the owner's call.
  - Options:
    1. Allow Firefox, test-only and never shipped, recorded in the Stack table. A `firefox` project would then run `phases`, `art`, `frame` and `motion` (about doubling those specs' time; inference).
    2. Keep Chromium only. Every current engine supports the JSON import attribute `art.js` uses (inference).
  - Nothing else in this plan depends on the answer, and no task takes it.

## Verification

**Shared surfaces:**
- The CSP string: `Routes`, `phases.spec.js`, `demo-test.sh`.
- `WORDS` and `R1`: `phases.spec.js`, `frame.spec.js` `TEXT_KINDS`.
- The header buttons: `frame.spec.js` focus lists.
- The workflow's steps: `workflow.test.sh`.
- The later-effect check in `playthrough-report.sh`: `gate.test.sh`, `content-gate.test.sh` (copies).
- The nginx sample: `demo.test.sh`, `demo-test.sh`.
- The Config accessors: `SeatRule`, `heartbeat.spec.js`, `demo-test.sh`, `NextLot`.
- The `SeatHandover` timing test.
- `ASSETS.md`: `web.test.sh`.
- The unit total: 803 before, 807 planned (SeatRule, CubeBuild, PlayThroughRun and Routes add one each). The implement stage states the declared total.
- The engine hash: both `playthrough.json` reports.

Every test added or changed passes on a fresh environment, in either order.

Every command runs in the foreground with `timeout: 600000`, its output in a file under the session scratchpad. A run that could pass the harness's foreground limit is split, never detached. Stacks are `ocr-8-2b-*` and `ocr-host-timings`, at most two `ocr-*` at once, each removed by its starter. After every gate run, `git checkout -- content/<season>/playthrough.json` restores the report until the final regeneration.

**Commands:**
- (loop) `bash ci/stack.sh up 8-2b u1`, then one call per class: `OCR_UNIT_STACK=ocr-8-2b-u1 OCR_UNIT_CLASSES='<c>' bash ci/unit-test.sh`. Classes: `SeatHandover`, `SeatRule`, `CubeBuild`, `Advance`, `PlayThroughRun`, `Routes`, `WorldLock`, `Clock`, `Boundary`. Expected: all passed.
- (loop) `bash tests/ci/content-gate.test.sh`, `bash tests/ci/gate.test.sh`, `bash tests/ci/host-timings.test.sh`, `bash tests/ci/workflow.test.sh`, `bash tests/ci/demo.test.sh`, `bash tests/ci/web.test.sh`, `bash tests/ci/repo.test.sh`, `bash tests/ci/platform-facts.test.sh` -- expected: pass.
- (loop) `OCR_STORY_KEY=8-2b bash ci/e2e.sh browser e2e/motion.spec.js e2e/frame.spec.js e2e/seat-fixtures.spec.js e2e/phases.spec.js` -- expected: pass.
- (once) `OCR_HOST_RUNS=1 OCR_HOST_LIVE=2 bash ci/host-timings.sh` -- expected: rc 0, every matrix line, `three_kind_trials=2 of 2`, no `ocr-host-timings` left, `git status --short` unchanged. Record its time and the image's size in the handoff note. Then run it again with a TERM during the gate run -- expected: rc 143, the same removals.
- (once) `OCR_STORY_KEY=8-2b bash ci/demo-test.sh` -- expected: rc 0 with the `/seat` probes and the new CSP. Record `elapsed=`.
- (once) `bash ci/gate.sh browser` (runs `dashboard.spec.js` on `local`) -- expected: pass.
- (once) `OCR_STORY_KEY=8-2b bash ci/e2e.sh contract` -- expected: pass.
- (once) Fresh `test` stack `ocr-8-2b-cg`: `bash ci/content-gate.sh ocr-8-2b-cg fixture-3day`. Fresh `local` 2-CPU stack `ocr-8-2b-rw`: `bash ci/content-gate.sh ocr-8-2b-rw rush-week`. Then `bash ci/gate.sh content` -- expected: PASS first time.
- (once) The full unit gate on a fresh, uncapped `ocr-8-2b-f1`, in batches of classes via `OCR_UNIT_CLASSES` (as in 8.2), one foreground call each -- expected: declared = passed.
- (once) Hermeticity: `SeatHandover SeatRule CubeBuild Advance PlayThroughRun Routes` on a fresh stack, then the same in reverse -- expected: all green.
- (once) `bash ci/gate.sh shell`, then `bash ci/gate.sh paths`, with no `ocr-*` stack up -- expected: PASS.

**Pinning mutations** (each one run and recorded as a `mutation:` line):
- AC1: the trap's `ci/stack.sh down` removed → `host-timings.test.sh` red, and the TERM run leaves `ocr-host-timings`. A `-p 0.0.0.0:...` added to the stub → `host-timings.test.sh` red.
- AC2: `TimeAdvance` without the timing part (`seconds` 0) → `Test.PlayThroughRun` red.
- AC3: the pull step removed → `workflow.test.sh` `steps_match` red.
- AC4: the section's 1.018 s figure removed → no test. AC4 is a documentation AC, checked by review.
- AC5: the `unapplied_later` refusal removed → the later-effect case red. The trap removed → the TERM case red (0 DELETEs).
- AC6: `Installer.SEASONS` `local:rush-week` → `local:fixture-3day` → `dashboard.spec.js` red.
- AC7: `UnfinishedRows` made to return 0 → the double assertion red.
- AC8: the `humidity` analysis start skipped (`Analyze` returns early for that kind) → `Test.Advance` red, naming the missing uid.
- AC9: `apply()` ignoring `paused` → `motion.spec.js` pause test red.
- AC10: `HandOver` back to `Take()` → `Test.SeatHandover` red (the duration).
- AC11: the title line removed → the `seat-fixtures.spec.js` cue test red.
- AC12: the seat location's `limit_req` removed → `demo.test.sh` and `demo-test.sh` red.
- AC13: `Whole` returning the stored value → `Test.SeatRule` red.
- AC14: `img-src 'self' data:` put back → `Test.Routes` and `phases.spec.js` red.
- AC15: a `src/OcuRush` change with the old reports → `ci/gate.sh content` red on the engine hash.

## Auto Run Result

Status: ready-for-dev
Blocking condition: none

Planned. One sub-item is escalated and blocks nothing: retro item 38 part 6, the second Playwright browser, which needs a licence outside `licences_allowed`. It is for the lead to park as owner-only, and no task in this plan depends on it. A split is proposed under Design Notes, Size.
