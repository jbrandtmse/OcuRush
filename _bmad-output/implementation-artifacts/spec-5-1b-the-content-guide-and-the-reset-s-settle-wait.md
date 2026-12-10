---
title: "Story 5.1b: The content guide and the reset's settle wait"
type: 'feature'
created: '2026-12-09'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: ['multiple-goals', 'oversized']
owned_ledger: ['DW-177', 'DW-178', 'DW-185', 'DW-186']
deferred: []
---

<intent-contract>

## Intent

**Problem:** An owner who writes a season has no guide: the file shapes, the closed vocabularies, the digit rule and the reload command exist only in code. Four test and engine faults also sit on the path a content session uses. A reset whose wait for the product's analyses runs out says nothing, and no test shows why the reset deletes the game's analyses a second time (DW-178). A data API read with a page size above 1000 silently returns a cut list (DW-185). `Production:TestADriftedItemIsReconciled` failed once and passed on reruns (DW-177). And a failed `SeasonReload` test can leave the fixture broken for the rest of the class (DW-186).

**Approach:** Write `docs/content-guide.md` in plain words, with every vocabulary, field list and limit derived from the code that enforces it. `tests/ci/content-guide.test.sh` fails whenever the guide and the code disagree. `Reset.SettleAnalyses` writes one engine-log row when its 3 s wait runs out. Two new tests show a wait that ends partway and the late-analysis window. `Dataset.ListRecords` refuses a page size above 1000, and a new paged read serves the three `Test.World` reads. The production reconcile reads the product's reliable status, and its test waits on that signal instead of reading once. `SeasonReload` repairs a broken fixture before a test and after it, whatever failed.

## Boundaries & Constraints

**Always:**
- The guide's vocabularies, field names, text fields and limits are read from `src/OcuRush/Content/Vocabulary.cls` (`XData Vocabulary`), the schema classes (`NARRATIVE`, `SLOTTED`, properties), `Loader.cls`, `content/art-ids.json` and `ci/content-reload.sh`. The shell test compares each list as a set, and it fails on a member missing from either side.
- The new log row is `Log.Failure` with code `settle-wait-expired` and source `OcuRush.Engine.Reset:SettleAnalyses`. Its text holds counts and seconds only, never product text.
- `ANALYSISWAIT` stays 3. AD-17's targets and limits are unchanged.
- No test sleeps to dodge a race. Every wait polls a product or engine signal with a bound, and a wait that runs out fails and names what it waited for.
- Product calls stay behind `OcuRush.Product.*` gateway methods whose docs name their letter (AD-1).

**Never:**
- Edit `epics.md`, the spine or `docs/api.md`. Change a seat rule number, `state-shape.json` or a route.
- Add a product config value, an AD-1 letter or a new Log kind.
- Fix DW-177 with a retry of the whole test or a sleep.
- Touch the dev slot, or any instance other than an `ocr-5-1b-*` stack.
- Promise in the guide a rule the loader does not check (for example camelCase slot names).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Guide matches the code | Tree as built | `content-guide.test.sh` passes: kinds, moods, conditions, slots, verbs, parameter ranges, later verbs and slots, art ids, text fields, field names, the usage line and the timeout default all equal the code | none |
| Guide drifts | A scratch copy with one verb removed from `XData Vocabulary`, or one art id added to the JSON, or a guide row changed | The comparison fails, and the check names the list | the test's negative checks |
| Quiet reset | No unsettled analysis | One read, no `settle-wait-expired` row | none |
| Wait ends partway | A game issue's analysis started with a process that does not exist (it settles at about 1 s, measured 0.95 s) just before a new game | The reset waits less than `ANALYSISWAIT`, writes no `settle-wait-expired` row, leaves 0 analyses and returns the starting fingerprint. The seconds are recorded | none |
| Wait runs out | Analysis queue at 30 s (`SeatLate.HoldAnalysisQueue`) | The reset takes at least 2.5 s. One `failure` row `settle-wait-expired` for the run, giving the seconds waited and the unsettled count. 0 analyses are left | the reset goes on |
| Late window | A Reset double starts an analysis on a game issue after the first deletion and before the issues are deleted | After the reset, 0 analyses are left (measured: the orphan stays until the second `DeleteGameAnalyses`, which deletes 1) | none |
| Page too large | `ListRecords(api, , 1001)` | Error naming the 1000-row page of the data API. No REST call | refused |
| Every page | `ListAllRecords("supplyshipments", , , {"status":"Delivered"})` at day 0 | 1,667 rows with unique uids, read as pages of 1000 until a short or empty page | a read error is returned |
| Fixture broken before a test | FX DemandPlan at 0 of 1 when a `SeasonReload` test starts | `OnBeforeOneTest` reloads the installed fixture, checks again, and the test runs | the restore's error refuses the test, with its status |
| Fixture broken by a failed test | A test fails part-way | `OnAfterOneTest` restores, also when `Baseline` is `""` | the restore's error is the hook's status |

