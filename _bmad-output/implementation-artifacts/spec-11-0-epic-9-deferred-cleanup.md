---
title: 'Story 11.0: Epic 9 deferred cleanup'
type: 'bugfix'
created: '2026-12-14'
status: 'done'
baseline_revision: '0f3cec7aeb4c9b8b10cf61ccd1d022e9f9cc45d1'
baseline_commit: '0f3cec7aeb4c9b8b10cf61ccd1d022e9f9cc45d1'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** After the server accepts a seated page's action (New game, Next day or a choice), the page keeps the control busy only until the next `GET /state` read that began after it. A read that comes back as `'error'` releases it too (`web/js/main.js:227`), and the demo proxy's HTML 429 is an `'error'`. So when the proxy refuses that read, New game is enabled again on the old game's view, and a second press starts a second reset (DW-286, Epic 9 retro F2).

**Approach:** Release an accepted action's control only on a read whose outcome is `ok` or `nogame`. A refused read (429, 500 or any other `'error'`) keeps it busy until a later good read. Pin it with `phases.spec.js` cases.

## Boundaries & Constraints

**Always:**
- The page's controls follow the server's answer, never a local guess (AD-9). The rule that a release needs a read that began after the action (`from <= number`) stays.
- Read pacing does not change: after an `'error'` read the next read comes `SLOW` (5 s) later, as today. A read answered `409 busy` or failed by the network still releases nothing, as today.
- The refused read still shows its read notice (`WORDS.networkRead`, or the server's message) in the status line while the control waits.
- Comments state the contract only (Rule 14).

**Never:**
- No change to `api.js`, `view.js` words, the server, the proxy sample, read intervals (`FAST`, `SOON`, `SLOW`, `HEARTBEAT`) or `delayFor`.
- No timer or count that releases a control without a good read.
- No new page words.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Refused read after an accepted New game (DW-286) | Seated on scenes; New game answered 200; the next read answered 429 (HTML, not JSON) | New game stays `aria-disabled="true"`; the status line shows `R1.networkRead`; a press sends no second `POST /game` | Next read 5 s later |
| Error read after an accepted New game | As above, but the read answered 500 `{"error":{...}}` | New game stays busy; the status line shows the server's message | Next read 5 s later |
| Good read after the refused one | The read 5 s later answered `state-day0` | New game is released (no `aria-disabled`), the day-0 line shows, the status line is empty | No error expected |
| Seat given up while an accepted New game waits | New game accepted, a 429 read, then Give up answered 200 | Seat line says `R1.gaveUp`; the status line does not say `R1.newGameWait` | Reads stop, as today |

</intent-contract>

## Code Map

- `web/js/main.js:38` -- `releaseAt`: busy key -> number of the first read that may release it.
- `web/js/main.js:161-190` -- `handle(r)`: outcomes `network`, `busy`, `nogame`, `error` (any non-ok or non-object body, which covers the proxy's HTML 429 and a 500), `stale`, `ok`.
- `web/js/main.js:226-231` -- the release loop in `readOnce`; `outcome === 'error'` in its condition is the defect.
- `web/js/main.js:98-101` -- the status line; `newGameWait` shows while `new-game` is busy and no other line is set, whatever the seat status.
- `web/js/main.js:286-312` -- `leaveSeat`: on 200 sets `gaveUp`/`leftQueue` and stops reading; it leaves `releaseAt` and `ui.busy` alone.
- `web/js/main.js:314-342` -- `act`: on a good answer `releaseAt.set(key, readsStarted + 1)`; its doc comment says "until a read that began after it".
- `web/js/main.js:52,91` -- `reads()` is false once the seat has ended; New game is hidden when not seated, so it can be pressed only while seated.
- `tests/e2e/phases.spec.js:433-499` -- the 9.0 429 cases (a refused read with no action in flight; refused actions). Model for the new cases: the `refused` object, `open`, `status`, `newGameButton`, `R1`.
- `tests/e2e/phases.spec.js:536-552` -- "while New game is on its way ...": the `hold()` + `serve.set('state', ...)` pattern to order the action, the reads and the assertions.
- `tests/e2e/seat-fixtures.spec.js:384-397` -- a Give up answered 200 (`leave` plan entry), seat line `R1.gaveUp`.
- `tests/e2e/support.js:77-130` -- `serveFixtures` plan entries (`raw`, `until`, `delayMs`), `serve.set`, `serve.count`; `hold()` at :201.

## Tasks & Acceptance

**Execution:**
1. `web/js/main.js` -- in `readOnce`'s release loop, release only when the outcome is `ok` or `nogame`; reword `act`'s doc comment to say the control waits for a good read (an `ok` or no-game answer) that began after the action -- DW-286.
2. `web/js/main.js` -- show `WORDS.newGameWait` only while the seat is `seated` -- the fix lengthens the wait, and a seat given up meanwhile would otherwise keep a "Setting up a new game" line (Decided in-stage D2).
3. `tests/e2e/phases.spec.js` -- in "the rows of the I/O matrix", after the 9.0 429 cases, add a table-driven case run for a 429 that is not JSON and for a 500 with a JSON error, each title starting "an accepted New game" (for example "an accepted New game stays busy through a read refused with a 429 that is not JSON, until a good read"): open on `state-scenes` with `POST /game` held; click New game; `serve.set('state', [refused, { file: 'state-day0', until: second.until }])`; release the action; wait for the status line to show the refused read's text; assert New game is `aria-disabled="true"`, that a press (`dispatchEvent('click')`) sends no second `POST /game`, and that it is still busy after 1 s; release the good read; assert New game is no longer `aria-disabled`, the day-0 line shows, and `serve.count('game')` is 1 -- DW-286 pinning test.
4. `tests/e2e/phases.spec.js` -- add the matrix's last row, its title starting "an accepted New game" (for example "an accepted New game still waiting when Give up is answered leaves no new-game line"): New game accepted, a 429 read, then Give up answered 200; assert the seat line `R1.gaveUp` and an empty status line (never `R1.newGameWait`) -- pins task 2.

**Acceptance Criteria:**
- AC1 (DW-286): Given a seated page whose New game the server has accepted, when the next `GET /state` read is refused with a 429 that is not JSON, or answered 500 with an error body, then New game stays `aria-disabled="true"` and a press sends no second `POST /game`; and when a later read answers `ok`, New game is released and the new game's day 0 shows.
- AC2: Given a seated page whose accepted New game is still waiting after a refused read, when Give up is answered 200, then the seat line says the seat was given up and the status line does not say a new game is being set up.
- AC3: Given the browser suite after the change, when it runs on its throwaway stacks, then every existing case passes unchanged (no existing test relied on an error read releasing a control).

### Review Findings

Code review 2026-12-14, full mode, four layers (blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor): 20 raw findings, 8 entries after grouping (high 0, med 1, low 7), all `patch`; 0 decision-needed, 0 deferred, 12 rejected (listed below). Each entry: severity; fix-risk; footprint; spec-status.

- [x] [Review][Patch] Reads that keep failing are pinned for one refused read and about 1 s only, so a release cap or "release on the second read after the action" would pass the suite (Never: "no timer or count that releases a control without a good read"; D1) [tests/e2e/phases.spec.js:598] -- med; low (a test only); in-story; clear. Add a paused-clock case: three refused reads over 10 s keep New game busy with no second `POST /game`, then a good read releases it.
- [x] [Review][Patch] The no-game release has no test: dropping `|| outcome === 'nogame'` goes unnoticed, and a no-game page would keep its only control, New game, disabled [web/js/main.js:227] -- low; low (a test only); in-story; clear (Approach, D1).
- [x] [Review][Patch] The `render` comment does not say that the new-game line shows only while seated (Rule 14) [web/js/main.js:99] -- low; low (a comment); in-story; clear (D2).
- [x] [Review][Patch] `build`'s doc says `ui.busy` holds the keys "sent and not yet answered", but an accepted action stays busy until a good read [web/js/view.js:308] -- low; low (a comment, no word of `WORDS`); in-epic page module; clear (`act`'s contract).
- [x] [Review][Patch] The Give-up case's 500 ms re-check of the empty status line cannot fail: the timer is cleared and `reads()` is false for `gaveUp` [tests/e2e/phases.spec.js:589] -- low; low (a deletion); in-story; clear.
- [x] [Review][Patch] The choice case's title says its options stay busy, but it checks only the first option [tests/e2e/phases.spec.js:565] -- low; low (one assertion); in-story; clear.
- [x] [Review][Patch] The proxy's 429 entry is written four times in the new block (Rule 2: copied, not reused) [tests/e2e/phases.spec.js:503] -- low; low (one shared constant); in-story; clear.
- [x] [Review][Patch] AC3 has no `mutation:` line (Rule 19) [spec `## Verification`] -- low; low (a tracking line); in-story; clear. Record why no mutation applies and the observed evidence.

Rejected:
- `low` (acceptance-auditor, edge-case-hunter x2) A rejoin after Give up shows "Setting up a new game" and a busy New game until the first good read: rare (a refused read after New game, a Give up inside that wait, then a rejoin), one read long, and a fix needs new seat state or contradicts D2 ("a later join's first good read releases it").
- `low` (edge-case-hunter) While a Give up is on its way, a read notice or the new-game line shows instead of "Giving up the seat": unchanged by this story (the same lines showed before it), one `DELETE /seat` long, and a fix reorders the line's precedence.
- `false` (acceptance-auditor) The Give-up case does not check that reads stop: `seat-fixtures.spec.js` "a read on its way when Give up is pressed does not bring the seat back, and none follows" pins it (the read count is unchanged over 60 s).
- `false` (blind-hunter, verification-gap) The `second` hold orders nothing: it keeps the good read from being answered before the busy checks when the runner lags past the 5 s read.
- `false` (verification-gap) The choice and Give-up cases do not check busy before `serve.set`: no read can start before the held answer, and `state-scenes` schedules only the 30 s heartbeat.
- `low` (acceptance-auditor) The verification record is stale after QA (Auto Run Result, the 228 + 2 total as expected, the `rg` search result): the fix edits the spec; AC3's evidence stands (the implement pass's full suite; `phases.spec.js` 89 passed after QA, re-run by this review).
- `low` (blind-hunter) The Review Triage Log's tallies do not match its rows: the fix edits the spec.
- `low` (blind-hunter) D3, the triage row "Only New game is pinned", the Auto Run Result and the Verification totals predate QA's two cases: the fix edits the spec; the QA paragraph records the additions.
- `low` (blind-hunter) The cycle log names two `story_base` values (c4838f4 at the implement spawn, 0f3cec7 at `dev_complete`): a lead-owned log; the two commits differ by two cycle-log lines only, so adjudication is unaffected.

