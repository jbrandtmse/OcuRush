---
title: "Story 5.1b: The content guide and the reset's settle wait"
type: 'feature'
created: '2026-12-09'
status: 'done'
baseline_revision: 'c3deb4480be870a64d857ad0720ea71b5f5dc58f'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: ['multiple-goals', 'oversized']
owned_ledger: ['DW-177', 'DW-178', 'DW-185', 'DW-186']
deferred:
  - summary: >-
      The new error paths of EnsureProductionItems (state unreadable; the product answers 0 with a status-text reason) have no test, because a deterministic fault needs a held runtime lock or a double of Ens.Director.
    evidence: |-
      Deleting the two ThrowStatus branches leaves every Production test green (all pin the success path). A fault double of the product's director would settle it.
    location: >-
      src/OcuRush/Product/Production.cls (EnsureProductionItems)
    severity: medium
  - summary: >-
      TestASettleWaitThatEndsPartwayIsNotLogged cannot show that the wait loop ran when the reset's earlier steps take longer than the analysis (about 0.95 s) to settle.
    evidence: |-
      Measured: the whole new game took 1.05 s with the analysis, so the loop did run on the build host; the assertions (no row, 0 analyses, starting fingerprint) pass either way. A Reset double that records the unsettled count on entry to SettleAnalyses would settle it.
    location: >-
      src/OcuRush/Test/SeatLate.cls (TestASettleWaitThatEndsPartwayIsNotLogged)
    severity: medium (unverified)
  - summary: >-
      Reset.DeleteIssues and ResetLateDouble.StartOnAGameIssue still list the issues with a 1000-row page that ListRecords refuses when it is full, so a product that holds 1000 issues or more fails the reset.
    evidence: |-
      Pre-existing behavior; the game raises a handful of issues, so it is not reachable today. ListAllRecords is the fix when a game can hold that many.
    location: >-
      src/OcuRush/Engine/Reset.cls (DeleteIssues)
    severity: low
  - summary: >-
      EnsureProductionItems applies saved changes only while the production is Running; a Suspended or Troubled production gets the saved change and no update, and no line says so.
    evidence: |-
      Pre-existing (the old code also read only the running state); AC7 names a production that is updating or whose lock is held, which are covered.
    location: >-
      src/OcuRush/Product/Production.cls (EnsureProductionItems)
    severity: low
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

### Review Findings

Code review 2026-12-10 (layers: Blind Hunter, Edge Case Hunter, Verification Gap, Acceptance Auditor): 63 raw rows, 25 entries (high 1, medium 6, low 18), 12 rejected.

