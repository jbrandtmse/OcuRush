---
title: 'Story 4.1: The page plays the season'
type: 'feature'
created: '2026-12-08'
status: 'done'
baseline_revision: '7943a8a5a4b79418229861fd609e503bb34a35f9'
baseline_commit: '7943a8a5a4b79418229861fd609e503bb34a35f9'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
  - '{project-root}/docs/api.md'
  - '{project-root}/tests/contract/state-shape.json'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** `/ocurush/` serves a placeholder: the season can only be played through the API or the scripted play-through, no browser test exists, and no test checks the state's shape from outside the container.

**Approach:** Build the page as a plain renderer of `GET /ocurush/api/state` (HTML plus ES2022 modules, no framework, no build step, no stylesheet yet). Add a pinned, test-only Playwright toolchain under `tests/` that runs on throwaway stacks. Its specs play the fixture season by keyboard, render every phase from fixtures, check the U-72 line and a tablet viewport, and check live replies and every fixture against `tests/contract/state-shape.json`. `ci/gate.sh` gains the suites `contract` and `browser`.

## Boundaries & Constraints

**Always:**
- **The page calls only four routes**, all under `/ocurush/api`: `GET /state`, `POST /game`, `POST /day/advance` and `POST /scenes/<sceneId>/choice` (the id passed through `encodeURIComponent`). It makes them from one module, same origin, with no credential and no header beyond `Content-Type`.
- **What the page shows from the server.** It shows the server's text fields as they are: `text.*`, option `label` and `letter`, `outcome`, `message`, figure `label` and `text`, result `lines[].text`, consequence `text`, `weather.text` and error `message`. It never shows a figure's `value`, and it computes no count, sum or date difference.
- **Phase decides; the page holds no rule.** Which controls appear follows only the reply's fields, as the rendering table in Design Notes gives them: `phase`, `game.day`, scene `status`, decision `status`, `productStatus`, and whether `board` or `result` is null.
- **Page-authored words** are exactly the list under R-1, in plain US English with no digit. The day line is `game.date` written by `Intl.DateTimeFormat('en-US', {weekday:'long', month:'long', day:'numeric', timeZone:'UTC'})`. If the date does not parse, the day line is empty.
- **Server text never becomes markup.** All of it goes in through `textContent` or `createTextNode`.
- **Reads are sequential.** The next read is scheduled only after the previous answer; reads never overlap. The intervals are 250 ms while the day is being raised, a decision is `pending`, or an action has just been sent; 1 s while any `productStatus` is `awaiting`; 5 s while a settled day's `board` is null, after a network failure, or in an unknown phase. Otherwise the page does not read. `409 busy` on a read is retried after 1 s.
- **Keyboard use.** Every action is a `<button>`. "New game" is the first focusable element. After a render that removes the focused control, or a change of phase or day, focus moves to the first enabled option of the first open scene, else "Next day", else "New game". A read that changes nothing shown changes no DOM node, so a poll never steals or drops focus.
- **The page is never blank.** It shows the loading line before the first answer. An error answer shows the server's `message`. A network failure shows the R-1 line. An unknown phase (`queue` included) shows the waiting line and "New game".
- **Every Playwright test is self-contained.** It starts its own new game, or serves its own fixtures, and passes alone and in either order. The suite runs with one worker against a stack at `http://127.0.0.1:<port>`, and a network guard fails any test whose page requests something outside that origin or outside the routes above (page files under `/ocurush/` excepted).
- `@playwright/test` is pinned at exactly `1.65.2`, with `tests/package-lock.json` committed. Browsers and `node_modules` are installed once, on the host, by `ci/e2e-setup.sh`. No test run installs, downloads or reaches the forecast service: stacks use the `test` profile, which runs weather in recorded mode.

**Never:**
- No game rule, score, threshold or option outcome in JavaScript. No digit in a page-authored string. No `innerHTML`, `outerHTML`, `insertAdjacentHTML`, `document.write`, `eval` or `new Function`. No `localStorage`, `sessionStorage` or cookie: the page stores nothing (4.2 adds the seat token).
- No color, font, spacing or motion value anywhere in `web/` (4.3 owns `web/theme/tokens.css`), no art or placeholder (4.4), no "What is real here" panel (7.2), no seat, queue or heartbeat (4.2). No visual-regression or screenshot test.
- No change under `src/OcuRush/`, so no new web application, role, resource, grant or header. No change to `docs/api.md` or the shape file. NFR1's targets and the gate's limits stay as they are.
- No external URL in `web/`. No new dependency beyond the three packages under R-3. No test on the dev slot.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| No game | `GET /state` → `409 no-game` | Server message, plus "New game" (focused) | none |
| Day 0 | `dayStart`, `day` 0 | Day line, the day-0 line, and "Next day" | none |
| Raising | `dayStart`, `day` ≥ 1 | Day line, weather line if `weather.text`, the overnight section, and the raising line; reads every 250 ms | none |
| Open scenes | `scenes`, scene `ready`, decision null | Kind heading, the three texts, and option buttons `<letter>. <label>` | none |
| Choice sent | Enter on an option → `202` | That scene's options are `aria-disabled`, the pending line shows, and the page reads every 250 ms until `applied` | `409` or `400`: server message, options enabled again |
| Applied | decision `applied` | "Your choice: <letter>. <label>", the `outcome` text and the `productStatus` words | none |
| Not in time | decision `failed`, scene `ready` | The not-in-time line, and the options enabled again | none |
| Scene failed | scene `failed` | Its `message` (the R-1 fallback if empty), no options | none |
| Day settled | `outcome`, `board` set | The board heading, each figure as `label` and `text`, and "Next day" | none |
| U-72 | `outcome`, `board` null | The U-72 line and "Next day"; reads every 5 s while null | none |
| Season over | `seasonEnd`, `result` set | Board, result heading, each `lines[].text`, and "New game" | none |
| Season over, no result | `seasonEnd`, `result` null | The last-day line and "New game" (never "Next day") | none |
| Stopped reset | `resetting` | The resetting line and "New game" | none |
| Busy or no network | `409 busy`, or the fetch throws | Last render kept. A network failure shows the network line | Retry after 1 s (busy) or 5 s (network); actions are never retried by themselves |

</intent-contract>

## Code Map

- `web/index.html` -- the placeholder (11 lines). Keep `<h1>OcuRush</h1>` byte for byte: `ci/install-test.sh` l.378-384 greps for it on `/ocurush/` and `/ocurush/index.html`.
- `src/OcuRush/Api/Page.cls` -- serves `web/` at `/ocurush` (read only, unchanged). `FilePath` accepts `[A-Za-z0-9._/-]`; `.js` is served as `application/javascript` (`%CSP.StreamServer.FileClassify`, l.226 in `irislib`). Use `.js`, never `.mjs`. `/ocurush/missing.js` must stay absent (install test).
- `src/OcuRush/Api/Game.cls` l.56-62 -- the route map the page consumes. `docs/api.md` gives the answers, the errors, the phase table and the decision semantics (`failed` after 15 s, "choose again").
- `src/OcuRush/Engine/State.cls` l.99-103 -- `outcome` is a string only while `applied`. The shape allows an object; render strings only.
- `src/OcuRush/Engine/Board.cls` l.1-11 -- `board` null after a failure, one try per read, at most `ATTEMPTS` (3). `Test.BoardBound:TestARepeatingBoardFailureEndsWithNoBoardAndTheDayPlaysOn` pins the server side.
- `src/OcuRush/Test/Shape.cls` -- the ObjectScript checker of the shape file's keyword subset (`KEYWORDS`; an unknown keyword is itself a fault; no `additionalProperties`). The JS checker follows it rule for rule.
- `src/OcuRush/Test/ApiCase.cls` l.153-170 -- in-container `AssertFits` of live replies. Unchanged; the host-side contract spec adds the outside view (AD-9, AD-12).
- `src/OcuRush/Install/Installer.cls` l.19 and l.238 -- the `test` profile: `fixture-3day`, weather `recorded`.
- `Dockerfile` -- `COPY web` comes before the install `RUN`, so any page edit re-runs the whole install. `Installer.cls` reads nothing from `web/` (only its l.29 doc comment names it).
- `.dockerignore` -- `tests/*` is excluded except `tests/contract`, and `**/node_modules` is excluded. So `tests/package.json` never enters the image, and `tests/contract/*.js` does (harmless).
- `ci/stack.sh` -- `up <key> <purpose>` prints `web=127.0.0.1:<port>`; `down <name>`; at most two stacks.
- `ci/unit-test.sh` l.26-50 -- the pattern for an optional external stack (`OCR_UNIT_STACK` name check) and for removing only the stack the script started. `ci/bounded.sh` provides `run_bounded`.
- `ci/gate.sh` -- `SUITES="shell unit install content paths"`; "a story that adds a gating suite appends it".
- `tests/ci/repo.test.sh` l.80-94 (`gate_lists_five_suites`, `gate_suites_run_their_scripts`) -- pins the suite list text and each `suite_*` line (shared surface). `tests/ci/lib.sh` provides `check`, `out_has` and `finish`. `tests/ci/unit-test.test.sh` shows the stub-`docker` pattern.
- `.gitignore` -- already ignores `node_modules/`. Add `tests/test-results/` and `tests/playwright-report/`.
- `content/fixture-3day/` -- 3 days (2026-12-14 to 2026-12-16) and 6 scenes per game (18 `clickToApplied` samples over 3 games). The report's maxima: advance 2.314 s, click to applied 0.344 s.
- Host (measured 2026-12-08): Node v26.8.1, npm 11.19.0. `npm view`: `@playwright/test@1.65.2` → `playwright@1.65.2` → `playwright-core@1.65.2`, all Apache-2.0, `engines.node >=20`, no optional dependencies. The host's Playwright browser cache holds only older revisions, so setup downloads once.