</intent-contract>

## Code Map

- `src/OcuRush/Content/Vocabulary.cls:62-98` -- `XData Vocabulary` JSON: `kinds`, `moods`, `conditions` (name to kinds, day bounds), `slots` (`*`, expiry, supplier, humidity), `verbs` (name to kinds and parameters), `paramTypes` (`percent` 1-100, `days` 1-7), `later` (verbs, slots). There is no list of accounts.
- `src/OcuRush/Content/Loader.cls` -- the check order is in the class doc (:10-39). `IsKebab` :361. Prefix `[A-Z]{2,4}` and not `OCR` :641-644. Options 2 or 3 :832. `CheckLater` :902-921: `after` within `days`, `overnight` at most `Effect.OVERNIGHTMAX` (512), only later slots, and always digit-checked. `CheckText`/`HoldsDigit`/`CheckOneText` :926-997: `NARRATIVE` and `SLOTTED` per schema class; `literal` is the object's own `true` and is not inherited; text inside `{...}` is removed before the digit search; braces are refused where `SLOTTED` is 0. `CheckDays` :1049-1082 handles `maxScenesPerDay`. `CheckFolder` :1001-1023. `ReadArtIds` :456-475.
- `src/OcuRush/Content/{Season,Day,Design,Rules,Score,Slip,Humidity,Forecast,LateTruck,Scene,Trigger,Condition,Option,Effect}.cls` -- the JSON fields (`Trigger` is JSON `on`), `MINVAL`/`MAXVAL`, and the `NARRATIVE`/`SLOTTED` parameters.
- `content/art-ids.json` is a flat array of 9 ids. `content/fixture-3day/scenes/supplier-late-truck.json` is the guide's example.
- `ci/content-reload.sh` -- the usage line at :41-42, container and season patterns at :33-34, `OCR_CONTENT_DIR`, `OCR_CONTENT_RELOAD_TIMEOUT` (default 300), exit codes 2/1/0, and the printed lines (:86, :121, `ci/playthrough-report.sh`).
- `tests/ci/api-docs.test.sh` -- the pattern to follow: `param`/`numparam` sed readers :30-35, `row` awk :41, sorted-list compare :198-207, `fails_with` negative checks on `mktemp -d` copies :262-299, `tests/ci/lib.sh` `check`/`finish`. `ci/gate.sh` `suite_shell` :29-42 runs every `tests/ci/*.test.sh`.
- `src/OcuRush/Engine/Reset.cls` -- `ANALYSISWAIT` :57-58. `Execute` :114-144: `SettleAnalyses` :128, `ClearIssues` :130, `SyncIssueCube` :132, `ClearWork` :134, the second `DeleteGameAnalyses` :136. `SettleAnalyses` :421-432 returns OK silently on expiry. `ClearIssues` :438-452 does the first deletion :441, then lists and deletes the issues :443-450. `KpiNames` :455.
- `src/OcuRush/Product/Issues.cls` -- (g): `DeleteGameAnalyses` :192, `AnalysisCount` :246, `UnsettledAnalysisCount` :258 (`running custom bp` not counted), and `StartAnalysis(uid, processName, , .http)` :141.
- `src/OcuRush/Engine/Log.cls` -- `Record` :86, `Failure` :112. The class doc :1-12 lists what gets a row. Fields :52-74.
- `src/OcuRush/Test/SeatLate.cls` -- `SETTLEMIN` :13, `HoldAnalysisQueue` :17, `TestAnAnalysisLeftCreatedAcrossAResetIsGone` :53. `GameCase.LogRows(source, code)` :129, `RowCodes` :140, `MarkEngineLog` :120, `Timed` ~:306, `AnalysesStarted` :317. `Test/ResetWorkDouble.cls` and `Test/ResetDouble.cls` are the step-override pattern.
- `src/OcuRush/Product/Dataset.cls` -- `ListRecords` :111-129 sends `?pageSize=` and never a page index. Its guard at :124 refuses only a full page, so 1001 and above pass cut. `FilterQuery` :134-149 refuses `pageSize`/`pageIndex` keys. `docs/handoff/platform-facts.md:43`: the page is capped at 1000, `pageIndex` counts from 0, pages do not overlap, a page past the end is `[]`, and the answer carries no total.
- `src/OcuRush/Test/World.cls` -- `:411` (`TestLandingATruckNotInTransitWritesNothing`), `:435` (`TestASlipIsWrittenOnceAndOnlyToATruckInTransit`) and `:478` (`TestACancelIsWrittenOnlyToATruckInTransit`) each ask for 2000 Delivered `supplyshipments` and use `%Get(0)`. `Test/SeasonActivation.cls:530` `TestListRecordsRefusesAFullPageAndABadName`.
- `src/OcuRush/Product/Production.cls` -- `EnsureProductionItems` :24-82: `IsProductionRunning()` :71 (its doc says it is not reliable while the production changes state), `ProductionNeedsUpdate()` :72 (its reason is dropped; it gives 0 when it cannot take its lock), `UpdateProduction(30)` :74, and the line `running production updated` :76, pushed only when behind. `DriftSceneItem` :231-252. `HostJobs` :255.
- `src/OcuRush/Test/Production.cls:141-165` `TestADriftedItemIsReconciled`: single reads of `HostJobs` at :148-149 and :157. `:159` is the 4.6 diagnostic (3 changes means the update went unreported). `AliveJobs` :184-193 is a bounded 10 s wait.
- `src/OcuRush/Test/SeasonReload.cls` -- `OnBeforeOneTest` :47-57 returns at :52 on a failed `SeasonActivation.Precondition` before `Baseline` is set at :55. `OnAfterOneTest` :62-83 restores only when `Baseline '= ""` (:73). `%UnitTest.Manager` does not call `OnAfterOneTest` when `OnBeforeOneTest` fails, so one broken fixture refuses every later test. `SeasonActivation.Precondition` :64-79.
- `src/OcuRush/Test/ProductMemberMap.cls:34-47` pins the gateway members. Update it for every new gateway member.