- [x] [Review][Decision] (medium) The guide leaves out what a writer needs beyond R1's sections: what each slot holds, an example `season.json` and the JSON types, the weather sample's format, which scene a matching event becomes and what fails a play-through, how to start the gate's stack, and the reload paths in full. More text is public text beyond the ruled texts, so this is escalated to the owner as DW-187.
- [x] [Review][Patch] (high, Public text, R1) The guide said things the code does not do: `price` "of the lot's unit price" (the code uses unit cost); "a season with no entry makes no weather call" (in live mode a new game arms a forecast); "the slip rule decides each day" (only on the day the truck would land, and once); dot files "ignored" (only at the top of the season folder; a `.DS_Store` in `scenes/` is a fault, measured); "everything in the tables is read from the code" (the descriptions are not); "the text a player reads holds no digit"; "played on the season as it is now" (the hash covers the folder). The same price and weather sentences were fixed in the schema docs [docs/content-guide.md; src/OcuRush/Content/Effect.cls:20-24; src/OcuRush/Content/Design.cls:27]
- [x] [Review][Patch] (medium, R4, AC7) `EnsureProductionItems` misread `ProductionNeedsUpdate`. A lock failure's reason is an Ens status text without the `ERROR #` prefix (measured), and a dead job answers 1 (reference source: dead jobs leave the running count). So the reason branch updated after a lock failure, a stopped production or an internal error, and could report an update that did nothing. An answer of 0 with any reason is now the error R4 rules. It is read through a private seam, `NeedsUpdate`, that `ProductionReasonDouble` scripts, and a new test covers it [src/OcuRush/Product/Production.cls:75-92]
- [x] [Review][Patch] (medium, AC2) The guide test's limit check ran one way, by substring, and a property with only `MAXVAL` had no limit. Removing `MINVAL` from `Forecast.days` stayed green. Now the guide's limit phrase must equal the code's for every field, `MAXVAL` alone reads "at most n", and there are 3 negative checks [tests/ci/content-guide.test.sh fields_agree]
- [x] [Review][Patch] (medium, AC4) "The wait ends early" was not pinned: a wait that runs to its limit once it reads an unfinished analysis stayed green. `ResetSettleDouble` now times the engine's wait, and the test asserts it ended under `ANALYSISWAIT` [src/OcuRush/Test/ResetSettleDouble.cls; src/OcuRush/Test/SeatLate.cls]
- [x] [Review][Patch] (medium, AC2) The guide test's list of objects was a hard-coded copy, so a new schema class would have no table and no failure. Now every `%JSON.Adaptor` class of `src/OcuRush/Content` needs a field table or a place in the named weather-sample exclusion [tests/ci/content-guide.test.sh]
- [x] [Review][Patch] (low) The `EnsureProductionItems` doc still read "running production updated" as "differed from the saved one", and claimed "never skipped without a word", which holds only while the production runs [src/OcuRush/Product/Production.cls:20-28]
- [x] [Review][Patch] (low) Numbers the guide gives twice were compared once ("Each scene has 2 or 3 options", "the loader holds it to 512"), and one sentence was repeated only to match the regex [tests/ci/content-guide.test.sh numbers_agree; docs/content-guide.md]
- [x] [Review][Patch] (low) There was no breaking copy for `SAMPLEHOURS`, the weather address, `OCR_CONTENT_DIR`, the guide's later verbs or the script's timeout default, although the header claimed one for each comparison [tests/ci/content-guide.test.sh]
- [x] [Review][Patch] (low) "A guide with no table under a heading" ran on a missing file [tests/ci/content-guide.test.sh]
- [x] [Review][Patch] (low) The expired row's seconds to one decimal were not pinned [src/OcuRush/Test/SeatLate.cls:74]
- [x] [Review][Patch] (low) The seconds and the count cut from the row's text went into the assertion words unchecked, so a drifted text would be printed [src/OcuRush/Test/SeatLate.cls:74-75]
- [x] [Review][Patch] (low) `TestABrokenFixtureIsRepairedBeforeTheNextTest` calls `OnBeforeOneTest` again, which moves the log marks, so its call-log and engine-log rows outlived it [src/OcuRush/Test/SeasonReload.cls:428]
- [x] [Review][Patch] (low) `%UnitTest.Manager` never reaches the `Baseline ""` branch of `OnAfterOneTest`: it calls the after-hook only after a successful before-hook, which always sets `Baseline`. The docs said "a test that never started" [src/OcuRush/Test/SeasonReload.cls:81,437]
- [x] [Review][Patch] (low) The before-hook's repair was silent. It now logs a message, so a fixture broken outside a test stays visible [src/OcuRush/Test/SeasonReload.cls:72]
- [x] [Review][Patch] (low) The `OnBeforeOneTest` doc said it stops a test only when the fixture is still broken, but it also stops on the reload's error [src/OcuRush/Test/SeasonReload.cls:63]
- [x] [Review][Patch] (low) The words of `TestADriftedItemIsReconciled` said the production "was behind"; the line now means the update ran [src/OcuRush/Test/Production.cls:162]
- [x] [Review][Patch] (low) The `Test.Production` class doc said no running host is restarted outside the scene-item tests, but QA's test ends a Queue Issue Analysis job [src/OcuRush/Test/Production.cls:1-8]
- [x] [Review][Patch] (low) QA's mutation line said a production behind with nothing saved was not pinned, but `TestAnOutOfDateRunningProductionIsUpdated` pins it [## Verification]
- [x] [Review][Patch] (low) `ProductMemberMap` lacked the new `STATERUNNING` (and now `NeedsUpdate`) [src/OcuRush/Test/ProductMemberMap.cls:46-47]
- [x] [Review][Patch] (low) `CheckListedConfiguration("after the repair")` gave no change count, which the task asked for [src/OcuRush/Test/Production.cls:167]
- [x] [Review][Defer] (medium) The gate's season hash leaves out `content/weather/` and `content/art-ids.json` [ci/gate.sh; AD-7] — deferred: pre-existing AD-7 scope, escalated as DW-188
- [x] [Review][Defer] (low) A new art id needs a drawing and a catalog entry, and the guide does not say so [content/art-ids.json] — deferred: same root cause as DW-176 (occurrence)
- [x] [Review][Defer] (low) `Reset.DeleteIssues` lists the issues in one 1000-row page [src/OcuRush/Engine/Reset.cls:459] — deferred: pre-existing, DW-106 (occurrence)
- [x] [Review][Defer] (low) A Suspended or Troubled production gets the saved change, but no update and no line [src/OcuRush/Product/Production.cls:82] — deferred: pre-existing, DW-189 (wontfix-accepted)