## Tasks & Acceptance

**Execution:**
Order: the toolchain (Tasks 6-7, 16-17) may be built first so that specs run as soon as they exist; the numbering groups by area.

1. `Dockerfile` -- move `COPY ... web /opt/ocurush/web` after the install `RUN`, beside `COPY tests/contract`, and update the header comment. Page edits then rebuild only the last layers.
2. `web/index.html` -- the page shell:
   - `lang="en-US"`, the viewport meta, `<link rel="icon" href="data:,">` (no favicon request) and `<script type="module" src="/ocurush/js/main.js">`;
   - the header holds `<h1>OcuRush</h1>` and the "New game" button (the first focusable element), then a `role="status"` line and `<main>`;
   - the `<noscript>` line from R-1;
   - absolute `/ocurush/` paths throughout.
3. `web/js/api.js` -- the state client, the only module that calls `fetch`. Its exports are `readState()`, `newGame()`, `advance()` and `choose(sceneId, optionId)`. Each returns `{ok, status, body}`, or `{network:true}` when `fetch` throws. The base is `/ocurush/api`, and 4.2 adds its header here only.
4. `web/js/view.js` -- pure DOM building from a state, or an error body, following the rendering table. It produces one stacked page in flow order: day line, weather line, overnight, scenes, board or U-72 line, result or last-day line, actions. Every node carries a stable `data-key` (for example `option:<sceneId>:<optionId>`, `next-day`, `new-game`). All page words live in one exported frozen `WORDS` object.
5. `web/js/main.js` -- the read loop and the actions:
   - the intervals and sequential reads from Always;
   - an action marks its control `aria-disabled` and ignores repeats until answered;
   - re-render only when the rendered model changes, keyed by `data-key`;
   - the focus rules from Always.
6. `tests/package.json`, `tests/package-lock.json` -- `{"name":"ocurush-tests","private":true,"type":"module","license":"MIT","engines":{"node":">=26"},"devDependencies":{"@playwright/test":"1.65.2"}}`. Make the lockfile with `npm install --prefix tests --save-exact --ignore-scripts`; it lists exactly the three packages.
7. `tests/playwright.config.js` -- shared settings:
   - one worker, not `fullyParallel`, `retries: 0`, the `list` reporter, `outputDir: 'test-results'`, and trace, screenshot and video `off`;
   - `baseURL` from `OCR_BASE_URL`; the config throws unless it matches `^http://127\.0\.0\.1:[0-9]+$`.

   The projects:
   - `contract` (`testDir: 'contract'`, no browser);
   - `desktop` (`testDir: 'e2e'`, Chromium, 1280×800, ignores `tablet.spec.js`);
   - `tablet` (`testDir: 'e2e'`, matches only `tablet.spec.js`, Chromium, 820×1180, `hasTouch`, `isMobile`).
8. `tests/contract/shape.js` -- `check(value, schema)` returns a list of faults, applying exactly `Test.Shape`'s keywords and rules, an unknown keyword included. `loadStateShape()` reads `tests/contract/state-shape.json` from the repository.
9. `tests/contract/contract.spec.js` -- three groups of tests:
   - **(a) the checker:** a missing required key, a wrong type, a value outside an enum, and an unknown keyword each give a fault; a valid state gives none.
   - **(b) the fixtures:** every `tests/e2e/fixtures/state-*.json` fits the shape. Every `error-*.json` is `{error:{code,message}}` with non-empty strings and a code that `docs/api.md`'s error table lists.
   - **(c) the live replies:** it plays `fixture-3day` through the API over HTTP: `POST /game`; `GET /state` at day 0; then for each day, advance, read until `scenes`, choose option A of each open scene, and read until `outcome` or `seasonEnd`. Each `GET /state` reply in every phase reached must fit the shape (`dayStart`, `scenes`, `outcome` and `seasonEnd` at least, with `result` non-null at the end). Each `202` reply's `decision` must fit the shape's decision schema, and the `409 season-over` from one more advance must be a well-formed error.
10. `tests/e2e/fixtures/` -- `state-*.json`, hand-trimmed from live `fixture-3day` replies, for: day 0, raising (with an overnight consequence and an empty one), scenes (two ready scenes, a non-damp weather line), pending, not-in-time, scene failed, outcome (figures whose `text` differs from `value`, and one decision for each of the four `productStatus` values), outcome with board null, season end, season end with result null, resetting, and phase `queue`. Plus `error-no-game.json` and `error-busy.json`.
11. `tests/e2e/support.js` -- extends Playwright's `test` with an automatic network guard that aborts and records any request outside the base origin's `/ocurush/` page files and the four routes, then asserts none was recorded. It also exports `serveFixtures(page, plan)`, which answers `/ocurush/api/**` from the fixtures in sequence.
12. `tests/e2e/season.spec.js` -- the live play-through, keyboard only:
    - `page.keyboard` alone after `goto`: Tab, then expect "New game" focused, then Enter;
    - each choice expects the focused option, uses Enter, and at least one choice uses Tab to reach option B;
    - for each choice, wait for the page's own `/state` answer with that decision `applied`, then expect its `outcome` text and one of the four `productStatus` phrases;
    - each day's board shows every figure's `label` and `text` from the page's own answer;
    - at `seasonEnd`, every `result.lines[].text` shows, and within 25 s the last choice reads the confirmed (or repaired) words;
    - record each click-to-outcome-shown time as an annotation (no assertion).
13. `tests/e2e/board-null.spec.js` -- U-72 live: `page.route('**/ocurush/api/state')` fetches the real answer and nulls `board` when the phase is `outcome`. Expect the U-72 line, and that the body text is not empty. Enter on the focused "Next day" then shows the next day from the real server.
14. `tests/e2e/phases.spec.js` -- fixture-driven tests, one per matrix row (no live game):
    - the rendering-table checks: which controls show for each phase;
    - the sentinel check: figure `text` is shown and `value` never is;
    - the no-digit check: every fixture with each string's digits replaced by `x` (except `game.date`) renders with no digit outside the day line;
    - each R-1 string appears where the table puts it, and the last-day variant never offers "Next day".
15. `tests/e2e/tablet.spec.js` -- DW-15 (tablet project): a new game, the first day, one option tapped and its outcome shown (all by `tap()`), and `scrollWidth <= clientWidth` at each step. If that needs a layout rule, add `web/theme/layout.css` with layout properties only (no color, font, length or animation value).
16. `ci/e2e-setup.sh` -- the one-time host setup, which needs the network:
    - it checks `node -v` ≥ 26;
    - it runs `npm ci --prefix tests --ignore-scripts --no-audit --no-fund`, then `node tests/node_modules/@playwright/test/cli.js install --only-shell chromium`;
    - it is never called by a test run, the gate or CI.
17. `ci/e2e.sh` -- `ci/e2e.sh <contract|browser> [spec...]`:
    - it refuses an unknown suite (exit 2);
    - it fails before any docker call when Node is under 26, when `tests/node_modules/@playwright/test` is not version 1.65.2, or, for `browser`, when the Chromium executable is missing; the message names `ci/e2e-setup.sh`;
    - it uses the stack `OCR_E2E_STACK` (an `ocr-*` name, checked as `unit-test.sh` checks its own, running, never started or removed), else starts `ocr-${OCR_STORY_KEY:-gate}-<suite>` with `ci/stack.sh` and removes it on exit;
    - it waits for `GET /ocurush/api/health` 200, then runs `node tests/node_modules/@playwright/test/cli.js test --config tests/playwright.config.js` with the project `contract` (or `desktop` and `tablet` for `browser`) and the specs given, with `OCR_BASE_URL` set, bounded by `OCR_E2E_TIMEOUT` (default 600 s, `run_bounded`).