## Spec Change Log

## Review Triage Log
### 2026-12-14 — Review pass
- verdicts: 13 findings from the three finding layers (the intent layer is descriptive) — high 0, medium 1, low 11, false 1, maybe-false 0; rows below group findings that share a root cause
- findings:
  - `[low]` `patch` (blind, edge x2, gap) A Give up leaves `new-game` busy and the rejoin was untested -- the rejoin step was added to the Give-up case: after Join, New game is not `aria-disabled` and the status line is empty (green in the browser run).
  - `[low]` `patch` (blind) The `act` comment was wrapped mid-sentence -- re-flowed.
  - `[low]` `reject` (blind) The Auto Run Result block is stale -- rewritten at finalize.
  - `[medium]` `reject` (blind, edge, intent) A persistent refusal keeps the control busy with no cap -- D1 and the intent ("no timer or count that releases a control without a good read"); by design.
  - `[low]` `reject` (blind) The new cases use fixed sleeps for the negative checks -- the spec asks for "still busy after 1 s"; the waits sit far below the 5 s read.
  - `[low]` `reject` (blind, intent) Only New game is pinned -- D3: Next day and choices share `act` and the release loop.
  - `[low]` `reject` (edge) A dropped or hidden-tab read lengthens the busy window -- the unchanged `from <= number` rule.
  - `[low]` `reject` (gap) The "no second POST" assertion has no mutation of its own -- Rule 19 asks for one mutation per AC; the AC1 mutation is recorded.
  - `[low]` `reject` (gap) The held good read is released after the 1 s check, so the cases do not observe busy during a read in flight -- not required by AC1; the release is asserted after it.
  - `[false]` `reject` (intent) Item 4 is fixed at the status-line surface while `ui.busy` keeps `new-game` -- intended (D2): the control is released by the next good read, now pinned by the rejoin step.
  - `[low]` `reject` (intent x4) Descriptive notes: stubbed proxy, pacing pinned by existing cases, 409 and network paths unchanged -- no defect.