## Tasks & Acceptance

**Execution:**
- `docs/content-guide.md` (new, public, R1) -- plain US English, repo-relative paths only. Sections:
  1. "A season is a folder": `content/<id>/season.json`, `scenes/<scene-id>.json`, and `playthrough.json`, which is written by the gate and not by hand. Recorded weather lives in `content/weather/`.
  2. "The season file": a field table with name, what it holds and whether it is required, one table per object (season, day, design, forecast, late truck, weather, rules, slip, humidity, score). Ids are lowercase kebab-case, and the season id equals its folder. The prefix is 2 to 4 capital letters and not `OCR`. Days count up after `dayZero`.
  3. "A scene file": the scene, `on`, `when`, option and effect tables. A scene has 2 or 3 options. The example is `content/fixture-3day/scenes/supplier-late-truck.json`, shown whole.
  4. "The vocabularies": event kinds, moods, conditions (with their kinds), slots per kind (`*` slots apply to every kind), verbs (kinds and parameters), parameter ranges, the later-effect verbs and slots, and art ids. Each is a table under its own heading, so the test can find it. A new word in any of these lists is an engine change, never a content edit.
  5. "Numbers in text: the digit rule and `literal`": the text fields per object, the slot form `{name}`, why figures come from slots, and that `"literal": true` exempts only its own object. `overnight` is always checked. The season title and day labels take no braces. The play-through report lists literal fields.
  6. "What the loader checks": the plain list from the `Loader` class doc. On faults the loader prints each one with its file and JSON path, and nothing changes.
  7. "Reloading a season": `ci/content-reload.sh <container> <seasonId>` with its usage line, both knobs and the 300 s default. Exit 2 means bad arguments and no docker call; 1 means refused, failed or not passing; 0 means `pass`. It refuses while a player holds the seat. Scenes and rules alone keep the dataset; a design change regenerates and reloads it (the target is 30 s; the guide gives the fixture's measured seconds from this story's run, labelled as measured). The play-through runs after either. The report stays in the container; the content gate writes `playthrough.json`.
  8. "Before you save": `ci/content-gate.sh <stack> <season>` and `ci/gate.sh content`.
