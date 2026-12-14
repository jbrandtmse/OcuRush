---
title: "Story 8.2c: The page's motion and the public demo's edges are hardened"
type: 'feature'
created: '2026-12-14'
status: 'done'
baseline_revision: 'af80f2ad20a3fd2f5f81babcf7fecd536ae2e35d'
baseline_commit: 'af80f2ad20a3fd2f5f81babcf7fecd536ae2e35d'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-8-context.md'
  - '{project-root}/docs/handoff/demo-deploy.md'
  - '{project-root}/docs/handoff/platform-facts.md'
warnings: [oversized, multiple-goals]
deferred: []
---

<intent-contract>

## Intent

**Problem:** The snow and the string-light twinkle loop with no control to pause them (DW-173, WCAG 2.2.2 level A). The public demo has five open edges (Epic 4 retro item 38): a handover waits up to 5 s for a busy turn, a queued tab seated while hidden gets no cue, `/seat` has no per-address limit, config values are used unchecked, and the favicon is a `data:` URL that keeps `img-src 'self' data:` in the CSP. The proxy sample answers 404 at `/`, which the teaser's end card names (DW-263). The click probe cannot tell a lock wait in `Board.Close` from a retry pause (DW-259, DW-205, DW-258). The `Loader` class doc claims more than `CheckDays` checks (DW-262). The hosted install and click numbers since the pull step, and the demo host's numbers, are not yet written down (DW-206, DW-212, DW-213, DW-222).

**Approach:** Build Part B of the 8.2b spec, re-checked against this tree, plus a root redirect in the proxy sample, three sync fields in the click probe, the `Loader` doc fix and the hosted facts readable now. Regenerate both play-through reports once, on the final tree. The demo host's numbers are a recording task for the lead (L1), done when the Contest Planner's `ci/host-timings.sh` run arrives. Nothing waits on that run.

## Boundaries & Constraints

**Always:**
- AD-17's numbers stay: advance 2 s and 4 s, click 0.5 s and 1 s, reset 1 s and 2 s, install 180 s after the pull. No click or advance is excluded, and no gate is made more tolerant. Never change a pool, a poll period, the queue, `maxScenesPerDay` or any limit.
- With `prefers-reduced-motion: reduce` the page behaves as today: no snow, no twinkle, no fades, and no frame requests (AD-11).
- New visitor-facing words are exactly W1, W1b and W2. Other new public text (docs, comments, the nginx sample) follows Design Notes "Decided in-stage (veto window)". Use plain US English. Name no other project.
- AD-13 holds: the proxy forwards only `/ocurush/`, and the root redirect forwards nothing. `OcuRushPlayer` is unchanged.
- The page keeps the season result after the seat ends (U-150).
- Stacks are named `ocr-8-2c-*`, at most two `ocr-*` at once, and each starter removes its own. The dev slot (`c50-rush-a`, MCP `ocurush-slot-a`, namespace `SC`) is only for loading and compiling. Rule 22 applies: no `rm` on a computed path.

**Never:**
- No second Playwright browser engine (U-160: Chromium only). No Firefox or WebKit download.
- Never touch the live demo or its host. Never deploy, push or run a hosted CI run.
- Never amend the spine or AD-17. Never redo 8.2b's or 8.3's work.
- Never paste InterSystems reference source.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|---|---|---|---|
| Pause | Motion allowed. Press `#motion` (W1) | No new frame request, the snow canvas cleared, no running animation, `data-motion` absent. The button reads W1b | |
| Resume | Paused. Press `#motion` (W1b) | `data-motion="on"`, frames requested again, bulbs animate. The button reads W1 | |
| Reduced | `prefers-reduced-motion: reduce`, at load or mid-run | `#motion` hidden and nothing moves, as today. When the preference allows motion again, the button shows and the paused flag holds | No script: the button stays `hidden` |
| Hidden cue | A hidden tab's status changes to `seated` from any other status | `document.title` is W2. It goes back to the loaded title on `visibilitychange` to visible | A visible tab's title never changes |
| Handover, turn busy | Another process holds the turn, and a request finds a handover due | Answers in under 1 s: a give-up 200 `none`, a waiter's read the queue view, a join a queued place. The next request after the turn is free does the handover | |
| `/seat` flood | Over 5 quick `POST`/`DELETE` `/ocurush/api/seat` from one address through the proxy, in any letter case | The excess answers 429. Another address still gets 200. `GET /state` is never limited | The page shows `networkAction` and Join, and a press a second later succeeds |
| Root | `GET /` through the proxy | 301 with `Location` ending `/ocurush/`. `/index.html` and other paths still answer 404 | |
| Bad config | A stored numeric config value that is out of range, not a whole number, or empty | Its accessor returns the class default (D6 ranges). An in-range value is returned as stored | No log row |
| Favicon | `GET /ocurush/favicon.svg` | 200 `image/svg+xml`. Every `/ocurush` answer carries `Content-Security-Policy: default-src 'self'` | |
| Probe | A play-through click whose applied read made the day's board | The click probe holds `synchAttempts`, `buildAttempts` (each at least 1) and `lockRows` (0 or more) | A read that made no board holds "" in all three |

</intent-contract>

## Code Map

**Page**
- `web/index.html:6-7` -- `<title>OcuRush</title>` and `<link rel="icon" href="data:,">`. Header :18-22: `h1`, `#new-game` (`hidden`, words set by `main.js:386`), `#seat`. The new button goes last in the header, after `#seat` (D8).
- `web/js/motion.js` -- the one motion module (AD-11):
  - `reduced` :27 follows only the change event (:174-177);
  - `frame` :134-139 returns while reduced;
  - `start` :141-153, `stop` :155-161 (it clears the canvas);
  - `apply` :164-172 is the single on/off switch.
  - It imports nothing. `view.js` imports nothing, so `import { WORDS } from './view.js'` adds no cycle.
- `web/theme/motion.css` -- every rule sits under `:root[data-motion="on"]`, so removing the attribute stops the twinkle (:26-40), the lift and the fades.
- `web/js/view.js:6-86` -- `WORDS` (no digits, `web.test.sh`). `TEASER` sits outside it (:108).
- `web/js/main.js`:
  - `takeSeat` :64-79 is the only place the status becomes `seated`;
  - `hiddenSeated` :52;
  - the `visibilitychange` handler :369-373 returns early unless seated;
  - the click handler :341-366 ignores an unknown `data-key`.
  - A hidden queued tab keeps reading every 5 s (`seat-fixtures.spec.js:97`), so it learns of its seat.
- `web/theme/frame.css:82-88` -- the header is a wrapping flex row. Its `button` rules style any header button.
- `tests/ci/web.test.sh`:
  - the `https?://` scan :181 allows one line of `js/art.js` only. A standalone SVG needs `xmlns="http://www.w3.org/2000/svg"`, so `favicon.svg` needs its own exact allowance, and :512 already proves `index.html` with that text is flagged.
  - Literal colors are banned outside `tokens.css`, SVG fill attributes included.
  - `art_is_listed` :523-545.
- `tests/e2e/support.js:244` (`R1`) -- `phases.spec.js:28-41` asserts `WORDS` equals `R1` minus `noscript`, and :40 pins the icon line. `emulateVisibility` and `setVisibility` are at :209-223.
- `tests/e2e/frame.spec.js`:
  - `TEXT_KINDS` :235-287 must equal the roles the contrast states show. Those states run with motion allowed, so `button[motion]` appears;
  - the focus list :421 (motion on);
  - the reduced-motion list :473;
  - the no-script test :72-84.
- `tests/e2e/motion.spec.js` -- `watchFrames` :12; the reduced block :48; the allowed block :74 (control :77, mid-run change :144).
- `tests/e2e/seat-fixtures.spec.js` -- `openClock(page, plan, rendered, visibility)` :25; the hidden queued read :97-110; the Tab test at :123 expects `#seat button` first, which places the new button after `#seat`.
- Keyboard order pins: `phases.spec.js:444` and `season.spec.js:57` (New game is the first focusable element, which still holds), and `season.spec.js:69-73` (live: at day 0, Tab from New game reaches Give up, and the next Tab Next day). With the button after `#seat`, that day-0 sequence gains one Tab through `#motion`. `frame.spec.js:396` and `real.spec.js:35` Tab until their target and are unaffected.
- `docs/art-direction.md:57-62` -- "Motion".

**Engine and config**
- `src/OcuRush/Engine/WorldLock.cls:21-29` -- `Take()` waits `..#SECONDS`. `TurnLock` extends it (5 s).
- `src/OcuRush/Engine/Turn.cls`:
  - `HandOver` :331-344 calls `TurnLock.Take()`; its doc is :327-330, the class doc :8-9;
  - `Gated` :266-312 calls it for join, leave and state;
  - `Hold` :57-71 keeps the full wait.
- `src/OcuRush/Test/SeatHandover.cls:185-206` -- `TestAHandoverWhileTheTurnIsHeldIsSkippedAndTheNextPollDoesIt` asserts `tMs >= 4500` (:195). `Test.WorldLock` holds the helpers `StartHolder` and `StopHolder` and the test `TestAnotherProcessHoldingTheLockRefusesTake` (:91).
- `docs/api.md:38` ("it waits its turn, about 5 seconds at most") and :85 ("such a read waits its turn only to hand the seat over") -- the handover claims. `tests/ci/api-docs.test.sh` pins other numbers there, not these.
- `src/OcuRush/Engine/Config.cls`:
  - the parameters :22-45, `Get`/`Put` :54-63;
  - eight numeric accessors :72-117 plus `WebPort` (:161), each `+..Get(key, default)`.
