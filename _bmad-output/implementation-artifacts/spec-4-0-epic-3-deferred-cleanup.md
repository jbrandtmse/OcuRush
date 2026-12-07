---
title: 'Story 4.0: Epic 3 Deferred Cleanup'
type: 'bugfix'
created: '2026-12-07'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
  - '{project-root}/docs/handoff/platform-facts.md'
warnings: [oversized, multiple-goals]
deferred: []
---

<intent-contract>

## Intent

**Problem:** One bad row can hold the game hostage. A `Board.Close` failure that repeats fails every `GET /state` with a 500 and an engine-log row per poll until a new game (retro R1, R5, R7). A later effect (`Store.Consequence`) that keeps failing blocks every advance, and the loader accepts an overnight line the composer can never fill (R2). Around them, the retrospective left small engine findings:
- five copies of one KPI lookup, and an Engine/Install direction nobody decided (A6, A2);
- copied queue methods (DW-158);
- literal figures in engine texts (DW-159);
- a board kept without a run re-check (DW-160);
- a play-through report that can go stale unnoticed (DW-161).

**Approach:** Bound both failures and record each failure once.
- A board that cannot be made answers `board: null`, never a 500. It is tried once on each read of the state until `ATTEMPTS` failures for the run and day, and only its first failure writes an engine-log row.
- A consequence row that fails `LATERATTEMPTS` times is marked `failed`, and the next advance goes on without it.
- The loader refuses an overnight line over the bound.

Then close the small findings by extending what exists: one `Require`, one queue base, one digit check, one tree hash. The cube sync stays inside the turn lock (measured, Design Notes); Task 1 confirms it.

## Boundaries & Constraints

**Always:**
- The public words of every engine text stay as they are. The two failed-scene texts get their figure from `SCENESECONDS` through a `{seconds}` slot and read word for word as today.
- Every new failure path ends in a final state. A board's failures write one engine-log row per run and day. A consequence row that becomes `failed` writes one `later-not-applied` row; each failing advance keeps its usual `server-error` row through `Turn`.
- Board, State and their store classes take no engine lock (`Boundary:TestTheSceneProcessTakesNoLock` pins it). The turn lock that `Turn.Serve` holds serializes every player reset, so the run re-check before `Keep` reads without a lock.
- Every count and mark is checked against the current run. Work of another run is refused, logged and changes nothing (AD-5).
- No grant: `OcuRush_Store` tables and columns are covered by the engine role's schema grant. `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` stays green with no change.
- Recorded weather in every test (`GameCase`). No test, probe or gate reaches the real forecast service.
- Comments state the contract (Rule 14).

**Never:**
- No change to NFR1's targets or the gate's limits (`PlayThrough` `ADVANCETARGET`, `CLICKTARGET`, `RESETTARGET`, `LIMITFACTOR`).
- No change to the spine, `epics.md` or `_bmad/` by a build stage. The spine amendments R-3 and R-4 are the lead's (Rule 20).
- No new public text beyond the three `docs/api.md` sentences under R-1 and R-2.
- No change to `Product/Security.cls`, the production items or `tests/contract/`.
- No 4.0b work (DW-139 to DW-144) and no page work.
- No `rm` of a computed path (Rule 22).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Board fails once | Day settled; the first `Close` fails, the next read succeeds | The first `GET /state` answers 200 with `board` null and writes one `board-not-made` row. The next read makes and keeps the board. | No 500. One log row. |
| Board keeps failing | Every `Close` fails (an account the board has no label for) | Reads 1 to 3 each try once and answer 200 with `board` null. From read 4 on there is no try: no cube build and no KPI read. `BoardFailure.Failures` is 3. The day can be advanced. | Exactly one engine-log row for the run and day. |
| Last day's board fails | Day 3 | `phase` is `seasonEnd`, and `board` and `result` are null. | As above. |
| Run moves during Close | A new game between the read and `Keep` | Nothing is kept. One `stale-run` refusal row (source `OcuRush.Engine.Board:Close`). OK. | Not counted as a failure. |
| Consequence fails | A due row whose work fails (an overnight line over the bound, a read error, a verb that writes) | Advance 1 answers 500 and the row's `Errors` is 1. Advance 2 answers 500, the row is `failed` and one `later-not-applied` row is written. Advance 3 completes the day without it. | Nothing of the day is written while it fails. Counting happens after any phase-1 rollback. |
| Consequence apply fails | `Later.Apply` fails in phase 1 (for example a ledger uid that already exists) | Phase 1 rolls back, the row's error is counted, and the same bound applies. | As above. |
| Stale count | A count for another run, or during a reset | Nothing changes. | — |
| Overnight line in content | 513 characters / 512 characters | Fault "The overnight line is longer than 512 characters." at `<path>.overnight` / accepted. | Loader fault list. |
| Unknown KPI task | `KpiDefinitions.Require("nope")` | Throws "OcuRush.Install.KpiDefinitions lists no business KPI for the task nope." | Throws a status. |
| Stale report | The source under `src/OcuRush` (tests excluded) changed after `playthrough.json` was made | `ci/gate.sh content` fails: "content: `<season>`: the report's engine hash `<x>` is not the source's `<y>`; run ci/content-gate.sh `<stack>` `<season>`". A report with no `engineHash` fails the same way. | Exit 1. |

</intent-contract>

## Code Map

Paths are under `src/OcuRush/` unless they start with `ci/`, `tests/` or `docs/`. Lines are at HEAD `9a4755fdcceafe2abcbe97d2db30b6e7eb9dc2ce`.

**Board (R1, R5, R7, DW-160)**
- `Engine/Board.cls`:
  - `Close` (l.75-95) reads the game row (l.78-82) and the run (l.83). It returns early on `Store.Board.Has` (l.84) and `Settled` (l.85). Then it runs `Reset.SyncCubes([ledger cube])` (l.86), `Read` (l.87), `Season.Active.Copy` and `Compose` (l.88-89), and `Store.Board.Keep` (l.90). Any error returns (l.91-93).
  - `LedgerName` (l.131-138) is one of the five lookups.
  - The class doc (l.1-17) says a failure is returned and nothing is kept: rewrite it.
  - XData `Texts` (l.34-55) is in the digit check's scope.