- `tests/ci/content-guide.test.sh` (new) -- sources `lib.sh`. It cuts `XData Vocabulary` out with awk and reads it with jq. For each list it compares the sorted members with the rows under the guide's heading: kinds, moods, conditions and their kinds, slots per kind, verbs with kinds and parameters, parameter ranges, later verbs and later slots. It compares `art-ids.json` with the art id table, and each schema class's `%JSONFIELDNAME` or property names with its field table. It compares the `NARRATIVE`/`SLOTTED` fields with the text-field table, and `OVERNIGHTMAX` and the option count with the numbers in the guide. It checks that the example is jq-equal to the fixture file, and that the usage line and the timeout default match the script. Negative checks (`fails_with`, as `api-docs.test.sh` does) run on scratch copies: a verb removed, an art id added, a slot renamed and a guide row deleted each fail. -- AC1, AC2.
- `src/OcuRush/Engine/Reset.cls` -- (1) `SettleAnalyses` times its wait with `$ZHorolog` (a call timing, AD-19). When the last read still counts unsettled analyses, it calls `Log.Failure` once with the code, the source, the run and the R2 text, and returns OK. (2) Split `ClearIssues` into the first deletion and a new private step `DeleteIssues(context, kpis)`, which holds the issue list-and-delete loop, called through `..` so a double can override it. The behavior is unchanged. (3) The class doc names the row and the step. -- DW-178.
- `src/OcuRush/Engine/Log.cls` -- the class doc adds the reset's expired settle wait to the list of rows.
- `src/OcuRush/Test/ResetLateDouble.cls` (new, extends `OcuRush.Engine.Reset`, test only) -- overrides `DeleteIssues`. It first starts one analysis with process name `No Such Process` on the first game issue (`Issues.StartAnalysis`, measured 201) and records the HTTP status in `^OcuRush.Test.ResetLate`, then calls `##super`. A `Clear()` and a `Started()` reader. -- the late window, without copying `ClearIssues` (Rule 2).
- `src/OcuRush/Test/SeatLate.cls` -- (1) Extend `TestAnAnalysisLeftCreatedAcrossAResetIsGone`: exactly one `settle-wait-expired` row from `Reset:SettleAnalyses` for the new run, and the row's text equals the R2 sentence built from the seconds and count the test reads back. Use `RowCodes` and an equality boolean, and never put the row text in a message. (2) New `TestASettleWaitThatEndsPartwayIsNotLogged`: play day 1 and wait for settling (`AnalysesStarted`), then `ClearSceneWork` and `DeleteGameAnalyses` through the gateway. Start one `No Such Process` analysis on a game issue, then time `Reset.NewGame`. Assert under `ANALYSISWAIT` plus the reset limit, no `settle-wait-expired` row, 0 analyses and the starting fingerprint. Record the seconds. (3) New `TestALateAnalysisIsDeletedByTheSecondDeletion`: play day 1 and wait for settling, then `ResetLateDouble.Reset()`. Assert OK, `Started()` is 201, 0 analyses and the starting fingerprint. -- AC3, AC4, AC5.
- `src/OcuRush/Product/Dataset.cls` -- `ListRecords` refuses `pageSize > PAGEMAX` (new parameter, 1000, with a doc citing the measured cap) before any REST call: "The data API answers at most 1000 rows a page, so a page of <n> rows cannot be read in one call; use ListAllRecords." Add `ListAllRecords(apiName, Output rows, context, filter, maxPages = 50)`. It reads `pageIndex` 0, 1 and on at 1000 rows each until a page holds fewer than 1000 rows, through the same request builder (extend `ListRecords` with a private page-index argument; do not copy it). It refuses past `maxPages`, and returns the first read error. -- DW-185.
- `src/OcuRush/Test/World.cls` -- the three reads use `ListAllRecords`. -- DW-185.
- `src/OcuRush/Test/SeasonActivation.cls` -- new `TestListAllRecordsReadsEveryPageAndAPageAbove1000IsRefused`: `ListRecords` with 1001 is refused and names 1000. `ListAllRecords` of Delivered `supplyshipments` returns 1667 rows with unique uids at day 0. -- AC6.
- `src/OcuRush/Product/Production.cls` -- `EnsureProductionItems` reads the state with `Ens.Director.GetProductionStatus` (a running production is state Running) instead of `IsProductionRunning`. It keeps `ProductionNeedsUpdate`'s reason. When that answer is 0 with a reason, it returns an error saying that the running production's state could not be read, so nothing is silently skipped. It pushes `running production updated` whenever it ran `UpdateProduction`. Add `RunningSettled(timeout = 10) As %Boolean` (letter (h), test support), which polls every 0.1 s for Running and not `NeedsUpdate`. Update `ProductMemberMap`. -- DW-177.
- `src/OcuRush/Test/Production.cls` -- `TestADriftedItemIsReconciled` calls `RunningSettled` before the reads at :148-149 and :157, and asserts that the call is true with its own message. Each assertion message after the repair carries the change count. The exact changes JSON at :160 stays. -- AC7.
- `src/OcuRush/Test/SeasonReload.cls` -- one `RestoreFixture()` helper: stop the holder, clear the seat, release locks, run `ReloadContent("fixture-3day")` from the installed folder, then check `Precondition`. Return the first error, including the restore's status. `OnBeforeOneTest` calls it when `Precondition` fails, then refuses only if it still fails. `OnAfterOneTest` calls it whenever `Precondition` fails or the state differs from `Baseline`, also with `Baseline` `""`. New `TestABrokenFixtureIsRepairedBeforeTheNextTest`: delete `FX-DP-001` through `Dataset.DeleteRecord`, then call `..OnBeforeOneTest(<own name>)` and assert OK and `Precondition` OK. -- AC8, DW-186.
- `content/fixture-3day/playthrough.json` -- regenerate it with `ci/content-gate.sh` on a fresh stack from the final tree (`engineHash`).

