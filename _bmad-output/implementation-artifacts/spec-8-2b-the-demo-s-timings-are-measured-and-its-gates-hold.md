---
title: "Story 8.2b: The demo's timings are measured and its gates hold"
type: 'feature'
created: '2026-12-13'
status: 'done'
baseline_revision: '3351fcf7388661abf0ff62768f7a3f5c9142ef96'
baseline_commit: '3351fcf7388661abf0ff62768f7a3f5c9142ef96'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/docs/handoff/platform-facts.md'
  - '{project-root}/docs/handoff/demo-deploy.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-8-context.md'
warnings: [oversized, multiple-goals]
deferred:
  - summary: 'Task text vs AD-1 exception (i): `PlayThrough.TimeAdvance` cannot withhold its own `log` through `Gateway.SecretIn`, which no class outside `OcuRush.Test` may call; the host script does the withholding (D11)'
    evidence: 'Test.Boundary TestRealTreeHasNoFindings failed on a first draft that called it: "OcuRush.Engine.PlayThrough:TimeAdvance calls the test-support method SecretIn"'
    location: 'src/OcuRush/Engine/PlayThrough.cls (TimeAdvance), ci/host-timings.sh (trial), src/OcuRush/Product/Gateway.cls (SecretIn)'
    severity: medium (security posture; the lead decides whether to amend the task text or exception (i))
  - summary: 'Rework iteration 1: the trigger of the smoke click (a 2.4 s Board.Close, one 2 s pause) was not reproduced on a live product, and a ledger-cube lock held past about 0.9 s still reads a click over 1 s because the product waits 1 s for the build lock before it fails'
    evidence: 'platform-facts M5: 31 offsets and 300 random offsets of the minute task found no lost lock; a held ledger lock of 1.05 s reads 1.16 s with the shorter retry (3.06 s before)'
    location: 'src/OcuRush/Product/Cubes.cls (RetryOnLock, BuildOwnCube), docs/handoff/platform-facts.md (M5)'
    severity: low (reopen_if a hosted or smoke click over 1 s whose probe puts the time in Board.Close; the retry now costs the hold time and 0.1 s)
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
  - `log` holds the engine-log rows written between the advance's two marks (`ID, Kind, Code, Source, Run, Day, Subject, Text`). The method does not call `Gateway.SecretIn` itself (AD-1 exception (i) keeps that test-support method inside `OcuRush.Test`; D11): the rows are the engine log's, already redacted by `Log.Record`, and `ci/host-timings.sh` sets `log` to `"withheld"` inside the instance's session, before anything is printed, when `SecretIn` finds the password in them. [Lead, 2026-12-13, ruling on DW-253: task text amended; AD-1 unchanged]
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