- Test writers, all in range (D6):
  - `Test.SeatRule:164` (`queueCap` 3) and :354 (40);
  - `Test.Gateway:169` and `Test.Installer:457` (`webPort` 1);
  - `Test.NextLot:215` (3);
  - `ci/demo-test.sh:299,309,321,392` (4, 3, 300, 60, 50, 1000);
  - `heartbeat.spec.js:19` (40).
- `Test.SeatRule` saves and restores six keys in `OnBeforeOneTest`/`OnAfterOneTest` :24-49.
- `src/OcuRush/Content/Loader.cls:36-37` -- the DW-262 sentence. `CheckDays` is at :1203-1235, and the runtime fault at `Advance.cls:207`.

**Probe (DW-259)**
- `src/OcuRush/Engine/Turn.cls:190-205` -- the `state` action times Settle, `Board.Close` and `State.Read`, and writes `^||OcuRush.StateParts = $ListBuild(settle, close, read)`.
- `src/OcuRush/Engine/Board.cls` -- `Close()` :88-125 calls `Compute(run, day, date, .board, .result)` :129-140, which calls `Reset.SyncCubes([(..#CUBE)])` :133. `Test.Dashboard` calls `Compute` positionally, and `Test.BoardClose`/`Test.State` call `Close()`.
- `src/OcuRush/Engine/Reset.cls:416-423` -- `SyncCubes(cubes)` calls `SynchProductCubes()` (no attempts out) and `BuildOwnCubes(..., .tAttempts, ...)` (attempts dropped). Its other callers are `Advance.cls:306` and `Reset.cls:139`.
- `src/OcuRush/Product/Cubes.cls`:
  - `SynchProductCubes` :53-59 calls `RetryOnLock(..., ..#LOCKATTEMPTS, ..#LOCKPAUSE)`, with the `attempts` output slot left empty;
  - `LastCubeEventId` :151 is Private;
  - `CheckEventRows` :122-148 reads `EventStatus` for `LOCKERROR` (20005);
  - `LatestCubeBuild` :164 is the public reader to sit beside.
- `src/OcuRush/Engine/PlayThrough.cls:812-833` -- `PlayScene` kills `^||OcuRush.StateParts` before each read and builds `tEntry.probe` at :831.
- `src/OcuRush/Test/PlayThroughRun.cls:84-94` -- the click-probe assertions.
- `src/OcuRush/Test/CubeBuild.cls`:
  - `TestALockLostAtOnceOnTheBoardsProductSyncIsRetriedAfterAShortPause` :221 (`CubeTaskDouble` `locked-once`, through `GatewayDouble`);
  - `TestALockLostOnTheBoardsLedgerBuildIsRetriedAfterAShortPause` :237 (`SynchDouble`, `LostBuildRows`).
- `ci/host-timings.sh:380-388` -- `print_slowest`, whose click line prints the probe. `tests/ci/host-timings.test.sh:386-387` holds the canned report.

**Proxy, CSP and favicon**
- `deploy/nginx-ocurush.conf`:
  - the header :1-25 and the lots zone :27;
  - the real-IP comment :36-39 ("its one budget of 5 requests a second");
  - `= /ocurush` :41, lots `~*` :45-53, `/ocurush/` :55-61, catch-all :63-65.
- `tests/ci/demo.test.sh` -- `locations` :44-50, `forwards_only_ocurush` :51-63, `has_limit_req` :66, `limit_in_any_case` :70-74, `has_timeout` :82-86 (one distinct value), the broken copies :140-151.
- `ci/demo-test.sh` §10 :356-391: `via` :365, the 301 check :368-370, the 404 loop :371, the lots flood :375-386 (`--interface 127.0.0.2` :379), the CSP :387-390. The header item 10 is at :20-22.
- `docs/handoff/demo-deploy.md` "The proxy" :17-35; "At the first deployment" :58.
- `src/OcuRush/Api/Page.cls:3,14` -- the doc and `CSP`. `%CSP.StreamServer.FileClassify` maps `svg` to `image/svg+xml` (read by name), and `FilePath` accepts `favicon.svg`.
- CSP pins: `Test/Routes.cls:618-627`, `phases.spec.js:191`, `ci/demo-test.sh:389`. `web.test.sh:13` says "fits later".
- `module.xml` and the `Dockerfile` copy `web/` whole, so a new file ships with no packaging change.

**Facts readable now (read-only, 2026-12-14)**
- Hosted amd64 runs with the pull step, both on an AMD EPYC 7763 with nproc 2:
  - run 49215864264 (295da24): pull 54 s, install step 139 s, advance max 3.042 s, click max 0.673 s, reset max 1.397 s;
  - run 49251269085 (3277d01): pull 51 s, install step 150 s, advance max 3.178 s, click max 0.98 s (game 2, day 3, `supplier-wednesday`; sent .169, facts .352, read .405 = settle 0, close .291, state .112), reset max 1.455 s.
- Read with `gh run view <id> --json jobs` and `--log`.

## Tasks & Acceptance

**Execution:**
1. `web/index.html`, `web/js/view.js`, `web/js/motion.js`, `docs/art-direction.md` (DW-173):
   - Add `<button type="button" id="motion" data-key="motion" hidden></button>` as the header's last child.
   - Add `WORDS.motionPause` (W1) and `WORDS.motionPlay` (W1b).
   - `motion.js` imports `WORDS` and keeps `paused` for the page load, with no storage. `apply()` turns motion on exactly when the page is neither reduced nor paused.
   - The button shows only while not reduced, reads W1 or W1b by `paused`, and its own click listener toggles `paused` and calls `apply()`.
   - Text goes in through `textContent` and visibility through `hidden`. No `.style` writes.
   - Add one Motion line to the art direction: "A button in the page's header pauses the snow and the twinkle, and plays them again."
2. `web/js/main.js` (item 38 part 2):
   - In `takeSeat`, when the status becomes `seated` from another status while `document.visibilityState` is `hidden`, set `document.title` to `WORDS.seatedTitle` (W2).
   - Keep the title read at load. The `visibilitychange` handler puts it back on visible before its early return.
   - `WORDS.seatedTitle` is added in `view.js`.
3. `web/favicon.svg` (new) and `web/index.html:7` (item 38 part 5):
   - Draw an original gift box with a bow in plain SVG: `xmlns` on the root, presentation attributes only, no `<style>`, no `style=`, no script, no literal color (D9).
   - Link it as `<link rel="icon" href="/ocurush/favicon.svg" type="image/svg+xml">`.
4. `src/OcuRush/Api/Page.cls` -- `CSP` becomes `default-src 'self'`, and the class doc drops the `data:` clause.
5. `src/OcuRush/Engine/WorldLock.cls`, `src/OcuRush/Engine/Turn.cls`, `docs/api.md` (item 38 part 1):
   - `Take(seconds As %Numeric = "")` waits `seconds` when given (0 tries once), else `..#SECONDS`. The error text names the wait used.
   - `HandOver` calls `TurnLock.Take(0)`. Update its doc and the class doc :8-9: the handover does not wait for the turn.
   - `docs/api.md:38`: "... the read first tries to hand the seat over (see below). It does not wait for its turn: when the turn is busy, it leaves the handover to a later request." At :85, the queue-read sentence says such a read waits its turn only when it still held the seat as it arrived.
6. `src/OcuRush/Engine/Config.cls` (item 38 part 4):
   - Add one private helper, `Whole(key, default, low, high)`, which returns `+value` when the stored value is a string of digits in `[low, high]`, else `default`.
   - The eight seat, log and cap accessors and `WebPort` use it, with D6's ranges. `Put`, `StoreSeat` and the parameters are unchanged. The class doc gets one sentence on the fallback.
7. `src/OcuRush/Product/Cubes.cls`, `src/OcuRush/Engine/Reset.cls`, `src/OcuRush/Engine/Board.cls`, `src/OcuRush/Engine/Turn.cls`, `src/OcuRush/Engine/PlayThrough.cls` (DW-259):
   - `SynchProductCubes(Output attempts)` passes `RetryOnLock`'s count through.
   - `LastCubeEventId` becomes public.
   - New public `LockRows(after As %Integer) As %Integer`: the count of finished cube-event rows after `after`, of any cube and any user, whose status carries `LOCKERROR`.
   - `Reset.SyncCubes(cubes, Output probe)` sets `probe = {synchAttempts, buildAttempts, lockRows}`. Its window is from a mark before the synchronization to the end of the builds.
   - `Board.Compute(..., Output sync)` and `Board.Close(Output sync)` pass it up, with `sync` "" when no board was made.
   - Turn's `state` action appends the three values to `^||OcuRush.StateParts`.
   - `PlayScene`'s click probe gains `synchAttempts`, `buildAttempts` and `lockRows`, "" when absent.
   - No new clock read. The existing callers' behavior is unchanged.
8. `ci/host-timings.sh` -- the click line of `print_slowest` adds `sync attempts <s>/<b>, lock rows <n>`, with `n/a` for null or "". Update the header line about probes.
9. `src/OcuRush/Content/Loader.cls:36-37` (DW-262) -- replace the sentence: "On each day, each kind that has a scene on that day has one whose only conditions are day conditions. A kind with no scene on a day is not checked: an event of that kind on that day stops its advance (`OcuRush.Engine.Advance`)."
10. `deploy/nginx-ocurush.conf` (item 38 part 3; DW-263):
    - Add `map $request_method $ocurush_seat_key { POST $binary_remote_addr; DELETE $binary_remote_addr; default ""; }`.
    - Add `limit_req_zone $ocurush_seat_key zone=ocurush_seat:10m rate=1r/s;`.
    - Add `location ~* ^/ocurush/api/seat$` with `limit_req zone=ocurush_seat burst=5 nodelay;`, `limit_req_status 429;` and the same four proxy lines (`proxy_read_timeout 120s`).
    - Add `location = / { return 301 /ocurush/; }`.
    - Update the header bullets and the real-IP comment (it names both limits) in plain US English (Design Notes, veto window).