**Acceptance Criteria:**
- AC1: Given the final tree, when the owner reads `docs/content-guide.md`, then it explains the season and scene files, the vocabularies (verbs, slots, conditions, art ids), the digit rule and `literal`, and the reload command in plain words. `content-guide.test.sh` passes, and each of its lists equals the code's.
- AC2: Given a scratch copy where the guide and the code differ in one member of any list, when `content-guide.test.sh`'s comparison runs on it, then that check fails.
- AC3 (DW-178): Given analyses that stay unsettled, when a new game runs, then exactly one `settle-wait-expired` failure row is written for its run, with the R2 text, the seconds and the count, and 0 analyses remain.
- AC4 (DW-178): Given an analysis that settles about 1 s into the wait, when a new game runs, then the wait ends early, no `settle-wait-expired` row is written, and the fingerprint is the starting one.
- AC5 (DW-178): Given an analysis started after the reset's first deletion, when the reset finishes, then no analysis remains.
- AC6 (DW-185): Given more than 1000 matching rows, when a page size above 1000 is asked for, then `ListRecords` refuses it. `ListAllRecords` returns every row, and the three `World` tests read through it.
- AC7 (DW-177): Given a production that is updating or whose update lock is held, when `EnsureProductionItems` runs, then it either updates and reports `running production updated`, or it returns an error. It never skips the update silently. `TestADriftedItemIsReconciled` reads the production only after `RunningSettled`.
- AC8 (DW-186): Given a fixture broken before or by a `SeasonReload` test, when the next hook runs, then the fixture is reloaded and the next test runs on an intact fixture.
- AC9: Given the final tree, when the unit gate, the content gate, the browser and contract regressions and the shell suites run on fresh stacks, then all pass, `playthrough.json` carries the new `engineHash`, and AD-17's targets and limits are unchanged.

## Spec Change Log

- 2026-12-10 (lead, spec validation): R1, R2, R4, R5 kept (vetoes U-118, U-119, U-120); R3 parked (U-121). See `### Lead rulings`.

## Review Triage Log

## Design Notes

### Lead rulings (spec validation, 2026-12-10, unattended run; policy d15df50a7)
- **R1 the content guide's text: kept** (veto U-118).
- **R2 the `settle-wait-expired` row and its text, and R4 the two stricter guarantees: kept** (veto U-119).
- **R5 the readiness wait (bounded, no sleep) and the fixture repair: kept** (veto U-120).
- **R3 the AD-17 settle-ceiling sentence: not applied** — a product-target wording is the owner's (parked U-121). Build the log row and the tests; do not edit the spine; do not depend on the sentence.
- `ANALYSISWAIT` stays 3 (owner-fixed). The `DeleteIssues` extraction in `Reset` must leave behavior unchanged (the existing `Reset` tests stay green unchanged).


