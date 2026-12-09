---
title: "Story 4.2b: The page's seat, queue and heartbeat"
type: 'feature'
created: '2026-12-08'
status: 'done'
baseline_revision: '696ccea535cc7a26a6a9f1d266cf4b34a9ae75fe'
baseline_commit: '696ccea535cc7a26a6a9f1d266cf4b34a9ae75fe'
review_loop_iteration: 0
followup_review_recommended: true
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

## Spec Change Log

- 2026-12-09 (lead, spec validation): R-1, R-5 (a), (c), (e), D-1 and R-4 kept as planned (vetoes U-88 to U-91); see `### Lead rulings`.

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
  - `[false]` `[reject]` Blind 8: the spec's `status` and `## Auto Run Result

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

## Verification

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
