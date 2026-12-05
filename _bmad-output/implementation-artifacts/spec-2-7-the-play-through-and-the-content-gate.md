---
title: 'Story 2.7: The play-through and the content gate'
type: 'feature'
created: '2026-12-04'
status: 'done'
baseline_revision: '3023ad367a0123de2954dd27b1acc087f6b8c984'
baseline_commit: '3023ad367a0123de2954dd27b1acc087f6b8c984'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-2-context.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** Nothing proves that a season's content plays: no `OcuRush.Engine.PlayThrough`, no `ci/content-gate.sh`, no `playthrough.json` and no gate on it, so a content change that was never played could be committed (AD-7). Six ledger items wait on this story: the CI play-through (DW-33), three measurements (DW-52 reset time, DW-53 registry row counts, DW-85 scene pool), a stray product issue that leaves a reset unclean (DW-81, reproduced while planning) and an unexplained first-advance `500` (DW-97, not reproduced). This is Story 2.7 (sprint key `2-7-the-play-through-and-the-content-gate`), the last story of Epic 2.

**Approach:** `OcuRush.Engine.PlayThrough` plays whole games through `OcuRush.Engine.Turn` (the routes' one engine entry) at machine speed, choosing the least-taken option of each scene until every option of every scene that occurred has been taken, and returns one report: coverage, unreachable scenes (explained with `Engine.Scenes.Choose`), faults, literal text fields, the AD-17 timings, the registry row counts and the fingerprint after every reset. A passing run writes `content/<season>/playthrough.json` with the season folder's SHA-256. `ci/content-gate.sh <stack> <season>` first checks the HTTP first game and first advance (capturing the server's error records on any non-200, DW-97), runs the play-through and copies the report out. `ci/gate.sh` gains a `content` suite that fails when a season's hash differs from its passing report. The amd64 workflow runs the content gate after its health check (DW-33). The reset also deletes the stray issue the product raises for a deleted event row (DW-81).

## Boundaries & Constraints

**Always:**
- **Refusal first (AD-7).** `PlayThrough.Run(seasonId, .report, contentDir = "")` refuses (an error, `report` `{season, result: "refused", faults:[<reason>]}`), plays nothing and writes nothing when `seasonId` is not `Season.Active.Id()` or when `Snapshot.Matches(Season.Active.Dataset())` is 0 (the refusal names `Snapshot.Problem`). `contentDir` defaults to `Config.Root()` + `content/`.
- **The real pipeline (AD-2, AD-3, AD-16).** Every game step goes through `Turn`: `NewGame`, `Advance`, `State` (which settles) and `Choose`. Nothing is written by the play-through itself except the report file; it takes no lock (the turn is `Turn`'s), opens no transaction, and calls the product only through `OcuRush.Product.*` methods (no SQL on `SC_*` or `Ens*`). It reads the clock only as `$ClassMethod(..#COUNTER, "Now")` (`COUNTER` = `OcuRush.Engine.Advance`, AD-19), and the season only through `Season.Active.Copy` (no day count, date or season fact in the class, AD-4).
- **A game** (public `Game(coverage, .record)`; `coverage` is `{<content scene id>: {<option id>: times taken}}`, updated in place; `record` is `{run, days:[{day, readySeconds, scenes:[{sceneId, contentId, kind, facts, issue:{triggerObjectId, impactedObjectId}, option, appliedSeconds, status, productStatus}]}], rows}`): `Turn.NewGame`, then for each day of the season (`Copy`'s `days`): `Turn.Advance`; read `Turn.State` every `POLLSECONDS` (0.05) until the phase leaves `dayStart` (at most `READYSECONDS` 15); for each scene, choose the option the pure `Pick` gives and read the state every 0.02 s until its decision is `applied` (or `failed`, at most 16 s). At the end of the game it waits (at most `QUIETSECONDS` 40) until no decision of the run is `awaiting` and `Analysis.WaitingProcessCount()` is 0, so the next reset does not wait on a completion (DW-52).
- **Coverage.** `Pick(optionIds, taken)` (pure, public) is the option taken least so far, ties in content order. `Run` plays games until every option of every scene that occurred has been taken, at most `MAXGAMES` (10) games, and stops at the first fault (fail fast). On the fixture this is three games (measured paths: `expiry-whole-lot` on day 1, `expiry-short-dated` on days 2 and 3).
- **Faults** (any fault: `result` `fail`, nothing written, `Run` returns an error naming the first fault; then a new game and the fingerprint check still run so the instance is left at day 0):
  - a `Turn` call that returns an error, with the status text (the text the route hides as `server-error`; DW-97's diagnosis);
  - a scene that does not leave `raising`/`raised`, or ends `failed` (did not reach `workflow`), with its message and, when `Composer.Compose` of its `Store.Scene` row errors, that error text (unfilled slots name the scene);
  - a decision not `applied` within 16 s, or `failed` (effect errors), and any decision whose `productStatus` ends `actionError`;
  - an option never taken after the last game, and every scene listed as unreachable;
  - a timing past its limit (twice the AD-17 target);
  - a fingerprint after any new game other than `Snapshot.Starting()` (`Snapshot.Differences` names the keys), or an option left (`Issues.OptionCount() > 0`).
- **Unreachable** (pure, public `Unreachable(sceneObjects, events)`, AD-16): each content scene no played event became, with a reason from `Scenes.Choose` alone: `no event of kind <kind> occurred`; `shadowed: every played event it matches became <ids>` (the scene alone matches some event); or `its conditions held for no played event`.
- **Timings (AD-17).** `advanceToReady` (`Turn.Advance` start to the phase leaving `dayStart`; target 2 s), `clickToApplied` (`Turn.Choose` start to the `applied` read; 0.5 s) and `reset` (each `Turn.NewGame` that follows a played game; 1 s). Each is `{target, limit, max, samples}` with `limit` twice the target; a `max` past the limit is a fault. Activation and install are not run by the play-through: the report says `"elsewhere": {"activation": "ci/install-test.sh", "install": "ci/install-test.sh"}`, which gates both today.
- **The report** (a dynamic object, also printed by the content gate): `{season, hash, result, games, scenes:[{id, kind, played, options:[{id, taken}]}], unreachable:[{id, reason}], literal:[{file, path}], faults:[text], timings, rows:{<registry table>: max rows at a game's end}, fingerprint}` (`fingerprint` `starting` or the differences). `literal` lists each season, scene or option object marked `"literal": true` (the loader's file and JSON path form). `rows` comes from `Snapshot.Fingerprint`'s tables before each reset (DW-53).
- **The hash (AD-7).** `Content.Loader.Hash(contentDir, seasonId, .hash)`: SHA-256 (lowercase hex) of the text made of one line `<sha256 of the file's bytes>  <relative path>` + LF per file, for every regular file under the season folder except the top-level `playthrough.json` and any path with a segment starting `.`, paths relative to the season folder with `/`, sorted by byte order. `ci/season-hash.sh <season-folder>` computes the same on the host (`sha256sum`, else `shasum -a 256`). `Loader.WriteReport(contentDir, seasonId, report)` writes the report as UTF-8 JSON. The loader stays the one class that touches content files (AD-6).
- **`ci/content-gate.sh <stack> <season>`:** `<stack>` is a running `ocr-*` compose project of this repository (never started or removed by the script) or `.` (the compose project of the current folder, the amd64 workflow's). It refuses any other name with exit 2. In order: the host hash of `content/<season>`; `POST /ocurush/api/game` and `POST /ocurush/api/day/advance` over HTTP must answer `200` (on anything else it prints `^ERRORS` of the day, the last 40 rows of the production event log and the call log, from an `iris session`, and fails: DW-97); `PlayThrough.Run` in an `iris session` in `SC`; the report's hash must equal the host hash ("the stack was built from other content; rebuild it"); on `pass` it copies `/opt/ocurush/content/<season>/playthrough.json` to the repository. It prints one line per step and each fault, is bounded by `run_bounded` (`OCR_CONTENT_GATE_TIMEOUT`, default 300 s) and exits 0 only on pass.
- **`ci/gate.sh content`** (appended to `SUITES`): for every `content/*/` folder that holds a `season.json`: `playthrough.json` exists, `.result` is `pass`, and `.hash` equals `ci/season-hash.sh` of the folder; each miss is a line naming the season, and the suite fails. No stack.
- **DW-81 (AD-5).** A game issue is one whose `impactedObjectId` starts `OCR-`, or one with no `impactedObjectId` whose `triggerObjectId` is the name of a KPI in `Install.KpiDefinitions`. `Reset.ClearIssues` deletes both (over REST, as today) and `Issues.DeleteGameAnalyses` treats their analyses as game analyses. An issue of another trigger, or with another impacted object, is left as today.
- **DW-33 (AD-12).** The amd64 workflow gains, right after `bash ci/health-check.sh`, a step that runs `bash ci/content-gate.sh . fixture-3day`; the failure diagnostics stay last. Triggers, permissions and the job are unchanged.
- Destructive work runs only on throwaway `ocr-2-7-*` stacks bound to 127.0.0.1 (at most two at once). The dev slot `c50-rush-a` (MCP profile `ocurush-slot-a`, namespace named on every call) is for read-only probing.

**Never:**
- No new route, error code, state key, store class or column, `ChoiceRequest` property, grant, role, AD-1 letter or registry entry. No change to `docs/api.md` or `tests/contract/state-shape.json`.
- No product call from `PlayThrough` outside `OcuRush.Product.*`; no HTTP from engine code; no `Ens*`, `SC.*` or `Security.*` call outside the gateway, in tests too.
- No change to `Install.ProductionItems`' pool formula (AD-15's `maxScenesPerDay + 1`, at least 3) or to an AD-17 target.
- No weather code: the fixture has no weather kind and the engine no weather call (Epic 3, Story 3.3 adds the recorded-mode switch).
- No change to the workflow's triggers, permissions or job keys; no change to `irislib/`, `irissys/`, `_bmad/`, `.claude/`, `CLAUDE.md`, the spine or `epics.md`.

## I/O & Edge-Case Matrix

Measured while planning on the throwaway `ocr-2-7-repro` (Design Notes).

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Passing run | Fresh fixture stack, `ci/content-gate.sh ocr-2-7-<p> fixture-3day` | HTTP game and advance `200`; 3 games; `expiry-whole-lot` options 1/1/1, `expiry-short-dated` 3 times with both options; `unreachable` `[]`, `literal` `[]`, `faults` `[]`; `advanceToReady.max` under 4 s, `clickToApplied.max` under 1 s, `reset.max` under 2 s; `rows` `ProductInventory` 154, `RushEvent` 3, `RushLedger` at most 6, `HumidityReading` 0; `fingerprint` `starting`; report written with the host hash | — |
| Wrong season | `Run("rush-week", …)` | refused, nothing played or written | error names the active season |
| Snapshot mismatch | `^OcuRush.Snapshot("dataset")` changed | refused with `Snapshot.Problem`'s text | error |
| Coverage not reached | `Test.PlayThroughDouble` (`MAXGAMES` 1) | one game; `result` `fail`; faults name `whole-lot-donate` and `whole-lot-keep`; no file; game at day 0, fingerprint `starting` | error |
| Stale stack | Host content differs from the stack's image | content gate fails: "the stack was built from other content; rebuild it"; nothing copied | exit 1 |
| First advance not 200 | HTTP answers 500 | `^ERRORS`, event log and call log printed; fails before the play-through | exit 1 |
| Gate, content changed | A scene file edited after the report | `ci/gate.sh content` prints `content: fixture-3day: hash <new> differs from its report's <old>` and fails | exit 1 |
| Gate, no report or failed report | `playthrough.json` missing, or `result` `fail` | a line naming the season; suite fails | exit 1 |
| Stray issue (DW-81) | Day 1 ready; event row deleted over REST; `RaiseKpiIssues("OcuRushExpiry")` | the product closes the game issue (`noLongerValid`) and raises an open issue with no `impactedObjectId`; after `NewGame` no issue is left and `Unclean()` is "" | — |
| Other issue kept | Issue `OcuRushOther` on a kit lot (today's `Test.Issues` case) | still there after a reset, with its analysis | — |

</intent-contract>

## Code Map

- **New** `src/OcuRush/Engine/PlayThrough.cls` (Engine layer, as the spine's Structural Seed lists it): `Run`, `Game`, pure public `Pick`, `Unreachable`, `Timing(samples, target)`; parameters `COUNTER`, `POLLSECONDS`, `READYSECONDS`, `APPLIEDSECONDS` (16), `QUIETSECONDS`, `MAXGAMES`, `ADVANCETARGET` 2, `CLICKTARGET` 0.5, `RESETTARGET` 1. Reads: `Turn` replies (`reply.state.scenes[].{id, status, message, options, decision}`, `reply.refusal`, `reply.message`; `Turn.cls` l.7-15 describes the reply); the scene's content id from `OcuRush_Store.Scene` (`SceneId`, `ContentId`, `Kind`, `Day`) by SQL; event facts from `Dataset.GetRecord("rushevents", sceneId, …)` `payload` (the JSON facts phase 1 wrote, `Advance` `Commit`); the issue's `triggerObjectId`/`impactedObjectId` from `Dataset.ListRecords("issues", …, {impactedObjectId: sceneId})`; `awaiting` decisions of the run by SQL on `OcuRush_Store.Decision`; `Analysis.WaitingProcessCount()` (g); `Snapshot.Fingerprint`, `Snapshot.Starting`, `Issues.OptionCount` (g); `Composer.Compose(scene As OcuRush.Store.Scene, .view)` (`Composer.cls` l.37) only for a failed scene; `Season.Active.Copy(.season)` (`sceneObjects`, `literal` on season, scene and option); `Scenes.Choose(kind, facts, day, scenes)` (`Scenes.cls` l.12; `scenes` a list of `Content.Scene`, so a one-scene list tests a scene alone).
- **Changed** `src/OcuRush/Content/Loader.cls`: new public `Hash` and `WriteReport` beside `Load` (l.92); reuse `REPORTFILE` (l.41), `List` (l.687), `FullName` (l.188); the class doc (l.1-7: "Every method but Load is private") names the three public methods. Sort the paths in byte order: a local array subscripted by the bare path sorts a numeric-looking name first, so subscript with a prefix character or compare explicitly. Read files with `%Stream.FileBinary`; hash with `$SYSTEM.Encryption.SHAHash(256, …)` and write lowercase hex.
- **Changed** `src/OcuRush/Engine/Snapshot.cls`: new public `Differences(now, starting)`, moved from `Test.GameCase.FingerprintDifferences` (GameCase l.175-199), which `Unclean` (l.169) then calls; the GameCase method is removed (extend, don't copy).
- **Changed** `src/OcuRush/Product/Issues.cls`: new pure public `IsGameIssue(impactedObjectId, triggerObjectId, kpis As %List) As %Boolean` beside `GAMEPREFIX` (l.11); `DeleteGameAnalyses(.count, kpis As %List = "")` (l.147-199) selects `ID, impactedObjectId, triggerObjectId FROM SC_Data.Issue` and marks a game issue with `IsGameIssue`; its doc follows. No new letter (still (g)); the engine role already holds `SELECT` on `SC_Data.Issue`.
- **Changed** `src/OcuRush/Engine/Reset.cls`: `ClearIssues` (l.229-246) builds the KPI names from `Install.KpiDefinitions.List().kpis[].definition.name` (as `Advance.AnalysisService`, `Advance.cls` l.343, reads `ForKind`), passes them to `DeleteGameAnalyses`, and deletes each issue for which `IsGameIssue` holds; the class doc (l.21) follows.
- **Changed** `src/OcuRush/Test/ProductMemberMap.cls`: `Issues|M|` (l.37) adds `IsGameIssue`; the method count (l.85) becomes 71; the class doc names Story 2.7.
- **Changed** `src/OcuRush/Test/GameCase.cls`: `Unclean` calls `Snapshot.Differences`; `FingerprintDifferences` removed.
- **New** `ci/content-gate.sh`, `ci/season-hash.sh`. Reuse `ci/bounded.sh` (`run_bounded`), the compose call form of `ci/unit-test.sh` (`docker compose -f "$REPO/docker-compose.yml" -p <name> exec -T iris iris session IRIS -U SC`), the project-name pattern of `ci/stack.sh` (`NAME_RE`), and `ci/health-check.sh`'s `docker compose port iris 52773` for the web port (with `-p <name>`, or none for `.`).
- **Changed** `ci/gate.sh`: `SUITES="shell unit install content"`, `suite_content`, the header's suite list.
- **Changed** `.github/workflows/amd64-install.yml`: the new step after the health check; the header comment says the workflow also runs the content gate.
- **New** `content/fixture-3day/playthrough.json`: written by the implement stage's passing `ci/content-gate.sh` run and committed with the story. (The loader already accepts it: `CheckFolder` l.665.)
- **Tests:**
  - **New** `src/OcuRush/Test/PlayThrough.cls` (extends `Test.GameCase`; in-process, through `Turn` and the engine): three tests (Tasks). **New** `src/OcuRush/Test/PlayThroughDouble.cls` (extends `PlayThrough`, `MAXGAMES` 1).
  - **New** `src/OcuRush/Test/PlayThroughRun.cls` (extends `Test.GameCase`): one test, a full `Run` on a scratch copy of the content folder (`ScratchCase.NewDir`, `WriteFiles`, `Bytes`).
  - **New** `src/OcuRush/Test/PlayThroughRule.cls` (extends `%UnitTest.TestCase`, no instance state): `Pick`, `Unreachable`, `Timing`.
  - **Changed** `src/OcuRush/Test/ContentLoader.cls`: one test of `Hash`. **Changed** `src/OcuRush/Test/Issues.cls`: one test of the stray issue; `TestResetLeavesAnIssueThatIsNotTheGames` (l.245) and `TestTheIssuePrefixIsTheSnapshotPrefix` (l.263) unchanged and still passing.
  - **New** `tests/ci/content-gate.test.sh` (no container: scratch trees, a `docker` shim and a stub HTTP server as in `tests/ci/workflow.test.sh` l.153-185 and l.201-230). **Changed** `tests/ci/workflow.test.sh`: `steps_match` (l.110-121) expects six steps, the content gate as `$s[4]` with no `if`, the failure diagnostics as `$s[5]`; its header (l.9-10) follows. `tests/ci/gate.test.sh` needs no change (it replaces the `SUITES` line); confirm it passes.
- **Unchanged:** `Engine/Turn.cls`, `Engine/Advance.cls`, `Engine/Choice.cls`, `Engine/State.cls`, `Api/Game.cls`, `Production/*`, `Install/*` (including `ProductionItems`), `Store/*`, `Engine/ResetRegistry.cls`, `docs/api.md`, `tests/contract/state-shape.json`, `Dockerfile`, `docker-compose.yml`, `.dockerignore`.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Product/Issues.cls` -- add `IsGameIssue`; widen `DeleteGameAnalyses` with `kpis` -- DW-81, AD-5, AD-1 (g) as written.
- `src/OcuRush/Engine/Reset.cls` -- `ClearIssues` deletes stray game-KPI issues -- DW-81.
- `src/OcuRush/Engine/Snapshot.cls`, `src/OcuRush/Test/GameCase.cls` -- move `FingerprintDifferences` to `Snapshot.Differences` -- one fingerprint explanation for the tests and the play-through.
- `src/OcuRush/Content/Loader.cls` -- `Hash`, `WriteReport`, class doc -- AD-6, AD-7.
- `src/OcuRush/Engine/PlayThrough.cls` -- the play-through as bounded above -- AD-7, AD-16, AD-17.
- `ci/season-hash.sh` -- the host hash; prints the hex and exits 0, or a `season-hash:` line on stderr and exit 1 for a missing folder -- AD-7.
- `ci/content-gate.sh` -- the content gate as bounded above -- AD-7, AD-12, DW-97.
- `ci/gate.sh` -- the `content` suite -- AD-7.
- `.github/workflows/amd64-install.yml`, `tests/ci/workflow.test.sh` -- the play-through step and the expected step list -- DW-33, AD-12.
- `src/OcuRush/Test/ProductMemberMap.cls` -- `IsGameIssue`, 71 methods.
- Shared surfaces (Verification): update each listed test; then search `src/OcuRush/Test`, `ci/` and `tests/` for any other use of `FingerprintDifferences`, `DeleteGameAnalyses(`, the workflow's step count and `SUITES=`, and update it.
- `src/OcuRush/Test/PlayThroughRule.cls`, three tests:
  - `TestTheLeastTakenOptionIsPickedInContentOrder` (all untaken gives the first; counts 1/0/0 give the second; 1/1/1 the first; an option absent from `taken` counts 0);
  - `TestAnUnplayedSceneIsExplainedByTheTriggerEvaluator` (fixture-shaped scenes built in the test: no event of the kind; a catch-all declared before a conditional scene → `shadowed` naming the ids; a `units-at-least` 5000 scene with events of 1804 and 762 units → `its conditions held for no played event`; a played scene is not listed);
  - `TestATimingPastTwiceItsTargetIsOverItsLimit` (target 0.5: max 1.0 is within, 1.01 is over; no samples gives `max` "" and is not over).
- `src/OcuRush/Test/PlayThrough.cls`, three tests:
  - `TestTwoFullGamesInARowRaiseTheSameIssues`: `Game` with a fresh coverage; then `Turn.NewGame` and `Unclean()` "" (the reset that ends the first game leaves the starting fingerprint); then `Game` again with another fresh coverage (so the same picks: markdown, write-off, keep, which change data on days 1 and 2); per day, the records' `kind`, `contentId`, `facts`, issue `triggerObjectId` and `impactedObjectId` (with `OCR-<run>-` replaced by `OCR-<n>-`) are equal, and each game raised three issues.
  - `TestThePlayThroughRefusesAnotherSeasonOrAMismatchedSnapshot`: `Run("rush-week", …)` and, with `^OcuRush.Snapshot("dataset")` changed by the test (GameCase puts it back), `Run("fixture-3day", …)`: each an error, no `Turn` call made (the store's game row unchanged at day 0, the call log has no row since the mark), and no file in a scratch content dir.
  - `TestAPlayThroughThatCannotCoverEveryOptionFailsAndWritesNothing`: `PlayThroughDouble.Run` on a scratch copy: error; `result` `fail`; the faults name `whole-lot-donate` and `whole-lot-keep`; no `playthrough.json` in the copy; `Unclean()` "".
- `src/OcuRush/Test/PlayThroughRun.cls`, `TestAPassingPlayThroughCoversEveryOptionAndWritesItsReport` (matrix "Passing run", in-process): `Run` on a scratch copy returns OK; every option taken; `unreachable`, `faults` and `literal` `[]`; the timings within limits with `samples` 9/9/3 (9 advances, 9 choices, 3 resets after games); `fingerprint` `starting`; the copy's `playthrough.json` parses, equals the report, and its `hash` equals `Loader.Hash` of the copy.
- `src/OcuRush/Test/ContentLoader.cls`, `TestTheSeasonHashCoversEveryFileButTheReport`: a scratch season of known bytes gives the hash `ci/season-hash.sh` gives for the same bytes (the expected hex written into the test, computed on the host with the script during implementation); adding `playthrough.json` or a `.DS_Store` leaves it; changing a scene file's byte or adding a scene file changes it.
- `src/OcuRush/Test/Issues.cls`, `TestAStrayIssueOfAGameKpiIsDeletedByTheReset` (matrix "Stray issue"): `Turn.NewGame`, `Turn.Advance`, `Turn.State` until ready; `Dataset.DeleteRecord("rushevents", sceneId, {run})`; `Issues.RaiseKpiIssues("OcuRushExpiry", .result)`; assert an open issue with no `impactedObjectId` and trigger `OcuRushExpiry`; `Reset.NewGame`; assert no issue of `OcuRushExpiry` is left and `Unclean()` is ""; plus the pure rows of `IsGameIssue` (`OCR-` prefix → 1; "" with a listed KPI → 1; "" with `OcuRushOther` → 0; a kit lot uid with a listed KPI → 0).
- `tests/ci/content-gate.test.sh`: `season-hash.sh` (stable across file order and runs; ignores `playthrough.json` and dot entries; changes on an edited byte; fails on a missing folder); `gate.sh content` on scratch trees (pass; hash differs; missing report; `result` `fail`; a folder with no `season.json` skipped), each failure line naming the season; `content-gate.sh` refuses no arguments, a name not `ocr-*` (for example `c50-rush-a`) and a missing season folder with exit 2 and runs nothing (the `docker` shim logs no call); with the shim and a stub server answering `500` to `POST /ocurush/api/game`, it exits 1 after asking the shim for the three captures and never runs the play-through.

**Acceptance Criteria:**
- AC 1 (AD-7, AD-16, AD-17, Integration per Rule 1): Given a fresh `ocr-2-7-*` stack of the story's tree with `fixture-3day` active, when `bash ci/content-gate.sh <stack> fixture-3day` runs, then the first `POST /game` and `POST /day/advance` answer `200`, the play-through plays three games through `Turn`, takes every option of `expiry-whole-lot` and `expiry-short-dated`, reports no unreachable scene, no fault and no literal field, records the three timings within twice their targets and the registry row counts, finds the starting fingerprint after every reset, and the script copies `content/fixture-3day/playthrough.json` with `result` `pass` and the hash `ci/season-hash.sh content/fixture-3day` prints (the run's output; `PlayThroughRun:TestAPassingPlayThrough…`).
- AC 2 (AD-7): Given the active season is not the one named, or the snapshot does not match its dataset, when the play-through runs, then it refuses, plays nothing and writes nothing (`PlayThrough:TestThePlayThroughRefuses…`).
- AC 3 (AD-7): Given a run that cannot take every option, when it ends, then it fails, names each option never taken, writes no report and leaves the game at day 0 with the starting fingerprint (`PlayThrough:TestAPlayThroughThatCannotCover…`; `PlayThroughRule`'s three tests for the picks, the unreachable reasons and the timing limits).
- AC 4 (AD-7, AD-12): Given the committed report, when `bash ci/gate.sh content` runs, then it passes; given a season file changed after the report, a missing report or a `fail` result, then it fails with a line naming the season (`tests/ci/content-gate.test.sh`; the real tree: `bash ci/gate.sh content`). The two hash implementations agree (`ContentLoader:TestTheSeasonHash…`; the content gate's own comparison on every run).
- AC 5 (AD-5): Given two full games in a row with the same choices, when they are played, then they raise the same issues, and the second starts from the starting fingerprint (`PlayThrough:TestTwoFullGamesInARow…`).
- AC 6 (DW-81, AD-5): Given a stray issue that the product raised by one of OcuRush's KPIs with no impacted object, when a new game starts, then the issue and any analysis of it are deleted and the start is clean; an issue of another KPI is still left (`Issues:TestAStrayIssue…`, `Issues:TestResetLeavesAnIssueThatIsNotTheGames`).
- AC 7 (DW-33, AD-12): Given the amd64 workflow, when it is read, then it runs `bash ci/content-gate.sh . fixture-3day` right after the health check, with the failure diagnostics last and triggers and permissions unchanged (`tests/ci/workflow.test.sh`).
- AC 8 (DW-97): Given a first `POST /game` or `POST /day/advance` that does not answer `200`, when the content gate runs, then it prints the server's error records, the production event log and the call log and fails before the play-through (`tests/ci/content-gate.test.sh`).
- AC 9 (static): Given the tree, when `Test.Boundary`, `Test.Clock`, `Test.Reset`, `Test.ProductMemberMap`, `Test.ResetRegistry` and `Test.ContentLoader` run, then they pass: the play-through calls the product only through the gateway, reads the clock only through `Advance.Now`, takes no lock, and the gateway map lists 71 methods and 21 parameters.

### Review Findings

Code review 2026-12-05 (follow-up review; full mode; layers Blind Hunter, Edge Case Hunter, Verification Gap, Acceptance Auditor, all at the session's model). Fields: severity, fix-risk, footprint, spec-status.

- [x] [Review][Patch] The play-through's own start check was never shown failing: `fingerprint` `starting` could not fail with the check removed (verification-gap) -- med, low, in-story, clear. New `PlayThrough:TestARunWhoseNewGameMissesTheStartingFingerprintFails` (starting fingerprint's issue count changed, snapshot put back). The `OptionCount` guard stays unpinned (not an AC clause). [src/OcuRush/Test/PlayThrough.cls:142]
- [x] [Review][Patch] Fail-fast was unpinned: every fault double had `MAXGAMES` 1, so `games = 1` could not fail (verification-gap+blind-hunter) -- med, low, in-story, clear. `PlayThroughGameDouble` now extends `Engine.PlayThrough` (engine limit, 10). [src/OcuRush/Test/PlayThroughGameDouble.cls:11]
- [x] [Review][Patch] AC 6 "and any analysis of it": the KPI-list path of `DeleteGameAnalyses` was never exercised (verification-gap+acceptance-auditor) -- med, low, in-story, clear. The own-KPI stray issue now has an analysis; expected `3|2` before, `1|1` after. [src/OcuRush/Test/Issues.cls:344]
- [x] [Review][Patch] AC 9 "takes no lock": no `Test.Boundary` scan covered `PlayThrough` (verification-gap) -- med, low, in-story, clear. New `Boundary:TestThePlayThroughTakesNoLockAndOpensNoTransaction`; the case-insensitive `TRANSACTIONS` detector matched the local `tStart`, so `PlayThrough`'s `tStart` is renamed `tBegun` (no behavior change). [src/OcuRush/Test/Boundary.cls:712]
- [x] [Review][Patch] AC 5's facts comparison passed with empty facts in both games (verification-gap) -- low, low, in-story, clear. Asserts the first scene's `facts.units` > 0. [src/OcuRush/Test/PlayThrough.cls:49]
- [x] [Review][Patch] `Run`'s report `literal` could only be seen empty (verification-gap) -- med, low, in-story, clear. `PlayThroughFaultDouble` lists one literal field; the test asserts the report carries it. [src/OcuRush/Test/PlayThrough.cls:133]
- [x] [Review][Patch] AC 8 "prints": the shell test checked the captures ran, not that they were printed (verification-gap) -- med, low, in-story, clear. Asserts the three headers and three `  | ` capture lines. [tests/ci/content-gate.test.sh:275]
- [x] [Review][Patch] `passes_and_copies` relied on the report an earlier setup left (verification-gap, Rule 19 hermeticity) -- med, low, in-story, clear. It sets its own report. [tests/ci/content-gate.test.sh:293]
- [x] [Review][Patch] `.` skipped the stack-name guard: from the repository root it plays on the README-installed stack (blind-hunter; Rule 13 runtime targets) -- med, low, in-story, clear (spec: `.` is the amd64 workflow's). `.` is accepted only with `GITHUB_ACTIONS=true`; new refusal check. [ci/content-gate.sh:57]
- [x] [Review][Patch] A stale stack whose play also failed never said "rebuild it" (acceptance-auditor) -- low, low, in-story, clear. The hash is compared before the result when the report has one; new check. [ci/content-gate.sh:171]
- [x] [Review][Patch] `post()` kept the previous call's body and stderr when an answer had none, so a `000` advance printed the game's body (edge-case-hunter) -- low, low, in-story, clear. Both files are emptied first. [ci/content-gate.sh:109]
- [x] [Review][Patch] `suite_content` blamed a stale report when the folder could not be hashed (blind-hunter) -- low, low, in-story, clear. Own message. [ci/gate.sh:64]
- [x] [Review][Patch] Doc comments that disagreed with the code: `Finish`, the class's season reads, `Test.PlayThrough`'s header, `PlayThroughDouble`'s picks, `PlayThroughFault`'s fault list (blind-hunter) -- low, low, in-story, clear. [src/OcuRush/Engine/PlayThrough.cls:136]
- [x] [Review][Defer] `ci/content-gate.sh`'s capture reads `Ens_Util.Log` by SQL outside `OcuRush.Product.*` (acceptance-auditor) [ci/content-gate.sh] -- deferred: med, high (a fix needs a new AD-1 letter, a veto item, or dropping AC 8's event-log capture), in-story, spec-bound. Not a Rule 6 HIGH: AD-1's Rule and both of its tests bind OcuRush classes; this is a read-only operator diagnostic in a CI script, run only after a non-200 answer. Measured: the capture output holds no service password. `escalated` DW-99 (owner=burndown, for the decision sheet).

Rejected (each closed at emission):
- `by-design` A product `actionError` on an early day is repaired by the next advance and ends `repaired`, so `Confirmations` does not fault it (blind-hunter+edge-case-hunter) -- the spec faults a decision that *ends* `actionError`; AD-3's repair is the designed recovery. Reopen via a spec amendment if 5.2's hard gate should fail `repaired`.
- `by-design` `Run` stops once every option of every scene seen is taken, so a scene that only another choice history makes occur is reported unreachable (blind-hunter+edge-case-hunter+acceptance-auditor) -- the spec's coverage rule; it fails safe (blocks, never passes unplayed content); 5.2 builds full coverage on this report.
- `by-design` `Game` runs the quiet wait (40 s) after an early fault, and a waiting scene process keeps it from quieting (QA note) -- the spec ends every game with the wait so the closing reset does not wait on a completion; at most 40 s inside the 300 s bound; the doubles wait 1 s.
- `by-design` The final new game after an early fault can pass its 2 s limit, a second fault (QA note) -- decision 13: a timing past its limit is always a fault; the first fault stays first and is the one the error names.
- `by-design` CI does not run `ci/gate.sh content` (blind-hunter) -- AC 7 fixes the workflow's steps; AD-12: the workflow does not gate stories.
- `by-design` The hash covers every file on disk, untracked or `.dockerignore`d ones included (blind-hunter+edge-case-hunter) -- the spec's hash definition; a mismatch fails the gate.
- `by-design` No fault when `rows` nears `ListRecords`' 1,000-row page (blind-hunter) -- DW-53 was settled by measurement (154 at most); `rows` is recorded on every run.
- `by-design` `ci/gate.sh` does not replay on a throwaway stack (acceptance-auditor, AD-12) -- decisions 4 and 9; the unit suite's `PlayThroughRun` replays in-process on the stack `ci/unit-test.sh` starts and removes.
- `by-design` `GameCase.ContentCopy` reads content files outside the loader (acceptance-auditor, AD-6) -- decision 14: a byte copy into a scratch fixture, no second interpreter of content.
- `wontfix-theoretical` The play-through's SQL reads do not check `%SQLCODE` (blind-hunter+edge-case-hunter) -- static queries on OcuRush's own tables; real if a store column is renamed, which `PlayThroughFault`'s quiet and action-error tests would catch.
- `wontfix-theoretical` A runtime error in `Run`'s tail (`Unreachable`, `SceneReport`, `Literal`, `Timing`) leaves a `refused` report with no fault (edge-case-hunter) -- real if `Scenes.Choose` errors on facts the day step accepted.
- `wontfix-theoretical` `IsGameIssue` does not check `triggerType` (acceptance-auditor) -- real if a non-KPI issue's `triggerObjectId` is an OcuRush KPI name.
- `wontfix-theoretical` An unreadable host file hashes as empty; `Loader.List` ignores an unreadable subfolder; symlinks hash differently on the host and in IRIS (edge-case-hunter) -- real with permission-denied or symlinked content files, which the loader's file rules and a clean clone never hold; each fails the gate.
- `wontfix-accepted` The timeout leaves `Run` playing in IRIS (edge-case-hunter) -- DW-100.
- `wontfix-accepted` `ci/gate.sh content` checks the working-tree report (acceptance-auditor) -- DW-101.
- `wontfix-accepted` The capture prints at most 20 `^ERRORS` entries (acceptance-auditor) -- DW-102.
- `wontfix-accepted` The report hashes the folder on disk but plays the activated copy (edge-case-hunter) -- DW-103.
- `false` `PlayThroughRule`'s literal test reads the active season (verification-gap) -- every unit stack's install activates `fixture-3day`; no other test's leftovers or run order are involved.
- `false` `CheckFault` asserts a clean start right after a new game while the day's work may still run (verification-gap) -- the reset is the readiness boundary by design (AD-5: a reset 100 ms after a choice returns the fingerprint).
- `false` No `mutation:` line for `PlayThroughRule`'s pick test or AC 9's other tests (verification-gap) -- Rule 19 asks one per AC; AC 3 and AC 9 have theirs. The new pinning tests' lines are under Verification.
- `reject` The spec's own text is stale (`deferred: []` against "Deferred: 1"; 362 tests) (acceptance-auditor) -- the fix edits the spec under review; the declared count is now 373.

## Spec Change Log

## Review Triage Log

### 2026-12-05 - Review pass
- verdicts: 34 findings - high 0, medium 6, low 21, false 7, maybe-false 0 (the stray-issue test finding arrived from three layers: three rows, one entry)
- findings:
  - Blind Hunter
    - `[low]` `reject` `art-ids.json` (content root) is not in the season hash - the hash scope is the season folder by the contract (AD-7); a removed art id makes the loader refuse the season at activation, and an added one changes nothing played.
    - `[false]` `reject` the hash is of files, the play-through plays the activated copy - the gate's stack is built from the hashed files and its report hash is compared with the host's on every run; files changing inside the container after activation is not a reachable state.
    - `[low]` `reject` `suite_content` demands a report for every season while `Run` plays only the active one - the contract defines it so; a second season is Epic 6's gating (6.2, 6.3).
    - `[low]` `reject` `suite_content` trusts a hand-editable report - the contract's three checks (exists, `pass`, hash) are the specified gate; a forged report needs a deliberate edit and the content gate still replays in CI.
    - `[low]` `reject` timing limits are hard faults on the amd64 runner - AD-17 and the spec fail the gate past twice the target; measured maxima are 0.49 s against 1 s and 1.26 s against 4 s.
    - `[low]` `reject` a timeout leaves temp files and may leave a game running - three small files in the host temp dir; the next game starts with a new game, and stacks are throwaway.
    - `[low]` `reject` no tests for the script's error paths - AC 8 and the refusals are pinned; each further path adds a stub and pins no AC.
    - `[low]` `reject` hash parity is tested on ASCII names only - content ids are kebab-case ASCII by the loader's rules; the `-` and symlink cases need a file the loader would refuse.
    - `[low]` `patch` `WriteReport` has no direct test (and `Differences`, `KpiNames`, `Finish` none) - `WriteReport` got `ContentLoader:TestTheReportIsWrittenAndReplaced` (see the verification gap row); `Differences` is exercised by every `Unclean` and the AC 5 mutation, `KpiNames` by the AC 6 tests, `Finish` by every failing run.
    - `[medium]` `patch` the stray-issue test returns silently when day 1 raises no event - fixed: an assertion that an event was raised comes first (same finding as the edge-case and verification-gap rows).
    - `[low]` `reject` `IsGameIssue` deletes any open issue of an OcuRush KPI with no impacted object - the spec's decision 7 names exactly this rule and the measured cause; the issue of an OcuRush KPI is the game's by definition.
  - Edge Case Hunter
    - `[low]` `reject` `art-ids.json` outside the hash - as above.
    - `[false]` `reject` coverage options come from the state, not the content - the state's options are the scene view's options, which the composer writes from every content option (no option has a condition); a missing option would also show as taken 0 in the report.
    - `[low]` `reject` `ListRecords` filter and the first row - the row only records the issue's trigger and impacted object, which the AC 5 comparison checks per scene.
    - `[false]` `reject` a missing decision row is skipped by `Confirmations` - each scene reached it only after its decision read `applied`, which reads the same row.
    - `[low]` `reject` the 300 s bound leaves the play-through running - as in the Blind Hunter row on timeouts.
    - `[low]` `reject` one slow sample fails the run - AD-17's rule and the spec; the margin measured is 2x or more.
    - `[low]` `reject` `suite_content` accepts a report on result and hash alone - as above.
    - `[low]` `reject` host script names with a dash, a backslash or a newline, symlinks - as above.
    - `[false]` `reject` stack `.` run from another folder - the spec defines `.` as the compose project of the current folder (the workflow runs from the root).
    - `[medium]` `patch` stray-issue test early `Return` - as above.
  - Verification Gap
    - `[medium]` `patch` `Run`'s unreachable and over-limit timing faults have no test through `Run` - added `Test.PlayThroughFaultDouble` (advance target 0.001, `Unreachable` returns a scene) and `PlayThrough:TestAnUnreachableSceneAndAnOverLimitTimingAreFaults`; mutations recorded (both go red).
    - `[medium]` `defer` the fault paths inside `Game` (a `Turn` error, a `failed` scene or decision, `actionError`, the quiet timeout) have no negative test - they need a failing product or a double of `PlayScene`/`Confirmations`; see `deferred:`.
    - `[medium]` `patch` `Literal` never returned a non-empty list in a test - made public and pure; added `PlayThroughRule:TestEveryLiteralTextFieldIsListedWithItsFileAndPath`; mutation recorded.
    - `[low]` `patch` `WriteReport` replacing a report is untested - added `ContentLoader:TestTheReportIsWrittenAndReplaced`; mutation recorded (the named delete-branch mutation does not fail: `%Save` truncates, so it is not the pinning mutation).
    - `[low]` `patch` the `capture` snippets never ran - ran the three snippets of `ci/content-gate.sh`'s `capture` against `ocr-2-7-dev`: all three print rows without an error (no `^ERRORS` today, 40 event-log rows, 40 call-log rows).
    - `[medium]` `patch` stray-issue test silent `Return` - as above.
    - `[low]` `reject` the stray test depends on the minute task not syncing the event cube between two calls - the matrix row specifies it; the window is the milliseconds between the REST delete and the raise.
    - `[low]` `reject` wall-clock limits in unit tests - AC 1 specifies them; measured margins are 2x.
    - `[false]` `reject` the "raised three issues" message counts scenes - the test also asserts a non-empty impacted object for the second game and compares the first against it, so two empty games cannot pass.
  - Intent Alignment Auditor
    - `[false]` `reject` no DW-85 pool code or report field - the contract records DW-85 as a measurement (Design Notes), not a field.
    - `[false]` `reject` the scene-status check is stricter than the contract's wording - a scene past `dayStart` that is not `ready` has not reached its workflow, which is the contract's fault.
    - `[low]` `reject` the routes beyond the first game and advance are not exercised over HTTP - Design Notes decision 1 and `Test.Routes`.
    - `[low]` `reject` the local gate checks a recorded hash, not a replay - Design Notes decision 4.

## Design Notes

**Governing ADs:**
- AD-7: the play-through, its refusals, its report and the gate.
- AD-16: reachability through `Scenes.Choose`, the one trigger evaluator.
- AD-17: the three timings recorded, the gate failing past twice the target; activation and install stay with `ci/install-test.sh` (which already fails past 30 s and 360 s).
- AD-12: the content gate on throwaway stacks; the amd64 workflow runs the play-through after its health check.
- AD-5: every reset checked against the starting fingerprint; the stray issue is a game issue; two games raise the same issues.
- AD-6: the loader is the one class that touches content files (hash and report included).
- AD-1, as written: the play-through calls the product only through gateway methods; `DeleteGameAnalyses` stays (g); no new letter.
- AD-2, AD-3: the play-through drives the real pipeline (`Turn`) and waits for confirmations before each reset.
- AD-13 and "Player-request privileges": no new grant (the content gate's session holds `%All`, so `Turn` adds no role; the engine role already reads `SC_Data.Issue`).
- AD-19: `Advance.Now` through `COUNTER`, the allowed call-timing read.
- AD-4: no day count or season fact in `PlayThrough`.
- Conventions: Concurrency (the turn), Content files (`playthrough.json` in the season folder), Product defects (the stray issue, below).

**Measured while planning** (throwaway `ocr-2-7-repro`, 2026-12-04 to 05 UTC, built from HEAD `c5f88857e469c6e59cd756d02a1410c6cc877850`, started and removed by this stage; the dev slot was not used):
- **DW-97, not reproduced.** 16 fresh containers of the built image (`up --wait`, then at once `POST /game` and `POST /day/advance` over HTTP): 16 of 16 answered `200` (game 0.18-0.32 s, advance 0.93-1.43 s). The product's `SC_MasterTask` runs on each minute boundary; 5 of the 16 were timed so the new game or the advance overlapped it (second 59.2 to 0.2): all `200`. So the plan is the capture (AC 8) on every content-gate run, in CI too, plus the play-through's own fault text for a failing `Turn` call, which is the text the route hides.
- **DW-81, reproduced and explained.** `SC_MasterTask` runs `SynchCube`, then `UpdateKPIIssue`, then `CleanUpIssues` each minute. With day 1 ready, deleting the event row over REST (as `RestoreTables` does) and then running the KPI raise before the event cube is synced (the minute task's `UpdateKPIIssue`, or the documented `kpiissues` call: `{"newIssue":1,"closedIssue":1}`) closes the game issue (`resolutionType` `noLongerValid`) and raises a new `open` issue with no `impactedObjectId`. `ClearIssues` skips it (not `OCR-`), so after `POST /game` `Unclean()` reported "differs in issues 1 (not 0)"; a minute later the product had closed it (`noLongerValid`) and it was still counted, so the next game started unclean too. A reset whose `RestoreTables` falls just before the minute task meets exactly this.
- **Full games over HTTP** (fresh container, then warm; one scene a day; the next day advanced the moment the choice read `applied`):
  - advance to every scene ready: 1.57 s on the first advance of a fresh container, then 0.31-0.95 s;
  - click to `applied`: 0.466 s for the first choice of a fresh container, then 0.053-0.169 s (DW-85: with up to three earlier choices still reporting, every choice was `applied` within 0.17 s; the fixture's busiest day has one scene, so the pool of 4 never filled);
  - reset (`POST /game`) right after the last choice: 9.46 s (it waits for the completion, as known: DW-52's 5-10 s); after waiting until every decision was `confirmed` and no process waited: 0.085, 0.37 and 0.37 s over HTTP and 0.49 s through `Turn.NewGame` in-process; a reset that waited only for the last day's confirmation took 3.74 s (an earlier day's keep report still held its job), hence the play-through waits for every decision of the run and for no waiting process;
  - confirmations of a game's last choice: 5.6 s, once 10.3 s;
  - registry rows after a full game (DW-53): `SC_Data.ProductInventory` 154 (120 + 34 landed), `RushEvent` 3, `RushLedger` 3 (at most 6 with two-line choices), `HumidityReading` 0;
  - one full game with confirmations: about 14 s, so three games plus the checks take about 45-60 s (inference).

**Decided in-stage (small, reversible, inside this story):**
1. The play-through drives `Turn` in-process, not HTTP: `Turn` is the routes' one engine entry (role, turn, reset guard), engine code makes no HTTP call, and the HTTP path is covered by the content gate's first game and advance (DW-97) and by `Test.Routes`/`Test.State`.
2. Fail fast: the first fault ends the play (then a new game and the fingerprint check run). A re-choice of a `failed` decision is not tried: a failed decision on a healthy stack is an effect error, which is what the gate is for.
3. The hash is the SHA-256 of a `sha256sum`-style manifest (the report and dot entries left out), so the shell and ObjectScript give the same value with standard tools; the content gate compares the two on every run.
4. `ci/gate.sh content` checks the reports and does not replay: AD-7's Rule names this check as what `ci/gate.sh` enforces, and a replay inside the gate would rewrite a tracked file. The replay runs in `ci/content-gate.sh` and in the amd64 workflow.
5. The report records the three timings the play-through exercises; activation and install are named as gated by `ci/install-test.sh`, since the play-through runs neither.
6. Only resets that follow a played game are timed; the first new game of a run starts from whatever the stack holds (after the content gate's HTTP check, a ready day-1 scene).
7. The stray-issue rule is narrow: only an issue with no impacted object raised by a KPI of `Install.KpiDefinitions` joins the game issues, so `Test.Issues`' `OcuRushOther` issue on a kit lot is still left.
8. "Recorded weather mode" holds trivially: no weather source or mode exists yet (the fixture has no weather kind); Story 3.3 adds the mode and the play-through then forces recorded mode.
9. `content-gate.sh` never starts or removes a stack (like `OCR_UNIT_STACK`), and `.` names the current folder's project for the workflow, whose runner is itself throwaway.
10. The `literal` list also names a `days[]` object marked `literal` (the schema's `Day` carries the flag too), as `{file: <season>/season.json, path: $.days[<i>]}`.
11. `Game`'s record also holds `fault` (the first fault or ""), `differences` (how the fingerprint after its new game differed), `resetSeconds` and the seconds of each advance and choice (`advance`, `click`); `Run` counts a game's own new game as a reset sample from the second game on and adds the closing new game, so three games give 3 reset samples. `Reset` (public, shared by `Game` and `Run`) starts the new game, times it and checks the fingerprint and `OptionCount`.
12. Public pure helpers beside the spec's list: `Over(timing)` (a sample, and `max` past `limit`) and `Covered`. `Pick(optionIds, taken)` takes a dynamic array and a dynamic object; an event of `Unreachable` is `{kind, facts, day, contentId}`. The report's `elsewhere` object sits inside `timings`.
13. Coverage and unreachable-scene faults are added only when the games themselves had no fault; a timing past its limit is always a fault. A game that cannot become quiet within `QUIETSECONDS` is a fault.
14. `Test.GameCase.ContentCopy` (one helper for `PlayThrough` and `PlayThroughRun`) copies the active season's files into a scratch content folder with the loader's own file-name parameters, so no test names a content file. `tests/ci/repo.test.sh` asserted the suite list `shell unit install` and now asserts four suites.
15. `ci/gate.sh content` passes when no season folder holds a `season.json` (nothing to check); `ci/content-gate.sh` runs the three captures as three separate `iris session` calls.
16. Measured while implementing (fresh `ocr-2-7-*` stacks of this source, three games): `advanceToReady` max 1.26 to 1.97 s (the first advance of a fresh container), `clickToApplied` max 0.49 to 0.55 s (the first choice of a fresh container; within the 1 s limit), `reset` max 0.50 s after every game's completions returned, rows `ProductInventory` 154, `RushEvent` 3, `RushLedger` 3, `HumidityReading` 0; the content gate on a fresh stack takes about 37 s, a `PlayThrough` unit class 27 s and `PlayThroughRun` 35 s. The product reproduced DW-81 in `Issues:TestAStrayIssue…`: with the rule removed the stray open issue (no `impactedObjectId`) stayed after a reset and failed every later start.
17. Review patches (decided in-stage): `PlayThrough.Literal` is public and pure so a test can feed it a season; `Test.PlayThroughFaultDouble` (advance target 0.001, `Unreachable` overridden) pins that `Run` turns an unreachable scene and an over-limit timing into faults; `ContentLoader:TestTheReportIsWrittenAndReplaced` pins `WriteReport`. The declared `Test*` count is 362 (12 new).

**Ledger (Rule 17):**
- DW-33: addressed (AC 7).
- DW-52: addressed: measured 0.085-0.49 s after the game's completions returned, within AD-17's 1 s; 9.46 s right after the last choice is the known wait on the product's completion. The play-through waits for the completions, times every reset after a game and fails past 2 s.
- DW-53: addressed by measurement: at most 154 rows in one registry table after a full fixture game, far under `ListRecords`' 1,000-row page, so no paging is added; the report's `rows` records the counts on every play-through, so a season that nears the page shows it (rush-week's five days, inference: about 200 lots).
- DW-81: addressed (AC 6), reproduced and fixed.
- DW-85: addressed by measurement on the fixture (every choice `applied` within 0.17 s at machine pace, pool never full). Changing the pool formula would contradict AD-15's Rule, so it is not changed; the play-through plays exactly DW-85's scenario (choose at once, advance at once) and fails a choice past 1 s, so Rush Week's three scenes a day are measured when its content is gated (6.2, 6.3).
- DW-97: addressed by capture (AC 8): not reproduced in 16 fresh containers, 5 of them against the minute task. Recommended to the lead: `wontfix-theoretical` with reopen_if "the content gate's capture shows a first-advance non-200".

**For the lead (Rule 20):** recommended for the spine, under "Product defects": "Measured (Story 2.7): when an event row is deleted while the event cube still counts it, the product's KPI issue raise (the minute task's `UpdateKPIIssue`, or `kpiissues`) closes that row's issue (`noLongerValid`) and raises a new open issue with no `impactedObjectId`; reset therefore also deletes an issue with no impacted object raised by one of OcuRush's KPIs." No veto item: no grant, route, public text, stored-data change or dependency (`sha256sum`/`shasum` ship with the runner and macOS).

**Integration ACs (Rule 1):** AC 1 (the content gate drives `PlayThrough` on a real stack and writes the report), AC 4 (the gate consumes the report) and AC 7 (the workflow consumes the content gate).

**Consumed-by:**
- 3.1-3.3: each new event kind is played by the gate; 3.3 adds the recorded weather mode the play-through forces.
- 5.1: `ReloadSeason` and `ci/content-reload.sh` end with the play-through (AD-6).
- 5.2: full coverage and the hard gate build on this report.
- 6.2, 6.3: Rush Week's content needs a passing report; its three scenes a day measure DW-85's pool at machine pace.

**Consumes:** `Engine.Turn`, `Engine.Scenes.Choose`, `Engine.Snapshot`, `Engine.Composer.Compose`, `Season.Active`, `Content.Loader`, `Product.Dataset` (`GetRecord`, `ListRecords`), `Product.Issues.OptionCount`, `Product.Analysis.WaitingProcessCount`, `Install.KpiDefinitions`, `ci/bounded.sh`.

**Extend, don't copy (Rule 2):**
- `Snapshot.Differences` is `GameCase.FingerprintDifferences` moved, not copied.
- `Hash` and `WriteReport` join the loader and reuse `List`, `FullName` and `REPORTFILE`.
- `IsGameIssue` is the one game-issue rule for `ClearIssues` and `DeleteGameAnalyses` (today each tests the prefix itself).
- `content-gate.sh` reuses `run_bounded`, `stack.sh`'s name pattern and the compose and session forms of `unit-test.sh`; `season-hash.sh` is the one shell hash, used by the gate and the content gate.
- `PlayThroughDouble` swaps one parameter, as the other doubles do.

**Size.** One implement pass: one new engine class (about 2.6c's `ChoiceOperation` size), four small changed source classes, two new scripts, three changed CI files, four new test classes and two tests in existing ones. The six ledger items needed measurement more than code: three end as recorded measurements, one as a capture, two as small changes. No split is proposed.

## Verification

Run every command from `/Users/jbrandt/git/contests/contest-50/OcuRush`. Each runs in the foreground with `timeout: 600000`, one test class or batch per call, and is sized to finish in under 150 s. At most two `ocr-*` projects exist at once. State-changing work runs only on `ocr-2-7-*` stacks, never on the dev slot. If the harness moves a command to the background (an image build that reruns the install, or the install test), do not start a second copy: wait in short foreground checks of its output, never with `Monitor`.

**Commands:**
- (once per source change, before `up`) In a call of its own: `OCURUSH_WEB_PORT= OCURUSH_PROFILE=test docker compose -f docker-compose.yml -p ocr-2-7-<purpose> build`; then (loop) `bash ci/stack.sh up 2-7 <purpose>`. Expected: `project=ocr-2-7-<purpose>`.
- (loop) On `ocr-2-7-dev`, after a class change: `docker compose -f docker-compose.yml -p ocr-2-7-dev cp <file> iris:/opt/ocurush/<same path>`, then `$SYSTEM.OBJ.Load(<path>,"ck")` in `iris session IRIS -U SC`. A script or content change needs no load (`ci/` runs on the host; content edits need a rebuild).
- (loop) One class per call, each under `OcuRush.Test.`: `PlayThroughRule`, `ContentLoader`, `Issues`, `PlayThrough` (about 60 s, inference), `PlayThroughRun` (about 60 s, inference), `Reset`, `Boundary`, `Clock`, `ProductMemberMap`, `ResetRegistry`:
  `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:OcuRush.Test.<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-2-7-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'`. Expected: each method `passed`.
- (loop) Shell, one file per call: `bash tests/ci/content-gate.test.sh`, `bash tests/ci/workflow.test.sh`, `bash tests/ci/gate.test.sh`. Expected: no `FAIL` line, exit 0.
- (once) The content gate on a fresh stack `ocr-2-7-cg` built from the final source (one call, about 60-90 s, inference; bounded by its own 300 s limit): `bash ci/content-gate.sh ocr-2-7-cg fixture-3day`. Expected: exit 0, `content/fixture-3day/playthrough.json` written with `result` `pass`; then `bash ci/gate.sh content` exits 0 and prints `PASS content`. Then `bash ci/stack.sh down ocr-2-7-cg`. The report is committed with the story.
- (once) The shell suite, one file per call: `bash tests/ci/<name>.test.sh` for each of `build`, `content-gate`, `gate`, `repo`, `stack`, `unit-test` and `workflow`. Then, in its own call, `OCR_STORY_KEY=2-7 bash ci/install-test.sh` (several minutes; see the background note above). Expected: no `FAIL` line, every script exits 0.
- (once) The unit gate on a fresh stack `ocr-2-7-f1`, one call per batch: `OCR_UNIT_STACK=ocr-2-7-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh`, batches B1 `Advance AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild`; B2 `CustomCubes CustomObjects Gateway`; B3a `Generator Installer Issues Kit ProductMemberMap Production Reset ResetRegistry SeasonActivation ServiceUser`; B3b `Routes`; B4 `Scene WebApps World WorldLock WorldPlan WorldRule`; B5 `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule`; B6 `Choice`; B7 `ChoiceApplied`; B7b `SceneResponse`; B8 `ChoiceConfirmed`; B9 `ChoiceRepaired`; B10 `ChoiceAgain`; B11 `PlayThrough`; B12 `PlayThroughRun`. Then `bash ci/stack.sh down ocr-2-7-f1`. Expected: every batch passes; the declared counts sum to 350 plus the 12 new `Test*` methods, 362. If B3a passes 150 s with the new `Issues` test, run `Issues` as its own batch.
- (once) Hermeticity, on a second fresh stack `ocr-2-7-f2`: run `Test.PlayThrough` and `Test.Issues` in reverse method order (a scratch copy with the methods renamed, loaded from the scratchpad; then the repo file loaded again). Expected: all pass; after each class `Unclean()` is "" and `SELECT COUNT(*) FROM OcuRush_Store.Decision` is 0.
- (once) Mutations (Rule 19), at least one per AC, each loaded from a scratchpad copy (or a scratch copy of a script), observed red, then the repo file restored; afterwards `git status --short`, `git diff --stat` and the md5 of every changed file are as they were. The implement stage records each as `mutation: <change> → <test red>`, at least:
  - AC 1: `Pick` returns the first option always (the run never covers donate and keep → `PlayThroughRun` red);
    mutation: `Pick` keeps the first option whatever the counts (`If tBest = "" Set tBest = tId, tLeast = tCount`) → `PlayThroughRun:TestAPassingPlayThrough…` red (10 games, then "The option whole-lot-donate of the scene expiry-whole-lot was never taken" and two more).
  - AC 2: `Run` without the snapshot check (`PlayThrough:TestThePlayThroughRefuses…` red);
    mutation: `Refusal` with `tProblem = ""` in place of the `Snapshot.Problem` call → `PlayThrough:TestThePlayThroughRefusesAnotherSeasonOrAMismatchedSnapshot` red.
  - AC 3: `Run` stops after one game without the coverage fault (`PlayThrough:TestAPlayThroughThatCannotCover…` red); `Unreachable` without the one-scene `Choose` (shadowed rows red); `Timing` limit equal to the target (`PlayThroughRule` red);
    mutation: the `UncoveredFaults` call removed from `Run` → `PlayThrough:TestAPlayThroughThatCannotCoverEveryOptionFailsAndWritesNothing` red.
    mutation: `Unreachable` asks `Scenes.Choose` with all the scenes (`sceneObjects`) instead of the one-scene list → `PlayThroughRule:TestAnUnplayedSceneIsExplainedByTheTriggerEvaluator` red.
    mutation: `LIMITFACTOR` 2 to 1 (the limit equals the target) → `PlayThroughRule:TestATimingPastTwiceItsTargetIsOverItsLimit` red.
    mutation: `Run`'s unreachable-fault block disabled (`If tClean {` to `If 0 {`) → `PlayThrough:TestAnUnreachableSceneAndAnOverLimitTimingAreFaults` red ("the unreachable scene is a fault").
    mutation: `Run`'s over-limit loop disabled (`If ..Over(tTiming)` to `If 0`) → `PlayThrough:TestAnUnreachableSceneAndAnOverLimitTimingAreFaults` red ("the advance past its limit is a fault").
  - AC 4: `suite_content` skipping the hash comparison (`content-gate.test.sh` "hash differs" red); `Hash` without excluding the report (`ContentLoader:TestTheSeasonHash…` red);
    mutation: `suite_content` with the hash comparison removed (`[ -z "$have" ]` only), on a scratch copy of the tree → `content-gate.test.sh` "gate.sh content fails a season file edited after the report, naming the season and both hashes" red.
    mutation: `Loader.Files` without the `REPORTFILE` skip → `ContentLoader:TestTheSeasonHashCoversEveryFileButTheReport` red.
    mutation: `WriteReport` without its `%Save()` → `ContentLoader:TestTheReportIsWrittenAndReplaced` red.
    mutation: `PlayThrough.Literal` returning `[]` first → `PlayThroughRule:TestEveryLiteralTextFieldIsListedWithItsFileAndPath` red (the report's `literal` field).
  - AC 5: `Game` choosing differently in the second game (`PlayThrough:TestTwoFullGames…` red) or `ClearIssues` reverted (red on the fingerprint);
    mutation: `Reset.ClearIssues` returning OK at once (reverted) → `PlayThrough` red: the new game between the two games and every start after it fail on the fingerprint (issues 3, analyses 3, 7 options), so `TestTwoFullGamesInARowRaiseTheSameIssues` and its neighbors go red.
  - AC 6: `IsGameIssue` without the empty-impacted rule (`Issues:TestAStrayIssue…` red); with `OcuRush` as a prefix rule instead of the KPI list (`Issues:TestResetLeavesAnIssueThatIsNotTheGames` red);
    mutation: `IsGameIssue` returning 0 past the `OCR-` prefix test (no empty-impacted rule) → `Issues:TestAStrayIssueOfAGameKpiIsDeletedByTheReset` red (its pure rows, and the stray issue the product raised stays, so the next tests start unclean).
    mutation: `IsGameIssue` with `$Extract(triggerObjectId, 1, 7) = "OcuRush"` in place of the KPI list → `Issues:TestResetLeavesAnIssueThatIsNotTheGames` red (and the stray test's `OcuRushOther` row).
  - AC 7: the workflow step removed or moved after the diagnostics (`workflow.test.sh` red);
    mutation: the content gate step removed from a scratch copy of the workflow → `workflow.test.sh` "the steps are checkout, df, the README block, the health check, the content gate and the failure diagnostics" red.
  - AC 8: `content-gate.sh` without the capture (`content-gate.test.sh` red);
    mutation: `capture` not called after a non-200 answer, on a scratch copy → `content-gate.test.sh` "a first POST /game that answers 500 …" and "a first POST /day/advance that answers 503 …" red.
  - AC 9: `PlayThrough` reading `Advance).Now(` directly (`Clock` red).
    mutation: `Tick` returning `##class(OcuRush.Engine.Advance).Now()` → `Clock:TestNoClassReadsTheClockOutsideTheAllowedUses` red.

**Shared surfaces:** `ci/gate.sh`'s `SUITES` (`tests/ci/gate.test.sh`); the workflow's step list (`tests/ci/workflow.test.sh`); `Test.ProductMemberMap`'s counts (71 methods); `Issues.DeleteGameAnalyses`'s signature and `Reset.ClearIssues`' choice of game issues (`Test.Issues`, `Test.Reset`, every `GameCase` subclass through `Unclean`); `GameCase.FingerprintDifferences` (moved to `Snapshot.Differences`); `Content.Loader`'s public members and class doc; `content/fixture-3day/` (gains `playthrough.json`; `Test.ContentLoader`'s fixture test must still accept the folder); the declared `Test*` count (362).

Every test added or changed passes on a fresh environment, in either order. A test that plays a game ends only once its decisions are final and no OcuRush process waits.

**Manual checks:**
- `content/fixture-3day/playthrough.json` holds no real time, no host path and no secret; its `hash` equals `bash ci/season-hash.sh content/fixture-3day`.
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-7-*`.

**QA additions (QA stage, throwaway stack `ocr-2-7-qa`, removed):**
- `src/OcuRush/Test/PlayThroughFault.cls` (QA; new, 8 tests, about 90 s) with the doubles `src/OcuRush/Test/PlayThroughGameDouble.cls` (QA; new) and `src/OcuRush/Test/PlayThroughLateDouble.cls` (QA; new): closes DW-98. Each fault of `PlayThrough.Game` happens for real; `Game` is an error and `Run` ends `fail` with it first, writes no report and leaves the starting fingerprint.
- `src/OcuRush/Test/Issues.cls` (QA; changed): `TestAStrayIssueOfAnotherKpiIsLeftByTheReset` and its helper `WriteStrayIssue`; the clean-up deletes every uid in `OtherIssue`.
- `src/OcuRush/Test/PlayThroughRun.cls` (QA; changed): the matrix row counts 154 / 3 / 0 and ledger at most 6.
- mutation: `PlayDay`'s `Turn.Advance` error return disabled (`If 0 Return`) → `PlayThroughFault:TestARefusedAdvanceIsAFault` red
- mutation: `PlayScene`'s `Turn.Choose` error return disabled → `PlayThroughFault:TestARefusedChoiceIsAFault` red
- mutation: `PlayScene`'s failed-scene return disabled → `PlayThroughFault:TestAFailedSceneIsAFault` red
- mutation: `PlayScene`'s not-ready return disabled → `PlayThroughFault:TestASceneThatIsNotReadyIsAFault` red
- mutation: the failed-decision return disabled (`If tStatus = "failed" Return` to `If 0 Return`) → `PlayThroughFault:TestAFailedDecisionIsAFault` red
- mutation: the applied-timeout return replaced by `Quit` → `PlayThroughFault:TestADecisionThatIsNeverAppliedIsAFault` red
- mutation: `Confirmations`' actionError fault disabled → `PlayThroughFault:TestAnActionErrorConfirmationIsAFault` red
- mutation: `Quiet`'s timeout fault replaced by `Return ""` → `PlayThroughFault:TestADecisionThatNeverQuietsIsAFault` red
- mutation: `Run` not pushing the game's fault (`Do tFaults.%Push(tRecord.fault)` removed) → `PlayThroughFault:TestARefusedAdvanceIsAFault` red
- mutation: `IsGameIssue` without the KPI list (`Return (impactedObjectId = "") && (triggerObjectId '= "")`) → `Issues:TestAStrayIssueOfAnotherKpiIsLeftByTheReset` red
- mutation: `Game` recording `units` instead of `rows` → `PlayThroughRun:TestAPassingPlayThroughCoversEveryOptionAndWritesItsReport` red (the older `> 120` check stayed green)
- mutation: `gate.sh` `suite_content` with the missing-report `rc=1` removed → `content-gate.test.sh` "gate.sh content fails a season with no report" red; the result check `!= pass` to `= none` → "a report whose result is fail" and "an unreadable report" red; the hash comparison dropped → "a season file edited after the report" red (no new shell test: already pinned)

**Review additions (code review, throwaway stacks `ocr-2-7-cr` and `ocr-2-7-f1`, removed):** each mutation loaded from a scratchpad copy (or applied to a script and restored with `cp`), observed red, then the repo file loaded again (md5 equal).
- mutation: `PlayThrough.Reset`'s fingerprint comparison disabled (`If 0 {`) → `PlayThrough:TestARunWhoseNewGameMissesTheStartingFingerprintFails` red (first fault "never taken", fingerprint `starting`).
- mutation: `Run` without the `Quit` after a game's fault → `PlayThroughFault:TestAnActionErrorConfirmationIsAFault` red ("the run stopped after the game that found the fault"); the `advance` mode stays green under it, since a game that faults before any scene leaves the coverage complete.
- mutation: `Reset.ClearIssues` calling `DeleteGameAnalyses()` without the KPI list → `Issues:TestAStrayIssueOfAnotherKpiIsLeftByTheReset` red (analyses 2 after the reset).
- mutation: `If 0 TSTART` added to `PlayThrough.Finish` → `Boundary:TestThePlayThroughTakesNoLockAndOpensNoTransaction` red.
- mutation: `PlayScene` recording `{}` as the facts → `PlayThrough:TestTwoFullGamesInARowRaiseTheSameIssues` red.
- mutation: `Run`'s report with `"literal": []` → `PlayThrough:TestAnUnreachableSceneAndAnOverLimitTimingAreFaults` red.
- mutation: `capture`'s first session sent to `/dev/null` → `content-gate.test.sh` "a first POST /game that answers 500 …" red.
- mutation: the `.` guard disabled (`if false; then`) → `content-gate.test.sh` "content-gate.sh refuses . outside a GitHub Actions runner …" red.
- mutation: the hash compared only on `pass` → `content-gate.test.sh` "a failed report with another hash also says the stack was built from other content" red.
- measured: the three captures run on `ocr-2-7-cr` after a played session (9,744 characters of event log, call log and error records) hold no service password (`Gateway.SecretIn` 0; the credential was read, else -1).

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** `OcuRush.Engine.PlayThrough` plays whole games through `Turn` until every option has been taken and returns the report; a pass writes `content/fixture-3day/playthrough.json` with the season folder's SHA-256 (`Loader.Hash`, `ci/season-hash.sh`). `ci/content-gate.sh` checks the first HTTP game and advance (capture on any non-200), plays, compares hashes and copies the report. `ci/gate.sh content` fails on a missing, failed or stale report, and the amd64 workflow runs the content gate after the health check. The reset deletes the stray game-KPI issue (DW-81).

**Files changed.** New: `src/OcuRush/Engine/PlayThrough.cls`, `ci/content-gate.sh`, `ci/season-hash.sh`, `content/fixture-3day/playthrough.json`, `tests/ci/content-gate.test.sh`, `src/OcuRush/Test/{PlayThrough,PlayThroughDouble,PlayThroughFaultDouble,PlayThroughRule,PlayThroughRun}.cls`. Changed: `Content/Loader.cls` (`Hash`, `WriteReport`), `Engine/Snapshot.cls` (`Differences`), `Engine/Reset.cls`, `Product/Issues.cls` (`IsGameIssue`), `ci/gate.sh`, `.github/workflows/amd64-install.yml`, `Test/{GameCase,ContentLoader,Issues,ProductMemberMap}.cls`, `tests/ci/{workflow,repo}.test.sh`.

**Review.** 34 findings from four layers (high 0, medium 6, low 21, false 7). Patches applied: the stray-issue test's silent early return (3 rows, one entry), `Run`'s unreachable and over-limit timing faults had no test (new `PlayThroughFaultDouble` and test), `Literal` public and pinned by a test, `WriteReport` replace test, and the `capture` snippets run once on a live stack. Patched medium entries: 3, low: 2. Deferred: 1 (the fault paths inside `Game` need a failing-product double; in the frontmatter `deferred:`). Rejected: 27 rows, each with its reason in the Review Triage Log (spec-bound, theoretical or refuted).

**Follow-up review recommended: true** (three medium entries patched). Unverified risk: the new fault double and the three new tests ran on one stack each (plus the reverse-order and the full unit gate once), so a second review should look at whether `PlayThroughFaultDouble`'s one-millisecond advance target leaves any game state behind on a slow runner (it ended at day 0 with the starting fingerprint here).

**Verification.** On fresh `ocr-2-7-*` stacks built from the final source: `bash ci/content-gate.sh ocr-2-7-cg fixture-3day` exit 0 (3 games, no fault, fingerprint `starting`, advance max 1.306 s, click max 0.471 s, reset max 0.499 s, rows 154/3/3/0), `bash ci/gate.sh content` `PASS content`; the unit gate, every batch passed, 362 declared and 362 passed (350 plus 12 new); `PlayThrough` and `Issues` in reverse method order pass with `Unclean()` empty and 0 decisions; shell suites `build`, `content-gate`, `gate`, `repo`, `stack`, `unit-test`, `workflow` all pass; `OCR_STORY_KEY=2-7 bash ci/install-test.sh` ok. Mutations: one or more per AC recorded under `## Verification` (the implement pass's twelve plus four from the review pass), each red then reverted, repo files byte-identical (md5). No `ocr-2-7-*` container, volume, network or image remains.

**Residual risks.** First choice on a fresh container measured up to 0.55 s against a target of 0.5 s (limit 1 s); the amd64 runner may run slower, and the gate fails only past twice the target. `cycle-log-epic-2.md` was modified by the lead during the run and is not part of this commit.