Rejected:
- (low) `ListAllRecords` takes a `maxPages` of 0 or less without a guard: no caller passes one, and a guard adds a branch.
- (low) Rows inserted while `ListAllRecords` pages can repeat or be skipped: its callers read quiet tables.
- (low) A data API page cap below 1000 would end the read early: the cap is measured at 1000.
- (low) `UnsettledAnalysisCount` also counts analyses that are not the game's: the count is pre-existing, and the instance holds only the game's analyses.
- (low) A fixture that cannot be restored costs one reload per later test: this happens only in a broken state, and each test is refused with its status.
- (low) The late-analysis test does not wait 15 s for an analysis to be saved again: AC5 is the state when the reset ends, and the 15 s window is `TestAnAnalysisLeftCreatedAcrossAResetIsGone`'s.
- (false) Two tables under one heading would be compared as data: the second header row is compared and fails loudly.
- (low) `ResetSettleDouble`'s "a host of any speed": its parenthetical names the one-second settle, and a slower settle fails loudly with a row.
- (low) The new `SeasonActivation` test reads 1667 Delivered trucks it did not create: they are the installed kit's day-0 rows, which every game test's reset puts back; a red names the count, and the class's other tests read the kit the same way.
- (false) The guide's 43 s matches no run: the plan measured 42.6 s on a fresh stack.
- (low) R4's "the same line in every case the tests pin": the behavior is as ruled, and the fix would edit the spec.
- (low) `install-test.sh` expects an empty engine log after the install: an expired wait in the install's last new game would write a true failure row, and none has been seen.

## Spec Change Log

- 2026-12-10 (lead, spec validation): R1, R2, R4, R5 kept (vetoes U-118, U-119, U-120); R3 parked (U-121). See `### Lead rulings`.

## Review Triage Log