- `Store/Board.cls`: `Keep` (l.24-38), `Has` (l.41-48) and `Read` (l.52-63) are unchanged. The new `Store/BoardFailure.cls` is modeled on it.
- `Engine/Turn.cls` `Serve`, the state branch (l.115-126): `Close`'s status still gates `State.Read`. After this story `Close` returns OK for a counted failure, so `Turn` itself needs no code change. Update the docs of `State` (l.47-50) and `Serve` (l.82-92).
- `Engine/State.cls` `Read` (l.38-77) shows a kept board only (l.62, l.69-70). `Phase` (l.113-128) gives `seasonEnd` with no result. Both are unchanged.
- `Engine/TurnLock.cls` `SECONDS` = 5 (l.10): a request waits up to 5 s for the turn, then answers `busy` (409).
- `Engine/Reset.cls`:
  - `SyncCubes` (l.348-355) runs `BuildOwnCubes` with 5 attempts 2 s apart (l.352).
  - `ClearStore` (l.433-451) clears every persistent `OcuRush.Store.*` class, so the new class is cleared by every reset.
- `Engine/Log.cls`: `Failure`/`Refusal` (l.106-115) and `ROWMAX` (l.25).

**Later effects (R2)**
- `Content/Effect.cls` `overnight` `MAXLEN` 1000 (l.31-33). The schema is unchanged; the new parameter `OVERNIGHTMAX` = 512 goes here.
- `Engine/Composer.cls` `OVERNIGHTMAX` = 512 (l.35) becomes `As COSEXPRESSION = "##class(OcuRush.Content.Effect).#OVERNIGHTMAX"`, so there is one figure and its callers are unchanged (`Later.Fill` l.94; `Test/LaterRule.cls` l.163-164 asserts 512).
- `Content/Loader.cls` `CheckLater` (l.891-906) gains the length check. Content may not read Engine, which is why the bound moves to Content.
- `Engine/Later.cls`:
  - `Work` (l.103-146) stops at the first row error (l.118-131).
  - `Apply` (l.154-170).
  - New: `LATERATTEMPTS` = 2 and `CountError`.
  - Both `Work` and `Apply` gain a trailing `Output failed` (the row id, or "").
- `Engine/Advance.cls`:
  - the `Work` call (l.118) and the `Commit` call (l.128);
  - `Commit` (l.200-240) calls `Later.Apply` (l.216) and rolls back (l.235). It gains a trailing `Output failed`; callers that omit it are unaffected (`Test/Advance.cls`, `LaterScene`, `Routes`).
- `Store/Consequence.cls`:
  - `Status` is `scheduled`/`applied` (l.34-35) and gains `failed`.
  - `Due` lists `scheduled` rows only (l.64-78), so a failed row is never due again.
  - `MarkApplied` (l.82-91).
  - New property `Errors`, and a method that counts.
- `Engine/Choice.cls` `CountError` (l.595-626), with `APPLYATTEMPTS` (l.35): the pattern to follow (world lock, transaction, `Stale`, the log row after the commit).

**KPI lookups (A6, A2)**
- `Install/KpiDefinitions.cls`: `ForTask` (l.165-174) and `ForKind` (l.150-163). `ForKind` calls `Engine.Humidity.Condition` (l.159).
- The five lookups to replace: `Engine/Suppliers.cls` l.25, 59, 74 and 109, and `Engine/Board.cls` l.133.
- Other non-test references to `OcuRush.Install.*` (the allowlist of R-3):
  - `Engine/Advance.cls` l.296 and l.565 (`ForKind`);
  - `Engine/Reset.cls` l.352 (`CustomObjects.List`) and l.388 (`KpiDefinitions.List`);
  - `Engine/ResetRegistry.cls` l.17 (extends `ListData`);
  - `Product/Analysis.cls` l.118 and l.167 (`ProductionItems.List`, `#SCENEITEM`);
  - `Season/Active.cls` l.118 and l.121 (`Kit.Tables`);
  - `Season/Generator.cls` l.27 (`KitManifest.Get`).

**Queues (DW-158)**
- `Store/Decision.cls` `Unsent`/`Claim` (l.60-95), with row `{run, day, sceneId, issueId, letter, chosenAt}`.
- `Store/WeatherCall.cls` `Unsent`/`Claim` (l.76-111), with row `{id, run, day, gameDate, mode, sample, kind}`. Its class doc (l.11-12) explains the copy: replace that sentence.
- The one caller is `Production/DecisionAdapter.cls` l.28-39.

**Texts (DW-159)**
- `Engine/Advance.cls`: `SCENESECONDS` (l.46), `FAILEDTEXT` (l.49) and `NOISSUETEXT` (l.52), used at l.394 and l.423. `GONETEXT` (l.55) has no digit.
- `Content/Loader.cls` `CheckOneText` (l.930-963) splits the text outside slots (`tRest`) and matches a digit (l.960-962). Extract that into a public pure `HoldsDigit(text)`.
- `Test/BoardRule.cls` l.174-183 holds the ad hoc digit loop.
- Every `*TEXT` parameter of `OcuRush.Engine.*` (found by grep): `Lots`, `State`, `Advance`, `Humidity`, `Choice`, `Turn`. `Api/Game.cls`'s texts are out of scope (Decided 4).

**Report (DW-161)**
- `Engine/PlayThrough.cls` l.131-133 builds `report` with `hash` from `Loader.Hash`. The content dir defaults to `Config.Root() _ "content/"` (l.78).
- `Content/Loader.cls` `Hash` (l.144-168) walks with `Files` and hashes the `"<sha>  <path>\n"` manifest.
- `ci/season-hash.sh` is the same algorithm on the host.
- `ci/gate.sh` `suite_content` (l.44-73).
- `ci/content-gate.sh` step 4 (l.188-197).
- `Dockerfile` l.14 copies `src` to `/opt/ocurush/src`, so the container's tree is byte-identical to the host's.
- `content/fixture-3day/playthrough.json` was last written in cb9f6de (3.4b).

**Tests and shared surfaces (read before changing)**
- `Test/BoardScene.cls` `AssertAFailedDayAndAFailedBoard` (l.222-254) asserts today's 500 on a board failure (l.248). It becomes the transient case (Verification, Tests).
- `Test/Boundary.cls`:
  - `TestTheSceneProcessTakesNoLock` (l.738-760) and `TestTheProductionHostsOpenNoTransaction` (l.763-775) scan own methods only (`ScanSceneClasses`, l.687-703). Add `OcuRush.Store.Queue` to both lists, and `OcuRush.Store.BoardFailure` to the no-lock list.