11. `docs/handoff/demo-deploy.md`:
    - In "The proxy", add one bullet on the `/seat` limit (D5) and one on `/` answering 301 to `/ocurush/`. Redeploying the sample is the Planner's step.
    - In "At the first deployment", add one bullet: the Planner opens the demo once in Firefox and once in Safari, plays a day and checks that the snow pause works (U-160, item 38 part 6).
12. Tests -- one per AC below:
    - `tests/e2e/support.js` gets the three `R1` words.
    - `tests/e2e/motion.spec.js` gets (a) pause and resume in the allowed block and (b) the button hidden under reduced motion at load, shown again after a mid-run change to no-preference with `paused` kept.
    - `tests/e2e/frame.spec.js` gets `'button[motion]'` in `TEXT_KINDS`, `#motion` in the list at :421, and the no-script test asserts `#motion` hidden.
    - `tests/e2e/seat-fixtures.spec.js` gets the hidden-cue test beside :97: `state-queue`, hidden, then a `state-scenes` seated answer gives W2, and visible restores `OcuRush`.
    - `tests/e2e/season.spec.js:69-73`: at day 0, Tab from New game reaches Give up, the next Tab `#motion` and the next Next day (D8).
    - `tests/e2e/phases.spec.js:40,191` get the icon line and the CSP.
    - `Test.SeatHandover:195`: the give-up answers in under 1000 ms. While the turn is held, the waiter's `GET /state` answers in under 1000 ms with the queue view. The rest stays.
    - `Test.WorldLock:91`: `Take(0)` refuses in under 0.5 s.
    - `Test.SeatRule`: new `TestOutOfRangeConfigValuesFallBackToTheirDefaults`. Each D6 key at low-1, high+1, `"x"`, `"1.5"` and `""`, plus one in-range value. It saves and restores `logKeptDays`, `publicCallCap` and `webPort` itself.
    - `Test.Routes`: the CSP string, plus new `TestTheFaviconIsServedAsSvg` (200, `image/svg+xml`, the CSP header).
    - `Test.CubeBuild`: the ledger test reads `SyncCubes`'s probe (`buildAttempts` 2, `synchAttempts` 1, `lockRows` at least 1). The locked-once test reads `SynchProductCubes`'s `attempts` 2.
    - `Test.PlayThroughRun`: every slowest-click probe holds the three keys, each "" or a number (attempts at least 1).
    - `tests/ci/host-timings.test.sh` gets the canned probe fields and asserts the printed line.
    - `tests/ci/demo.test.sh` gets `has_seat_limit` (map, zone, case-insensitive location, burst, 429, and the GET-free key) and `root_redirects` (`= /` with `return 301 /ocurush/` and no `proxy_pass`). Each gets a broken copy, and `note_agrees` names the `/seat` limit.
    - `ci/demo-test.sh` §10 adds:
      - `/` gives 301 to `/ocurush/`;
      - 20 quick `DELETE /ocurush/api/seat` with no token give at least one 429, and the same with `/ocurush/API/seat`;
      - `127.0.0.2` still gets 200;
      - 20 quick `GET /ocurush/api/state` give no 429;
      - the CSP expects `default-src 'self'`;
      - the header item 10 is updated.
    - `tests/ci/web.test.sh` allows exactly one line `<svg xmlns="http://www.w3.org/2000/svg"` (attributes after it allowed) in `web/favicon.svg` only. A broken-copy case shows a second URL in that file is still flagged. :13 now says the policy is in place.
13. `ASSETS.md` -- a row for `web/favicon.svg` ("The page's icon: a gift box with a bow", original, this repository, MIT).
14. `docs/handoff/platform-facts.md` (DW-206 hosted half; DW-212 hosted) -- a new section after the 8.2b one, outside the tracker section: "## The hosted runner and the demo host (measured, Story 8.2c)".
    - M1: the two runs of Code Map, with each install step against 180 s (both under) and each maximum against its target and limit.
    - Reading: the 0.98 s click's probe is spread over every step as in 8.2b's M1, with no lock in `Board.Close` (close .291). It stays a pass under 1 s and over the 0.5 s target, and nothing is excluded.
    - One line says the new probe fields (task 7) tell a retry pause (attempts above 1) from a wait (attempts 1, no lock row, a long `close`).
15. `content/fixture-3day/playthrough.json`, `content/rush-week/playthrough.json` -- after every `src/OcuRush` change above, regenerate both on fresh stacks: `rush-week` on `local` with `OCR_STACK_CPUS=2`, and `fixture-3day` on `test`. Each must pass first time. Then run `ci/gate.sh content`.
- [x] L1 [Lead, when the Contest Planner's `ci/host-timings.sh` output arrives; not the implement stage's work] -- done by the lead after QA, 2026-12-14: two runs at `ce61f01` (2 vCPU, then 4 vCPU after an owner-approved resize), recorded as M2 and M3 with their verbatim logs under `docs/handoff/host-timings/`; every maximum over its limit except run 3's reset on 4 vCPU (1.949 s, under 2 s), and no gate run passing on either size; ledgered as DW-270 for the Planner (no rerun, no raise), and the advance call's growth on a slow CPU as DW-271 (burndown):
  - Add an M-entry to task 14's section with the host's `host:` lines and the three numbers below against their limits:
    - `pull_seconds=` and `install_seconds=` (DW-206, against 180 s);
    - the gate runs' click maxima with their probes (DW-212 and DW-258, against 1 s);
    - the live trials' advances and `three_kind_trials=` (DW-213, against 4 s).
  - Copy any `over-limit` block's probe and rows (DW-222).
  - A number past its limit is a defect for the Planner (U-136, U-139), with no rerun and no raise.
  - A click over 1 s whose time is in `close` is classified by its sync fields (DW-205, DW-258). The lead routes its fix to a named story.
  - If the run has not arrived by this story's review, the lead re-owns each residual (DW-205, DW-206, DW-212, DW-213, DW-222, DW-258) with the note `residual: record the demo host's run`. The story does not wait.

**Acceptance Criteria:**
- AC1 (DW-173). Given the page with motion allowed, when `#motion` is pressed and then pressed again, then the matrix rows "Pause" and "Resume" hold in Chromium (`motion.spec.js`).
- AC2 (DW-173). Given reduced motion at load or mid-run, or no script, when the page shows, then `#motion` is hidden and nothing moves, as before (`motion.spec.js`, `frame.spec.js`).
- AC3. Given the page, when its words and contrast are checked, then `WORDS` equals `R1` with W1, W1b and W2, the button's text passes contrast, and it shows the focus ring (`phases.spec.js`, `frame.spec.js`).
- AC4 (item 38 part 2). Given a hidden queued tab, when a read seats it, then the matrix row "Hidden cue" holds (`seat-fixtures.spec.js`).
- AC5 (item 38 part 1). Given the turn held by another process, when a handover is due, then the matrix row "Handover, turn busy" holds (`Test.SeatHandover`, `Test.WorldLock`), and `docs/api.md` says so.
- AC6 (item 38 part 3). Given the proxy sample in front of a demo stack, when `/seat` is flooded, then the matrix row "`/seat` flood" holds (`ci/demo-test.sh`), and `tests/ci/demo.test.sh` pins the limit.
- AC7 (DW-263). Given the proxy sample, when `/` is requested, then the matrix row "Root" holds (`ci/demo-test.sh`, `tests/ci/demo.test.sh`), and no new location forwards anything.
- AC8 (item 38 part 4). Given each D6 key out of range, when its accessor is read, then it returns its default (`Test.SeatRule`), and every existing writer in `ci/`, `tests/` and `src/OcuRush/Test/` stays in range.
- AC9 (item 38 part 5). Given any page load, when the icon and the header are read, then the matrix row "Favicon" holds, and a day plays with no CSP violation (`Test.Routes`, `phases.spec.js`, `ci/demo-test.sh`). `web.test.sh` and `art_is_listed` pass.
- AC10 (DW-259, DW-205 first step). Given a board sync that loses the ledger lock once, when its probe is read, then it reports the attempts and the lock row (`Test.CubeBuild`). The play-through report's click probes hold the three fields (`Test.PlayThroughRun`). Consumer `ci/host-timings.sh` prints them (`tests/ci/host-timings.test.sh`).
- AC11 (DW-262, AD-7). Given the final tree, when the content gates run on fresh stacks, then both regenerated reports pass first time within AD-17's limits, and `ci/gate.sh content` passes.
- AC12 (DW-206, DW-212, hosted half). Given `docs/handoff/platform-facts.md`, when it is read, then task 14's section states M1 with its method and run ids, and `tests/ci/platform-facts.test.sh` passes.
- AC13 (no regression). Given the final tree, when the gates run, then the shell suites, the browser suite and the full unit suite pass. The declared unit total is 811.

### Review Findings

