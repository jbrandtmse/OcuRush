---
title: 'Story 2.2: Season activation and the generator''s kit passthrough'
type: 'feature'
created: '2026-12-03'
status: 'done'
baseline_revision: '1887dbb8e0a69838c9f81efa3b5de2fb2dc842b7'
baseline_commit: '1887dbb8e0a69838c9f81efa3b5de2fb2dc842b7'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** No season can be made active yet. The engine needs one way to turn a season folder into the product's data: a deterministic generator that keeps every kit row and adds only the season's designed rows, and an activation that loads them. Two facts block a naive build. First, the product's loader only inserts, and a second load of every kit row takes many minutes (DW-7). Second, a kit table that holds more rows than the manifest reads `partial`, so a repeat install stops (DW-29).

**Approach:**
- Add `OcuRush.Season.Generator` (Embedded Python, standard library only). It writes the complete dataset: every kit file as the product's loader reads it, kit rows byte for byte, plus the designed rows with the season's prefix. It also writes an additions folder with the generated rows only.
- Add `Installer.ActivateSeason(id)`: load the content, generate, load only the generated rows with the product's loader, check counts, rebuild the product cubes, and keep the accepted copy in `OcuRush.Season.Active`.
- The kit check counts kit rows only. The installer gets a step that activates the profile's season.
- A day-0 test reads the inventory figures through the product's data API and compares them with a reference computed from the kit's file.

## Boundaries & Constraints

**Always:**
- `Installer.ActivateSeason(id As %String, contentDir As %String = "") As %Status` is the one way to make a season active (AD-4). An empty `contentDir` means `Config.Root() _ "content/"`. It writes plain progress lines, like the install steps. Its steps, in order:
  1. Load the content with `Loader.Load`. On any fault, stop and name each fault's file, path and message.
  2. The kit must be `loaded` (`Kit.State`). Otherwise stop.
  3. Generate into `Kit.WorkDir() _ "season/" _ id _ "/"`.
  4. Decide the load, using the rule in Design Notes.
  5. Load the `additions/` folder with `Dataset.LoadKit`, using only the loaders of files that hold generated rows.
  6. Check counts: kit rows equal the manifest, and the season's rows equal the generated rows, table by table.
  7. Rebuild the product cubes with `Installer.BuildProductCubes`, unless this dataset was already recorded as active.
  8. Keep the accepted copy and the record (`Season.Active.Keep`).
  9. Print one `Season:` line (Design Notes).
- The generator reads no clock and no unseeded randomness. It takes its design only as JSON exported from the loader's accepted copy (`season.design.%JSONExportToString`). Given the same kit files, design and file list, it writes byte-identical files. Generated uids are `<idPrefix>-<code>-<nnn>`. It refuses an `idPrefix` that any kit uid starts with (`<prefix>-`), and a design id that is not in the kit. In both cases it writes nothing.
- Kit rows are every row whose `uid` does not start with `OCR-` (AD-5) or with the active season's `<prefix>-`. `Kit.State`, `Kit.CheckCounts` and `Kit.Report` count kit rows only.
- Generated files live only under the instance's manager directory, inside the container. They are never copied to the repository (`.gitignore` already excludes `*.csv`).
- Product access goes through `OcuRush.Product.*` (AD-1): the counts through `Dataset.KitTableCounts` (c), the load through `Dataset.LoadKit` (c), and the inventory read through documented REST. No other class runs SQL on `SC_Data`, test classes included.
- A refused activation changes nothing: no rows, no record, no copy.

**Never:**
- No second load of rows the instance already holds. No deletion of product rows: replacing a loaded season's rows is for `ReloadSeason` (Story 5.1).
- No KPI definitions and no snapshot in this story. Both are moved for the lead's ruling (Design Notes).
- No change to `irislib/`, `irissys/`, `_bmad/`, `.claude/`, `CLAUDE.md`, the spine or `epics.md`. Spine and epics edits are the lead's (Design Notes).
- No use of the dev slot for anything that creates state, and no other IRIS instance. Tests run on `ocr-2-2-*` stacks.
- The literal `"season.json"` appears in no class outside the loader (the `ContentReaders` test flags it).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| First activation | Installed kit, no season active, `ActivateSeason("fixture-3day")` (the install step) | `$$$OK`. The only generated row is `FX-DP-001` in `SC_Data.DemandPlan` (kit rows 38, season rows 1). Record: id `fixture-3day`, prefix `FX`, the dataset hash. The accepted copy is kept and the product cubes are rebuilt. Line: `Season: fixture-3day active; loaded 1 generated row (SC_Data.DemandPlan 1) in <n.n> s; dataset <12 hex>`, with n ≤ 30 | No error expected |
| Same season again | Same content and kit | `$$$OK`; nothing is loaded, the cubes are not rebuilt, and the copy is kept again. Line: `Season: fixture-3day active; dataset <12 hex> already loaded`. All row counts unchanged | No error expected |
| Design changed | `fixture-3day` active; a content dir whose fixture forecast `quantity` is 61 | Error: the season's design changed and its rows are already loaded, so replacing them needs `ReloadSeason` or a fresh instance. Nothing changes | Refused before any load |
| Other season | `fixture-3day` active with rows; a content dir with season `other-season`, prefix `OT` | Error naming the active season. Nothing changes | Refused before any load |
| Faulty content | `ActivateSeason("no-such-season")` | Error naming `no-such-season/season.json $`. Nothing changes | Loader faults listed |
| Prefix collision | Design `idPrefix` `LOC` (kit uid `LOC-WARE-001`) | The generator refuses, names the prefix and one kit uid, and writes no file | — |
| Unknown kit id | Forecast `product` `PROD999` | The generator refuses and names `forecasts[0].product` | — |
| Game rows | An `OCR-` row in a kit table | `Kit.State` = `loaded` | — |

</intent-contract>

## Code Map

- **New** `src/OcuRush/Season/Generator.cls` -- `Generate(design As %String, kitDir As %String, outDir As %String, Output summary As %DynamicObject) As %Status`. It is an ObjectScript wrapper over one `[ Language = python ]` method, `Write(design, kitDir, outDir, files)`, which returns JSON text. `files` is the JSON array of load names from `KitManifest` (`loadAs`, else `file`), in manifest order. The wrapper turns `{"error": ...}` into a status. The Python method:
  - reads each kit file as bytes and parses the header and first column with `csv`;
  - validates;
  - writes `outDir/dataset/<name>` (the kit bytes, a CRLF added if the file lacks a final one, then the generated rows);
  - writes `outDir/additions/<name>` (the kit header line, then the generated rows) only for files with generated rows. Every other kit-named file in `additions/` is removed;
  - returns `{"files": [{"file", "kitRows", "generatedRows", "sha256"}], "dataset": <sha256>}`.
  Rows are written with `csv.writer(..., lineterminator="\r\n")`. `dataset` is the SHA-256 over each file's `name\n<sha256>\n`, in `files` order.