## Design Notes

**Governing decisions:**
- AD-9: the page renders server state only and holds no game rule; busy and released follow the server's answer.
- AD-10: the seated page reads at most every 250 ms; the pacing does not change.
- AD-12: the browser suite runs on throwaway `ocr-11-0-*` stacks through `ci/e2e.sh`, never on the dev slot.

No AC contradicts an AD's Rule. The story touches no ObjectScript, so neither `engineHash` nor any `playthrough.json` changes (AD-7), and no IRIS slot call is needed.

**Ledger inbox (Rule 17):** DW-286 is tasks 1 and 3 (AC1). None is declined.

**Integration ACs (Rule 1/2):** The story introduces no service, module or shared component; it changes one condition and one line in `web/js/main.js`. `Consumes:` the `GET /state` and `POST /game` routes (AD-9) and the proxy's 429 (Story 9.0). `Consumed-by:` none.

**Extend, don't copy (Rule 2):** The new cases reuse the 9.0 `refused` entry, `hold()`, `serve.set` and the `support.js` locators; no helper is added.

**Decided in-stage:**
- D1. Only `ok` and `nogame` release. `network` and `busy` already did not; `stale` returns before the loop. A page whose reads keep failing keeps the control busy and keeps its read notice ("The page keeps trying"); that matches the AC's "released only on an ok or nogame read".
- D2. Give up stays pressable while New game waits (it is its own control). Before, that window was one 250 ms read; with D1 it can be several 5 s reads, and after a 200 Give up the page stops reading, so `new-game` would stay in `ui.busy` and the status line would keep saying a new game is being set up. Showing that line only while seated fixes it without releasing the control early; a later join's first good read releases it as today.
- D3. The pinning case covers New game, the AC's example. Next day and the choices use the same `act` and release loop, so one control pins the shared condition.