Code review (first full review, 2026-12-14; four layers on the session's model, no `model-overrides.yaml`). 42 raw findings, 12 entries after grouping: high 0, medium 2, low 10. Every patch is applied; nothing re-opens the story.

- [x] [Review][Patch] L1: M2 and M3 differ from the two committed logs [docs/handoff/platform-facts.md:494-520] -- medium, fix-risk low (text copied from committed files), in-story, clear. M3 said every number is over its limit, but run 3's reset maximum is 1.949 s (under 2 s). The Reading gave `close` at most 0.683 s, but run 2's 1.369 s click reads 0.69. M2's quoted refusal row named `run 4` for all three runs (they are 4, 12 and 20). M2 rounded the advance range (4.022 to 5.428). The host lines left out `disk_free_mb` (both) and `architecture` (M3). M2 said "the image was already there", but its log has no `pull_note=` line (now marked as an inference). The run maxima's click probes were not copied. "The queue is the same" and the take-up remainder were stated as measured. Patched line by line from the logs. The spec's own L1 line ("every number over its limit") is the lead's text and is left as it is.
- [x] [Review][Patch] `Test.PlayThroughRun` does not pin the `lockRows` hand-off from `Turn.Serve` through `StateParts` to `PlayScene` [src/OcuRush/Test/PlayThroughRun.cls:99] -- medium, fix-risk low (test only; `Test/` is outside the engine hash), in-story, clear (AC10, Rule 19). Patched: the three sync counts must be all "" or all counts, and the "at least one made its board" count needs all three. Mutation demonstrated (see AC10 under Verification). On `ocr-8-2ccr-u1`: 4 of 4 passed, then red under the mutation.
- [x] [Review][Patch] The probe rule and the Reading of M2 and M3 claim more than the probe can tell [docs/handoff/platform-facts.md:493,520] -- low, in-story. Attempts 1/1 with no lock row and a `close` under 1 s do not rule out a short wait on the synchronization's lock, which writes no lock row. On the season's last day, `close` also rebuilds the dashboard's cubes. Patched: both limits are stated, and the conclusion is narrowed to "no wait on a lost build lock" (inference).
- [x] [Review][Patch] "Forwards only `/ocurush/` and the lots path" omits the seat location's letter-case variants [deploy/nginx-ocurush.conf:6, docs/handoff/demo-deploy.md:24] -- low, in-story. Both now name the seat path. The location forwards only the seat route the product already serves, as the lots location does (AD-13 unchanged).
- [x] [Review][Patch] `note_agrees` gained a root-redirect grep with no broken copy, and its label names neither new item [tests/ci/demo.test.sh:217] -- low, in-story. A `note-no-root.md` broken copy was added and the label updated: 42 of 42 passed. The proxy's numbers stay pinned by `has_seat_limit` on the conf, not by the note.
- [x] [Review][Patch] The Story 4.2 fact "a handover that finds the turn held waits the turn's 5 s" is stale after `Take(0)` [docs/handoff/platform-facts.md:357] -- low, in-story. A "Since Story 8.2c" sentence was added.
- [x] [Review][Patch] `TestOutOfRangeConfigValuesFallBackToTheirDefaults` says it saves `logKeptDays` and `publicCallCap` itself ("the other six are the case's"), but since QA the case saves nine keys, so those two saves did nothing [src/OcuRush/Test/SeatRule.cls:364] -- low, in-story. The test now saves only `webPort`, and its doc says so: `SeatRule` 26 of 26 passed on `ocr-8-2ccr-u1`.
- [x] [Review][Patch] D12 made `docs/api.md`'s `POST /seat` row ("takes the seat if nobody has it") inexact [docs/api.md:10] -- low, in-story. With the turn busy, a join gets the first place and a later request hands the seat over. Patched, and `api-docs.test.sh` 45 of 45 passed. The same claim in the `Turn.Join` and `Turn.Leave` doc comments (Turn.cls:105-116) is DW-272 below.
- [x] [Review][Patch] `docs/handoff/demo-deploy.md` "Measuring the host's timings" still gave the host 3.9 GB and lacked the demo host's run lengths [docs/handoff/demo-deploy.md:52,55] -- low, in-story. It now says the memory was before the resize to 4 vCPU and 8 GB (M3), and gives 873 s and 756 s (M2, M3).
- [x] [Review][Patch] The `Test.PlayThroughRun` class doc listed the click probe without its three sync keys [src/OcuRush/Test/PlayThroughRun.cls:13] -- low (Rule 14), in-story. Patched.
- [x] [Review][Defer] The `Turn.Join` and `Turn.Leave` doc comments still say the join is seated, or the handover runs, before the answer [src/OcuRush/Engine/Turn.cls:105-116] -- deferred: low, fix-risk med (a comment edit changes the engine hash, so both reports would be regenerated on fresh stacks), in-story. DW-272 `wontfix-accepted`, reopen_if `Turn.cls` changes for another reason. The class doc (Turn.cls:8) and `docs/api.md` state the no-wait handover.
- [x] [Review][Defer] Rule 2: `Cubes.LockRows` repeats `CheckEventRows`'s cube-event row loop, with a weak stated reason (the spec names `LatestCubeBuild`) [src/OcuRush/Product/Cubes.cls:160] -- deferred: low, fix-risk med (an engine change regenerates both reports), in-story. DW-273 `wontfix-accepted`, reopen_if a third copy of the loop or a change to the lock-error test.
- [x] [Review][Defer] `Reset.SyncCubes` runs `LastCubeEventId` and `LockRows` for the advance's phase 2 and the reset's step 4, which discard the probe [src/OcuRush/Engine/Reset.cls:422-427] -- deferred: low. Measured locally (2 CPUs, the regenerated reports): advance `call` 0.29 to 0.32 s against 0.31 to 0.34 s before, reset max 0.501 and 0.302 s against 0.468 and 0.331 s, so no growth. On the demo host's slower CPU it is unmeasured, and it is part of OcuRush's share of the advance call: an occurrence on DW-271.

Rejected:
- `low`: the spec's Auto Run Result is stale after QA and L1. It is the implement pass's record (Rule 14), QA and L1 have their own lines, and the fix edits the spec.
- `low`: `LastCubeEventId` or `LockRows` failing their SQL read gives a mark of 0 or a count of 0. The implement review's log already decided this (the product table exists; the fix adds branches for a state not shown).
- `low`: `Test.CubeBuild`'s clean sync (1/1/0) and the exact `LockRows` counts would flake if another process lost a cube lock in the window. 8.2b measured 0 of 331 minute-task offsets overlapping a lost lock, and the fix adds a filter that the spec's "any cube, any user" forbids.
- `low`: `Test.SeatRule` stores `webPort` 1 and 65535 while the production runs. `Test.Gateway` and `Test.Installer` store 1 the same way, and no gateway caller runs during a unit class (theoretical).
- `low`: focus is lost when `#motion` is focused and the OS preference turns to reduce. It is unlikely in use, and the fix adds a focus branch.
- `low`: a season-end keepalive `DELETE /seat` behind a shared address could meet the seat bucket's 429. That is D5/S1, which the owner kept (U-168). The seat then ends by its idle rule, and a wider zone would weaken the posture.
- `low`: AC12 and AC13 have no `mutation:` line. AC12 is "none by design" (a documentation AC): this review checked M1 against `gh run view` for both runs (pulls 54 and 51 s, installs 139 and 150 s, and every maximum match). AC13 is the suites themselves, which the lead's smoke runs.
- `low`: AC2's no-script half, AC3's contrast and ring halves and AC9's proxy CSP half have no mutation of their own. The implement review decided this (one mutation per AC, Rule 19).
- `low`: there is no full-suite run on the final tree, and AC13 says 811 while QA declares 812. The full suites are the lead's smoke after this review, 812 is recorded under Shared surfaces, and the fix edits the spec.
- `low`: a sync that fails leaves the probe "" (n/a). This is spec-bound (matrix row "Probe": "" when no board was made).
- `low`: the Firefox and Safari hand check sits under "At the first deployment" though the demo is live. Task 11 places it there (spec-bound).
- `low`: no step asks to check `/` 301 and `/seat` 429 on the live proxy after the redeploy. That would be new procedure text, not a correction, and `ci/demo-test.sh` proves the sample.

## Spec Change Log

- 2026-12-14, review pass: D5 reads "5 visitors can join in the same second ... a sixth sees ...". With `burst=5 nodelay` at 1 request a second nginx lets 6 through in a second and refuses the 7th (`ci/demo-test.sh`: 14 of 20 refused). The nginx sample comment and `docs/handoff/demo-deploy.md` now say 6 and a seventh; the numbers in D5 are the plan's and are left as written. No code or limit changed.

## Review Triage Log

### 2026-12-14 -- Review pass
- verdicts: 27 findings -- high 0, medium 4, low 16, false 7, maybe-false 0
- findings:
  - Blind Hunter
    - `[low]` `[reject]` `LockRows` adds a MAX(ID) read and one read per new event row to every board close -- measured: the slowest local click is 0.263 s (0.25 s before), so the cost is not met in use, and the fix (a filtered SQL or a gate flag) is more than a direct correction.
    - `[false]` `[reject]` the `/seat` limit is anchored with `$`, so `/seat/` is not limited -- probed on a unit stack: `DELETE` and `POST` `/ocurush/api/seat/` answer 405 `method-not-allowed` and `//ocurush/api/seat` answers 404, so no other path reaches the seat routes.
    - `[low]` `[reject]` the favicon has no fill and draws black on a dark tab strip -- D9 decides it (AD-11 keeps colors in `tokens.css`; an owner-veto item, S2), and the spec states the dark-tab risk.
    - `[low]` `[reject]` the art-direction line says the button pauses "the snow and the twinkle", while the pause also stops the lift and the fades -- the line is the spec's own text (task 1) and D7 records the wider effect.
    - `[low]` `[reject]` the `Loader` doc names a hazard that no check covers -- DW-262 asks for the doc to claim no more than `CheckDays` checks, which the new sentence does; a new check is outside the intent.
    - `[low]` `[patch]` `Config.Whole` ranges are repeated in the test and the low bound is never stored as an in-range value -- the silent fallback is D6; the repeated literals are the test's own table. Patched: the test stores the low bound and reads it back (mutation `>= low` to `> low` red).
    - `[low]` `[reject]` the "Try again" text for a proxy 429 has no test -- `web/js/api.js` returns a null body for an answer that is not JSON, and `main.js` shows `errorMessage(body) || WORDS.networkAction` for a failed join or leave; read, not run, and the live flood in `ci/demo-test.sh` proves the 429 answer.
    - `[false]` `[reject]` the "Your turn" title goes stale when the seat ends while the tab is hidden -- a hidden seated tab sends nothing and has no timer, so no read can change its status while hidden, and the `visibilitychange` handler restores the title first when it becomes visible.
    - `[low]` `[reject]` the `note_agrees` check name and its grep strings are fragile -- the check is the spec's (task 12), and the name is a label.
    - `[false]` `[reject]` the demo host's numbers are missing from `platform-facts.md` -- by design: L1 is the lead's task and the section says so.
  - Edge Case Hunter
    - `[false]` `[reject]` `Whole` fails with `<MAXNUMBER>` on a 146-digit stored value -- measured on the dev slot: `+` of a 201-digit string returns a huge number with no error, so it is above the high bound and falls back.
    - `[low]` `[reject]` a failed event-log read gives a mark of 0 or a count of 0 in the probe -- the log is a product table that exists, the probe only counts, and the fix adds a branch for a state not shown.
    - `[false]` `[reject]` the title cue stays after the seat ends -- same as the Blind Hunter's row: no read runs while the seated tab is hidden.
    - `[low]` `[reject]` the favicon is invisible on a dark tab strip -- D9, as above.
    - `[medium]` `[patch]` "5 visitors join in a second and a sixth is refused" is off by one -- `burst=5 nodelay` lets the request the rate allows and 5 more through (6 in a second): `ci/demo-test.sh` saw 14 of 20 refused. Patched: the nginx sample comment and the `demo-deploy.md` bullet now say 6 and a seventh (D5's text in this spec keeps its original numbers; see the Spec Change Log).
  - Verification Gap Reviewer
    - `[medium]` `[patch]` `Test.PlayThroughRun` accepts "" for all three probe fields, so a broken `Close` or `Turn` wiring passes -- patched: at least one slowest click must hold numeric `synchAttempts` and `buildAttempts`. Mutation: `Board.Close` calling `Compute` without `.sync` makes it red.
    - `[medium]` `[patch]` `lockRows` is only checked as at least 1 and no clean sync is checked -- patched: `Test.CubeBuild` first runs a sync that loses no lock and expects 1/1/0. Mutation: `LockRows` counting every finished row makes it red (`lockRows` 6). Dropping only the `LOCKERROR` filter is not detectable without a non-lock error row, and is not claimed.
    - `[low]` `[patch]` the out-of-range config test never stores the low bound -- patched (same as the Blind Hunter's row).
    - `[low]` `[patch]` the `web/favicon.svg` row of `ASSETS.md` is not pinned by `art_is_listed` -- patched: the check names the row, and its variants delete it.
    - `[low]` `[patch]` the join of the matrix row "Handover, turn busy" is not tested -- patched: `Test.SeatHandover` joins a third visitor while the turn is held and expects a queued place 2 in under 1 s.
    - `[low]` `[patch]` `has_seat_limit` has no broken copy for the zone's rate or a missing zone -- patched: two broken copies in `tests/ci/demo.test.sh`.
    - `[low]` `[reject]` several ACs have a mutation line for one half only -- Rule 19 asks for one demonstrated mutation per AC; the halves are pinned by their own assertions, which the layer found hermetic.
  - Intent Alignment Auditor
    - `[medium]` `[patch]` the matrix's "more than 5" against `burst=5 nodelay` (6 pass, the 7th is refused) -- the same root as the Edge Case Hunter's row; the behavior matches "the excess answers 429", and the wording is patched.
    - `[low]` `[reject]` POST through the live proxy is not driven, only DELETE -- one location and one zone serve both methods, the map keys both, and `demo.test.sh` pins both keys.
    - `[low]` `[reject]` the page specs run against the web app with a mocked `/state` and a forced visibility -- the spec names these specs for AC4 and AC1 to AC3; the real seat is covered by the unit and demo suites.
    - `[false]` `[reject]` the favicon's content type rests on `Page` code this diff does not change -- `Test.Routes.TestTheFaviconIsServedAsSvg` asserts 200, `image/svg+xml` and the policy.
    - `[false]` `[reject]` the reports may not be from the final tree -- the patches since the regeneration touch only `src/OcuRush/Test`, which `engineHash` leaves out (`PlayThrough` `SOURCESKIP`), and `ci/gate.sh content` checks the hash.

## Design Notes

**Governing decisions:**
- AD-11: one motion module honors reduced motion. Colors live only in `tokens.css`, which is why the favicon has no literal color (D9). Every asset is listed.
- AD-10: the seat and the handover. The rule is unchanged: a proxy 429 never reaches the server, so it is not activity.
- AD-13: unauthenticated `/ocurush` with one role, and the proxy forwards only `/ocurush/`.
- AD-18: the proxy sample is part of the demo.
- AD-17: the numbers are unchanged.
- AD-7: the engine hash and both reports.
- AD-9: no API key changes, and the page still holds no game rule.
- AD-19: no new clock read; the probe counts and does not time.
- AD-12: throwaway stacks.
- Conventions: Concurrency (the turn before the world lock, and the turn may be tried with no wait), Config, Public text.

No AC contradicts an AD's Rule.

**Ledger inbox:**
- DW-173: AC1 to AC3, tasks 1 and 12.
- DW-205: AC10 (the probe first), then L1.
- DW-206: AC12 (the hosted half, measured now), then L1 (the host).
- DW-212: AC12 (the hosted runs), then L1.
- DW-213: L1.
- DW-222: L1.
- DW-258: L1, with the new probe fields.
- DW-259: AC10, tasks 7 and 8.
- DW-262: task 9 and AC11.
- DW-263: AC7, tasks 10 and 11.
- epic-4-retro-item-38: parts 1 to 5 are AC5, AC4, AC6, AC8 and AC9. Part 6 is met by the Contest Planner's one-time hand check in Firefox and Safari at the release rehearsal (U-160), task 11. No second engine is planned.

None is declined.

**Integration ACs:** no service or module is introduced. AC10 is the integration row: consumer `ci/host-timings.sh` reads the click probe's new fields and prints them.
- **Consumes:**
  - 8.2: the demo profile, the proxy sample, `ci/demo-test.sh` and the handoff note.
  - 8.2b: `ci/host-timings.sh`, the click probe, D19's retry and Part B's plan.
  - 8.3: the README links `/ocurush/`, and `main.js` keeps the result (U-150).
  - 4.3: the motion module.
- **Consumed-by:**
  - The Contest Planner: the host run prints the new fields, the proxy redeploy and the hand check.
  - L1: the lead's recording.

**Extend, don't copy:**
- `Take(seconds)` extends the one lock method.
- `Whole` serves every numeric accessor.
- The `/seat` limit mirrors the lots limit.
- The probe extends `^||OcuRush.StateParts` and the existing click probe.
- `LockRows` sits beside `LatestCubeBuild`, using the same read. `Test.CubeBuild`'s `LostBuildRows` stays a test helper, because it filters by cube.
- The pause extends `apply()`.
- The cue sits in `takeSeat`.
- Every test extends an existing class or spec.

### Decided in-stage

- **D5. `/seat` gets 1 request a second per address, with a burst of 5, for `POST` and `DELETE` only.** A page sends one join on load or Join, and one leave. The heartbeat and the reads are `GET /state`, which is not limited. Behind one shared address, 5 visitors can join in the same second and one more each second after. A sixth in that second sees "The game could not be reached. Try again." and Join, and a press a second later succeeds. So a judge behind a shared address is delayed by at most about a second, never locked out. The queue cap of 20 is unchanged.
- **D6. Ranges, as whole numbers. The defaults are unchanged.**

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
  | `webPort` | 1 | 65535 |

  `webPort` is added to 8.2b's eight because it is the other numeric config value. Its writers store 1 or a real port. A value out of range falls back silently, because a log row per read would flood the log. The booleans `package` and `productCubesBuilt` stay as they are.
- **D7. The pause lasts for the page load,** because `web.test.sh` forbids storage. Pausing removes `data-motion`, so it also stops the hover lift and the fades, beyond what WCAG 2.2.2 asks. The words name only the snow and the lights.
- **D8. The button is the header's last child.** It is visible near the top of the page, where a visitor bothered by motion looks first. Tab still reaches New game first and the seat buttons next, so `phases.spec.js:444`, `season.spec.js:57` and `seat-fixtures.spec.js:123` stay true. A keyboard player at day 0 presses Tab once more to reach Next day, and `season.spec.js:69-73` is updated for that. A place after `#game` would keep that sequence but hide the control at the bottom of a long page.
- **D9. The favicon has no literal color.** AD-11's Rule keeps colors in `tokens.css`, and an icon file cannot read them, so its shapes take SVG's default fill. It may look dark on a dark tab bar. A colored icon would need AD-11's Rule amended. That is not proposed: the default-fill icon meets item 38.
- **D10. The cue fires on any change to `seated` while hidden** (from queued, joining or unknown). A tab opened in the background and seated at once also needs the cue.
- **D11. The probe counts and does not time.** Attempts above 1 mean a retry pause. Attempts of 1 with no lock row and a long `close` mean a wait on a lock. That is what DW-205 and DW-258 need, with no new clock read (AD-19, `Test.Clock`).
- **D12. A handover with no wait can come later.** When a reset holds the turn, the waiter or a joining visitor is answered as the queue at once, and seated by its next read (5 s at most). Before, it could wait up to 5 s for the same result.

### Decided in-stage (veto window)

- **W1** (the pause button while motion runs): "Pause the snow and lights". **W1b** (while paused): "Play the snow and lights". These are the words of 8.2b's plan.
- **W2** (the tab title, seated while hidden): "Your turn: OcuRush".
- **Docs and comments:**
  - task 5's two `docs/api.md` sentences;
  - task 9's class doc;
  - the nginx sample's comments;
  - task 11's three `demo-deploy.md` bullets;
  - task 14's section;
  - the art-direction line (task 1).

  All are plain US English, name no other project and claim only what the code does or what was measured.
- **S1. Security posture:**
  - the per-address `/seat` limit (D5, its numbers and its shared-address reasoning);
  - the CSP narrowed to `default-src 'self'`;
  - the root `301` at the proxy (no forwarding);
  - a handover that does not wait for the turn (D12);
  - out-of-range config values falling back silently (D6).
- **S2. Asset:** `web/favicon.svg`, original, MIT, listed in `ASSETS.md` (D9).

### Size

This is one reviewed implement pass. Each item is small, and they share one regeneration of the reports: the page (3 web files and 4 specs), five engine classes, one proxy file with its two tests, and docs. If the lead wants a split anyway, the seam is A: tasks 1 to 3 and 10 to 13 (page and proxy) and B: tasks 4 to 9, 14 and 15 (engine, probe and facts). Both change `src/OcuRush` (A through `Page.cls`), so each would regenerate the reports. No split is proposed.

## Verification

**Shared surfaces:**
- The CSP string: `Test.Routes`, `phases.spec.js`, `ci/demo-test.sh`.
- `WORDS` and `R1`: `phases.spec.js`, `frame.spec.js` `TEXT_KINDS`.
- The header's buttons and the keyboard order: the focus lists in `frame.spec.js`, the first-Tab tests in `seat-fixtures.spec.js`, `phases.spec.js` and `season.spec.js`, and `season.spec.js:69-73`'s day-0 sequence.
- The icon line: `phases.spec.js:40`.
- The nginx sample: `tests/ci/demo.test.sh`, `ci/demo-test.sh`, `demo-deploy.md`'s `note_agrees`.
- The Config accessors: `SeatRule`, `heartbeat.spec.js`, `ci/demo-test.sh`, `NextLot`, `Gateway`, `Installer`.
- The turn wait: `SeatHandover`, `WorldLock`, `docs/api.md`.
- The click probe's keys: `PlayThroughRun`, `tests/ci/host-timings.test.sh`.
- The `web.test.sh` URL allowance and `ASSETS.md`.
- The unit total: 809 before and 811 declared (`SeatRule` +1, `Routes` +1). The implement stage states the browser count (211 before; +3 planned). QA: the declared total is now 812 (`CubeBuild` +1) and the browser total 220 (217 and three in `seat-fixtures.spec.js`).
- The engine hash: both `playthrough.json` reports.

Every test added or changed passes on a fresh environment, in either order.

Every command runs in the foreground with `timeout: 600000`, its output in a file under the session scratchpad. If the harness moves a call to the background, wait for its notice, never start a second copy, and never end the turn while it runs. Stacks are `ocr-8-2c-*`, at most two `ocr-*` at once, each removed by its starter. A unit stack runs the classes built into it, so after a source change, either rebuild it or load the changed classes. After every gate run before the final regeneration, run `git checkout -- content/<season>/playthrough.json`.

**Commands:**
- (loop) `bash ci/stack.sh up 8-2c u1`, then one call per class: `OCR_UNIT_STACK=ocr-8-2c-u1 OCR_UNIT_CLASSES='<c>' bash ci/unit-test.sh`. Classes: `SeatHandover`, `WorldLock`, `SeatRule`, `Routes`, `CubeBuild`, `PlayThroughRun`, `BoardClose`, `State`, `Reset`, `Dashboard`, `Clock`, `Boundary`. Expected: all passed.
- (loop) `bash tests/ci/demo.test.sh`, `bash tests/ci/web.test.sh`, `bash tests/ci/host-timings.test.sh`, `bash tests/ci/api-docs.test.sh`, `bash tests/ci/platform-facts.test.sh`, `bash tests/ci/repo.test.sh` -- expected: pass.
- (loop) `OCR_STORY_KEY=8-2c bash ci/e2e.sh browser e2e/motion.spec.js e2e/frame.spec.js e2e/seat-fixtures.spec.js e2e/phases.spec.js` -- expected: pass.
- (once) `OCR_STORY_KEY=8-2c bash ci/demo-test.sh` -- expected: rc 0, with the `/`, `/seat` and CSP probes. Record `elapsed=`.
- (once) Regeneration (task 15):
  - `OCR_STACK_PROFILE=local OCR_STACK_CPUS=2 bash ci/stack.sh up 8-2c rw`, then `bash ci/content-gate.sh ocr-8-2c-rw rush-week`;
  - `bash ci/stack.sh up 8-2c cg`, then `bash ci/content-gate.sh ocr-8-2c-cg fixture-3day`;
  - remove both stacks, then `bash ci/gate.sh content`.
  - Expected: PASS first time. Record the maxima and the blob hashes.
- (once) `OCR_STORY_KEY=8-2c bash ci/e2e.sh browser e2e/art.spec.js e2e/frame.spec.js e2e/motion.spec.js e2e/phases.spec.js e2e/real.spec.js`, then `OCR_STORY_KEY=8-2cb bash ci/e2e.sh browser e2e/board-null.spec.js e2e/heartbeat.spec.js e2e/season.spec.js e2e/seat-fixtures.spec.js e2e/seat.spec.js e2e/tablet.spec.js`, then `OCR_STORY_KEY=8-2cd OCR_STACK_PROFILE=local bash ci/e2e.sh browser e2e/dashboard.spec.js` -- expected: pass.
- (once) `OCR_STORY_KEY=8-2c bash ci/e2e.sh contract` -- expected: pass.
- (once) The full unit suite on a fresh `ocr-8-2c-f1`, built from the final tree. Split the `%UnitTest.TestCase` classes of `src/OcuRush/Test` into batches of about 100 tests, as 8.2b did (9 batches). Run each batch in one call: `OCR_UNIT_STACK=ocr-8-2c-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh`. Expected: declared = passed = 811.
- (once) Hermeticity: `SeatHandover WorldLock SeatRule Routes CubeBuild PlayThroughRun` on a fresh stack, then the reverse order on another. Then `e2e/motion.spec.js` with `e2e/seat-fixtures.spec.js`, in both orders. Expected: all green.
- (once) `bash ci/gate.sh shell`, then `bash ci/gate.sh paths`, with no `ocr-*` stack up -- expected: PASS.

**Pinning mutations** (each one run, observed red, reverted, and recorded as a `mutation:` line):
- AC1: `apply()` ignoring `paused` -> the `motion.spec.js` pause test red.
  - mutation: `apply()` in `web/js/motion.js` tested only `reduced` (`if (reduced || paused)` became `if (reduced)`) → `motion.spec.js` "the pause button stops the snow and the twinkle and plays them again" red (`data-motion` stayed after the press), and the reduced-block test red; reverted, tree identical.
  - mutation (QA): the button's click listener in `web/js/motion.js` toggled `paused` but no longer called `apply()` → `motion.spec.js` "the pause button stops the snow and the twinkle and plays them again" red (`toHaveText`); reverted, tree identical.
- AC2: the button shown whatever the preference -> the `motion.spec.js` reduced test red.
  - mutation: `apply()` set `button.hidden = false` whatever the preference (`if (button.hidden !== reduced) button.hidden = reduced;` became `if (button.hidden) button.hidden = false;`) → `motion.spec.js` "is hidden at load, shows when the preference allows motion again, and keeps its pause through a change of the preference" red (`toBeHidden()`); reverted, tree identical.
  - mutation (QA): the `change` listener of the preference in `web/js/motion.js` no longer set `reduced` (`reduced = event.matches;` removed) → `motion.spec.js` "is hidden at load, shows when the preference allows motion again, ..." and "turning on reduced motion mid-run stops the snow and the twinkle within 1 second" red; reverted, tree identical.
- AC3: W1's text changed in `view.js` -> `phases.spec.js` `WORDS` red.
  - mutation: `WORDS.motionPause` read 'Pause the snow and the lights' in `web/js/view.js` → `phases.spec.js` "WORDS holds the story table byte for byte, and index.html holds the static words" red; reverted, tree identical.
  - mutation (QA): `WORDS.motionPlay` (W1b) read 'Play the snow and the lights' in `web/js/view.js` → the same `phases.spec.js` test red; reverted, tree identical.
- AC4: the title line removed from `takeSeat` -> the `seat-fixtures.spec.js` cue test red.
  - mutation: the `document.title = WORDS.seatedTitle` line removed from `takeSeat` in `web/js/main.js` → `seat-fixtures.spec.js` "a queued tab that is hidden when a read seats it gets the cue in its title, and the title is back when the tab is visible" red (`toHaveTitle`); reverted, tree identical.
  - mutation (QA): the title restore removed from the `visibilitychange` handler in `web/js/main.js` → `seat-fixtures.spec.js` "a queued tab that is hidden when a read seats it ..." and "a tab opened hidden that is seated by its join ..." red (`toHaveTitle`); the cue limited to a change from `queued` (`seat.status !== 'seated'` became `seat.status === 'queued'` in `takeSeat`) → only the new "a tab opened hidden ..." test red (the second case of the matrix row); each reverted, tree identical.
  - mutation (QA): the fallback words of a failed join and of a failed leave in `web/js/main.js` (`|| WORDS.networkAction` became `|| ''`) → `seat-fixtures.spec.js` "a join the proxy refuses with a 429 that is not JSON ..." and "a leave the proxy refuses with a 429 that is not JSON ..." red (`toHaveText`); reverted, tree identical.
- AC5: `HandOver` back to `Take()` -> `Test.SeatHandover` red (the duration).
  - mutation: `HandOver` in `src/OcuRush/Engine/Turn.cls` called `TurnLock.Take()` instead of `Take(0)` → `Test.SeatHandover.TestAHandoverWhileTheTurnIsHeldIsSkippedAndTheNextPollDoesIt` red ("the give-up does not wait for the turn: 5002.409 ms" and the waiter's read 5007.638 ms); reverted, tree identical.
  - mutation (QA): `WorldLock.Take` treated a wait of 0 as no wait given (`$Select(seconds = "": ..#SECONDS, 1: +seconds)` became `$Select('seconds: ..#SECONDS, 1: +seconds)`, a scratch copy loaded into a throwaway unit stack, the tree untouched) → `Test.WorldLock.TestAnotherProcessHoldingTheLockRefusesTake` red ("it did not wait: 10.001901"); the repository copy loaded back.
- AC6: the seat location's `limit_req` removed -> `demo.test.sh` and `demo-test.sh` red.
  - mutation: the line `limit_req zone=ocurush_seat burst=5 nodelay;` removed from `location ~* ^/ocurush/api/seat$` in `deploy/nginx-ocurush.conf` → `tests/ci/demo.test.sh` "the proxy sample limits POST and DELETE /ocurush/api/seat ..." red, and `ci/demo-test.sh` red ("20 quick DELETEs of /ocurush/api/seat through the proxy answered no 429"); reverted, tree identical.
  - mutation (QA): the seat location matched in one case only (`location ~* ^/ocurush/api/seat$` became `location ~ ...`) → `tests/ci/demo.test.sh` "the proxy sample limits POST and DELETE /ocurush/api/seat ..." red; the line `POST    $binary_remote_addr;` removed from the map → `ci/demo-test.sh` red at the new POST flood ("20 quick POSTs of /ocurush/api/seat through the proxy answered no 429"), the DELETE floods before it green; each reverted, `git diff --stat deploy` empty.
- AC7: `location = /` removed -> `demo.test.sh` and `demo-test.sh` red.
  - mutation: the block `location = / { return 301 /ocurush/; }` removed from `deploy/nginx-ocurush.conf` → `tests/ci/demo.test.sh` "the proxy sample answers the root with 301 ..." red, and `ci/demo-test.sh` red ("https://.../ did not answer 301"); reverted, tree identical.
  - mutation (QA): `location = / {` became `location / {` → `tests/ci/demo.test.sh` "the proxy sample answers the root with 301 to /ocurush/ and forwards nothing" red; `location = / {` became `location ~ ^/(index\.html)?$ {` → `ci/demo-test.sh` red at "/index.html did not answer 404 through the proxy (got 301)"; each reverted, `git diff --stat deploy` empty.
- AC8: `Whole` returning the stored value -> `Test.SeatRule` red.
  - mutation (review pass): `>= low` became `> low` in `Whole` (a scratch copy loaded into a throwaway unit stack, the tree untouched) → `Test.SeatRule.TestOutOfRangeConfigValuesFallBackToTheirDefaults` red ("seatNoticeSeconds stored as 1, inside its range, is read as stored"); the repository copy loaded back.
  - mutation: the body of `Whole` in `src/OcuRush/Engine/Config.cls` replaced by `Return +..Get(key, default)` → `Test.SeatRule.TestOutOfRangeConfigValuesFallBackToTheirDefaults` red (for example "webPort stored as 'x' reads its default 52773"); reverted, tree identical.
  - mutation (QA): the whole-number test of `Whole` removed (`If tValue '? 1.N Return default`) in a scratch copy loaded into a throwaway unit stack → `Test.SeatRule.TestOutOfRangeConfigValuesFallBackToTheirDefaults` red ("queueCap stored as '1.5' reads its default 20" and the eight other keys); the repository copy loaded back. With that copy loaded, and again with a `Whole` that threw `<DIVIDE>` on every call, the instance's stored config after `Test.SeatRule` was the same as before it, key for key (a failing assertion and a thrown error in the middle of the case both restore it).
- AC9: `img-src 'self' data:` put back -> `Test.Routes` and `phases.spec.js` red.
  - mutation: `Page.CSP` in `src/OcuRush/Api/Page.cls` set back to `default-src 'self'; img-src 'self' data:` → `Test.Routes.TestEveryAnswerOfThePageCarriesTheContentSecurityPolicy` red, and `phases.spec.js` "the page plays its phases under the Content-Security-Policy ..." red; reverted, tree identical.
  - mutation (QA): `Page.Serve` answered an `svg` file as `application/json` (a scratch copy loaded into a throwaway unit stack) → `Test.Routes.TestTheFaviconIsServedAsSvg` red ("as image/svg+xml"); the icon link of `web/index.html` set back to `href="data:,"` → `phases.spec.js` "the page plays its phases under the Content-Security-Policy ..." and the icon line of "WORDS holds the story table ..." red; each reverted, tree identical.
- AC10: `SyncCubes` leaving `buildAttempts` out of the probe -> `Test.CubeBuild` red, and the printed field removed -> `host-timings.test.sh` red.
  - mutation (review pass): `Cubes.LockRows` counted every finished row (its status and `LOCKERROR` lines replaced by `Set tCount = tCount + 1`) → `Test.CubeBuild.TestALockLostOnTheBoardsLedgerBuildIsRetriedAfterAShortPause` red ("which reads one attempt each and no lock row: {..."lockRows":6}"); `Board.Close` calling `Compute` without `.sync` → `Test.PlayThroughRun.TestAPassingPlayThroughCoversEveryOptionAndWritesItsReport` red ("at least one of the slowest clicks read a board made in that read"); each a scratch copy loaded into a throwaway unit stack, the tree untouched, the repository copy loaded back.
  - mutation (QA): `Cubes.LockRows` counted every finished row that is not OK, with no test of the lock error (its `[ ("," _ ..#LOCKERROR _ ",")` condition removed, a scratch copy loaded into a throwaway unit stack) → the new `Test.CubeBuild.TestLockRowsCountsOnlyFinishedRowsWithTheLockError` red ("a finished OK row, a finished row with another error and an unfinished lock row are no lock row"); the repository copy loaded back. This closes the residual the review recorded.
  - mutation (code review): the sixth element of `^||OcuRush.StateParts` in `Turn.Serve` set to "" (lockRows dropped between the board's probe and the click probe; a scratch copy of `src/OcuRush/Engine/Turn.cls` loaded into the throwaway `ocr-8-2ccr-u1`, the tree untouched) → `Test.PlayThroughRun.TestAPassingPlayThroughCoversEveryOptionAndWritesItsReport` red ("the three sync counts are all empty (no board made in that read) or all counts" on each slowest click with `"lockRows":""`, and "at least one of the slowest clicks read a board made in that read"); the repository copy loaded back.
  - mutation: `"buildAttempts": (+$Get(tAttempts)), ` removed from the probe `Reset.SyncCubes` builds → `Test.CubeBuild.TestALockLostOnTheBoardsLedgerBuildIsRetriedAfterAShortPause` red ("the ledger build took two attempts"); and `, sync attempts <s>/<b>, lock rows <n>` removed from the click line of `print_slowest` in `ci/host-timings.sh` → `tests/ci/host-timings.test.sh` red (the gate-run report test and the n/a test); each reverted, tree identical.
- AC11: one `src/OcuRush` change with the old reports -> `ci/gate.sh content` red on the engine hash.
  - mutation: this story's `src/OcuRush` changes with the committed (old) reports → `ci/gate.sh content` red for both seasons ("the report's engine hash c6c38632... is not the source's de315b8e..."); after the regeneration on fresh stacks the same gate passes. The reports are the regeneration, so nothing to revert.
  - mutation (QA): one line feed appended to `src/OcuRush/Engine/Config.cls` in a scratch copy of `ci/`, `src/` and `content/` (the tree untouched) → `ci/gate.sh content` red for both seasons ("the report's engine hash de315b8e... is not the source's b2a0b963..."); the same line feed in a file under `src/OcuRush/Test/` leaves the gate green, so the QA changes to `src/OcuRush/Test` do not stale the reports.
- AC12: none by design (a documentation AC, checked by review). `platform-facts.test.sh` passes.
- AC13: covered by the suites above.

**QA (8-2c-qa) files and results.** Files changed, each marked (QA):
- (QA) `src/OcuRush/Test/CubeBuild.cls`: new `TestLockRowsCountsOnlyFinishedRowsWithTheLockError` (a finished OK row, a finished row with another error and an unfinished lock row are not counted; a finished build row and a finished synch row with the lock error are; a row at the ID given is not), written with `Test.CubeTaskDouble.WriteBuild` and removed by the class's own clean-up.
- (QA) `src/OcuRush/Test/SeatRule.cls`: the saved and restored keys are the nine `Config.StoreSeat` writes (before: six). `TestTheLimitsAreTheDefaultsAndCanBeOverridden` calls `StoreSeat`, which also writes `logKeptDays`, `publicCallCap` and `teaserLink`, and the class left them at the defaults on an instance that stored other values.
- (QA) `tests/e2e/seat-fixtures.spec.js`: three tests (a tab opened hidden and seated by its join gets the cue; a join and a leave the proxy refuses with a 429 that is not JSON show the action line and the next press succeeds).
- (QA) `tests/e2e/support.js`: `serveFixtures` entries may be `{ status, raw, contentType }` (a body sent as it is).
- (QA) `ci/demo-test.sh`: section 10 adds 20 quick `POST /ocurush/api/seat` with no body from `127.0.0.3` (6 answered 200, 14 answered 429; the seat and the queue are emptied before and after), and its header line says so.

**QA runs.** Hermeticity, unit, on fresh stacks: `SeatHandover WorldLock SeatRule Routes CubeBuild PlayThroughRun` 85 of 85 forward, and `PlayThroughRun CubeBuild Routes SeatRule WorldLock SeatHandover` 85 of 85 reversed. Browser on fresh stacks, `motion.spec.js` then `seat-fixtures.spec.js` (7 + 40 passed) and the reverse (40 + 7 passed). `tests/ci` `demo` 41, `web` 24, `host-timings` 61, `api-docs` 45, `platform-facts` 7, `repo` 91, all passed. The four specs of the lead's list on the final tree: 158 passed. `ci/demo-test.sh`: rc 0, `elapsed=143`. `ci/gate.sh content` and `paths` PASS. Every writer of a D6 key in `ci/`, `tests/` and `src/OcuRush/Test/` was read and stores a value in range (see the QA closing summary).

## Auto Run Result

Status: done
Blocking condition: none

**Summary of the change.** Part B of the 8.2b plan, re-checked and built, plus the root redirect, the three probe fields, the `Loader` doc fix and the hosted facts.
- **Page:** the header's `#motion` button (W1 and W1b) pauses and plays the snow and the twinkle, is hidden under reduced motion and keeps its pause through a change of the preference; a tab seated while hidden shows W2 in its title until it is visible; the favicon is `web/favicon.svg` (no literal color), and the CSP is `default-src 'self'`.
- **Engine:** `WorldLock.Take(seconds)` and a handover that does not wait for the turn (`Take(0)`); `Config.Whole` for the eight seat, log and cap accessors and `WebPort`; `SynchProductCubes(Output attempts)`, `Cubes.LockRows`, `Reset.SyncCubes(cubes, Output probe)`, `Board.Compute` and `Board.Close` with a `sync` output, Turn's `StateParts` and the click probe's `synchAttempts`, `buildAttempts` and `lockRows`.
- **Proxy and docs:** the `/seat` limit (1 r/s per address, burst 5, 429, POST and DELETE only), `location = /` answering 301, `ci/host-timings.sh` printing the sync fields, `docs/api.md`, `docs/art-direction.md`, `docs/handoff/demo-deploy.md`, `docs/handoff/platform-facts.md` (M1, hosted), `ASSETS.md`.
- **Reports:** both `playthrough.json` files regenerated once on the final `src/OcuRush` (engine hash `de315b8e...`). Review patches touched only `src/OcuRush/Test`, which `engineHash` skips, so no second regeneration was needed.

**Files changed (one line each).**
- `web/index.html`, `web/js/motion.js`, `web/js/view.js`, `web/js/main.js`, `web/favicon.svg` (new): the button, the words, the title cue, the icon.
- `src/OcuRush/Api/Page.cls`: the CSP. `src/OcuRush/Engine/{WorldLock,Turn,Config,Board,Reset,PlayThrough}.cls`, `src/OcuRush/Product/Cubes.cls`: the no-wait handover, `Whole`, the probe chain. `src/OcuRush/Content/Loader.cls`: the class doc.
- `src/OcuRush/Test/{SeatHandover,WorldLock,SeatRule,Routes,CubeBuild,PlayThroughRun,ResetWorkDouble}.cls`: the pinning tests and the new signature of the double.
- `deploy/nginx-ocurush.conf`, `tests/ci/demo.test.sh`, `ci/demo-test.sh`: the `/seat` limit and the root redirect, with broken copies and a live flood.
- `ci/host-timings.sh`, `tests/ci/host-timings.test.sh`: the sync fields in the click line. `tests/ci/web.test.sh`: the one SVG namespace line and the favicon row check.
- `tests/e2e/{support,motion,frame,phases,season,seat-fixtures}.spec.js`: the browser tests. `content/{fixture-3day,rush-week}/playthrough.json`: the reports.

**Review findings.** 27 findings from four layers: high 0, medium 4, low 16, false 7 (see the Review Triage Log).
- **Patches applied (9 rows, 3 entries at medium):**
  - `Test.PlayThroughRun` now needs one numeric `synchAttempts` and `buildAttempts` among the slowest clicks (medium).
  - `Test.CubeBuild` now checks a clean sync reads 1/1/0 (medium).
  - The `/seat` capacity in the nginx sample comment and `demo-deploy.md` now says 6 and a seventh (medium; the Spec Change Log records that D5 keeps the plan's numbers).
  - The config test stores the low bound; `art_is_listed` pins the favicon row; `Test.SeatHandover` pins a join while the turn is held; `demo.test.sh` has broken copies for the seat zone's rate and a missing zone (low).
- **Deferred:** none.
- **Rejected:** every other row, each with its reason in the log (among them: the favicon's default fill is D9; `/seat/` answers 405 and is no bypass, probed; a 201-digit config value falls back with no error, measured on the slot).
- **Follow-up review recommended:** `true` in the frontmatter. Three medium entries were patched; the patched tests ran class by class on one unit stack, and the full unit suite and the browser suites were not run again after the patches (only test classes, shell tests and comments changed since).

**Verification performed.**
- **Unit:** 811 declared, 811 passed (up from 809) on a fresh `ocr-8-2c-f1`, in 9 batches, before the review patches. The loop classes passed on `u1`: SeatHandover 12, WorldLock 3, SeatRule 26, Routes 24, CubeBuild 15, PlayThroughRun 4, BoardClose 6, State 13, Reset 29, Dashboard 10, Clock 3, Boundary 19. After the review patches SeatHandover 12, SeatRule 26, CubeBuild 15 and PlayThroughRun 4 passed again (no method added, so the total stays 811). Hermeticity: `SeatHandover WorldLock SeatRule Routes CubeBuild PlayThroughRun` 84 of 84 forward and reversed on fresh stacks (before the patches).
- **Browser:** 217 passed (170 + 45 + 2 dashboard; 211 before, 4 tests added, one more than the 3 planned: the visible-tab title test); contract 37 passed. `seat-fixtures` and `motion` passed in both orders.
- **`ci/demo-test.sh`:** rc 0, `elapsed=78`, with the `/`, `/seat` (20 quick DELETEs gave 14 answers 429) and CSP probes. Not run again after the review patches, which changed only a comment in the nginx sample.
- **Content gates (first time, both passed):**

  | Season | Advance max | Click max | Reset max | Blob hash |
  |---|---|---|---|---|
  | `rush-week` (local, 2 CPUs) | 2.07 s | 0.263 s | 0.501 s | `0da31a1836cd4c6b9d03a5d395faaa124142612b` |
  | `fixture-3day` | 1.964 s | 0.228 s | 0.302 s | `b3a5cfceb7bc3cbaa8aecf9dc6d32dbbe08b3dc4` |

  No click was over 0.5 s; the slowest click of each report holds `synchAttempts` 1, `buildAttempts` 1 and `lockRows` 0.
- **Gates after the last patch:** `ci/gate.sh shell` PASS, `ci/gate.sh paths` PASS, `ci/gate.sh content` PASS. `tests/ci/demo.test.sh` 41 passed, `tests/ci/web.test.sh` 24 passed.
- **Mutations:** the ten `mutation:` lines under `## Verification` (AC1 to AC11) and the two review-pass lines under AC8 and AC10. Each was run red and reverted; the review-pass ones on scratch copies loaded into a throwaway stack, the tree untouched. `ocr-8-2c-u1` was removed (`ci/stack.sh names` shows none).
- **Hosted facts:** runs 49215864264 and 49251269085 re-read read-only with `gh run view`; the numbers match the spec. L1 (the demo host's numbers) is not done, by design.

**Where the code differed from the spec.**
- `SyncCubes` sets `probe` only on success, and `Compute` and `Close` give `sync` "" whenever no board was made.
- `Test.CubeBuild.Timed` takes an `Output result` (`Test.Clock` forbids `$ZH` in new test members), and `Test.ResetWorkDouble.SyncCubes` takes the new argument.
- Four browser tests were added, not three.
- D5's "5 visitors, a sixth refused" is one short: nginx lets 6 through in a second. The docs say 6 and a seventh (Spec Change Log).

**Residual risks.**
- The demo host's numbers (L1) and the proxy redeploy are the Contest Planner's steps; the Firefox and Safari hand check is recorded in `demo-deploy.md` (U-160).
- Dropping only the `LOCKERROR` filter from `LockRows` is not detectable without a non-lock error row in a test.
- The favicon takes the default fill (D9), dark on a dark tab bar.