- [x] [Smoke] Rework iteration 1 (lead smoke, 2026-12-14; DW-205 reopened, owned by this story). AC15 failed: on a fresh `local`-profile stack (`ocr-8-2b-smk1-smoke`, 2 CPUs, host load about 12 with two other stacks up) the first Rush Week gate run read `clickToApplied` 2.59 s, past its 1 s limit (game 3, day 3, `supplier-wednesday`, `wednesday-truck-reorder`; probe `sent` 0.037, `facts` 0.071, `read` 2.429 = `settle` 0 + `close` 2.399 + `state` 0.029; at second 2 of the minute). Runs 2 and 3 on that stack passed (click max under 0.4 s). The time is in `Board.Close`. Inference to test first: `Board.Compute`'s `Reset.SyncCubes` (ledger cube) lost a real lock to the product's minute task, and `Product.Cubes.RetryOnLock` paused its fixed 2 s (`SynchProductCubes` and `BuildOwnCubes(…, 5, 2)`) (platform facts, the reset's red paragraph: 6.3's `CheckEventRows` rule removed only the unfinished-row trigger; a finished row with error 20005, or the task's own 20005 status, is still retried 2 s later). The fix must: (1) measure on a throwaway `ocr-8-2b-*` stack which call and which attempt took the time, with the product's minute task (`SC.Tasks.MasterTask`, or its steps) started beside a day's last click or `Board.Close` at chosen offsets, as 6.2c and 6.3 did, and record it in `docs/handoff/platform-facts.md` with its method; (2) keep a click that meets the minute task under AD-17's 1 s limit (a shorter retry step with the same total wait budget, or an equivalent you measure; never raise a limit, never change a product item's pool, poll period, schedule or queue, never compile the product's production class); (3) pin it with a test that forces a lock loss on the board's sync and fails on the 2 s pause (Rule 19 `mutation:` line); (4) regenerate both reports on the final tree (the engine hash changes) and pass the Rush Week gate three times running on one fresh `local` stack plus `fixture-3day` on a fresh `test` stack, all first time. If the measurement shows the time is not the retry pause, say what it is, fix that within the same limits, or HALT `blocked` with the numbers.

**Acceptance Criteria:**
- AC1 (U-154; DW-206, DW-212, DW-213, DW-222).
  - Given a clone of the final tree, when `OCR_HOST_RUNS=1 OCR_HOST_LIVE=2 bash ci/host-timings.sh` runs here, then it prints every line of the matrix's "Host run" row, exits 0, prints no secret, and leaves no `ocr-host-timings` project and no stub container.
  - `git status --short` is unchanged.
  - Given a TERM during its gate run, then the same removals hold and it exits 143.
  - `tests/ci/host-timings.test.sh` passes.
- AC2 (DW-213). Given a stack whose weather is live and points at the damp stub, when `TimeAdvance` runs, then day 1 raises the supplier, expiry and humidity kinds, `mode` is `live` with no fallback code, and `seconds` is measured as the gate measures an advance (observed in AC1's run). `Test.PlayThroughRun` pins the method's shape in recorded weather.
- AC3 (DW-206). Given the workflow, when `tests/ci/workflow.test.sh` runs, then the steps are checkout, df, CPUs, the pull of the Dockerfile's pin, the README block, health, the content gate and diagnostics, in that order, and the README block is unchanged.
- AC4 (DW-212). Given `docs/handoff/platform-facts.md`, when it is read, then its new section states M1 to M3 with their methods: the click's time is CPU time on every probe step, and the hosted 1.018 s click lines up with this Mac's 0.35 to 0.5 CPU quota. The 1 s limit and every click stay as they are. `tests/ci/platform-facts.test.sh` passes.
- AC5 (DW-225). Given a passing report with an unapplied later effect, or a TERM mid-run, when `ci/content-gate.sh` runs, then each matrix row holds (`tests/ci/content-gate.test.sh`), and `ci/gate.sh content`'s words are unchanged (`tests/ci/content-gate.test.sh`, which pins them; `tests/ci/gate.test.sh` passes).
- AC6 (DW-227). Given a `local`-profile stack, when `ci/gate.sh browser`'s dashboard run plays the season, then it asserts `rush-week`, 5 days, `seasonEnd`, and a valid shape for every state reply.
- AC7 (DW-228). Given a `test` stack, when `Test.CubeBuild` runs, then every event row written by the real sync and build calls has a finish time, and the helper reports the double's unfinished row.
- AC8 (DW-252). Given a fresh stack, when `Test.Advance` runs, then the day-1 test checks, for each of the day's two events, that its issue holds an analysis and that OcuRush started none for another event or run (D16), not a row count, and names OcuRush's start rows on a mismatch.
- AC9 [MOVED to Story 8.2c by the lead's split, 2026-12-13, veto U-159: not built in this story; kept here as the 8.2c plan's starting point] (DW-173). Given the page with motion on, when the W1 button is pressed, then the matrix's "Pause" row holds in Chromium (`motion.spec.js`). With reduced motion the button is hidden, and `frame.spec.js` covers its text and focus.
- AC10 [MOVED to Story 8.2c by the lead's split, 2026-12-13, veto U-159: not built in this story; kept here as the 8.2c plan's starting point] (retro 38: the turn lock). Given a held turn, when a waiter's request finds a handover due, then it answers in under 1 s, and the next poll hands over (`Test.SeatHandover`).
- AC11 [MOVED to Story 8.2c by the lead's split, 2026-12-13, veto U-159: not built in this story; kept here as the 8.2c plan's starting point] (retro 38: the hidden cue). Given a hidden queued tab, when it is seated, then the title is W2 until the tab is shown (`seat-fixtures.spec.js`).
- AC12 [MOVED to Story 8.2c by the lead's split, 2026-12-13, veto U-159: not built in this story; kept here as the 8.2c plan's starting point] (retro 38: `/seat` limits). Given the proxy sample in front of a demo stack, when `/seat` is flooded, then the matrix's "`/seat` flood" row holds (`ci/demo-test.sh`), and `tests/ci/demo.test.sh` pins the limit.
- AC13 [MOVED to Story 8.2c by the lead's split, 2026-12-13, veto U-159: not built in this story; kept here as the 8.2c plan's starting point] (retro 38: config ranges). Given each numeric config key out of range, when its accessor is read, then it returns its default (`Test.SeatRule`). Every existing `Put` in `ci/`, `tests/` and `src/OcuRush/Test/` stays in range.
- AC14 [MOVED to Story 8.2c by the lead's split, 2026-12-13, veto U-159: not built in this story; kept here as the 8.2c plan's starting point] (retro 38: the favicon). Given any profile, when the page loads, then the icon is `/ocurush/favicon.svg`, the CSP is `default-src 'self'`, and a day plays with no CSP violation (`phases.spec.js`, `Test.Routes`, `ci/demo-test.sh`).
- AC15. Given the final tree, when the content gates run on fresh stacks, then both regenerated reports pass first time within AD-17's limits, and `ci/gate.sh content` passes.

### Review Findings

Code review 2026-12-13 (first full review; Part A, AC1 to AC8 and AC15; four layers on the reviewer's model: blind-hunter 14, edge-case-hunter 24, verification-gap 9, acceptance-auditor 12 = 59 rows; 23 entries after grouping: high 1, medium 5, low 17; 19 patched, 4 closed with a ledger entry, 23 rows rejected below).

- [x] [Review][Patch] [high] The host script printed a gate run's report lines (its fault texts, result, ids) and a failed run's last lines before any in-session `SecretIn` check; only the after-the-fact output scan followed [ci/host-timings.sh gate_run] — `secret_in` copies a file into the instance and returns `SecretIn`'s answer (0, 1, or -1 for nothing searched); nothing of a run's report is printed until it answers 0, else the run stops with "could not be measured"; a failed run's last lines go to stderr only after the same check; `scan_output` uses `secret_in`. Tests: `gate_run_report_withheld`, `gate_run_tail_only_after_the_check`. fix-risk low.
- [x] [Review][Patch] [medium] The other-IRIS refusal passed silently when the host does not hold the base image (a BuildKit build or a pruned tag), so the live demo's built container went unnoticed [ci/host-timings.sh other_iris] — then any running container whose image carries InterSystems' product label counts. Tests: `refuses_a_build_when_the_base_image_is_not_here`, `ignores_other_containers_without_the_base_image`. fix-risk low.
- [x] [Review][Patch] [medium] Rule 19: the content gate's TERM case left the gate's processes running whenever it went red (the lead's leftover `content-gate.sh ocr-9-x fx` with `sleep 420`, reproduced with the `stop_children` mutation), and it checked only the shim's `sleep 37`, so a surviving watchdog passed [tests/ci/content-gate.test.sh] — a limit of 431 used by no other case, checks for `sleep 431` and for the scratch tree's gate, and it ends whatever is left of the gate's tree on every path. fix-risk low.
- [x] [Review][Patch] [medium] Rule 19: `mktemp -d` ignores `TMPDIR` on macOS, so "the scratch folder is removed" could not fail and the broken-copy case left a scratch folder in the system temp folder on every suite run [ci/host-timings.sh main] — `mktemp -d "${TMPDIR:-/tmp}/host-timings.XXXXXX"`. fix-risk low.
- [x] [Review][Patch] [medium] Rule 19: the in-session guards of `trial` and `engine_rows` (`If ok=0 Write t`, the trial's `log` set to "withheld") were pinned by no test [tests/ci/host-timings.test.sh] — `guards_ok` with two broken copies. fix-risk low.
- [x] [Review][Patch] [medium] W3: platform facts M4 gave gate maxima for the 71 s run that no run recorded (2.073, 0.311, 0.450 against the measured 2.485, 0.336, 0.473) and left out the final run; the handoff note gave the stack's image as 6.9 GB (6869 MiB, 7.2 GB) [docs/handoff/platform-facts.md M4, docs/handoff/demo-deploy.md step 4] — M4 restated from the four run logs (6 gate runs, 11 trials); 7.2 GB. fix-risk low.
- [x] [Review][Patch] [low] `gate_runs_passed` counted a run whose gate exited non-zero with a passing report (an unapplied later effect, a hash mismatch, a failed copy) [ci/host-timings.sh gate_run] — counted only on exit 0. Test: `gate_run_that_exited_non_zero_is_not_passed`.
- [x] [Review][Patch] [low] AC7's "at least one row" counted rows of any user, so a `_SYSTEM` row of the product's minute task could stand for a call that wrote none [src/OcuRush/Test/CubeBuild.cls EventRows] — filtered by `$Username`; `Test.CubeBuild` 12 of 12 on a fresh stack.
- [x] [Review][Patch] [low] The header said every live trial fetches the forecast; a later trial's new game reuses the kept forecast (DW-135) [ci/host-timings.sh header] — reworded.
- [x] [Review][Patch] [low] The header's and the note's lists of what to send back disagreed, neither held `output_scan=`, and the note did not say that the base image, the nginx image and the build cache stay [ci/host-timings.sh header, docs/handoff/demo-deploy.md steps 4, 6, 7] — aligned.
- [x] [Review][Patch] [low] The scan test said the script "exits 1 without printing it", but the real script prints each line before the scan [tests/ci/host-timings.test.sh] — described as what it shows: the refusal does not repeat the line.
- [x] [Review][Patch] [low] Rule 19: two assertions of `dashboard.spec.js` could not fail (`final.game.phase` is the selector's own condition; `answers.length > 0` follows from `final`) [tests/e2e/dashboard.spec.js] — removed; seasonEnd stays pinned by `playToSeasonEnd`'s poll.
- [x] [Review][Patch] [low] The shape check also read refusal bodies (a 409 `busy` answer of `GET /state`), which would fail it at random [tests/e2e/dashboard.spec.js watchState] — only 2xx answers are recorded; 2 of 2 on a local stack.
- [x] [Review][Patch] [low] The scan read a copy it could not read as clean (`SecretIn("")` is 0) [ci/host-timings.sh secret_in] — an empty read or a failed link answers -1, and the copy is made readable; checked on a throwaway instance (clean 0, empty -1, no container -1).
- [x] [Review][Patch] [low] The report file was saved before the preflight, so a refused second run could put back a stale copy [ci/host-timings.sh main] — saved after the preflight.
- [x] [Review][Patch] [low] A signal between `trap - EXIT` and `trap '' INT TERM` cut the cleanup short [ci/host-timings.sh cleanup] — the two lines swapped.
- [x] [Review][Patch] [low] `OCR_HOST_ALLOW_OTHER_IRIS=1` skipped the check silently, so returned output could not show it was set [ci/host-timings.sh preflight_other_iris] — prints `host: other_iris_check=skipped (... never for the demo host)`; pinned in `override_skips_only_that_check`.
- [x] [Review][Patch] [low] The removal of a stub whose start fails was pinned by text only [tests/ci/host-timings.test.sh] — `stub_removed_when_its_start_fails`.
- [x] [Review][Patch] [low] `## Verification` credited `tests/ci/gate.test.sh` with keeping `ci/gate.sh content`'s words; `tests/ci/content-gate.test.sh` (`content_suite_*`) pins them [spec ## Verification] — corrected.
- [x] [Review][Defer] [low] Only the three slowest advances of a gate run are in its report (`SLOWEST` 3), so a fourth advance over 4 s prints no probe [ci/host-timings.sh gate_run] — deferred: DW-254, wontfix-accepted (an engine report change and both reports regenerated); reopen_if a host run's report lists three advances all over 4 s.
- [x] [Review][Defer] [low] AC8's D16 assertion passes when OcuRush starts no analysis and the product's minute task starts both inside the test's seconds [src/OcuRush/Test/Advance.cls] — deferred: DW-255, by-design (D16, spec-bound): the recorded mutation was red; a day whose analysis OcuRush does not start stays raising, re-advances and faults the content gate, which every engine change replays. For the lead: AC8's wording ("the set of uids started") predates D16.
- [x] [Review][Defer] [low] `TimeAdvance`'s skip of `DayFault` (`checks` 0) is pinned by no unit test: the fixture's day 1 has no fault [src/OcuRush/Engine/PlayThrough.cls TimeAdvance] — deferred: DW-256, wontfix-accepted (needs a double for DayFault); reopen_if a host run's live trial stops as "could not be measured" on a three-kind day.
- [x] [Review][Defer] [low] Rule 2: `ci/host-timings.sh` repeats `ci/content-gate.sh`'s helpers (`dc` and `session`, the `SecretIn` capture tail, the TERM-poll-KILL loop) [ci/host-timings.sh, ci/content-gate.sh] — deferred: DW-257, wontfix-accepted (content-gate.sh runs when sourced, so sharing needs a new sourced file); reopen_if a third ci/ script copies one of them, or a fix lands in one copy only.

Rejected:
- `low` content-gate TERM wording and copy window (blind 8, edge 15): a TERM in the milliseconds of `dc cp` is unlikely; the in-container play-through was decided by review pass 1 (Blind 1).
- `low` `Test.PlayThroughRun` failure messages hold the result JSON (blind 9): failure-only text of engine-log rows that `Log.Record` redacted, on throwaway stacks; the DW-253 check is the host script's.
- `low` the over-limit rows mix every game's rows of that day (blind 10, edge 8): D12 chose the window, the printed line says what it is, and mapping a game to its run is more than a direct correction.
- `low` the spec's D11 bookkeeping still reads as open (blind 12, auditor 7): the fix edits the spec under review; for the lead (frontmatter `deferred:`, D11's last sentence, the residual-risk bullet).
- `low` `bounded.sh`'s normal path can orphan a lone `sleep` (blind 14): pre-existing and unlikely (main must end before the watchdog starts its sleep); a lone sleep does nothing else.
- `false` the content gate's EXIT trap does not give the seat up (auditor 4): no path exits holding a token without `release_seat` (the three ends and `on_signal`).
- `false` AD-1, the content gate on the demo host (auditor 11): the script reads only its own throwaway stack; AD-1 keeps diagnostics off the live instance.
- `false` AD-7, `TimeAdvance` (auditor 12): it writes no report and gates nothing; AD-7's Rule is the content gate's (for the lead: a Rule 20 note if wanted).
- `low` a TERM before `CHILD=$!` (edge 6): a window of one builtin; the fix adds branches.
- `low` the sessions have no time bound (edge 7): Ctrl-C reaches the whole foreground group; the fix adds complexity.
- `low` a live advance past 15 s ends as "could not be measured" (edge 9): the matrix's row for a step that cannot measure.
- `low` a re-raised trial is not in the summary (edge 10): D17 defines the summary; the trial line prints `reraised`.
- `false` the forecast wait's timeout is not reported (edge 11): a reading without the forecast shows its fallback code and counts against `live_reading_trials`.
- `low` an inherited `OCR_STACK_CPUS` caps the stack (edge 13): an operator setting; the fix adds environment scrubbing.
- `low` an offline pull or a moved tag (edge 14): the task asks for `docker pull` of the pin.
- `low` the content gate's traps come after its `mktemp` calls (edge 16): only a failing `mktemp` leaves a file.
- `low` a malformed later list reads as applied (edge 17): the engine writes objects; the predicate is `ci/gate.sh`'s (review pass 1, Edge 9).
- `false` `IssuesOf(...).%Get(0)` with no issue (edge 18): the fingerprint assertion before it requires both issues, and an error fails loudly.
- `low` any HTTP 500 counts as held (edge 19): D16 measured the 500 of a running custom process; telling it apart adds branches.
- `low` a TERM while `POST /seat` is in flight sends no DELETE (edge 24): the seat idles out on a throwaway stack.
- `low` `[ ! -e "$TREE/.git" ]` cannot fail (verification-gap 7): it states the dynamic checks' fixture; the half that reads the code can fail.

Code review 2026-12-14 (rework re-review, iteration 1; the rework's diff `3351fcf..HEAD`; four layers on the reviewer's model, full tier (no `model-overrides.yaml`): blind-hunter 8, edge-case-hunter 11, verification-gap 7, acceptance-auditor 7 = 33 rows; 12 entries after grouping: high 0, medium 5, low 7; 7 patched or closed in this pass, 3 routed, 2 closed wontfix-accepted, 10 rows rejected below).

The previous round's item, the [Smoke] 2.59 s click (DW-205): **not shown fixed; fixed in part at most.** The rework shortens two cases: the measured lost ledger build lock (3.06 s to 1.16 s for a 1.05 s hold, still over the 1 s limit) and a lost lock that the synchronization reports at once, which only the task double produces. No product path that reports error 20005 at once in the board's sync was found: `%DeepSee.Utils` `%SynchronizeOneCube` (read by name) waits up to 30 s for the cube's SYNC lock and `%BuildCube` waits 1 s, and M5's own held-sync-lock trial read a wait (1.52 s, one attempt). The smoke's board ran from about 2.6 to 5.0 s past the minute; a wait of about 2.3 s on a product cube's lock that another process held fits that and M5's measurement as well, and the changed retry does not shorten such a wait (inference; not reproduced). DW-205 is routed to 8.2c with DW-258 and DW-259.

- [x] [Review][Patch] [medium] W3: M5 stated an inference as measured ("The 2.399 s `Board.Close` of the smoke is one 2 s pause and 0.4 s of work ... so it fits a lost lock the product reported at once") against its own measurement, and said the product's synchronization "does not fail" (it fails with 20005 when its 30 s wait runs out) [docs/handoff/platform-facts.md M5] — M5 now says what the smoke's close was is not known and gives both readings, labelled inference, with their reasons and the 30 s rule; the `locked-once` test's and double's headers no longer say the product does this [src/OcuRush/Test/CubeBuild.cls, src/OcuRush/Test/CubeTaskDouble.cls]. D19 (Design Notes) still reads the trigger as "one 2 s pause"; for the lead, since this review edits only `## Verification` of the spec. fix-risk low.
- [x] [Review][Patch] [medium] Rule 19 (hermeticity): the ledger test's holder (`Test.SynchDouble`, release after one failure) could miss the failed build row: the product saves a build's row before its 1 s lock wait, so the retry's next row hides the 20005 row 0.1 s later, and a holder that a loaded host leaves waiting keeps the lock through more attempts (more than one lost row, about 3.8 s: a flaky red) [src/OcuRush/Test/SynchDouble.cls Hold] — the holder also lets go when a later build row follows the first new one; demonstrated with a slowed poll (old rule red twice, new rule green twice; `## Verification`). fix-risk low.
- [x] [Review][Patch] [low] No test caught a first pause from about 0.15 to 0.95 s (`LOCKSTEP` 0.5 passed all three tests) [src/OcuRush/Test/CubeBuild.cls TestALockLostAtOnceOnTheBoardsProductSyncIsRetriedAfterAShortPause] — bound tightened from 1 s to 0.5 s (AD-17's click target; green reads 0.10 s); mutation `LOCKSTEP` 0.5 red (`## Verification`).
- [x] [Review][Patch] [low] Rule 19: the ledger test's `mutation:` line was observed against the old 2 s bound [spec `## Verification`] — re-run against the committed 2.5 s bound: red at 3.057101 s; line written.
- [x] [Review][Patch] [low] M5's "Pinned by" gave the ledger test's bound as 2 s (it is 2.5 s), and the handoff's cube line said a build whose lock is held "fails at once", which M5's 1 s wait contradicts [docs/handoff/platform-facts.md M5 and the custom-object cube line] — both corrected.
- [x] [Review][Patch] [low] `TestInstallStopsWhileACubeStaysLocked` held its lock 120 s, which now has to outlast nine install rebuilds (46.1 s measured on 2 CPUs) instead of five [src/OcuRush/Test/CubeBuild.cls] — hold raised to 300 s (the holder is stopped after the test, so it costs no time); the class and hook docs now name both locks. 15 of 15 on a fresh stack.
- [x] [Review][Patch] [low] `Test.Boundary` and `Test.Clock` had no recorded run on the final test classes — run on `ocr-8-2bcr-m1`: 19 of 19 and 3 of 3 (no change needed).
- [x] [Review][Defer] [medium] The smoke's 2.59 s click (DW-205) is not shown fixed (the item above) [src/OcuRush/Product/Cubes.cls RetryOnLock, src/OcuRush/Engine/Reset.cls SyncCubes] — deferred: DW-205 occurrence, routed to 8-2c (the story that DW-258 already sends to measure and fix a `Board.Close` click over 1 s); what would settle it: the minute task started about 2.6 s before the board's sync on a loaded `local` stack, with the sync's attempts read.
- [x] [Review][Defer] [medium] The lost ledger build lock seen twice in ordinary play (rows 958 and 965, holder unknown; OcuRush's own ledger builds not ruled out) still costs a click about 1.15 s, past AD-17's 1 s limit [src/OcuRush/Product/Cubes.cls BuildOwnCube] — deferred: DW-258 occurrence (routed 8-2c); the reviewer grades it medium.
- [x] [Review][Defer] [medium] The click probe records no cube-retry attempts or lost locks for the board's sync, so a `Board.Close` over 1 s cannot be attributed [src/OcuRush/Engine/Reset.cls SyncCubes, src/OcuRush/Engine/PlayThrough.cls click probe] — deferred: DW-259, routed 8-2c (an engine change: the engine hash and both reports).
- [x] [Review][Defer] [low] The default retry budget (`LOCKATTEMPTS` 9, `LOCKPAUSE` 2) is pinned by no test, and the cost of a lock that never clears grew unmeasured against before (about 18 s per own cube; 46.1 s per install load step, measured) [src/OcuRush/Product/Cubes.cls] — deferred: DW-260, wontfix-accepted (a pinning test holds a lock through nine attempts); reopen_if a cube call fails "locked on all N attempts" with N not 9, or after under 9 s of pauses.
- [x] [Review][Defer] [low] `pauseSeconds` became a cap, so test callers that pass 5,2 or 5,1 pause 1.5 s in all; the rework triage's rejection (Blind 4, Edge 1) rested on those tests letting a lock go, and they hold none [src/OcuRush/Test/Reset.cls:146,412, CustomObjects.cls:77,405-421, CustomCubes.cls:50,135] — deferred: DW-261, wontfix-accepted (each attempt still waits the product's 1 s for a held lock, so five span about 6.5 s against measured holds of 0.02 to 0.14 s); reopen_if one of them fails "locked on all 5 attempts".

Rejected (rework re-review 1):
- `false` the rework's Verification paragraph names only rw1, u1 and f1 (blind 1, part): the same paragraph names rw2, rw3 and cg2 where it gives their runs.
- `false` "declared 809" is asserted without a full run (blind 6): 809 counts the declared Test methods; the full suite is the lead's smoke gate.
- `low` `RetryOnLock` with an empty `maxAttempts` makes no call (blind 8): only the two wrappers take "" and resolve it; the fix adds a guard.
- `false` the review-added test never ran in either order (auditor 6, verification-gap 4): it creates and kills its own process-private counter; the lead's fresh check runs both orders.
- `false` the new M5 repeats an "M5" label (auditor 7, part): each section of the handoff numbers its own measurements; this M5 follows M1 to M4 of its section.
- `low` a SYNC lock held over 30 s makes each of nine attempts wait 30 s (edge 3): needs a 30 s hold that no run met; the fix adds a deadline.
- `low` `tPause` overflows past about 488 attempts (edge 4): every caller passes at most 9.
- `low` `LostBuildRows` reads 0 when its query fails (edge 5): a misleading red only; the fix adds a guard.
- `low` the Auto Run Result says the four wrappers read `LOCKSTEP` (edge 10): only `RetryOnLock` does; the fix edits the spec under review.
- `low` DW-258 is routed to a story that touches no cube code, with no Spec Change Log entry (auditor 2, part): the lead's harvest routing (8.2c reads the Planner's host run, and its epics bullet says measure and fix); noted with the DW-258 occurrence.

## Spec Change Log

- 2026-12-13, lead (after code review, decide): AC5 names the suite that pins `ci/gate.sh content`'s words (`content-gate.test.sh`); AC8's wording follows D16, which the review kept (DW-255, by-design). D11 and the frontmatter `deferred:` item are closed by the lead's DW-253 ruling (task text amended; AC1's withholding is in `ci/host-timings.sh`, extended by the review to the gate-run lines). KEEP: every AC's intent.

- 2026-12-13, lead (after QA, ruling on DW-253, decide): the `TimeAdvance` task text now says the host script withholds `log` through `SecretIn` in the instance's session, because AD-1 exception (i) forbids the call outside `OcuRush.Test` (D11). Triggering finding: the implement stage's `deferred:` item. KEEP: no secret printed; AD-1 unchanged.

- 2026-12-13, lead (spec validation): split as the plan proposed (veto U-159); Part B and AC9 to AC14 move to Story 8.2c, planned after Story 8.3; retro item 38 part 6 parked for the owner (licence). Added the Contest Planner's host facts to `ci/host-timings.sh`'s task: the live demo is stopped by the Planner for the run, the script refuses while another IRIS container runs, needs no git, and records CPU and memory. KEEP: AC1 to AC8, AC15, U-154's conditions.

- 2026-12-13, implement stage (review pass 1): AC8's assertion basis changed from the set of POST uids to the set of events whose issue holds an analysis, with the POST rows kept as the message and a stray-start check (D16). Triggering finding: a fresh-stack run of `Test.Advance` failed with one POST row and both analyses held (the pre-existing DW-252 flake, now named). Known-bad state avoided: a set of POST uids that is itself racy with the product's minute task. KEEP: the rows named on a mismatch, the foreign-run check, the `2|2` fingerprint.

## Review Triage Log

### 2026-12-13 - Review pass 1
- verdicts: 41 findings (blind 9, edge-case 12, verification-gap 12, intent-alignment 8; rows below group findings that share a root cause) - high 0, medium 8, low 31, false 2, maybe-false 0
- findings:
  - `[low]` `reject` Blind 1: a killed gate leaves the in-container play-through running - the host-side children and the seat are what the matrix names; the stack is removed after the run, and the fix (halting the session in the instance) is more than a direct correction.
  - `[medium]` `patch` Blind 2, Edge 4, Edge 5, Gap 5: the summary said `result=ok` with a failed gate run, a number nothing measured or a trial with fallback weather - `summary` now says `not-ok`; `verdict` answers `no-sample`; `live_reading_trials=` counted (D17); pinned by behavior tests.
  - `[low]` `patch` Blind 3, Edge 6: the header and the note claimed a scan of everything printed - narrowed to the result lines printed to stdout before the summary; the failure tails on stderr are said to be unscanned.
  - `[medium]` `patch` Blind 4, Gap 4: no behavior test of `gate_run`, `verdict`, `summary`, `trial`, `scan_output` and the count validation - 14 tests in `tests/ci/host-timings.test.sh` run them on canned inputs through a sourced copy.
  - `[false]` `reject` Blind 5: `TestTimeAdvanceTimesOneDayWithoutTheDayChecks` does not pin the weather mode - `GameCase.OnBeforeOneTest` sets recorded weather before each test.
  - `[low]` `patch` Blind 6, Edge 7: `Set tSeen(uid)` raised `<SUBSCRIPT>` for an empty `EventUid` - the empty uid is labelled `(no event uid)`.
  - `[low]` `patch` Blind 7: the handoff note's M4 counts did not add up - the three runs and their settings are stated.
  - `[low]` `patch` Blind 8: `dc()` named only the base compose file - it names the demo override as well.
  - `[low]` `reject` Blind 9: `dashboard.spec.js` hard-codes `rush-week` and 5 days - the spec asks for exactly that (DW-227).
  - `[medium]` `patch` Edge 1: a second INT or TERM during cleanup killed it - cleanup ignores both signals (D18).
  - `[low]` `patch` Edge 2: `wait` on a child that ignores TERM never returned - the child is ended with KILL first.
  - `[low]` `patch` Edge 3: a stub created but not started was not removed - `STUB_STARTED` is set before `docker run`.
  - `[low]` `reject` Edge 8, Gap 8: the set check no longer fails on a duplicate start of one uid - the spec asks for the set, and a repeated start is a state the product's refusal (400) makes ordinary.
  - `[low]` `reject` Edge 9: `unapplied_later` treats a null or missing `applied` as applied - it is the predicate `ci/gate.sh` has always used, and the spec keeps it.
  - `[false]` `reject` Edge 10: `UnfinishedRows` can count an in-flight row of the product's task - the product's minute task runs as `_SYSTEM` and the tests as `irisowner` (measured: `_SYSTEM synch` rows), and the helper filters by `$Username`.
  - `[low]` `reject` Edge 11, Gap 12: `pgrep -f 'sleep 37'` and `'sleep 41'` match any such process on the machine - only another process with exactly that command line can make the test fail, and a unique name needs a change of the shim.
  - `[low]` `reject` Edge 12: `TimeAdvance` does not withhold its `log` itself - AD-1's exception (i) forbids it (D11, `deferred:`); the script withholds before printing and the method's doc says so.
  - `[medium]` `patch` Gap 1: `kinds` names and `log` rows of `TimeAdvance` were not asserted - the test asserts `["expiry","humidity"]`; a second test, with the stored mode live and an address nothing listens at, asserts the day's `weather-fallback` row in `log`.
  - `[medium]` `patch` Gap 2: the live path of `TimeAdvance` had no executed test - `TestTimeAdvanceFollowsTheStoredLiveModeAndReportsAFallback` (mode `recorded`, fallback `not-reached`, the fallback row); the elapsed time of `AwaitForecast` is not asserted, because `Test.Clock` forbids a test to read the clock.
  - `[low]` `patch` Gap 3: `result.day` was the literal 1 and its assertion could not fail - it is read from the game after the advance.
  - `[low]` `reject` Gap 6: the temporary-file removal of the gate's trap is not pinned - `mktemp` here ignores `TMPDIR`, so a test cannot see the files without changing the script; `wontfix-accepted`, reopen_if: a gate leaves files in the system temp folder after a TERM.
  - `[low]` `patch` Gap 7: `ignores_other_containers` could pass without testing anything - it also requires the `docker pull` call.
  - `[low]` `reject` Gap 9, 10, 11: no mutation for AC4 (a documentation AC), a second one for AC6 and one for the output scan - the bar is one demonstrated mutation per AC.
  - `[low]` `reject` Intent 1 to 8: descriptive divergences - the host script is tested at its text and through shims and canned inputs, with the real runs recorded; INT is untested because a background job of a non-interactive shell ignores it; the DW-227 pin is in `dashboard.spec.js` as the spec says, with the shape check the spec lists; DW-222 and DW-206 are not explained beyond what the spec asks for; a gate run's rows use the run's mark and the advance's day (D12); the extra preflight comes from the Planner's host facts.
  - verification failure, not a layer finding: `Test.Advance` failed once on a fresh stack (the DW-252 flake) - the assertion basis changed (D16), and a `Test.Boundary` finding and a `Test.Clock` finding on the new tests were fixed.

### 2026-12-13 - Review pass (rework iteration 1)
- verdicts: 29 findings (blind 6, edge-case 10, verification-gap 6, intent-alignment 7; rows group findings that share a root cause) - high 0, medium 2, low 16, false 4, maybe-false 7
- findings:
  - `[false]` `reject` Blind 1, Edge 8, Gap (the tick), Intent 6: the [Smoke] item is ticked while item (4), the gate runs, was not done - the runs were made by this pass on the final tree (Verification, rework 1) before the finalize, so the tick matches.
  - `[maybe-false]` `defer` Blind 2, Edge 9, Edge 10, Gap (the double), Intent 1, 2, 7: the trigger of the smoke's 2.4 s click (one 2 s pause) was not reproduced live and the committed pin uses a double - what would settle it is a smoke or hosted click over 1 s whose probe puts the time in `Board.Close`; the `deferred:` entry added by the implement stage carries it (medium if true, unverified).
  - `[medium]` `patch` Blind 3, Gap 1: nothing pinned the doubling, the cap or the pause that a caller passes - `TestTheRetryPausesDoubleUpToTheCap` added, with two mutations (Verification, rework 1).
  - `[low]` `reject` Blind 4, Edge 1: an explicit `pauseSeconds` is now the longest pause, not a fixed one, so the tests that pass 1 or 2 wait less in all - each releases its lock after one failure, so the shorter wait is enough and all ran green; D19 states the meaning.
  - `[low]` `reject` Blind 5, Intent 5: the wait budget is 9.1 s against 8 s - the item allows an equivalent that is measured, and D19 and platform facts M5 state the numbers.
  - `[low]` `patch` Blind 6, Edge 6, Intent 4: the ledger test's 2 s bound left under 1 s of margin on a loaded host - widened to 2.5 s (the mutated read is 3.05 s); the 1 s bound of the product-sync test stays (a double, no lock wait).
  - `[low]` `reject` Blind 6 (Timed): `Timed` declares `arg As %String` and is called with an object, and leaves `status` unset on a throw - it is a private helper of two tests, none of which passes a string or throws.
  - `[low]` `reject` Blind 6 (LostBuildRows), Edge 5: the user filter could count another process's row - the product's minute task runs as `_SYSTEM` and the tests as `irisowner` (Verification, Part A); `Test.Boundary` passed with the query. reopen_if a `CubeBuild` run counts two lost rows.
  - `[low]` `reject` Edge 2: `RetryOnLock` called with an empty `maxAttempts` or `pauseSeconds` - only the two wrappers take the empty defaults and resolve them; every direct caller passes numbers.
  - `[low]` `reject` Edge 3, Gap (the 18 s case): a lock that never clears now costs about 18 s on the click path against about 13 s - the case is a lock lost on every attempt, the old shape had the same product wait, and no click met it in any run.
  - `[low]` `reject` Edge 4: `Timed` with a string argument drops it - see Blind 6 (Timed).
  - `[low]` `reject` Edge 7: `OnAfterOneTest` does not rebuild a ledger cube whose latest build failed - the test's own build ends OK, and a failed assertion leaves the ledger cube built.
  - `[low]` `reject` Gap 2: no test asserts that `BuildDashboardCubes` or `StepLateCubes` take the short retry - both call `BuildOwnCubes` with the defaults that `Reset.SyncCubes` takes and the ledger test pins; reopen_if a click that ends a season reads over 1 s with its time in `BuildDashboardCubes`.
  - `[low]` `reject` Gap (the timing bound), Intent 3: the real-lock test asserts under 2.5 s, not 1 s - the product's build waits 1 s for its lock before it reports the loss, so a lock held past about 0.9 s cannot read under 1 s; recorded in D19 and `deferred:`.
  - `[false]` `reject` Blind 1 (review_loop_iteration): the counter counts `bad_spec` loopbacks, and this pass has none.
  - `[false]` `reject` Intent 6 (end-to-end proof not exercised): the gate runs on the final tree were made - see the first row.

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

Decided in-stage by the implement stage (Part A):

- **D9. The other-IRIS refusal has one override, `OCR_HOST_ALLOW_OTHER_IRIS=1`.** This machine runs other containers built from the same image, so the preflight refuses here by design. The variable skips only that check, is documented in the script's header as never for the demo host, and any other value still refuses. `tests/ci/host-timings.test.sh` pins the refusal, that the variable is read in one place, and that the stack cap still refuses with it set. The demo-deploy note's one command does not use it. The check counts a running container whose image is the Dockerfile's `FROM` pin, or whose layers start with the pin's layers (a build of it), outside the script's own project.
- **D10. The install is timed with a stamp.** `ci/host-timings.sh` sets `OCURUSH_INSTALL_STAMP` (the Dockerfile's `INSTALL_STAMP`, as `ci/install-test.sh` does) for its `ci/stack.sh up`, so that a layer cache of an earlier build of the same files, such as the live demo's, does not make `install_seconds=` small. `ci/stack.sh` is not changed.
- **D11. `TimeAdvance` does not call `OcuRush.Product.Gateway.SecretIn`.** The method is marked test support (AD-1, exception (i)), and `Test.Boundary` fails for any class outside `OcuRush.Test` that calls one (it did, on this task's first draft). The rows of `log` are the engine log's rows, whose text `OcuRush.Engine.Log.Record` redacted when it wrote them. The withholding the task asks for happens in `ci/host-timings.sh`, inside the instance's session, before anything is printed: the session sets `log` to `"withheld"` when `SecretIn` does not answer 0 for the rows, checks the whole result text again, and the script's gate-run row reader does the same for its rows. For the lead: either the task text is amended to say so, or AD-1's exception (i) is widened (a veto-window change); see `deferred:`.
- **D12. A gate run's slow advance prints the engine-log rows of its day since the run's mark.** The report has no id window for an advance, so the window is the rows after the run's mark (`Log.LastId()` before the run) with the advance's game day, at most 60, through `SecretIn`. A live trial's window is exact (`TimeAdvance`'s `log`).
- **D13. `ci/bounded.sh` names its temporary file.** `RUN_BOUNDED_MARKER` holds it while `run_bounded` runs, so that `ci/content-gate.sh`'s INT and TERM trap removes it. The gate's temporary files are made before `run_bounded`, so the trap removes all of them.
- **D14. The pull step names the pin as a literal.** `.github/workflows/amd64-install.yml` runs `docker pull containers.intersystems.com/...:2026.1-1.7.3`, and `tests/ci/workflow.test.sh` compares it with the Dockerfile's first `FROM` line, so a Dockerfile change that forgets the workflow fails the test.
- **D15. The script scans its own output.** Before the summary, `ci/host-timings.sh` copies what it printed into the instance and asks `SecretIn` whether the service password occurs in it (`output_scan=clean`), and exits 1 when it does.
- **D16. AC8's pinning read is the product's analyses, with OcuRush's starts as the diagnostic.** A fresh-stack run of `Test.Advance` (the first class of a batch) read one `runissueanalysis` POST only, the expiry one answered 400 (the product's refusal because the analysis was running), while the product held both analyses (`2|2`): `Advance.Analyze` starts an analysis only when the issue holds none (`latestAnalysis` empty), and the product's own minute task can start it first, so the number of OcuRush's POSTs of a day is 0 to 2 and the planned set of POST uids is itself racy. The test now asserts, for each of the day's two events, that its issue holds an analysis (the data API's `latestAnalysis` is set, or the read answers 500 while one runs a custom process) whoever started it, that OcuRush started none for another event, and none for another run, and it lists OcuRush's starts (ID, Method, Path, Status, Run, Day, EventUid, At) in the message. The product schema is read only through `OcuRush.Product.Dataset` (`Test.Boundary` forbids product SQL in a test).
- **D17. The host script's summary has a third result.** `result=ok` only when every number was measured and is within its limit, every gate run passed and every live trial read live weather with no fallback code; `result=over-limit (...)` for a number past its limit; `result=not-ok (...)` for a gate run that did not pass, a number nothing measured, or a trial whose reading was not live. The exit code stays 0 for any of them (the Planner reads the lines), as the matrix says. The script defines its functions only when it is sourced (`main` runs only when the file is executed), so that `tests/ci/host-timings.test.sh` runs `verdict`, `summary`, `gate_run`, `trial` and `scan_output` against canned inputs.
- **D18. The script ignores a second INT or TERM while it cleans up,** ends a child that ignores TERM with KILL before it waits for it, and counts the stub as started before `docker run` (a stub that was created but did not start is still removed).
- **D19. The cube-lock retry starts at 0.1 s and doubles (rework iteration 1, DW-205).** `OcuRush.Product.Cubes.RetryOnLock` paused a fixed `pauseSeconds` (2 s) after a lost lock; the callers (`SynchProductCubes`, `SynchIssueCube`, `BuildOwnCubes` through `Reset.SyncCubes`, `Reset.BuildDashboardCubes` and the installer) made 5 attempts, 8 s of pauses. A click that loses a lock paid 2 s of that. Choice: the pause after the first attempt is `LOCKSTEP` (0.1 s), each later pause doubles up to `LOCKPAUSE` (2 s), and `LOCKATTEMPTS` is 9, so the pauses are 0.1, 0.2, 0.4, 0.8, 1.6, 2, 2 and 2 s, 9.1 s in all against 8 s (the same total wait budget, slightly more). A caller that passes its own pause (the tests pass 0) gets that pause as the longest. `pauseSeconds` is `%Numeric`; `BuildProductCubes` and `BuildOwnCubes` read their defaults from the two parameters, so the reset's, the advance's and the installer's calls take them without a literal. Measured (platform facts M5): a ledger-cube lock held for 1.05, 1.5 and 2.5 s read a board sync of 3.06 s each with the 2 s pause and 1.16, 1.53 and 2.53 s with the new one (hold time plus about 0.1 s). The product's build waits 1 s for its lock before it reports error 20005, so a lock held past about 0.9 s still reads a click over 1 s; that is the product's wait. The trigger of the smoke's 2.4 s was not reproduced on a live product: one 2 s pause after a lost lock and a plain wait of about 2.3 s on a product cube lock held by the minute task (which this retry does not shorten) both fit it (inference either way; the product's sync waits up to 30 s for its lock before it reports error 20005, its build 1 s). The test forces the lost-lock case with `CubeTaskDouble`'s `locked-once` mode. DW-205 (the trigger) and DW-259 (the probe's missing attempt counts) are routed to Story 8.2c [Lead, 2026-12-14, after the rework re-review: wording follows platform facts M5 as the review corrected it].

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

Part A results of the implement stage (2026-12-13):
- Unit total: 803 before; declared 806 (`Test.CubeBuild` adds one and `Test.PlayThroughRun` two; Part B's `SeatRule`, `Routes` and `SeatHandover` additions are not built); measured 806 passed, 0 failed, in 9 batches on one fresh stack (`ocr-8-2b-f2`: 100, 94, 95, 93, 105, 96, 93, 95 and 35; `Test.Advance` and `Test.Boundary` in batch 1 and `Test.Clock` in batch 2 were run again after the review patches changed `Test.Advance` and `Test.PlayThroughRun`, and passed 56 of 56 and 26 of 26).
- Hermeticity: `SeatHandover SeatRule CubeBuild Advance PlayThroughRun Routes` 113 passed in that order on a fresh stack (`ocr-8-2b-h1`) and 113 passed in the reverse order on another (`ocr-8-2b-h2`).
- The product minute task's `UserName` on the stack is `_SYSTEM` (rows `_SYSTEM synch` 36), and the unit tests run as `irisowner` (rows `irisowner build` and `irisowner synch`), so `UnfinishedRows` filters by `$Username` and not by cube key.
- Skipped, Part B only: `e2e/motion.spec.js`, `e2e/frame.spec.js`, `e2e/seat-fixtures.spec.js`, `e2e/phases.spec.js`, `ci/demo-test.sh` (its new `/seat` probes and CSP), `TestOutOfRangeConfigValuesFallBackToTheirDefaults`, `TestTheFaviconIsServedAsSvg` and the hand-over timing of `SeatHandover`.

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
  mutation: (a) the `ci/stack.sh down` line of `cleanup()` removed -> `tests/ci/host-timings.test.sh` 3 red (the project-calls check, the trap check and the dynamic TERM check, which reads no `stack down`); and a TERM run of that copy (an export in the scratchpad, killed once the gate ran) exited 1 and left `ocr-host-timings-iris-1` and the project, which this stage then removed with `ci/stack.sh down ocr-host-timings`; (b) `-p 0.0.0.0:18080:18080` added to the stub's `docker run` -> "the stub is a docker run with no -p, --publish or -P" red. Both copies were restored (diff against the saved copy empty).
  mutation (review pass 1, the behavior tests of `tests/ci/host-timings.test.sh`, the script restored from a scratchpad copy each time): (c) the summary's gate-run check turned off (`true ||`) -> "the summary does not say ok for a gate run that did not pass ..." red (47 passed, 1 failed); (d) `verdict` made never to answer `no-sample` -> "a number at its limit is ok, past it over-limit, and none at all no-sample" and the same not-ok test red (46 passed, 2 failed).
- AC2: `TimeAdvance` without the timing part (`seconds` 0) → `Test.PlayThroughRun` red.
  mutation: `Set result.seconds = 0` in `TimeAdvance`, loaded into `ocr-8-2b-u1` from a scratchpad copy -> `Test.PlayThroughRun` `TestTimeAdvanceTimesOneDayWithoutTheDayChecks` red ("the advance took 0 s, not less than its call of .331 s"); the original loaded back, the file identical.
  mutation (review pass 1, loaded into `ocr-8-2b-u3` from scratchpad copies, original loaded back each time, `Test.PlayThroughRun` 4 passed): (a) `result.day` set to 2 -> `TestTimeAdvanceTimesOneDayWithoutTheDayChecks` red on "the result is for day 1"; (b) the kinds query reads `Status` instead of `Kind` -> the same test red on "the result names them in the scenes' order"; (c) the two marks of the engine-log query swapped -> `TestTimeAdvanceFollowsTheStoredLiveModeAndReportsAFallback` red on "the log holds the advance's weather-fallback row: []".
- AC3: the pull step removed → `workflow.test.sh` `steps_match` red.
  mutation: the step "Pull the base image" removed from the workflow -> `tests/ci/workflow.test.sh` "the steps are checkout, df, the runner's CPUs, the pull of the Dockerfile's pin, ..." red and "the step Pull the base image runs docker pull on exactly the Dockerfile's pin" red (40 passed, 2 failed); restored from the scratchpad copy.
- AC4: the section's 1.018 s figure removed → no test. AC4 is a documentation AC, checked by review.
  mutation: none by design (a documentation AC); `tests/ci/platform-facts.test.sh` passes (7 passed) with the new section outside the tracker section.
- AC5: the `unapplied_later` refusal removed → the later-effect case red. The trap removed → the TERM case red (0 DELETEs).
  mutation: (a) the refusal block of `ci/content-gate.sh` turned off (`if false && ...`) -> `tests/ci/content-gate.test.sh` "a passing report whose later list holds an effect applied in no game is refused ..." red (85 passed, 1 failed); (b) `trap 'on_signal 143' TERM` removed -> "a TERM during the play-through ends the gate with exit 143 ..." red (the script ends by the default TERM status 143 with no DELETE sent, and the shim's `sleep 37` is left running, which this stage then ended by its pid). Restored from the scratchpad copy, `diff` empty, 86 passed.
- AC6: `Installer.SEASONS` `local:rush-week` → `local:fixture-3day` → `dashboard.spec.js` red.
  mutation: `Installer.SEASONS` `local:rush-week` made `local:fixture-3day`, `OCR_STACK_PROFILE=local ci/e2e.sh browser e2e/dashboard.spec.js` on a fresh stack -> the first test red at "the season the local install ships" (Expected "rush-week", Received "fixture-3day"); restored from the scratchpad copy, `git status` shows no change to the Installer.
- AC7: `UnfinishedRows` made to return 0 → the double assertion red.
  mutation: `UnfinishedRows` made to `Return 0`, loaded into `ocr-8-2b-u1` -> `Test.CubeBuild` `TestTheRealSyncTasksFinishEveryEventRowTheyWrite` red on "the helper reports the double's one unfinished synch row" (11 passed, 1 failed); the original loaded back.
- AC8: the `humidity` analysis start skipped (`Analyze` returns early for that kind) → `Test.Advance` red, naming the missing uid.
  mutation: `Advance.Analyze` made to return early for the kind `humidity`, loaded into `ocr-8-2b-f2` from a scratchpad copy -> `Test.Advance` `TestAnAdvanceRaisesTheDaysIssue` red on "the issue of each of the day's two events holds an analysis ..." (its message listing the one OcuRush start row) and on "two issues and their analyses" (34 passed, 3 failed: two more tests of the class red as well); the original loaded back, 37 passed. The first form of the assertion (the set of POST uids) was red on the same mutation and was replaced after it failed on a fresh stack (D16).
- AC9: `apply()` ignoring `paused` → `motion.spec.js` pause test red.
- AC10: `HandOver` back to `Take()` → `Test.SeatHandover` red (the duration).
- AC11: the title line removed → the `seat-fixtures.spec.js` cue test red.
- AC12: the seat location's `limit_req` removed → `demo.test.sh` and `demo-test.sh` red.
- AC13: `Whole` returning the stored value → `Test.SeatRule` red.
- AC14: `img-src 'self' data:` put back → `Test.Routes` and `phases.spec.js` red.
- AC15: a `src/OcuRush` change with the old reports → `ci/gate.sh content` red on the engine hash.
  mutation: one line feed appended to `src/OcuRush/Engine/Weather.cls` -> `ci/gate.sh content` red for both seasons ("the report's engine hash ... is not the source's ..."); restored from the scratchpad copy, `PASS content` again.
- AC9 to AC14: not run here; they moved to Story 8.2c.

QA pass (2026-12-13, Part A only; stacks `ocr-8-2b-qa-*`, each removed by its starter; no ObjectScript class was added or changed, so the declared unit total stays 806):
- Files changed (QA): `tests/ci/host-timings.test.sh` (QA) -- 48 checks became 51: a second TERM while the cleanup removes the stack is ignored (the shim's `ci/stack.sh down` takes 2 s with `SHIM_DOWN_SLOW`; the removal finishes, the report file is put back, the scratch folder is gone, exit 143) with its broken copy (the cleanup without `trap '' INT TERM`), and the output scan refuses a printed line that holds a dummy secret (exit 1, the line never printed) and passes the same lines without it. `term_during_the_install` now writes the report file it asserts on before it starts. No other file was changed.
- Runs on the tree: `Test.Advance` on three fresh stacks, each first in its run: 37 of 37 (`ocr-8-2b-qa-u1`), 37 of 37 as the first class of the forward order on a fresh stack, 37 of 37 alone on a third fresh stack. Hermeticity: `Advance CubeBuild PlayThroughRun` 53 of 53 on a fresh stack, `PlayThroughRun CubeBuild Advance` 53 of 53 on another. Shell suites: `host-timings` 51, `content-gate` 86, `gate` 8, `workflow` 42, `demo` 28, `web` 23, `repo` 50, `platform-facts` 7 passed. `OCR_STORY_KEY=8-2b-qa OCR_STACK_PROFILE=local bash ci/e2e.sh browser e2e/dashboard.spec.js`: 2 passed. `ci/gate.sh content`: PASS. The class mutations were loaded into `ocr-8-2b-qa-u1` from scratchpad copies and the original loaded back; the file mutations were made on the tree, then restored with `cp` from a scratchpad copy or `git checkout --`, and `git status --short` then showed only the QA test file above and this spec.
- Checks of the stage's evidence: `tests/ci/platform-facts.test.sh` passes (7) and the section "Timings on slower CPUs (measured, Story 8.2b)" states M1 to M3 with their methods, the 1.018 s click and its line-up with this Mac's 0.35 to 0.5 CPU quota (AC4). The TERM case of `tests/ci/content-gate.test.sh` asserts exactly one DELETE with the token, no copy, an end under 10 s and no leftover `sleep 37`; `ci/gate.sh content`'s words are pinned unchanged by `tests/ci/content-gate.test.sh` (its `content_suite_*` cases, on copies of `gate.sh`; `tests/ci/gate.test.sh` runs no content suite) (AC5). The real-calls half of `TestTheRealSyncTasksFinishEveryEventRowTheyWrite` can fail (see AC7 below).
- QA mutations (each red observed, then reverted, the tree as before):
  mutation (QA, AC1, review group c): `trap '' INT TERM` removed from `cleanup()` of `ci/host-timings.sh` -> `tests/ci/host-timings.test.sh` "a second TERM while the cleanup removes the stack is ignored ..." red (the removal finished, but the report file and the scratch folder were left) and its broken-copy check red (49 passed, 2 failed).
  mutation (QA, AC1, review group a): the live-reading note of `summary()` turned off (`true`) -> "the summary does not say ok for a gate run that did not pass, a trial whose reading was not live, or a number nothing measured" red (50 passed, 1 failed).
  mutation (QA, AC1, the output scan): `scan_output` copies `$TMP/none` in place of the printed lines -> "the output scan refuses a printed line that holds the secret (a dummy value) ..." red (50 passed, 1 failed).
  mutation (QA, AC2, review group d): `TimeAdvance`'s kinds query `ORDER BY ID DESC` -> `Test.PlayThroughRun` `TestTimeAdvanceTimesOneDayWithoutTheDayChecks` red on "and the result names them in the scenes' order" (3 passed, 1 failed).
  mutation (QA, AC2, review group e): `Set result.fallback = ""` in `TimeAdvance` -> `TestTimeAdvanceFollowsTheStoredLiveModeAndReportsAFallback` red on "the reading's mode and fallback code" (3 passed, 1 failed).
  mutation (QA, AC3): the pull step's tag `2026.1-1.7.3` -> `2026.1-1.7.4` in `.github/workflows/amd64-install.yml` -> `tests/ci/workflow.test.sh` "the step Pull the base image runs docker pull on exactly the Dockerfile's pin" red, and the step-list check red (40 passed, 2 failed).
  mutation (QA, AC5): `stop_children` of `ci/content-gate.sh` made to return at once -> "a TERM during the play-through ends the gate with exit 143 ... no child left running" red (the shim's `sleep 37` stayed; 85 passed, 1 failed).
  mutation (QA, AC6): `tests/contract/state-shape.json` requires one more key (`noSuchKey`) -> `dashboard.spec.js` red on "state answers that do not fit the shape" (1 failed, 1 passed); restored with `git checkout --`.
  mutation (QA, AC7): `after` read before the call in `TestTheRealSyncTasksFinishEveryEventRowTheyWrite` (an empty window) -> red on "SynchProductCubes left at least one synch row ...", the same for `SynchIssueCube` and `BuildProductCubes` (11 passed, 1 failed); and `UnfinishedRows` reading `FinishTime IS NOT NULL` -> the same test red (11 passed, 1 failed).
  mutation (QA, AC8): `Advance.Analyze` also starts an analysis for a foreign event (`OCR-STRAY-D1-expiry-9`) of the same issue -> `Test.Advance` `TestAnAdvanceRaisesTheDaysIssue` red on "OcuRush started no analysis for an event other than the day's two" (its message listing the stray row; 36 passed, 1 failed).
  mutation (QA, AC15): `content/rush-week/playthrough.json` with `timings.advanceToReady.max` 4.1 -> `ci/gate.sh content` FAIL ("the report's timing advanceToReady reached 4.1 s, past its limit of 4 s"); restored with `git checkout --`.
  mutations_demonstrated=12 (AC4 has none by design).

Code review (2026-12-13, first full review): mutations on the tests this review added or changed (each red observed, then reverted from a scratchpad copy; the tree as before):
  mutation (CR, AC1, the report check): `gate_run`'s `secret_in` check of the run's report turned off (`true ||`) -> `tests/ci/host-timings.test.sh` "a gate run whose report the instance did not find clean prints nothing of the report ..." red (59 passed, 1 failed).
  mutation (CR, AC1, the other-IRIS check without the base image): the product-label branch of `other_iris` made a no-op -> "when the host does not hold the Dockerfile's image, a running container whose image carries InterSystems' product label makes the script refuse" red (59 passed, 1 failed).
  mutation (CR, AC1, the in-session guard): `engine_rows`' `'If ok=0 Write t'` made `'Write t'` -> "the instance session writes engine-log rows and a trial's result only when SecretIn answered 0 ..." red (59 passed, 1 failed).
  mutation (CR, AC1): a gate run counted as passed without `[ "$rc" -eq 0 ]` -> "a gate run whose report passes but whose gate exited non-zero is not counted as passed" red; `STUB_STARTED=1` removed from before `docker run` -> "a stub whose start fails is still removed by the cleanup" red; `rm -rf "$TMP"` of `cleanup` made a no-op -> "a second TERM while the cleanup removes the stack is ignored ..." red (each 59 passed, 1 failed).
  mutation (CR, AC5, the TERM case made hermetic): `stop_children` returning at once -> the TERM case red, naming the six processes left, and none left after the suite (85 passed, 1 failed); the `run_bounded` watchdog double-forked out of the gate's tree -> the TERM case red on its `sleep 431` (85 passed, 1 failed), while the case as QA left it passed 86 of 86 under the same mutation.
  Runs: `ci/gate.sh shell` PASS (`host-timings` 60, `content-gate` 86, `platform-facts` 7, `repo` 50 among them); `ci/gate.sh content` and `ci/gate.sh paths` PASS; `Test.CubeBuild` 12 of 12 on a fresh `ocr-8-2bcr-u1`; `OCR_STORY_KEY=8-2bcr OCR_STACK_PROFILE=local bash ci/e2e.sh browser e2e/dashboard.spec.js` 2 of 2; `secret_in` against the `ocr-8-2bcr-u1` instance: a clean text 0, an empty file -1, no container -1. No class outside `OcuRush.Test` changed, so the engine hash and both reports stand; the declared unit total stays 806. Both stacks were removed.

Rework iteration 1 (the [Smoke] item; DW-205 reopened; stacks `ocr-8-2b-rw1` (local, 2 CPUs), `ocr-8-2b-u1` and `ocr-8-2b-f1` (test), each removed by its starter): the retry is changed in `OcuRush.Product.Cubes` (D19) and pinned by three new tests in `Test.CubeBuild` (`TestALockLostAtOnceOnTheBoardsProductSyncIsRetriedAfterAShortPause`, with a `locked-once` mode in `Test.CubeTaskDouble` and the issue-cube task swapped in `Test.GatewayDouble`; `TestALockLostOnTheBoardsLedgerBuildIsRetriedAfterAShortPause`, which holds the real ledger cube lock with `Test.SynchDouble`; `TestTheRetryPausesDoubleUpToTheCap`, added by the review pass, pins the doubling and the cap); `Test.Clock` lists the timing helper and the schedule test. The declared unit total is 809 (806 and the three new tests).
- Measurement and method: `docs/handoff/platform-facts.md` M5. The unit runs on the fresh `test` stack `ocr-8-2b-f1`, one class per call: `CubeBuild` 14 of 14, `Clock` 3, `Boundary` 19, `Advance` 37, `Reset` 29, `BoardClose` 6, `BoardBound` 1, `BoardContract` 2, `BoardRoles` 2, `BoardRule` 4, `BoardScene` 2, `PlayThroughRun` 4, `Kit` 23, `CustomObjects` 16, `ProductMemberMap` 2, `Installer` 20, `Dashboard` 10 (all passed, none failed), and `PlayThroughRun Reset CubeBuild Advance` in one session 84 of 84. No test class `Turn*` exists (only `TurnHandOverDouble`). `tests/ci/platform-facts.test.sh` 7 passed, `tests/ci/repo.test.sh` 50 passed.
- Gate runs on the final tree (the engine hash changed with `Cubes`, `Reset` and `Installer`; both reports now carry engine hash `c6c38632ddc1c2e23c6b49eefd861f070324ebf0d30c02481be529291b41b3c9`): Rush Week three times running on one fresh `local` stack with 2 CPUs (`ocr-8-2b-rw3`, host load about 4 to 6), all passed first time: advance maxima 1.938, 2.304 and 2.013 s, click maxima 0.312, 0.251 and 0.250 s, reset maxima 0.511, 0.473 and 0.468 s; `fixture-3day` on a fresh `test` stack (`ocr-8-2b-cg2`): advance 1.989 s, click 0.256 s, reset 0.331 s, passed first time; `bash ci/gate.sh content` PASS. Blob hashes of the regenerated reports: `content/fixture-3day/playthrough.json` e910e7886dceee2800e731ed8cf5df95f65cbc56, `content/rush-week/playthrough.json` 896a425bd8351b1154cb5fd1c5115aec33113cb8. The click maxima never met a lost lock, so these runs show no regression, not the fix (see D19 and `deferred:`).
  mutation (rework 1, the retry's first pause, loaded into `ocr-8-2b-u1` from a scratchpad copy of `Cubes.cls`, the original loaded back, the tree untouched): `Parameter LOCKSTEP = 0.1` made `2` -> `Test.CubeBuild` `TestALockLostAtOnceOnTheBoardsProductSyncIsRetriedAfterAShortPause` red on "SynchProductCubes took under 1 second: 2.010929" and "SynchIssueCube took under 1 second: 2.002711", and `TestALockLostOnTheBoardsLedgerBuildIsRetriedAfterAShortPause` red on "the sync took under 2 seconds ...: 3.051246" (12 passed, 2 failed); with the change in place 14 of 14. The ledger test's bound was later widened from 2 to 2.5 s; the same mutation against the 2.5 s bound is the next line.
  mutation (code review, rework re-review 1, the [Smoke] item's pin (3) against the committed bounds, a scratchpad copy of `Cubes.cls` loaded into `ocr-8-2bcr-m1` (`test` profile, 2 CPUs), the original loaded back, the tree untouched): `Parameter LOCKSTEP = 0.1` made `2` -> `TestALockLostOnTheBoardsLedgerBuildIsRetriedAfterAShortPause` red on "the sync took under 2.5 seconds, the product's 1 second wait and a short pause: 3.057101" and `TestALockLostAtOnceOnTheBoardsProductSyncIsRetriedAfterAShortPause` red on 2.001986 and 2.002067; with the original loaded back, 1.152232 and 0.102 s, green.
  mutation (code review, rework re-review 1, the product-sync test's bound tightened from 1 s to 0.5 s, same stack and method): `Parameter LOCKSTEP = 0.1` made `0.5` -> `TestALockLostAtOnceOnTheBoardsProductSyncIsRetriedAfterAShortPause` red on "SynchProductCubes took under half a second: .510246" and "SynchIssueCube took under half a second: .504531"; with the original loaded back, .102092 and .10771, green.
  hermeticity (code review, rework re-review 1, `Test.SynchDouble`'s release rule, same stack): with the holder's poll slowed from 0.1 to 0.5 s in a scratchpad copy (a holder that a loaded host leaves waiting past the retry's 0.1 s pause), the ledger test went red twice under the old rule (more than one lost row; 3.770371 and 3.764264 s) and passed twice under the new one (one lost row; 1.445112 and 1.435928 s). With the committed 0.1 s poll: `Test.CubeBuild` 15 of 15 on `ocr-8-2bcr-m1` before and after the patched test classes were loaded, and on a fresh `ocr-8-2bcr-m2` built from the patched tree (`TestInstallStopsWhileACubeStaysLocked` 46.1 s with its nine rebuilds, its hold raised from 120 to 300 s), `CustomObjects` 16, `Boundary` 19, `Clock` 3; `tests/ci/platform-facts.test.sh` 7, `tests/ci/repo.test.sh` 50, `ci/gate.sh content` and `paths` PASS (only `OcuRush.Test` classes changed, so the engine hash and both reports stand). Both stacks were removed.
  mutation (rework 1, the retry's schedule, review pass, a scratchpad copy of `Cubes.cls` loaded into `ocr-8-2b-rw2`, the original loaded back, the tree untouched): `Set tPause = tPause * 2` made `Set tPause = tPause` -> `Test.CubeBuild` `TestTheRetryPausesDoubleUpToTheCap` red on "the pauses doubled: at least 0.65 seconds in all: .420892" (14 passed, 1 failed); `Hang $Select(tPause < pauseSeconds: tPause, 1: pauseSeconds)` made `Hang tPause` -> the same test red on "the pauses stopped at the cap: under 1.4 seconds in all: 1.52282"; with the change in place 15 of 15 and `Test.Clock` 3 of 3.

## Auto Run Result

Status: done
Blocking condition: none

**Summary (Part A only; Part B and the second-browser question belong to Story 8.2c and U-160 and were not touched).** `ci/host-timings.sh` and its tests, a pull step in the amd64 workflow, `PlayThrough.TimeAdvance`, the DW-212 explanation in the platform facts, the content gate's refusal of an unapplied later effect and its signal trap, the season and shape pins in `dashboard.spec.js`, the finish-time test of the real cube tasks, and the `Test.Advance` assertion (DW-252; its root cause is named in D16: the product's minute task can start an analysis before OcuRush's phase 2 does, so OcuRush's POST count is 0 to 2). The handoff note has the new section for the Planner; both reports were regenerated on the final tree.

**Files changed.**
- `ci/host-timings.sh` (new): the Planner's one script; own project `ocr-host-timings`, stub in the stack's network namespace, trap on EXIT, INT and TERM, `summary:` with `ok`, `over-limit` or `not-ok`.
- `tests/ci/host-timings.test.sh` (new): 48 checks (static, each against a broken copy; dynamic with a docker shim; behavior of the measuring functions on canned inputs).
- `src/OcuRush/Engine/PlayThrough.cls`: `TimeAdvance`, `TimeDay` (shared with `PlayDay`), `AwaitForecast`.
- `ci/content-gate.sh`, `ci/playthrough-report.sh`, `ci/gate.sh`, `ci/bounded.sh`: DW-225 (`unapplied_later`, the refusal, the INT and TERM trap); `tests/ci/content-gate.test.sh` (two cases).
- `.github/workflows/amd64-install.yml`, `tests/ci/workflow.test.sh`: the "Pull the base image" step and its checks.
- `tests/e2e/dashboard.spec.js`: DW-227. `src/OcuRush/Test/CubeBuild.cls`: DW-228. `src/OcuRush/Test/Advance.cls`: DW-252. `src/OcuRush/Test/PlayThroughRun.cls`: three `TimeAdvance` tests.
- `docs/handoff/demo-deploy.md`, `docs/handoff/platform-facts.md`: the new sections. `content/fixture-3day/playthrough.json`, `content/rush-week/playthrough.json`: regenerated.

**Review.** Four layers, 41 findings (high 0, medium 8, low 31, false 2); all 8 medium findings (5 root-cause groups) and 11 low findings (8 groups) patched, the rest rejected with reasons (see the triage log); one item deferred (D11, task text against AD-1 exception (i), for the lead). Follow-up review recommended: `true`. Patched counts by group: high 0, medium 5 (summary verdict, behavior tests of the script, second signal, `TimeAdvance` kinds, `TimeAdvance` live path), low 8. Unverified risks named: the reworked `Test.Advance` basis (D16) passed 4 times in its final form (twice on one stack, once on each hermeticity stack) but was written after a flake; the new summary and signal code of `ci/host-timings.sh` has run once for real since the patch (rc 0 and a TERM run, rc 143), not on an amd64 host.

**Verification performed (final tree).**
- Unit total: 803 before; declared 806; measured 806 passed, 0 failed, in 9 batches on one fresh stack (with the three re-runs named under Verification).
- Hermeticity: 113 of 113 forward and 113 of 113 reversed on two fresh stacks.
- `tests/ci`: `host-timings` 48, `content-gate` 86, `gate` 8, `workflow` 42, `demo` 28, `web` 23, `repo` 50, `platform-facts` 7 passed; `ci/gate.sh shell` PASS (all suites), `ci/gate.sh paths` PASS with no `ocr-*` stack up; `ci/gate.sh content` PASS first time.
- `OCR_STORY_KEY=8-2b bash ci/gate.sh browser`: PASS (210 passed, 2 skipped; then `dashboard.spec.js` on a `local` stack, 2 passed); `ci/e2e.sh contract`: 37 passed.
- Host script from an export of the working tree with no `.git` folder (made with `tar`, in the scratchpad): `OCR_HOST_ALLOW_OTHER_IRIS=1 OCR_HOST_RUNS=1 OCR_HOST_LIVE=2 bash ci/host-timings.sh`: rc 0 in 167 s (elapsed_seconds=162), `pull_seconds=1` (the image was already here), `install_seconds=70`, `image_size_mb=6869`, gate advance max 2.012 s, click max 0.271 s, reset max 0.377 s, live advances 2.998 and 2.58 s, `live_reading_trials=2 of 2`, `three_kind_trials=2 of 2`, `output_scan=clean`, `summary: result=ok`, `elapsed_seconds=162`; no `ocr-host-timings` project, container, network, volume or stub left. A TERM sent 20 s after the install line (during the gate run), from the clone: rc 143, the same removals, `content/rush-week/playthrough.json` and `git status --short` unchanged. The default run (3 gate runs, 5 trials), made on the tree before the review patches: rc 0 in 348 s, install 74 s, five of five three-kind trials.
- Content gates on fresh stacks, both passed first time: `fixture-3day` (test profile) advance 2.028 s, click 0.292 s, reset 0.335 s; `rush-week` (local profile, 2 CPUs) advance 1.998 s, click 0.278 s, reset 0.454 s. `ci/install-test.sh`: `elapsed=67`.
- Mutations: each AC's line is under Verification (AC1, AC2, AC8 refreshed after the patches).

**Part B items skipped (Story 8.2c):** `e2e/motion.spec.js`, `e2e/frame.spec.js`, `e2e/seat-fixtures.spec.js` and `e2e/phases.spec.js` as targeted Part B runs (the browser gate ran the specs that exist), the `/seat` probes and the CSP string of `ci/demo-test.sh` (the script was not run), the CSP string change, `TestOutOfRangeConfigValuesFallBackToTheirDefaults`, `TestTheFaviconIsServedAsSvg`, and the hand-over timing in `SeatHandover`.

**Residual risks and notes for the lead.**
- D11: the spec's task says `TimeAdvance` withholds its `log` through `Gateway.SecretIn`; AD-1's exception (i) and `Test.Boundary` forbid that call outside `OcuRush.Test`, so the script withholds in its instance session before it prints (`deferred:`; the lead decides whether to amend the task text or the exception).
- Rule 21: the handoff subagent made one read-only `iris_doc_list` call with no `server`, which reached the default MCP profile; every other IRIS MCP call named `ocurush-slot-a` and `SC`. Nothing was written to that instance.
- The review's two `Test.Boundary` and `Test.Clock` findings on the new tests show that tests may neither read product SQL nor the clock; the live-path test therefore does not assert how long `AwaitForecast` waited.
- Every stack this run started (`ocr-8-2b-u1` to `u3`, `f1`, `f2`, `h1`, `h2`, `cg`, `rw`, `browser`, `ocr-host-timings`) was removed by its starter; no `ocr-*` container, network or volume was left.

**Rework iteration 1 (the [Smoke] item; this pass only).**
Status: done
Blocking condition: none

- **Measurement** (`docs/handoff/platform-facts.md` M5; stack `ocr-8-2b-rw1`, `local` profile, 2 CPUs, host load 7.5 to 9): with the ledger cube's lock held for 1.05, 1.5 and 2.5 s, the board's sync (`Reset.SyncCubes`, ledger build, attempt 2) read 3.06 s each time with the 2 s pause and 1.16, 1.53 and 2.53 s with the new retry. The product's build waits 1 s for its lock before it reports error 20005, so a lock held past about 0.9 s still reads a click over 1 s. The product's minute task, started at 31 offsets and then 300 random ones beside `Board.Close`, never overlapped a lost lock, and one gate run made 191 `RetryOnLock` calls, all first-attempt successes. The smoke's 2.399 s `Board.Close` (one 2 s pause and about 0.4 s of work) fits a lost lock the product reports at once; that trigger was not reproduced on a live product (`deferred:`).
- **Fix** (D19): `OcuRush.Product.Cubes.RetryOnLock` pauses 0.1 s after the first lost lock and doubles up to the caller's longest pause (2 s), over 9 attempts (9.1 s in all against 8 s); the new parameters `LOCKATTEMPTS`, `LOCKPAUSE` and `LOCKSTEP` are read by `SynchProductCubes`, `SynchIssueCube`, `BuildProductCubes` and `BuildOwnCubes`, so `Reset.SyncCubes`, `Reset.BuildDashboardCubes` and `Installer.StepLateCubes` take them. No pool, poll period, schedule or queue of a product item, and no AD-17 number, changed.
- **Tests and observed red** (`Test.CubeBuild`, 15 of 15; mutations under Verification): `TestALockLostAtOnceOnTheBoardsProductSyncIsRetriedAfterAShortPause` and `TestALockLostOnTheBoardsLedgerBuildIsRetriedAfterAShortPause` red with the first pause set back to 2 s (2.011, 2.003 and 3.051 s); `TestTheRetryPausesDoubleUpToTheCap` red with the doubling removed (0.42 s) and with the cap removed (1.52 s).
- **Unit classes run** (one per call, fresh `test` stacks `ocr-8-2b-f1` and `ocr-8-2b-rw2`, all passed, none failed): `CubeBuild` 15, `Clock` 3, `Boundary` 19, `Advance` 37, `Reset` 29, `BoardClose` 6, `BoardBound` 1, `BoardContract` 2, `BoardRoles` 2, `BoardRule` 4, `BoardScene` 2, `PlayThroughRun` 4, `Kit` 23, `CustomObjects` 16, `ProductMemberMap` 2, `Installer` 20, `Dashboard` 10. No `Turn*` test class exists. The declared unit total is 809. `Boundary`, `Advance`, `Reset` and the other classes were run before the review pass's test additions (which touch only `CubeBuild` and `Clock`).
- **Gate runs on the final tree**: Rush Week three times on one fresh `local` 2-CPU stack, all passed first time (advance maxima 1.938, 2.304, 2.013 s; click maxima 0.312, 0.251, 0.250 s; reset maxima 0.511, 0.473, 0.468 s); `fixture-3day` on a fresh `test` stack (advance 1.989 s, click 0.256 s, reset 0.331 s); `ci/gate.sh content` PASS. Regenerated reports (blob hashes): `content/fixture-3day/playthrough.json` e910e7886dceee2800e731ed8cf5df95f65cbc56, `content/rush-week/playthrough.json` 896a425bd8351b1154cb5fd1c5115aec33113cb8; engine hash `c6c38632ddc1c2e23c6b49eefd861f070324ebf0d30c02481be529291b41b3c9` in both.
- **Review** (four layers, 29 findings: high 0, medium 2, low 16, false 4, maybe-false 7): patched, the unpinned retry schedule (new test and two mutations) and the ledger test's tight bound (2 s widened to 2.5 s); deferred, the unreproduced live trigger (already in `deferred:`, reopen_if a click over 1 s whose probe puts the time in `Board.Close`); the remaining rows are rejected with reasons in the triage log. Follow-up review recommended: `false` (follow-up pass; no high was patched).
- **Residual risks**: a ledger-cube lock held past about 0.9 s by another process still reads a click over 1 s (the product's own 1 s wait); the three gate runs met no lost lock, so they show no regression and do not demonstrate the fix. A 9-attempt retry that never clears costs about 18 s on one call against about 13 s before.
- Protocol notes: the handoff subagent sent two unit-test calls in one message once (both passed). Every `ocr-*` stack this pass started (`rw1`, `u1`, `f1`, `rw2`, `rw3`, `cg2`) was removed by its starter; none is left.