### 2026-12-10 - Review pass
- verdicts: 39 findings - high 0, medium 11, low 23, false 4, maybe-false 1
- findings:
  - `[medium]` `[patch]` Blind: a dead-job reason (answer 0, reason set) made EnsureProductionItems and RunningSettled misread "could not say" - verified in the product's `ProductionNeedsUpdate`: a died job sets a reason with answer 0, a lock or read failure sets a status text; fixed: an error only for a status-text reason, any other reason is updated like a difference (all Production classes and the batch green after).
  - `[low]` `[reject]` Blind: STATERUNNING is a hand-copied constant - the parameter's doc names the product's macro and value, one line, no drift path in this product image.
  - `[low]` `[defer]` Blind: DeleteIssues and the double still list issues with a 1000-row page - pre-existing, unreachable with the game's few issues; deferred (low).
  - `[low]` `[reject]` Blind: ListAllRecords can skip or repeat rows when the table changes while it pages - theoretical; its callers are test reads on a quiet table.
  - `[low]` `[reject]` Blind: ListRecords's pageIndex has a magic limit and no test - a sanity bound on a gateway argument, not reachable from a caller in the product.
  - `[medium]` `[defer]` Blind: no test for the new EnsureProductionItems error paths - needs a director double; deferred (medium).
  - `[low]` `[reject]` Blind: TestABrokenFixtureIsRepairedBeforeTheNextTest calls OnBeforeOneTest inside a running test - prescribed by the spec; the test passes in either order.
  - `[medium]` `[defer]` Blind: the partway test does not prove the wait ran - deferred (medium, unverified); the measured 1.05 s shows the loop ran.
  - `[medium]` `[patch]` Blind: the guide's overnight limit is 1000 in the field table and 512 in the prose - the table cell now says the loader holds it to 512 (the shell test still compares MAXLEN).
  - `[low]` `[patch]` Blind: the guide's reload text puts the measured 43 s beside the 30 s target - the guide now says the 43 s is the whole script with the play-through, and the 30 s target is `ActivateSeason` alone.
  - `[low]` `[patch]` Blind: the guide overclaims what its test guards - the sentence now says lists, tables and numbers.
  - `[low]` `[reject]` Blind: the limit check is a substring match - the guide is written by this repo; no drifting case is shown.
  - `[low]` `[reject]` Blind: the guide omits scene-writing content (what raises events, how effects score) - the spec lists the guide's sections; more content is a later story.
  - `[low]` `[reject]` Blind: class_fields reads single-line Property lines only - every schema class declares one per line; a split property would fail the test loudly, not silently.
  - `[medium]` `[patch]` Edge: a dead-job reason throws "could not say" - same root as the first Blind row; patched there.
  - `[medium]` `[patch]` Edge: saved changes are not applied when the needs-update read gives a reason - same fix: a changed item always runs the update unless the reason is a status text.
  - `[low]` `[defer]` Edge: a Suspended or Troubled production gets no update and no line - pre-existing; deferred (low).
  - `[low]` `[reject]` Edge: RunningSettled can wait out its timeout on a dead-job reason - bounded, fails and names what it waited for; by design.
  - `[low]` `[reject]` Edge: ListAllRecords short-page stop - the spec's rule, measured on the data API (a page past the end is `[]`).
  - `[medium]` `[defer]` Edge: the partway test timing - same root as the Blind row; deferred.
  - `[low]` `[patch]` Edge: the expired-row seconds assertion allowed only the limit plus 2 s - now the limit plus the gate's reset limit, as the reset assertion beside it.
  - `[low]` `[reject]` Edge: class_fields on a split Property - same as the Blind row.
  - `[low]` `[reject]` Edge: pageIndex is public - same as the Blind row.
  - `[low]` `[defer]` Edge: AC7 "never skips silently" and non-Running states - same root as the Suspended row; deferred.
  - `[false]` `[reject]` Edge: playthrough.json is not in the diff - regenerated on a fresh stack from the final engine files and `ci/gate.sh content` passes.
  - `[low]` `[patch]` Edge: the guide's 43 s beside the 30 s target - same as the Blind row.
  - `[medium]` `[defer]` Verification gap: the EnsureProductionItems error returns are unpinned - same root as the Blind row; deferred.
  - `[medium]` `[patch]` Verification gap: the OnAfterOneTest half of the fixture repair has no test - added TestAnAfterHookRepairsABrokenFixtureWhenTheTestNeverStarted (re-arms the hooks after its call, so the real after-hook still restores; 14 of 14 SeasonReload pass); mutation recorded.
  - `[medium]` `[defer]` Verification gap: the partway test does not prove the wait ran - same root; deferred.
  - `[false]` `[reject]` Verification gap: no mutation lines - recorded below, one for each AC.
  - `[false]` `[reject]` Verification gap: stale playthrough.json - regenerated.
  - `[low]` `[reject]` Verification gap: TestDriftedSettingIsCorrected reads the job ids once - unchanged by this story, green in 6 runs; the story's own two reads wait.
  - `[false]` `[reject]` Verification gap: the new SeasonActivation test relies on 1667 trucks and a clean state - the same reliance as its siblings, which fails loudly.
  - `[low]` `[reject]` Intent: the guide's prose rules are not tied to the loader by the test - spec-bound (lists, fields, limits and numbers are).
  - `[medium]` `[patch]` Intent: the quiet-reset matrix row has no test - added SeatLate.TestAQuietResetWritesNoSettleRow.
  - `[maybe-false]` `[defer]` Intent: the partway test has no "less than ANALYSISWAIT" assertion - a total under load can pass 3 s with the wait running; deferred with the partway row.
  - `[low]` `[reject]` Intent: the late-window test has no negative control - the mutation (second deletion removed) turns it red, recorded below.
  - `[low]` `[reject]` Intent: DW-177 changes more than the matrix names - ruled in R4 (stricter guarantee), kept.
  - `[low]` `[reject]` Intent: the restore's own error has no test - the hook returns the restore's status; a forced restore failure needs a double; covered by the first deferred row's shape.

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

