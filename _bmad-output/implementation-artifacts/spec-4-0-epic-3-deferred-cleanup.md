---
title: 'Story 4.0: Epic 3 Deferred Cleanup'
type: 'bugfix'
created: '2026-12-07'
status: 'done'
baseline_revision: '62276db5fb17110a706b8f63781dae5f69baa9e0'
baseline_commit: '62276db5fb17110a706b8f63781dae5f69baa9e0'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
  - '{project-root}/docs/handoff/platform-facts.md'
warnings: [oversized, multiple-goals]
deferred:
  - summary: >-
      Board.Close's resetting refusal and the BoardFailure.Add error branch have no test.
    evidence: |-
      Both branches are defensive under the turn lock; BoardRunDouble reaches only stale-run. A regression that drops the InProgress check in Board.Stale or swallows an Add error would pass the suite.
    location: >-
      src/OcuRush/Engine/Board.cls (Close, Stale)
    severity: low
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

### Review Findings

Code review, 2026-12-08 (full mode; layers blind-hunter, edge-case-hunter, verification-gap and acceptance-auditor, plus the stage's own gate runs). 37 findings: high 0, medium 4, low 32, false 1. 16 patched, 1 deferred (routed), 20 rejected. Declared unit total 589 → 590 (`BoardClose` +1).

- [x] [Review][Patch] (medium) No test pinned which consequence row an advance error is charged to: without `Later.Apply`'s and `Later.Work`'s reset of `failed`, a phase 1 that fails after the consequences were written would charge the last one, and two such advances would drop a good consequence. `LaterScene:TestAConsequenceIsPartOfPhaseOne` now asserts the named row for a good work, two failed works, a failed event write, a failed mark and a good phase 1 [src/OcuRush/Test/LaterScene.cls:187]
- [x] [Review][Patch] (medium) A keep that `Board.Close` cannot make was counted by no test (R-1's keep half could go back to a 500 per poll). `BoardFaultDouble` mode `keep` and `BoardClose:TestACloseCountsABoardItCouldNotKeep`: OK, 1 failure, 1 `board-not-made` row, only the double's board kept [src/OcuRush/Test/BoardClose.cls:125, src/OcuRush/Test/BoardFaultDouble.cls:31]
- [x] [Review][Patch] The Install boundary scan was looser than the amended rule (R-3): `ListData` passed in any position, the package prefixes had no dot, and property types and initial values, method arguments and return types and projections were not read. `ListData` is now allowed in a superclass list only (`INSTALLSUPER`), and those members are scanned [src/OcuRush/Test/Boundary.cls:675]
- [x] [Review][Patch] The other-run half of the stale-count test pinned neither run guard on its own, and its message named the store's. A direct `Store.Consequence.CountError` call under another run now pins the store's guard; the engine's stays the equivalent mutant QA recorded [src/OcuRush/Test/LaterBound.cls:79]
- [x] [Review][Patch] QA's forged `RunDayIdx` entry: the `Kill` removed every entry of the run, nothing checked the run was clean first, and an exception in the close would have skipped it (a reset keeps the run and does not remove such an entry: probed). Now checked before, killed exactly, and the call is in a `Try` [src/OcuRush/Test/BoardClose.cls:105]
- [x] [Review][Patch] The counting-error test's doc says the insert is refused as a duplicate, but it asserted only the prefix all of `Add`'s errors share; it now also asserts `SQLCODE -119` [src/OcuRush/Test/BoardClose.cls:115]
- [x] [Review][Patch] `BoardBound`'s "no try from read 4 on" assertions had no demonstrated mutation and would pass on an empty build id; read 3 now asserts a build and a ledger-KPI read exist, and the mutation is recorded [src/OcuRush/Test/BoardBound.cls:48]
- [x] [Review][Patch] `BoardScene:TestTheBoardIsMadeOnceAndANewGameClearsIt` (AC 1's transient case) had no `mutation:` line: demonstrated and recorded [Verification, Code review stage]
- [x] [Review][Patch] `ContentLoader:TestTheSourceHashLeavesOutTheTests` claimed a check its body did not run; it now hashes a second tree of the same files with no `Test` folder and asserts the same hash (the spec's Tests line) [src/OcuRush/Test/ContentLoader.cls:937]
- [x] [Review][Patch] `Board.Close`'s and `Turn.State`'s docs said no error is returned after the attempt; the run check before the keep reads the game row and can return one. Docs corrected [src/OcuRush/Engine/Board.cls:85, src/OcuRush/Engine/Turn.cls:50]
- [x] [Review][Patch] `Store.Consequence`'s class doc called `Errors` the bound; corrected to name `Later.LATERATTEMPTS` [src/OcuRush/Store/Consequence.cls:5]
- [x] [Review][Patch] `ChoiceHosts`'s class doc described only the decision queue; it now names the weather-call queue and `Store.Queue` [src/OcuRush/Test/ChoiceHosts.cls:12]
- [x] [Review][Patch] `ci/content-gate.sh`'s header said a stale stack is named whether or not its play passed; a failed report with no `engineHash` is only a failure. Header corrected [ci/content-gate.sh:28]
- [x] [Review][Patch] `ci/season-hash.sh`'s header named one exit-1 case of three; corrected [ci/season-hash.sh:11]
- [x] [Review][Patch] The `ci/install-test.sh` empty-store line (with `BoardFailure`) had never run: `ci/install-test.sh` ran once and passed (warm-up leaves store 0 rows) [ci/install-test.sh:266]
- [x] [Review][Patch] QA's new `BoardClose` methods had not run alone or in reverse order: run alone, forward and reverse, with `BoardBound` right after the counting-error test on the same run; no `RunDayIdx` entry left [Verification, Code review stage]
- [x] [Review][Defer] (medium) A new game about 1 s after a cold stack's first advance left 2 issue analyses at 0.75 CPU: the first capped content gate (`ocr-4-0-cr1`) failed before play with the fingerprint "analyses 2". Not this story's code (the reset and the product's analysis queue); a fresh capped rerun passed and 3 warm repeats left 0 [src/OcuRush/Engine/Reset.cls] — deferred: routed DW-163 owner=4-2-one-seat-a-queue-and-a-reset-between-players

**Rejected** (each with its Rule 15 disposition):
- (medium) A transient product error counts toward a consequence's failure — `by-design` (R-2; the implement review's Blind 5).
- Three quick board failures from a short outage lose the day's board and result — `by-design` (R-1, Decided 2).
- `board: null` cannot tell "not yet" from "given up" — `by-design` (R-1: no new field).
- `Later.CountError`'s world-lock wait could time out every time, so the bound is never reached — `wontfix-theoretical`: a timeout leaves this advance's count out and the next advance counts again; real only if the world lock is held past 10 s on every advance.
- (false) An `Effect` that is not JSON fails `Due` before any row is named — `Schedule` writes it from `%ToJSON` and checks its length; only a hand edit can make it invalid.
- A template under 512 characters can fill past 512 — `by-design` (Decided 5; R-2 bounds the row).
- `season-hash.sh` and `TreeHash` treat an empty or slashed skip differently — `wontfix-theoretical`: no caller passes either; real if a caller does.
- Files `.dockerignore` drops (`*.csv`, `*.code-workspace`) under `src/OcuRush` would make `engineHash` never match — `wontfix-theoretical`: none exists; real if one is added.
- An unclosed `{` before a digit hides it from `HoldsDigit` — `wontfix-theoretical` (the old check's logic; engine texts are source constants).
- `tRows.%Get(0)` and `tFirst.error.code` throw on an already-failing path in `BoardClose`, `BoardBound` and `LaterBound` — low: the test is red either way and `OnAfterOneTest`'s reset recovers the game; the fix adds guards.
- `gate.sh`'s "engine source could not be hashed" branch and `content-gate.sh`'s matching exit have no test — low: `src/OcuRush` always exists; the fix is new test code.
- `content/art-ids.json` and the product image tag are outside both hashes — `by-design` (Decided 6).
- `engineHash` covers the working tree, so a gate run can certify uncommitted source — low: `gate.sh content` on a clean clone fails such a report; the fix adds a guard.
- `BoardFailure.Count` and `Consequence.CountError`'s last `SELECT` do not check `%SQLCODE` after `%Next` — `wontfix-theoretical`: real if a fetch on those tables fails; the fix adds guards.
- A stale `Later.CountError` writes no refusal row — `by-design` (matrix row "Stale count: nothing changes"; R-2 names `Choice.CountError`, which logs none).
- `ChoiceHosts.PausePoll` waits a fixed 0.4 s rather than for a signal — low: a helper older than this story, and at a clean start the adapter has nothing unsent to claim; a signal needs product code.
- The counting error `Advance.CountLater` appends is never tested — `wontfix-theoretical`: real if `Later.CountError` fails after a failed advance; the next advance counts again.
- `BoardFaultDouble.cls` is untracked and `BoardClose` needs it — not a defect: the lead commits it with `BoardClose`.
- The frontmatter `deferred:` still lists the two branches QA pinned — the fix edits the spec under review; DW-162 is pinned (see the DW dispositions).
- The previous triage's rejections (Blind 1, 3, 6, 7, 9; Edge 3 to 7, 9, 10) were checked again; nothing new was found against them.

## Spec Change Log

- 2026-12-07 (lead, spec validation): rulings R-1 to R-4 kept (veto U-72 to U-75); R-5 not authorized; the spine amended for R-3 (dependency paragraph) and R-4 (AD-7); the story kept whole.

## Review Triage Log

### 2026-12-07 - Review pass
- verdicts: 33 findings - high 0, medium 7, low 26, false 0, maybe-false 0; the intent audit gave descriptions only and no finding
- findings:
  - `[low]` `reject` Blind 1: three board tries on quick polls drop the day's board for good - spec-bound by R-1/Decided 2 (ATTEMPTS = 3, no retry past the bound).
  - `[low]` `reject` Blind 2: the last day's failed board is untested - covered by the gap finding patched below.
  - `[low]` `reject` Blind 3: `board: null` cannot tell "not settled" from "given up" - spec-bound (R-1: `board: null`, no new field).
  - `[low]` `reject` Blind 4: the log is silent at the bound - spec-bound (one row per run and day, R-1).
  - `[medium]` `reject` Blind 5: a transient product error counts toward a consequence's failure - spec-bound (R-2: two failed advances mark the row `failed`, one `later-not-applied` row names it).
  - `[low]` `reject` Blind 6: a template under 512 characters can fill past 512, and `MAXLEN` 1000 stays - spec-bound (Decided 5: the filled overflow fails its row and R-2 bounds it; the schema is unchanged).
  - `[low]` `reject` Blind 7: `engineHash` differs if `src/OcuRush` holds a file `.dockerignore` drops - theoretical: `find` shows no `*.csv`, `.env*` or cache file under `src/OcuRush`.
  - `[low]` `patch` Blind 8: `Loader.Tree` copies `Loader.List`'s listing - Rule 2: both now call one private `Entries`. `HoldsDigit` against `CheckOneText` stays: `CheckOneText` also validates slot names (not a copy).
  - `[low]` `reject` Blind 9: the digit check scans `*TEXT` parameters and `Board`'s texts only - spec-bound (Decided 4, AC 7).
  - `[low]` `reject` Blind 10: the spec's Auto Run Result and the stale report - the lead finalizes the spec; the report is regenerated by the final content gate (Task 11).
  - `[medium]` `reject` Edge 1: a transient error counts as a row fault - same as Blind 5.
  - `[medium]` `patch` Edge 2: `BoardFailure.Count`/`Add` throwing returns an error from `Close` - the behavior is spec-bound (R-1 "only an error of the counting itself is returned"); the `Close` doc and the `Turn` doc now state exactly what the code returns.
  - `[low]` `reject` Edge 3: the last day's board past the bound has no retry - spec-bound (R-1: `result` stays null; docs/api.md says so).
  - `[low]` `reject` Edge 4: the Stale check and `Keep` are not atomic - Decided 7: the turn lock serializes every player reset and Boundary pins that Board takes no engine lock.
  - `[low]` `reject` Edge 5: an unclosed `{` hides a digit after it from `HoldsDigit` - the old `CheckOneText` loop had the same logic; the only engine texts are source constants. The doc comment is corrected (patched).
  - `[low]` `reject` Edge 6: the `*TEXT` suffix match - spec-bound (every `*TEXT` parameter is the AC 7 scope).
  - `[low]` `reject` Edge 7: the Install scan skips property expressions - wontfix-theoretical: no class holds one, the allowlist still covers methods, parameters, superclasses and queries.
  - `[medium]` `patch` Edge 8: `ci/install-test.sh` empty-store list lacks `BoardFailure` - added.
  - `[low]` `reject` Edge 9: `season-hash.sh` rejects an empty skip while `TreeHash` takes "" - no caller needs it.
  - `[low]` `reject` Edge 10: same as Edge 9.
  - `[low]` `patch` Edge 11: the `Close` doc claimed the log's error is returned - corrected with Edge 2.
  - `[low]` `reject` Edge 12: the committed report has no `engineHash` - Task 11: the final content gate regenerates and commits it.
  - `[medium]` `patch` Gap 1: `PlayThroughRun` recomputed `engineHash` from `PlayThrough`'s own parameters - it now compares with the literal `"Test"` skip and differs from the no-skip hash.
  - `[low]` `patch` Gap 2: the `tRun + 1` half of the stale count is refused by the store's SQL - the assertion's wording says so; the reset-time half pins the engine check.
  - `[medium]` `patch` Gap 3: the matrix row "Last day's board fails" had no test - `State:TestAFailedSceneMakesTheDayAnOutcomeAndTheLastDayTheSeasonEnd` now fails the day-3 board and asserts OK, `board` and `result` null and `Failures` 3 (no count change).
  - `[low]` `defer` Gap 4: `Close`'s `resetting` refusal and the `BoardFailure.Add` error branches have no test - defensive branches under the turn lock; recorded in `deferred:`.
  - `[low]` `patch` Gap 5: no `mutation:` for the tree-hash skip - recorded.
  - `[low]` `patch` Gap 6: no `mutation:` for the Commit/Apply branch of AC 4 - recorded.
  - `[low]` `patch` Gap 7: no `mutation:` for the Boundary scan lists - recorded (a lock reference in `BoardFailure` and `Queue` turns the lock scan red).
  - `[medium]` `patch` Gap 8: the new `content-gate.test.sh` checks depend on order - each check builds its own tree. The older checks `h1`/`h2` and the 500 capture share folders and fail when run in reverse; they were not changed here (residual risk).
  - `[low]` `patch` Gap 9: the `HoldsDigit` doc described the unclosed brace wrongly - corrected.
  - `[low]` `reject` Gap 10: the committed report has no `engineHash` - same as Edge 12.
  - `[low]` `reject` Gap 11: `Queue.Shape` is empty and not abstract - both subclasses define and test it; a missing one is caught by the queue test.
  - Intent audit: nine divergence notes, descriptive only; every one matches a finding above.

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

### Implementation record (implement stage; the unit gate, shell suites and content gate are the lead's, still to run)

**Task 1 (measured on a fresh `ocr-4-0-dev` at `OCR_STACK_CPUS=0.75`, cgroup `cpu.max` 75000 100000, before any change; `fixture-3day` over HTTP, a first choice in every scene):**
- m1, the `GET /state` that makes the board against the next read: day 1 0.100 s against 0.042 s, day 2 0.091 s against 0.045 s, day 3 0.122 s against 0.029 s. Making the board adds 0.05 to 0.09 s over the read after it (0.06 to 0.09 s over the read before it, which made nothing). Under 1 s.
- m2, `POST /day/advance` sent 50 ms after a board-making read started (the board row deleted first; one bash call, joined with `wait`): day 2 read 0.106 s and advance 200 in 0.276 s, day 3 read 0.128 s and advance 200 in 0.313 s; after the last day the read took 0.086 s and the advance answered 409 `season-over` in 0.034 s. The advance waited for the turn.
- No request answered `busy` (409 with code `busy`; no `busy` string in any output file). Decided 1 holds: the sync stays inside the turn lock, R-5 not needed. The figures are in `docs/handoff/platform-facts.md` ("measured, Story 4.0").

**Declared count:** 577 at HEAD to 587 in the tree, counted as `Method Test...` lines of `src/OcuRush/Test/*.cls`: `BoardBound` 0 to 1, `BoardClose` 2 to 3, `LaterBound` 0 to 2, `BoardRule` 3 to 4, `Boundary` 15 to 17, `ChoiceHosts` 9 to 10, `AdvanceRule` 8 to 9, `ContentLoader` 18 to 19 (+10). `BoardRunDouble` holds no test.

**Added or changed unit classes, each alone on `ocr-4-0-dev` after every changed file was reloaded (`Load "ck"` from `/opt/ocurush`), exit 0 and no failure:**
- `BoardBound` 1 of 1 (7 s); `BoardClose` 3 of 3 (8 s); `BoardRule` 4 of 4 (under 1 s); `Boundary` 17 of 17 (4 s); `ContentLoader` 19 of 19 (1 s); `AdvanceRule` 9 of 9 (1 s); `LaterBound` 2 of 2 (23 s); `ChoiceHosts` 10 of 10 (9 s); `PlayThroughRun` 2 of 2 (120 s, under 140 s).
- `BoardScene` per method: `TestEachDayEndsWithItsBoardAndTheSeasonWithItsResult` All PASSED (14 s); `TestTheBoardIsMadeOnceAndANewGameClearsIt` All PASSED (12 s).
- Other classes the story edits, run alone earlier on the same stack, all with no failure: `Advance` 35 of 35, `SceneFinal` 8 of 8, `SceneResponse` 5 of 5, `State` 12 of 12, `Choice` 12 of 12, `KpiRead` 6 of 6, `Routes` 21 of 21, `SupplierOnTime` 4 of 4, `LaterNotCarried` 3 of 3, `LaterRoles` 1 of 1, `BoardRoles` 2 of 2, `PlayThroughBoardFault` 2 of 2, and the pure batch (`Clock`, `ComposerRule`, `ContentReaders`, `ContentVocabulary`, `HumidityRule`, `LaterRule`, `BoardContract`, `WebApps`, `ResetRegistry`, `WorldRule`) 62 of 62. The lead's gate decides.
- `tests/ci/content-gate.test.sh` on the unmutated tree: 49 passed, 0 failed.

**Mutations (Rule 19), each loaded from a scratchpad copy on `ocr-4-0-dev` (the repository files were never edited), observed red, then the repository file reloaded; afterwards `git status --short` (41 entries) and `git diff --stat` (36 files, 738 insertions, 227 deletions) were unchanged, `HEAD` still 62276db, and every changed source file in the container matched the host by md5:**
- AC 1: mutation: `Close`'s failure path returns the status again after logging -> `BoardBound:TestARepeatingBoardFailureEndsWithNoBoardAndTheDayPlaysOn` red.
- AC 1: mutation: no `Count >= ATTEMPTS` check before the attempt -> `BoardBound:TestARepeatingBoardFailureEndsWithNoBoardAndTheDayPlaysOn` red.
- AC 1: mutation: the log row written on every failure (`Add(...) >= 1` in place of `= 1`) -> `BoardBound:TestARepeatingBoardFailureEndsWithNoBoardAndTheDayPlaysOn` red.
- AC 2: mutation: no run check before `Keep` (`tStale` always "") -> `BoardClose:TestACloseKeepsNothingWhenTheRunChangedBeforeItsKeep` red.
- AC 3: mutation: no length check in `CheckLater` -> `ContentLoader:TestALaterEffectIsChecked` red.
- AC 4: mutation: `Advance` returns `Work`'s error without counting the failed row -> `LaterBound:TestALaterEffectThatKeepsFailingIsMarkedFailedAndTheDayGoesOn` red.
- AC 4: mutation: `Later.CountError` without the reset and run check -> `LaterBound:TestAnApplyErrorIsCountedForItsRowAndAStaleCountIsNot` red.
- AC 5: mutation: `Require` returns the empty value for a missing task (no throw) -> `BoardRule:TestRequireGivesTheTaskKpiOrNamesTheTask` red.
- AC 5: mutation: a scratch class `OcuRush.Engine.ScratchMutant` calling `##class(OcuRush.Install.Installer).Check()` -> `Boundary:TestOnlyTheInstallListsAreReadOutsideInstall` red (the scan assertion; the scratch class was then deleted from the stack and `Boundary` was 17 of 17 again).
- AC 6: mutation: `Queue.Claim` without `AND Sent = 0` -> `ChoiceHosts:TestTheUnsentDecisionsAreListedInOrderAndEachIsClaimedOnce` and `ChoiceHosts:TestTheUnsentWeatherCallsAreListedInOrderAndEachIsClaimedOnce` both red.
- AC 7: mutation: `FAILEDTEXT` holding "10" in place of `{seconds}` -> `Boundary:TestNoEngineTextHoldsADigit` red.
- AC 7: mutation: the filler uses `SCENESECONDS + 1` -> `AdvanceRule:TestTheFailedScenesWordsAreTheRuledOnes` red.
- AC 8: mutation: `PlayThrough` omits `engineHash` from the report -> `PlayThroughRun:TestAPassingPlayThroughCoversEveryOptionAndWritesItsReport` red.
- AC 8: mutation: `ci/gate.sh` without the engine check (a scratchpad tree with the mutated script and the repository's `tests/ci/content-gate.test.sh`, 11 s) -> `tests/ci/content-gate.test.sh` red: 47 passed, 2 failed ("gate.sh content fails a source file edited after the report, with the engine-hash line..." and "gate.sh content fails a report with no engineHash with the same line").
- AC 8: mutation: `ci/content-gate.sh` without the engine check (same method, 12 s) -> `tests/ci/content-gate.test.sh` red: 46 passed, 3 failed (a report with another `engineHash`; a failed report with another `engineHash`; a passing report with no `engineHash`).
- Review pass (scratchpad copies loaded on `ocr-4-0-p1`, the repository files never edited, each reloaded and its class run green again afterwards):
- AC 8: mutation: `Loader.Tree` without its skip check (the hash covers `Test`) -> `ContentLoader:TestTheSourceHashLeavesOutTheTests` red (and `TestTheSeasonHashCoversEveryFileButTheReport`; 17 passed, 2 failed).
- AC 4: mutation: `Advance` returns the error of `Commit` without `CountLater` -> `LaterBound:TestAnApplyErrorIsCountedForItsRowAndAStaleCountIsNot` red (1 passed, 1 failed).
- AC 5: mutation: a reference to `OcuRush.Engine.WorldLock` in `OcuRush.Store.BoardFailure.Count` -> `Boundary:TestTheSceneProcessTakesNoLock` red; the same reference in `OcuRush.Store.Queue.Unsent` -> the same test red (16 passed, 1 failed each). Dropping a class from the scan's list weakens the scan and turns no test red, so the list entries are pinned by these two.
- AC 1: mutation: `Close`'s failure path returns the status again after logging -> `State:TestAFailedSceneMakesTheDayAnOutcomeAndTheLastDayTheSeasonEnd` red (the day-3 read is no longer answered 200; 11 passed, 1 failed), as `BoardBound:TestARepeatingBoardFailureEndsWithNoBoardAndTheDayPlaysOn` does for day 1.
- AC 9: Rule 19 not applicable (gate runs).

**Gates (run by the lead stage on the final tree; source unchanged after the review patches):**
- Unit gate on a fresh `ocr-4-0-f1`, no cap: batches 1 to 9 (99, 32, 49, 46, 32, 50, 4, 7 and 15 tests; 69, 100, 22, 12, 17, 52, 57, 50 and 40 s) and every class alone passed, none past 140 s (slowest `ChoiceRepaired` 122 s, `PlayThroughFault` 121 s, `PlayThroughRun` 104 s). Per method: `LaterScene` 4, `SupplierOnTimeGame` 4 and `BoardScene` 2, all passed. Batches 6 and 7 were sent in one message by the test agent; both passed, and a rerun was not needed for a pass. Declared 587 (577 + 10).
- Hermeticity on `f1`, forward and in reverse (`BoardBound`, `BoardClose` method, `LaterBound`, `ChoiceHosts` weather method, `BoardScene` method): all passed. `f1` removed.
- Shell suites with no `ocr-*` project up: `api-docs` 24, `build` 19, `content-gate` 49, `gate` 8, `repo` 46, `unit-test` 13, `workflow` 33, `stack-cap` 14 and `stack` 64 checks, all exit 0 (`stack` took 152 s, 2 s past the mark, recorded and not re-submitted).
- Content gate (`ocr-4-0-cg`, `fixture-3day`): the first two runs failed one limit only, `clickToApplied` 3.45 s and 2.5 s, with the machine under load (load average 5 to 6, another project's stacks running). A pristine `git archive HEAD` copy run under the same load (`ocr-4-0-bs`) also failed it at 3.596 s (advanceToReady 2.05, reset 0.29), so the breach is the machine's, not this story's change. The third run on the story tree passed: rc 0, result pass, advanceToReady max 2.132 s (target 2 s, limit 4 s; 9 samples), clickToApplied max 0.307 s (target 0.5 s, limit 1 s; 18 samples), reset max 0.304 s (target 1 s, limit 2 s; 3 samples). `engineHash` equals `bash ci/season-hash.sh src/OcuRush Test` and `hash` equals `bash ci/season-hash.sh content/fixture-3day`; `bash ci/gate.sh content` prints PASS content (exit 0). `content/fixture-3day/playthrough.json` was regenerated by this third run (`ocr-4-0-cg`, final tree) and is committed.
- At the end `ci/stack.sh names` lists no `ocr-4-0-*` project, and docker shows nothing named `ocr-4-0-*`.

### QA stage (Story 4.0; DW-162 closed)

**Tests and files added or changed (QA):**
- `Test/BoardFaultDouble.cls` (QA, new, extends `Engine.Board`, no tests): `CloseWith(mode)` runs `Close` with the engine's own reads, then `fail` returns an error from `Read` or `reset` marks the game `resetting`.
- `Test/BoardClose.cls` (QA, +2 tests, 3 to 5; declared 587 to 589):
  - `TestACloseKeepsNothingWhenAResetBeganBeforeItsKeep` (DW-162, `Board.Stale`'s `InProgress` check): OK, no board, no failure counted, one `resetting` refusal row naming the run and day 1.
  - `TestACloseReturnsTheErrorOfCountingAFailure` (DW-162, the `BoardFailure.Add` error branch): with a stale `RunDayIdx` entry (no row behind it) the count is refused, and `Close` returns that error, with no board, no failure row and no `board-not-made` row.
- `Test/BoardBound.cls` (QA, changed, no count change): the count of failures is asserted after each of the five reads (1, 2, 3, 3, 3), so a try that repeats inside one read is caught.
- DW-162: pinned (both branches).

**Mutations (Rule 19), each loaded on `ocr-4-0-dev` from a scratchpad copy (the repository files never edited), observed red, then the repository file reloaded and its md5 compared with the container's; the shell mutations ran in a scratchpad copy of `ci/` and `tests/ci/`:**
- mutation: `Board.Stale` without its `InProgress` check -> `BoardClose:TestACloseKeepsNothingWhenAResetBeganBeforeItsKeep` red (QA)
- mutation: `Board.Close` swallows the error of `BoardFailure.Add` (Try/Catch, no return) -> `BoardClose:TestACloseReturnsTheErrorOfCountingAFailure` red (QA)
- mutation: `Board.Close` counts three failures in one read (three `Add` calls) -> `BoardBound:TestARepeatingBoardFailureEndsWithNoBoardAndTheDayPlaysOn` red (the per-read count; the build's assertions alone stayed green) (QA)
- mutation: `Later.CountError` without its `InProgress` check (the reset half of the stale count) -> `LaterBound:TestAnApplyErrorIsCountedForItsRowAndAStaleCountIsNot` red (QA)
- mutation: `Loader.CheckLater` refuses a line of 512 characters (`>=`) -> `ContentLoader:TestALaterEffectIsChecked` red (QA)
- mutation: `Loader.CheckLater` accepts a line of 513 characters (`> (max + 1)`) -> `ContentLoader:TestALaterEffectIsChecked` red (QA)
- mutation: `ci/gate.sh` hashes `src/OcuRush` without leaving `Test` out -> `tests/ci/content-gate.test.sh` red: 46 passed, 3 failed (QA)
- mutation: `ci/content-gate.sh` hashes `src/OcuRush` without leaving `Test` out -> `tests/ci/content-gate.test.sh` red: 47 passed, 2 failed (QA)
- mutation: `ci/gate.sh` passes a report with no `engineHash` (compares only a present one) -> `tests/ci/content-gate.test.sh` red: 48 passed, 1 failed (QA)
- mutation: `ci/content-gate.sh` passes a report with no `engineHash` (compares only a present one) -> `tests/ci/content-gate.test.sh` red: 48 passed, 1 failed (QA)
- Surviving, equivalent: `Later.CountError` without its `Run() = run` half stays green (2 of 2), because `Store.Consequence.CountError`'s statement matches only a row of that run (review Gap 2); the engine's run check is a second guard no test can tell from the store's.

**Runs after the mutations, on the unmutated tree:** `BoardClose` 5 of 5 and `BoardBound` 1 of 1 (one batch), `Boundary` and `Clock` 20 of 20, `BoardScene` per method 2 of 2 All PASSED. The content gate was not rerun and `content/` is unchanged; no source outside `src/OcuRush/Test/` changed.

### Code review stage (Story 4.0)

**Mutations (Rule 19), each loaded on a fresh uncapped `ocr-4-0-crm-dev` from a scratchpad copy (the repository files never edited), observed red, then the repository file reloaded; afterwards the container's `Later.cls`, `Board.cls` and `Consequence.cls` matched the host by md5 and `Boundary` was 17 of 17:**
- mutation: `Later.Apply` keeps the last entry's id after its loop (no `Set failed = ""`) -> `LaterScene:TestAConsequenceIsPartOfPhaseOne` red (2 assertions: the failed event write and the good phase 1 name a row) (CR)
- mutation: `Later.Work` keeps each worked row's id (no `Set failed = ""` after a row) -> `LaterScene:TestAConsequenceIsPartOfPhaseOne` red (the good work names a row) (CR)
- mutation: `Store.Consequence.CountError` without `AND Run = ?` in both statements -> `LaterBound:TestAnApplyErrorIsCountedForItsRowAndAStaleCountIsNot` red (1 passed, 1 failed) (CR)
- mutation: `Board.Close` keeps with no catch of its own (a refused keep returns its error) -> `BoardClose:TestACloseCountsABoardItCouldNotKeep` red (5 passed, 1 failed) (CR)
- mutation: `Board.Close` checks the bound after `Compute` (reads 4 and 5 try, the count stays 3) -> `BoardBound:TestARepeatingBoardFailureEndsWithNoBoardAndTheDayPlaysOn` red (the two build and call assertions only) (CR)
- mutation: `Board.Close`'s failure path returns the status again after logging -> `BoardScene:TestTheBoardIsMadeOnceAndANewGameClearsIt` red (CR)
- mutation: a scratch class `OcuRush.Engine.ScratchMutant` with `Property P As OcuRush.Install.Kit` -> `Boundary:TestOnlyTheInstallListsAreReadOutsideInstall` red; the same class calling `##class(OcuRush.Install.ListData).%New()` -> the same test red; the class deleted, 17 of 17 (CR)

**Gates (code review stage):**
- Content gate, 0.75 CPU, on the tree before the review patches: fresh `ocr-4-0-cr1` failed before play (the first new game read "analyses 2"; DW-163); fresh `ocr-4-0-cr2` passed: advanceToReady max 2.690 s, clickToApplied max 0.437 s, reset max 0.762 s (9, 18 and 3 samples; host load about 7.9). Its report differed from the committed one in timings only and was not kept.
- Content gate, uncapped, on the final tree (`ocr-4-0-crcg`): pass; advanceToReady max 2.314 s (target 2 s, limit 4 s), clickToApplied max 0.344 s (target 0.5 s, limit 1 s), reset max 0.308 s (target 1 s, limit 2 s). Its report is the one kept: `engineHash` `bde66707...` equals `bash ci/season-hash.sh src/OcuRush Test`, `hash` is unchanged, and it differs from the previous report in `engineHash` and timings only; `bash ci/gate.sh content` prints PASS content.
- Unit gate on a fresh uncapped `ocr-4-0-crf-unit`: batches 1 to 6, 8 (`BoardRoles PlayThroughBoardFault`) and 9: 99, 32, 49, 46, 32, 50, 4 and 15 tests; alone: `BoardClose` 6, `LaterNotCarried` 3, `LaterRoles` 1, `Scene` 12, `SceneFinal` 8, `SceneResponse` 5, `ChoiceConfirmed` 4, `ChoiceRepaired` 4, `PlayThrough` 5, `PlayThroughFault` 9, `PlayThroughRun` 2, `HumidityScene` 4, `HumidityCap` 2, `WeatherAhead` 10, `WeatherGuard` 6, `Weather` 6, `Advance` 35, `Routes` 21, `NextLot` 4, `ExpiryScene` 3, `Reset` 28, `World` 18, `Choice` 12, `ChoiceAgain` 5, `ChoiceStale` 2, `Slip` 5, `SupplierScene` 3, `SupplierSceneGames` 1, `BusiestDay` 1, `WarmUp` 4, `Installer` 11, `EngineLog` 10, `BoardBound` 1, `LaterBound` 2; per method `LaterScene` 4, `SupplierOnTimeGame` 4, `BoardScene` 2. All passed: 590 declared and run. Slowest calls: `PlayThroughFault` 123 s, `ChoiceRepaired` 120 s, batch 2 101 s, `SceneFinal` 99 s.
- Hermeticity on the same stack, forward and in reverse: `BoardBound`; `BoardClose`'s run-changed, reset-began, counting-error and refused-keep methods; `LaterBound`; the `ChoiceHosts` weather method; `BoardScene:TestTheBoardIsMadeOnceAndANewGameClearsIt`; plus `BoardBound` right after the counting-error method on the same run. All passed; `^OcuRush.Store.BoardFailureI` was empty after each counting-error run; at the end `Unclean()` was "" and the weather mode `recorded`.
- Shell suites with no `ocr-*` project up: `api-docs` 24, `build` 19, `content-gate` 49, `gate` 8, `repo` 46, `unit-test` 13, `workflow` 33, `stack-cap` 14 and `stack` 64 checks, all exit 0 (`stack` 157 s).
- `ci/install-test.sh` once (`ocr-4-0-cr-install`): ok, elapsed 77 s; the warm-up leaves the store at 0 rows, `BoardFailure` included.
- At the end `ci/stack.sh names` lists no `ocr-*` project, and docker shows no container, volume, network or image named `ocr-4-0-*`.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** A board that cannot be made answers `board: null` and is tried once per read, three times per run and day (`Store.BoardFailure`), with one engine-log row; `Board.Close` re-checks the run before `Keep`. A later effect that fails twice is marked `failed` (`Consequence.Errors`, `Later.CountError`, one `later-not-applied` row) and the next advance goes on. The loader refuses an overnight line over 512 (`Content.Effect.OVERNIGHTMAX`, read by `Composer`). `KpiDefinitions.Require` replaces the five lookups; `Boundary` checks the Install direction (R-3 (A)). `Store.Queue` holds `Unsent`/`Claim` once. The failed-scene texts take `{seconds}` (`Advance.Words`) and `Loader.HoldsDigit` backs the digit check. `PlayThrough` writes `engineHash` (`Loader.TreeHash`), and `ci/gate.sh` and `ci/content-gate.sh` fail on a stale or missing one. Task 1 measured the board's cost with no `busy` (R-5 not needed).

**Files changed.** `src/OcuRush/Engine/` `Board`, `Later`, `Advance`, `Composer`, `Suppliers`, `State`, `Turn`, `PlayThrough`; `Content/` `Effect`, `Loader`; `Install/KpiDefinitions`; `Store/` `Consequence`, `Decision`, `WeatherCall`, new `BoardFailure` and `Queue`; the tests `Advance`, `AdvanceRule`, `ApiCase`, `BoardClose`, `BoardRule`, `BoardScene`, `Boundary`, `Choice`, `ChoiceHosts`, `ContentLoader`, `GameCase`, `PlayThroughRun`, `SceneFinal`, `SceneResponse`, `State`, `LaterBound` (new), `BoardBound` (new), `BoardRunDouble` (new); `ci/gate.sh`, `ci/content-gate.sh`, `ci/season-hash.sh`, `ci/install-test.sh`, `tests/ci/content-gate.test.sh`; `docs/api.md`, `docs/handoff/platform-facts.md`; `content/fixture-3day/playthrough.json` (regenerated, `engineHash` added).

**Review.** 33 findings, no high: 10 patches applied (`Loader.Tree`/`List` share `Entries`; the `Close`, `Turn` and `HoldsDigit` docs; `BoardFailure` in `ci/install-test.sh`; an independent `engineHash` assertion; a day-3 failed-board assertion in `State`; the `LaterBound` wording; order-independent shell checks; five new `mutation:` lines), 1 deferred (`Close`'s `resetting` refusal and the `Add` error branch have no test), the rest rejected with their reasons in the Review Triage Log. Follow-up review recommended: false (no high patched, one medium patch count of 5 is test and doc work only; recorded patched counts: medium 5, low 5).

**Verification.** See the Implementation record and Gates above: unit gate 587 declared and run, hermeticity forward and reverse, all nine shell suites, content gate pass on the third run with the timing maxima recorded against the targets and limits.

**Residual risks.** `clickToApplied` is load-sensitive on this machine (HEAD also breached under load); a gate run under load can fail it. The older shell checks `h1`/`h2` and the 500 capture in `tests/ci/content-gate.test.sh` share folders and fail when run in reverse (unchanged by this story). Any later change to non-test source makes the committed report stale and needs the content gate again.