- **New** `src/OcuRush/Season/Active.cls` -- the active season, in `^OcuRush.Season` (outside `Store`, so reset keeps it). The layout:
  - `("id")`, `("prefix")`, `("dataset")`;
  - `("generated", <table>)` = count;
  - `("season")` = the season's `%JSONExportToString`;
  - `("scene", n)` = each scene's JSON, in declared order.

  Methods:
  - `Keep(season, dataset, ByRef generated)`;
  - `Id()`, `Prefix()`, `Dataset()`;
  - `Copy(Output season) As %Status`, which rebuilds the `Content.Season` object with `sceneObjects` by `%JSONImport`;
  - `Report()`, which writes `season <id> <prefix> <dataset>`, then `generated <table> <count>` for each table with season rows. The counts come from `Dataset.KitTableCounts`, and the line shape follows `Kit.Report`.
- `git rm src/OcuRush/Season/.gitkeep`.
- **New** `src/OcuRush/Content/Forecast.cls` -- a designed demand-plan row (Schema in Design Notes). `src/OcuRush/Content/Design.cls` gains `Property forecasts As list Of OcuRush.Content.Forecast;` (optional).
- `src/OcuRush/Content/Loader.cls` `CheckSeason` (lines 426-490, beside the `dayZero` and `idPrefix` checks) -- each `design.forecasts[i].start` is a real ISO date later than `dayZero`. Otherwise one fault at `$.design.forecasts[<i>].start`. The generic walk already checks the shape.
- `content/fixture-3day/season.json` -- `"design": {"seed": 1214, "idPrefix": "FX", "forecasts": [{"product": "PROD001", "location": "LOC-WARE-001", "start": "2027-02-01", "days": 7, "quantity": 60}]}`.
- `src/OcuRush/Install/Installer.cls`:
  - add `ActivateSeason`, as in Boundaries.
  - add `StepActivateSeason(root, profile)`, the same shape as `StepWebApps`, using `StepError`.
  - add `Parameter SEASONS = "local:fixture-3day,demo:fixture-3day,test:fixture-3day";`.
  - append `StepActivateSeason` to `STEPS` after `StepWebApps`.
  - `LoadKitFrom` is unchanged, since `State` now counts kit rows.
- `src/OcuRush/Product/Dataset.cls`:
  - `KitTableCounts(tables, Output counts, exclude As %List = "", only As %String = "")` gains a `WHERE` with `%STARTSWITH` parameters. `exclude` lists uid prefixes to leave out; `only` counts only uids with that prefix. The doc keeps letter (c).
  - **new** `ListRecords(apiName As %String, Output rows As %DynamicArray, pageSize As %Integer = 1000) As %Status`. It sends `GET /api/SC/scdata/v1/<apiName>?pageSize=<pageSize>` through `..Rest`. Documented REST needs no letter. It returns an error when the answer holds `pageSize` rows, because there may be more. `apiName` matches `1.L`.