**Governing decisions:** AD-6 (one loader, closed vocabularies; the guide derives from them), AD-4 (season folder, prefix), AD-7 (the play-through and the gate the guide names), AD-1 (gateway letters (g) and (h); documented REST paging; no test plants issues: the data API answers `POST issues` with 404, measured), AD-5 (the reset's steps), AD-12 (throwaway stacks; the content-session instance is never a target), AD-17 (targets unchanged; settle ceiling proposed in R3), AD-19 (`$ZHorolog` only as a call timing). Conventions: Output (the new row goes to `OcuRush.Engine.Log`), Public text (the guide), Product defects (the 1000-row page).

**Rulings for the lead (veto window, fully planned):**
- **R1, public text:** the content guide's sections and claims as listed under Tasks. It states only what the loader and the script check. Slot names are described as `{name}`, not as camelCase, because nothing checks camelCase. It names no other entry, no company and no person.
- **R2, Output: the new log row.** Kind `failure`, code `settle-wait-expired`, source `OcuRush.Engine.Reset:SettleAnalyses`, run = the reset's run, day and subject empty. Text: "The reset waited <s> s, its limit, for the product's issue analyses to settle, and <n> were still queued or running. It went on and deleted the game's analyses without them." `<s>` has one decimal. Kind `failure`, not a new kind, so `Log`'s two kinds stay closed.
- **R3, AD-17 sentence (proposed, spine not edited):** append "A reset also waits at most 3 s (`OcuRush.Engine.Reset` `ANALYSISWAIT`) for the product's queued or running issue analyses to settle. That wait is not counted against the reset target, and a wait that runs out is written to the engine log." This matches how the reset timing tests measure today (they wait for settling, then time the reset).
- **R4, a stated guarantee changed:** `ListRecords` gains a refusal above 1000 (stricter). `EnsureProductionItems` now returns an error when the product cannot say whether the production is behind (stricter). Its `running production updated` line now means "the update ran", which is the same line in every case the tests pin.
- **R5, tests made more tolerant:** `TestADriftedItemIsReconciled` waits up to 10 s on `RunningSettled` before two reads that were single reads. `SeasonReload` repairs a broken fixture instead of refusing every later test. The test that broke the fixture still fails and keeps its own failure, so nothing red turns green.

**Decided in-stage:**
- DW-186 measured on a fresh `ocr-5-1b-p1`: `ci/content-reload.sh <cid> fixture-3day` exited 0 in 42.6 s (scenes and rules, dataset kept, run 2), then `SeasonReload` alone passed 12/12 in 71 s. That makes 2 fresh stacks green, counting the lead's second one. The "refused one" in the lead's sequence was the smoke's missing-season refusal, which exits 2 before any docker call (cycle log smoke line), so it cannot have changed the instance. The cascade is explained by the code: a failed `Precondition` returns before `Baseline` is set, and `%UnitTest.Manager` skips `OnAfterOneTest` after a failed `OnBeforeOneTest`. The implement stage repeats the sequence once on a fresh stack, with a refused reload that reaches the instance (faulty content through `OCR_CONTENT_DIR`), and records the result. If the test fails again, the restore's status (now returned) names what was busy.
- DW-178 late window and partway wait, measured on `ocr-5-1b-p1`. After the first deletion (2 deleted), `runissueanalysis` with `No Such Process` on a live game issue answered 201 in 6 ms, with 1 unsettled analysis. With the issues deleted, it stayed (1 after 2 s), and the second `DeleteGameAnalyses` deleted 1. Such an analysis settles in 0.95 s, and a new game after it took 0.25 s and left 0. `runissueanalysis` on a deleted issue answers 404, so the double must start its analysis before the issue deletion. Hence the `DeleteIssues` step split, the smallest change that lets a double reach the window without copying `ClearIssues`.
- DW-178 scope is the Epic 4 decision sheet's (U-109): the log row, the late-window test and the AD-17 sentence. The partway test is added because the measured 0.95 s settle makes it deterministic, and DW-178's own summary names it.
- DW-177: the cause is not reproduced at plan, so no claim is made. The fix removes both product-side races that fit a single red (the documented unreliability of `IsProductionRunning`, and `ProductionNeedsUpdate` answering 0 when it cannot lock). It also replaces the test's two single reads with a bounded wait on a product readiness signal. The implement stage bounds it: `Production` alone 3 times, and batch 3 twice, on the fresh unit stack after the single classes. All runs are recorded.
- DW-185: refuse and page, both. The refusal makes the cap loud for every caller, and the three `World` reads need a real read of 1,667 rows (a page of 1000 would be refused as full). The paged read is the documented `pageIndex`, not SQL, because the rows are not generated uids.
- The scratch folders are `impl-5-1b/`, `qa-5-1b/` and `cr-5-1b/`; the brief's `-5-0` names would mix this story's files with Story 5.0's (as 5.1 decided).
- No split: each item is small, and only the content guide is new public text.

**Ledger (Rule 17):** DW-177 goes to AC7, DW-178 to AC3, AC4 and AC5 plus R3, DW-185 to AC6, and DW-186 to AC8.

**Consumed-by / Consumes (Rule 1/2):** `ListAllRecords` is consumed by `Test.World` (three reads) and `SeasonActivation`'s new test; no product caller reads past 1000 today. `RunningSettled` is consumed by `Test.Production`. The guide is read by the owner and Epic 6's content sessions. Consumes: `Content.Vocabulary`, `Loader`, `ci/content-reload.sh`, `Issues`, `Log`.

**Consumers of changed shared code (Rule 2):**
- `Reset.ClearIssues`/`DeleteIssues`/`SettleAnalyses`: every reset (new game, handover, installer, reload) and the tests `Reset`, `Advance`, `SeatLate`, `SeatHandover`, `ResetDouble`, `ResetWorkDouble` (both override `ClearIssues`; keep them green) and `EngineLog`.
- `ListRecords`: `World.Plan`, `Reset`, `Installer` and every gateway reader (all ask for at most 1000).
- `EnsureProductionItems`: `Installer` (install, activation, reload), `Production`, `SeatLate`, `Installer` tests and `install-test.sh`.
- `SeasonReload` hooks: that class only.

## Verification

Run from the repository root, `/Users/jbrandt/git/contests/contest-50/OcuRush`. First check that `git rev-parse --show-toplevel` equals it.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`, and nothing that changes a remote or starts CI. Never read or write `_bmad-output/unattended`, never run `_bmad/scripts/unattended-inbox.sh`, and never read or grep `deferred-work.md`. Do not edit `epics.md` or the spine. Never `rm` a computed path (Rule 22); restore with `git checkout -- <file>` or `cp`. Read each document once (Rule 13).
- Every command runs in the foreground with `timeout: 600000` and finishes in under 150 s. Run one class, batch, spec or suite per call, and never two test-runner calls in one message. Never use `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once. Pass all of this, with the working directory, to every subagent.
- **Host guard:** before each `ci/stack.sh up`, time `docker ps`. If it takes more than 10 s, or an `up` times out, start nothing more and report it, with no retry. A `401` or "OAuth token revoked" means stop and report.
- Anything that writes runs only on `ocr-5-1b-*` stacks this run starts and removes, at most two at once, on 127.0.0.1. The dev slot `c50-rush-a` (`server` `ocurush-slot-a`, `namespace` `SC`) is read-only: never load, compile or run anything there.
- 🔒 Never print a credential value, a seat token, an engine-log row's text, a capture's text, a failed assertion's text or a product error text. Print counts, booleans, codes and seconds only. When a test, gate, script or probe fails, send its output to a file under `/private/tmp/claude-501/s/052536197376/scratchpad/impl-5-1b/` (QA: `qa-5-1b/`, review: `cr-5-1b/`), and print only names, line numbers and codes. The Playwright summary is `grep -E '^ +[0-9]+ (passed|failed|flaky|skipped)'`, and the failing titles are `grep -E '^ +[0-9]+\) '`. Pass this paragraph to any subagent.
- No test reaches `api.weather.gov`.