18. `ci/gate.sh` -- set `SUITES="shell unit install content paths contract browser"`, add `suite_contract() { bash "$REPO/ci/e2e.sh" contract; }` and `suite_browser() { bash "$REPO/ci/e2e.sh" browser; }`, and add Node 26 and the one-time setup to the header's needs.
19. `tests/ci/repo.test.sh` -- the suite-list check names the seven suites, and the scripts check includes the two new `suite_*` lines.
20. `tests/ci/e2e.test.sh` (new) -- runs with a stub `docker` and scratch trees, with no Docker and no Node needed. Its checks:
    - an unknown suite exits 2;
    - a non-`ocr-*` `OCR_E2E_STACK` is refused before any docker call;
    - missing `node_modules`, or a `@playwright/test` version other than 1.65.2, fails with the setup message and no docker call;
    - an external stack gets no `up` and no `down`.
21. `tests/ci/web.test.sh` (new) -- static checks of `web/`:
    - none of the forbidden calls or storage APIs (Never) in `web/js`;
    - `fetch(` only in `web/js/api.js`;
    - no `http://` or `https://` in `web/`;
    - only `.js` modules under `web/js`;
    - no non-ASCII byte in `web/js` (Rule 14);
    - every `WORDS` value is free of digits.
22. `ci/install-test.sh` -- l.383's message: "did not answer the placeholder page" becomes "did not answer the page". The check itself is unchanged.
23. `.gitignore` -- add `tests/test-results/` and `tests/playwright-report/`.

**Acceptance Criteria:**
- **AC1.** Given the page at `/ocurush/` on a `test`-profile stack, when it is opened, then every phase and the no-game, busy and network states render as the rendering table says, from the state alone, with only R-1's page words; figure `value`s are never shown, and no digit appears outside the day line when the server's strings hold none (`phases.spec.js`).
- **AC2.** Given an open scene, when the player chooses, then the page reads every 250 ms until the decision is `applied`, shows its `outcome`, and shows the `productStatus` phrase quietly. A `failed` decision offers the options again (`season.spec.js`, `phases.spec.js`).
- **AC3.** Given a fresh `fixture-3day` game in Chromium over real HTTP as the unauthenticated web user, when the suite plays by keyboard only, then it goes from "New game" to the season's result, each outcome is shown after `applied`, and each day's board and the result lines appear (`season.spec.js`). (Integration: the page consumes the real routes; Rule 3.)
- **AC4.** Given `tests/e2e/fixtures/`, when the contract spec runs, then every state fixture fits `tests/contract/state-shape.json` and the checker rejects each of its four negative cases (`contract.spec.js` (a, b)).
- **AC5.** Given a live stack, when the contract spec plays the fixture through the API, then every `GET /state` reply (`dayStart`, `scenes`, `outcome`, `seasonEnd`) and every `202` decision fits the shape file (`contract.spec.js` (c)).
- **AC6 (U-72).** Given a settled day whose `board` is null, when the page renders, then it shows the U-72 line and "Next day", and Enter advances; on the last day it shows the last-day line and no "Next day" (`board-null.spec.js`, `phases.spec.js`).
- **AC7 (DW-15).** Given the tablet project, when a day is played by touch, then the choice and outcome work, and the page never scrolls sideways (`tablet.spec.js`).
- **AC8.** Given any browser spec, when the page runs, then it requests nothing outside the stack's origin and the four routes (network guard), and `web/` passes `tests/ci/web.test.sh`.
- **AC9.** Given `ci/gate.sh`, when it lists its suites, then it lists `contract` and `browser`, and `ci/e2e.sh` refuses a missing setup, a wrong pin and a non-`ocr-*` stack before touching Docker (`repo.test.sh`, `e2e.test.sh`).

### Review Findings

Code review 2026-12-08 (full mode; layers Blind Hunter, Edge Case Hunter, Verification Gap, Acceptance Auditor). Fields: severity | fix-risk | footprint | spec-status.

