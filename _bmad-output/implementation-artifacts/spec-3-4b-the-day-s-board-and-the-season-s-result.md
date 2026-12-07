---
title: "Story 3.4b: The day's board and the season's result"
type: 'feature'
created: '2026-12-06'
status: 'done'
baseline_revision: '5f92a87e8066f38b82a26abc526e49533daa3239'
baseline_commit: '5f92a87e8066f38b82a26abc526e49533daa3239'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** `GET /state` answers `board: null` and `result: null` on every day, so a player never sees how a day went or how the season ended. Nothing reads the ledger back through the product, and no score exists. DW-108 adds that the season's score rule (which accounts, which constants, how they combine) is recorded nowhere. DW-107 adds that reset never syncs the product's issue cube, which AD-1 (a) lists and AD-5 step 4 asks for.

**Approach:**
- A new business KPI, `OcuRushLedger`, sums the `Amount` of `OcuRushLedgerCube`. It can be expanded by `account` and by `day`.
- The season's rules gain `score.start`. The score is `start` plus the sum of the amounts of every ledger line of the game (all four accounts).
- When a state read first finds the day settled (every scene `applied` or `failed`), the turn makes the day's board once and keeps it in a new store table, `OcuRush_Store.Board`:
  - it syncs the product's cubes and rebuilds the ledger cube;
  - it reads the ledger KPI (total, by account, by day) and the task-1 KPI (all suppliers) through the gateway;
  - it composes the figures, with labels and sources.
- On the season's last day the same step also composes the result: four lines filled from slots, and their figures.
- `GET /state` shows the kept board for the current day, and the result at `seasonEnd`.
- Reset syncs the product's issue cube after it deletes the game's issues.
- The play-through checks every day's board and every game's result.
- A timing test plays the busiest fixture day over HTTP.

## Boundaries & Constraints

**Always:**
- AD-8 and AD-14: every board and result figure is either a value the product answers through the gateway (the KPI values call, with its path and field as the source), or a game rule from content labeled as one, or a rule over such values (the score). The page computes and rewords nothing.
- AD-1:
  - the KPI reads are `OcuRush.Product.Issues.KpiValues`;
  - the cube work is `Product.Cubes` (letters (a) and (d));
  - the issue-cube sync is one new `Product.Cubes` method under the existing letter (a), which already names `SynchIssueCube`;
  - there is no new (e) method and no new letter.
- AD-4 and AD-6: the score constant is content (`rules.score.start`). `OcuRush.Content.Score` extends `%JSON.Adaptor`, and the loader checks it. No class holds a score figure.
- AD-5:
  - the board rows carry their run and are cleared with the store (`Reset.ClearStore`; no registry change);
  - reset clears the score;
  - reset syncs every cube the board and the dashboard read (DW-107).