**Shared surfaces:**
- the stack's one seat and queue (every test takes and clears its own);
- the engine log (each test marks it and removes its own rows);
- `^OcuRush.Test.ResetLate`;
- the production's saved and running configuration (`Production.OnAfterOneTest` repairs it);
- the analysis queue interval (`SeatLate` puts it back);
- the active season, the `FX-` row and the snapshot (`SeasonReload` restores them);
- `ProductMemberMap`'s lists;
- the unit total (661 before; 665 expected after, record the actual);
- `playthrough.json`'s `engineHash`.

Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (once) `time docker ps`, then `bash ci/stack.sh up 5-1b u1`. For class changes, rebuild from the tree (`down`, then `up`).
- (once) The DW-186 sequence on a fresh `ocr-5-1b-u1`, before any unit class runs:
  1. `bash ci/content-reload.sh <cid> fixture-3day`;
  2. the same with `OCR_CONTENT_DIR` pointing at a scratch copy that has a digit in `recommendation` (expect exit 1);
  3. `OCR_UNIT_STACK=ocr-5-1b-u1 OCR_UNIT_CLASSES='SeasonReload' bash ci/unit-test.sh > <scratch>/impl-5-1b/u-sr.txt 2>&1; echo rc=$?`.

  Record the exit codes and the passed count.