- [x] [Review][Patch] The no-game state also shows the unknown-phase line "Waiting for the game." although no read follows (AC1, rendering table row `409 no-game`) — med | low | in-story | clear [web/js/main.js:43]
- [x] [Review][Patch] `serveFixtures` takes every `/ocurush/api/**` request before the network guard, so a fifth route or another origin in a fixture test is never a guard failure (AC8) — med | low | in-story | clear [tests/e2e/support.js:67]
- [x] [Review][Patch] The "no credential" check cannot fail: `request.headers()` leaves cookie headers out and the context holds no cookie, so `credentials: 'omit'` is unpinned — med | low | in-story | clear [tests/e2e/phases.spec.js:192]
- [x] [Review][Patch] "Last render kept" on busy and on network failure is never observed: the read after the failure brings the same fixture back before the assertion (I/O matrix row "Busy or no network") — med | low | in-story | clear [tests/e2e/phases.spec.js:336]
- [x] [Review][Patch] "Actions are never retried by themselves" has no assertion — med | low | in-story | clear [tests/e2e/phases.spec.js:207]
- [x] [Review][Patch] Nothing checks that reading stops once the board or the result is there (rendering table rows `outcome`, `seasonEnd`) — med | low | in-story | clear [tests/e2e/phases.spec.js:504]
- [x] [Review][Patch] The clock tests run on a clock that keeps moving and wait a fixed 300 ms instead of the first render; the "not before" margin is a few hundred ms, and the group comment "no wait of real seconds" is wrong — med | low | in-story | clear [tests/e2e/phases.spec.js:500]
- [x] [Review][Patch] The 250 ms and 1 s read intervals are bounded so loosely (under 900 ms; 800-1600 ms) that a page reading at 800 ms passes AC2 — med | low | in-story | clear [tests/e2e/phases.spec.js:98]
- [x] [Review][Patch] "If the date does not parse, the day line is empty" has no test — med | low | in-story | clear [web/js/view.js:55]
- [x] [Review][Patch] "Scene failed: no options" cannot fail: both failed scenes of the fixture have `options: null` — med | low | in-story | clear [tests/e2e/fixtures/state-scene-failed.json]
- [x] [Review][Patch] The re-read after New game is never observed: every New-game test opens on day 0 and returns to day 0 — med | low | in-story | clear [tests/e2e/phases.spec.js:364]
- [x] [Review][Patch] `tablet.spec.js` taps one option and stops, so AC7's "a day is played by touch" and the sideways check never reach the board — med | low | in-story | clear [tests/e2e/tablet.spec.js:30]
- [x] [Review][Patch] `board-null.spec.js`'s route handler throws on a reply that is not a state (`409 busy`), and its `read()` returns a non-200 body unchecked — low | low | in-story | clear [tests/e2e/board-null.spec.js:41]
- [x] [Review][Patch] `web.test.sh` scans only `web/js/*.js` (not its folders) and misses `Function(` without `new` and a string given to `setTimeout`/`setInterval` — low | low | in-story | clear [tests/ci/web.test.sh:27]
- [x] [Review][Patch] Seven `web.test.sh` patterns have no negative case (`DOMParser`, `createContextualFragment`, `srcdoc`, `EventSource`, `cssText`, `adoptedStyleSheets`, `createElement(style)`) although the record says each has one — low | low | in-story | clear [tests/ci/web.test.sh:29]
- [x] [Review][Patch] `tests/ci/e2e.test.sh` and `tests/ci/web.test.sh` are committed 100644; every other `*.test.sh` is 100755 — low | low | in-story | clear [tests/ci/e2e.test.sh]
- [x] [Review][Patch] The unknown-phase test's title claims a 5 s read it does not check — low | low | in-story | clear [tests/e2e/phases.spec.js:321]
- [x] [Review][Defer] `contract.spec.js` and `season.spec.js` expect `POST /day/advance` 200 right after a day's last choice; a `409 busy` there (the turn lock's 5 s wait, DW-105) would turn them red [tests/contract/contract.spec.js:127] — deferred: maybe-false (med if real; not seen in this review's or earlier runs); ledgered as a DW-105 occurrence (owner 4-2)
- [x] [Review][Defer] `index.html`'s `data:` favicon (Task 2) is not `'self'`, so DW-166's later `default-src 'self'` policy needs `img-src 'self' data:` or a same-origin icon [web/index.html:7] — deferred: low, by-design for 4.1 (Task 2 requires it); ledgered as a DW-166 occurrence (owner 8-2), inference

Patched: 17 entries (12 medium, 5 low), each re-run green on a fresh stack and mutation-checked (see `## Verification`, code review block). Deferred: 2 (ledger occurrences on DW-105 and DW-166). Layer findings: 48 (Acceptance Auditor 8, Blind Hunter 11, Edge Case Hunter 14, Verification Gap 15). Rejected: 20 findings in the 15 lines below. High: 0.

Rejected:
- low (AA) A failed `GET /state` other than busy or no-game is read again every 5 s: the R-1 line the page shows for such an answer says "The page keeps trying", so stopping would make it false.
- low (AA) `ci/e2e.sh` does not force the `test` profile: it inherits `OCR_STACK_PROFILE` as `ci/unit-test.sh` does, an operator's deliberate choice (8.2 may run the suite on a `demo` stack).
- low (AA) `tests/ci/local-paths.test.sh` is missing from the Manual checks list; (AA) the rendering table's day-0 row omits the header's New game: the fix edits the spec.
- false (AA) `tests/contract/*.js` enter the image: R-2 covers Node, `node_modules` and the browser; the Code Map accepts the two files.
- low, by-design (BH, EC) `resetting` read while a reset is in progress shows the stopped-reset line and schedules no read: the rendering table and R-1 fix both; changing them is public text. Reopen if a playtest sees the line during the page's own New game.
- low, by-design (BH) focus parks on New game while the day is raised: the spec's focus rule; `POST /day/advance` answers after raising, so the next read shows scenes.
- low, wontfix-theoretical (BH) `patch()` moving a focused node blurs it: real only if the server reorders a day's scenes between reads.
- low (BH) a missing `jq` gives the setup advice: `jq` is a stated need of `ci/gate.sh` and `ci/e2e.sh`.
- low (EC) a `fetch` that never settles; (EC) prototype keys as `scene.kind`: the implement stage's triage rejected both; no new evidence.
- low, wontfix-theoretical (EC) duplicate `data-key`s: the server's ids are unique per day.
- false (EC) a decision that turns `failed` makes `contract.spec.js` run out of tries and `season.spec.js` wait until its timeout: a choice not carried out in 15 s is a product fault the live runs must report.
- low, wontfix-theoretical (EC) TERM sent to `ci/e2e.sh` alone leaves Playwright running until the watchdog; (EC) a Linux host without Chromium's libraries: the host is macOS and CI runs no Playwright (AD-12).
- low (EC) `shape.js` skips a keyword whose value has the wrong JSON type: `Test.Shape` does the same; changing the twin alone is drift (Rule 2).
- low, wontfix-accepted (VG) `ci/e2e-setup.sh` has no stub test (its `--ignore-scripts` and Node check): about 25 lines; reopen_if the lockfile gains a package with an install script or the setup's npm or install arguments change.
- low (VG) a `mutation:` line per AC clause (no-game, not-in-time, "Enter advances"): Rule 19 asks one per AC, as the implement stage's triage ruled; this review adds lines for the tests it changes.

## Spec Change Log
- 2026-12-08 (lead, spec validation): added `### Lead rulings` (R-1 U-81, R-2 U-82, R-3 U-83 kept as written; one story; CSP routed to 8.2).

## Review Triage Log

### 2026-12-08 - Review pass
- verdicts: Blind Hunter 13, Edge Case Hunter 15, Verification Gap 12 (7 main, 5 other), Intent Alignment 0 findings (descriptive); high 0, medium 7 (grouped into 7 entries), low and false as marked per row. Rows below group findings that share a root cause.
- findings:
  - `[medium]` `[patch]` (Blind, Edge, Gap) `unrouteAll` removes the network guard for the second half of three phases tests - fixed: `serveFixtures` returns `dispose()` that removes only its own route; the three sites use it.
  - `[medium]` `[patch]` (Blind, Gap) an unplanned route in a fixture plan fell through to the live stack - fixed: it is aborted and listed in `serve.unplanned`; the refusal test asserts it is empty.
  - `[medium]` `[patch]` (Blind, Edge, Gap) `season.spec.js` counted options before the page rendered them - fixed: waits for the first enabled option each day.
  - `[medium]` `[patch]` (Edge) live reads in `contract.spec.js` and `board-null.spec.js` fail on a `409 busy` - fixed: retried up to 20 times at 250 ms.
  - `[medium]` `[patch]` (Gap) no test pins the headers, credential or `encodeURIComponent` rule - fixed: new test with a scene id `a b/c` asserts the path and the request headers.
  - `[medium]` `[patch]` (Gap) "no read" and "reads every 5 s" rows were pinned only by a 0.9 s wait - fixed: `page.clock` tests for four quiet states and three 5 s states.
  - `[medium]` `[patch]` (Gap) the UTC rule of the day line was unpinned on a UTC runner - fixed: `timezoneId: America/Los_Angeles` in the config.
  - `[low]` `[patch]` (Edge) a `409 busy` left the network line shown - fixed: `main.js` clears the read notice on busy.
  - `[low]` `[patch]` (Blind, Edge, Intent) `web.test.sh` missed other network APIs and style values set from script - fixed with negative cases.
  - `[low]` `[patch]` (Gap) `e2e.sh`'s refusal of a stack with no 127.0.0.1 address was untested - fixed with a stub case; the health-never-200 and time-limit branches take 60 s of real waiting and are rejected below.
  - `[low]` `[reject]` (Gap) health-never-200 and time-limit branches of `e2e.sh` untested; `e2e-setup.sh` untested - the fix needs a 60 s real wait or the network; reopen if a gate run hangs without a message.
  - `[low]` `[reject]` (Blind) timing assertions could flake on a loaded host - margins are wide and the cadence tests now run on a fake clock; the real-time U-72 gap check (4.5 to 6.5 s) is the one left.
  - `[low]` `[reject]` (Blind) 100 s per-test timeout - the live tests take 7 to 18 s.
  - `[false]` `[reject]` (Blind, Edge) the page stalls in `scenes` with nothing pending - `docs/api.md` derives `phase` from the scenes, so the read that shows the last decision `applied` shows `outcome`; the live season passes six times.
  - `[low]` `[reject]` (Blind, Edge) raising can poll forever at 250 ms, and a hidden tab keeps polling - the spec fixes these intervals; `POST /day/advance` finishes raising.
  - `[low]` `[reject]` (Blind) no live region for screen readers, 4.3's frame; (Blind) New game has no confirmation - not in the spec, and R-1 allows no other page text.
  - `[low]` `[reject]` (Blind) a non-JSON error shows the network line - R-1 allows no further text.
  - `[low]` `[reject]` (Blind) no test ties `shape.js` to `Test.Shape` - by design (decision 9: the negative cases pin the rules).
  - `[low]` `[reject]` (Blind) the new suites are not in CI - AD-12 keeps Playwright out of the amd64 workflow.
  - `[low]` `[reject]` (Blind) the Playwright pin is in three places - `e2e.sh` refuses a mismatch with the setup message.
  - `[low]` `[reject]` (Edge) a `fetch` that never settles stalls reads - a timeout would abort the long `POST /day/advance`; no case shown.
  - `[low]` `[reject]` (Edge) `scene.kind` such as `constructor` prints a function; options all malformed leave an empty fieldset - the server's shape rules those out (theoretical).
  - `[low]` `[reject]` (Edge) `STARTED` is set after `stack.sh up` returns; Chromium check reads the install marker, not the executable - Playwright writes the marker after a full install, and `ci/stack.sh` removes its own failed start.
  - `[low]` `[reject]` (Edge) `cache: 'no-store'` on the state read - the live polling shows fresh state; no intermediary exists.
  - `[low]` `[reject]` (Gap) mutation lines cover one case per AC, not each row - Rule 19 asks one per AC.
  - `[low]` `[reject]` (Gap) day-zero line visible before New game is pressed; redundant busy guards; source-text assertions; no test for the Dockerfile layer order - the `started` response status carries the first, the spec accepts the rest.
  - `[false]` `[reject]` (Gap) AC with no mutation line - all nine ACs have one.
  - Intent audit: descriptive; its one divergence with a gap (style values set from script, not scanned) is the `web.test.sh` patch above; the rest (fixture versus live surface, hybrid U-72 evidence) is the spec's decisions 5 and 9.

## Design Notes

### For the lead's ruling (veto window; planned in full, built as written unless vetoed)

**R-1. Page-authored public text (every word the page shows that the server does not send).**

| Key | Exact words |
|---|---|
| title, h1 | `OcuRush` (unchanged) |
| noscript | `This game needs JavaScript to run.` |
| loading | `Loading the game.` |
| networkRead | `The game could not be reached. The page keeps trying.` |
| networkAction | `The game could not be reached. Try again.` |
| newGame (button) | `New game` |
| nextDay (button) | `Next day` |
| dayZero | `The season starts with the next day.` |
| raising | `Getting the day's scenes ready.` |
| overnight (heading) | `Overnight` |
| overnightEmpty | `Nothing came back from earlier choices overnight.` |
| weather (label before `weather.text`) | `Weather:` |
| kind headings | supplier `Supplier`; expiry `Expiring stock`; humidity `Humidity`; any other `Scene` |
| options (group legend) | `Choose one` |
| option button | `<letter>. <label>` (the separator `. ` only) |
| pending | `Carrying out your choice.` |
| chosen | `Your choice: <letter>. <label>` |
| notInTime | `Your choice was not carried out in time. Choose again.` |
| sceneFailed (only if `message` is empty) | `This scene could not be played.` |
| productStatus awaiting | `Waiting for the warehouse system to confirm.` |
| productStatus confirmed | `Confirmed by the warehouse system.` |
| productStatus actionError | `Not confirmed by the warehouse system yet. It is checked again when the next day starts.` |
| productStatus repaired | `Confirmed by the warehouse system on a later check.` |
| board (heading) | `The day's board` |
| **U-72 line** | `The day's board could not be loaded, but you can still go on to the next day.` |
| lastDayNoResult | `The season's result could not be loaded. You can start a new game.` |
| result (heading) | `The season's result` |
| resetting | `The last reset did not finish. Start a new game to go on.` |
| waiting (unknown phase) | `Waiting for the game.` |
| day line | `game.date` as `Intl` en-US writes it (for example "Monday, December 14"); no page words |

Why the words are true:
- "warehouse system" is the product as the player meets it. The product is not named, so no trademark sits in a status line; 7.2's panel names it.
- The actionError line says what `POST /day/advance` does: it repairs before its first phase.
- The U-72 line is the owner's condition word for word in spirit: it says the board could not be loaded and that the player can still go on.
- **The last-day line is needed because the U-72 line would be false on the season's last day:** the server answers `season-over` there, so the player cannot advance. Under default (5) the page shows this line on `seasonEnd` with `result` null; the U-72 line shows only on `outcome`. This applies the owner's condition (U-72) and is flagged here.

**R-2. Dependencies.**
- Committed: `tests/package.json` and `tests/package-lock.json`. The lockfile holds `@playwright/test` 1.65.2, `playwright` 1.65.2 and `playwright-core` 1.65.2, all Apache-2.0 and measured with `npm view`. The epic names the first; the other two are its fixed transitive dependencies. `optionalDependencies` came back empty.
- Host-only, never committed or shipped:
  - Node.js 26 (the spine's Stack row; host v26.8.1);
  - the Chromium headless shell that Playwright 1.65.2 names, downloaded once by `ci/e2e-setup.sh` into the host's Playwright cache. Chromium's license is BSD-3-Clause; that the build is Chrome for Testing-based is (inference) and was not measured.
- Network is used once, at setup, on the host (npm registry and Playwright's download host). Test runs, the gate and CI install nothing; `ci/e2e.sh` checks and refuses.
- The amd64 workflow is unchanged, with no Playwright in CI (AD-12).

**R-3. Serving and security: nothing new is granted.**
- `/ocurush` is the existing unauthenticated application `OcuRush.Api.Page` (Story 1.4): `MatchRoles :OcuRushPlayer`, `UseSession 0`, GET only, the files of `web/`.
- No new web application, role, resource, grant, header or stored data. `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` and `TestPageApplication` are untouched and stay green.
- **No Content-Security-Policy header in this story.** Adding one means changing `Api/Page.cls` (non-test source: a content-gate rerun and a new `engineHash`).
- The page needs no inline script or style and loads only same-origin files, so a `default-src 'self'` policy can be added later without changing the page (recommended at 8.2's demo hardening, inference).
- The guard used instead: text only through `textContent` (`web.test.sh`), and the network guard in every browser spec.

### Decided in-stage (each reversible inside this story)
1. **Node project under `tests/`**, not at the repository root: test-only, outside the image (`.dockerignore`), fewer root files for judges.
2. **No stylesheet.** Browser defaults give a visible focus ring and system fonts. The frame, tokens and the 3 px ring are 4.3's. The one exception is `web/theme/layout.css`, only if the tablet check needs it (Task 15).
3. **No art and no placeholder** (4.4's AC), and no `real` panel (7.2). The game stays playable as text.
4. **One stacked page in UX-DR5's flow order.** The phase decides only the waiting lines and which action shows. 4.3 restyles it.
5. **U-72's live evidence nulls `board` in transit** (`route.fetch`) on a real stack. No route can make the product fail a board, and `BoardBound` already pins the server side. The page, its files and every other answer are real.
6. **Chromium only**; the tablet is emulated (viewport, touch, mobile) in Chromium. A WebKit download for DW-15 is not worth a second browser.
7. **Click-to-outcome-shown is recorded, not asserted.** NFR1 measures it first at the page, and the gate's limits stay where they are.
8. **`Dockerfile`: `COPY web` after the install step** (Task 1). No AD changes, and the installer reads nothing from `web/`.
9. **A JS copy of `Test.Shape`'s rules** (Rule 2): Node on the host cannot call the ObjectScript checker. Both read the one shape file, and the checker's negatives pin it.
10. **The story fits one pass.** It is mostly static JavaScript and tests, with no ObjectScript. If the lead prefers a split, the fallback is 4.1 (renderer, fixtures, contract, phases) and 4.1b (live play-through, U-72 live, tablet).
11. **Planning probes: none.** No stack was started, the dev slot was not touched, and nothing reached the forecast service. Facts come from code, `docs/api.md`, the committed report and `npm view`.

### The rendering table (what decides what)

| Reply | Shows | Offers | Reads |
|---|---|---|---|
| `409 no-game` | server `message` | New game | none |
| `resetting` | resetting line | New game | none |
| `dayStart`, day 0 | day line, dayZero | Next day | none |
| `dayStart`, day ≥ 1 | day line, weather, overnight, raising | New game | 250 ms |
| `scenes` | + scenes (options when `ready` and decision null or `failed`) | options, New game | 250 ms if pending; 1 s if awaiting |
| `outcome` | + board, or the U-72 line | Next day, New game | 1 s if awaiting; 5 s if board null |
| `seasonEnd` | + board, result, or lastDayNoResult | New game | 1 s if awaiting; 5 s if result null |
| any other phase | waiting line | New game | 5 s |

### Governing ADs (Rule 6)
- AD-9: the page is a renderer, on the contract, with the four routes; the fixtures and live replies are checked against the shape file. No key is renamed.
- AD-3: polling until `applied`, the quiet `productStatus`, and a `failed` decision offering the options again (the server marks it failed after 15 s).
- AD-8: no figure is reworded or computed; the `real` block is 7.2's.
- AD-1: the page never touches the product.
- AD-10: reads at most every 250 ms. The seat, header and queue are 4.2's (comply, no amendment).
- AD-11: no token, color or art in 4.1; system fonts by default (comply).
- AD-12: `ocr-4-1-*` stacks; the gate gains `contract` and `browser`.
- AD-13: no grant (R-3).
- AD-17: targets and limits unchanged.
- AD-19: recorded weather.
- Conventions: Public text (R-1); API JSON errors; Money and units (the server's `text`); External requests (the page makes none). Output and Product defects do not apply: no ObjectScript changes.

### Integration (Rules 1-2)
- **Integration AC:** AC3. The page (consumer) reads `GET /state` and drives `POST /game`, `/day/advance` and `/scenes/<id>/choice` on a real stack, and the player sees outcomes, boards and the result. AC5: the contract spec reads live replies.
- **Consumes:**
  - `OcuRush.Api.Game`'s four routes (Stories 2.4d, 2.5b, 2.6-2.6d, 3.4b, 4.0);
  - `OcuRush.Api.Page` (1.4);
  - `tests/contract/state-shape.json` (2.5b, 3.4b);
  - `ci/stack.sh`, `ci/bounded.sh`, `tests/ci/lib.sh`.
- **Consumed-by:**
  - 4.2 (the seat header in `api.js`, the queue phase in `view.js`, the heartbeat in `main.js`; it relaxes `web.test.sh`'s storage rule for `sessionStorage`);
  - 4.3 (tokens, frame and motion over this markup; its literal-color test reads `web/`);
  - 4.4 and 4.5 (art in each scene section; the catalog test may join the `contract` project);
  - 7.2 (the "What is real here" panel per scene);
  - 8.2 (the unattended demo serves this page).

### Extend, don't copy (Rule 2)
- `ci/e2e.sh` reuses `ci/stack.sh` and `run_bounded`. It copies only `unit-test.sh`'s short name check and cleanup trap, because the two scripts' stacks and runners differ.
- `e2e.test.sh` follows `unit-test.test.sh`'s stub pattern.
- `web.test.sh` uses `lib.sh`.
- The JS checker is the one justified copy (decision 9).

### Ledger (Rule 17)
- DW-15: Task 15, AC7 (the tablet viewport in the browser run). Not declined.

### Lead rulings (2026-12-08, unattended; policy d15df50a7e7d856bb74b4e7cd24283e21c1450b1)
- **R-1 kept as written (veto U-81):** every page-authored string exactly as the R-1 table gives it, including the U-72 line on `outcome` and the last-day line on `seasonEnd` with `result` null. No other page-authored text; no digit in any.
- **R-2 kept as written (veto U-82):** `tests/package.json` and `tests/package-lock.json` with exactly `@playwright/test`, `playwright`, `playwright-core` 1.65.2 (Apache-2.0); Node and the Chromium headless shell host-only via `ci/e2e-setup.sh`; nothing new in the image; the amd64 workflow unchanged. A lockfile that pulls in any other package stops the story `blocked`.
- **R-3 kept as written (veto U-83):** nothing new granted; no CSP header in this story (DW-166 routes a `default-src 'self'` policy to Story 8.2). The page must keep needing no inline script or style and loading only same-origin files, so that policy fits later unchanged.
- **Size: kept as one story (decide).** The fallback split (4.1 / 4.1b) stays in reserve: if the implement stage cannot finish every task in one pass, it stops `blocked` naming the tasks left — never drops one.
- **Decided in-stage items 1-11 stand.** Item 8 (`Dockerfile` order): the implement stage proves the installed page still serves from a fresh image built from the final tree (the live play-through does this). Item 9 (the JS copy of `Test.Shape`'s rules) is by design under Rule 2; each checker's negative fixtures must pin the same rules.
- **No change under `src/OcuRush/`** is planned; if one becomes necessary, the content gate reruns on the final tree and the regenerated `content/fixture-3day/playthrough.json` is committed (AD-7 `engineHash`).

## Verification

Run from the repository root (the lead passes its absolute path), and check `git rev-parse --show-toplevel` first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`.
- Never read or write `_bmad-output/unattended`, and never run `_bmad/scripts/unattended-inbox.sh`.
- Never read or grep `deferred-work.md` directly.
- Never `rm` a computed path (Rule 22): restore with `git checkout -- <file>` or `cp`.
- Read each document once (Rule 13).
- Pass all of this and the working directory to every subagent.
- Every command runs in the foreground with `timeout: 600000`, one class, batch, spec or suite per call, and each finishes under 150 s. Never use `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once.
- **Host guard:** before each `ci/stack.sh up`, time `docker ps`. If it takes more than 10 s, or an `up` times out, start nothing more and report it, with no retry loop.
- A `401` or "OAuth token revoked" from any call means stop and report, with no retry.
- State-changing work runs only on `ocr-4-1-*` stacks this run starts and removes, at most two at once, on 127.0.0.1.
- The dev slot `c50-rush-a` (`server` `ocurush-slot-a`, `namespace` `SC` on every MCP call) is for read-only probing. Touch no other instance.
- 🔒 Never print a credential value, an engine-log row's text, a capture's text, a failed assertion's text, a product error text, or any query result that could hold the service password. Print counts, booleans, codes and seconds, or text that `OcuRush.Product.Gateway.SecretIn` has cleared.
- When a test, gate or probe fails, send its output to a file under the session scratchpad in a folder named `impl-4-1/` (QA: `qa-4-1/`, review: `cr-4-1/`). Print only names, line numbers and codes. Playwright's summary is `grep -E '^ +[0-9]+ (passed|failed|flaky|skipped)'`, and failing test titles are `grep -E '^ +[0-9]+\) '`. Pass this paragraph to any subagent.
- No unit test, shell test, Playwright run or content-gate run reaches `api.weather.gov` (the `test` profile is recorded; `GameCase` starts every test in recorded mode). No test asserts timing against NFR1's targets.
- **Shared surfaces:**
  - the gate's suite list (`repo.test.sh`);
  - `web/index.html`'s `<h1>OcuRush</h1>` (`ci/install-test.sh`);
  - the `Dockerfile` layer order (`build.test.sh` checks the context only);
  - `.gitignore` (`repo.test.sh`'s ignore checks);
  - the stack's one game world (every Playwright test starts its own game or serves fixtures; one worker);
  - the unit test count, unchanged at 594 declared in 79 classes.
- Every test added or changed passes on a fresh environment, in either order.

**Tests** (unit unchanged at 594; new):
- Playwright: `contract.spec.js`, `season.spec.js`, `board-null.spec.js`, `phases.spec.js` and `tablet.spec.js`.
- Shell: `tests/ci/e2e.test.sh` and `tests/ci/web.test.sh` (new); `tests/ci/repo.test.sh` (changed).

**Commands:**
- (once) `bash ci/e2e-setup.sh > <scratch>/impl-4-1/setup.txt 2>&1; echo rc=$?`. This is the only networked step, on the host. Then check that `jq -r '.packages | keys[]' tests/package-lock.json` prints exactly `""`, `node_modules/@playwright/test`, `node_modules/playwright` and `node_modules/playwright-core`. Anything more stops the run as a ruling item (R-2).
- (once) `time docker ps` (host guard), then `bash ci/stack.sh up 4-1 e2e`. Record its seconds. A call that passes 150 s is recorded and never re-submitted.
- (loop) While iterating on `web/`, copy a file in with `docker compose -f docker-compose.yml -p ocr-4-1-e2e cp web/<f> iris:/opt/ocurush/web/<f>`. `Api.Page` reads files per request, so no rebuild is needed.
- (loop) One spec per call:

  ```
  OCR_E2E_STACK=ocr-4-1-e2e bash ci/e2e.sh <suite> <spec> > <scratch>/impl-4-1/<name>.txt 2>&1; echo rc=$?
  ```

  The calls are `contract contract/contract.spec.js`, `browser e2e/phases.spec.js`, `browser e2e/season.spec.js`, `browser e2e/board-null.spec.js` and `browser e2e/tablet.spec.js`. Print the exit code and the summary line only. Each call is expected under 120 s (inference: about 6 scenes and 3 advances per season).
- (once) Hermeticity on a fresh `ocr-4-1-f2` (`bash ci/stack.sh up 4-1 f2`) built from the final tree:
  - the five calls above in that order, then in reverse;
  - every call passes, and the weather mode stays `recorded`;
  - remove `f2` afterwards.
- (once) Shell suites with no `ocr-*` project up, one file per call (`bash tests/ci/<name>.test.sh > <scratch>/impl-4-1/shell-<name>.txt 2>&1; echo rc=$?`), for `e2e`, `web`, `repo`, `gate`, `build`, `api-docs`, `local-paths`, `platform-facts`, `content-gate`, `unit-test`, `workflow`, `stack-cap` and `stack` (`stack` is about 150 s and runs alone; if it passes 150 s, record it, never re-submit). Expected: exit 0 each. Then `bash ci/gate.sh shell paths; echo rc=$?` gives `PASS shell` and `PASS paths`.
- (once) `bash ci/gate.sh content; echo rc=$?` gives `PASS content`. No source under `src/OcuRush/` changes, so the committed `content/fixture-3day/playthrough.json` and its `engineHash` stay. If anything there changed after all, rerun `ci/content-gate.sh ocr-4-1-<stack> fixture-3day` on the final tree and commit the report (AD-7).
- (once) Unit gate on a fresh, uncapped `ocr-4-1-f1` (`bash ci/stack.sh up 4-1 f1`; at most two stacks, so remove `e2e` first), as regression for the `Dockerfile` move:
  - One call per batch, `OCR_UNIT_STACK=ocr-4-1-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh > <scratch>/impl-4-1/u-<n>.txt 2>&1; echo rc=$?`, printing the exit code, the `unit:` counts and the seconds only.
  - Batches:
    1. `AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild WeatherRule HumidityRule LaterRule BoardRule BoardContract`
    2. `Generator Issues Kit ProductMemberMap`
    3. `Production ResetRegistry SeasonActivation ServiceUser`
    4. `WebApps WorldLock WorldPlan WorldRule`
    5. `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule`
    6. `BoardRoles PlayThroughBoardFault`
    7. `ChoiceApplied AdvanceRepair SupplierOnTime`
  - Each class alone:
    - `CustomCubes`, `CustomObjects`, `Gateway`;
    - `SupplierOnTimeGame`, `SupplierOnTimeGames`, `SupplierOnTimeSlips` (each alone);
    - `Scene`, `SceneFinal`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`;
    - `PlayThrough`, `PlayThroughFault`, `PlayThroughRun`;
    - `HumidityScene`, `HumidityCap`, `WeatherAhead`, `WeatherGuard`, `Weather`;
    - `Advance`, `Routes`, `NextLot`, `ExpiryScene`, `Reset`, `World`;
    - `Choice`, `ChoiceAgain`, `ChoiceStale`, `Slip`, `SupplierScene`, `SupplierSceneGames`;
    - `BusiestDay`, `WarmUp`, `Installer`, `EngineLog`;
    - `BoardBound`, `LaterBound`, `BoardClose`, `LaterNotCarried`, `LaterRoles`.
  - Per method, `LaterScene` (4) and `BoardScene` (2):

    ```
    printf 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"\nDo ##class(%%UnitTest.Manager).RunTest("Test:OcuRush.Test.<Class>:<Method>","/noload/nodelete/run")\nHalt\n' | docker compose -f docker-compose.yml -p ocr-4-1-f1 exec -T iris iris session IRIS -U SC > <scratch>/impl-4-1/<Class>-<Method>.txt 2>&1
    ```

    Then print `grep -c 'All PASSED'` of the file.
  - Expected: 594 declared and run, all passing. `Boundary` and `Clock` are in batch 1.
  - Then `bash ci/stack.sh down ocr-4-1-f1`.
- (once) Mutations (Rule 19). Back each file up to the scratchpad, mutate, observe red, restore with `cp`, then confirm `git status --short` and `git diff --stat` match what they were before. Page mutations are copied into the stack with `docker compose cp` and copied back after. Record each as `mutation: <change> -> <test red>`:
  - AC1: `view.js` shows a board figure's `value` in place of its `text` → `phases.spec.js` (sentinel) red; a digit added to one `WORDS` value → `phases.spec.js` (no digit) and `web.test.sh` red.
  - AC2: `main.js` stops reading after a choice's `202` → `season.spec.js` red (the outcome is never shown).
  - AC3: focus is not moved after a choice → `season.spec.js` red (`toBeFocused`).
  - AC4: `required` ignored in `shape.js` → `contract.spec.js` (a) red; `overnight` dropped from one fixture → (b) red.
  - AC5: a scratch copy of the shape file with an extra required `game` key, used by the live group → (c) red.
  - AC6: the U-72 condition made never-true → `board-null.spec.js` and `phases.spec.js` red; the last-day branch removed (U-72 line on `seasonEnd`) → `phases.spec.js` red.
  - AC7: an element 1,500 px wide added to `index.html` → `tablet.spec.js` red.
  - AC8: `main.js` fetches an outside URL at load → the network guard red; `innerHTML` used once in `view.js` → `web.test.sh` red.
  - AC9: `browser` dropped from `SUITES` → `repo.test.sh` red; the pin check in `e2e.sh` removed → `e2e.test.sh` red.

**Manual checks:**
- `git diff --name-only` (with untracked files) holds only:
  - `Dockerfile`, `.gitignore`;
  - `web/index.html`, `web/js/api.js`, `web/js/view.js`, `web/js/main.js` (and `web/theme/layout.css` only under Task 15);
  - `tests/package.json`, `tests/package-lock.json`, `tests/playwright.config.js`;
  - `tests/contract/shape.js`, `tests/contract/contract.spec.js`;
  - `tests/e2e/support.js`, the four specs, and `tests/e2e/fixtures/*`;
  - `ci/e2e.sh`, `ci/e2e-setup.sh`, `ci/gate.sh`, `ci/install-test.sh`;
  - `tests/ci/e2e.test.sh`, `tests/ci/web.test.sh`, `tests/ci/repo.test.sh`;
  - this spec.

  None of `src/`, `content/`, `docs/`, `tests/contract/state-shape.json`, the spine, `epics.md` or `_bmad/`.
- No `node_modules`, `test-results` or browser binary is tracked (`git status --short --ignored tests` shows them ignored).
- Every R-1 string in `WORDS` matches the table byte for byte.
- No non-ASCII byte in code, and no home-directory path (`bash ci/local-paths.sh` exit 0).
- At the end, `ci/stack.sh names` lists no `ocr-4-1-*` project, and `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-4-1-*`.

**Recorded results (implement stage, 2026-12-08).**
- Playwright, each on a fresh `ocr-4-1-f2`, forward then reverse order, all green: `contract` 23 passed (7.5 s, 8.3 s); `phases` 47 passed (46.8 s, 46.9 s); `season` 1 passed (17.2 s, 16.1 s); `board-null` 1 passed (7.4 s, 8.6 s); `tablet` 1 passed (3.8 s, 5.6 s). Every call is far under 140 s. The weather mode on the test profile is recorded (inference from the profile; no probe).
- Click-to-outcome-shown, six live choices (ms, recorded, not asserted): 321, 347, 317, 340, 308, 325.
- Shell: `e2e` 15, `web` 10, `repo` 46, `gate` 8, `build` 19, `api-docs` 27, `local-paths` 23, `platform-facts` 7, `content-gate` 49, `unit-test` 13, `workflow` 33, `stack-cap` 14, `stack` 64 (152.5 s, just over 150 s, not re-submitted) all pass. `ci/gate.sh shell paths` gives `PASS shell` and `PASS paths`; `ci/gate.sh content` gives `PASS content` (no change under `src/`, `playthrough.json` and its `engineHash` stay).
- Unit gate on a fresh `ocr-4-1-f1`: 594 declared, 594 passed (batches 1-7, each class alone, the six `LaterScene`/`BoardScene` methods). One earlier first-time run of batch 3 on a different fresh f1 failed `SeasonActivation` (6 asserts, "0 rows of the season"); it passed alone on a fresh stack and in the spec's batch order 1, 2, 3 on two later fresh stacks. Not reproduced (inference: a warm-up race of that first stack; no source under test changed).
- `ci/stack.sh up`: 70.6 s (cold, e2e), 8.0 s and 12 s (cached image, f2 and f1); `docker ps` answered in under 0.1 s each time.
- Mutations (each applied, red observed, restored with `cp`, `git diff` hash identical before and after):
  - AC1: mutation: `view.js` shows a figure's `value` in place of its `text` -> `phases.spec.js` sentinel and 5 other tests red; mutation: a digit added to the `overnight` WORDS value -> `phases.spec.js` (no digit, 10 fixtures) and the byte-for-byte words test red; mutation: a digit added to `loading` -> `web.test.sh` red.
  - AC2: mutation: `main.js` no longer schedules a read after a choice's `202` (scene action) -> `season.spec.js` red at the applied wait (line 86).
  - AC3: mutation: `main.js` never moves focus -> `season.spec.js` red at `toBeFocused` (line 77).
  - AC4: mutation: `required` ignored in `shape.js` -> `contract.spec.js` (a) "a missing required key is a fault" red; mutation: `overnight` dropped from `state-raising.json` -> (b) red.
  - AC5: mutation: an extra required `zzz` key at the shape file's root -> `contract.spec.js` (c) red (and (b)).
  - AC6: mutation: the U-72 branch never true -> `board-null.spec.js` and 2 `phases.spec.js` tests red; mutation: `seasonEnd` with no result shows the U-72 line -> 2 `phases.spec.js` tests red.
  - AC7: mutation: a 1,500 px element added to `index.html` -> `tablet.spec.js` red.
  - AC8: mutation: `main.js` fetches an outside URL at load -> the network guard red (`tablet.spec.js`); mutation: `innerHTML` used once in `view.js` -> `web.test.sh` red.
  - AC9: mutation: `browser` dropped from `SUITES` -> `repo.test.sh` red; mutation: the version check in `e2e.sh` disabled -> `e2e.test.sh` red.

**Recorded results after the review patches (2026-12-08).** Final tree, one fresh stack (`ocr-4-1-f2`, removed afterwards), one call each: `contract` 23 passed (7.6 s); `phases` 55 passed (51.6 s); `season` 1 passed (17.8 s); `board-null` 1 passed (6.5 s); `tablet` 1 passed (4.4 s). Shell: `web` 11, `e2e` 16, `repo`, `local-paths` and `gate` green; `ci/gate.sh paths` gives `PASS paths`. No `ocr-4-1-*` container, volume, network or image remains. Mutations for the patched tests:
- mutation: `delayFor` reads every 5 s in the `scenes` phase -> `phases.spec.js` "state-scenes: no read follows" red; mutation: the unknown-phase 5 s read removed -> "state-queue: the next read comes after 5 s" red.
- mutation: an `X-Seat` header added in `api.js` -> `phases.spec.js` "an action sends only Content-Type" red.
- mutation: the 127.0.0.1 address check in `ci/e2e.sh` disabled -> `e2e.test.sh` "not bound to 127.0.0.1" red.
- `web.test.sh` now also scans for `XMLHttpRequest`, `WebSocket`, `EventSource`, `sendBeacon`, `indexedDB`, dynamic `import(`, `DOMParser`, `srcdoc`, and style values set from script; each has a negative case.

**QA stage (2026-12-08).** One fresh stack (`ocr-4-1-q1`, removed afterwards). Playwright forward then reverse, one spec per call, all green: `contract` 23 passed (8.7 s, 6.9 s); `phases` 55 passed (51.7 s, 51.7 s); `season` 1 passed (17.7 s, 16.1 s); `board-null` 1 passed (6.5 s, 7.0 s); `tablet` 1 passed (3.8 s, 6.3 s). A last pass on the final tree: 23, 55, 1, 1, 1 passed. No test file was added; `tests/ci/e2e.test.sh` (QA) gains two checks (18 in all): the health route that never answers 200, and a run that passes its time limit. Both use a stub `sleep` (a no-op while `SHIM_NO_SLEEP` is set) and a stub `node` that hangs, so the suite takes about 8 s and `ci/e2e.sh` is unchanged.
- mutation: `ready=0` becomes `ready=1` in `ci/e2e.sh` (the health wait never fails) -> `e2e.test.sh` "a stack whose health route never answers 200 ..." red (QA)
- mutation: the time-limit message removed from `ci/e2e.sh` -> `e2e.test.sh` "a run that passes OCR_E2E_TIMEOUT is stopped ..." red (QA)
- mutation: `encodeURIComponent` dropped from `choose()` in `api.js` -> `phases.spec.js` "an action sends only Content-Type of its own, no credential, and the scene id is encoded in the path" red (QA)
- mutation: a fifth route in the same origin (`GET /ocurush/api/health`) fetched at load by `main.js` -> `phases.spec.js` "the page asks for page files and the four routes only" and `tablet.spec.js` (network guard) red (QA)
- mutation: `409 busy` on a read treated as an error (`code === 'busyx'`) -> `phases.spec.js` "a busy answer keeps the last render and is read again after 1 s" red; busy retry at 250 ms instead of 1 s -> the same test red (QA)
- mutation: server text set with `innerHTML` in `view.js` -> `phases.spec.js` "server text never becomes markup" red (QA)
- mutation: `view.js` shows a figure's `value` in place of its `text` -> `phases.spec.js` "a figure value is never shown, and its text is" and "day settled" red (QA)
- mutation: a digit added to the `result` WORDS value -> `phases.spec.js` "WORDS holds the story table byte for byte", "season over" and "no digit ... state-season-end" red; the same digit in `web/js/view.js` -> `web.test.sh` "web/ breaks none of the rules" red (QA)
- mutation: the U-72 branch never true (`phase === 'outcomeX'`) -> `board-null.spec.js` and `phases.spec.js` "U-72" (2 tests) red (QA)
- mutation: "Next day" offered on `seasonEnd` -> `phases.spec.js` "season over" (3 tests) red; the board line shown on `seasonEnd` with neither board nor result -> "season over with neither board nor result" red (QA)
- mutation: focus never moved after a render (`.focus()` dropped in `main.js`) -> `season.spec.js` red at `toBeFocused`; no read scheduled after an action -> `season.spec.js` red (QA)
- mutation: a 1,500 px element in `index.html` -> `tablet.spec.js` red at the sideways check (QA)
- mutation: `required` ignored in `shape.js` -> `contract.spec.js` (a) "a missing required key is a fault" red; an extra required `zzz` key added in `loadStateShape()` -> (a), (b) and (c) red; `error-busy.json` with an undocumented code -> (b) "error-busy.json is a well-formed error with a documented code" red (QA)
- mutation: the 1.65.2 pin check disabled in `ci/e2e.sh` -> `e2e.test.sh` "a @playwright/test version other than 1.65.2 ..." red; `browser` dropped from `SUITES` -> `repo.test.sh` "ci/gate.sh lists the suites ..." red (QA)
- Not pinned: `ci/e2e-setup.sh` needs the network (npm registry and the browser download), so no test runs it. Reads never overlapping (sequential reads) has no AC or matrix row of its own and no test.

**Code review (2026-12-08).** Final tree, one fresh stack (`ocr-4-1-cr2`, removed afterwards), one call each: `contract` 23 passed (8.6 s); `phases` 63 passed (1.0 min); `season` 1 passed (16.0 s); `board-null` 1 passed (7.7 s); `tablet` 1 passed (5.0 s). Shell, no stack up: `web` 12, `e2e` 18, `repo` 46 passed; `ci/gate.sh paths` and `ci/gate.sh content` PASS. `git diff 7943a8a -- src/OcuRush` is empty. The unit gate was not rerun: no change reaches a file a unit test reads. Page mutations were copied into a separate stack (`ocr-4-1-cr1`, removed) from scratch copies, and the repository's file was copied back and hash-checked after each.
- mutation: the no-game fix undone (`#game` built from no state on `409 no-game`, as before the review) -> `phases.spec.js` "no game: ..." red at l.71 (`#game` not empty) (CR)
- mutation: `main.js` asks `/ocurush/api/health` before every state read -> `phases.spec.js` "day 0: ..." red at the network guard (`support.js` l.57); before the review only "the page asks for page files ..." caught it (CR)
- mutation: `credentials: 'include'` in `api.js` -> `phases.spec.js` "an action sends only Content-Type ..." red at l.219 (a cookie header) (CR)
- mutation: `reply = null` on a busy read and on a network failure in `main.js` -> "a busy answer keeps the last render ..." (l.360) and "no network: ..." (l.373) red (CR)
- mutation: a failed action sent again by itself after 1 s -> "a choice that cannot reach the game ..." red at l.231 (CR)
- mutation: `main.js` reads every 5 s in `outcome` and `seasonEnd` whatever the board and the result -> "state-season-end (board and result): no read follows ..." and "a settled day with its board, nothing awaiting: ..." red at l.568 (CR)
- mutation: `FAST` 250 -> 400 and `SOON` 1000 -> 1500 -> "state-pending" and "state-raising: the next read comes after 250 ms ..." and "state-outcome (the product awaits): ... after 1 s ..." red at l.588; the four 5 s cases stay green (CR)
- mutation: `dayLine`'s two parse guards removed -> "a date that does not parse (soon) ..." and "(2026-13-45) ..." red at l.91 (CR)
- mutation: a failed scene renders its options (its early return dropped, options shown whatever the status) -> "scene failed: ..." red at l.262, now that the fixture's second failed scene holds options as `docs/api.md` describes a second failure (CR)
- mutation: no read scheduled after an action -> "New game is the first focusable element ..." red at l.397 (the day-0 line never comes) (CR)
- mutation: a 300-character unbroken word added to each board figure's text in `view.js` -> `tablet.spec.js` red at the sideways check after the day's last scene (l.45); the day had more than one scene, so the board came after the point where the one-option test ended (CR)
- mutation: `Function("return 1")()` in a new `web/js/lib/x.js` -> `web.test.sh` "web/ breaks none of the rules" red; the new negative cases cover `Function(` without `new`, string timers, `DOMParser`, `createContextualFragment`, `srcdoc`, `EventSource`, `cssText`, `adoptedStyleSheets` and `createElement("style")` (CR)
- re-demonstrated: QA's `ready=0` -> `ready=1` in `ci/e2e.sh` -> `e2e.test.sh` "a stack whose health route never answers 200 ..." red (CR)

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** `/ocurush/` is now a plain renderer of `GET /ocurush/api/state`: `web/index.html`, `web/js/api.js` (the one `fetch` module, four routes), `web/js/view.js` (keyed DOM build and patch, the frozen R-1 `WORDS`) and `web/js/main.js` (sequential reads at 250 ms, 1 s or 5 s, the actions, the focus rules). A pinned test-only Playwright toolchain lives under `tests/` (1.65.2; lockfile holds exactly the three packages). `ci/gate.sh` gains `contract` and `browser`. Nothing under `src/OcuRush/` changed, so `content/fixture-3day/playthrough.json` and its `engineHash` stay as committed. `/ocurush` stays `OcuRush.Api.Page` under `OcuRushPlayer`; no grant, header or stored data.

**Files.**
- `web/index.html`, `web/js/api.js`, `web/js/view.js`, `web/js/main.js` - the page.
- `Dockerfile` - `COPY web` after the install step; `.gitignore` - test output folders; `ci/install-test.sh` - message wording.
- `tests/package.json`, `tests/package-lock.json`, `tests/playwright.config.js` - toolchain (timezone fixed to Los Angeles).
- `tests/contract/shape.js`, `tests/contract/contract.spec.js` - the JS twin of `Test.Shape` and the contract spec.
- `tests/e2e/support.js`, `season.spec.js`, `board-null.spec.js`, `phases.spec.js`, `tablet.spec.js`, `fixtures/*` - the browser specs and 13 state fixtures plus 2 error fixtures.
- `ci/e2e-setup.sh`, `ci/e2e.sh`, `ci/gate.sh` - one-time setup, the runner, the two suites.
- `tests/ci/e2e.test.sh`, `tests/ci/web.test.sh`, `tests/ci/repo.test.sh`, `tests/ci/local-paths.test.sh` (its suite-list assertion followed the seven suites).

**Review.** Patches applied: 10 (7 medium, 3 low). Deferred: none. Rejected: see the triage log for each reason and the `reopen_if` where one applies. Follow-up review recommended: false (no high; the seven medium patches were in test support, fixture serving and cadence tests plus one one-line page fix, each re-run green and mutation-checked).

**Verification.** Unit gate 594/594 on a fresh stack; all 13 shell suites, `ci/gate.sh shell`, `paths` and `content` pass; five Playwright suites pass forward and in reverse order on a fresh stack; click-to-outcome 308-347 ms (recorded); every mutation red. See `## Verification`.

**Residual risks.** The real-time U-72 gap assertion (4.5 to 6.5 s) and the 800-1600 ms and 250 ms cadence checks in `phases.spec.js` use wide margins but can flake on a very loaded host. `season.spec.js` needs the last choice confirmed or repaired within 25 s, which depends on the product. A first-time batch 3 run of the unit gate once failed `SeasonActivation` and did not reproduce twice (inference: warm-up). The `ci/e2e.sh` health-never-200 and time-limit branches, which need 60 s of real waiting, stay untested.
