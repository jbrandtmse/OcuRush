---
title: "Story 3.4b: The day's board and the season's result"
type: 'feature'
created: '2026-12-06'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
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

## Spec Change Log

- 2026-12-07 (lead, after the hold): U-62 kept by the owner's delegation with a condition: shown scores use thousands separators (Lead rulings).

## Review Triage Log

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

**Manual checks:**
- `git diff` touches no spine, `epics.md`, `ci/`, `ASSETS.md`, `Engine/ResetRegistry.cls`, `Install/CustomObjects.cls`, `Install/ProductionItems.cls`, `Product/Security.cls`, `Product/World.cls`, `Product/Gateway.cls` or `BI/`. `Install/KpiDefinitions.cls` changes only by the `ledger` entry and its doc.
- Every public text matches Design Notes 4 word for word. No ASCII digit appears in a template. No non-ASCII character appears in code.
- Record the timing test's measured seconds against the 3 s and 2 s figures.
- At the end, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-3-4b-*`.

## Auto Run Result

Status: ready-for-dev
Blocking condition: none
