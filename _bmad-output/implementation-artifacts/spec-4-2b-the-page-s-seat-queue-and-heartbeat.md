---
title: "Story 4.2b: The page's seat, queue and heartbeat"
type: 'feature'
created: '2026-12-08'
status: 'done'
baseline_revision: '696ccea535cc7a26a6a9f1d266cf4b34a9ae75fe'
baseline_commit: '696ccea535cc7a26a6a9f1d266cf4b34a9ae75fe'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-4-2-one-seat-a-queue-and-a-reset-between-players.md'
  - '{project-root}/docs/api.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** The server has one seat and a queue (Story 4.2 Part A), but the page does not show them. A queued visitor sees "Waiting for the game." with New game showing, and nobody can give up the seat, leave the queue or join again. The page sends no heartbeat, so a seated player who only reads a scene loses the seat after 3 minutes while someone waits (DW-167). `api.js` `leave()` has no caller and forgets the token even when the request fails (DW-168). And `docs/api.md`'s seat text claims more than the code does (DW-170).

**Approach:** This is Part B of the 4.2 spec (Tasks 22-27, AC10-AC13), taken as written and checked against the code 4.2 shipped. It extends 4.1/4.2's `api.js`, `view.js` and `main.js`:
- a seat line with only the controls each status allows (R-1's words);
- a visible-only heartbeat for the seated tab (`HEARTBEAT` = 30000);
- the queued poll every 5 s;
- give up, leave and join;
- the server's message for `423` and `503`;
- a keepalive `DELETE /seat` on `pagehide` at `seasonEnd`.

It adds fixture tests (`phases.spec.js`, on a paused clock) and live tests with two browser contexts (`e2e/seat.spec.js`, `heartbeat.spec.js`, and the end of `season.spec.js`). It also corrects `docs/api.md` (DW-170, for the lead's ruling). No non-test source under `src/OcuRush/` changes.

## Boundaries & Constraints

**Always:**
- **Product targets, exactly:**
  - the heartbeat is sent at most every 30 s, and only while the tab that has the seat is visible;
  - queued pages read every 5 s (`SLOW`);
  - 3 minutes, 30 minutes and the queue cap 20 are the server's (unchanged here). Tests use them as they are, except that `heartbeat.spec.js` lowers `seatIdleWaitingSeconds` on its own throwaway stack and puts it back.
- **The page's seat status** is the `seat` object of the last answer it accepted (the state's `seat`, or the `seat` of a `POST /seat` answer), plus how it ended:
  - `seatEnded`: the last status seen was `seated`, and a read now answers `none`;
  - `placeEnded`: the last status seen was `queued`, and a read now answers `none`;
  - `gaveUp` / `leftQueue`: the player's own `DELETE /seat` answered `200`.

  Only `seated` shows New game and the game. `queued` and the ended statuses show no game control and nothing of the game.
- **Page-authored text:**
  - R-1's words exactly, plain US English, no digit;
  - the queue `position` is the server's field, written as sent (`String(position)`, only when it is a number);
  - `423` and `503` show the server's `error.message`.
- **Reads:**
  - The seated, visible page sends `GET /state` (R-5 (e)) when 30 s have passed since its last request to `/ocurush/api`, whatever 4.1's rules would schedule.
  - The seated page whose tab is hidden (`document.visibilityState === 'hidden'`) has no timer and sends nothing, so 4.1's polls pause too. On `visibilitychange` to visible, it reads at once.
  - The queued page reads every 5 s, visible or hidden (R-5 (a)).
  - A page in an ended status sends nothing until Join is pressed.
- **`leave(keepalive)` forgets the token only when the answer is `200`.** A failed leave (network, or not ok) keeps the token, keeps the status and shows the network line or the server's message (DW-168).
- **Leaving at the season's end:** `pagehide` while seated and the phase is `seasonEnd` sends `leave(true)`, which uses `fetch` with `keepalive: true` and the header. No `pagehide` in any other phase sends anything (R-5 (c)).
- **`api.js`** stays the only module that calls `fetch` or touches `sessionStorage` (`ocurush.seat`). `X-OcuRush-Seat` appears in `web/js` only in `api.js`. Nothing is styled from script: hide with the `hidden` attribute (`web.test.sh`).
- **Every test is self-contained:**
  - a live spec calls `clearSeat()` before and after each test, and `heartbeat.spec.js` restores the config value it changed;
  - fixture tests answer the six routes from `serveFixtures`;
  - each passes alone and in either order;
  - no test reaches `api.weather.gov`.

**Never:**
- No change to non-test source under `src/OcuRush/`, and no new route, role, grant, header, stored data or dependency.
- No `localStorage`, no cookie, no `sendBeacon`, and no second `sessionStorage` key. No token in a URL, a log, a test title, an annotation or printed output.
- No request from a hidden seated tab. No automatic join after a status the page saw ends while the page is open.
- No styling, color, token or art (4.3, 4.4). Playwright covers the ACs only, with no visual check.
- No change to 3 min, 30 min, 20, 30 s or 5 s.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Load, no token | `POST /seat` → seated | Seat line `seated` + "Give up the seat", New game shown, then `GET /state` with the header | Join answer 503: the server's message and "Join the game", no read. Network: network action line and Join, no read |
| Load, queued | join → queued, position 3 | `queued` line ending " 3", `queueWait`, "Leave the queue"; `#game` empty; New game hidden; a read every 5 s, also hidden | none |
| Load, stale token | token held, first read `seat.status` `none`, no status seen yet | one `POST /seat`, then a read (Decided in-stage 2) | none |
| Seated, quiet, visible | scenes open, no read due | `GET /state` 30 s after the last request, not before | busy/network keep 4.1's 1 s/5 s |
| Seated, hidden | `visibilitychange` → hidden | no request for any time; on visible, one read at once | none |
| Give up | press "Give up the seat" | `DELETE /seat` with the header → `200`: `gaveUp` line + Join, token gone, New game hidden, `#game` empty, no read | network/500: token kept, still seated, message shown |
| Leave the queue | press "Leave the queue" | `DELETE /seat` → `leftQueue` line + Join, no read | as Give up |
| Seat ended | seated, a read answers `none` | `seatEnded` + Join, reads stop, no join | none |
| Place ended | queued, a read answers `none` | `placeEnded` + Join, reads stop | none |
| Join again | press "Join the game" | `joining` line, `POST /seat` → status from its `seat`, then a read | 503: message, Join stays |
| 423 on an action | `POST /day/advance` → 423 | the server's message in `#status`, a read at once; the seat line follows the read | the message stays until the next action, join or leave |
| Season end, leave page | `pagehide`, phase `seasonEnd`, seated | `DELETE /seat`, keepalive, header; the token is cleared if `200` arrives | other phases: nothing |

</intent-contract>

## Code Map

- `web/js/api.js` --
  - `call()` l.27-51 (header from `token()`, keepalive l.37), `join()` l.55-59 and `leave()` l.63-67, whose `keep('')` runs whatever the answer: the DW-168 bug;
  - add `lastCallAt()`: the `Date.now()` stamped in `call()` before `fetch`.
- `web/js/main.js` --
  - the constants `FAST`/`SOON`/`SLOW` l.10-12 (`SLOW` 5000 is the queued poll);
  - `render` l.38-58, `stateKey` l.33-36, `schedule` l.60-72, `delayFor` l.75-97 (the `queue` phase already gets `SLOW` through the `else` at l.89), `handle` l.99-124, `readOnce` l.126-148, `act` l.152-173, the click handler l.175-188 and `start` l.191-200 (joins when no token, then reads whatever the answer);
  - `newGameEl` is always visible today (l.8, l.202).
- `web/js/view.js` --
  - frozen `WORDS` l.6-36, `KNOWN_PHASES` l.45 (no `queue`: `build` l.130-136 shows `waiting` for it);
  - `patch` l.201-216 (keyed DOM sync, reuse it for the seat area) and `focusTarget(main, newGameButton)` l.220-226.
- `web/index.html` l.11-16 -- the header (`h1`, `#new-game`), `#status` (role status) and `#game`. Add `<div id="seat"></div>` after `#new-game`, and `hidden` on `#new-game`.
- Server behavior the page relies on (read only, unchanged):
  - `src/OcuRush/Engine/Turn.cls` `Gated` l.232-275: join with a live token answers its seat and no token; leave answers `none` always; not seated → `423` with position or `null`; a state read without the seat → queue view;
  - `HandOver` l.291-305: the turn's wait of about 5 s, skipped when busy;
  - `Serve` l.148-153: the post-turn re-read answers the queue view.
  - `src/OcuRush/Engine/Seat.cls` `Gate` l.94-125: expiry, then the idle rule, then the activity stamp of a valid token that holds the seat or a place; the handover is due when the seat is empty and a place waits.
  - `src/OcuRush/Api/Game.cls` `Choose` l.160-178: a body that does not parse answers `400` before `Turn.Route` (no gate, no activity); `NextLot` and `Health` never call the gate.
  - `src/OcuRush/Engine/Config.cls` l.21-71: the keys `seatIdleWaitingSeconds` (default 180) and `queueIdleSeconds` (120), `Get`/`Put` on `^OcuRush.Config`.
- `tests/e2e/support.js` --
  - `TEST_SEAT_TOKEN` l.14;
  - `serveFixtures` l.83-123: the default `seat` answer at l.85; `leave: []` at l.86 aborts an unplanned `DELETE /seat`, and the guard records it;
  - `R1` l.126-157, the shared word table that `phases.spec.js` compares to `WORDS`.
- `tests/e2e/phases.spec.js` --
  - `open` l.13-17;
  - "an unknown phase (queue included)…" l.341-356;
  - the digit tests l.474-496;
  - storage and load l.511-537;
  - the cadence describe l.545-604: `otherPhase` l.552-556, `openPaused` l.558-565, the quiet rows l.567-583 (runFor 20 s), the timed rows l.585-603 (`state-queue` 5 s).
- `tests/e2e/fixtures/*.json` -- 15 files. Every `state-*` has `"seat": null` today, and `state-queue` has phase `queue`. `tests/contract/contract.spec.js` (b) l.67-87 checks every `state-*` against the shape, and every `error-*` for a documented code.
- `tests/e2e/season.spec.js` -- the live play-through; `afterEach(clearSeat)` l.15, its end l.134-147 (`seasonEnd`, New game focused).
- `tests/contract/stack.js` -- `stackExec`, `clearSeat`, `joinSeat` and `seatHeader`. Reuse them; the e2e specs already import them (`season.spec.js` l.5).
- `tests/playwright.config.js` -- `timeout: 100000`, `workers: 1`, project `desktop` (testDir `e2e`, not `tablet.spec.js`).
- `ci/e2e.sh` -- `browser [spec]` runs desktop and tablet. `OCR_E2E_STACK` names an up `ocr-*` stack, and the script exports `OCR_E2E_PROJECT`.
- `docs/api.md` -- "The seat" l.31-45 and the busy paragraph l.76. `tests/ci/api-docs.test.sh`'s seat block l.212-248 (`seat_section`, `numbers_agree`, its regexes on "after N minutes with no activity…" and "A place in the queue ends after N minutes with no request") reads it.
- `tests/ci/web.test.sh` -- it forbids `sendBeacon`, `.style`, `localStorage` and cookies, keeps `sessionStorage` to `api.js`, and finds a digit in a `WORDS` value. No change is needed. It must stay green.

## Tasks & Acceptance

**Execution:**
1. `web/js/api.js` -- add `export function lastCallAt()` (0 before any call), stamped in `call()`. `leave(keepalive)` calls `keep('')` only when `r.ok`, and its comment says so. `join`, `readState` and the actions are unchanged -- DW-168; the heartbeat's "since the last request".
2. `web/index.html` -- `hidden` on `#new-game`, and `<div id="seat"></div>` after it in the header. Keep `>New game</button>` and every other static word -- New game only while seated; the seat area. No inline style or script.
3. `web/js/view.js` -- extend, don't copy:
   - add R-1's eleven entries to `WORDS`;
   - add `queue` to `KNOWN_PHASES`, and `build` returns `[]` for it;
   - `export function seatNodes(seat, busy)` returns the seat area's nodes, keyed for `patch`:
     - `seated` → `p` `seat:line` `seated` + button `give-up`;
     - `queued` → `p` `seat:line` `` `${WORDS.queued} ${position}` `` (no position part unless it is a number) + `p` `seat:wait` `queueWait` + button `leave-queue`;
     - `seatEnded`, `placeEnded`, `gaveUp`, `leftQueue` → their line + button `join`;
     - `joining` → `p` `joining`;
     - `refused` and `unknown` → `join` only and nothing, respectively;
     - busy keys `aria-disabled`.
   - `focusTarget(main, newGameButton, seatArea)`: after next-day, New game when it is not `hidden`, else the seat area's first button.
4. `web/js/main.js` --
   - **State and constants:** `HEARTBEAT = 30000` (a top-level `const`, which `api-docs.test.sh` reads), and a seat status as in Always. `render` patches `#seat` with `seatNodes`, sets `newGameEl.hidden` to "not seated", and patches `#game` with `build(reply)` only while `seated` or `unknown` (else `[]`). `stateKey` includes the seat status, so a seat change moves focus.
   - **Reads:**
     - `handle` takes `reply.seat` when it is an object;
     - `delayFor` adds `HEARTBEAT - (Date.now() - lastCallAt())` while seated, and returns `null` in an ended status;
     - `schedule` and the timer arm nothing while seated and hidden;
     - a `visibilitychange` listener clears the timer when hidden and seated, and calls `readOnce()` when it becomes visible.
   - **Load (`start`):** with no token, `join()`. On ok, take its `seat`, then read. On not ok or network: `refused`, the server's message or the network action line, and no read. With a token, read; if that first answer's seat is `none` and no status was seen, `join()` once, then read.
   - **Click keys:**
     - `give-up` and `leave-queue` → `leave()`; ok → `gaveUp` / `leftQueue`, timer cleared;
     - `join` → the `joining` status, `join()`, then a read on ok.
     - A read that began before a join or leave does not change the status (a counter).
   - **423 and 503:** `act()` on `423` keeps the server's message as a seat notice (shown in `#status` after `readNotice` and `actionNotice`, cleared by the next action, join or leave), and schedules a read at `0`. A `503` from `join` keeps its message the same way.
   - **`pagehide`:** while seated with `reply.game.phase === 'seasonEnd'`, call `leave(true)` without awaiting.
5. `tests/e2e/fixtures/` --
   - every `state-*.json` gets `"seat": {"status": "seated", "position": null}`, except: `state-queue.json` → queued, position 3; new `state-none.json` → `none`, phase `queue`, day 0;
   - new `seat-seated.json` (`{"seat": {"status": "seated", "position": null}}`) and `seat-queued.json` (`{"seat": {"status": "queued", "position": 3}}`). These are join answers with no `token` member; a test that needs a new token adds `TEST_SEAT_TOKEN` to the body in its plan, so no token-like value is committed in a fixture;
   - new `error-not-seated.json` (`423` body: `code` `not-seated`, `Turn`'s words, `position` 1) and `error-queue-full.json` (`503` body: `code` `queue-full`, the words) -- Task 24. Plans give them their status explicitly, since `serveFixtures` answers an `error-*` file with 409 by default. The contract (b) shape and code checks cover the new `state-` and `error-` files.
6. `tests/e2e/support.js` --
   - `R1` gains R-1's eleven entries;
   - `serveFixtures` answers `leave` by default with `{status: 200, body: {seat: {status: 'none', position: null}}}`, like its default `seat`, and its doc comment says so;
   - add `emulateVisibility(page)`, an init script that overrides `document.visibilityState`/`hidden` from `window.__ocrVisibility`, and `setVisibility(page, state)`, which sets it and dispatches `visibilitychange`;
   - add `recordFetchInit(page)`, an init script that records each `fetch`'s method, path and `keepalive` flag (no header values) -- the keepalive flag is not visible on Playwright's request.
7. `tests/e2e/phases.spec.js` -- new tests (fixtures, `page.clock` for timing):
   - a seated quiet page: no read at 29.9 s, a heartbeat at 30 s, the next one 30 s later;
   - hidden: no request of any route for 5 min of clock, also with a `pending` choice whose 250 ms polls stop; one read at once on visible;
   - queued: a read every 5 s, also while hidden;
   - the queued view shows `` `${R1.queued} 3` `` (and 17 for another fixture: as sent, not computed), `queueWait` and Leave the queue; `#game` empty; New game hidden; Leave the queue reachable by Tab;
   - the seated line and Give up;
   - Give up sends `DELETE /seat` with `x-ocurush-seat`, then the `gaveUp` line and Join, the storage key gone, New game hidden, `#game` empty, no read for 60 s of clock; Join sends `POST /seat`, then a read;
   - Leave the queue → `leftQueue`;
   - `seatEnded` and `placeEnded` after `none`, with no `POST /seat` and no read after;
   - a stale token at load joins once;
   - `423` on Next day: the server's message, a `state` read within 100 ms of clock, and the seat line from that read;
   - `503` at load: its message, Join, no read; Join again sends `POST /seat`;
   - failed leave (`network`, then `{status: 500}`): the token kept, still seated, the message shown;
   - a synthetic `pagehide` at `seasonEnd`: one `DELETE /seat` with the header and `keepalive: true`, the key cleared after the `200`; at `scenes`: none.
8. `tests/e2e/phases.spec.js` -- changed tests (each named for the lead's ruling, R-4):
   - "an unknown phase (queue included)…" becomes "an unknown phase shows the waiting line and New game…", with `elsewhere` only;
   - the quiet rows "…no read follows, however long the page waits" become "…no read for 29.9 s, then the heartbeat at 30 s";
   - `otherPhase()` sets a seated seat;
   - the digit tests also remove the queued line's position and cover `state-none`.
9. `tests/e2e/seat.spec.js` (new, live, `clearSeat()` before and after each test) --
   - **(a) Give up hands over (AC3):**
     - A's page is seated, presses Next day and shows an open scene;
     - B's context is queued: the line ends " 1", no `#game` content, no New game;
     - B's token (read with `page.evaluate`, never printed) gets `423` with `position` 1 on `POST /day/advance`;
     - the run before is read through `stackExec` (`Write ##class(OcuRush.Engine.Reset).Run()`);
     - A presses Give up the seat; within 7 s B shows the day-0 line and New game, the run is one more, and A shows `gaveUp` and Join.
   - **(b) 423 live:** A is seated at day 0; `clearSeat()`; A presses Next day: the 423 words in `#status`, then `seatEnded` and Join. Join: A is seated again with New game (the stale-token path, DW-168).
   - **(c) 503 live:** 20 `joinSeat(request)` after a first join takes the seat; a page load shows the 503 words and Join, and sends no `GET /state`.
10. `tests/e2e/heartbeat.spec.js` (new, live) --
    - save `seatIdleWaitingSeconds`, set it to 40 through `stackExec`, and restore it in `finally`/`afterEach` (`Put` of the saved value, or `Kill` when none was stored);
    - A is seated on an open scene, B is queued;
    - for 75 s A stays visible and quiet; record A's `GET /state` times;
    - A has at least two, none closer than 29 s; A's own read answers `seated`, B's `queued`;
    - `test.setTimeout(140000)`.
11. `tests/e2e/season.spec.js` -- changed (named for ruling): after the result, read the page's token, `page.goto('about:blank')`. Within 5 s, a `GET /state` with that token answers `seat.status` `none` (it answered `seated` just before). The title gains "…and leaving the page gives the seat up" -- the live keepalive evidence (AC4). Rule 2: it reuses the one play-through.
12. `docs/api.md` -- DW-170's sentences exactly as Design Notes D-1 gives them (built as written unless the lead vetoes; with R-5 (a) reversed, D-1's alternative sentence).
13. `tests/ci/api-docs.test.sh` -- new checks, each with a negative case on a scratch copy as the file already does:
    - "The seat"'s "when N seconds have passed since its last request" × 1000 equals `main.js`'s `const HEARTBEAT = <n>;`;
    - its "reads the state every N seconds" for the queued page × 1000 equals `const SLOW = <n>;`;
    - the existing four-number regexes still read.

    Update the header comment.

**Acceptance Criteria:**
- **AC1 (4.2 AC10; DW-167).** Given a seated, visible page on a quiet scene, when time passes, then it sends a `GET /state` 30 s after its last request and not sooner. A hidden seated tab sends nothing and reads at once when it is visible again. Live, with someone waiting and the waiting limit at 40 s, the heartbeat keeps the seat for 75 s (`phases.spec.js`, `heartbeat.spec.js`).
- **AC2 (AC11).** Given each seat status, when the page renders, then it shows R-1's words, the position as the server sent it, and only that status's controls: New game and Give up while seated; Leave the queue while queued; Join after an end. `423` and `503` show the server's message (`phases.spec.js`; live in `e2e/seat.spec.js` (b), (c)).
- **AC3 (AC12, Integration, Rules 1-3).** Given two browser contexts over real HTTP as the unprivileged web user, when seated A gives up, then queued B (position 1, refused `423` with 1) is admitted to a fresh game at day 0 with the run one higher. The page consumes `POST`/`DELETE /seat`, the header, the `seat` object, `423` and `503` from a real stack (`e2e/seat.spec.js`).
- **AC4 (AC13).** Given the season's end, when the player leaves the page, then the page sends `DELETE /seat` with the header and `keepalive`, and the seat is free afterwards. No other phase's `pagehide` sends anything (`phases.spec.js`, live `season.spec.js`).
- **AC5 (DW-168).** Given `leave()`, when it answers `200`, then the token is gone. When it fails, the token and the status stay and the message shows. A page whose seat ended while open shows the ended line and does not join until Join is pressed; a stale token at load joins once (`phases.spec.js`, `e2e/seat.spec.js` (b)).
- **AC6 (DW-167, DW-170).** Given `docs/api.md` and `main.js`, when `api-docs.test.sh` runs, then the document's 30 seconds equal `HEARTBEAT` and its 5 seconds equal `SLOW`. "The seat" claims only what `Turn.Gated`, `Seat.Gate` and `Api.Game` do (D-1, as ruled).

### Review Findings

Code review 2026-12-09 (four layers: blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor; 36 raw findings). Fields: severity | fix-risk | footprint | spec-status.

- [x] [Review][Decision] (resolved in the unattended run as a defer: ledger occurrence on DW-170, 2026-12-09T07:02:32Z) The busy paragraph's "such a read waits its turn only to hand the seat over" over-claims in one race — a `GET /state` with the seat's token waits its turn to read, and when the seat ended meanwhile it is answered with the queue (`Turn.Serve`). low | low | in-story | spec-bound (D-1, ruled U-90). Correcting it is public text beyond the ruled texts, so it is not patched here: filed as an occurrence of DW-170 (same root cause) for the lead's adjudication.
- [x] [Review][Patch] A queued page reads again 250 ms after a read that follows an action (a 423's read, or a Join answered queued after Give up pressed within 250 ms of an action), against AD-10's "queued visitors poll at most every 5 s" (Rule 6) [web/js/main.js:118-128] high | low | in-story | clear
- [x] [Review][Patch] Join after Give up renders the given-up game, with its options enabled and focused, until the read after the join answers [web/js/main.js:234-258] med | low | in-story | clear
- [x] [Review][Patch] The queued paused-clock tests start the clock on the joining line, before the queued answer arms the 5 s timer (a race; Rule 19 readiness) [tests/e2e/phases.spec.js:593,702,795,995] med | low | in-story | clear
- [x] [Review][Patch] "pagehide in any other phase sends nothing" dispatches `pagehide` before the state answer is handled, so a handler that drops only its phase clause could pass [tests/e2e/phases.spec.js:1014-1025] med | low | in-story | clear
- [x] [Review][Patch] `heartbeat.spec.js` never reads back the 40 s limit, and its seat assertions come after the read count, so "the heartbeat keeps the seat" (AC1, DW-167) was never shown red [tests/e2e/heartbeat.spec.js:17-20,56-66] med | low | in-story | clear
- [x] [Review][Patch] `heartbeat.spec.js` restores the limit only in `finally` after `other.close()`: a test timeout or a throw leaves 40 s on the stack (Rule 19 hermeticity) [tests/e2e/heartbeat.spec.js:67-70] med | low | in-story | clear
- [x] [Review][Patch] A failing assertion in `seat.spec.js` (b) would print a live seat token [tests/e2e/seat.spec.js:96] med | low | in-story | clear
- [x] [Review][Patch] The take-the-seat-and-advance-until-not-busy block is copied in `seat.spec.js` and `heartbeat.spec.js` (Rule 2) [tests/e2e/seat.spec.js:21-36, tests/e2e/heartbeat.spec.js:31-45] med | low | in-story | clear
- [x] [Review][Patch] The `joining` status's line (AC2, "each seat status") has no test [web/js/view.js:211] med | low | in-story | clear
- [x] [Review][Patch] The focus move on a seat change (Task 4: `stateKey` includes the seat status) is not pinned [web/js/main.js:42-45] low | low | in-story | clear
- [x] [Review][Patch] Seat-line changes are not announced: `#seat` is not a live region [web/index.html:14] low | low | in-story | clear
- [x] [Review][Defer] The whole browser gate (`ci/gate.sh browser`, one Playwright call capped at 600 s) was never run with the new specs together [ci/e2e.sh:34] — settled false by measurement: the gate runs the six `tests/e2e` specs, whose final runs took 78 + 12 + 79 + 18 + 8 + 6 = 201 s in all, well under 600 s; not filed.

Rejected:
- low (by-design): the 423 words stay beside a seat line that a later read shows as seated or queued — the matrix row keeps the message until the next action, join or leave, and the server answers `none`, not `queued` or `seated`, to a token that lost the seat.
- low (wontfix-accepted, reopen_if=a supported browser setting is shown to throw on sessionStorage while the page loads): a tab whose sessionStorage throws takes a seat it cannot keep; rare setting, and the fix is an in-memory token store (credential handling).
- low (by-design): Give up the seat sits between New game and Next day in Tab order with no confirmation — Task 2 places `#seat` after `#new-game`; a confirmation is new public text.
- low (wontfix-theoretical, real if a game row can disappear while a seat is held): a reload answered `409 no-game` stays `unknown` with no control — every admission runs `Reset.NewGame` first (`Seat.Handover`).
- low (by-design): "while its tab is hidden, it sends nothing" leaves out the season-end keepalive leave and a hidden-loaded tab's first read — D-1's ruled text follows AD-10's own wording, and the page is not seated before its first answer.
- low (wontfix-theoretical, real if the wall clock steps back inside one read's round trip): the heartbeat wait is computed from `Date.now()`; the armed `setTimeout` itself is monotonic.
- low (wontfix-theoretical, real if a GET /state can stay unanswered for over 2.5 minutes): a read that never settles stops the heartbeat; 4.1's read loop, and the gateway ends such a request (inference).
- low (wontfix-theoretical, real if two presses within one round trip are common): an action pressed while Give up's DELETE is on its way can show the 423 words beside the gave-up line; the words agree with the status.
- low (wontfix-accepted, reopen_if=leaveSeat handles a failure differently for give-up and leave-queue): the failed Leave the queue path has no test of its own; it is the same `leaveSeat(key)` code that the failed Give up test pins.
- low (rejected, its fix edits the ruled Design Notes): R-4 does not name `season.spec.js`'s extra Tab to Give up or the `state-queue` timed row's new marker; both follow from Task 2 and AC2 and are named here.
- low (wontfix-theoretical): after a failed Give up the earlier heartbeat timer stays armed, so the next read can come under 30 s after the DELETE; the read rate stays one per 30 s.
- false: "B's admission waits for B's next 5 s poll" — `Turn.Gated`'s leave path runs `HandOver` when it is due, so A's DELETE itself resets and admits B.
- low (rejected): the heartbeat test's 140 s budget and the real-time no-read windows of a refused join — both runs fit (see the results), and a refused join's no-read is guarded twice.
- false: AC6's D-1 sentences have no `mutation:` line — documentation text; its numbers are pinned by `api-docs.test.sh`.

## Spec Change Log

- 2026-12-09 (lead, spec validation): R-1, R-5 (a), (c), (e), D-1 and R-4 kept as planned (vetoes U-88 to U-91); see `### Lead rulings`.
- 2026-12-09 (lead, resume after the account-switch hold): the implement stage's finalize write had cut this spec from 417 to 248 lines (665a394). `## Design Notes` and the plan's `## Verification` are restored from a0a932f; the build's triage entries from Blind 8 on and its implement-stage results are lost (noted in place); QA's `## Verification` lines and the build's `## Auto Run Result` are kept.

## Review Triage Log

### 2026-12-08 - Review pass
- verdicts: 27 findings - high 0, medium 4, low 21, false 2, maybe-false 0
- findings:
  - `[low]` `[reject]` Blind 1: a queued page admitted while its tab is hidden sends nothing and loses the seat to the idle rule - AD-10 and AC1 say a hidden seated tab sends nothing; it reads at once when visible; the admitting read itself counted as activity.
  - `[low]` `[reject]` Blind 2: a closed queued tab stays in the queue up to 2 minutes - R-5 (c) (ruled) limits the keepalive leave to `seasonEnd`; the server's queue idle rule ends the place.
  - `[low]` `[reject]` Blind 3: a 200 state answer with no usable `seat` leaves the page in `unknown` - the shape file and contract spec guarantee a `seat` object on every state answer; theoretical.
  - `[medium]` `[patch]` Blind 4: the stale-read drop (`seatEpoch`, `again`, `readSoon`) has no test - two `phases.spec.js` tests added (a read in flight at Give up and at Join), and an epoch mutation recorded.
  - `[low]` `[patch]` Blind 5: the `fails` scratch cases of `api-docs.test.sh` pass for any failure - replaced by `fails_with <text>`, which also matches the message.
  - `[medium]` `[patch]` Blind 6: `expect(methods).not.toContain('OPTIONS')` in `season.spec.js` cannot fail (the context reports no request that outlives its page) - the listener, the annotation and the assertion are removed; the seat being free is the evidence.
  - `[low]` `[reject]` Blind 7: a one-element loop is left in the unknown-phase test - R-4 names "with `elsewhere` only"; cosmetic.
  - `[false]` `[reject]` Blind 8: the spec's `status` and `## Auto Run Result` ... (the rest of this entry and of the triage log was lost: the implement stage's finalize write truncated the spec here; the counts in `## Auto Run Result` stand. Restored by the lead 2026-12-09, see `## Spec Change Log`.)

## Design Notes

### For the lead's ruling (veto window; planned in full, built as written unless vetoed)

**R-1. Page-authored words (from the 4.2 spec, unchanged; plain US English, no digit).**

| Key | Exact words |
|---|---|
| joining | `Asking for a seat at the game.` |
| seated | `You have the seat.` |
| giveUp (button) | `Give up the seat` |
| queued (followed by a space and the `position` as sent) | `Another player has the seat. Your place in the queue:` |
| queueWait | `The game opens here when your turn comes. Keep this page open.` |
| leaveQueue (button) | `Leave the queue` |
| seatEnded | `Your seat has ended.` |
| placeEnded | `Your place in the queue has ended.` |
| gaveUp | `You gave up the seat.` |
| leftQueue | `You left the queue.` |
| join (button) | `Join the game` |

- Every 4.1 `WORDS` entry is unchanged. No other new word: a failed join or leave uses 4.1's `networkAction` or the server's message.
- **If R-5 (a) is reversed**, `queueWait` becomes `The game opens here when your turn comes. Keep this page open and in view.`

**R-5. Behavior choices (from 4.2 Part B).**
- **(a)** The queued page keeps reading every 5 s while hidden, so a waiter who switches tabs keeps the place (2 minutes without a request ends it). The hidden rule binds the seated tab: the AC's Given is "a seated player". AD-10 says "queued visitors poll at most every 5 s" and, of the heartbeat, "a hidden tab sends nothing". This plan reads that clause as the seated tab's, and complies with AD-10 either way.
  - **If the lead reads it for every tab:** the queued page also stops while hidden and reads at once on visible, and Task 7's queued-hidden test inverts.
  - That reading also changes D-1's queue sentence and R-1's `queueWait` (both alternatives are given).
- **(c)** "Finishes and leaves" is a keepalive `DELETE` on `pagehide` at `seasonEnd` only. A reload mid-game keeps the seat (`sessionStorage`), and a closed tab mid-game ends through the idle rule. A reload at `seasonEnd` gives the seat up. The reloaded page then holds a dead token, joins once (Decided in-stage 2) and starts again.
- **(e)** The heartbeat is a `GET /state`: no new route, and its answer also shows a seat that has ended.

**D-1. DW-170: corrected `docs/api.md` sentences (public text). Each claims only what the code does.**

What the code does:
- `Turn.Gated` runs `Seat.Gate` for every gated request, with a token or none, and `HandOver` when the seat is empty and a place waits.
- `HandOver` takes the turn (about 5 s at most), runs the reset and admits the head, or skips when the turn is busy. A state read whose handover admitted its own token returns 0 and is served with the turn.
- `Seat.Gate` stamps only a valid token that holds the seat or a place, after the refusal checks it precedes. `Api.Game.Choose` answers `400 bad-request` before `Turn.Route`, and `NextLot`/`Health` never call it.

1. "The seat", third paragraph. It replaces "GET /state with the seat's token answers the game. … It does not wait its turn and is never answered busy.":
   > GET /state with the seat's token answers the game. Without it, it answers the queue: seat with the visitor's place and the phase queue, and nothing of the game being played; that answer is never busy. If the seat is free and someone waits, the read first hands the seat over (see below): for that it waits its turn, about 5 seconds at most, and when the turn does not come in time it leaves the handover to a later request. A read whose handover gives the seat to the visitor who asked is then answered as a read with the seat's token.
2. Fourth paragraph. It replaces its first and last sentences and keeps the middle sentence (the 3 and 30 minutes) as it is:
   > A request to POST /seat, DELETE /seat, GET /state, POST /game, POST /day/advance or POST /scenes/<sceneId>/choice that carries a token counts as activity for that token, also when it is refused or answered busy. GET /lots/next/<itemId> and GET /health do not count, and neither does a choice whose body is answered 400 bad-request, because it is refused before the seat is checked. *(middle sentence unchanged)* While its tab is visible, the page that has the seat reads the state when 30 seconds have passed since its last request, so a player reading a scene keeps the seat; while its tab is hidden, it sends nothing. A page waiting in the queue reads the state every 5 seconds, also while its tab is hidden.

   (If R-5 (a) is reversed, the last sentence becomes: "A page waiting in the queue reads the state every 5 seconds while its tab is visible and sends nothing while it is hidden, so a place whose tab stays hidden for more than 2 minutes ends.")
3. Fifth paragraph:
   > A place in the queue ends after 2 minutes with no request that counts as activity for its token, or with DELETE /seat.
4. The busy paragraph (Errors section). It replaces "A GET /state without the seat's token does not wait its turn and is never answered busy.":
   > A GET /state answered with the queue is never answered busy; such a read waits its turn only to hand the seat over (see "The seat").

`api-docs.test.sh`'s existing regexes still match (3, 30 and 2 minutes), and Task 13 adds the 30 and 5 seconds.

**R-4. Existing tests and guarantees that change (named, with the reason).**
- **`phases.spec.js` "an unknown phase (queue included) shows the waiting line and New game…":** the queue phase is now the queue view, and New game shows only while seated. Kept for `elsewhere`.
- **`phases.spec.js`'s six quiet rows** ("no read follows, however long the page waits"): the seated page now sends a heartbeat at 30 s. They pin "nothing before 30 s, then exactly one".
- **`phases.spec.js` `otherPhase()`:** it gets a seated seat, so it still tests the unknown-phase rule and not the queued poll.
- **`phases.spec.js`'s digit tests:** the queued position is the server's field shown as sent, so it is removed like the day line.
- **`season.spec.js`:** it gains the leave step at its end (live AC4).
- **All 15 fixtures:** they gain a `seat` object (Task 24).
- **`serveFixtures`:** it answers `DELETE /seat` by default.
- **Guarantees:**
  - 4.1's "New game is always shown" becomes "only while seated";
  - 4.1's "otherwise the page does not read" now has the 30 s heartbeat while seated and visible;
  - 4.2's "a failed join at load is followed by a read" becomes "Join and no read";
  - `leave()` no longer forgets the token on a failed request.

  No server guarantee changes.

### Lead rulings (spec validation, 2026-12-09, unattended run; policy d15df50a7)

- **R-1 page words: kept as planned** (veto U-88). The eleven words are built exactly as listed.
- **R-5 (a) queued page reads every 5 s, also while hidden: kept** (veto U-89). AD-10's "a hidden tab sends nothing" is the seated heartbeat's clause; AD-10 also caps a queued visitor's poll at 5 s, and its Prevents (queued visitors eating the license) is met: 4.2's license run measured peak 2 units with 9 queued visitors polling. `queueWait` and D-1's queue sentence keep the planned (not the reversed) text.
- **R-5 (c) keepalive `DELETE` on `pagehide` at `seasonEnd` only, and (e) the heartbeat is a `GET /state`: kept** (decide).
- **D-1 (DW-170) corrected `docs/api.md` sentences: kept as written** (veto U-90). DW-170 is decided by this ruling and closed at this story's adjudication against the delivered text.
- **R-4 changed 4.1/4.2 page guarantees and tests: kept** (veto U-91); each follows from a 4.2b AC. No server guarantee changes.
- **Decided in-stage 2 (a stale token at load joins once): kept** (decide); it is the load's existing join, not a re-join of a tab that saw its seat end.

### Decided in-stage (each reversible inside this story)
1. **The epic context is reused:** it is valid, because no planning artifact is newer than `epic-4-context.md`. The Story 4.2b block was read from `epics.md`.
2. **A stale token at load joins once** (DW-168's stale-token path). Task 23's "no automatic join" needs a last status seen, and a fresh load has none. A load means "I want to play", as in a tab with no token.
3. **A failed join (503, other, network) shows its message and Join, and no read**, because a read with no seat or place shows nothing useful.
4. **The seat words sit in a new header element `#seat`.** `#game` is empty unless the page is seated, so nothing of a game shows to a queued visitor.
5. **New game is hidden with the `hidden` attribute.** `web.test.sh` forbids styling from script.
6. **The quiet rows expect the heartbeat at 30 s** rather than ending before it (both are allowed by Part B Task 25). This pins the heartbeat in every quiet phase.
7. **Live AC4 evidence comes from `season.spec.js`'s end** (Rule 2: one play-through). Live 423, 503 and stale-token evidence come from `e2e/seat.spec.js` (Rule 1-2 integration on a real instance).
8. **A read that began before a join or leave does not change the seat status**, so a late `seated` answer cannot undo a give-up.
9. **A `423` schedules a read at 0 ms** ("read at once"), and its message is kept as a seat notice so the queue view's new phase does not clear it.
10. **`ci/gate.sh shell` runs every `tests/ci/*.test.sh`**, `stack.test.sh` included (about 150-230 s in 4.2). It is the one Verification call that may exceed 150 s. It runs once, last, with `timeout: 600000`, and is never re-submitted.
11. **No planning probe ran.** The following are (inference), measured by the implement stage, with the fallback named:
    - headless Chromium pages are `visible` in two contexts;
    - `page.goto('about:blank')` fires `pagehide`, and the keepalive `fetch` reaches the server (fallback: `page.close({ runBeforeUnload: true })`);
    - same-origin keepalive with a custom header needs no preflight.

### Governing ADs (Rule 6)
- **AD-10:** the heartbeat at most every 30 s while visible, a hidden seated tab silent, the queued poll at most every 5 s, give up and finish-and-leave, only the seated player sees the game. Complied with; R-5 (a)'s reading is for the lead.
- **AD-9:** the page calls only `/ocurush/api`, holds no game rule, keeps the token in `sessionStorage`, and the fixtures satisfy the shape file. No key changes.
- **AD-11:** no color, style, token or art (4.3).
- **AD-12:** `ocr-4-2b-*` stacks only.
- **AD-13:** no role or grant; `OcuRushPlayer` unchanged.
- **AD-17:** targets unchanged. The heartbeat adds one `GET /state` per 30 s. 4.2's license run showed polling holds no unit (inference for the heartbeat).
- **Conventions:**
  - Output: no page or test prints a token;
  - API JSON: the errors are read as `{error:{code,message}}`;
  - Public text;
  - Product defects: none applies, since the story makes no product call.

### Integration (Rules 1-2)
- **Integration ACs:** AC3, live AC2 and AC5 (the page, the consumer, over a real stack).
- **Consumes:**
  - `POST /seat`, `DELETE /seat`, the `X-OcuRush-Seat` header, `GET /state`'s `seat` object and queue view, `423 not-seated` with `position`, and `503 queue-full` (Story 4.2, AD-10);
  - 4.1/4.2's `api.js`, `view.js`, `main.js`, `support.js`, `stack.js` and `ci/e2e.sh`.
- **Consumed-by:**
  - 4.3 (it styles `#seat`, its lines and buttons);
  - 7.2 (the panel shows only while seated);
  - 8.2 (the demo relies on the page's leave and heartbeat behind its proxy).

### Extend, don't copy (Rule 2)
- `seatNodes` uses `patch` and the node helpers of `view.js`, and `focusTarget` gains a fallback.
- The heartbeat is one more wait in `delayFor`/`schedule`, not a second timer loop.
- `leave`/`join` stay in `api.js`.
- `serveFixtures` gains a default, and `stack.js` is reused.
- `season.spec.js`'s play-through is extended, not copied.
- `api-docs.test.sh` is extended.

### Ledger (Rule 17)
- **DW-167:** Tasks 4 and 13; AC1, AC6.
- **DW-168:** Tasks 1, 4, 7 and 9 (b); AC5.
- **DW-170:** D-1, Task 12; AC6 (the lead rules the text at spec validation).

## Verification

Run from the repository root, and check `git rev-parse --show-toplevel` first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`, and nothing that mutates a remote or triggers CI.
- Never read or write `_bmad-output/unattended`, never run `_bmad/scripts/unattended-inbox.sh`, and never read or grep `deferred-work.md`.
- Never `rm` a computed path (Rule 22); restore with `git checkout -- <file>` or `cp`. Read each document once (Rule 13).
- Every command runs in the foreground with `timeout: 600000`, one spec, suite or batch per call, and finishes in under 150 s (the one exception is Decided in-stage 10). Never `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once.
- Pass all of this, and the working directory, to every subagent.
- **Host guard:** before each `ci/stack.sh up`, time `docker ps`. If it takes more than 10 s, or an `up` times out, start nothing more and report it, with no retry. A `401` or "OAuth token revoked" means stop and report.
- State-changing work runs only on `ocr-4-2b-*` stacks this run starts and removes, at most two at once, on 127.0.0.1. The dev slot `c50-rush-a` (`server` `ocurush-slot-a`, `namespace` `SC`) is read-only probing only.
- 🔒 Never print a credential value, a seat token, an engine-log row's text, a capture's text, a failed assertion's text, a product error text, or any query result that could hold the service password or a token. Print counts, booleans, codes and seconds.
- When a test or probe fails, send its output to a file under the session scratchpad, in a folder named `impl-4-2b/` (QA: `qa-4-2b/`, review: `cr-4-2b/`), and print only names, line numbers and codes.
  - Playwright's summary: `grep -E '^ +[0-9]+ (passed|failed|flaky|skipped)'`.
  - Failing titles: `grep -E '^ +[0-9]+\) '`.
- No test reaches `api.weather.gov`.

**Shared surfaces:**
- the stack's one seat and queue: every live test clears and takes its own;
- `^OcuRush.Config("seatIdleWaitingSeconds")`: `heartbeat.spec.js` saves and restores it;
- `serveFixtures`'s defaults and `R1`;
- every state fixture's `seat`;
- `phases.spec.js`'s quiet, timed and digit rows;
- `docs/api.md` "The seat" (`api-docs.test.sh`).

Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (once) `time docker ps`, then `bash ci/stack.sh up 4-2b e2e`. Iterate on page files with `docker compose -f docker-compose.yml -p ocr-4-2b-e2e cp web/<f> iris:/opt/ocurush/web/<f>`. Evidence comes from a stack built from the final tree.
- (loop) One spec per call, `OCR_E2E_STACK=ocr-4-2b-e2e bash ci/e2e.sh <suite> <spec> > <scratch>/impl-4-2b/<name>.txt 2>&1; echo rc=$?`:
  - `browser e2e/phases.spec.js`;
  - `browser e2e/seat.spec.js`;
  - `browser e2e/heartbeat.spec.js` (about 110 s);
  - `browser e2e/season.spec.js`;
  - `browser e2e/board-null.spec.js`;
  - `browser e2e/tablet.spec.js`;
  - `contract contract/contract.spec.js`;
  - `contract contract/seat.spec.js`.

  `license.spec.js` is not rerun: no server or `visitors.sh` change.
- (once) Hermeticity on a fresh `ocr-4-2b-f2` built from the final tree, removing `e2e` first if two stacks are up. Run `contract.spec.js`, `phases`, `seat`, `heartbeat` and `season` forward, then in reverse, all green, one call each. Remove `f2`.
- (once) Unit batch on a fresh `ocr-4-2b-u`: `OCR_UNIT_STACK=ocr-4-2b-u OCR_UNIT_CLASSES='Boundary Clock' bash ci/unit-test.sh > <scratch>/impl-4-2b/u-1.txt 2>&1; echo rc=$?`. Expect `Boundary` 17/17 and `Clock` 3/3, then remove the stack.
  - The full unit gate and the content gate run only if non-test `src/` changes. They then run in 4.2's batches, followed by a regenerated `content/fixture-3day/playthrough.json`.
- (once) With no `ocr-*` stack up, one call each:
  - `bash tests/ci/web.test.sh`;
  - `bash tests/ci/api-docs.test.sh`;
  - `bash ci/gate.sh paths` (`PASS paths`);
  - last, `bash ci/gate.sh shell` (`PASS shell`; Decided in-stage 10).
- (once) **Mutations (Rule 19).** Back up, mutate, observe red, restore with `cp`, then confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC1: `HEARTBEAT` 20000 -> the quiet rows red; the hidden check in `schedule` removed -> the hidden test red; `delayFor`'s heartbeat removed -> `heartbeat.spec.js` red.
  - AC2: New game shown while queued -> the queued-view test red; the position written as `position + 1` -> the queued-view test red; a digit in `WORDS.queued` -> `web.test.sh` and the words test red.
  - AC3: the queued page's poll removed (`delayFor` null for `queue`) -> `e2e/seat.spec.js` (a) red.
  - AC4: the `pagehide` handler removed -> the `phases.spec.js` pagehide test and `season.spec.js` red.
  - AC5: `leave()` forgets the token on failure -> the failed-leave test red; the stale-token join at load removed -> the stale-token test red.
  - AC6: `HEARTBEAT` 25000 in `main.js` only -> `api-docs.test.sh` red.

**Manual checks:**
- `git diff --name-only` (with untracked files) holds only Task 1-13 files and this spec. It holds no `src/OcuRush/` file, no spine, `epics.md`, `_bmad/` or `irislib/` file.
- No non-ASCII byte in `web/js` or the specs (Rule 14), and `bash ci/local-paths.sh` exits 0.
- R-1 and D-1 match byte for byte (`WORDS`, `R1` and `docs/api.md`). `grep -rn 'X-OcuRush-Seat' web/js` finds it only in `api.js`.
- At the end, `ci/stack.sh names` lists no `ocr-4-2b-*` project, and `docker ps -a`, `volume ls` and `network ls` show none.


### Implement stage results and review-pass mutation lines

Lost: the implement stage wrote its `Results` and five review-pass `mutation:` lines here, and its finalize write truncated the spec before the commit (665a394). The counts survive in `## Auto Run Result`; the QA lines below re-demonstrate every AC (37 lines).

### QA mutations (Rule 19)

Each line was applied to the page file on the throwaway stack `ocr-4-2b-q1`, observed red, and restored with `cp` (the diff stat unchanged). Titles are shortened; every test is in `tests/e2e/phases.spec.js` unless named.

- mutation: `HEARTBEAT` 30000 → 20000 → the six quiet rows ("no read for 29.9 s, then the heartbeat at 30 s") and "a seated quiet page sends no read at 29.9 s…" (QA)
- mutation: the heartbeat wait removed from `delayFor` → the same seven tests (QA)
- mutation: the heartbeat wait removed from `delayFor` → `tests/e2e/heartbeat.spec.js` "the heartbeat keeps the seat for 75 s…" (QA)
- mutation: `hiddenSeated` always false and the hidden branch of the `visibilitychange` listener removed → "a hidden seated tab sends no request for five minutes…", "…with a choice pending…", "a read on its way when the tab is hidden…" (QA)
- mutation: `hiddenSeated` always false (listener kept) → "a read on its way when the tab is hidden does not start the next one" (QA; the listener's `clearTimer` and the `readOnce` guard each cover the other for a timer that is armed, so only the in-flight read tells them apart)
- mutation: no read on `visibilitychange` to visible → the three hidden-tab tests (QA)
- mutation: `delayFor` answers null for `queued` → "a queued page reads every 5 s, also while its tab is hidden" and "state-queue: the next read comes after 5 s and not before" (QA)
- mutation: `delayFor` answers null for `queued` → `tests/e2e/seat.spec.js` "Give up hands the seat to the queued visitor…" (QA)
- mutation: `hiddenSeated` also true for `queued` → "a queued page reads every 5 s, also while its tab is hidden" (QA)
- mutation: New game shown while queued → "the queued view: the place as the server sent it…" (QA)
- mutation: the place written as `position + 1` → "the queued view: the place as the server sent it…" (QA)
- mutation: a digit in `WORDS.queued` → "WORDS holds the story table byte for byte…" and "no digit appears outside the day line: state-queue" (QA)
- mutation: a digit in `WORDS.queued` → `tests/ci/web.test.sh` "web/ breaks none of the rules" (QA)
- mutation: a 423's message not kept as the seat notice → "a 423 on Next day shows the server message, reads within 100 ms…" and `tests/e2e/seat.spec.js` "a 423 on Next day shows the server message, then the ended seat and Join…" (QA)
- mutation: a 423 read scheduled at 5 s instead of at once → "a 423 on Next day shows the server message, reads within 100 ms…" (QA)
- mutation: a refused join shows the network line, not the server's message → "a 503 at load shows the server message and Join with no read…" (QA)
- mutation: a refused join followed by a read (and `refused` readable) → `tests/e2e/seat.spec.js` "a full queue shows the 503 words and Join, and the page sends no state read" (QA)
- mutation: `leave()` forgets the token whatever the answer → "a leave that fails keeps the token and the seat and shows the message" (QA)
- mutation: a failed leave ends the status as gave up → "a leave that fails keeps the token and the seat and shows the message" (QA)
- mutation: the `pagehide` handler sends in every phase → "pagehide in any other phase sends nothing" (QA)
- mutation: the `pagehide` handler sends without `keepalive` → "pagehide at the season end sends one keepalive DELETE /seat…" (QA)
- mutation: the `pagehide` handler removed → `tests/e2e/season.spec.js` "…and leaving the page gives the seat up" (QA)
- mutation: the stale-token join at load removed → "a token the server no longer knows joins once at load, then reads" (QA)
- mutation: `seatEnded` read again → "a seat that ended shows its line and Join, and neither joins nor reads again" (QA)
- mutation: `placeEnded` read again → "a place that ended shows its line and Join, and neither joins nor reads again" (QA)
- mutation: the game shown whatever the seat status → "Give up sends DELETE /seat with the header, then shows the gave-up line and Join…" (QA)
- mutation: `focusTarget` ignores the seat area → "Give up sends DELETE /seat with the header, then shows the gave-up line and Join…" (QA)
- mutation: `HEARTBEAT` 25000 in `main.js` only → `tests/ci/api-docs.test.sh` "the document's 30 seconds are HEARTBEAT and its 5 seconds are SLOW" (QA)
- mutation: `SLOW` 4000 in `main.js` only → `tests/ci/api-docs.test.sh` "the document's 30 seconds are HEARTBEAT and its 5 seconds are SLOW" (QA)
- mutation: the epoch check of a read in flight removed → "a read on its way when Give up is pressed does not bring the seat back…" and "a read on its way when Join is pressed is dropped…" (QA; both now wait on a held answer, not on a real-time delay)
- mutation: the queued line always writes the place (`null` shown) → "a queued place that is not a number is shown with no place" (QA, new)
- mutation: an earlier refusal's message kept when Join is refused again → "a Join the server refuses again shows its new message and Join, and reads nothing" (QA, new)
- mutation: `act` keeps the seat notice → "the 423 message stays through the read that follows and goes with the next action" (QA, new)
- mutation: `leaveSeat` keeps the seat notice → "the 423 message goes when the queued player leaves the queue" (QA, new)
- mutation: Give up not `aria-disabled` while in flight → "Give up is aria-disabled while its request is on its way, and a second press sends nothing" (QA, new)
- mutation: both busy guards of a seat action removed → "Give up is aria-disabled while its request is on its way, and a second press sends nothing" (QA, new)
- mutation: a digit in the Join button after an ended status → "no digit appears after the player gave up the seat", "…left the queue" and "no digit appears after a queued place ended" (QA, new)

Equivalent, not counted: the `visibilitychange` listener's `clearTimer` removed alone, and a read started in `joinSeat` after a refusal alone (`reads()` stops both).

### QA files

- `tests/e2e/phases.spec.js` (QA): eight tests added in "the page shows the seat and keeps it" (place not a number, a second refused Join, the 423 notice stays and goes at the next action and at Leave the queue, the busy Give up, no digit after gave up, left the queue and a place that ended); three in-flight tests rewritten on a held answer.
- `tests/e2e/support.js` (QA): `hold()` and the `until` member of a `serveFixtures` entry.

### Code review mutations and results (Rule 19)

Each mutation was applied to a copy of the page file served by the throwaway stack `ocr-4-2b-cr` (the repository file untouched), observed red at the named assertion, and the stack's file restored and compared byte for byte.

- mutation: the queued page keeps `FAST` after a read that follows an action (the pre-review `delayFor`) → "a 423 on Next day shows the server message, reads within 100 ms, and the seat line follows the read; queued, it reads again after 5 s and not before" (CR; red at the count after 4.8 s)
- mutation: `joinSeat` keeps the last state (no `reply = null`) → "Give up sends DELETE /seat with the header, … Join asks again, shows no game until its read answers, and reads" (CR; red at no option while the read is held)
- mutation: the `pagehide` handler without its phase clause (`seated` and a game, any phase) → "pagehide in any other phase sends nothing" (CR; red at the leave count, now that each page waits for its own state answer)
- mutation: the heartbeat wait removed from `delayFor` → `tests/e2e/heartbeat.spec.js` "the heartbeat keeps the seat for 75 s…" (CR; red at A's own read answering seated, with the limit read back as 40; the `afterEach` then put the limit back and cleared the seat)
- mutation: `seatNodes` shows nothing while joining → "a join on its way shows the joining line and no control, and nothing is read before its answer" (CR, new)
- mutation: `stateKey` without the seat status → "a place that ended shows its line and Join, takes focus to Join, and neither joins nor reads again" (CR)
- mutation: `#seat` without `aria-live="polite"` → "WORDS holds the story table byte for byte, and index.html holds the static words" (CR)
- re-demonstrated (QA line): the epoch check of a read in flight removed → both "a read on its way when Give up / Join is pressed…" tests red, the hidden-tab in-flight test green.

Results on the fresh stack `ocr-4-2b-fin`, built from the final tree (its page files compared byte for byte with the tree), one spec per call: `contract/contract.spec.js` 26 passed, `contract/seat.spec.js` 4, `e2e/phases.spec.js` 94 (78 s), `e2e/seat.spec.js` 3, `e2e/heartbeat.spec.js` 1 (79 s), `e2e/season.spec.js` 1, `e2e/board-null.spec.js` 1, `e2e/tablet.spec.js` 1. With no stack up: `tests/ci/web.test.sh` 12 passed, `tests/ci/api-docs.test.sh` 41, `ci/gate.sh paths` PASS, `ci/local-paths.sh` exit 0. No `src/` file changed, so the unit and content gates did not run. Every `ocr-4-2b-*` stack, volume and network was removed.

### Code review files

- `web/js/main.js`: a queued page reads every `SLOW` whatever the answer; `joinSeat` forgets the last state before it joins.
- `web/index.html`: `#seat` is a polite live region.
- `tests/e2e/support.js`: `openOnScene(page)`, the live take-the-seat-and-advance step `seat.spec.js` and `heartbeat.spec.js` shared as a copy.
- `tests/e2e/seat.spec.js`: uses `openOnScene`; the new-token check compares without printing a token.
- `tests/e2e/heartbeat.spec.js`: uses `openOnScene`; reads back the limit in force (40); asserts the seat before the read count; saves the limit in the test and puts it back in `afterEach`.
- `tests/e2e/phases.spec.js`: the queued ready signal is the waiting line (`seat:wait`); the 423 test pins the next read at 5 s; the Give up test holds the read after Join and expects no game meanwhile; the pagehide test waits for each page's own answer; a new joining-line test; the place-ended test expects focus on Join; the words test expects the live region.

## Auto Run Result

Status: done
Blocking condition: none

- **Summary:** the page shows the seat and keeps it: a seat line with only the controls each status allows (R-1's words), a visible-only 30 s heartbeat for the seated tab, the queued page's 5 s read (also while hidden), Give up, Leave the queue and Join, the server's message for `423` and `503`, a keepalive `DELETE /seat` on `pagehide` at `seasonEnd`, and `leave()` forgetting the token only on `200` (DW-168). `docs/api.md` carries D-1's corrected sentences (DW-170), and `api-docs.test.sh` ties its 30 and 5 seconds to `HEARTBEAT` and `SLOW`. No `src/OcuRush/` file changed.
- **Files changed:** `web/index.html`, `web/js/api.js`, `web/js/view.js`, `web/js/main.js`; `docs/api.md`; `tests/ci/api-docs.test.sh`; `tests/e2e/support.js`, `phases.spec.js`, `season.spec.js`, new `seat.spec.js` and `heartbeat.spec.js`; 13 `state-*` fixtures (a `seat` object) and the new `state-none`, `seat-seated`, `seat-queued`, `error-not-seated` and `error-queue-full`; this spec.
- **Review:** 27 findings, high 0, medium 4, low 21, false 2. Patches applied: 2 medium entries (the unpinned stale-read drop: two new `phases.spec.js` tests and a mutation; the vacuous OPTIONS assertion of `season.spec.js`, removed) and 2 low (`fails_with` in `api-docs.test.sh`; five missing mutation lines, each observed red). Deferred: none. Rejected: 23 findings with the reasons in the Review Triage Log.
- **Follow-up review recommended:** true (two medium entries were patched). Unverified risk: the two new in-flight-read tests use real-time delays of 1.5 s to 4 s inside a paused page clock, so they are the tests most likely to flake under load.
- **Verification:** see Results (implement stage) and the review-pass mutation lines. After the patches: `phases.spec.js` 85 passed, `season.spec.js` 1 passed, `api-docs.test.sh` 41, `web.test.sh` 12, `ci/gate.sh paths` PASS, `ci/gate.sh shell` PASS (33), `ci/local-paths.sh` 0. The implement stage's runs of `seat`, `heartbeat`, `board-null`, `tablet`, both contract specs and the unit batch (`Boundary` 17, `Clock` 3) ran before the review patches, which touch no page, server or other spec file.
- **Residual risks:**
  - The implement subagent issued two Playwright runs in one message three times (all passed), against the stage's one-run rule.
  - A hidden seated tab loses the seat to the idle rule by design, and a queued tab closed mid-queue holds its place up to 2 minutes (R-5 (c)).
  - Give up the seat now sits between New game and the game in Tab order.