- AD-13: no new grant. `OcuRushEngine` and `OcuRushPlayer` stay exactly as they are (U-47's exact list is unchanged). This is measured, below.
- AD-17: the targets are unchanged. Tests assert only the gate's limits.
- AD-19: no new clock read in business logic. The timing test reads the counter `OcuRush.Engine.Advance.Now`.
- Extend, don't copy (Design Notes). Every stored-data, text and contract item is built exactly as written in Design Notes and marked for the lead's ruling. Assertion messages carry only codes, uids, slots and counts.

**Never:**
- A change to a ruled text (U-51, U-53, U-55, U-58, U-60, U-61), the custom objects, the issue-raising KPIs, the production items or settings, the gateway's routes, the engine log's codes, `ResetRegistry`, `OcuRushEngine`'s or `OcuRushPlayer`'s privileges, or the number of a product target (2 s, 0.5 s, 1 s, 3 s, 2 s).
- A dimension filter in a KPI query (the product ignores it, as measured), a per-day per-account figure, or any figure computed by the page.
- Reporting consequences still `scheduled` at the season's end.
- A request to `api.weather.gov` from any test, shell test, content gate or probe. A printed credential, engine-log row, capture, failed assertion's text or product error text.

## I/O & Edge-Case Matrix

`fixture-3day`, recorded mode, over real HTTP as the unprivileged web user. `start` is 100,000 (the fixture's `rules.score.start`). *Ledger rows* means the run's `rushledgers` read through the data API.

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Day settled | Day N's scenes are all `applied` or `failed`, and `GET /state` is read | `board` is `{day: N, date, figures}` with nine figures in the order `today`, `sales`, `stock`, `fees`, `purchases`, `score`, `share`, `onTime`, `delivered`, each `{slot, label, value, text, source}`:<br>- `today` is the sum of day N's ledger rows;<br>- each account figure is the sum of that account's rows so far (0 when it has none);<br>- `score` is `start` + the sum of all rows;<br>- `share`, `onTime` and `delivered` are the unexpanded `OcuRushSupplierOnTime` value, `details.rawValue` and `details.baseValue` | none |
| Not settled | Day 0, `dayStart`, `scenes`, or `resetting` | `board` and `result` are `null` | none |
| Season's end | Day 3 settled | phase `seasonEnd`; `board` is day 3's; `result` is `{season, lines, figures}`:<br>- `lines` is four `{id, text}` (`end`, `score`, `madeOf`, `suppliers`), each the ruled line filled from `figures`;<br>- the `score` figure equals the day-3 board's | none |
| Read again | A second `GET /state` on the settled day | The same `board` byte for byte. No new ledger cube build, and no new KPI call | none |
| Nothing written | A settled day with no ledger line, or an empty ledger (the product answers `[{"label":"","value":0}]` expanded, `[{"label":"kpi","value":0}]` plain) | `today` is 0. Each account with no row is 0 ($0.00). `score` is `start` | none |
| Unknown account | The KPI answers an account the board has no label for | Making the board fails with an error naming the account. Nothing is kept. That state read answers 500 `server-error` (logged as today), and the next read tries again | Error; retried |
| A read fails | A KPI or cube call fails while the board is made | As "Unknown account": no row is kept, and the next read tries again | Error; retried |
| New game | `POST /game` after a played season | No `Board` row is left. `board` and `result` are `null`. The fingerprint is the starting one. The issue cube's latest `synch` row is newer than the reset's start | none |
| Bad content | A season with scenes and no `rules.score`, or `start` below 0 | Refused: "A season with scenes needs a score rule in $.rules.score." at `$.rules.score`, or the schema's range fault at `$.rules.score.start` | Refused |

</intent-contract>

## Code Map

Paths are under `src/OcuRush/`. Line numbers are at HEAD `a4d14f035e0706acd4ed3ad38b7ada45c35349bc`.

- `Install/KpiDefinitions.cls` `business` (l.93-117): add the entry `{"task": "ledger", "definition": <Design Notes 1(a)>}` after `supplier-on-time`. Update the class doc (l.8-12).
  - `Installer.EnsureKpis` (l.490-494) already applies every `business` entry, and grants no listing access (none is needed, as measured).
  - `ForTask` is the reader.
- **New** `Content/Score.cls`: `%RegisteredObject, %JSON.Adaptor`, `%JSONIGNOREINVALIDFIELD = 0`, `NARRATIVE` empty, `SLOTTED = 0` (like `Content/Slip.cls`), and `Property start As %Integer(MINVAL = 0) [ Required ];`. The doc states the rule (Design Notes 2).
- `Content/Rules.cls`: add `Property score As OcuRush.Content.Score;` with its doc.
- `Content/Loader.cls`: a new private `CheckScoreRule(season)`, modeled on `CheckDampScenes` (l.275-283) and called next to it (l.268). When the season lists at least one scene and `rules.score` is not an object, it faults at `..SeasonRel`, `$.rules.score`, with "A season with scenes needs a score rule in $.rules.score." The range of `start` uses the schema's existing check (verify the path `$.rules.score.start` in the test).
- `content/fixture-3day/season.json` `rules`: add `"score": {"start": 100000}`.
- `Product/Cubes.cls`:
  - `SynchAllCubes` (l.47-59) gains an argument `task As %String = ""`; "" means `..#SYNCHTASK`.
  - Add `Parameter ISSUESYNCHTASK = "SC.Core.Tasks.SynchIssueCube";`.
  - **New** `ClassMethod SynchIssueCube() As %Status` (doc: "Exception (a), on-demand cube synchronization: the product's issue cube"), shaped like `SynchProductCubes` (l.35-41): capture on, then `..RetryOnLock($CLASSNAME(), "SynchAllCubes", 5, 2, , ..#ISSUESYNCHTASK)`, then capture off. The task writes a `synch` row for the cube `ISSUECUBE` (measured), so `CheckEventRows` checks it unchanged.
  - Update the class doc and `RetryOnLock`'s doc (l.150-153).
- `Engine/Reset.cls`:
  - `Execute` (l.89-114): after `ClearIssues` (l.103-104), `Set tSC = ##class(OcuRush.Product.Cubes).SynchIssueCube()`, returning on error with "The product's issue cube could not be synchronized: " plus the status text (the `SyncCubes` pattern).
  - `SyncCubes` (l.277-284) gains `cubes As %DynamicArray = ""`; "" means `CustomObjects.List().cubes`.
  - Docs: steps 5 and 6 in the class doc (l.1-35) and `SyncCubes`'s doc.
- `Engine/Suppliers.cls`: **new** `ClassMethod Overall(Output share As %DynamicObject, context As %DynamicObject = "") As %Status`. It does `Issues.KpiValues(<task KPI name>, "", .values, context)`. `share` is `{value, onTime, delivered}` from the entry labeled `kpi` (`value`, `details.rawValue`, `details.baseValue`). Missing data is an error in `OnTime`'s words (l.31-44). Also **new** `OverallPath()` = `Issues.KpiValuesPath(name)`. Update the class doc.
- **New** `Engine/Board.cls` (`%RegisteredObject`; about 260 lines):
  - `Parameter TASK = "ledger"`.
  - `Parameter LINEMAX = 512`.
  - `XData Texts` holds `{"labels": {...}, "lines": [{"id", "text"}...]}` exactly as in Design Notes 4.
  - `Close()`, called by `Turn` (below). Reads the game row (`Store.Game.Current()`) and the run (`Reset.Run()`), then:
    - returns OK, doing nothing, unless the status is `open`, the day is at least 1, every `Store.Scene` row of (run, day) is `applied` or `failed` (`Store.Scene.ForDay`; none counts as settled), and `Store.Board.Has(run, day)` is 0;
    - otherwise:
      - `Reset.SyncCubes(["OcuRushLedgerCube"])` (product cubes synced; only the ledger cube built);
      - `Read(context, .answers)` with context `{run}` only (like `State`'s reads);
      - `Season.Active.Copy`;
      - `Compose(...)`;
      - `Store.Board.Keep(run, day, board, result)`.
    - Any error is returned, and nothing is kept.
  - `Read(context, Output answers)`: four gateway reads into `{total, byAccount, byDay, suppliers}`:
    - `KpiValue(name)`;
    - `KpiValues(name, "account")`;
    - `KpiValues(name, "day")`;
    - `Suppliers.Overall`.
  - `Compose(day, date, answers, season, Output board, Output result)` (pure):
    - the nine board figures in the Matrix order, built with `Composer.Figure`, plus `label` from `Texts`;
    - on the season's last day, `result` = `{season: season.id, lines, figures}`, with figures `days`, `first`, `last`, `start`, `score`, `sales`, `stock`, `fees`, `purchases`, `share`, `onTime`, `delivered` (no label), the lines filled by `Composer.Filled("result", <id>, text, .by, .known, ..#LINEMAX)`;
    - otherwise `result` = "".
    - An expanded entry labeled "" is no entry. An account label not in `Texts.labels` is an error naming it.
    - `today` is the `byDay` entry whose `+label` = day, or 0.
    - `score` = `$Number(season.rules.score.start + total, 2)`.
    - Sources and texts are in Design Notes 4.
  - `Score(start, total)` (pure; the rule) and `Texts()`.
- **New** `Store/Board.cls` (`%Persistent`, modeled on `Store/Consequence.cls`):
  - `Run` %Integer [Required], `Day` %Integer [Required], `View` %String(MAXLEN = 32000) [Required] (the board JSON), and `Result` %String(MAXLEN = 32000) (the result JSON, "" before the last day);
  - `Index RunDayIdx On (Run, Day) [ Unique ]`;
  - `Keep(run, day, board, result)` (SQL `INSERT`; anything other than 1 row is an error);
  - `Has(run, day)`;
  - `Read(run, day, Output board, Output result)` (dynamic objects, "" when none).
  - The compiler writes `Storage`.
- `Engine/Turn.cls` `Serve` (l.92), action `state` (l.114-123): `Set tSC = ##class(OcuRush.Engine.Advance).Settle()`, then `If $$$ISOK(tSC) Set tSC = ##class(OcuRush.Engine.Board).Close()`, then `State.Read`. Update the docs of `State` (l.46-49) and `Serve` (l.80-91).
- `Engine/State.cls` `Read` (l.37-70): when the status is not `resetting` and the day is at least 1, `Store.Board.Read(tRun, tDay, .tBoard, .tResult)`. Set `state.board` and `state.result` when they are objects. Update the class doc (l.1-5) and `Read`'s doc.
- `Engine/Composer.cls` `FormatDollars` (l.381-384): a negative amount is written `-$9,922.00`, the sign before the dollar sign (today it is `$-9,922.00`). Check that no caller passes a negative today; `LaterFigures` passes minus the sum. Update the doc.
- `Engine/PlayThrough.cls`:
  - `PlayDay` (l.241-267): after the day's scenes, one `Turn.State` read. Its `board.day` must be the day. On the season's last day, the phase must be `seasonEnd` and `result` an object. Otherwise the fault is one of Design Notes 1(e).
  - Record the result's `score` value in `record.score`.
  - `Gather` and the report (l.131) gain `scores`: one number per game, in order.
  - Update the class doc (l.9-15).
- `docs/api.md` "The state" l.83: replace the old line with the new bullets (Design Notes 4). The file lists no season rules (checked), so nothing else changes there; the rule is documented in `Content.Score`'s doc and the bullets.
- `tests/contract/state-shape.json`:
  - `board`: add a `description`, `required` `["day", "date", "figures"]`, and `properties` (`figures` items requiring `slot`, `label`, `value`, `text`, `source`);
  - `result`: add a `description`, `required` `["season", "lines", "figures"]`, and `properties` (`lines` items requiring `id`, `text`; `figures` items as in `overnight`);
  - the descriptions are in Design Notes 4;
  - the type stays `["object", "null"]`.
- `docs/handoff/platform-facts.md`: add a section "## The board (measured, Story 3.4b)" with the "Measured (plan stage)" facts below, written as the file's other sections are.
- Tests (read-only helpers and patterns):
  - `Test/SupplierSceneCase.cls`: `Advance` (l.26), `Play`, `ChooseDay` (l.73; expiry 2 = keep, humidity 1 = dry), `WaitApplied` (l.86), `Keys`;
  - `Test/ApiCase.cls`: `Get`, `AdvanceDay`, `ReadUntilScenes`, `ReadUntilApplied` (l.188), `Choose`, `AssertFits` (the contract check);
  - `Test/LaterScene.cls` (a test that plays days over HTTP);
  - `Test/LaterRule.cls` (a pure test with fixtures);
  - `Product.Dataset.ListRecords("rushledgers", .rows, 1000, {run}, {"run": run})` (the independent ledger read);
  - `Product.Cubes.LatestCubeBuild(cube, event)`;
  - `Test/GameCase.cls` `Unclean` l.225 (add `"Board"` to the store tables);
  - `Test/Boundary.cls` (add `OcuRush.Engine.Board` and `OcuRush.Store.Board` to its scan list);
  - `Test/ProductMemberMap.cls` l.38-39 (add `SynchIssueCube` and `ISSUESYNCHTASK`, sorted);
  - `Test/State.cls` l.40 and l.128 (`board`/`result` null: verify each read is before the day settles, else update it);
  - `Test/StateRule.cls` l.85 (the required keys do not change);
  - `Test/ContentLoader.cls` seasons that list scenes (l.30, 122, 258, 338, 401): add `"score": {"start": 0}`.

## Tasks & Acceptance

**Execution** (in order):
1. Measure first on `ocr-3-4b-dev`. Record the results under "Measured (implement stage)", after "Decided in-stage". Each is an inference until measured.
   - (a) `GET /state` over HTTP, as the unprivileged web user, makes and keeps the board with no grant added (the advance's phase 2 already builds cubes on this path). If it fails for a privilege, stop `blocked` with the SQLCODE or error code only. Never widen a role.
   - (b) The closing read's time (about 0.1 s more: a ledger build of 31-75 ms, a product sync of 18-22 ms and four reads of 6-11 ms, measured apart). The busiest day's click-to-applied stays inside 1 s.
   - (c) Reset with `SynchIssueCube` stays inside the 2 s gate limit and near its measured 0.17-0.33 s.
2. `Install/KpiDefinitions.cls`, `Content/Score.cls`, `Content/Rules.cls`, `Content/Loader.cls`, `content/fixture-3day/season.json` (AC 5).
3. `Product/Cubes.cls` and `Engine/Reset.cls` (AC 6).
4. `Engine/Suppliers.cls`, `Store/Board.cls`, `Engine/Board.cls`, `Engine/Composer.cls` (AC 4).
5. `Engine/Turn.cls` and `Engine/State.cls` (AC 1, 2, 3).
6. `docs/api.md`, `tests/contract/state-shape.json`, `docs/handoff/platform-facts.md` (AC 1, 2).
7. `Engine/PlayThrough.cls` (AC 7).
8. Shared-surface pins. First search `src/OcuRush/Test` and `tests/` for `"board"`, `.board`, `result`, `FormatDollars`, `SyncCubes(`, `SynchAllCubes`, `business`, `rules":`, `Unclean` and `scores`. The pins: `GameCase.Unclean`, `Boundary`, `ProductMemberMap`, `ContentLoader`'s seasons, `State` l.40 and l.128, and `PlayThroughRun` (`scores`, no board or result fault).
9. New and changed tests (Verification, "Tests"), then the hermeticity check, the gates and the mutations.

**Acceptance Criteria:**
- AC 1 (Story AC: the board; AD-8, AD-14; Rule 3; the Integration AC). Given `fixture-3day` over real HTTP, when each of days 1 to 3 is advanced, every scene is chosen and applied, and `GET /state` is read, then:
  - `board` is that day's;
  - its nine figures equal an independent read: the ledger KPI through the gateway, and the run's ledger rows through the data API, summed by account and by day;
  - `share`, `onTime` and `delivered` equal the unexpanded task-1 KPI;
  - `score` = `start` + the sum of the rows;
  - each label is the ruled text, and each source names the KPI path and field, or the rule;
  - `board` is `null` at day 0 and while the day's scenes are `ready`;
  - the reply fits `state-shape.json`.

  (`BoardScene:TestEachDayEndsWithItsBoardAndTheSeasonWithItsResult`)
- AC 2 (Story AC: the result). Given AC 1's day 3, when the state is read, then the phase is `seasonEnd` and `result` holds the four ruled lines, filled exactly from its figures. Its `score` figure equals `start` + the sum of the run's ledger rows (independent read), and equals the day-3 board's. (same test)
- AC 3 (made once; reset; AD-5). Given a settled day, when `GET /state` is read twice, then both replies hold the same `board`, and the ledger cube's latest build row is the same after the second read. When `POST /game` answers, no `Board` row is left, `board` and `result` are `null`, and the fingerprint is the starting one. (`BoardScene:TestTheBoardIsMadeOnceAndANewGameClearsIt`)
- AC 4 (the board's rules; DW-108). Given KPI answers in memory, when `Board.Compose` and `Board.Score` run, then each of these holds:
  - the score is `start` plus the total;
  - an empty answer gives zeros;
  - a missing account is $0.00;
  - an unknown account is an error;
  - `today` picks the day's entry;
  - the result is made only on the last day;
  - every text equals Design Notes 4 word for word, holds no ASCII digit before filling, and stays within `LINEMAX` after;
  - a negative amount reads `-$1,234.50`.

  (`BoardRule` +3, `ComposerRule:TestANegativeAmountIsWrittenWithItsSign`)
- AC 5 (DW-108 content; AD-6). Given a season, when it is loaded, then both Matrix "Bad content" cases are refused with their path, and the fixture loads with `start` 100,000. (`ContentLoader:TestAScoreRuleIsChecked`)
- AC 6 (DW-107; AD-1 (a), AD-5 step 4). Given a played day 1, when the game is reset, then the issue cube has a `synch` row (`LatestCubeBuild("ISSUECUBE", "synch")`) newer than the one before the reset, its status is OK, and the reset answered within the 2 s gate limit. (`Reset:TestAResetSyncsTheIssueCube`)
- AC 7 (Story AC: the play-through; AD-7). Given fresh `ocr-3-4b-*` stacks, when the unit gate, the shell suite and `ci/content-gate.sh <stack> fixture-3day` run, then:
  - all pass, with 557 declared and run;
  - every game of the report ends at `seasonEnd` with a result, and its `scores` holds one number per game;
  - the real change to `playthrough.json` is kept.
- AC 8 (Story AC: the timing test; AD-17). Given the busiest fixture day (day 2 after day 1's `whole-lot-keep` and `damp-air-dry`: two scenes and both due consequences), when it is advanced and each scene is chosen over HTTP, then:
  - every scene is ready within the gate's advance limit (`PlayThrough.ADVANCETARGET` × `LIMITFACTOR`, 4 s);
  - each decision is `applied` within the gate's click limit (`CLICKTARGET` × `LIMITFACTOR`, 1 s, which is inside the 2 s figure);
  - the measured seconds are recorded against the 3 s and 2 s figures.

  (`BusiestDay:TestTheBusiestDayIsAnsweredWithinTheGateLimits`)

### Review Findings

Code review 2026-12-07 (follow-up review of the implement stage's patch pass and of QA's tests; Tier 1, `full`, layers blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor, all opus). 35 findings from the layers and 1 from the review's own gate, in 33 rows: high 0, medium 5, low 27, false 1. Patched 15 (4 medium, 11 low), routed 3 (1 medium, 2 low, each an occurrence of an existing ledger entry), decision-pending 1 (low, DW-143), rejected 14. Unresolved high or medium: 0. Fields: severity, fix-risk, footprint, spec-status.

- [x] [Review][Decision] The ruled `docs/api.md` result bullet calls the result's figures "the board's ledger, score and supplier figures, with days, first, last and start added", but the result has no `today` figure, which the board bullet counts as a ledger figure (acceptance-auditor + blind-hunter) — low, fix-risk low, in-story, spec-bound (U-62 item 4 rules the text word for word). Resolved: `decision-pending` DW-143 (owner's call at the decision sheet: reword to "the board's account, score and supplier figures", or add `today` to the result). [docs/api.md:90]
- [x] [Review][Patch] No test showed that the score's start comes from the season (hard-coding 100000 in `Compose` passed every test; AD-4, AD-8, AC 4) — medium, fix-risk low, in-story, clear. `BoardRule` composes a season whose start is 25,000 and checks the score 20,476.91 and the start "25,000". [src/OcuRush/Test/BoardRule.cls:90]
- [x] [Review][Patch] Nothing pinned that the issue-cube sync runs after the game's issues are deleted (moving it before `ClearIssues` passed every test; DW-107, AC 6) (acceptance-auditor + verification-gap) — medium, fix-risk low, in-story, clear. The step is now `Reset.SyncIssueCube` (same call, same error text, same place), `ResetWorkDouble` notes it, and `Scene:TestAResetClearsTheWorkAfterTheMarkAndAgainAfterTheIssues` expects `...|cubes|issues|issuecube|work...`. [src/OcuRush/Engine/Reset.cls:107, src/OcuRush/Test/Scene.cls:482]
- [x] [Review][Patch] `PlayThroughRun`'s "each score is a number" could not fail (`Gather` forced the type with `%Push(..., "number")`), and no assertion checked a score's value (AC 7; Rule 19) — medium, fix-risk low, in-story, clear. `Gather` pushes the value with its own type, and `PlayThroughRun` checks each score is not the season's start. [src/OcuRush/Engine/PlayThrough.cls:415, src/OcuRush/Test/PlayThroughRun.cls:39]
- [x] [Review][Patch] The `LINEMAX` assertion in `BoardRule` could never be the one to fail: `Composer.Filled` throws past the limit, it does not truncate (the earlier triage's VG8 rested on truncation), so no test made the limit observable (AC 4; Rule 19) — medium, fix-risk low, in-story, clear. The dead assertion is gone; a line past the limit (accounts of 1E100) is an error naming `madeOf`, and nothing is made. [src/OcuRush/Test/BoardRule.cls:191]
- [x] [Review][Patch] AC 6's tests could pass on a `synch` row of the product's minute task (verification-gap) — low, fix-risk low, in-story, clear. `BoardRoles` checks that a new ISSUECUBE `synch` row was written by the request's user, `UnknownUser`; the minute task writes its rows as `_SYSTEM` (measured on `ocr-3-4b-f1`). [src/OcuRush/Test/BoardRoles.cls:51]
- [x] [Review][Patch] Nothing checked that the board's four reads carry the run, so that the reset clears their call-log rows (verification-gap) — low, fix-risk low, in-story, clear. `BoardScene` counts 4 rows of the run on the two KPI paths after the board is made. [src/OcuRush/Test/BoardScene.cls:206]
- [x] [Review][Patch] No test covered "a day with no scene counts as settled" (Code Map, `Close`'s doc) (verification-gap) — low, fix-risk low, in-story, clear. `BoardClose` deletes the day's board and scene rows and checks that `Close` keeps the board again. [src/OcuRush/Test/BoardClose.cls:51]
- [x] [Review][Patch] `BoardContract` left the call-log rows of its product calls behind (no run, so no reset removes them) (verification-gap) — low, fix-risk low, in-story, clear. It extends `ScratchCase`, marks the call log before each test and removes the rows after. [src/OcuRush/Test/BoardContract.cls:6]
- [x] [Review][Patch] Missing `mutation:` lines: QA's nine tests, `BoardRule:TestTheBoardFiguresCarryTheirLabelsAndSources`, and the stale 557 count (verification-gap) — low, closed in-pass (Rule 19): each mutation was applied, seen red and reverted; the lines and the 566 count are in `## Verification` (Records, code review). [spec `## Verification`]
- [x] [Review][Patch] Two measured ranges in the new platform-facts section did not match the spec's measurements (reset over HTTP 0.10 to 0.62 s; the first board read 75 to 86 ms) (acceptance-auditor) — low, fix-risk low, in-story, clear. Now 0.10 to 0.14 s, and 0.62 to 0.77 s as the first new game after three played days; 75 to 102 ms. [docs/handoff/platform-facts.md:233]
- [x] [Review][Patch] `PlayThrough.CheckBoard` added a third, unruled fault text, "Turn.State after the scenes of day {n} failed: ..." (Design Notes 1(e) rules two) (acceptance-auditor) — low, fix-risk low, in-story, clear. It uses the existing text "Turn.State on day {n} failed: ...". [src/OcuRush/Engine/PlayThrough.cls:273]
- [x] [Review][Patch] `Turn.State`'s doc read as if the board were made while a reset is in progress (blind-hunter) — low, fix-risk low, in-story, clear. Reworded: the state is read also during a reset; the board is made when the game is open and the day settled. [src/OcuRush/Engine/Turn.cls:47]
- [x] [Review][Patch] The reset's doc said the issue-cube sync is so that "the board and the dashboard" read no deleted issue; the board reads no issue cube (this spec's Ledger note) (blind-hunter) — low, fix-risk low, in-story, clear. Reworded in the class doc and `SyncIssueCube`'s doc. [src/OcuRush/Engine/Reset.cls:29]
- [x] [Review][Patch] `SynchIssueCube`'s doc said it checks "the synch row the task writes for the cube"; `CheckEventRows` checks every `synch` row the event log gained (edge-case-hunter) — low, fix-risk low, in-story, clear. Reworded. [src/OcuRush/Product/Cubes.cls:48]
- [x] [Review][Patch] AC 7's 557 and the gate records predate QA's nine tests (acceptance-auditor) — low, closed by this review's final gate: 566 declared, 566 run, on a fresh stack. [spec `## Verification`]
- [x] [Review][Defer] Rule 5 timing finding (owner condition on U-62): on the review's first `PlayThroughRun` run on the fresh `ocr-3-4b-f1`, one advance took 10.543 s to every scene ready (gate limit 4 s, AD-17 3 s). The class re-run alone passed (2 of 2), the four content gates of this review read 1.887 to 2.635 s, and the busiest day 1.677 and 1.806 s. In that window the product's `Run Issue Analysis` queue waited up to 4.4 s (2 ms in the passing re-run); the board is made by the state read before the next advance and makes no analysis request, so this story's code is not the cause (inference from these measurements) — medium, fix-risk med, out-of-footprint, clear — deferred: routed, occurrence on DW-124 (owner 6-2, the advance's timing debt).
- [x] [Review][Defer] A reset that runs outside the turn lock (the installer's `Reset(1)`) between `Close`'s game read and `Keep` would leave a board row of the old day for the same run (edge-case-hunter; the earlier triage's EC5 "false" assumed every reset holds the turn) — low, fix-risk med, in-epic — deferred: routed, occurrence on DW-104 (owner 5-1, "Reset runs outside the turn lock"); unreachable in a deployed demo, where only `POST /game` resets.
- [x] [Review][Defer] The first state read of a settled day does the cube work under the turn lock, so a cube lock can hold the turn for its retries (5 x 2 s for the sync and for the build) and other requests answer `busy` (edge-case-hunter) — low, fix-risk med, in-epic — deferred: routed, occurrence on DW-105 (owner 4-2, the turn lock's wait is shorter than the work under it).

Rejected (each with its reason; rejections of the earlier triage are not re-opened unless noted):
- BH-1, EC-3: a failing board fails every `GET /state` (500) until it can be made — by-design: the Matrix rows "Unknown account" and "A read fails" (500 `server-error`, nothing kept, retried).
- BH-2, EC-1: a season with `"scenes": []` loads without `rules.score` and `Compose` then fails — by-design (Design Notes 1(b): a season with no scenes needs none; no season ships without scenes).
- BH-3: a malformed `rules.score` (a number, string, array or null) gets the type fault and the "needs a score rule" fault at one path — low: the check follows the ruled slip precedent, and the text is true (a value that is not an object is not a score rule); the fix adds a branch to a ruled check.
- BH-4: `Board.ACCOUNTS` is a second list of the ledger's accounts — low: a verb that writes another account fails the board, and the play-through reads every day's board, so the content gate faults on it; the fix is a new static scan.
- BH-5 (the `GET /state` row, the 500 notes, board null at day 0 and while resetting): `docs/api.md` text is ruled word for word (earlier BH6).
- BH-6 (a failed issue-cube sync fails the reset; a lock collision with the minute task could push a reset past 2 s): by-design (the Code Map's error text, the `SyncCubes` pattern) and theoretical (the product cube sync had the same exposure before; a collision needs the reset inside the task's run).
- BH-7: "after {days} game days" reads "1 game days" for a one-day season — ruled text; no one-day season exists (theoretical: a one-day season would make it real).
- BH-8, EC-6, EC-7, VG-7: untested guard branches of `Suppliers.Overall` and `Board.Read`; a non-numeric total or task-1 value — theoretical (earlier EC2, EC3, VG6: the product answers raw numbers, measured).
- BH-9: `state-shape.json` lists no enum of slots or line ids — earlier BH7; figure slots are not enumerated anywhere in the file.
- EC-2: a day advanced with no state read gets no board — by-design (Decided in-stage 1).
- EC-5: an expanded entry labeled "" with a value other than 0 is dropped — theoretical: every ledger line has an account and a day of at least 1 (`World.CheckRow`, the effect verbs).
- AA-2 (second part): "a played day 1" while the test only advances — false: the issues the reset deletes are raised by the advance; choices raise none.
- AA-6: `Close` reads the game row and the scenes by SQL rather than `Store.Game.Current()` and `Store.Scene.ForDay` — low: a one-line read in the turn that follows `State.Read`'s rule (read by SQL, never through an object this process may hold), not a copy of a sibling method.
- VG-O3: `Close` can read a scene `applied` before the choice commits, so a rolled-back choice could leave a board — theoretical: `Carry` inserts the lines before it marks the scene and commits right after; it needs a commit that fails after `MarkApplied("Scene")`.

## Spec Change Log

- 2026-12-07 (lead, after the hold): U-62 kept by the owner's delegation with a condition: shown scores use thousands separators (Lead rulings).

## Review Triage Log

### 2026-12-07 - Review pass
- verdicts: 28 findings from the layers (blind-hunter 9, edge-case-hunter 8, verification-gap 11; intent-alignment descriptive, its divergences folded into the gap rows), logged in 21 rows where members share a root cause - high 0, medium 2, low 16, false 3, maybe-false 0. Patched: 2 medium, 2 low. Rejected: 14 low, 3 false. Deferred: none.
- findings:
  - `[low]` `reject` BH1 and EC1: a failure of `Board.Close` fails the whole `GET /state` (500) - this is the ruled behavior (Matrix "Unknown account" and "A read fails": 500 `server-error`, nothing kept, the next read tries again; Decided in-stage 2); a change is a spec change.
  - `[low]` `reject` BH2: a season with no scenes passes the loader without `rules.score` but `Compose` throws - ruled ("a season with no scenes needs none", Design Notes 1(b)); no shipped season lacks scenes, and the fix adds a branch.
  - `[medium]` `patch` BH3, VG1, VG2 and the intent audit's "Unknown account" / "A read fails" / "Nothing written" gaps: no test made `Close` fail or retry, made a `failed` scene settle a day, or read the real empty-ledger answer - fixed in `Test/BoardScene.cls` (`TestTheBoardIsMadeOnceAndANewGameClearsIt` now sets day 1's scenes `failed` and reads the board of zeros with score text "100,000", writes a ledger line of an unlabeled account, expects 500 `server-error` and no `Board` row, then removes it and expects the board); mutations recorded (Settled without `failed`; Catch returning OK; Catch keeping a board).
  - `[low]` `patch` BH4: `tKpiCalls >= 4` counted rows the reset and advance already wrote - replaced by exact deltas around the board-making reads (3 ledger reads, 1 task-1 read); mutation recorded (task-1 read twice).
  - `[low]` `reject` BH5: the reset's comment names "the board" beside the dashboard, and a failed issue-cube sync fails the reset - the spec's own wording (AD-5 step 4, DW-107) and the ruled error text.
  - `[low]` `reject` BH6: `docs/api.md` omits the day 0 and resetting nulls and format details - the text is ruled word for word (Design Notes 4); "until every scene of the day is settled" covers day 0.
  - `[low]` `reject` BH7: `state-shape.json` does not enum the slots - Code Map fixes the contract's content (items require `slot`, `label`, `value`, `text`, `source`); `BoardScene` pins the slots and order through `AssertFits` and exact comparisons.
  - `[low]` `reject` BH8, EC7 and VG4: `PlayThrough.CheckBoard` uses one text for two result faults and its "no board" fault has no double - the two texts are ruled (Design Notes 1(e)); `PlayThroughFault` already runs 128 s of a 140 s limit, and the real play-through exercises every branch it can reach (AC 7 mutations recorded).
  - `[low]` `reject` BH9 and EC8: last-day `later` effects never enter the score - ruled (Decided in-stage 4: consequences still scheduled after the season are not reported; the score counts lines written, and the line says "every ledger line your choices wrote").
  - `[false]` `reject` EC5: a game reset during the cube-lock retries could keep a board for a dead run - `Reset` takes the same turn lock (`Engine.TurnLock`) that `Serve` holds around `Close`, so no reset runs while a board is made.
  - `[low]` `reject` EC2 and EC3: a non-numeric ledger total or a null in the task-1 entry is not checked - the product's raw numeric KPI answers (measured) and `Suppliers.Overall` has `OnTime`'s checks (Design Notes "Extend, don't copy"); theoretical.
  - `[low]` `reject` EC4: a day advanced without a state read gets no board - ruled (Decided in-stage 1: the first state read that finds the day settled makes it); the page polls, and the season's last day always ends with a read.
  - `[low]` `reject` EC6: `Sums` reads one page of 1000 ledger rows - a three-day fixture writes about 20; theoretical.
  - `[low]` `reject` EC8b (claim finding on the doc): same root as BH9; closed with it.
  - `[medium]` `patch` VG3: no test showed `State.Read` hides a kept board while `resetting` - fixed in `Test/State.cls` (`TestTheStateAtDayZeroAndDuringAStoppedReset` keeps a `Board` row first and asserts null `board` and `result`); mutation recorded.
  - `[low]` `patch` VG5: mutation lines missing for the U-62 owner condition (`FormatScore`) and the new pins - recorded with demonstrated reds in `## Verification`; the other unnamed mutations (advance limit, `end`/`madeOf`/`suppliers` lines, `today` pick) are sub-claims of ACs that each have a recorded mutation (one per AC, Rule 19).
  - `[low]` `reject` VG6 and VG7: `Suppliers.Overall` error branches and `Store.Board.Keep` error branches are untested - they are guard branches with the same checks as `OnTime`; the unique-index error is reached by the AC 3 mutation.
  - `[false]` `reject` VG8: the LINEMAX assertion looks vacuous - `Composer.Filled` truncates at the limit it is given, and the test asserts the longest filled line with wide figures against the same constant after the exact-text assertions, so it pins the contract, not the filler; no defect.
  - `[low]` `reject` VG9 and VG10: hard-coded fixture values and absolute call-log counts in `BoardScene` - the test is pinned to the fixture on purpose (the matrix names it) and clears with the run; no defect.
  - `[false]` `reject` VG11 (checked and found sound) and the intent audit's "reset new-game issue-cube row is pinned in-process": AC 6 names `Reset:TestAResetSyncsTheIssueCube` as the pinning test, so no divergence.

## Design Notes

### For the lead's ruling (veto window; planned in full, built as written unless vetoed)

**1. Stored data.**
- (a) *KPI definition* (`Install.KpiDefinitions.business`, task `ledger`). It raises no issue, so it is not in the minute task's list, and no listing grant is needed (measured):
  `{"name": "OcuRushLedger", "label": "OcuRush ledger", "description": "Sum of the signed dollar amounts of the ledger lines of an OcuRush game, by account and by game day.", "type": "DeepSee", "baseObject": "RushLedger", "status": "Active", "issueKpi": false, "deepseeKpiSpec": {"namespace": "SC", "cube": "OcuRushLedgerCube", "kpiMeasure": "Amount", "valueType": "raw", "kpiDimensions": [{"name": "account", "label": "Account", "cubeDimension": "[Account].[H1].[Account]"}, {"name": "day", "label": "Game day", "cubeDimension": "[Day].[H1].[Day]"}]}}`
  - The description is 100 characters.
  - The definition has no `kpiConditions` key. The product drops an empty list, so a definition holding one would read `updated` on every activation; without it, the second `EnsureKpiDefinition` reads `unchanged` (measured).
  - *Alternatives rejected:*
    - One KPI per account: four definitions for one sum.
    - A dimension filter (`?day=N`): measured, the product ignores it.
- (b) *Season rules* (DW-108): `rules.score` = `{"start": <whole dollars, at least 0>}` (`OcuRush.Content.Score`). The fixture gets `{"start": 100000}`, the spike's starting figure.
  - Loader fault: "A season with scenes needs a score rule in $.rules.score." This follows the slip and damp-air precedents, and a season with no scenes needs none.
- (c) *Store:* the new table `OcuRush_Store.Board` (Code Map). It is cleared by `Reset.ClearStore` with no code. The registry, `Signature()` and the snapshot do not change. `GameCase.Unclean` counts it.
- (d) *State contract:* `board` and `result` keep their keys and type (`object` or `null`). Their inner shape is added to `docs/api.md` and `state-shape.json` together (text in item 4).
- (e) *Play-through report:* it gains `scores`, one number per game. Two new fault texts (content authors read them):
  - "Day {n} ended with no board." (the day number is filled in code, as other faults do);
  - "The season did not end at seasonEnd with a result."
- (f) Not changed: the custom objects, the issue KPIs, the production items and settings, the gateway's routes, the engine log's codes, the reset registry, and every role and grant.

**2. The score rule (DW-108), recorded in the season's rules and in `Content.Score`'s doc.**
- Accounts: every account the ledger holds (`sales`, `stock`, `fees`, `purchases` today).
- Constant: `rules.score.start`.
- Combination: score = `start` + the sum of the `amount` of every ledger line of the game, which is the unexpanded value of `OcuRushLedger`, to the cent. Since each line is signed:
  - a sale adds its price and takes off the stock it sold at cost;
  - a write-off or a donation takes off the stock at cost;
  - a fee takes off the fee;
  - a reorder's stock and purchase lines cancel, leaving its fee.

  So the score moves by exactly what the player's choices made or cost, at cost.
- Rush Week (6.x) and the dashboard (7.1) reuse the same rule: 7.1 reads the same KPI and `start`.
- The task-1 KPI is shown on the board and in the result, but is not in the score: a player's choice does not move a supplier's history.

**3. Grants and gateway.**
- No new grant. The board is made inside `Turn` with the engine role, which already holds:
  - `%DB_SC:RW`;
  - the cube work of the advance's phase 2;
  - `SELECT, INSERT, UPDATE, DELETE ON SCHEMA OcuRush_Store`.

  The KPI reads sign in as the service user, as `State`'s scene reads do. Measured in the plan: `SynchIssueCube` from `POST /game` runs as `UnknownUser` with `OcuRushEngine,OcuRushPlayer`, OK. Task 1 (a) measures the board's path.
- No new (e) method, letter, route or production item. One new lettered gateway method, `Product.Cubes.SynchIssueCube`, under (a), which already names it.

**4. Public text** (plain US English, original, no ASCII digit, every figure through a slot). Each item is for the lead's ruling.
- **Board labels** (`Engine.Board` `Texts.labels`):

  | Slot | Label |
  |---|---|
  | `today` | "Ledger total today" |
  | `sales` | "Sales so far" |
  | `stock` | "Stock change at cost so far" |
  | `fees` | "Fees so far" |
  | `purchases` | "Purchases so far" |
  | `score` | "Score" |
  | `share` | "Supply shipments on time" |
  | `onTime` | "On-time supply shipments" |
  | `delivered` | "Delivered supply shipments" |

- **Result lines** (`Texts.lines`, in this order):
  - `end`: "The season is over after {days} game days, from {first} to {last}."
  - `score`: "Your score is {score}."
  - `madeOf`: "It started at {start}, and every ledger line your choices wrote moved it: sales {sales}, stock change at cost {stock}, fees {fees} and purchases {purchases}."
  - `suppliers`: "By the product's on-time KPI, {share} of delivered supply shipments arrived on time, {onTime} of {delivered}."
- **Figure texts and sources:**
  - Money is `FormatDollars` (signed: `-$9,922.00`).
  - `share` is `FormatPercent`; `onTime`, `delivered` and `days` are `FormatUnits`; `first` and `last` are `FormatDate`.
  - Sources:
    - `today`: `Record(<.../kpi/values/OcuRushLedger?expandDimension=day>, "value")`;
    - each account: `Record(<...?expandDimension=account>, "value")`;
    - `share`: `Record(<.../kpi/values/OcuRushSupplierOnTime>, "value")`;
    - `onTime`: `"details.rawValue"`;
    - `delivered`: `"details.baseValue"`;
    - `score`: `{"rule": "the season's score rule: its starting score plus the sum of the amounts of every ledger line of the game", "from": [<.../kpi/values/OcuRushLedger>]}`;
    - `start`: `{"rule": "the season's starting score, a game rule from its content", "from": []}`;
    - `days`: `{"rule": "the number of game days in the season's content", "from": []}`;
    - `first`: `{"rule": "the date of the season's first game day, from its content", "from": []}`;
    - `last`: `{"rule": "the date of the season's last game day, from its content", "from": []}`.
- **KPI** label "OcuRush ledger"; description as in 1(a). The dimension labels are "Account" and "Game day".
- **Loader fault:** as in 1(b).
- **`docs/api.md`.** The old line, "`board` and `result` are `null` in this version.", is replaced by these two bullets:
  - "`board` is `null` until every scene of the day is settled (carried out or failed). From then on it is the day's board `{"day", "date", "figures"}`, made once and kept until the next advance. Each figure is `{"slot", "label", "value", "text", "source"}`, in this order:
    - `today`: the sum of the day's ledger lines;
    - `sales`, `stock`, `fees` and `purchases`: each account's sum so far this game;
    - `score`: the season's starting score (`rules.score.start`) plus the sum of every ledger line;
    - `share`, `onTime` and `delivered`: the product's on-time KPI over all suppliers.

    The ledger figures are the product's KPI `OcuRushLedger` over the ledger cube. Its source names the KPI call and field, or the rule."
  - "`result` is `null` until the season's last day is settled. Then it is `{"season", "lines", "figures"}`: `lines` is `[{"id", "text"}]` (`end`, `score`, `madeOf`, `suppliers`), each a plain line filled from `figures`. `figures` are the board's ledger, score and supplier figures, with `days`, `first`, `last` and `start` added, each `{"slot", "value", "text", "source"}`."
- **`state-shape.json` descriptions:**
  - `board`: "The day's board: null until every scene of the day is settled; its figures come from the product's KPIs and the season's score rule."
  - `result`: "The season's result: null until the season's last day is settled."
- **The truth of each text:**
  - Each line claims only what the rule computes.
  - The four account figures sum to the score less `start`, because the KPI's total is the sum of its accounts. An unlisted account fails the board instead of being dropped.
  - "every ledger line your choices wrote" is exact: only choices and their later effects write lines.

**5. Timing test.** The test asserts the gate's limits, as the stage brief directs ("unit tests assert only the gate's bounds, never the targets"):
- every scene ready within 4 s of the advance;
- each decision applied within 1 s of its click.

The AD-17 figures (3 s and 2 s) and the targets are unchanged. The 1 s click limit lies inside 2 s. The 4 s advance limit does not prove 3 s, so the measured seconds are recorded against 3 s in `## Verification`. A reading past 3 s is reported to the lead with DW-124 (6.2's timing debt). It is not asserted.

**6. Spine (Rule 20, the lead's).** No AD's Rule changes. Proposed:
- "Content files": add "`rules.score` holds the score rule's constant `start`; the score is `start` plus the sum of every ledger line's amount, the KPI `OcuRushLedger` (Story 3.4b)".
- "Product defects": add "the KPI values call ignores a dimension filter in its query (`?day=2`): read by expanding one dimension (measured, Story 3.4b plan)".

No owner-only item. No number stated as a product target changes. No AC contradicts an AD's Rule, and no NFR is unmeasurable (Rule 5): item 5 records how the targets are measured.

### Decided in-stage (each reversible inside this story)
1. *The board is made once*, by the first state read that finds the day settled. `Turn` runs `Board.Close` after `Settle` and before `State.Read`, so the read that first shows the last `applied` already holds the board. It is kept, so later reads are stable and cheap. A cube build per read was rejected: the page polls.
2. *A failure while making it* fails that read (500 `server-error`, logged as today) and keeps nothing. The next read tries again. There is no new log code.
3. *Board figures:* the account figures are so far this game, and `today` is the day's total. The product ignores a dimension filter, so a per-day, per-account figure is not read.
4. *Consequences still scheduled after the season* are not reported. They never happened, and the score counts only lines written.
5. *The busiest day* is day 2 after day 1's keep and dry: two scenes (as every fixture day) plus both due consequences.
6. *`FormatDollars`* writes a negative amount with the minus sign first.
7. *Cube work when the board is made:* the product's cubes are synced (the task-1 KPI sees a landed or canceled truck) and only the ledger cube is rebuilt. That is `Reset.SyncCubes` with a list, not a copy.
8. *No split.* Estimate: about 520 source lines in 15 files (`Engine/Board.cls` about 260, `Store/Board.cls` about 70, the contract about 70 lines of JSON) and about 650 test lines. 3.4, done in one pass, was about 570 and 580. The board, the score rule, the result and the timing test read one KPI pair and one store row, so they are one goal.
9. *Planning probes:* the throwaway `ocr-3-4b-plan` (`test` profile) was started and removed by this stage. Nothing remains: no container, volume, network or image. The dev slot was not called, and the forecast service was not contacted. Only codes, counts, labels and numbers were printed.

### Measured (implement stage, 2026-12-07, `ocr-3-4b-dev`, `ocr-3-4b-f1`, `ocr-3-4b-f2`, `ocr-3-4b-cg`)
- **(a) The board's path needs no grant.** `GET /state` over HTTP as the unprivileged web user made and kept the board (cube sync, ledger cube build, four KPI reads, insert into `OcuRush_Store.Board`) on days 1 to 3 of a played game with `OcuRushEngine` and `OcuRushPlayer` as they were; no SQLCODE or privilege error, no role changed. `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` passed.
- **(b) The closing read's time.** The state read that first held the board took 75, 86 and 81 ms (a first game), then 87 to 102 ms (two more games), against 26 to 31 ms for a read that makes nothing: 50 to 75 ms more, under the 0.1 s forecast. The busiest day (day 2 after day 1's `whole-lot-keep` and `damp-air-dry`, two scenes, two due consequences), played three times over HTTP: every scene ready 1.72, 1.55 and 1.48 s after the advance (AD-17 figure 3 s, gate limit 4 s); each decision applied 0.094 and 0.194, 0.161 and 0.228, and 0.110 and 0.209 s after its click (AD-17 figure 2 s, gate limit 1 s). The content gate's play-through maxima: advance to ready 1.868 s (limit 4), click to applied 0.608 s (limit 1), reset 0.729 s (limit 2); no figure is over 3 s or over 2 s.
- **(c) Reset with the issue cube sync.** The product's issue cube sync ran in 3 to 6 ms in process. A reset in process took 0.16 to 0.24 s; `POST /game` took 0.10 to 0.14 s at day 0 or just after a game, and 0.62 to 0.77 s as the first new game after three played days (the content gate's reset maximum, 0.729 s). All inside the 2 s gate limit.
- **KPI definition.** `OcuRushLedger` is 100 characters in its description; the first and second `EnsureKpiDefinition` of the exact definition read `unchanged`.
- **Figures of a played game** (day 1 markdown or keep and drying, then each day's first supplier option): the day-1 board reads today -$343.20 to -$4,312.00 and the score 95,688 to 99,656.80 by choice; the content gate's three games ended with the scores 88,881.70, 87,509.95 and 84,815.75.

### Measured (plan stage, 2026-12-06, `ocr-3-4b-plan`)
- **The ledger KPI.**
  - Item 1(a)'s exact definition was `created`, and again `unchanged`.
  - With `"kpiConditions": []` the product answered the definition without the key, and a second ensure read `updated`.
  - Empty ledger: plain `[{"label":"kpi","value":0}]`; expanded by account or day `[{"label":"","value":0}]`.
  - Five probe lines (day 1: fees -171.60, stock -4,961.00; day 2: sales 1,234.56, stock -625.00, fees -0.05), then `SyncCubes`:
    - plain: -4523.09;
    - by account: fees -171.65, sales 1234.56, stock -5586;
    - by day: label 1 -5132.6, label 2 609.51.

    Raw values keep cents, carry no `details`, and day labels are numbers.
  - `?expandDimension=account&day=2`, `&day=1`, `&day=9`, `?day=2` and `?expandDimension=day&account=fees` each answered exactly the unfiltered result: the filter is ignored.
  - Each read took 6-11 ms. The service user read the KPI with no `SELECT` on the ledger cube's listing table.
  - A real game (day 1: markdown, dry) read fees -343.2, sales 5953.2, stock -9922 and day 1 -4312 once the cube was built.
- **The ledger cube is not current after a choice:** with day 1's two choices `applied`, the KPI still read 0 until a build. The board's own build (Decided 7) is therefore needed. Ledger cube build alone: 75, 34 and 31 ms. Product sync: 22, 21 and 19 ms. `SyncCubes` (all): 159 and 114 ms (344 ms once, the first after a start).
- **Task 1 overall:** the unexpanded read at day 0 was `[{"label":"kpi","value":83,"details":{"rawValue":1381,"baseValue":1667}}]`.
- **The issue cube (DW-107):**
  - `SC.Core.Tasks.SynchIssueCube` `OnTask` took 2.0-2.8 ms with nothing new and 29-31 ms after a day's issues. Each run wrote a `synch` row for the cube `ISSUECUBE` (class `SC.Core.Analytics.Cube.IssueCube`), status OK.
  - Inside a reset run by `POST /game` it ran as `UnknownUser` with `OcuRushEngine,OcuRushPlayer`, OK. `POST /game` took 0.17-0.33 s warm, and 0.98 s once with a day's scenes waiting (the known wait). The reset with a game's ledger to clear took 0.21-0.30 s in-process.

### Governing ADs (Rule 6)
- AD-1: gateway reads; letters (a) and (d); no new (e).
- AD-2: the board is not phase 1 or 2, and takes no world lock.
- AD-4: the score constant is content.
- AD-5: run-scoped rows; reset clears the score; step 4 syncs every cube read (DW-107).
- AD-6: schema and loader.
- AD-7: the play-through checks the result.
- AD-8: figures and sources.
- AD-9: the state contract (inner shape added).
- AD-12: `ocr-3-4b-*` stacks.
- AD-13: no grant.
- AD-14: the board reads the same KPIs as the dashboard.
- AD-17: the timing test against the gate's limits.
- AD-19: no clock read.
- Conventions:
  - Concurrency: the board is made under the turn lock and never under the world lock.
  - Content files, Output, Public text, Player-request privileges.
  - Product defects: a zero denominator cannot happen on the delivered base; the empty cube answers 0.

### Integration (Rules 1-2)
- Integration AC: AC 1 to AC 3. The consumer is `GET /state` over real HTTP, whose `board` and `result` come from the store row `Board.Close` kept. They are compared with independent gateway reads (the KPIs, and the data API's ledger rows).
- Consumes:
  - `Issues.KpiValue`/`KpiValues`/`KpiValuesPath`;
  - `Suppliers` (task 1);
  - `Reset.SyncCubes`;
  - `Product.Cubes`;
  - `Composer.Figure`/`Record`/`Filled`/`Format*`;
  - `Season.Active.Copy`;
  - `Store.Scene.ForDay`;
  - `Store.Game`;
  - `Advance.Settle`.
- Consumed-by:
  - 4.1 (the page renders `board` at the day's end and `result` at `seasonEnd`);
  - 6.x (Rush Week sets `rules.score.start` and reuses the board);
  - 7.1 (the dashboard shows the same score from `OcuRushLedger` and `start`; its test compares it with the board);
  - 8.2 (the demo).

### Extend, don't copy (Rule 2)
- `Suppliers.Overall` reads through `Issues.KpiValues`, as `OnTime` does, with the same checks.
- `Board` builds figures with `Composer.Figure`, `Record` and `Format*`, and fills lines with `Composer.Filled`.
- `Product.Cubes.SynchIssueCube` reuses `SynchAllCubes` (given the task), `RetryOnLock` and `CheckEventRows`.
- `Reset.SyncCubes` takes an optional cube list.
- `Store.Board` follows `Store.Consequence`.
- The loader's check follows `CheckDampScenes`.
- The KPI is one more `business` entry, applied by the existing `EnsureKpis` loop.

### Ledger (Rule 17)
- DW-107 (routed here): addressed. Reset syncs the product's issue cube after it deletes the game's issues (`Product.Cubes.SynchIssueCube`, letter (a)); AC 6 pins it. The board itself reads no issue cube; the dashboard (7.1) does.
- DW-108 (routed here): addressed. The score rule is decided (Design Notes 2) and recorded in `rules.score` and `Content.Score`; AC 4 and AC 5 pin it. Its public text is item 4.

**No network in tests:** no unit test, shell test, content-gate run or probe may reach the real forecast service. `GameCase` starts every test in recorded mode.

### Lead rulings (U-62, veto window; decided 2026-12-07)

Accepted as planned: Design Notes "For the lead's ruling" items 1 to 6, built exactly as written, with one condition on item 5.
- Item 1 (stored data): the KPI `OcuRushLedger` (business list, no issue, no `kpiConditions` key, label and 100-character description as written), `rules.score` `{start}` (fixture 100000) and its loader fault, `OcuRush_Store.Board` (unique `(Run, Day)`; made once by the first state read that finds the day settled; under the turn lock, never under the world lock; cleared by the store reset; `GameCase.Unclean` counts it), the inner shape of `board` and `result` (`docs/api.md` and `tests/contract/state-shape.json` change together), and the report's `scores` with its two fault texts.
- Item 2 (DW-108, the score rule): score = `rules.score.start` + the sum of every ledger line's signed amount, read as the unexpanded `OcuRushLedger` value. The task-1 KPI is shown on the board and in the result but is not scored.
- Item 3 (DW-107): one new lettered gateway method, `Product.Cubes.SynchIssueCube`, under AD-1 (a), called by the reset. **No new grant:** every role, `OcuRushEngine`'s exact list (`WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess`, owner condition U-47) and `OcuRushPlayer` stay exactly as at `a4d14f0`. If Task 1 shows the board's path needs any grant, stop `blocked` with the figures.
- Item 4 (public text): every text exactly as written in item 4. **The text is public and ruled: keep it word for word; any wording change the implementation needs goes back to the lead as `## Clarification Needed`.** No ASCII digit in text; every figure is a slot.
- Item 5 (timing test), **with a condition:** the test asserts the gate's limits (every scene ready within 4 s; each decision applied within 1 s), and the measured busiest-day figures are recorded in `## Verification` against the AD-17 targets (3 s for every scene, 2 s for each decision). A measured figure over 3 s or over 2 s is reported as a Rule 5 finding in `## Clarification Needed` or the review's findings, with the figures, never only as a DW-124 note. The targets never change.
- Item 6 (spine): the lead extended the "Content files" and "Product defects" rows (lint 0 findings).
- **Owner condition on U-62 (kept 2026-12-07, Planner relay, answer 2026-12-07T06:10:07Z#191): shown scores use thousands separators.** The `text` of the `score` and `start` figures (board and result), and so `{score}` and `{start}` in the result lines, is written with comma thousands separators and no currency sign: 100000 is "100,000"; a score with cents keeps them ("99,123.45"). Use or extend `Composer`'s formatters (Rule 2); the figure's `value` stays the number. Pin it in AC 1/AC 2's test (a fixture start of 100000 shows "100,000").

**No network in tests:** no unit test, shell test, content-gate run or probe may reach the real forecast service (`GameCase` starts every test in recorded mode).

**Print rule (every stage):** when a test or probe fails, send its output to a file under `/private/tmp/claude-501/s/409686680537/scratchpad/impl-3-4b/` (QA: `qa-3-4b/`; review: `cr-3-4b/`) and print only the failing test's name, the assertion's line number and codes.

## Verification

Run from `/Users/jbrandt/git/contests/contest-50/OcuRush`, and check `git rev-parse --show-toplevel` first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`. Never read or write `_bmad-output/unattended`, and never run `_bmad/scripts/unattended-inbox.sh`. Never `rm` a computed path (Rule 22): restore with `git checkout -- <file>` or `cp`. Pass all of this, the working directory and Rule 13's read-once rule to every subagent.
- Every command runs in the foreground with `timeout: 600000`, one class or batch per call, and each finishes under 150 s. Never use `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once.
- State-changing work runs only on `ocr-3-4b-*` stacks this run starts and removes, at most two at once, on 127.0.0.1. The dev slot `c50-rush-a` (`server` `ocurush-slot-a` on every MCP call) is for read-only probing. Touch no other instance.
- 🔒 Never print a credential value, an engine-log row's text, a capture's text, a failed assertion's text, a product error text, or any query result that could hold the service password. Print counts, booleans and codes, or text that `OcuRush.Product.Gateway.SecretIn` has cleared. When a test or probe fails, send its output to a file under `/private/tmp/claude-501/s/409686680537/scratchpad/<stage>-3-4b/` (`impl-3-4b/`, `qa-3-4b/`, `cr-3-4b/`), and print only names, line numbers and codes (for example `grep -oE '^FAIL [A-Za-z.]+'`). Pass this paragraph to any subagent.
- No unit test, shell test, content gate or probe reaches `api.weather.gov`. `GameCase` keeps starting every test in recorded mode.
- Unit tests assert timing only against the gate's limits, never the targets. A test that steps days in-process calls `Reset.SyncCubes()` after each day. A test that plays day 1 to its end chooses the humidity scene too, and days 2 and 3 the supplier scene.
- **Shared surfaces:**
  - `KpiDefinitions.business` (a second entry);
  - `Content.Rules` (`score`) and the loader's faults (`ContentLoader`'s seasons that list scenes);
  - the fixture's `season.json` (hash);
  - `FormatDollars` for negatives;
  - `Reset.SyncCubes`'s signature (optional argument);
  - `Product.Cubes`' members (`ProductMemberMap`, the letter test in `Gateway`);
  - the state's `board` and `result` (`State` l.40 and l.128, `StateRule`, `state-shape.json`);
  - the store tables (`GameCase.Unclean`);
  - `Boundary`'s scan list;
  - the play-through report (`scores`, rows, timings, hash);
  - the declared count, 548 → 557.
- Every test added or changed passes on a fresh environment, in either order.

**Tests** (548 → 557 declared; +9):
- **New** `Test/BoardRule.cls` (pure, +3):
  - `TestTheScoreIsTheStartPlusEveryLedgerLine` (`Score`; empty answers give zeros; a missing account is 0; an unknown account is an error; `today` picks the day's entry);
  - `TestTheBoardFiguresCarryTheirLabelsAndSources` (the nine slots in order; each label word for word; each source's path and field or rule; no result before the last day);
  - `TestTheResultLinesAreFilledWordForWord` (the four lines, exact, with sample figures; no ASCII digit in a template; `LINEMAX`).
- `Test/ComposerRule.cls` +1: `TestANegativeAmountIsWrittenWithItsSign`.
- **New** `Test/BoardScene.cls` (`Extends OcuRush.Test.SupplierSceneCase`, HTTP, +2):
  - `TestEachDayEndsWithItsBoardAndTheSeasonWithItsResult` (AC 1, AC 2; days 1-3; null at day 0 and while scenes are ready; independent reads; `AssertFits`);
  - `TestTheBoardIsMadeOnceAndANewGameClearsIt` (AC 3).
- **New** `Test/BusiestDay.cls` (`Extends OcuRush.Test.SupplierSceneCase`, HTTP, +1): `TestTheBusiestDayIsAnsweredWithinTheGateLimits` (AC 8; limits from `PlayThrough`'s parameters; prints nothing; the seconds go to the assertion message as numbers).
- `Test/ContentLoader.cls` +1: `TestAScoreRuleIsChecked` (AC 5).
- `Test/Reset.cls` +1: `TestAResetSyncsTheIssueCube` (AC 6). Inference: the product's minute task also syncs the cube, so a mutation run could pass by chance once in about 300. Run the mutation twice.
- Changed, with no count change: `GameCase.Unclean`, `Boundary`, `ProductMemberMap`, `ContentLoader`'s seasons, `State` (if a read is after the day settles), and `PlayThroughRun` (`scores`, one per game; no board or result fault).

**Commands:**
- (loop) `bash ci/stack.sh up 3-4b dev`. Expected: `project=ocr-3-4b-dev` and `web=127.0.0.1:<port>`.
  - Copy each changed file in with `docker compose -f docker-compose.yml -p ocr-3-4b-dev cp <file> iris:/opt/ocurush/<path>`, then `Do $SYSTEM.OBJ.Load("<path>","ck")` in `iris session IRIS -U SC`. In a session, use `$System.Status.IsOK(sc)`, since `$$$` macros do not expand there.
  - After the KPI list, a content change or `Rules`: `Do ##class(OcuRush.Install.Installer).ActivateSeason("fixture-3day")`, then `Reset`.
- (once) Task 1 (a) to (c) on `ocr-3-4b-dev`. Print only booleans, counts, labels, numbers, codes and ms.
- (loop) One class per call among `BoardRule`, `ComposerRule`, `ContentLoader`, `Reset`, `State`, `StateRule`, `Boundary`, `Clock`, `ProductMemberMap` and `Gateway`: `OCR_UNIT_STACK=ocr-3-4b-dev OCR_UNIT_CLASSES='<class>' bash ci/unit-test.sh > /private/tmp/claude-501/s/409686680537/scratchpad/impl-3-4b/<class>.txt 2>&1`. Print the exit code and the `unit:` counts line only. Record each class's time.
- (loop) One method per call for `BoardScene` and `BusiestDay`:

  ```
  printf 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"\nDo ##class(%%UnitTest.Manager).RunTest("Test:OcuRush.Test.<Class>:<Method>","/noload/nodelete/run")\nHalt\n' | docker compose -f docker-compose.yml -p <stack> exec -T iris iris session IRIS -U SC > /private/tmp/claude-501/s/409686680537/scratchpad/impl-3-4b/<Class>-<Method>.txt 2>&1
  ```

  Print only `grep -c 'All PASSED'` of the file.
- (once) Unit gate on a fresh `ocr-3-4b-f1` (`bash ci/stack.sh up 3-4b f1`), one call per batch, with output to the scratchpad, printing the exit code and counts only.
  - Batches:
    - `AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild WeatherRule HumidityRule LaterRule BoardRule`
    - `CustomCubes CustomObjects Gateway`
    - `Generator Installer Issues Kit ProductMemberMap`
    - `Production ResetRegistry SeasonActivation ServiceUser`
    - `WebApps WorldLock WorldPlan WorldRule`
    - `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule EngineLog`
    - `LaterNotCarried LaterRoles`
  - Each class alone: `Scene`, `SceneFinal`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`, `PlayThrough`, `PlayThroughFault`, `HumidityScene`, `HumidityCap`, `WeatherAhead`, `WeatherGuard`, `Weather`, `Advance`, `Routes`, `NextLot`, `ExpiryScene`, `Reset`, `World`, `Choice`, `ChoiceApplied`, `ChoiceAgain`, `ChoiceStale`, `PlayThroughRun`, `AdvanceRepair`, `SupplierOnTime`, `Slip`, `SupplierScene`, `SupplierSceneGames`, `BusiestDay`.
  - Per method, with the command above: `LaterScene` (4), `SupplierOnTimeGame` (4) and `BoardScene` (2).
  - A class or batch past 140 s is split. Expected: every call passes; 557 declared, and 557 run counting the per-method runs.
- (once) Hermeticity on `ocr-3-4b-f1` before it is removed:
  - run each `BoardScene` method alone in reverse order, then `BusiestDay`, `BoardRule`, `ContentLoader` and `Reset:TestAResetSyncsTheIssueCube`;
  - expected: pass; `Unclean()` ""; no `Board` row; mode `recorded`;
  - then `bash ci/stack.sh down ocr-3-4b-f1`.
- (once) Content gate on a fresh `ocr-3-4b-cg`:
  - `OCR_CONTENT_GATE_TIMEOUT=140 bash ci/content-gate.sh ocr-3-4b-cg fixture-3day > /private/tmp/claude-501/s/409686680537/scratchpad/impl-3-4b/content-gate.txt 2>&1`, then `bash ci/gate.sh content`. Expected: `PASS fixture-3day` and `PASS content`.
  - With `jq`, print only booleans, counts, numbers and `timings.*.max`:
    - 11 option ids taken;
    - `later` both applied at least once;
    - `unreachable`, `literal` and `faults` empty;
    - `scores` of length `games`, each a number;
    - `RushLedger` and `HumidityReading` rows;
    - `fingerprint` `starting`;
    - the three maxima inside their limits.
  - **Keep** the regenerated `content/fixture-3day/playthrough.json`. It is a real change: the season hash (`rules.score`), the new `scores` key and the timings. Then `bash ci/stack.sh down ocr-3-4b-cg`.
- (once) `bash ci/gate.sh shell` with no `ocr-*` project up. Expected: `PASS shell`, including the `state-shape.json` contract test.
- (once) Mutations (Rule 19). Load each from a scratchpad copy on `ocr-3-4b-dev`, never by editing the repository. Afterwards, reload the repository file and confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC 1: `Board.Compose` takes the account figures from the by-day answer → `BoardScene:TestEachDay…` red. `State.Read` leaves `board` null → the same test red.
  - AC 2: the `score` line is filled with `start` → `TestEachDay…` and `BoardRule:TestTheResultLines…` red.
  - AC 3: `Close` skips the `Has` check, so a second read builds again and fails at the unique index → `TestTheBoardIsMadeOnce…` red.
  - AC 4: `Score` drops `start` → `BoardRule:TestTheScore…` red. An unknown account is skipped → the same test red. `FormatDollars` as before → `ComposerRule:TestANegative…` red.
  - AC 5: the loader drops `CheckScoreRule` → `ContentLoader:TestAScoreRuleIsChecked` red.
  - AC 6: `Execute` skips `SynchIssueCube` → `Reset:TestAResetSyncsTheIssueCube` red (run twice).
  - AC 7: `Close` keeps no result on the last day → `PlayThroughRun` red (the fault "The season did not end at seasonEnd with a result."). `scores` omitted → `PlayThroughRun` red.
  - AC 8: `Close` with `Hang 1.2` → `BusiestDay` red.

**Records (implement stage):**
- Declared 557 (548 + 9), run 557 counting the per-method runs of `LaterScene` (4), `SupplierOnTimeGame` (4) and `BoardScene` (2). Class and batch times on a fresh `ocr-3-4b-f1` (seconds, each under 140): batch 1 (12 classes) 68; `CustomCubes CustomObjects Gateway` 102; `Generator Installer Issues Kit ProductMemberMap` 31; `Production ResetRegistry SeasonActivation ServiceUser` 12; `WebApps WorldLock WorldPlan WorldRule` 16; `ChoiceHosts ... EngineLog` 87; `LaterNotCarried LaterRoles` 55; `Scene` 67, `SceneFinal` 100, `SceneResponse` 67, `ChoiceConfirmed` 65, `ChoiceRepaired` 122, `PlayThrough` 60, `PlayThroughFault` 125, `HumidityScene` 79, `HumidityCap` 19, `WeatherAhead` 73, `WeatherGuard` 15, `Weather` 25, `Advance` 60, `Routes` 76, `NextLot` 51, `ExpiryScene` 64, `Reset` 31, `World` 19, `Choice` 92, `ChoiceApplied` 34, `ChoiceAgain` 85, `ChoiceStale` 69, `PlayThroughRun` 100, `AdvanceRepair` 3, `SupplierOnTime` 6, `Slip` 8, `SupplierScene` 95, `SupplierSceneGames` 57, `BusiestDay` 11; per method `LaterScene` 47, 47, 9 and 59, `SupplierOnTimeGame` 63, 32, 36 and 0, `BoardScene` 9 and 13.
- The first run of `Production ResetRegistry SeasonActivation ServiceUser` on `ocr-3-4b-f1` had 6 failed tests (all in `SeasonActivation`, from "SC_Data.DemandPlan holds 0 rows of the season; the generator wrote 1"). It did not repeat: the same batch passed on `f1` (twice) and on a fresh `ocr-3-4b-f2` after batches 1 to 3 in order (46 of 46). Cause not found; no file of this story touches the demand plan or the kit load.
- Hermeticity on `f1`: `BoardScene` in reverse order, `BusiestDay`, `BoardRule`, `ContentLoader` and `Reset:TestAResetSyncsTheIssueCube` each passed alone; afterwards `Unclean()` was "", the store held no `Board` row and the weather mode was `recorded`.
- Content gate on a fresh `ocr-3-4b-cg`: `PASS fixture-3day`, `PASS content`; 11 option ids taken, `later` both applied once, `unreachable`, `literal` and `faults` empty, `scores` 3 numbers for 3 games, `RushLedger` 9 and `HumidityReading` 3 rows, fingerprint `starting`; maxima 1.868 s, 0.608 s and 0.729 s. The kept `playthrough.json` changes the season hash (`rules.score`) and adds `scores` (88881.7, 87509.95, 84815.75); the three timing maxima were put back to the committed 2.248, 0.582 and 0.742 byte for byte.
- mutation: `Board.Compose` takes the account figures from the by-day answer -> `BoardScene:TestEachDayEndsWithItsBoardAndTheSeasonWithItsResult` red.
- mutation: `State.Read` leaves `board` null -> `BoardScene:TestEachDayEndsWithItsBoardAndTheSeasonWithItsResult` red.
- mutation: the `score` result line is filled with `{start}` -> `BoardScene:TestEachDayEndsWithItsBoardAndTheSeasonWithItsResult` and `BoardRule:TestTheResultLinesAreFilledWordForWord` red.
- mutation: `Close` skips the `Has` check -> `BoardScene:TestTheBoardIsMadeOnceAndANewGameClearsIt` red.
- mutation: `Score` drops `start` -> `BoardRule:TestTheScoreIsTheStartPlusEveryLedgerLine` red; an unknown account is skipped -> the same test red; `FormatDollars` as before -> `ComposerRule:TestANegativeAmountIsWrittenWithItsSign` red.
- mutation: the loader drops `CheckScoreRule` -> `ContentLoader:TestAScoreRuleIsChecked` red.
- mutation: `Reset.Execute` skips `SynchIssueCube` -> `Reset:TestAResetSyncsTheIssueCube` red, in two runs.
- mutation: `Compose` makes no result on the last day -> `PlayThroughRun:TestAPassingPlayThroughCoversEveryOptionAndWritesItsReport` red, with the fault "The season did not end at seasonEnd with a result."; `scores` left out of the report -> the same test red.
- mutation: `Close` with `Hang 1.2` -> `BusiestDay:TestTheBusiestDayIsAnsweredWithinTheGateLimits` red.
- mutation (review fix, Matrix "Nothing written", "Unknown account", "A read fails"): `Board.Settled` without `'failed'` in its NOT IN list -> `BoardScene:TestTheBoardIsMadeOnceAndANewGameClearsIt` red (a day of failed scenes has no board).
- mutation: `Board.Close`'s Catch returning `$$$OK` (error swallowed) -> `BoardScene:TestTheBoardIsMadeOnceAndANewGameClearsIt` red (the state read is not 500 `server-error`).
- mutation: `Board.Close`'s Catch keeping an empty board before it returns the error -> `BoardScene:TestTheBoardIsMadeOnceAndANewGameClearsIt` red (a board is kept after the failed read).
- mutation: `Board.Read` reading the task-1 KPI twice -> `BoardScene:TestTheBoardIsMadeOnceAndANewGameClearsIt` red (the delta of the task-1 reads is 2, not 1).
- mutation: `State.Read` showing the kept board and result also while the game is `resetting` -> `State:TestTheStateAtDayZeroAndDuringAStoppedReset` red.
- mutation (U-62 owner condition): `Composer.FormatScore` written without thousands separators (`Return $Number(score, 2)`) -> `BoardScene:TestEachDayEndsWithItsBoardAndTheSeasonWithItsResult` and `ComposerRule:TestANegativeAmountIsWrittenWithItsSign` (it pins `FormatScore`) red.
- Each of these mutations was loaded from a scratchpad copy on the throwaway `ocr-3-4b-p1`; afterwards the repository file was reloaded (the container file's checksum equals the repository file's), and `git status --short`, `git diff --stat` and the checksums of the changed files were unchanged. `BoardScene` (both methods, in either order) and `State` (12 of 12) pass with the review fixes; the failed-day part of `TestTheBoardIsMadeOnceAndANewGameClearsIt` ends with `Reset.ClearWork()`, so the clean-up does not wait the 40 seconds that processes of scenes set failed by SQL would keep it (the method takes 12 s).
- `bash ci/gate.sh shell` with no `ocr-*` project up: `PASS shell`, including the `state-shape.json` contract test; `bash ci/gate.sh content`: `PASS content`.
- Each mutation was loaded from a scratchpad copy on `ocr-3-4b-dev`; afterwards the repository files were reloaded, and `git status --short`, `git diff --stat` and `git diff` (and the checksums of the new files) were unchanged.

**Records (final gate):**
- Unit gate on a fresh `ocr-3-4b-f1`: every call exit 0, no failure. Declared 557, run 557 (323 in the 7 batches, 224 in the 29 single classes, 10 in the per-method runs). Seconds: batch 1 (12 classes, 91 tests) 66; `CustomCubes CustomObjects Gateway` (32) 101; `Generator Installer Issues Kit ProductMemberMap` (60) 25; `Production ResetRegistry SeasonActivation ServiceUser` (46) 12; `WebApps WorldLock WorldPlan WorldRule` (32) 16; `ChoiceHosts ... EngineLog` (58) 86; `LaterNotCarried LaterRoles` (4) 55; `Scene` 69, `SceneFinal` 99, `SceneResponse` 66, `ChoiceConfirmed` 62, `ChoiceRepaired` 127, `PlayThrough` 84, `PlayThroughFault` 128, `HumidityScene` 79, `HumidityCap` 23, `WeatherAhead` 66, `WeatherGuard` 15, `Weather` 44, `Advance` 59, `Routes` 77, `NextLot` 51, `ExpiryScene` 55, `Reset` 32, `World` 19, `Choice` 92, `ChoiceApplied` 43, `ChoiceAgain` 89, `ChoiceStale` 69, `PlayThroughRun` 90, `AdvanceRepair` 2, `SupplierOnTime` 6, `Slip` 9, `SupplierScene` 75, `SupplierSceneGames` 56, `BusiestDay` 14; per method `LaterScene` 46, 46, 8 and 55, `SupplierOnTimeGame` 77, 28, 33 and 0, `BoardScene` 15 and 12. The earlier `SeasonActivation` failure did not repeat (46 of 46 on the first run).
- Hermeticity on `f1`: `BoardScene` in reverse order (12 s, 14 s), `BusiestDay` (1 of 1), `BoardRule` (3 of 3), `ContentLoader` (17 of 17) and `Reset:TestAResetSyncsTheIssueCube` each passed alone; afterwards `Unclean()` was "", the `Board` table held 0 rows and the weather mode was `recorded`. `ocr-3-4b-f1` removed with `ci/stack.sh down`.
- Content gate on a fresh `ocr-3-4b-cg` (`ci/content-gate.sh` does not start the stack; the first call, made before `stack.sh up 3-4b cg`, exited 1 with "not running" and did nothing): 50 s, `PASS fixture-3day`, `PASS content`; `timings.*.max` advanceToReady 2.614 (limit 4), clickToApplied 0.548 (limit 1), reset 0.787 (limit 2); jq: 11 option ids taken (11 distinct), `later` both applied 1, `unreachable`, `literal` and `faults` empty, `scores` 3 numbers for 3 games (88881.7, 87509.95, 84815.75), `RushLedger` 9 and `HumidityReading` 3 rows, fingerprint `starting`. Only the three timing maxima differed from the pre-gate file (hash, `scores` and rows were equal), so the file was restored byte for byte (`cmp` equal) to the values 2.248, 0.582 and 0.742. `ocr-3-4b-cg` removed.
- `bash ci/gate.sh shell` with no `ocr-*` project up: `PASS shell`, `gate: 1 passed, 0 failed`, the `state-shape.json` contract test `ok`. The call ran past 180 s, so the harness moved it to the background; it ended by itself with exit 0 and was not re-submitted.
- `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls`: nothing named `ocr-3-4b-*`.

**Manual checks:**
- `git diff` touches no spine, `epics.md`, `ci/`, `ASSETS.md`, `Engine/ResetRegistry.cls`, `Install/CustomObjects.cls`, `Install/ProductionItems.cls`, `Product/Security.cls`, `Product/World.cls`, `Product/Gateway.cls` or `BI/`. `Install/KpiDefinitions.cls` changes only by the `ledger` entry and its doc.
- Every public text matches Design Notes 4 word for word. No ASCII digit appears in a template. No non-ASCII character appears in code.
- Record the timing test's measured seconds against the 3 s and 2 s figures. Recorded (implement stage, busiest day played three times over HTTP): every scene ready 1.72, 1.55 and 1.48 s after the advance against the 3 s figure (gate limit 4 s); each decision applied 0.094 to 0.228 s after its click against the 2 s figure (gate limit 1 s). Content gate maxima (final gate): advance to ready 2.614 s, click to applied 0.548 s, reset 0.787 s. No measured figure is over 3 s or over 2 s, so there is no Rule 5 finding.
- At the end, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-3-4b-*`.

**Records (code review, 2026-12-07; stacks `ocr-3-4b-dev`, `-unit`, `-f1`, `-cg`, `-cg2`, `-cg3`, `-cg4`, each started and removed by the review):**
- (QA) Files: `src/OcuRush/Test/BoardContract.cls` (+2), `BoardClose.cls` (+2), `BoardRoles.cls` (+2), `PlayThroughBoardFault.cls` (+2), the double `PlayThroughBoardDouble.cls` (no tests), and `ContentLoader:TestAMalformedScoreRuleIsRefused` (+1). Declared 557 + 9 = 566. QA's own mutation list was not recorded; each line below marked (QA) was applied, seen red and reverted by the review.
- mutation (QA): `KpiDefinitions` ledger `label` "OcuRush Ledger" -> `BoardContract:TestTheLedgerKpiIsDefinedAsRuled` red (definition re-ensured afterwards: `updated`, then `unchanged`).
- mutation (QA): the installed `state-shape.json` without `source` in the board figures' `required` -> `BoardContract:TestTheShapeFileDescribesTheBoardAndTheResult` red.
- mutation (QA): `Board.Close` without its `open` status guard -> `BoardClose:TestACloseMakesTheBoardOnlyForAnOpenSettledDayAndOnlyOnce` red.
- mutation (QA): `Store.Board.Has` reading `WHERE Day = ?` (no run) -> `BoardClose:TestTheStoreKeepsOneBoardForEachRunAndDay` red.
- mutation (QA): `Turn.Serve`'s `state` action without `Board.Close` -> `BoardRoles:TestTheBoardIsMadeUnderTheEngineRoleForThatCallOnly` red.
- mutation (QA): `Reset.Execute` without the issue-cube sync -> `BoardRoles:TestANewGameOverHttpSyncsTheIssueCubeAndLeavesNoBoard` red.
- mutation (QA): `PlayThrough.CheckBoard` without the board check -> `PlayThroughBoardFault:TestADayWithNoBoardIsAFault` red.
- mutation (QA): `PlayThrough.CheckBoard` answering "" for a missing result -> `PlayThroughBoardFault:TestASeasonWithNoResultIsAFault` red.
- mutation (QA): `Content.Score.start` without `[ Required ]` -> `ContentLoader:TestAMalformedScoreRuleIsRefused` red.
- mutation (review, AD-4): `Compose` with `Set tStart = 100000` -> `BoardRule:TestTheScoreIsTheStartPlusEveryLedgerLine` red.
- mutation (review, AC 4): `Board.Result` filling lines with `..#LINEMAX * 100` -> `BoardRule:TestTheResultLinesAreFilledWordForWord` red.
- mutation (review, AC 4): `Compose` making the result from the day before the last -> `BoardRule:TestTheBoardFiguresCarryTheirLabelsAndSources` red.
- mutation (review, AC 6, DW-107): `Reset.Execute` calling `SyncIssueCube` before `ClearIssues` -> `Scene:TestAResetClearsTheWorkAfterTheMarkAndAgainAfterTheIssues` red.
- mutation (review, AC 7): `CheckBoard` taking the `start` figure as the score -> `PlayThroughRun:TestAPassingPlayThroughCoversEveryOptionAndWritesItsReport` red; taking the score's `text` -> the same test red (three type assertions).
- mutation (review): `Close` reading with no run (`..Read("", ...)`) -> `BoardScene:TestTheBoardIsMadeOnceAndANewGameClearsIt` red (one assertion, the run count).
- mutation (review): `Board.Settled` answering 0 for a day with no scene -> `BoardClose:TestACloseMakesTheBoardOnlyForAnOpenSettledDayAndOnlyOnce` red.
- Every mutation was loaded from a scratchpad copy; afterwards the repository file was reloaded (container and repository checksums equal) and `git status --short` was unchanged.
- The implement stage's failure injection is self-contained: a copy of `BoardScene` that throws right after `InsertLedger` and the cube sync left, after the test's own teardown, 0 ledger rows of the unlabeled account, 0 ledger rows, 0 `Board` rows and `Unclean()` "" (the teardown's reset restores `SC_Data.RushLedger`).
- DW-107 measured: after day 1's advance and raise, a `SynchIssueCube` made the issue cube list the 2 game issues; after a reset the cube held 0 facts (`SC.Data.Issue` keeps `DSTIME = AUTO`).
- Unit gate on a fresh `ocr-3-4b-f1` built from the final tree: 566 declared, 566 run, 0 failed at the end. Seconds: batch 1 (13 classes, `BoardContract` added, 94 tests) 68; `CustomCubes CustomObjects Gateway` 102; `Generator Installer Issues Kit ProductMemberMap` 23; `Production ResetRegistry SeasonActivation ServiceUser` 11; `WebApps WorldLock WorldPlan WorldRule` 17; `ChoiceHosts ... EngineLog` 86; `LaterNotCarried` 10; `LaterRoles` 47; `Scene` 69; `SceneFinal` 101; `SceneResponse` 67; `ChoiceConfirmed` 62; `ChoiceRepaired` 123; `PlayThrough` 59; `PlayThroughFault` 130; `HumidityScene` 71; `HumidityCap` 20; `WeatherAhead` 70; `WeatherGuard` 14; `Weather` 26; `Advance` 61; `Routes` 79; `NextLot` 52; `ExpiryScene` 54; `Reset` 31; `World` 19; `Choice` 91; `ChoiceApplied` 33; `ChoiceAgain` 84; `ChoiceStale` 69; `PlayThroughRun` 114 (red) then 103 (green); `AdvanceRepair` 2; `SupplierOnTime` 6; `Slip` 9; `SupplierScene` 74; `SupplierSceneGames` 55; `BusiestDay` 14; `BoardClose` 4; `BoardRoles` 18; `PlayThroughBoardFault` 27; per method `LaterScene` 46, 47, 9, 59, `SupplierOnTimeGame` 63, 29, 33, 1, `BoardScene` 13 (made once, first) and 34 (each day, second).
- `PlayThroughRun`'s first run failed on one timing only: one advance 10.543 s to every scene ready (limit 4 s); the run then wrote no report, which its other assertions saw. Re-run alone: 2 of 2. See the routed Rule 5 finding in `### Review Findings` (DW-124).
- Hermeticity on `f1`: `BoardScene` ran in reverse order (made once, then each day); afterwards `Unclean()` was "", 0 `Board` rows, 0 ledger rows, weather mode `recorded`.
- Busiest day (`BusiestDay`), against AD-17's 3 s and 2 s: on `ocr-3-4b-dev` every scene ready 1.677 s, decisions applied 0.161 and 0.200 s; on the fresh `f1` 1.806 s, 0.171 and 0.233 s. No figure over 3 s or 2 s.
- Content gate, `PASS fixture-3day` and `PASS content` each time, 11 option ids taken, both later effects applied, `unreachable`, `literal` and `faults` empty, `scores` 88881.7, 87509.95, 84815.75, 9 `RushLedger` and 3 `HumidityReading` rows, fingerprint `starting`. Maxima (advanceToReady, clickToApplied, reset; limits 4, 1, 2 s): on the final tree, fresh `ocr-3-4b-cg3` 1.887, 0.648, 0.794 s and fresh `ocr-3-4b-cg4` 2.214, 0.566, 0.815 s; before the review's last engine change (the reset step wrapper), fresh `ocr-3-4b-cg` 2.388, 0.598, 0.772 s and `ocr-3-4b-cg2` 2.635, 0.588, 0.879 s. Each run changed only the three timing maxima, so `playthrough.json` was restored byte for byte to `cb9f6de`'s (`cmp` equal).
- Timing paths (inference from the measurements): the board is made by the state read that first finds the day settled, so it adds its 50 to 75 ms to the click-to-applied reading of each day's last scene (clickToApplied 0.566 to 0.648 s here, 0.505 to 0.582 s in 3.4), and nothing to the advance (during the next day's polls `Close` stops after two or three store reads) or to the reset beyond the issue-cube sync (3 to 30 ms).
- `bash ci/gate.sh shell` with no `ocr-*` project up: `PASS shell`, `gate: 1 passed, 0 failed`, 235 `ok`, 0 `not ok`, the `state-shape.json` contract test `ok`. The call passed the harness's 180 s and was moved to the background; it ended by itself with exit 0 and was not re-submitted.
- Grants: `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` passed on `ocr-3-4b-dev` and on the fresh `f1`; `BoardRoles` checks the player role holds exactly `%DB_SC:R`; `Product/Security.cls` is unchanged since `5f92a87`. No grant was added.
- `ci/stack.sh names` lists no `ocr-3-4b-*` project at the end.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** `GET /state` now shows the day's board once every scene of the day is applied or failed, and at the season's end the result with its four lines. The board is made once by the first state read that finds the day settled (`Engine.Board.Close`, called by `Turn` after `Settle`), kept in the new store table `OcuRush_Store.Board`, and cleared with the store. The score rule is the season's `rules.score.start` plus the sum of every ledger line (the new business KPI `OcuRushLedger`); shown scores use thousands separators (U-62 owner condition). The reset now syncs the product's issue cube (`Product.Cubes.SynchIssueCube`, letter (a)). The play-through checks every day's board and every game's result and reports `scores`. No grant was added and no role changed.

**Files changed.**
- `src/OcuRush/Engine/Board.cls` (new), `src/OcuRush/Store/Board.cls` (new): the board, the result and their store.
- `src/OcuRush/Content/Score.cls` (new), `Content/Rules.cls`, `Content/Loader.cls`, `content/fixture-3day/season.json`: the score rule and its loader check.
- `src/OcuRush/Install/KpiDefinitions.cls`: the `ledger` business KPI.
- `src/OcuRush/Product/Cubes.cls`, `Engine/Reset.cls`: `SynchIssueCube`, the reset's issue-cube sync, `SyncCubes` with an optional cube list.
- `src/OcuRush/Engine/Suppliers.cls`, `Engine/Composer.cls`, `Engine/Turn.cls`, `Engine/State.cls`, `Engine/PlayThrough.cls`: the supplier overall read, signed dollars and score text, the closing read, the state's board and result, the play-through checks and `scores`.
- `docs/api.md`, `tests/contract/state-shape.json`, `docs/handoff/platform-facts.md`, `content/fixture-3day/playthrough.json` (hash and `scores`; timings restored): the contract, the facts and the report.
- Tests: `Test/BoardRule.cls`, `Test/BoardScene.cls`, `Test/BusiestDay.cls` (new); `ComposerRule`, `ContentLoader`, `Reset`, `State`, `GameCase`, `Boundary`, `ProductMemberMap`, `PlayThroughRun`, `ResetWorkDouble` (changed). Declared 548 to 557.

**Review findings.** Patches applied: 4 (2 medium: the failure/retry, failed-scene and empty-ledger pins in `BoardScene`, and the resetting read in `State`; 2 low: the exact call-log deltas, and the `mutation:` lines). Deferred: none. Rejected: 17, each with its reason in the Review Triage Log (spec-bound texts and behaviors, theoretical guards, and three that the code refutes).

**Follow-up review recommended:** true. Two medium patches landed, and the failure-injection assertions (an unlabeled-account ledger line written through `Product.World.InsertLedger`, then removed) were checked only by their own mutation runs and the final gate, with no second review.

**Verification performed.** Unit gate on fresh `ocr-3-4b-f1`: every batch and class green, 557 declared and 557 run, every call under 140 s; hermeticity run green (`Unclean()` empty, no `Board` row, mode `recorded`); content gate on `ocr-3-4b-cg` `PASS fixture-3day` and `PASS content`; `bash ci/gate.sh shell` `PASS shell`; all Rule 19 mutations demonstrated red and reverted. Timings against the AD-17 figures: every scene ready 1.48 to 1.72 s (3 s figure, 4 s gate limit); each decision applied 0.094 to 0.228 s (2 s figure, 1 s gate limit); content gate maxima 2.614 s, 0.548 s and 0.787 s. No figure is over its target, so there is no Rule 5 finding. No stack named `ocr-3-4b-*` remains.

**Residual risks.** A `SeasonActivation` batch failed once on the first run (6 tests, "DemandPlan holds 0 rows") and did not repeat in three later runs; the cause was not found. `ci/gate.sh shell` runs past 180 s, longer than the 150 s per-command limit in this spec's brief. The board is made only on a state read, so a client that advances without reading the state gets no board for that day (ruled).