- `Test/GameCase.cls` `Unclean` (l.223) lists the store tables: add `BoardFailure`.
- Tests that compare or set a failed scene's message with `#FAILEDTEXT`/`#NOISSUETEXT` must use the filled words:
  - `Advance` (l.344, 346, 446, 462, 536, 761, 783, 875);
  - `ApiCase` (l.210), `Choice` (l.288), `SceneResponse` (l.166);
  - `State` (l.200, 205, 303), `BoardScene` (l.231);
  - `SceneFinal` (l.95, 243, 294).
- `Test/ChoiceHosts.cls` `TestTheUnsentDecisionsAreListedInOrderAndEachIsClaimedOnce` (l.35-54).
- `Test/ContentLoader.cls`:
  - `TestALaterEffectIsChecked` (l.953-, its table at l.961-968);
  - `TestTheSeasonHashCoversEveryFileButTheReport` (l.891).
- `Test/PlayThroughRun.cls` l.60 asserts `report.hash`.
- `tests/ci/content-gate.test.sh`: the season-hash checks (l.54-113) and `make_gate_tree`/`report` (l.116-).

## Tasks & Acceptance

**Execution** (in order):
1. **Measure the board's turn (R7), before any change.** On a fresh `ocr-4-0-dev` with `OCR_STACK_CPUS=0.75`, play `fixture-3day` over HTTP and record, for each day:
   - (m1) the time of the `GET /state` that makes the board, against the next read;
   - (m2) the status and time of a `POST /day/advance` sent 50 ms after a board-making read starts (one bash call; join with `wait`).

   Record both in `## Verification` and in `docs/handoff/platform-facts.md` under the board section, as "(measured, Story 4.0)".
   - Rule: if no `busy` (409) is seen and m1 adds under 1 s, the sync stays (Decided 1).
   - If m2 answers `busy` in normal play, stop `blocked` with the figures: moving the sync needs R-5.
2. `Store/BoardFailure.cls` (new) and `Engine/Board.cls` -- the bound, the count, one log row, the run re-check (R-1, DW-160) -- AC 1, AC 2.
3. `Test/GameCase.cls` (`Unclean`), `Test/BoardScene.cls`, `Test/BoardClose.cls` with the new double `Test/BoardRunDouble.cls`, and `Test/BoardBound.cls` (new) -- AC 1, AC 2.
4. `Content/Effect.cls`, `Engine/Composer.cls` and `Content/Loader.cls` (`CheckLater`) -- the one overnight bound -- AC 3.
5. `Store/Consequence.cls`, `Engine/Later.cls` and `Engine/Advance.cls` -- counting and `failed` (R-2) -- AC 4. Then `Test/LaterBound.cls` (new).
6. `Install/KpiDefinitions.cls` (`Require`), `Engine/Suppliers.cls` and `Engine/Board.cls` -- the five lookups become `Require` -- AC 5. Then `Test/Boundary.cls` `TestOnlyTheInstallListsAreReadOutsideInstall` (R-3 (A)); if the lead rules (B), follow R-3 (B) instead.
7. `Store/Queue.cls` (new, abstract), `Store/Decision.cls` and `Store/WeatherCall.cls` -- `Unsent`/`Claim` once -- AC 6. Then `Test/ChoiceHosts.cls` and the `Boundary` scan lists.
8. `Content/Loader.cls` (`HoldsDigit`, used by `CheckOneText`) and `Engine/Advance.cls`:
   - `FAILEDTEXT` and `NOISSUETEXT` hold `{seconds}`;
   - a class method gives the filled words, and `Settle` stores them.

   Then the test edits listed in the Code Map, `Test/Boundary.cls` `TestNoEngineTextHoldsADigit`, `Test/AdvanceRule.cls`, and `Test/BoardRule.cls` (loop removed; `Require` test) -- AC 5, AC 7.
9. Report freshness (R-4) -- AC 8:
   - `Content/Loader.cls`: `Hash` becomes a call of a new `TreeHash(dir, skip, Output hash)`, which `PlayThrough` also calls for `<root>src/OcuRush` without `Test`;
   - `Engine/PlayThrough.cls`: `engineHash` after `hash`;
   - `ci/season-hash.sh`: optional second argument, the top-level entry to leave out (default `playthrough.json`);
   - `ci/gate.sh` `suite_content` and `ci/content-gate.sh` step 4;
   - `tests/ci/content-gate.test.sh`; `Test/ContentLoader.cls` and `Test/PlayThroughRun.cls`.
10. Docs:
    - the classes' docs named in the Code Map;
    - `docs/api.md`: R-1's two sentences and R-2's one, word for word;
    - the headers of `ci/gate.sh`, `ci/content-gate.sh` and `ci/season-hash.sh`.
11. Gates (Verification). The content gate runs last, on the final tree, and its `content/fixture-3day/playthrough.json` is kept (a real change: `engineHash`, regenerated from the current engine).

**Acceptance Criteria:**
- **AC 1 (R1, R5, R7; Rule 3; R-1).** Given `fixture-3day` on a fresh stack, day 1 advanced over HTTP, its scenes settled, and a ledger line of the run with an account the board has no label for (so every `Close` fails), when `GET /state` is read 5 times over real HTTP as the unprivileged web user, then:
  - each reply is 200 with `board` null and phase `outcome`;
  - `OcuRush_Store.BoardFailure` holds `Failures` 3 for the run and day;
  - the ledger cube's latest build row and the call log's ledger-KPI reads are the same after read 5 as after read 3;
  - the engine log holds exactly 1 row with the run and day 1 (code `board-not-made`) and 0 `server-error` rows;
  - then `POST /day/advance` answers 200 at day 2; after the line is deleted and day 2 is settled, `GET /state` holds day 2's board.

  Given the transient case (`BoardScene`), when the first read after the failure is made, then it is 200 with `board` null and 1 log row, and once the line is deleted the next read keeps the board as it was. (`BoardBound:TestARepeatingBoardFailureEndsWithNoBoardAndTheDayPlaysOn`, `BoardScene:TestTheBoardIsMadeOnceAndANewGameClearsIt`)