## Verification

**Shared surfaces:**
- The release rule of `act`'s controls: any test that expects a control enabled after an accepted action followed by an error read. A search of `tests/e2e` found none (the 9.0 cases refuse the action itself, or a read with no action in flight); the implement stage repeats it (`rg -n "status: (429|5[0-9][0-9])" tests/e2e`).
- The status line while `new-game` is busy (`R1.newGameWait`): `phases.spec.js` "while New game is on its way ...".
- The browser total: 223 + 2 after Story 9.0's QA; this story adds 3 desktop cases (226 + 2). If the first run counts a different "before", record it and expect +3.

Every test added or changed passes on a fresh environment, in either order.

Every command runs in the foreground with `timeout: 600000`, its output in a file under the session scratchpad. Stacks are `ocr-11-0-*`, at most two at once, each removed by its starter (`ci/e2e.sh` removes its own).

**Commands:**
- (loop) `OCR_STORY_KEY=11-0 bash ci/e2e.sh browser e2e/phases.spec.js` -- expected: pass, with the 3 new cases.
- (loop) `bash tests/ci/demo.test.sh` and `bash tests/ci/api-docs.test.sh` (each reads `main.js`) -- expected: pass.
- (once) The browser suite in three calls:
  - `OCR_STORY_KEY=11-0 bash ci/e2e.sh browser e2e/art.spec.js e2e/frame.spec.js e2e/motion.spec.js e2e/phases.spec.js e2e/real.spec.js e2e/pace.spec.js`;
  - `OCR_STORY_KEY=11-0b bash ci/e2e.sh browser e2e/board-null.spec.js e2e/heartbeat.spec.js e2e/season.spec.js e2e/seat-fixtures.spec.js e2e/seat.spec.js e2e/tablet.spec.js`;
  - `OCR_STORY_KEY=11-0d OCR_STACK_PROFILE=local bash ci/e2e.sh browser e2e/dashboard.spec.js`.
  - Expected: pass; the total of the shared-surfaces line.
- (once) Hermeticity: `OCR_STORY_KEY=11-0h bash ci/e2e.sh browser e2e/phases.spec.js -g "an accepted New game"` (the 3 new cases alone, on a fresh stack; the (loop) run has them inside the whole file) -- expected: 3 passed.
- (once) `bash ci/gate.sh shell`, then `bash ci/gate.sh paths`, with no `ocr-*` stack up -- expected: PASS.

**Pinning mutations** (each applied, observed red, reverted, the tree byte-identical, then recorded here as a `mutation:` line):
- AC1: `|| outcome === 'error'` put back in the release condition of `readOnce` → the new case red on "still busy" for both the 429 and the 500 rows.
- AC2: the `seated` condition removed from the `newGameWait` line → the Give-up case red on the status line.

mutation: AC1 -- `|| outcome === 'error'` put back in the release condition of `readOnce` -> all 3 new cases red (both the 429 and the 500 row at "still busy": New game expected `aria-disabled="true"`, received none; the Give-up case at the same assertion); reverted, `web/js/main.js` byte-identical to the fixed file.
mutation: AC2 -- `seated &&` removed from the `newGameWait` line in `render` -> the Give-up case red on the status line (expected empty, received the new-game line), the two refused-read rows still green; reverted, `web/js/main.js` byte-identical to the fixed file.