- Implement-stage decisions (2026-12-10): `Test.Clock`'s `Allowed` list gained `Reset:SettleAnalyses`, `Production:RunningSettled` and the partway test (call timings, AD-19). `EnsureProductionItems` updates for a changed item or a non-status reason and errors only for a status-text reason (a lock or read failure). The `Verification` paths line named the home folder, so `ci/local-paths.sh` failed at HEAD; it now says "the working directory named in your brief". Unit total is 667: the plan's four tests plus `TestAnAfterHookRepairsABrokenFixtureWhenTheTestNeverStarted` and `TestAQuietResetWritesNoSettleRow` (review). One failure of `Scene.TestAStaleOrResettingRequestWritesNothing` (7 rows, not 6) on the first run at load 9.7 was green on the one rerun alone; it is a timing flake of a scene process during a reset, not seen again in 4 later runs of the engine's classes.

**Ledger (Rule 17):** DW-177 goes to AC7, DW-178 to AC3, AC4 and AC5 plus R3, DW-185 to AC6, and DW-186 to AC8.

**Consumed-by / Consumes (Rule 1/2):** `ListAllRecords` is consumed by `Test.World` (three reads) and `SeasonActivation`'s new test; no product caller reads past 1000 today. `RunningSettled` is consumed by `Test.Production`. The guide is read by the owner and Epic 6's content sessions. Consumes: `Content.Vocabulary`, `Loader`, `ci/content-reload.sh`, `Issues`, `Log`.

**Consumers of changed shared code (Rule 2):**
- `Reset.ClearIssues`/`DeleteIssues`/`SettleAnalyses`: every reset (new game, handover, installer, reload) and the tests `Reset`, `Advance`, `SeatLate`, `SeatHandover`, `ResetDouble`, `ResetWorkDouble` (both override `ClearIssues`; keep them green) and `EngineLog`.
- `ListRecords`: `World.Plan`, `Reset`, `Installer` and every gateway reader (all ask for at most 1000).
- `EnsureProductionItems`: `Installer` (install, activation, reload), `Production`, `SeatLate`, `Installer` tests and `install-test.sh`.
- `SeasonReload` hooks: that class only.

## Verification

Run from the repository root (the working directory named in your brief). First check that `git rev-parse --show-toplevel` equals it.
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

**Mutations (Rule 19), each applied to a class loaded into a throwaway stack, red observed, original restored byte-identical (`cmp`):**
- mutation: a verb added to `XData Vocabulary` (`Vocabulary.cls`) -> `content-guide.test.sh` red on "the guide's verbs, their event kinds and parameters are the vocabulary's" (AC1, AC2).
- mutation: the `Log.Failure` call removed from `SettleAnalyses` -> `SeatLate.TestAnAnalysisLeftCreatedAcrossAResetIsGone` red (AC3).
- mutation: the row written on every wait (`If tLeft` made `If 1`) -> `SeatLate.TestASettleWaitThatEndsPartwayIsNotLogged` red (AC4; `TestAQuietResetWritesNoSettleRow` goes red on the same change by its assertion, not run separately).
- mutation: the second `DeleteGameAnalyses` removed from `Reset.Execute` -> `SeatLate.TestALateAnalysisIsDeletedByTheSecondDeletion` red (AC5).
- mutation: `ListAllRecords` stopped after page 0 -> `SeasonActivation.TestListAllRecordsReadsEveryPageAndAPageAbove1000IsRefused` red (AC6).
- mutation: the `running production updated` push removed from `EnsureProductionItems` -> `Production.TestADriftedItemIsReconciled` red; `RunningSettled` made to answer 0 -> the same test red at its readiness assertion (AC7).
- mutation: the `OnBeforeOneTest` restore removed -> `SeasonReload.TestABrokenFixtureIsRepairedBeforeTheNextTest` red; the `OnAfterOneTest` condition put back to require `Baseline` -> `TestAnAfterHookRepairsABrokenFixtureWhenTheTestNeverStarted` red (AC8).
- mutation: `playthrough.json` as at HEAD (stale `engineHash`) -> `ci/gate.sh content` FAIL, then PASS with the regenerated report (AC9).