- `src/OcuRush/Install/Kit.cls` -- `State`, `CheckCounts` and `Report` call `KitTableCounts` with `exclude` = `OCR-` plus `Season.Active.Prefix() _ "-"` when one is set (a private helper `KitPrefixes()`). `Classify` is unchanged.
- **New** `src/OcuRush/Test/Generator.cls` and **new** `src/OcuRush/Test/SeasonActivation.cls` -- both `Extends OcuRush.Test.ScratchCase` (tests in Tasks).
- `src/OcuRush/Test/ContentLoader.cls`, `src/OcuRush/Test/Installer.cls` (`TestStepOrder`), `ci/install-test.sh` -- extended (Tasks).
- Read-only context:
  - `Kit.LoadDir()` holds the 17 files as the loader reads them (`bom.csv` fixed).
  - `Kit.KitDir()` holds the raw kit.
  - `Kit.WorkDir()` is `<mgr>/ocurush/`.
  - `Boundary`: SQL on `SC_Data` outside `Product` is a finding. Use `ClassNames()`, `StripComments()`, `Text()` and `OtherMembers()`.
  - `ContentReaders` flags `json.load(`, `%FromJSONFile(` and the content file names.
  - `ScratchCase`: `NewDir`, `MarkCallLog`, `DeleteRows`, `CallText`, `DATAPATH`.
  - `ci/unit-test.sh` counts `^Method Test`.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Content/Forecast.cls`, `Design.cls`, `Loader.cls`, `content/fixture-3day/season.json` -- add the forecast schema, its start check and the fixture forecast -- the generator's first design element.
- `src/OcuRush/Season/Generator.cls` -- implement it as in the Code Map, with the validations in Boundaries -- the deterministic passthrough.
- `src/OcuRush/Product/Dataset.cls`, `src/OcuRush/Install/Kit.cls` -- add the `exclude`/`only` counting, `ListRecords` and kit-rows-only `State`, `CheckCounts` and `Report` -- DW-29.
- `src/OcuRush/Season/Active.cls`, `src/OcuRush/Install/Installer.cls` -- add `ActivateSeason`, the record and copy, `StepActivateSeason`, `SEASONS` and `STEPS`; `git rm src/OcuRush/Season/.gitkeep` -- activation and its install step.
- `src/OcuRush/Test/Generator.cls` -- tests. Each generates from `Kit.LoadDir()` into `NewDir()` folders, with the fixture's design taken from `Active.Copy`:
  - `TestKeepsEveryKitRowAndAddsTheDesignedRows`: there are 17 dataset files, and each starts with its kit file's bytes. `demandPlan.csv` ends with `FX-DP-001,PROD001,LOC-WARE-001,2027-02-01 09:00:00,7,60,Each` and CRLF. `additions/` holds only `demandPlan.csv`, with the header and that row. The summary agrees.
  - `TestSameInputsGiveByteIdenticalFiles`: two runs give equal SHA-256 for every file and an equal `dataset`.
  - `TestAChangedDesignFieldChangesTheFiles`: `quantity` 61 changes `demandPlan.csv` only. `idPrefix` `FY` gives `FY-DP-001`.
  - `TestRefusesAPrefixAKitIdStartsWith` (`LOC`) and `TestRefusesAnIdNotInTheKit` (`PROD999`, then `location` `LOC-NONE`): the message names the field, and both folders stay empty.
  - `TestReadsNoClock`: the comment-stripped methods of `OcuRush.Season.Generator` hold none of `datetime`, `time.`, `random`, `$Horolog`, `$ZHorolog`, `$ZTimeStamp`, `NOW(`, `GETDATE(`. The scan uses Boundary's helpers, as `ContentReaders` does. It also asserts that the scan read the `Write` method.
- `src/OcuRush/Test/SeasonActivation.cls` -- `OnBeforeAllTests` stops with a plain message unless `Active.Id()` = `fixture-3day`. Tests:
  - `TestTheFixtureIsActive`: the record. `Copy`'s JSON equals the JSON of a fresh `Loader.Load` copy. `KitTableCounts` `only "FX-"` gives `SC_Data.DemandPlan` 1 and 0 for every other table. `Kit.State()` = `loaded`.
  - `TestDayZeroEqualsTheKit`: see AC 3.
  - `TestActivatingAgainLoadsNothing` (`CallText`): the "already loaded" line. All-row counts and the record are unchanged.
  - `TestTheLoaderLeavesALoadedRowAsItIs` (DW-7): write a scratch folder whose `productInventory.csv` holds the header and the first data line of `Kit.LoadDir()`'s file, then call `Dataset.LoadKit(<folder>, ["LoadProductInventory"])`. Through `ListRecords("productinventories")`, that row's `recordCreatedTime` and `lastUpdatedTime` and the count of 120 are the same before and after, so the row was rejected, neither replaced nor updated. The loader returns OK.
  - `TestGameRowsAreNotKitRows`: `POST` one row to `/api/SC/scdata/v1/productinventories` through `Gateway.Rest`. The body is the GET shape of a kit row (`siteLocationId`, `productId`, `quantity`, `quantityUom`, `expirationDate`) with `uid` `OCR-0-T-1`. Then `Kit.State()` = `loaded` and `Kit.CheckCounts()` is OK. The test removes the row with `DeleteRows` in the same test. (Inference: the POST takes that shape. The GET shape and `CreateProductInventory` are measured or present; confirm on `ocr-2-2-dev`.)
  - `TestRefusalsChangeNothing`: the Matrix rows Design changed, Other season and Faulty content. Scratch content dirs are written from `Active.Copy`'s JSON plus the test's own `art-ids` XData; no content file is read. The content file names live in that XData, because a literal `season.json` in method code trips `ContentReaders`. Each case leaves the all-row counts, the record and the copy unchanged. The Faulty content message names `no-such-season/`.
  - `TestRepeatLoadStepSaysLoaded`: `Installer.StepLoadKit` through `CallText` is OK, with "already loaded; nothing to do".
- `src/OcuRush/Test/ContentLoader.cls` -- `TestFixtureIsAccepted` asserts the fixture forecast. Add to the shape test's XData a forecast start on `dayZero`, a bad date and a `days` of 0, each with its `(file, path)`.
- `src/OcuRush/Test/Installer.cls` -- `TestStepOrder`: `StepActivateSeason` comes right after `StepWebApps`.
- `ci/install-test.sh` -- after the build:
  - the build log holds `Season: fixture-3day active; loaded 1 generated row (SC_Data.DemandPlan 1) in <n> s; dataset <12 hex>`, with n ≤ 30;
  - `Active.Report()` prints `season fixture-3day FX <64 hex>` and `generated SC_Data.DemandPlan 1` only;
  - the second run prints `Season: fixture-3day active; dataset <same 12 hex> already loaded`, and the `Active.Report()` output is unchanged;
  - the header comment says so.

**Acceptance Criteria:**
- AC 1: Given a clean build of the story's tree (`test` profile), when the install's last step runs, then it prints the First activation line, with n ≤ 30. `Active.Report()` shows `FX` and one `SC_Data.DemandPlan` row. `Kit.Report()` shows every table at its manifest count. Each product cube's latest build equals its table's count.
- AC 2: Given the same kit, design and file list, when the generator runs twice, then the files are byte-identical. A changed `quantity` or `idPrefix` changes them, and the generator's methods read no clock (`OcuRush.Test.Generator`).
- AC 3: Given the fixture active at day 0, when `TestDayZeroEqualsTheKit` reads `ListRecords("productinventories")` and computes in ObjectScript the units, the lots, the expired lots and units, the lots and units expiring within 21 days, and the next-expiring lot per item (day 0 is `Active.Copy`'s `dayZero`; the rules are in Design Notes), then these figures equal the reference that an Embedded Python method of the test computes from `Kit.KitDir()`'s `productInventory.csv`. The reference itself equals 122,783 units in 120 lots, 8 expired lots with 5,091 units, and 54 lots with 64,569 units within 21 days, for 16 items.
- AC 4 (Integration, DW-29): Given an installed instance with the fixture active, when `Installer.Run` runs again, then it prints `Kit: already loaded; nothing to do` and the Same season line. Every kit and season row count is unchanged (`ci/install-test.sh`).
- AC 5 (DW-7): Given a loaded kit row, when the product's loader loads it again, then it is rejected: its created and updated times and the table's count are unchanged (`TestTheLoaderLeavesALoadedRowAsItIs`).
- AC 6: Given the tree, when the gate suites `shell`, `unit` and `install` run, then each prints `PASS`. The unit total equals the declared count, and `Boundary` and `ContentReaders` report no finding.

### Review Findings

Code review 2026-12-03 (full mode; layers: blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor). Fields: severity; fix-risk; footprint; spec-status.

- [x] [Review][Defer] An install re-run cannot resume an activation that stopped after its rows loaded and before `Keep` [src/OcuRush/Install/Installer.cls:446] — deferred: escalated DW-51 (med; fix-risk high: the fix moves `Keep` before the cube rebuild, against step order 7-8, or adds a pending-prefix node to the ruled `^OcuRush.Season` layout; in-story; spec-bound). Measured on `ocr-2-2-cr`: with no record, `StepLoadKit` reads `partial` and stops before `StepActivateSeason`. Only a direct `ActivateSeason` call resumes. The Docker install runs `Run` in the image build, so a failure there leaves no instance; a manual `Run` or the IPM path (8.1) meets it.
- [x] [Review][Patch] Changing the active season's `idPrefix` skips the design-changed refusal, loads the new rows, then fails the count check and leaves the kit `partial` [src/OcuRush/Install/Installer.cls:329] (med; low; in-story; clear). Measured: `FY-DP-001` loaded, then `StepLoadKit` stopped. Fix: count the recorded prefix's rows whenever the id or the prefix differs; `TestRefusalsChangeNothing` gains the `FY` case.
- [x] [Review][Patch] `TestRefusalsChangeNothing` leaves `<mgr>/ocurush/season/other-season/` behind and the fixture's work folder holding a changed design [src/OcuRush/Test/SeasonActivation.cls:428] (med, Rule 19; low; in-story; clear)
- [x] [Review][Patch] `TestListRecordsRefusesAFullPageAndABadName` marks the call log again, so its two GET rows stay behind [src/OcuRush/Test/SeasonActivation.cls:365] (med, Rule 19; low; in-story; clear)
- [x] [Review][Patch] The activation line prints `00.4 s` below one second and `01.0 s` from 0.95 s: `$FNumber(.4,"",1)` is already `0.4` (measured), and `$ZHorolog` is read twice [src/OcuRush/Install/Installer.cls:371] (low; low; in-story; clear)
- [x] [Review][Patch] A season prefix that a kit uid starts with (`LOC`) is reported through `ActivateSeason` as a partial kit, not as the generator's prefix refusal [src/OcuRush/Install/Installer.cls:294] (low; low; in-story; clear). Fix: check the kit without the prefix first, and with it only when that reads `partial` (the resume).
- [x] [Review][Patch] The reload branch (record kept, the season's rows gone, `|| tLoad`) is untested: `If 'tRecorded {` survives every test [src/OcuRush/Install/Installer.cls:354] (low; low; in-story; clear)
- [x] [Review][Patch] `CheckSeasonCounts` never fails in any test: `Return $$$OK` survives [src/OcuRush/Install/Installer.cls:407] (low; low; in-story; clear)
- [x] [Review][Patch] `TestReadsNoClock` misses `$H`, `$ZH`, `$ZTS`, `NowUTC`, `TimeStamp(`, `import time`, `secrets`, `uuid` [src/OcuRush/Test/Generator.cls:16] (low; low; in-story; clear)
- [x] [Review][Patch] `^OcuRush.Season("generated")` is written by `Keep` and pinned by no test [src/OcuRush/Test/SeasonActivation.cls:160] (low; low; in-story; clear)
- [x] [Review][Patch] AC 4's pinning test `ci/install-test.sh` has no demonstrated mutation (the recorded line infers it) [spec ## Verification] (low, Rule 19 in-pass; low; in-story; clear)
- [x] [Review][Patch] AC 6 has no `mutation:` line [spec ## Verification] (low, Rule 19 in-pass; low; in-story; clear)
- [x] [Review][Patch] The `STEPS` doc comment omits the season step's place [src/OcuRush/Install/Installer.cls:11] (low; low; in-story; clear)
- [x] [Review][Patch] `TestAddsALineBreakAKitFileLacks` cuts two bytes from `products.csv` without checking they are CRLF [src/OcuRush/Test/Generator.cls:226] (low; low; in-story; clear)

**Rejected:**
- `low` No-forecast season prints "already loaded" on its first activation (blind, edge, verification) — `wontfix-theoretical`: no shipped season lacks designed rows, and the line is true (the dataset is the loaded kit); real if such a season ships, and a new line is unspecified public text.
- `low` "Design changed" message when the kit or load preparation changed the hash (blind) — `by-design`: the Matrix row prescribes the wording, and the kit is pinned by the SHA-256 manifest.
- `low` After an interrupted first activation, a same-prefix design edit is matched by count only and recorded over stale rows (edge, auditor) — `wontfix-theoretical`: the spec's rule "G = A: load nothing"; needs an interrupted activation (none on the Docker path) plus a design edit.
- `low` `EnsureLoadDir` does not re-hash the load folder (edge) — `wontfix-theoretical`: only `PrepareLoad` writes it, from the verified kit; real if anything else writes there.
- `low` Two `ActivateSeason` calls can overlap (edge) — `wontfix-theoretical`: it runs only inside the install today and the world lock does not exist yet; real when `ReloadSeason` (5.1) runs it on a live instance.
- `low` AC 5's mutation flips the test's expectation (verification) — `by-design`: the code under test is the product's loader, which cannot be mutated; AC 5 names exactly these observables (triaged before).
- `low` The new tests rely on the installed fixture and load folder (verification) — `by-design`: the spec's Verification makes the active fixture the environment's starting state.
- `false` Auto Run Result shows 142 tests (blind) — it reports the implement pass; QA's section records 147 (Rule 14).
- `false` `StepActivateSeason` ignores `root` (blind) — AD-15: root is stored in config and no class builds a path another way; `StepConfig` runs first.
- `false` `demandPlan.csv` header could differ (edge) — `Kit.Verify` checks every kit file against the committed SHA-256 manifest.
- `false` `Generate` accepts `OCR` (edge) — its only caller passes the loader's accepted copy, which refuses `OCR` (AD-4).
- `false` Prefix case mismatch between the generator and `%STARTSWITH` (edge, auditor) — measured: `%STARTSWITH` ignores case, but the kit's letter stems are `BOM`, `LOC` and `SUP`, all uppercase, which the generator's check catches.
- `false` Double encoding in `TestTheLoaderLeavesALoadedRowAsItIs` (edge) — measured: the header and first row of `productInventory.csv` are ASCII.
- `false` `Figures` throws on an empty expiry date (edge) — an error fails the test; no false green.
- `false` The kit check with `extraPrefix` hides a partial kit (lead's question; auditor) — the prefix only adds `NOT (uid %STARTSWITH ?)`, so counts can only fall; `CheckSeasonCounts` checks the manifest again before `Keep`.

## Spec Change Log

## Review Triage Log

### 2026-12-03 — Review pass
- verdicts: 25 findings — high 0, medium 4, low 18, false 1, maybe-false 2
- findings:
  - `[medium]` `patch` Blind/Edge: an activation that stopped after its rows loaded and before `Keep` cannot resume, because `Kit.State` reads the season's rows as extra kit rows (`partial`) and the "rows as generated, no record" branch is unreachable — verified at `Installer.ActivateSeason` (State check before Keep). Fix: `Kit.State(.detail, extraPrefix)` and `ActivateSeason` passes the activating prefix; `TestResumesAnActivationThatStoppedBeforeKeep` added.
  - `[medium]` `patch` Edge: after a refused count check the rows stay loaded with no record — same root cause as the row above; the re-run now resumes. Same fix.
  - `[low]` `reject` Blind: `Active.Keep` is not atomic (Kill then Set) — the window is a few global sets in one process; fixing adds a transaction. Not met in everyday use.
  - `[low]` `reject` Edge: `Active.Copy` raises on an incomplete record — same window as the Keep row; closed with it.
  - `[low]` `by-design` `reject` Blind: the generator adds CRLF to a kit file with no final line break — the spec's Code Map orders it ("a CRLF added if the file lacks a final one"); every kit file ends in CRLF, so no byte of kit data changes.
  - `[low]` `by-design` `reject` Blind: the loader accepts a forecast naming an id that is not in the kit; the generator refuses it later — spec: the generator validates against the kit, the loader has no kit knowledge (Matrix row "Unknown kit id").
  - `[false]` `reject` Blind: `NOT (uid %STARTSWITH ?)` drops NULL uids — every kit table's `uid` is its primary key (measured, Design Notes), so no row has a NULL `uid`.
  - `[low]` `reject` Blind: `ScratchCase.Bytes` reads at most 3,000,000 characters and ignores a link failure — the largest file is far below it, and `TestKeepsEveryKitRowAndAddsTheDesignedRows` checks the length against `GetFileSize`.
  - `[low]` `reject` Blind: the output folder is reused and not cleared — the folder is regenerated by every activation and `Generate` overwrites every dataset file; the stale-additions branch is now pinned (row below).
  - `[low]` `reject` Blind: `DATAPATH` is defined in both `Dataset` and `ScratchCase` — a test base class cannot extend `Dataset`, and the two never diverge in a way a test would miss.
  - `[maybe-false]` `reject` Blind: the 30 s window includes a second cube rebuild after `StepLoadKit` — the spec orders the rebuild into `ActivateSeason` (step 7) and the measured time is 5.7 s; it would need to pass 30 s to matter.
  - `[low]` `patch` Blind/Edge: `$FNumber` prints `.4` for under one second, which the install check's pattern would miss — fixed with a `0` prefix for values under 1.
  - `[medium]` `patch` Blind/Verification gap: branches of `ActivateSeason` untested (partly loaded season, resume) — `TestRefusesAPartlyLoadedSeason` and `TestResumesAnActivationThatStoppedBeforeKeep` added, mutations recorded. The first-load path stays covered by `ci/install-test.sh` (the instance has the fixture active, so a unit test cannot start from empty).
  - `[medium]` `patch` Verification gap: the cube rebuild of step 7 is not pinned — `TestActivatingAgainLoadsNothing` (no new build) and `TestResumesAnActivationThatStoppedBeforeKeep` (a new build) now compare `LatestCubeBuild` ids; two mutations recorded.
  - `[low]` `patch` Verification gap: `SEASONS`/`StepActivateSeason` for `local` and `demo` unchecked — `TestEveryProfileNamesOneSeason` added.
  - `[low]` `patch` Verification gap: the generator's stale-additions removal is unpinned — `TestRemovesAStaleAdditionsFile` added.
  - `[low]` `reject` Verification gap: a refused activation regenerates the files under `<mgr>/ocurush/season/<id>/` — the spec's "changes nothing" lists rows, record and copy; the folder is a work area the next activation regenerates.
  - `[low]` `reject` Verification gap: the "nothing was written" assertions could pass on a failed listing — demonstrated falsifiable: a mutation that creates the folder before validating turns them red (recorded).
  - `[low]` `reject` Verification gap: `TestTheLoaderLeavesALoadedRowAsItIs` loads an identical row — AC 5 is the loader's measured behavior (a changed row kept, Design Notes); the test pins the observable the spec names.
  - `[low]` `patch` Verification gap: `tRecorded` true with no rows loaded reloads rows without a cube rebuild (also Edge) — rebuild now runs whenever `tLoad` is true.
  - `[low]` `patch` Edge: a season with no generated rows prints "loaded 0 rows" each run — `tLoad` now needs at least one loader.
  - `[low]` `patch` Edge: `Loader.Load` failing with no fault object makes `FaultsStatus` throw — falls back to the loader's own status.
  - `[low]` `patch` Edge: the generator's date pattern accepts non-ASCII digits — the pattern now uses `[0-9]`.
  - `[maybe-false]` `reject` Edge: `ListRecords` could read a capped page and call it complete — no cap measured below 1000 (the read returns 120 with a 1000 request and errors on a full page); would need a page-size cap in the API, which none shows.
  - `[low]` `reject` Intent audit (descriptive, no prescription): reading A implemented; AC 1 and AC 4 are checked at the installed instance by `ci/install-test.sh`, the unit classes start from the installed state — recorded, no action.

## Design Notes

**Governing ADs:**
- AD-4: the generator, `ActivateSeason`, day 0 equal to the kit, the prefix, and no clock.
- AD-15: the step order and the repeat install.
- AD-1: letter (c), and REST for reads.
- AD-5: `OCR-` rows are not kit rows.
- AD-6: the loader is the only reader, and the schema grows.
- AD-12: the stacks.
- AD-17: activation in at most 30 s.
- AD-19: no clock (timings excepted).
- AD-14: the task figures.

**Measured while planning** (throwaway `ocr-2-2-measure`, 2026-12-03, removed):
- DW-7: `SC.Core.Util.DataLoader` only inserts.
  - A second load rejected every present row (`%SQL_Diag.Result` errors) and left a changed row as changed (`quantity` 999 kept).
  - A deleted row was inserted again with a new ID, and other rows were not touched.
  - Time per rejected row: `SupplyShipment` 1,777 rows took 61 s, `ProductInventory` 120 rows took 3.6 s and `Supplier` 6 rows took 1.4 s. The first load of all 17 files took 3.8 s.
  - A full second load of 30,938 rows would take about 15 to 20 minutes (inference from the per-row rate).
- An additions folder with one `demandPlan.csv` row `FX-DP-001`, through all 17 loaders, took 2.7 s. The row was stored as `startDate` 2027-02-01 09:00:00, `timeFrameDays` 7, `quantity` 60, with `DailyDemand` computed.
- DW-29: after that load, `Kit.State` read `partial (SC_Data.DemandPlan holds 39 rows; the kit has 38)`, and `StepLoadKit` stopped with the "partly loaded" error.
- `BuildProductCubes` took 3.9 s.
- `GET /api/SC/scdata/v1/productinventories` returns 100 rows by default and all 120 with `?pageSize=200`. `productInventories` answers 404. `?productId=` filters.
- Every kit table's `uidIndex` is its primary key.
- The kit's 38 demand-plan rows all use `Each` and `09:00:00`. Files end in CRLF.
- Day-0 rules that reproduce the published figures exactly (computed from the kit file):
  - expired: expiry date < `dayZero`;
  - within 21 days: `dayZero` ≤ expiry date ≤ `dayZero` + 21, inclusive, by date. Four lots on 2027-01-01 count; excluding them gives 51 and 61,189.
  - next lot per item: `quantity` > 0 and expiry date > `dayZero` + 21, the earliest expiry timestamp, then the lowest uid. There is no tie in the kit, and all 16 items have one.

**Load decision (step 4):** let G be the product's `<prefix>-` row counts and A the dataset's generated rows.
- Another season is recorded as active (`Active.Id()` ≠ `id`) and its rows exist: refuse.
- `Active.Id()` = `id` and `Active.Dataset()` ≠ the new hash, with any row of G present: refuse (design changed).
- G is all zero: load the additions.
- G = A: load nothing.
- Anything else: refuse, naming the first table out of line.

A first activation that stopped before `Keep` therefore resumes on a re-run.

**Schema:** `Forecast` has `product` R, `location` R (each `MAXLEN` 64), `start` R (ISO date, `MAXLEN` 10), `days` R and `quantity` R (each `%Integer`, `MINVAL` 1), with no narrative fields. The generator writes one `demandPlan.csv` row per forecast: `<prefix>-DP-<nnn>` (1-based, in design order), product, location, `<start> 09:00:00`, days, quantity, `Each`.

**Integration ACs (Rule 1):** AC 4. The installer's `StepActivateSeason`, and `StepLoadKit` through the new `Kit.State` rule, consume this story's services on a real instance.

**Consumed-by:**
- 2.3: `Active.Copy` provides `dayZero` and the days. The starting snapshot step joins `ActivateSeason` with the registry. The fingerprint counts all rows.
- 2.4: `Active.Copy` provides the scenes and rules. The expiry KPI definition step joins `ActivateSeason`.
- 2.7: the play-through checks `Active.Id()` and `Active.Dataset()`.
- 3.1: the task-1 KPI through `ActivateSeason`. 3.2: the same day-0 lot rule.
- 5.1: `ReloadSeason` must replace a loaded season's rows. AD-1 has no deletion letter for that.
- 6.1: designs `rush-week`, sets `SEASONS` for `local` and `demo` to `rush-week`, and extends the generator.

**Consumes:** `Loader.Load` (2.1), `Dataset.LoadKit` and `KitTableCounts`, `Installer.BuildProductCubes`, `Kit.LoadDir` and `KitDir`, and `Gateway.Rest`.

**Extend, don't copy (Rule 2):**
- `KitTableCounts` gains arguments rather than a sibling method.
- `StepActivateSeason` follows the existing `Step*` and `StepError` shape.
- `Active.Report` follows `Kit.Report`.
- The tests extend `ScratchCase` and use Boundary's scan helpers.
- Copy, with its reason: the generator hashes in Python with `hashlib` instead of calling `Kit.FileHash`, since it must hash the bytes it just wrote, inside one Python call.

**Ledger (Rule 17):**
- DW-7: measured (above). Pinned by AC 5, applied by load-additions-only, and the spine text is below.
- DW-29: addressed by the kit-rows-only rule, the prefix-collision refusal and AC 4. Spine text below.
- DW-12: spine text below.
- DW-2: addressed in part. The day-0 test reads the inventory figures and the next-expiring lot through the product's data API, using 3.2's own rule.
  - Declined in part: each supplier's on-time share. The formula belongs to 3.1's KPI ("using purchase orders and supply shipments"), and fixing one here would pre-empt it.
  - Recommended residual: the lead re-owns DW-2 to 3.1 with the bullet below. 2.3 leaves the task-1 KPI out of its fingerprint until 3.1, and 3.1 extends it.

**Decided in-stage:**
1. `seed` changes nothing in 2.2's generator, because the forecasts are fully designed. 6.1's designed variation draws from it (AD-19).
2. Until 6.1, every profile activates `fixture-3day` (`SEASONS`). This is reversible and pre-release.
3. The generator reads `Kit.LoadDir()`, so the BOM is the loader's `bom.csv` with its fixed header. "The kit's file names and headers" means as the product's loader reads them.
4. The fixture forecast is PROD001 for the week starting 2027-02-01. That is after the kit's last PROD001 week (2027-01-25, 7 days), so it overlaps no kit forecast and touches no fixture day.
5. The activation line carries its elapsed seconds, a call timing AD-19 allows. 2.3's clock test must allow it.
6. The day-0 reference compares against the published figures as test constants. These are kit facts, not season facts.

**Lead rulings (2026-12-03, unattended):**
- Veto window, inbox U-17: accepted as planned — the stored-data formats (`design.forecasts`, `^OcuRush.Season`, the dataset folder layout), the AC moves (KPI step to 2.4 and 3.1, snapshot to 2.3, the on-time share to 3.1), the new bullets on 3.1 and 6.1, and the two `Season:` install lines. `epics.md` is amended accordingly.
- AD-4 and AD-15 are NOT amended (decide, doctrine U7 step 1: comply). Both ADs are cited by done stories, so a Rule change is a re-architecture the run cannot make; the plan already complies with both Rules. The measured facts and the kit-row rule are recorded instead as a new spine Conventions row, "Season load and kit check", plus the Engine-state, Seed and Deferred (DW-12) edits. Implement against that row; cite it, not an AD amendment.
- DW-2: the residual (each supplier's on-time share at day 0) is re-owned to Story 3.1 with its acceptance bullet.

**For the lead's ruling (veto window):**
- Stored-data format: the `design.forecasts` schema and the fixture value, the `^OcuRush.Season` layout, and the dataset folder layout. Recommended: accept.
- Moving AC parts out of 2.2 (epics bullets for the lead to insert). Recommended: accept, because each lands with what it needs. Otherwise 2.2 would ship an empty KPI loop and a snapshot of an empty registry.
  - 2.2, first AC: "creates or updates the KPI definitions from the season's rules ... and takes the starting snapshot" becomes "…; the KPI step arrives with 2.4 and 3.1 and the snapshot with 2.3".
  - 2.2, third AC: drop "each supplier's on-time share".
  - 2.3: "`ActivateSeason` takes the starting snapshot of the registry's columns (moved from 2.2)".
  - 2.4: "`ActivateSeason` creates or updates the expiry KPI definition from the season's rules (moved from 2.2)".
  - 3.1 (another epic): "at day 0 each supplier's share read from the KPI equals the reference computed from the kit's files (DW-2, from 2.2)".
  - 6.1 (another epic): "`Installer.SEASONS` maps `local` and `demo` to `rush-week`".
- Public text: the two `Season:` install lines. Recommended: accept, since they are in the style of the existing step lines.
- Amending ADs (Rule 20, light path, the lead writes these):
  - AD-4 Rule, append: "The product's loader only inserts: a row whose `uid` is in its table is rejected and left as it is, and a missing row is inserted (measured, Story 2.2: about 30 ms per rejected row, so a second load of the kit takes many minutes against 3.8 s for the first). `ActivateSeason` therefore loads only the dataset's generated rows onto the installed kit, which gives the same tables as loading the complete dataset into empty ones. [AMENDED 2026-12-03, Story 2.2, DW-7]"
  - AD-15 Rule, append: "The kit check counts kit rows only: a row whose `uid` starts `OCR-` (AD-5) or with the active season's prefix (AD-4) is not a kit row, so a repeat `Run` with a season or a game finds the kit loaded; the generator refuses a season prefix that a kit uid starts with. [AMENDED 2026-12-03, Story 2.2, DW-29]"
  - Deferred: replace the item "The season's scenes and which kit rows the generator keeps" with: "**The season's scenes:** season design with the owner; bound by AD-4. Which kit rows the generator keeps is resolved by AD-4 [ADOPTED: planner]: every kit row as it stands on the snapshot date. The spike's season sizing describes what a season adds after the snapshot; its 'about 120 lots' are the kit's own 120 lots, kept as they are (DW-12, Story 2.2)."
  - Structural Seed `Season/`: "Generator (Embedded Python), Active (the active season's record and accepted copy)". Conventions, Engine state: add "the active season" to the `^OcuRush.*` list.

## Verification

All commands run from `/Users/jbrandt/git/contests/contest-50/OcuRush`. Each call passes `timeout: 600000` and runs in the foreground. At most two `ocr-*` projects exist at once.

**Commands:**
- (loop) `bash ci/stack.sh up 2-2 dev` -- expected: `project=ocr-2-2-dev`. The build runs the installer, including the season step. After a change, copy the file into that stack and load it with `$SYSTEM.OBJ.Load(<path>,"ck")`, or run `down` and then `up`.
- (loop) One class per call, never two in one message: `Generator`, `SeasonActivation`, `ContentLoader`, `ContentVocabulary`, `ContentReaders`, `Kit`, `Installer`, `Boundary`, each under `OcuRush.Test`. Use the 2.1 command (`RunTest("Test:<class>","/noload/nodelete/run")` through `docker compose -p ocr-2-2-dev exec -T iris iris session IRIS -U SC`) -- expected: each method `passed`.
- (once) In `ocr-2-2-dev`, run `Do ##class(OcuRush.Season.Active).Report()` and `Do ##class(OcuRush.Install.Kit).Report()` -- expected: `season fixture-3day FX <64 hex>`, `generated SC_Data.DemandPlan 1`, and the 17 manifest counts. `install-test.sh` checks the `Season:` line in the build log.
- (once) `bash ci/stack.sh down ocr-2-2-dev`. Then, each in its own call: `OCR_STORY_KEY=2-2 bash ci/gate.sh shell`, `... unit` and `... install` -- expected: `PASS` each, with the unit total equal to the declared count.
- (once) Planned mutations (Rule 19). Load each into a throwaway stack only. Restore by copying the repo file back. Confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation:`.
  - AC 1: `StepActivateSeason` removed from `STEPS` → `install-test.sh` red ("Season" line missing).
  - AC 2: the generated row's quantity taken from `days` → `TestKeepsEveryKitRowAndAddsTheDesignedRows` red. The forecast counter kept in a module-level variable that is not reset per call (the second run writes `FX-DP-002`) → `TestSameInputsGiveByteIdenticalFiles` red.
  - AC 3: the window bound `<` instead of `≤` in the ObjectScript side → `TestDayZeroEqualsTheKit` red (54/64,569 vs 51/61,189).
  - AC 4: `Kit.State` without `exclude` → `TestTheFixtureIsActive` and `install-test.sh` second run red (`partial`).
  - AC 5: `TestTheLoaderLeavesALoadedRowAsItIs` pins a product behavior. Its falsifier: expect `lastUpdatedTime` to differ after the load → red.
  - Refusals: the design-changed branch removed → `TestRefusalsChangeNothing` red (rows load or counts change). Revert the stack by `down`.

**Recorded mutations** (Rule 19; each loaded into the throwaway `ocr-2-2-dev` from a copy outside the repository, or, for `STEPS`, into the repository file with a backup, then restored byte-identical; `git status --short` and `git diff --stat` unchanged):
- mutation: `StepActivateSeason` removed from `STEPS` → `ci/install-test.sh` red ("the build log has no line 'Season: fixture-3day active; loaded 1 generated row ...'") (AC 1)
- mutation: `StepActivateSeason` moved before `StepWebApps` in `STEPS` → `OcuRush.Test.Installer:TestStepOrder` red
- mutation: the generated row's quantity taken from `days` → `OcuRush.Test.Generator:TestKeepsEveryKitRowAndAddsTheDesignedRows` red (AC 2)
- mutation: the forecast number kept in `os.environ`, so it is not reset per call (the second run writes a higher `FX-DP-nnn`) → `TestSameInputsGiveByteIdenticalFiles` red (AC 2)
- mutation: the generated quantity fixed at `"60"` → `TestAChangedDesignFieldChangesTheFiles` red (AC 2)
- mutation: `import datetime` added to `Generator.Write` → `TestReadsNoClock` red (AC 2)
- mutation: the prefix-collision check replaced by `if False:` → `TestRefusesAPrefixAKitIdStartsWith` red
- mutation: the kit-id check replaced by `if False:` → `TestRefusesAnIdNotInTheKit` red
- mutation: the window bound `<` instead of `<=` on the ObjectScript side of `TestDayZeroEqualsTheKit` → that test red (the lots within 21 days differ from the reference: 51/61,189 vs 54/64,569) (AC 3)
- mutation: `Kit.State` without `exclude` → `TestTheFixtureIsActive` red (`SC_Data.DemandPlan holds 39 rows; the kit has 38`) and `TestRepeatLoadStepSaysLoaded` red (`StepLoadKit` stops with "partly loaded", which is what the second `Installer.Run` of `install-test.sh` would hit) (AC 4)
- mutation: `Kit.KitPrefixes` without `OCR-` → `TestGameRowsAreNotKitRows` red (121 rows read as 120 expected)
- mutation: `TestTheLoaderLeavesALoadedRowAsItIs` expects `lastUpdatedTime` to differ after the load → red (AC 5)
- mutation: `ListRecords` tests `>` instead of `>=` for a full page → `TestListRecordsRefusesAFullPageAndABadName` red
- mutation: the forecast start bound `<` instead of `<=` in `Loader.CheckSeason` → `OcuRush.Test.ContentLoader:TestShapeIdAndVocabularyFaultsAreReported` red (the start on `dayZero` is not reported)
- mutation: the design-changed branch of `ActivateSeason` replaced by `If 0 {` → `TestRefusalsChangeNothing` red (the record and the copy change). The stack was removed with `down`.
- mutation: `ActivateSeason` rebuilds the product cubes always (`If 1 {`) → `TestActivatingAgainLoadsNothing` red ("the product cubes were not rebuilt") (AC 1, AC 4)
- mutation: `ActivateSeason` rebuilds only when it loaded (`If tLoad {`) → `TestResumesAnActivationThatStoppedBeforeKeep` red ("the product cubes were rebuilt") (AC 1)
- mutation: `ActivateSeason` without the second kit check that leaves out the activating season's prefix when the first reads partial (code review) → `TestResumesAnActivationThatStoppedBeforeKeep` red (the kit reads `partial`, the activation stops)
- mutation: the partly-loaded refusal replaced by `If 0 {` → `TestRefusesAPartlyLoadedSeason` red (the message no longer reads "holds 1 rows in SC_Data.ProductInventory and its dataset has 0")
- mutation: the stale-additions removal deleted from `Generator.Write` → `TestRemovesAStaleAdditionsFile` red
- mutation: `demo:fixture-3day,` removed from `SEASONS` → `OcuRush.Test.Installer:TestEveryProfileNamesOneSeason` red
- mutation: `os.makedirs(<outDir>/dataset)` placed before the validations in `Generator.Write` → `TestRefusesAPrefixAKitIdStartsWith` and `TestRefusesAnIdNotInTheKit` red ("nothing was written"), so the emptiness assertions can fail

**QA stage additions** (Rule 19; each mutation loaded into the throwaway `ocr-2-2-qa` from a copy outside the repository, then the repository file loaded back; the stack was rebuilt before the final runs and removed; `gate.sh unit` PASS, 147 passed, 147 declared):
- `src/OcuRush/Test/Generator.cls` (QA, extended: `TestNumbersForecastsInDesignOrder`, `TestDatasetHashCoversEachFileNameAndHashInOrder`, `TestAddsALineBreakAKitFileLacks`) and `src/OcuRush/Test/SeasonActivation.cls` (QA, extended: `TestFiguresAgreeWithTheReferenceAtTheEdgesOfTheRules`, `TestTheReportsCountKitRowsAndSeasonRowsApart`, the fault assertion of `TestRefusalsChangeNothing`; `TestDayZeroEqualsTheKit` now shares `Figures` and `AssertFiguresEqualTheReference` with the edges test). No new test file.
- Day 0 equivalents: on the kit's data no lot expires on day 0, no zero-stock lot is a next-expiring candidate, and no two lots tie on expiry time, so the expired bound, the lower bound of the 21-day window and the stock rule cannot fail at day 0. The edges test reads 2026-12-15 (five lots expire that day) and 2028-08-01 (PART001's zero-stock lot is earlier than its next lot with stock) against the same Python reference. The uid tie-break stays unpinned (no tie in the kit; equivalent mutant).
- mutation: the forecast number fixed at `1` (`format(1, "03d")`) in `Generator.Write` → `TestNumbersForecastsInDesignOrder` red
- mutation: the dataset hash without the file name (`overall.update(digest + "\n")`) → `TestDatasetHashCoversEachFileNameAndHashInOrder` red
- mutation: the added final CRLF replaced by `pass` in `Generator.Write` → `TestAddsALineBreakAKitFileLacks` red
- mutation: `FaultsStatus` without the fault's path → `TestRefusalsChangeNothing` red (the message names the file and path)
- mutation: the other-season branch of `ActivateSeason` replaced by `If 0 {` → `TestRefusalsChangeNothing` red (the other season's row loads; the stack was removed with `down`)
- mutation: `Kit.Report` without `KitPrefixes()` → `TestTheReportsCountKitRowsAndSeasonRowsApart` red (AC 1)
- mutation: `Active.Report` counting all rows (no `only` prefix) → `TestTheReportsCountKitRowsAndSeasonRowsApart` red
- mutation: the stock condition `tQuantity > 0` removed from `Figures` → `TestFiguresAgreeWithTheReferenceAtTheEdgesOfTheRules` red, `TestDayZeroEqualsTheKit` green (AC 3)
- mutation: the expired bound `<` instead of `<=` in `Figures` → the edges test red (AC 3)
- mutation: the window's lower bound `>=` instead of `>` in `Figures` → the edges test red (AC 3)
- mutation: the next-lot bound `>` instead of `>=` in `Figures` → `TestDayZeroEqualsTheKit` and the edges test red (AC 3)
- mutation: the next-lot timestamp cut to the date in `Figures` → `TestDayZeroEqualsTheKit` and the edges test red (AC 3)

**Code review additions** (Rule 19; each mutation loaded into the throwaway `ocr-2-2-cr` from a copy in the session scratchpad, then the repository file loaded back; the AC 4 mutation was written into `src/OcuRush/Install/Kit.cls` for the image build and restored from a scratchpad copy, `git status --short` and `git diff --stat` unchanged; the stack was removed):
- mutation: the recorded-prefix check in `ActivateSeason` limited to another season id (`If (tActive '= "") && (tActive '= id) {`) → `TestRefusalsChangeNothing` red (the `FY` design loads `FY-DP-001`; the test's own clean-up deletes it)
- mutation: the kit check made with the season's prefix only (`State(.tDetail, tPrefix)`) → `TestRefusalsChangeNothing` red (the `LOC` prefix reads as "partial (SC_Data.Location holds 6 rows; the kit has 17)" instead of the generator's refusal)
- mutation: `If 'tRecorded {` without `|| tLoad` → `TestReloadsTheSeasonRowWhenTheRecordIsKeptAndTheRowIsGone` red ("the product cubes were rebuilt")
- mutation: `Return $$$OK` at the top of `CheckSeasonCounts` → `TestTheSeasonCountCheckNamesTheTableOutOfLine` red
- mutation: `Active.Keep` without its `generated` loop → `TestTheFixtureIsActive` red ("the record holds one generated row, in the demand plan only")
- mutation: `Set tStart = $ZH` in `Generator.Generate` → `TestReadsNoClock` red ("Generate holds $zh"; the token list before review let it pass) (AC 2)
- mutation: `Set tName = "season.json"` in `ActivateSeason` → `OcuRush.Test.ContentReaders:TestOnlyTheLoaderReadsContentFiles` red (AC 6)
- mutation: `Kit.State` without `exclude`, built into the image → `ci/install-test.sh` red ("the second run did not succeed: ... partly loaded (SC_Data.DemandPlan holds 39 rows; the kit has 38)") (AC 4)
- Not mutation-tested: the activation line's seconds now print `$FNumber(<s>, "", 1)` alone (measured: `$FNumber(.4,"",1)` = `0.4`, so the earlier `0` prefix printed `00.4`); a loaded activation rebuilds the cubes and takes about 5 s, so a sub-second line is not reached on a stack.
- Hermeticity: `TestRefusalsChangeNothing` removes `<mgr>/ocurush/season/other-season/` and writes the fixture's work folder again from the kept design (its dataset hash equals the record's); after the run the season folder holds only `fixture-3day`. `TestListRecordsRefusesAFullPageAndABadName` no longer marks the call log twice, so the teardown removes its rows.
- Gates after the patches (fresh `ocr-2-2-*` stacks, each removed): `gate.sh shell` PASS (33 passed); `gate.sh unit` PASS, 149 passed, 0 failed, 149 declared; `gate.sh install` PASS, elapsed 45 s, `Season: fixture-3day active; loaded 1 generated row (SC_Data.DemandPlan 1) in 5.4 s; dataset 710d59ffcbef`, second run ok with counts and `Active.Report()` unchanged.

**Shared surfaces:**
- `Kit.State`, `CheckCounts` and `Report` now count kit rows only. `OcuRush.Test.Kit` and `install-test.sh` `report()` read them.
- The installer's `STEPS` (`TestStepOrder`) and its output (`install-test.sh` second-run greps).
- `SC_Data.DemandPlan` holds 39 rows on every installed stack.
- The fixture's `season.json` (`ContentLoader`).
- The declared `Test*` count. `Boundary`'s and `ContentReaders`' scans now read the new classes.
- The call log: the REST reads in tests use `MarkCallLog`.

Every test added or changed passes on a fresh environment, in either order. Each test creates and removes its own scratch folders and rows. The active fixture is the installed environment's starting state, like the loaded kit, and no test leaves it changed.

**Manual checks:**
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-2-*`.
- `git ls-files '*.csv'` lists nothing new.

## Auto Run Result

Status: done
Blocking condition: none

Summary: Story 2.2 is implemented. The generator (`OcuRush.Season.Generator`) keeps every kit file byte for byte and adds the designed demand-plan row; `Installer.ActivateSeason` loads the generated rows only, checks the counts, rebuilds the product cubes and keeps the accepted copy in `OcuRush.Season.Active`; the kit check counts kit rows only; `StepActivateSeason` runs last for every profile (`fixture-3day`); the day-0 test reads the inventory through the product's data API. Implemented against the spine's Conventions row "Season load and kit check".

Files changed:
- `src/OcuRush/Season/Generator.cls`, `Active.cls` (new); `Season/.gitkeep` removed.
- `src/OcuRush/Content/Forecast.cls` (new), `Design.cls`, `Loader.cls`, `content/fixture-3day/season.json`: the forecast schema, its start check and the fixture forecast.
- `src/OcuRush/Install/Installer.cls`: `ActivateSeason`, `StepActivateSeason`, `SEASONS`, `STEPS`. `Kit.cls`: kit-rows-only `State`, `CheckCounts`, `Report`, and `State`'s `extraPrefix`.
- `src/OcuRush/Product/Dataset.cls`: `KitTableCounts` `exclude`/`only`, `ListRecords`.
- Tests: new `Test/Generator.cls` (7), `Test/SeasonActivation.cls` (10); `Test/ContentLoader.cls`, `Test/Installer.cls`, `Test/ScratchCase.cls` extended; `ci/install-test.sh` checks the `Season:` lines and `Active.Report()`.

Review: 4 layers, 0 high; patched 3 medium entries (4 rows) and 7 low rows (the resume of an activation that stopped before `Keep`, the cube rebuild after a reload, the `0` before a sub-second time, the no-forecast line, a loader status with no fault object, ASCII-only dates, and five tests); rejected the rest, each with its reason in the Review Triage Log. Nothing is deferred.

Follow-up review recommended: true. Two or more medium findings were patched. The unverified risk: the patched `ActivateSeason` resume path and `Kit.State`'s `extraPrefix` were verified by tests and mutations but not re-reviewed by a layer.

Verification (all in the foreground, on throwaway `ocr-2-2-*` stacks, removed afterward): `gate.sh shell` PASS (33 passed); `gate.sh unit` PASS, 142 passed, 0 failed, 142 declared (including `Boundary` and `ContentReaders`); `gate.sh install` PASS, elapsed 46 s, `Season: fixture-3day active; loaded 1 generated row (SC_Data.DemandPlan 1) in 5.7 s; dataset 710d59ffcbef`, the second run prints `Season: fixture-3day active; dataset 710d59ffcbef already loaded`, counts and `Active.Report()` unchanged. The mutations are recorded under `## Verification`.

Residual risks: the activation line's seconds are a clock read allowed by AD-19 (2.3's clock test must allow it); a refused activation still rewrites the files under the manager directory's `ocurush/season/<id>/`; DW-2 residual (the on-time share) is re-owned to 3.1 and the spine edits (AD notes, Conventions row, Deferred DW-12) are the lead's per the rulings above.