**QA additions (QA):** `tests/e2e/phases.spec.js` (QA) gains two cases beside the build's three, for the other accepted actions of D3: "an accepted Next day stays busy through a read refused with a 429 that is not JSON, until a good read" and "an accepted choice keeps its options busy through a read refused with a 429 that is not JSON, until a good read". Each holds the action, refuses the next read, asserts the control stays `aria-disabled="true"` with no second request after a press and 1 s, then releases a good read and asserts the control is released and the status line is empty. Run `-g "an accepted"`: 5 passed; the whole file 89 passed (87 + 2); each of the five alone in reverse order on one fresh stack: passed. Browser total after QA: 228 + 2 (226 + 2 + 2 new).

mutation: AC1 (Next day, choice) -- `|| outcome === 'error'` put back in the release condition of `readOnce` -> all 5 "an accepted ..." cases red, including "an accepted Next day stays busy ..." and "an accepted choice keeps its options busy ..." (control expected `aria-disabled="true"`, received none); reverted, `web/js/main.js` byte-identical (checksum unchanged, `git status --short` shows only the spec files).
mutation: AC2 (the rejoin step) -- `releaseAt.set('new-game', Infinity)` added to the 200 branch of `leaveSeat` (a give-up that leaves the held release unreachable) -> the Give-up case red at its rejoin assertion "New game is not `aria-disabled`" (expected not "true", received "true"), the earlier steps green; reverted, `web/js/main.js` byte-identical.

**Review additions (CR):** `tests/e2e/phases.spec.js` gains two cases: "an accepted New game is released by a read that says there is no game" (the `nogame` release of the Approach and D1) and "an accepted New game stays busy through reads that keep failing, with no second request, until a good read" (a paused clock: three refused reads over 10 s keep New game busy and a press sends nothing, then a good read releases it; the Never rule and D1). The new block's 429 entry is one shared constant (`refusedRead`); the choice case also checks that no option of its scene is enabled while the action waits; the Give-up case drops its 500 ms re-check, which could not fail. Comments: `render` in `main.js` (the new-game line only while seated) and `build` in `view.js` (what `ui.busy` holds). Runs on fresh `ocr-11-0cr-*` stacks: `phases.spec.js` 91 passed (89 + 2); `demo.test.sh` 56 passed, `api-docs.test.sh` 45 passed; `ci/gate.sh shell` PASS with no `ocr-*` stack up. The AC2 mutation (`seated &&` removed) was applied again to the edited Give-up case: red at the empty status line after Give up (expected "", received `R1.newGameWait`); reverted, `web/js/main.js` byte-identical. Browser total after review: 230 + 2 (228 + 2 + 2 new).

mutation: no-game release -- `|| outcome === 'nogame'` dropped from the release condition of `readOnce` -> "an accepted New game is released by a read that says there is no game" red at "New game is not `aria-disabled`" (expected not "true", received "true"), the other six "an accepted ..." cases green; reverted, `web/js/main.js` byte-identical.
mutation: reads that keep failing -- `|| (outcome === 'error' && from < number)` added to the release condition of `readOnce` (a second refused read releases) -> "an accepted New game stays busy through reads that keep failing ..." red at its busy check after the second refused read (expected `aria-disabled="true"`, received none), the other six "an accepted ..." cases green; reverted, `web/js/main.js` byte-identical.
mutation: AC3 -- none applies: AC3 is a no-regression criterion, and its evidence is the suite itself. No existing case was changed, and with the new release condition every one passes: the implement pass's browser suite (226 + 2), then `phases.spec.js` whole after QA (89) and after this review (91).

## Auto Run Result

Status: done
Blocking condition: none

Summary: an accepted action's control is now released only by an `ok` or no-game read that began after it; a refused read (429, 500) keeps it busy and shows its read notice. The `newGameWait` line shows only while seated.

Files changed:
- `web/js/main.js`: release condition without `error`; `newGameWait` only while seated; `act` comment.
- `tests/e2e/phases.spec.js`: two table-driven cases (429 not JSON, 500 with error body) and the Give-up case with a rejoin step, all titled "an accepted New game ...".
- This spec: mutation lines, triage log, result.

Review: 13 findings from the three finding layers plus the intent report; 2 patched (rejoin step, comment re-flow), 0 deferred, the rest rejected with reasons in the triage log. Follow-up review recommended: false.

Verification: `phases.spec.js` 87 passed after the patches; `demo.test.sh` 56, `api-docs.test.sh` 45; browser suite 178 + 48 + 2 = 228 passed (226 + 2 expected; unchanged cases pass); hermeticity run (`-g "an accepted New game"`) 3 passed; `ci/gate.sh shell` and `paths` PASS with no `ocr-*` stack up. The AC1 and AC2 mutations were observed red and reverted by the implement pass.

Residual risk: a page whose reads keep failing keeps the control busy until a good read (D1).