- **AC 2 (DW-160).** Given day 1 settled, when `Close` runs through `BoardRunDouble`, whose `Read` starts a new game after the reads, then no `Store.Board` row exists for either run, `Close` returns OK, and one `stale-run` refusal row with source `OcuRush.Engine.Board:Close` names the old run. (`BoardClose:TestACloseKeepsNothingWhenTheRunChangedBeforeItsKeep`)
- **AC 3 (R2, loader).** Given a later effect whose `overnight` is 513 characters, when the loader checks the season, then the fault "The overnight line is longer than 512 characters." is at `<path>.overnight`. At 512 there is no fault, and `Composer.OVERNIGHTMAX` reads 512 from `Content.Effect`. (`ContentLoader:TestALaterEffectIsChecked`)
- **AC 4 (R2, consequence; Rule 3; R-2).** Given day 1 with the keep option chosen over HTTP (one consequence scheduled for day 2) and its `Effect` changed by SQL so its overnight line fills past 512 characters, when `POST /day/advance` is sent 3 times, then:
  - replies 1 and 2 are 500 `server-error` with the game still at day 1;
  - after reply 2 the row is `failed` with `Errors` 2, and exactly 1 `later-not-applied` row names the run, day 2 and the scene;
  - reply 3 is 200 at day 2, the state's `overnight.consequences` holds no entry for that scene, and a new game returns the starting fingerprint.

  Given an apply error in phase 1 (a ledger row whose uid the consequence would write already exists), when the advance runs, then the row's `Errors` rises by 1 after the rollback. A `CountError` for another run, or during a reset, changes nothing. (`LaterBound:TestALaterEffectThatKeepsFailingIsMarkedFailedAndTheDayGoesOn`, `LaterBound:TestAnApplyErrorIsCountedForItsRowAndAStaleCountIsNot`)
- **AC 5 (A6, A2; R-3).** Given `KpiDefinitions`, when `Require("ledger")` and `Require("supplier-on-time")` are called, then they return the definitions `ForTask` gives, and `Require("nope")` throws a status whose text names `nope`. `grep -n 'ForTask' src/OcuRush/Engine` finds nothing.

  Given the source tree, when `Boundary` scans every class outside `OcuRush.Install` and `OcuRush.Test`, then the only `OcuRush.Install` uses are the allowlisted members (R-3), and a fixture with any other use is found. (`BoardRule:TestRequireGivesTheTaskKpiOrNamesTheTask`, `Boundary:TestOnlyTheInstallListsAreReadOutsideInstall`)
- **AC 6 (DW-158).** Given three unsent rows of each queue, when `Unsent` and `Claim` are called on `Decision` and on `WeatherCall`, then:
  - each lists in id order and claims each row once;
  - an unknown id claims nothing;
  - each gives its own row shape;
  - both are implemented once, in `OcuRush.Store.Queue`, with `Decision` and `WeatherCall` holding no `Unsent` or `Claim` of their own.

  The choice and weather paths stay green (`ChoiceConfirmed`, `Weather`). (`ChoiceHosts:TestTheUnsentDecisionsAreListedInOrderAndEachIsClaimedOnce`, `ChoiceHosts:TestTheUnsentWeatherCallsAreListedInOrderAndEachIsClaimedOnce`)
- **AC 7 (DW-159).** Given every `*TEXT` parameter of every `OcuRush.Engine.*` class and the labels and lines of `Board`'s `Texts`, when `Boundary` checks them with `Loader.HoldsDigit`, then none holds a digit outside a slot, and a fixture with one is found.

  The filled failed-scene words equal, word for word:
  - "The product did not take up this scene's issue within 10 seconds, so the day goes on without it.";
  - "The product did not raise this scene's issue within 10 seconds, so the day goes on without it. Play the day's other scenes, then go on to the next day.".

  `BoardRule` holds no digit loop of its own. (`Boundary:TestNoEngineTextHoldsADigit`, `AdvanceRule:TestTheFailedScenesWordsAreTheRuledOnes`)
- **AC 8 (DW-161; R-4).** Given a content gate run, when `PlayThrough` writes the report, then it holds `engineHash`, which equals `ci/season-hash.sh src/OcuRush Test` on the host. Given a committed report, when `ci/gate.sh content` runs with a changed or missing `engineHash`, then it fails with the matrix's line; with the current one, it passes. `ci/content-gate.sh` step 4 refuses a report whose `engineHash` is not the host's. `content/fixture-3day/playthrough.json` is regenerated from the final tree and committed. (`PlayThroughRun`, `ContentLoader:TestTheSourceHashLeavesOutTheTests`, `tests/ci/content-gate.test.sh`, `bash ci/gate.sh content`)
- **AC 9 (gates).** Given fresh stacks, when the unit gate, the shell suites and the content gate run, then:
  - all pass, with 587 tests declared and run (577 + 10);
  - `git diff` leaves `PlayThrough`'s four timing parameters, `Product/Security.cls` and `tests/contract/` unchanged;
  - `WebApps` passes unchanged.

## Spec Change Log

- 2026-12-07 (lead, spec validation): rulings R-1 to R-4 kept (veto U-72 to U-75); R-5 not authorized; the spine amended for R-3 (dependency paragraph) and R-4 (AD-7); the story kept whole.

## Review Triage Log

## Design Notes

### For the lead's ruling (veto window; planned in full, built as written unless vetoed)

**R-1. A board failure answers `board: null`, bounded, logged once (stored data, changed public behavior and text).**
- *Behavior.* `Close` adds two steps.
  - After its `Has` and `Settled` checks, it returns OK with nothing tried when `Store.BoardFailure.Count(run, day) >= ATTEMPTS` (3).
  - On a failure of the sync, the reads, the compose or the keep, it counts the failure (`Store.BoardFailure.Add(run, day)`, which returns the new count). Only when the count is 1 does it write one `Log.Failure("OcuRush.Engine.Board:Close", "board-not-made", <status text>, run, day)`. Then it returns OK.

  So the state answers 200 with `board` null, never a 500, and the next reads try again up to the bound. Only an error of the counting itself is returned (a 500 through `Turn`, as today). This replaces 3.4b's Matrix rows "Unknown account" and "A read fails" (500, logged per read, retried for ever).
- *Why from the first failure, not after the bound.* AC 1 asks for one engine-log row per run and day. A 500 below the bound would write a `server-error` row per poll through `Turn.Serve` (l.166-167), and the page polls every 250 ms.
- *Stored data.* New `OcuRush.Store.BoardFailure`:
  - `Run` and `Day` (Integer, required), `Failures` (Integer);
  - unique index (Run, Day);
  - `Count(run, day)` and `Add(run, day)` by SQL; `Add` throws on an SQL error.

  It is a store class, so `ClearStore` clears it. A separate class keeps `Store.Board`'s rule: a row is a made board.