**QA stage (Rule 19; each mutation applied to a class loaded into the throwaway `ocr-5-1b-q1`, red observed, the original loaded again and `cmp`-identical to the tree; no file outside `src/OcuRush/Test/`, `tests/` and this section changed). Files added or changed by QA: `src/OcuRush/Test/ResetSettleDouble.cls` (new, QA), `src/OcuRush/Test/DatasetPageDouble.cls` (new, QA), `src/OcuRush/Test/DatasetPaging.cls` (new, QA, 6 tests), `src/OcuRush/Test/SeatLate.cls` (+1 test, QA), `src/OcuRush/Test/Production.cls` (+1 test, QA), `tests/ci/content-guide.test.sh` (+16 negative checks, QA). Unit total 675.**
- mutation: the wait loop of `Reset.SettleAnalyses` run zero times (`For tRound = 1:1:0`) → `SeatLate.TestAWaitThatEndsPartwayRanItsLoopUntilTheAnalysisSettled` red at "none was unfinished when the wait ended" (the build's `TestASettleWaitThatEndsPartwayIsNotLogged` stays green under it: the deferred AC4 gap, now pinned without a clock or a sleep) (QA).
- mutation: `ListAllRecords` ends after page 0 (`If tPageRows.%Size() < PAGEMAX` made `If 1`) → `DatasetPaging.TestEveryPageIsReadUntilAShortOneWithTheFilterOnEach`, `TestAnEmptyPageAfterAFullOneEndsTheRead` and `TestAReadErrorOnALaterPageIsReturnedWithNoRows` red (QA).
- mutation: a short page does not end the read (`If 0`) → `DatasetPaging.TestAShortFirstPageIsTheWholeRead` red (QA).
- mutation: the page index left out of the request (`&pageIndex=` dropped) → `DatasetPaging.TestEveryPageIsReadUntilAShortOneWithTheFilterOnEach` red (QA).
- mutation: the first read error ignored in `ListAllRecords` → `DatasetPaging.TestAReadErrorOnALaterPageIsReturnedWithNoRows` red (QA).
- mutation: the `maxPages` error replaced by returning the rows read → `DatasetPaging.TestAReadStillOnAFullPageAfterTheMostPagesIsAnError` red (QA).
- mutation: the refusal of `pageSize > PAGEMAX` removed (`If 0`) → `DatasetPaging.TestAPageAbove1000IsRefusedWithNoRequest` red (QA).
- mutation: the full-page error of `ListRecords` removed (`If 0`) → `DatasetPaging.TestAPageAbove1000IsRefusedWithNoRequest` red at its page of 1000 (QA).
- mutation: the running production updated only when something was saved (`If tChanged {` in `EnsureProductionItems`) → `Production.TestARunningProductionBehindTheSavedOneIsUpdatedWhenNothingIsSavedToChange` red (`TestAnOutOfDateRunningProductionIsUpdated` also goes red under it, observed in CR; the build's `TestADriftedItemIsReconciled` stays green) (QA).
- mutation: one member changed on the code side, in a scratch copy of the vocabulary, of a schema class, of the loader, of `Effect.cls` or of `ci/content-reload.sh` (an event kind removed, a day bound, a parameter range, a later slot removed, a property added, a required flag removed, a narrative field removed, the option count, the id prefix length, the overnight limit, the usage line, an exit code) → the 12 added code-side negative checks of `content-guide.test.sh` ("an event kind removed from the vocabulary is found" and the 11 after the guide-side ones); each goes red when its scratch copy is made a plain copy (QA).
- mutation: the guide's side, 4 copies (an event kind renamed, a slot dropped, a later slot row deleted, an art id row deleted) → the matching added negative checks of `content-guide.test.sh` (QA).
- QA verified the build's own lines by repeating them on `ocr-5-1b-q1`: the `Log.Failure` call removed and written twice → `SeatLate.TestAnAnalysisLeftCreatedAcrossAResetIsGone` red; the row written on every wait → `TestASettleWaitThatEndsPartwayIsNotLogged` and `TestAQuietResetWritesNoSettleRow` red; the second `DeleteGameAnalyses` removed → `TestALateAnalysisIsDeletedByTheSecondDeletion` red; `ListAllRecords` ends after page 0 → `SeasonActivation.TestListAllRecordsReadsEveryPageAndAPageAbove1000IsRefused` red; one `World` read made `ListRecords` of 2000 → `World.TestLandingATruckNotInTransitWritesNothing` red; the `running production updated` push removed and `RunningSettled` made to answer 0 → `Production.TestADriftedItemIsReconciled` red; the `OnBeforeOneTest` restore removed → `SeasonReload.TestABrokenFixtureIsRepairedBeforeTheNextTest` red, and the `OnAfterOneTest` condition put back to require `Baseline` → `TestAnAfterHookRepairsABrokenFixtureWhenTheTestNeverStarted` red (QA).
- AC2 sweep (QA, scratch trees, nothing committed): 192 single-member changes, one at a time, in every list the guide names, on both sides (kinds, moods, conditions with kinds and day bounds, slots, verbs with kinds and parameters, parameter ranges, later verbs, later slots, art ids, the 15 field tables with a row deleted, added or a required flag flipped, the limits, the text-field table, the option count, prefix length, sample hours, weather address, overnight limit, the example, the usage line, the timeout default and the exit codes, and the same members in the code) → `content-guide.test.sh` red every time.

**Code review (Rule 19; each mutation applied to a class loaded into the throwaway `ocr-5-1b-c-unit`, red observed, the tree's class loaded again, the tree file unchanged; the shell mutations on the working file, restored `cmp`-identical):**
- mutation: the build's reason check put back in `EnsureProductionItems` (an error only for a reason that starts `ERROR #`, an update for any other reason) → `Production.TestAProductionThatCannotSayWhetherItIsBehindIsAnErrorAndIsNotUpdated` red (AC7, R4) (CR).
- mutation: `SettleAnalyses` quits its loop only on a zero first read, so once it sees an unfinished analysis it waits out its limit → `SeatLate.TestAWaitThatEndsPartwayRanItsLoopUntilTheAnalysisSettled` red at its new timing assertion only (the wait took 3.07 s; 0.72 s unmutated) (AC4) (CR).
- mutation: the row's seconds written unformatted (`$FNumber` dropped) → `SeatLate.TestAnAnalysisLeftCreatedAcrossAResetIsGone` red at its one-decimal assertion (AC3) (CR).
- mutation: `content-guide.test.sh`'s limit check put back to a one-way substring match, `objects_listed` made to find nothing, and the option count read from one sentence → 5 of its 11 added negative checks red (55 passed, 5 failed) (AC1, AC2) (CR).
- Hermeticity (CR): at HEAD, `SeasonReload.TestABrokenFixtureIsRepairedBeforeTheNextTest` left 13 call-log rows beyond the 7 every test of the class leaves through its class hooks; with the log marks put back after its own call of `OnBeforeOneTest`, it leaves none beyond them.
- Run record (CR, final tree): content gate on a fresh `ocr-5-1b-g-cg`: `PASS fixture-3day`, new `engineHash`, maxima 2.526 / 0.335 / 0.428 s against the targets 2 / 0.5 / 1 s and the limits 4 / 1 / 2 s, at host load 9.9. Then, one class per call on a fresh `ocr-5-1b-f-unit` built after that report: `SeasonReload` 14, `SeasonActivation` 18, `SeatLate` 6, `Production` 12, `ProductMemberMap` 2, `World` 18, `Clock` 3, `Reset` 28, `Scene` 12 and `DatasetPaging` 6, all passed; batch 3 51 of 51; `ResetLateDouble` declares no test (a double; the runner exits 1 with no test to run). Declared unit total 676 (675 plus the review's production test). `content-guide.test.sh` 60 of 60, under bash 3.2, with no temporary file left. With no stack up: `ci/gate.sh paths` PASS, `ci/local-paths.sh` rc 0, `ci/gate.sh content` PASS.
- Not pinned (reason): the two error returns of `EnsureProductionItems` (the production's state unreadable; a status-text reason) need the product's runtime lock held by another process, and a test class may not name the product's globals (`Boundary`) or add a gateway member (no non-test source in QA); a dead job gives an update, not an error, and is pinned above. The restore's own error status in `SeasonReload` needs a double of that test class, which would run every inherited test.

**Run record (final tree; the engine files did not change after the content gate):** unit gate in the batches, single classes and 6 per-method runs of Story 4.2's list plus `SeasonReload` and `ReloadGuards`: declared total 665 at the first full pass (667 with the two review tests), all passed; the first pass had one red, `Clock` (the allow list, fixed), and one flake, `Scene` (rerun green). `Production` alone 3 times (10 of 10 each) and batch 3 twice (49 of 49) on the fresh `ocr-5-1b-u1`. DW-186 sequence on a fresh `ocr-5-1b-u1`: reload exit 0 in 59 s on a loaded host, faulty content (`OCR_CONTENT_DIR`, a digit in a recommendation) exit 1 (reached the instance), `SeasonReload` 13 of 13 before and after. Content gate on a fresh `ocr-5-1b-cg`: `PASS fixture-3day`, maxima 2.494 / 0.340 / 0.466 s against the targets 2 / 0.5 / 1 s (the first is 0.494 s over its target on a host at load 9.5, within its limit of 4 s) and the limits 4 / 1 / 2 s; the guide's reload command then exited 0 in 42 s after the gate's seat was cleared (the gate leaves its seat held for the idle time); `ci/gate.sh content` `PASS content`. Browser `frame` 29, `motion` 5, `phases` 67, `seat` 3, `season` 1, `board-null` 1, `tablet` 1, `heartbeat` 1 and contract `reload` 3, all green on `ocr-5-1b-e2e`. Hermeticity on `ocr-5-1b-f2`: `SeatLate`, `SeasonActivation`, `SeasonReload`, `Production`, `World` green forward and in reverse. Measured on `ocr-5-1b-u1`: expired wait row 3.1 s with 2 unfinished, the `POST /game` 3.30 s; partway wait whole new game 1.05 s; `ListAllRecords` 1667 rows with 1667 uids in 2 pages. Process lapses: in the unit loop two single-class calls were chained in one command and two classes were sent in one message (batches 5 and 6); all passed, and both were run again alone, green.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** The content guide (`docs/content-guide.md`) and its shell test (`tests/ci/content-guide.test.sh`, 32 checks, 15 of them negative) are written. `Reset.SettleAnalyses` times its wait and writes one `settle-wait-expired` failure row when the wait runs out; `ClearIssues` is split so `DeleteIssues` can be overridden; three settle tests plus a quiet-reset test pin the row, the early end and the late window. `Dataset.ListRecords` refuses a page above 1000, `ListAllRecords` pages, and the three `World` reads use it. `EnsureProductionItems` reads the state through `GetProductionStatus`, errors on an unreadable state or a status-text reason and reports the update whenever it ran; `RunningSettled` and the test's two waits replace the single reads. `SeasonReload` has one `RestoreFixture` used by both hooks. `playthrough.json` carries the new `engineHash`.

**Files changed.**
- `docs/content-guide.md` (new): the guide; `tests/ci/content-guide.test.sh` (new): guide against code.
- `src/OcuRush/Engine/Reset.cls`, `Engine/Log.cls`: the expired-wait row, the `DeleteIssues` step, docs.
- `src/OcuRush/Product/Dataset.cls`: `PAGEMAX`, the refusal, `ListAllRecords`, the page index. `Product/Production.cls`: reliable state read, `RunningSettled`.
- `src/OcuRush/Test/ResetLateDouble.cls` (new), `SeatLate.cls`, `SeasonActivation.cls`, `World.cls`, `Production.cls`, `SeasonReload.cls`, `ProductMemberMap.cls` (82 methods), `Clock.cls` (allow list: three call timings).
- `content/fixture-3day/playthrough.json`: regenerated.

**Review.** 39 findings from 4 layers: patches applied 10 rows (the dead-job reason read, found by two layers, the guide's overnight limit, timing sentence and test claim, the expired-row seconds bound, the after-hook test, the quiet-reset test), deferred 9 rows in 4 entries (see `deferred:`), rejected 20 rows, 4 of them false (each with its reason in the Review Triage Log). Follow-up review recommended: false (no high patched, patched mediums are the dead-job read and the two added tests, each re-run green).

**Verification.** See the mutation lines and the run record under `## Verification`: unit total 667 (665 expected plus 2 review tests), all passed; content gate PASS with the maxima above; `ci/gate.sh shell` PASS, `paths` PASS, `content` PASS; `local-paths.sh` rc 0; browser and contract regressions green; hermeticity forward and reverse green.

**Residual risks.** The partway test cannot prove the wait loop ran on a host slower than the analysis; the new `EnsureProductionItems` error returns are unpinned by a test; the advance maximum of the content gate was 0.494 s over its 2 s target on a host at load 9.5 (within the 4 s limit). Once `ci/stack.sh up` failed twice with "all predefined address pools have been fully subnetted" (other projects' networks) and worked after a wait; no stack of this run was left up.