- (loop) Unit gate on `ocr-5-1b-u1`, one call per batch: `OCR_UNIT_STACK=ocr-5-1b-u1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh > <scratch>/impl-5-1b/u-<n>.txt 2>&1; echo rc=$?`. Use exactly the batches, single classes and per-method runs of `spec-4-2-one-seat-a-queue-and-a-reset-between-players.md`'s `## Verification`, plus `SeasonReload` and `ReloadGuards` alone. Then DW-177's bound: `Production` alone 3 times and batch 3 twice. Expect the recorded total with each class under 140 s. Remove `u1`.
- (once) Content gate on a fresh `ocr-5-1b-cg` built from the final tree: `bash ci/content-gate.sh ocr-5-1b-cg fixture-3day > <scratch>/impl-5-1b/content.txt 2>&1; echo rc=$?`. Then run the guide's reload command exactly as written against that stack's container (expect exit 0). Remove `cg`, then `bash ci/gate.sh content` gives `PASS content`. Record the maxima against 2 / 0.5 / 1 s and the limits 4 / 1 / 2 s.
- (loop) Browser and contract regression on `ocr-5-1b-e2e`, one spec per call: `OCR_E2E_STACK=ocr-5-1b-e2e bash ci/e2e.sh <suite> <spec> > <scratch>/impl-5-1b/<name>.txt 2>&1; echo rc=$?`. Suites: `browser` `e2e/frame.spec.js`, `e2e/motion.spec.js`, `e2e/phases.spec.js`, `e2e/seat.spec.js`, `e2e/season.spec.js`, `e2e/board-null.spec.js`, `e2e/tablet.spec.js`, `e2e/heartbeat.spec.js`, then `contract` `contract/reload.spec.js`. All green. Remove `e2e`.
- (once) Hermeticity on a fresh `ocr-5-1b-f2`: `SeatLate`, `SeasonActivation`, `SeasonReload`, `Production`, `World`, one per call, forward, then in reverse. All green. Remove `f2`.
- (once, last, with no `ocr-*` stack up) One call each: `bash tests/ci/content-guide.test.sh`, `bash tests/ci/web.test.sh`, `bash ci/gate.sh paths`, `bash ci/local-paths.sh`, then `bash ci/gate.sh shell`. Expect `rc=0` and `PASS`.
- Record one `mutation: <change> → <red test>` line per AC here. Planned:
  - AC1/AC2: a verb added to `XData Vocabulary` → `content-guide.test.sh` red.
  - AC3: the log call removed → `SeatLate.TestAnAnalysisLeftCreatedAcrossAResetIsGone` red.
  - AC4: the log written on every wait → `TestASettleWaitThatEndsPartwayIsNotLogged` red.
  - AC5: the second `DeleteGameAnalyses` (Reset `Execute`) removed → `TestALateAnalysisIsDeletedByTheSecondDeletion` red.
  - AC6: `ListAllRecords` stopping after page 0 → the `SeasonActivation` test red.
  - AC7: the `running production updated` push removed from `EnsureProductionItems` → `Production.TestADriftedItemIsReconciled` red; and `RunningSettled` made to answer 0 → the same test red at its readiness assertion.
  - AC8: the `OnBeforeOneTest` restore removed → `TestABrokenFixtureIsRepairedBeforeTheNextTest` red.
  - AC9: HEAD's `engineHash` → `ci/gate.sh content` FAIL.

## Auto Run Result

Status: ready-for-dev
Blocking condition: none

Planned only (halt after planning). Rulings for the lead at spec validation: R1 (the content guide's public text), R2 (the `settle-wait-expired` row's text), R3 (the proposed AD-17 settle-ceiling sentence; the spine is not edited), R4 (stricter guarantees: `ListRecords` above 1000 and `EnsureProductionItems`' unreadable state), and R5 (more tolerant tests: the readiness wait in `Production`, the fixture repair in `SeasonReload`). Plan-stage probes ran on `ocr-5-1b-p1` only, which this run started and removed. DW-186 was not reproduced (CLI reload rc 0, then `SeasonReload` 12/12). The DW-178 late window and the partway wait were measured as deterministic (201 in 6 ms, settled in 0.95 s), and the data API answers `POST issues` with 404. No split.