- *Public text, `docs/api.md`* (exact):
  - In the `board` bullet, after "made once and kept until the next advance.", add: "If the server cannot make the board, `board` stays `null` and the day can still be advanced. The server tries once on each read of the state, at most three times for the day, and records the first failure in its log."
  - Replace the first sentence of the `result` bullet with: "`result` is `null` until the season's last day is settled, and it stays `null` when the board of that day cannot be made."
- *Alternative (not recommended).* Keep 500 below the bound and log once from `Close`, with `Turn` skipping its `server-error` row for board failures. It costs two code paths, and the page shows up to three errors per day.

**R-2. A later effect that keeps failing is marked `failed` (stored data and public text).**
- *Stored data.* `OcuRush.Store.Consequence` gains `Errors` (Integer, initial 0), and `Status` gains the value `failed`. New `CountError(id, run, max, Output failed)`: an SQL `UPDATE` that holds only while the row is `scheduled` and of the run, adds 1, and at `max` sets `failed`.
- *Engine.*
  - `Later.LATERATTEMPTS` = 2, mirroring `Choice.APPLYATTEMPTS` and `Advance.REPAIRATTEMPTS`.
  - `Later.CountError(id, run)` follows `Choice.CountError`:
    - it takes the world lock and a transaction;
    - it counts only when `Choice.Stale(run)` is "" (or the same check inline);
    - after the commit it writes one `later-not-applied` failure (source `OcuRush.Engine.Later:CountError`; the run, the due day, the scene id as subject, the error's text) when the row became `failed`.
  - `Work` and `Apply` return the failing row's id in a trailing `Output failed`, and `Commit` passes it out.
  - `Advance` counts after `Work` fails, or after `Commit` returns with the world lock released, then returns the original error; a counting error is added to it.
  - The advance that marks the row returns its error. The next one goes on: `Due` no longer lists the row.
- *No player text.* A failed consequence is simply not listed in `overnight`. The engine log has its row.
- *Public text, `docs/api.md`* (exact), in the `overnight` bullet after "...is not listed.": "A consequence that cannot be applied makes the advance fail; after two such failures it is marked failed, recorded in the server's log and not listed, and the next advance goes on without it."

**R-3. The Engine/Install direction of the KPI list (AD amendment; recommend (A)).**
- *(A), recommended: amend the spine's Design Paradigm paragraph and add a check.*
  - Today Engine, Product and Season already read six Install lists (Code Map). Moving only the KPI list would leave five uses that break "Nothing depends on … Install".
  - `KpiDefinitions.ForKind` needs `Engine.Humidity.Condition`, and Content may depend on nothing of ours.
  - Proposed text, replacing "Nothing depends on Api, Page or Install.": "Nothing depends on Api or Page. Nothing depends on Install except to read its data lists, which run no install step and call no product: `OcuRush.Install.ListData` (as a superclass), `KpiDefinitions` (`List`, `ForKind`, `Require`), `CustomObjects.List`, `ProductionItems` (`List`, `SCENEITEM`), `KitManifest.Get` and `Kit.Tables`; a unit test fails on any other use outside Install and the tests [AMENDED 2026-12-07, Story 4.0, unattended ruling: retro A2]."
  - The check is `Boundary:TestOnlyTheInstallListsAreReadOutsideInstall`. It scans own methods, parameters and superclasses, with comments stripped as `Boundary` already does.
- *(B), if the lead prefers.* Move `KpiDefinitions` to `OcuRush.Content.KpiDefinitions`, extending a Content copy of `ListData`'s one method. Move `Humidity.Condition` into Content (`OcuRush.Content.Rules.HumidityCondition(threshold)`), and have `Engine.Humidity.Condition` call it. Then repoint:
  - `Advance` l.296 and l.565, `Reset` l.388, `Board`, `Suppliers` and `Installer.EnsureKpis`;
  - `Product.Security.EnsureKpiListingAccess`, if it names the class;
  - the tests (`Slip`, `Issues`, `HumidityRule`, `SupplierOnTime`, `BoardContract`, `SceneFinal`, `SupplierOnTimeGame`).

  The other five Install uses stay, so (B) still needs a narrower amendment. About 25 more changed lines than (A).

**R-4. AD-7: the report says which engine played it (AD amendment).**
- Proposed text, after "with the season folder's SHA-256 (the report excluded)": ", the SHA-256 of the engine's source (`src/OcuRush` without its `Test` folder, hashed the same way) in `engineHash`," and after "`ci/gate.sh` fails if a season's current hash": " or the source's hash" [AMENDED 2026-12-07, Story 4.0, unattended ruling: DW-161].
- Effect on later stories: any story that changes non-test source reruns the content gate and commits the report. The epic context already asks for this for Engine, Content and Production.

**R-5 (conditional, not built).** Only if Task 1's m2 shows `busy` in normal play. Proposed Concurrency sentence: "A state read whose day needs its board synchronizes the product's cubes and rebuilds the ledger cube before it takes the turn lock, holding no lock while it does; `Board.Close` then reads and keeps under the turn lock, re-checking the run (Story 4.0)." Not built in this story without the lead's ruling: the implement stage stops `blocked` with the figures.

**Not a ruling:** the failed-scene texts' displayed words are unchanged (Decided 3). No grant.

### Decided in-stage (each reversible inside this story)
1. **The cube sync stays inside the turn lock (R7).** Measured, in `docs/handoff/platform-facts.md`, "The board (measured, Story 3.4b)":
   - a ledger cube build takes 31-75 ms, a product sync 19-22 ms, and a KPI read 6-11 ms;
   - the board-making read adds 50-75 ms at 2 CPUs, and 93-295 ms at 0.75 CPU (Story 3.5's table).

   `TurnLock` waits 5 s, so an advance during a board waits and is not `busy`. Only a build that fails on its lock can hold the turn longer (5 attempts, 2 s apart), and that is the repeating failure R-1 now bounds. Moving the sync out would let cube builds run concurrently (Product defects: retry on the build lock) and would amend Concurrency. Task 1 confirms on this story's stack.
2. **`ATTEMPTS` = 3 for the board.** Polls are 250 ms apart, and a cube-lock failure gets two retries. `LATERATTEMPTS` = 2 follows the advance's existing attempt counts.
3. **The failed-scene texts get a `{seconds}` slot**, filled from `SCENESECONDS`, so the displayed words are unchanged. A class method of `Advance` gives the filled words, and the tests use it.
4. **The digit check's scope is `OcuRush.Engine.*`** (the game's texts) and `Board`'s `Texts`. `Api/Game.cls`'s refusal texts state input limits (1 to 50, 0 to 365, the date range) that `docs/api.md` and `tests/ci/api-docs.test.sh` pin as figures. They are not narrative (AD-6), and DW-159 names engine texts.
5. **One overnight bound, in Content.** `Content.Effect.OVERNIGHTMAX` = 512. `Composer.OVERNIGHTMAX` reads it (`COSEXPRESSION`), because the loader may not read Engine. The loader checks the template's length. A filled line that still overflows fails its row and is bounded by R-2.
6. **`engineHash` covers `src/OcuRush` without `Test`.** The recorded weather samples and `art-ids.json` stay outside it; the season hash and the loader already cover what a season reads.
7. **The run re-check is lock-free.** `Boundary` pins that `Board` takes no engine lock. Every player reset runs under the turn lock `Close`'s caller holds, and `Installer.EnsureSnapshot` is the install-time reset (its part of R8 is DW-104, Story 5.1).
8. **Test homes.**
   - `BoardBound` and `LaterBound` are new, each run alone (real days);
   - `BoardClose`, `ChoiceHosts`, `Boundary`, `AdvanceRule`, `BoardRule` and `ContentLoader` gain methods;
   - `BoardScene` and `PlayThroughRun` change with no count change.
9. **No split.** Estimate: about 300 source lines (Board 40, BoardFailure 40, Later and Advance 60, Consequence 25, Queue 40 against minus 40 in the two store classes, Require minus 20, texts 15, hash 30, ci 30) and about 450 test lines, plus about 20 mechanical text-reference edits. Each item is low fix-risk and independent. If the lead wants a split, items 5 to 7 of the scope (queue, texts, report) could become 4.0c; nothing is dropped.
10. **The apply-error fixture is measured.** A product uid is unique, and an SQL insert with a uid that already exists gives SQLCODE -119 (`docs/handoff/platform-facts.md` l.48 and l.59). A ledger row inserted beforehand with the consequence's line uid (`<sceneId>-later1-L1`, which starts `OCR-`, so the reset deletes it) therefore fails `InsertLedger` in phase 1 every time.
11. **Planning probes: none.** No stack was started, the dev slot was not used, and the forecast service was not reached.

### Governing ADs (Rule 6)
- AD-1: no new product call; the gateway's writes are unchanged.
- AD-2: phase 1 still writes later effects; counting runs outside it.
- AD-3: the attempt-count pattern.
- AD-5: run checks, logged refusals, the store cleared by reset.
- AD-6: the loader's checks and the digit rule.
- AD-7: R-4.
- AD-8: figures fill slots.
- AD-12: `ocr-4-0-*` stacks.
- AD-13: no grant.
- AD-14: the task-1 KPI through `Require`.
- AD-15: the Install lists, R-3.
- AD-16: the scene time's texts.
- AD-17: targets and limits unchanged.
- AD-18: the engine log stays bounded.
- AD-19: no clock read added.
- Conventions:
  - Concurrency, unchanged unless R-5;
  - Player-request privileges (no grant);
  - Output, Content files and Engine state;
  - Product defects (cube build lock);
  - Public text (R-1, R-2).

### Integration (Rules 1-2)
- **Integration ACs.**
  - AC 1: `GET /state` over real HTTP consumes `Store.BoardFailure` and `Board.Close`.
  - AC 4: `POST /day/advance` consumes `Later.CountError`.
  - AC 6: `Production.DecisionAdapter` consumes `Store.Queue`; its effect is a carried-out choice (`ChoiceConfirmed`) and a written reading (`Weather`).
  - AC 5: `Board.Read` and `Suppliers` consume `Require`; the board's figures are checked in `BoardScene`.
- **Consumes:** `Reset.SyncCubes`, `Engine.Log`, `Choice.Stale`/`CountError` (the pattern), `Loader.Hash`, `Composer.Filled`.
- **Consumed-by:**
  - 4.1 (the page renders `board`/`result` null in `outcome` and `seasonEnd`; `docs/api.md`);
  - 4.2 (the seat; any engine change reruns the content gate per R-4);
  - every later story that changes non-test source (`engineHash`);
  - 8.2 (an unattended demo cannot be stalled by one bad board or consequence).

### Extend, don't copy (Rule 2)
- `BoardFailure` follows `Store.Board`'s SQL methods.
- `Later.CountError` follows `Choice.CountError`.
- `Require` wraps `ForTask`.
- `Store.Queue` replaces the two copies; its SQL text is the same as today's for both tables.
- `HoldsDigit` is extracted from `CheckOneText`.
- `TreeHash` generalizes `Hash`, and `season-hash.sh` takes an optional skip.
- `BoardRunDouble` follows the existing doubles.

### Ledger (Rule 17)
- DW-158: addressed by Task 7 and AC 6.
- DW-159: addressed by Task 8 and AC 7.
- DW-160: addressed by Task 2 and AC 2.
- DW-161: addressed by Task 9 and AC 8.

None is declined.


### Lead rulings (2026-12-07, unattended; policy d15df50a7e7d856bb74b4e7cd24283e21c1450b1)

- **R-1 kept as written (veto window, U-72).** `board: null` with `Store.BoardFailure` (3 tries per run and day, first failure logged once); the `docs/api.md` sentences exactly as written above.
- **R-2 kept as written (veto window, U-73).** `Consequence.Errors`, status `failed`, `Later.LATERATTEMPTS` = 2; the `docs/api.md` sentence exactly as written above.
- **R-3: option (A) kept (veto window, U-74).** The lead amended the spine's dependency paragraph with the six named Install lists; the build adds `Boundary:TestOnlyTheInstallListsAreReadOutsideInstall`. The build stages do not edit the spine.
- **R-4 kept (veto window, U-75).** The lead amended AD-7 (`engineHash`; `ci/gate.sh` fails on a stale source hash). The build stages do not edit the spine.
- **R-5 not authorized.** The board's cube sync stays inside the turn lock. If Task 1's measurement shows `busy` in normal play, stop `blocked` with the figures; do not move the sync.
- **Size (decide).** The story stays one story despite the `oversized` and `multiple-goals` warnings. The spec is complete, every item is small, and a re-plan would cost more than it saves. If the implement stage cannot finish every task in one pass, it stops `blocked` naming the tasks left, and nothing is dropped.
- **No new grant, no target or limit change, no network in tests.** These hold as the spec states.

## Verification

Run from the repository root (the lead passes its absolute path), and check `git rev-parse --show-toplevel` first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`.
- Never read or write `_bmad-output/unattended`, and never run `_bmad/scripts/unattended-inbox.sh`.
- Never `rm` a computed path (Rule 22): restore with `git checkout -- <file>` or `cp`.
- Read each document once (Rule 13).
- Pass all of this and the working directory to every subagent.
- Every command runs in the foreground with `timeout: 600000`, one class, batch or gate per call, and each finishes under 150 s. Never use `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once.
- State-changing work runs only on `ocr-4-0-*` stacks this run starts and removes, at most two at once, on 127.0.0.1.
- The dev slot `c50-rush-a` (`server` `ocurush-slot-a`, `namespace` `SC` on every MCP call) is for read-only probing. Touch no other instance.
- 🔒 Never print a credential value, an engine-log row's text, a capture's text, a failed assertion's text, a product error text, or any query result that could hold the service password. Print counts, booleans, codes and milliseconds, or text that `OcuRush.Product.Gateway.SecretIn` has cleared. Tests assert log rows by count and code, never by printing text.
- When a test, gate or probe fails, send its output to a file under the session scratchpad in a folder named `impl-4-0/` (QA: `qa-4-0/`, review: `cr-4-0/`). Print only names, line numbers and codes, for example `grep -oE '^FAIL [A-Za-z.]+'`. Pass this paragraph to any subagent.
- No unit test, shell test, content gate or probe reaches `api.weather.gov` (`GameCase` starts every test in recorded mode). Unit tests assert timing only against the gate's limits, never the targets. A test that steps days in-process calls `Reset.SyncCubes()` after each day.
- **Shared surfaces:**
  - the board's failure path: `BoardScene`'s 500 assertion becomes 200 and null;
  - the store tables (`GameCase.Unclean`);
  - `Consequence.Status` values;
  - `Boundary`'s scan lists;
  - the failed-scene message (about 20 test references);
  - `Decision`/`WeatherCall` members (`ChoiceHosts`, `Boundary`);
  - the report's keys (`PlayThroughRun`, `content-gate.test.sh`);
  - `ci/gate.sh content` and `ci/content-gate.sh` step 4;
  - `docs/api.md`;
  - `content/fixture-3day/playthrough.json` (a real change, kept);
  - the declared count, 577 → 587.
- Every test added or changed passes on a fresh environment, in either order.

**Tests** (577 → 587 declared; +10):
- `Test/BoardBound.cls` (new, extends `SupplierSceneCase`), +1: `TestARepeatingBoardFailureEndsWithNoBoardAndTheDayPlaysOn` (AC 1). It ends with a new game and `Unclean()` "".
- `Test/BoardClose.cls`, +1: `TestACloseKeepsNothingWhenTheRunChangedBeforeItsKeep` (AC 2), with `Test/BoardRunDouble.cls` (no tests).
- `Test/LaterBound.cls` (new, extends `SupplierSceneCase`), +2 (AC 4):
  - `TestALaterEffectThatKeepsFailingIsMarkedFailedAndTheDayGoesOn`;
  - `TestAnApplyErrorIsCountedForItsRowAndAStaleCountIsNot`.
- `Test/BoardRule.cls`, +1: `TestRequireGivesTheTaskKpiOrNamesTheTask` (AC 5). The digit loop (l.174-183) is removed.
- `Test/Boundary.cls`, +2:
  - `TestOnlyTheInstallListsAreReadOutsideInstall` (AC 5);
  - `TestNoEngineTextHoldsADigit` (AC 7).
- `Test/ChoiceHosts.cls`, +1: `TestTheUnsentWeatherCallsAreListedInOrderAndEachIsClaimedOnce` (AC 6).
- `Test/AdvanceRule.cls`, +1: `TestTheFailedScenesWordsAreTheRuledOnes` (AC 7).
- `Test/ContentLoader.cls`, +1: `TestTheSourceHashLeavesOutTheTests` (AC 8). A scratch tree with a `Test` folder hashes equal with and without it, and a byte change outside `Test` changes the hash.
- Changed, with no count change:
  - `BoardScene` (AC 1, the transient case);
  - `ContentLoader:TestALaterEffectIsChecked` (two table rows);
  - `PlayThroughRun` (`engineHash`);
  - `GameCase` (`Unclean`);
  - the failed-text references;
  - `Boundary`'s scan lists.
- Shell: `tests/ci/content-gate.test.sh` gains these checks:
  - `season-hash.sh <dir> Test` leaves the folder out;
  - the gate fails on a stale or missing `engineHash` and passes on the current one;
  - `content-gate.sh` step 4 refuses another `engineHash`.

**Commands:**
- (once) `bash ci/stack.sh up 4-0 dev` (Task 1 with `OCR_STACK_CPUS=0.75`). Iterate by copying a changed file in with `docker compose -f docker-compose.yml -p ocr-4-0-dev cp <file> iris:/opt/ocurush/<path>`, then `Do $SYSTEM.OBJ.Load("<path>","ck")` in `iris session IRIS -U SC`. Check `$System.Status.IsOK(sc)`.
- (loop) One class per call while iterating:

  ```
  OCR_UNIT_STACK=ocr-4-0-dev OCR_UNIT_CLASSES='<class>' bash ci/unit-test.sh > <scratch>/impl-4-0/<class>.txt 2>&1; echo rc=$?
  ```

  Print the exit code and the `unit:` counts line only.
- (once) The unit gate on a fresh `ocr-4-0-f1` (`bash ci/stack.sh up 4-0 f1`, no cap). One call per batch, output to the scratchpad, printing the exit code and counts only.
  - Batches:
    1. `AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild WeatherRule HumidityRule LaterRule BoardRule BoardContract`
    2. `CustomCubes CustomObjects Gateway`
    3. `Generator Issues Kit ProductMemberMap`
    4. `Production ResetRegistry SeasonActivation ServiceUser`
    5. `WebApps WorldLock WorldPlan WorldRule`
    6. `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule`
    7. `LaterNotCarried LaterRoles`
    8. `BoardClose BoardRoles PlayThroughBoardFault`
    9. `ChoiceApplied AdvanceRepair SupplierOnTime`
  - Each class alone: `Scene`, `SceneFinal`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`, `PlayThrough`, `PlayThroughFault`, `PlayThroughRun`, `HumidityScene`, `HumidityCap`, `WeatherAhead`, `WeatherGuard`, `Weather`, `Advance`, `Routes`, `NextLot`, `ExpiryScene`, `Reset`, `World`, `Choice`, `ChoiceAgain`, `ChoiceStale`, `Slip`, `SupplierScene`, `SupplierSceneGames`, `BusiestDay`, `WarmUp`, `Installer`, `EngineLog`, `BoardBound`, `LaterBound`.
  - Per method:
    - `LaterScene` (4), `SupplierOnTimeGame` (4) and `BoardScene` (2), with:

      ```
      printf 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"\nDo ##class(%%UnitTest.Manager).RunTest("Test:OcuRush.Test.<Class>:<Method>","/noload/nodelete/run")\nHalt\n' | docker compose -f docker-compose.yml -p ocr-4-0-f1 exec -T iris iris session IRIS -U SC > <scratch>/impl-4-0/<Class>-<Method>.txt 2>&1
      ```

    - Then print `grep -c 'All PASSED'` of the file.
    - `LaterBound` too, if it runs past 140 s as a class.
  - Expected: every call passes; 587 declared, and 587 run counting the per-method runs. Record each call's seconds; a call past 140 s is split next time and recorded.
- (once) Hermeticity on `f1` before it is removed. Run these alone in this order, then in reverse:
  - `BoardBound`;
  - `BoardClose:TestACloseKeepsNothingWhenTheRunChangedBeforeItsKeep`;
  - `LaterBound` (both methods);
  - `ChoiceHosts:TestTheUnsentWeatherCallsAreListedInOrderAndEachIsClaimedOnce`;
  - `BoardScene:TestTheBoardIsMadeOnceAndANewGameClearsIt`.

  Expected: pass, `Unclean()` "", weather mode `recorded`. Then `bash ci/stack.sh down ocr-4-0-f1`.
- (once) Shell suites with no `ocr-*` project up. One file per call: `bash tests/ci/<name>.test.sh > <scratch>/impl-4-0/shell-<name>.txt 2>&1; echo rc=$?`, for `api-docs`, `build`, `content-gate`, `gate`, `repo`, `unit-test`, `workflow`, `stack-cap` and `stack`. Expected: exit 0 each.
  - `ci/stack.sh` is unchanged, so `stack` (92-153 s in Story 3.5) is regression only.
  - If it passes 150 s, record it and do not re-submit.
- (once, last, on the final tree) The content gate on a fresh stack:
  1. `bash ci/stack.sh down ocr-4-0-cg`;
  2. `bash ci/stack.sh up 4-0 cg`;
  3. `OCR_CONTENT_GATE_TIMEOUT=140 bash ci/content-gate.sh ocr-4-0-cg fixture-3day > <scratch>/impl-4-0/cg.txt 2>&1; echo rc=$?`;
  4. `jq -c '{hash, engineHash, result, t: [.timings.advanceToReady.max, .timings.clickToApplied.max, .timings.reset.max]}' content/fixture-3day/playthrough.json`;
  5. `bash ci/gate.sh content; echo rc=$?`;
  6. `bash ci/stack.sh down ocr-4-0-cg`.

  Expected: pass; `engineHash` equals `bash ci/season-hash.sh src/OcuRush Test`; maxima within the limits (4 s, 1 s, 2 s), recorded against the targets (2 s, 0.5 s, 1 s). Keep the regenerated `content/fixture-3day/playthrough.json`: it is a real change (`engineHash` added, played by the current engine). A later source change, such as a review patch, reruns this gate.
- (once) Mutations (Rule 19), loaded on `ocr-4-0-dev` from a scratchpad copy, never by editing the repository. Afterwards reload the repository file and confirm `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC 1:
    - `Close`'s failure path returns the error again → `BoardBound` red (500);
    - no bound check → `BoardBound` red (a build after read 3);
    - log on every failure → `BoardBound` red (log rows above 1).
  - AC 2: no run re-check before `Keep` → `BoardClose:TestACloseKeepsNothingWhenTheRunChangedBeforeItsKeep` red.
  - AC 3: no length check in `CheckLater` → `ContentLoader:TestALaterEffectIsChecked` red.
  - AC 4:
    - `Advance` does not count `Work`'s failed row → `LaterBound` first test red;
    - `CountError` without the run check → `LaterBound` second test red.
  - AC 5:
    - `Require` returns "" for a missing task → `BoardRule:TestRequireGivesTheTaskKpiOrNamesTheTask` red;
    - a scratch Engine class calling `##class(OcuRush.Install.Installer).Check` → `Boundary:TestOnlyTheInstallListsAreReadOutsideInstall` red.
  - AC 6: `Queue.Claim` without `AND Sent = 0` → both `ChoiceHosts` queue tests red.
  - AC 7:
    - `FAILEDTEXT` with "10" in place of `{seconds}` → `Boundary:TestNoEngineTextHoldsADigit` red;
    - the filler uses 11 → `AdvanceRule:TestTheFailedScenesWordsAreTheRuledOnes` red.
  - AC 8:
    - `PlayThrough` omits `engineHash` → `PlayThroughRun` red;
    - `ci/gate.sh` without the engine check (scratchpad copy) → `content-gate.test.sh` red;
    - `content-gate.sh` without it → `content-gate.test.sh` red.
  - AC 9: Rule 19 n/a (gate runs).
- (once) Task 1's m1 and m2 on `ocr-4-0-dev` at 0.75 CPU, before any change (Tasks). Record the figures here and in `docs/handoff/platform-facts.md`.

**Manual checks:**
- `git diff` touches none of these:
  - the spine, `epics.md`, `_bmad/`;
  - `Product/Security.cls`, `Install/ProductionItems.cls`, `tests/contract/`;
  - `PlayThrough`'s `ADVANCETARGET`, `CLICKTARGET`, `RESETTARGET`, `LIMITFACTOR`, `POLLSECONDS`, `CHOICEPOLL`.
- `docs/api.md`'s three new sentences match R-1 and R-2 word for word. No other public text changed.
- No non-ASCII character in code.
- At the end, `ci/stack.sh names` lists no `ocr-4-0-*` project, and `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-4-0-*`.

## Auto Run Result

Status: ready-for-dev
Blocking condition: none
