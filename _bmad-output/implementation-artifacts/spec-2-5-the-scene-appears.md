---
title: 'Story 2.5: The scene appears (first child of the planned 2.5 split: the scene process writes the scene)'
type: 'feature'
created: '2026-12-04'
status: 'done'
baseline_revision: '5b0bb2e56b7e498c0a36112ed9f48106994d1161'
baseline_commit: '5b0bb2e56b7e498c0a36112ed9f48106994d1161'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/docs/handoff/platform-facts.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** An advance raises the day's issue (2.4c), but no analysis process exists. The KPI names no `analysisService`, so every scene fails after 10 s and no player ever sees a scene. Reset also does not handle the waiting processes and workflow tasks that a scene process will leave: measured, three resets left three waiting processes and three tasks. The production installer adds missing items only, so a changed class, pool size or enabled flag is never applied (DW-44). DW-73 (an orphan `created` analysis blocks every later analysis) has no test. Story 2.5 as written is too large for one pass (Design Notes, "Split"). This spec plans its first child: the server side of the scene. `GET /state` and the state contract go to the sibling 2.5b.

**Approach:**
- Add the production host `OcuRush Scene` (`OcuRush.Production.SceneProcess`), which the product runs as the expiry KPI's `analysisService`.
- It looks up its scene by the issue's record uid, and a new composer (`OcuRush.Engine.Composer`) fills every slot from the product through the gateway, with its source.
- It writes the scene into the issue's analysis and options, keeps the composed view in `Store.Scene`, and waits on a task to `OcuRush Workflow`.
- `Settle` stamps the analysis status on demand and marks the scene `ready` when its issue reaches `workflow`.
- Reset purges the OcuRush queues, removes waiting OcuRush processes and their tasks, and the fingerprint counts zero tasks and processes.
- The production items are reconciled (DW-44).

## Boundaries & Constraints

**Always:**
- **The scene process** (`OcuRush.Production.SceneProcess`, extends `Ens.BusinessProcess`, plain ObjectScript, no BPL). Item `OcuRush Scene`, pool `max(3, maxScenesPerDay + 1)` (AD-15): 4 on `fixture-3day`. Its `OnRequest(pRequest As SC.Core.BP.Message.IssueAnalysisRequest, ...)` does, in order:
  1. Ends with `$$$OK`, writing nothing and sending no task, while `Reset.InProgress()`.
  2. Reads the issue `pRequest.issueId` through `Dataset.GetRecord("issues", …)` (REST). Its `impactedObjectId` is the scene id.
  3. Ends the same way when no `Store.Scene` row has that `SceneId`, or the row's `Run` is not `Reset.Run()` (stale work, AD-5).
  4. Keeps `IssueUid`, `SceneId` and `Run` as process properties, for 2.6.
  5. `Composer.Compose(scene, .view)`: the content scene is the row's `ContentId`. The process never calls `Scenes.Choose` and never picks a scene.
  6. `Store.Scene.KeepView(sceneId, run, view)`: one SQL `UPDATE … WHERE SceneId = ? AND Run = ?`. 0 rows means the process ends as in step 3.
  7. `Product.Analysis.WriteScene(pRequest.issueAnalysisId, pRequest.targetProcess, view, .task)`, letter (b).
  8. `..SendRequestAsync("OcuRush Workflow", task, 1, "decision")`.

  An error is returned as the status, so the analysis fails and the scene fails after 10 s. `OnResponse` returns `$$$OK` and touches nothing (2.6 adds the decision). The process never opens the issue object (`SC.Data.Issue`, `uidIndexOpen`, `getImpactedObject`, `syncLatestAnalysisToIssue`): measured, none of these is needed for the issue to reach `workflow`.
- **The composer** (`OcuRush.Engine.Composer`).
  - `Compose(scene As OcuRush.Store.Scene, Output view As %DynamicObject) As %Status` resolves exactly the slots of `Vocabulary.Slots(kind)` plus `date`. Each gateway call has the context `{run, day, eventUid}`, so the call log holds the scene's calls. The pure `Fill(contentScene, figures, Output view)` does the rest.
  - Expiry figures, from the event's lead lot (`GetRecord("rushevents", sceneId)` → `payload` → `lot`, `item`):

    | Slot | Value | Source |
    | --- | --- | --- |
    | `item` | `products/<item>.name` | the record |
    | `lot` | the lot's `uid` | the record |
    | `units` | `productinventories/<lot>.quantity` | the record |
    | `expiresOn` | the first 10 characters of `productinventories/<lot>.expirationDate` | the record |
    | `daysLeft` | days from `Clock.Today()` to `expiresOn` | game rule |
    | `value` | `units` × unit cost, rounded to cents | game rule |
    | `date` | `Clock.Today()` | game rule, "the game date" |

    The unit cost is the sum of `value` over the sum of `quantity` of `GET purchaseorderlines?productId=<item>` (one page, lines with quantity above 0).
  - Text forms: units and day counts as whole numbers with comma grouping (`1,804`); dollars as `$7,667.24`; dates as `January 3, 2027`.
  - `view` = `{sceneId, run, contentId, kind, art, mood, situation, stakes, recommendation, options: [{id, letter, label, outcome}], figures: [{slot, value, text, source}]}`.
    - Options keep content order, with letters `A`, `B`, `C`.
    - A record source is `{method, path, field}`. A game-rule source is `{rule: <plain words>, from: [<paths>]}`.
  - Each of these is an error naming the scene and nothing is written: an unfilled or unknown slot; a filled text longer than its product field (situation and stakes 512, recommendation 128, label 64, outcome 512); a part with no purchase-order line.
- **Writing the analysis** (`OcuRush.Product.Analysis`, new, extends `Gateway`). `WriteScene(analysisId, processName, view, Output task)`, letter (b), opens the analysis and sets:
  - `processName`;
  - `rootCauseAnalysis` = situation, `impactAnalysis` = stakes, `recommendation`;
  - `supportingData` = `{"sceneId", "run", "art", "mood"}`;
  - one `ActionScenario` per option: `optionNumber` = its letter, `optionName` = label, `description` = outcome, `feasibility` 1, `recommended` 0.

  It saves the analysis and returns a `EnsLib.Workflow.TaskRequest` with `%Actions` = the letters joined by `,`, `%Subject` = the scene id and `%Message` = the situation. `severity` and `urgency` are not set.
- **Readiness** (`Engine.Advance.Settle`, extended). On an `open` day, for each `raised` scene, read its issue:
  - When the issue is `open` and its `latestAnalysis.status` is `running custom bp`, call `Analysis.StampAnalyses()` once per `Settle` (letter (a): `SC.Core.Tasks.CheckIssueAnalysisStatus`), then read it again.
  - Issue `workflow`: `MarkReady` under the world lock sets `ready` only if the scene is still `raised` in the same run.
  - Otherwise, once `SCENESECONDS` (10) have passed (or the counter went backwards), any status but `workflow`, or a 404, gives `failed` with `FAILEDTEXT`, as today.

  `Store.Scene.Status` goes `raising` → `raised` → `ready` | `failed`. The day gate is unchanged: only `failed` releases a scene, so a `ready` scene holds the day until 2.6 applies a choice (AD-16).
- **Analysis service.** `Install.KpiDefinitions` expiry gets `"analysisService": "OcuRush Scene"`. `ActivateSeason` updates the product's definition (a PUT, `updated`), and phase 2 starts the analysis.
- **Production items (DW-44).** `Install.ProductionItems` lists `OcuRush Scene` (class `OcuRush.Production.SceneProcess`). Its pool comes from `ProductionItems.List(maxScenes = 0)` as `max(3, maxScenes + 1)`. `StepProduction` passes the active season's `maxScenesPerDay` when one is active, and `ActivateSeason` calls `EnsureProductionItems(List(<the season's maxScenesPerDay>))` after `EnsureKpis`. `EnsureProductionItems` also does two things:
  - It sets an existing listed item's `ClassName`, `PoolSize` and `Enabled` (1) to the list, reporting each as `<item> <Property> <old> -> <new>`.
  - It calls `UpdateProduction(30)` while the production runs, whenever something changed or `Ens.Director.ProductionNeedsUpdate()` says the running production differs from the saved one, reporting `running production updated`.
- **Reset** (AD-5, (g)). New public `Reset.ClearWork()` calls `Analysis.ClearSceneWork(.cleared)`, which does, in order:
  1. `Ens.Queue.AbortQueue` for each item named in `ProductionItems.List()` that is in the production and whose `Ens.Queue.GetCount` is above 0;
  2. `%DeleteId` of every `Ens.BusinessProcess` whose `%ConfigName` starts `OcuRush ` and `%IsCompleted` = 0;
  3. `%DeleteId` of every `EnsLib.Workflow.TaskResponse` whose `%RoleName` is `OcuRush Workflow`, with its `EnsLib.Workflow.Worklist` rows first.

  `Execute` runs `ClearWork` after `Mark` (AD-5's step 2) and once more after `ClearIssues`. The second pass takes any work a process started during the reset; it finds nothing in the measured runs.
- **The fingerprint** adds `tasks` (`Analysis.TaskCount()`, the `OcuRush Workflow` task rows) and `processes` (`Analysis.WaitingProcessCount()`), both (g), and both 0 at the start. The fingerprint does not count options (U-19). `Issues.OptionCount()` (g, all `ActionScenario` rows; it checks reset's deletion like `AnalysisCount`) is what tests count them with.
- **Engine access (veto window; measured):**
  - `Security.ENGINERESOURCES` becomes `%DB_SC:RW,%Ens_Queues:W`, needed by `AbortQueue`.
  - `ENGINEGRANTS` gains `SELECT ON Ens.BusinessProcess;SELECT ON EnsLib_Workflow.TaskResponse;SELECT ON EnsLib_Workflow.Worklist;SELECT ON Ens.MessageHeader`.
  - Without `SELECT ON Ens.MessageHeader`, `CheckIssueAnalysisStatus` under the engine role marked the analysis `failed` and returned OK.
- Destructive work runs only on throwaway `ocr-2-5-*` stacks bound to 127.0.0.1. Read-only probing on the dev slot `c50-rush-a` uses profile `ocurush-slot-a` and names the namespace on every call.

**Never:**
- No `GET /state`, `phase`, `real` block, `tests/contract/state-shape.json` or `docs/api.md` change (2.5b). No choice route, no `OnResponse` logic, no `WorkflowActionStatus` call, no `Decision` (2.6).
- No issue object opened by the process or by anything it calls. No content chosen outside the day step. No world lock taken by the process.
- No user added to the `OcuRush Workflow` role, and no new role or grant beyond those listed. No `%All` and no credential-store access for the engine role. `OcuRushPlayer` is unchanged.
- No REST, cube or production call under the world lock (`MarkReady` is a store write only). No clock read outside tests, apart from the existing entries.
- No change to `irislib/`, `irissys/`, `_bmad/`, `.claude/`, `CLAUDE.md`, the spine or `epics.md` (the lead makes the suggested edits).

## I/O & Edge-Case Matrix

Measured on `ocr-2-5-measure` with a scratch process built like the one above (Design Notes).

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Scene written | New game; advance day 1 | The product runs `OcuRush Scene` for `OCR-<run>-D1-expiry-1`. The analysis holds the filled `expiry-whole-lot` texts and options A, B and C, and there is one task of role `OcuRush Workflow` with `%Actions` `A,B,C` and one waiting `OcuRush Scene` process. After a `Settle`, the issue and its analysis are `workflow` and the scene is `ready`. Measured 0.6-1.1 s from the advance's start | — |
| Ready within 2 s | Warm instance; advance, then `Settle` every 0.1 s | Every scene of day 1 is `ready` at most 2 s after the advance started (AD-17) | Fails past 2 s |
| Figures | Day 1's view | `units` 1804 `"1,804"` from `GET …/productinventories/<lot>` `quantity`; `item` "Roasted Cinnamon Almonds (8 oz)" from `GET …/products/PART010` `name`; `daysLeft` 20 (game rule); `value` from the purchase-order lines (game rule); every slot in the texts has one figure | — |
| Reset after a scene | A `ready` scene: 1 waiting process, 1 task, 3 options | `NewGame` gives 0 processes, 0 tasks, 0 options and 0 analyses, and the starting fingerprint; it took 0.36 s with a scene | — |
| DW-73 | `Queue Issue Analysis` held at 30 s; advance (analysis `created`); new game; interval back to 1 s; advance | No analysis is left after the reset. The later analysis reaches `workflow` (measured 1.1 s) | — |
| Stale or resetting | The scene row is gone, from another run, or the game is `resetting` when the process runs | The process ends: no view, no analysis text, no task, no waiting process | No error |
| Without stamping | No `Settle` call | The analysis stays `running custom bp` and the issue `open` until the product's minute task (measured) | — |
| Request-path stamping without `Ens.MessageHeader` | The engine role lacks the grant | The analysis is marked `failed` and OK is returned (measured): the grant is required | — |
| DW-44 drift | Saved `OcuRush Scene` pool 1, class wrong, or disabled; or saved = list but running pool differs | `EnsureProductionItems` reports each change, saves, and updates the running production; afterwards 4 alive jobs and `ProductionNeedsUpdate` = 0 | — |
| Too long | A filled text over its product field | The composer errors naming the scene and field; nothing is written | Scene fails after 10 s |

</intent-contract>

## Code Map

- **New** `src/OcuRush/Production/SceneProcess.cls`, as in Boundaries. `src/OcuRush/Production/` holds only `.gitkeep` today. Seed: the spike's `Spike.Scene` (outside the repo, `game-spike/spike/src/Spike/Scene.cls`). Keep its shape, but put all product calls behind `Product.Analysis` and do not call `syncLatestAnalysisToIssue`.
- **New** `src/OcuRush/Engine/Composer.cls`: `Compose`, the pure `Fill`, and pure `FormatUnits`, `FormatDollars`, `FormatDate` and `DaysBetween`. It reads content only through `Season.Active.Copy` (`sceneObjects`, matched by `id` = `ContentId`). The content fields are `Content/Scene.cls` (`situation`, `stakes`, `recommendation`, `art`, `mood`, `options`) and `Content/Option.cls` (`id`, `label`, `outcome`). The slots come from `Content/Vocabulary.cls:40` `Slots(kind)`.
- **New** `src/OcuRush/Product/Analysis.cls` (extends `Gateway`):
  - `WriteScene` (b);
  - `StampAnalyses()` (a);
  - `ClearSceneWork(Output cleared)` (g), where `cleared` = `{queues, processes, tasks}`;
  - `WaitingProcessCount()` (g) and `TaskCount()` (g).

  Output of the product calls is captured like `Production.EnsureProductionItems` (`CaptureStart`/`CaptureStop`).
- **Changed** `src/OcuRush/Product/Issues.cls`: new `OptionCount()` (g), beside `AnalysisCount` (l.158). `DeleteGameAnalyses` (l.104) already deletes each analysis's options first (measured: no option outlived its analysis).
- **Changed** `src/OcuRush/Product/Production.cls`:
  - `EnsureProductionItems` (l.21-73): reconcile `ClassName`/`PoolSize`/`Enabled` in the existing-item branch (l.33-41); after the save, the update condition (l.62-66) also checks `ProductionNeedsUpdate`. Doc updated.
  - `DriftQueueAnalysisInterval(live As %Boolean = 0)` (l.172), test support (h): when `live`, it also updates the running production.
  - New `DriftSceneItem(poolSize, className, enabled, live = 0)`, test support (h).
- **Changed** `src/OcuRush/Install/ProductionItems.cls` (XData l.11-21): the `OcuRush Scene` entry. **Changed** `src/OcuRush/Install/ListData.cls:9`, or an override in `ProductionItems`: `List(maxScenes = 0)` applies the scene pool rule.
- **Changed** `src/OcuRush/Install/Installer.cls`: `StepProduction` (l.216-227) passes the active season's `maxScenesPerDay`; `ActivateSeason` (l.388, after `EnsureKpis`) ensures the items with the season's pool; its `Production:` line is unchanged when nothing changes.
- **Changed** `src/OcuRush/Install/KpiDefinitions.cls`: `analysisService` on expiry.
- **Changed** `src/OcuRush/Store/Scene.cls`:
  - `Status` doc, adding `ready`;
  - new `Property View As %String(MAXLEN = 32000)` (JSON text of the composed view);
  - `ClassMethod KeepView(sceneId, run, view) As %Integer` (rows updated; dynamic SQL, `SQLCODE` checked).
- **Changed** `src/OcuRush/Engine/Advance.cls`: `Settle` (l.225-253) as in Boundaries; new private `MarkReady(sceneId, run)` built like `MarkFailed` (l.351). The class doc and `FAILEDTEXT` stay. `Raise` (l.205-211) is unchanged: it starts the analysis once `AnalysisService` names one.
- **Changed** `src/OcuRush/Engine/Reset.cls`: `Execute` (l.73-92) adds `ClearWork` at both places; new public `ClearWork()`; the class doc lists the step.
- **Changed** `src/OcuRush/Engine/Snapshot.cls`: `Fingerprint` (l.160) adds `tasks` and `processes`, and its doc (l.140-145).
- **Changed** `src/OcuRush/Product/Security.cls`: `ENGINERESOURCES` (l.30) and `ENGINEGRANTS` (l.39) as in Boundaries. `EnsureEngineAccess` already applies both.
- **Tests:**
  - **New** `src/OcuRush/Test/Scene.cls` (extends `GameCase`).
  - **New** `src/OcuRush/Test/ComposerRule.cls` (pure, no instance).
  - **Changed** `Test/Advance.cls`:
    - `TestAnIssueNotAtWorkflowAfterTenSecondsFailsItsScene` (l.274) must not get a real analysis. It advances through a new `Test.AdvanceNoSceneDouble` (extends `Engine.Advance`; overrides only `AnalysisService` with `AdvanceDouble`'s missing process, and keeps `SCENESECONDS` 10), so the 10 s rule is still timed for real.
    - `TestASceneWhoseIssueReachedTheWorkflowStaysRaised` (l.334) becomes `TestASceneWhoseIssueReachedTheWorkflowIsReady`.
  - **Changed** `Test/Production.cls`: `CheckListedConfiguration` (l.58) expects the active season's pool, plus two new tests.
  - **Changed** `Test/Issues.cls:138`: the definition carries `analysisService`.
  - **Changed** `Test/WebApps.cls:115,138`: the engine role's resources and privileges.
  - **Changed** `Test/Routes.cls`: two new tests; helpers `Request`/`Post` (l.39, l.64).
  - **Changed** `Test/Boundary.cls`: new `TestTheSceneProcessNeverOpensTheIssueObject`.
  - **Changed** `Test/ProductMemberMap.cls`: map and totals for `Analysis`, `OptionCount` and `DriftSceneItem`.
  - **Changed** `Test/Clock.cls` `Allowed` (l.42): `OcuRush.Test.Scene` timing helper, `call timing`.
  - **Changed** `Test/GameCase.cls`: `Unclean` names `tasks` and `processes` when they differ (they are fingerprint keys already).
- `docs/handoff/platform-facts.md`: a new section "The scene process (measured, Story 2.5)" with the facts in Design Notes; classes cited by name only.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Product/Analysis.cls`, `Product/Issues.cls` -- the (a), (b) and (g) product side -- AD-1.
- `src/OcuRush/Engine/Composer.cls` -- slots through the gateway with sources -- AD-8, AD-6.
- `src/OcuRush/Store/Scene.cls`, `src/OcuRush/Production/SceneProcess.cls` -- the process and its view -- AD-2.
- `src/OcuRush/Install/KpiDefinitions.cls`, `Install/ProductionItems.cls`, `Install/ListData.cls`, `Install/Installer.cls`, `Product/Production.cls` -- the item, its pool and reconciling -- AD-15, DW-44.
- `src/OcuRush/Engine/Advance.cls` -- stamping and `ready` -- AD-16, AD-17.
- `src/OcuRush/Engine/Reset.cls`, `Engine/Snapshot.cls`, `Product/Security.cls` -- reset's work clearing, fingerprint, engine access -- AD-5, AD-13.
- `src/OcuRush/Test/ComposerRule.cls` -- pure tests:
  - `TestFillFillsEverySlotWithItsText`;
  - `TestFormsOfUnitsDollarsAndDates`;
  - `TestAnUnknownOrUnfilledSlotIsAnError`;
  - `TestATextOverItsProductFieldIsAnError`;
  - `TestTheFixtureScenesFitTheProductFields` (every fixture text and option, filled with the widest figures the fixture can give, fits).
- `src/OcuRush/Test/Scene.cls` -- one test per row of the matrix that needs an instance:
  - `TestTheSceneProcessWritesTheSceneAndWaits`;
  - `TestEverySceneIsReadyWithinTwoSeconds`;
  - `TestTheViewHoldsEveryFigureWithItsSource`;
  - `TestAResetClearsTheScenesWorkAndOptions`;
  - `TestAResetRightAfterAnAdvanceLeavesNoOrphan` (DW-73);
  - `TestAStaleOrResettingRequestWritesNothing`.
- `src/OcuRush/Test/Production.cls` -- DW-44:
  - `TestADriftedItemIsReconciled`;
  - `TestAnOutOfDateRunningProductionIsUpdated`.
- `src/OcuRush/Test/Routes.cls` -- real HTTP (Rule 3):
  - `TestAdvanceRouteBringsTheSceneToTheWorkflow`: `POST /day/advance` (200); then `POST /day/advance` again every 0.3 s for at most 3 s. Each one runs `Settle` under the engine role, which stamps, and answers `409 day-in-play`. The test stops once the scene is `ready`, and asserts the issue (`GetRecord`) is `workflow` with options A to C;
  - `TestNewGameRouteClearsTheScenesWork`: after a `ready` scene, `POST /game` answers 200; tasks, processes, options and analyses are 0, and the fingerprint is the starting one.
- `src/OcuRush/Test/Advance.cls`, `Issues.cls`, `WebApps.cls`, `Boundary.cls`, `ProductMemberMap.cls`, `Clock.cls`, `GameCase.cls` -- as in the Code Map.
- `docs/handoff/platform-facts.md` -- the measured facts.

**Review patches (fresh patch pass; each test change carries its `mutation:` line in `## Verification`):**
- Patch A, `src/OcuRush/Test/Advance.cls`:
  - add `TestAReadySceneIsNotFailedPastTenSeconds`: advance with the real `Advance`, wait until the issue is at `workflow` (stamp through `Settle`, before it marks ready is not needed), shift `RaisedAt` back 11 s, `Settle`, and the scene is `ready` (restore the old test's coverage);
  - `TestAnAdvanceRaisesTheDaysIssue`: the last `Settle` assertion becomes "the scene is not failed" (`raised` or `ready`), since the product may already have taken the issue.
- Patch B, `src/OcuRush/Test/Scene.cls`: `TestAResetRightAfterAnAdvanceLeavesNoOrphan` and `RunStale` assert that the held analysis is `created` (poll the product's issue analysis status through an existing helper, else a (g) helper in `Test.Issues`) before the reset or the stale change, after waiting for the interval change to take effect.
- Patch C, `src/OcuRush/Test/Production.cls`: a pure test of `ProductionItems.List` (0, 1 and 2 give 3; 5 gives 6); `TestADriftedItemIsReconciled` drifts live (`DriftSceneItem(..., 1)`) so its alive-job assertion can fail.
- Patch D, `src/OcuRush/Test/ComposerRule.cls`: the `DayOneFigures` comment says the set is shaped like day 1's figures, with its own fixture numbers.
- Patch E, `src/OcuRush/Test/Scene.cls`: the `TaskResponse` reads filter on `%RoleName`.
- Patch F: `mutation:` lines for the changed or added tests of A and C, and for `TestAnIssueNotAtWorkflowAfterTenSecondsFailsItsScene` (the elapsed-time condition removed).

**Acceptance Criteria:**
- AC 1 (AD-2, AD-1 (b)): Given a new game, when day 1 is advanced and the product runs `OcuRush Scene`, then the issue's analysis holds the `expiry-whole-lot` situation, stakes and recommendation, filled from the product, and options A, B and C with the content's labels and outcomes. The process waits on one task of role `OcuRush Workflow` with `%Actions` `A,B,C`. No issue object is opened, and the content scene is the row's `ContentId` (`TestTheSceneProcessWritesTheSceneAndWaits`, `Test.Boundary:TestTheSceneProcessNeverOpensTheIssueObject`).
- AC 2 (AD-8): Given the composed scene, when its view is read from `Store.Scene`, then every slot that appears in its texts has one figure with its value, text and source: a documented REST path and field, or a labeled game rule. The call log holds those calls with the run, day and event uid (`TestTheViewHoldsEveryFigureWithItsSource`, `Test.ComposerRule`).
- AC 3 (AD-16, AD-17): Given a warm instance, when an advance runs and `Settle` is called, then every scene of the day is `ready` at most 2 s after the advance started. A scene whose issue is not at `workflow` 10 s after phase 2 is still `failed` (`TestEverySceneIsReadyWithinTwoSeconds`, `Test.Advance:TestASceneWhoseIssueReachedTheWorkflowIsReady`, `TestAnIssueNotAtWorkflowAfterTenSecondsFailsItsScene`).
- AC 4 (AD-5, U-18, U-19): Given a `ready` scene, when a new game starts (in-process and over `POST /ocurush/api/game`), then no `OcuRush` queue holds a message, no `OcuRush` process waits, no `OcuRush Workflow` task, option or analysis is left, and the fingerprint (with `tasks` 0 and `processes` 0) is the starting one (`TestAResetClearsTheScenesWorkAndOptions`, `Test.Routes:TestNewGameRouteClearsTheScenesWork`).
- AC 5 (DW-73): Given an analysis still `created` right after an advance, when a new game starts, then no analysis is left. A later game's analysis then reaches `workflow` within 3 s (`TestAResetRightAfterAnAdvanceLeavesNoOrphan`).
- AC 6 (DW-44, AD-15): Given an `OcuRush Scene` item whose saved class, pool or enabled flag differs from the list, or a running production older than its saved configuration, when `EnsureProductionItems` runs, then it reports each change and the running item has the listed class and `max(3, maxScenesPerDay + 1)` alive jobs (`TestADriftedItemIsReconciled`, `TestAnOutOfDateRunningProductionIsUpdated`, `TestListedItemsPresent`, `TestRestartKeepsConfig`).
- AC 7 (AD-13): Given a player request, when it advances, settles and starts a new game after a scene, then it succeeds through `OcuRushEngine` for that call only. The role holds exactly `%DB_SC:RW,%Ens_Queues:W` and the listed privileges (`Test.Routes:TestAdvanceRouteBringsTheSceneToTheWorkflow`, `TestNewGameRouteClearsTheScenesWork`, `Test.WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess`).
- AC 8 (stale work, AD-5): Given a scene row gone, of another run, or a game `resetting`, when the process runs, then it writes no view, no analysis text and no task, and leaves no waiting process (`TestAStaleOrResettingRequestWritesNothing`).
- AC 9 (Integration, Rule 1): Given an installed instance, when `POST /ocurush/api/day/advance` is sent, then the product (`Run Issue Analysis`) consumes `OcuRush Scene`, which consumes `Engine.Composer` and `Product.Analysis`. The observable effects are the issue at `workflow` with the scene's options (read with `GET /api/SC/scdata/v1/issues/<uid>`) and the scene `ready` (`Test.Routes:TestAdvanceRouteBringsTheSceneToTheWorkflow`).
- AC 10 (static): Given the tree, when `Test.Boundary`, `Test.Reset`, `Test.Clock` and `Test.ProductMemberMap` run, then every new product call is in a lettered `OcuRush.Product.*` method, no world-lock region calls the product, and the only new clock read is the `Test.Scene` timing helper. `gate.sh shell`, `unit` and `install` each print `PASS`.

### Review Findings

Code review, 2026-12-04 (first review; `{review_mode}` full; baseline `5b0bb2e`, HEAD `9a39359` plus QA's uncommitted tests). Layers, every one a subagent with no model override (full-opus): Blind Hunter, Edge Case Hunter, Verification Gap, Acceptance Auditor; none changed the tree. 31 raw findings, 22 after grouping: 13 patched (1 high, 5 medium, 6 low, 1 lead-directed doc), 1 deferred to an existing ledger entry, 12 rejected (4 false, 8 low). Rule 15 fields are severity / fix-risk / footprint / spec-status. Patches were run on the throwaway stack `ocr-2-5-cr` (removed): `Test.Advance` 26 (twice), `Scene` 11, `Routes` 13, `Production` 10 (twice), `Boundary` 13, `Reset` 17, `Issues` 7, `Gateway` 15, `ComposerRule` 5, `Clock` 3, `ProductMemberMap` 2, all passed; the mutations are in `## Verification`.

- [x] [Review][Patch] Tests read interoperability tables by SQL, outside a lettered gateway method (AD-1: tests get no package exemption; AC 10) [src/OcuRush/Test/Scene.cls:57] -- high / low (two gateway reads and their callers) / in-story / clear. `Test.Scene.Requests` counted `Ens.MessageHeader` rows and two tests read `EnsLib_Workflow.TaskResponse`. Fix: `Product.Analysis.SceneRequestCount(status)` and `Product.Analysis.Tasks()`, both (g), used by `Test.Scene` and `Test.Routes`; the member map lists them (65 methods). The letter scan only saw SQL on `SC_` schemas: `Test.Boundary` now also flags SQL text on `Ens`, `Ens_*` and `EnsLib_*` schemas (parameter `SQLSCHEMA`, five new fixtures), so a test that reads such a table again fails `TestRealTreeHasNoFindings`. (acceptance-auditor)
- [x] [Review][Patch] The marks under the world lock re-check a copy this process already holds, not the stored row [src/OcuRush/Engine/Advance.cls:393] -- medium / low / in-story / clear. `%OpenId` returns the instance in memory (`Settle`'s loop still holds the last scene, a test may hold one), so `MarkReady`/`MarkFailed` re-checked the first read and their `%Save` could write an old `View` back over the one `KeepView` stored. The same root cause sat in `MarkOpen` (game and scenes, held by `Raise`) and in `Commit`'s authoritative refusal check (the game, held by `Advance`). Fix: one `MarkScene(sceneId, run, status, message)` replaces the near-copies `MarkReady` and `MarkFailed` and checks `raised` and the run; it, `MarkOpen` and `Commit` `%Reload` the rows under the lock. Four pins in `Test.Advance` (two new mark tests, `TestPhaseOneReadsTheGameAgainUnderTheLock`, the held game in `TestOpeningTheDayDoesNothingWhenTheGameMovedOn`); the lock-region message in `Test.Reset` names `MarkScene`. Not reachable from a player request today, since the turn lock serializes them (inference). (QA finding; verification-gap; blind-hunter)
- [x] [Review][Patch] DW-78: `Raise` answers 500 on a phase-2 rerun while the scene process runs the analysis, and the ledger's suggested fix (read through the issues list) cannot work [src/OcuRush/Engine/Advance.cls:215] -- medium / low / in-story / clear. Measured on `ocr-2-5-cr`: a list row carries no analysis field (its `processName` is the KPI's service, set at raise), the single read answers 500 while the analysis is `running custom bp`, and `runissueanalysis` answers 400 "... is still running" while it is `created` or `running custom bp` but starts a second analysis once it is at `workflow`. Fix: `Raise` keeps the single read for `latestAnalysis`; on HTTP 500 it sends the start, and the product's 400 still-running refusal (after any read) counts as started; `Issues.StartAnalysis` returns the HTTP status. This also covers any phase-2 failure after the first start (a multi-scene day) and the product's own minute task starting the analysis first. Pin: `TestRerunningPhaseTwoWhileTheSceneProcessRunsStartsNoSecondAnalysis` through the new double `Test.AdvanceSceneDouble`. Ledger: DW-78 `resolved-by:2-5-the-scene-appears`. (lead; blind-hunter)
- [x] [Review][Patch] Rule 2 near-copy: the lock scan of the scene process repeats the issue-object scan's class loop [src/OcuRush/Test/Boundary.cls:627] -- medium / low / in-story / clear. Fix: both tests call one `ScanSceneClasses(classes, pattern, .scanned, .process)`. (blind-hunter)
- [x] [Review][Patch] `TestAnOutOfDateRunningProductionIsUpdated` counts jobs before the production reports them, and its setup check passes with no job (`$Length("", ",")` is 1) [src/OcuRush/Test/Production.cls:194] -- medium (Rule 19: acts before the system signals ready) / low / in-story / clear. Fix: both counts go through `AliveJobs`. (edge-case-hunter; verification-gap; blind-hunter)
- [x] [Review][Patch] The exact option counts of `Test.Scene` and `Test.Routes` assume an empty option table that no setup checks [src/OcuRush/Test/GameCase.cls:157] -- medium (Rule 19 hermeticity) / low / in-story / clear. Fix: `GameCase.Unclean` names any option the product holds (outside the fingerprint, which keeps U-19), so a test starts only from 0 options. (verification-gap)
- [x] [Review][Patch] The alive-jobs assertion of `TestActivatingTheSeasonPutsThePoolOfTheSceneItemBack` cannot fail: the drift was saved only [src/OcuRush/Test/Production.cls:161] -- low / low / in-story / clear. Fix: the drift is live and the one-job start is asserted. (verification-gap)
- [x] [Review][Patch] No test fails a scene whose issue is at a status other than `open` or `workflow` [src/OcuRush/Test/Advance.cls:391] -- low / low / in-story / clear. Fix: `TestASceneWhoseIssueIsClosedFails` (issue patched to `closed`). (verification-gap)
- [x] [Review][Patch] The pure pool test computes its expected values with the code's own formula [src/OcuRush/Test/Production.cls:124] -- low / low / in-story / clear. Fix: the expected pools are the literals 3, 3, 3, 4 and 6. (blind-hunter)
- [x] [Review][Patch] `Analysis.Ids` does not check `SQLCODE` after reading its rows [src/OcuRush/Product/Analysis.cls:164] -- low / low / in-story / clear (Conventions "Product defects": check `SQLCODE` after every statement). Fix: the check after the loop, as `Issues.DeleteGameAnalyses` does. (edge-case-hunter; blind-hunter)
- [x] [Review][Patch] The `Test.Production` class doc says one test restarts a running host; three do [src/OcuRush/Test/Production.cls:4] -- low / low / in-story / clear. Fix: the doc names them. (edge-case-hunter; blind-hunter)
- [x] [Review][Patch] The composer's "there is no game date" error cannot be reached for an expiry scene, since the expiry figures use the date first [src/OcuRush/Engine/Composer.cls:73] -- low / low / in-story / clear. Fix: the date is checked before any figure is read. (blind-hunter)
- [x] [Review][Patch] `docs/handoff/platform-facts.md`, possible product defect 1 [docs/handoff/platform-facts.md:122] -- lead-directed. It now names the filed tracker report (InterSystems community sco-bug-reports issue 14) and the measured calling user and roles (`ocrprobe`, `OcuRushEngine` and `OcuRushPlayer`, `SELECT ON Ens.MessageHeader` revoked), the analysis status before (`running custom bp`) and after (`failed`, `ERROR #5001: Error getting status of Custom BP run`; the issue `open`), and what `OnTask()` returns (`1`); with the grant given back, `workflow`. The DW-78 facts are added to the same section.
- [x] [Review][Defer] A stale, gone or resetting request ends the scene process with a bare OK and no trace, where AD-5 says such work is refused and logged [src/OcuRush/Production/SceneProcess.cls:26] -- deferred: medium / med / out-of-footprint / clear; the root cause is DW-68 (no `OcuRush.Engine.Log` exists yet), so the ledger has `occurrence=2-5-the-scene-appears` on DW-68 (escalated, burndown). (acceptance-auditor)

Rejected:
- `false` -- Settle aborts on a failed list read, also for a scene younger than 10 s (edge-case-hunter): a loud failure on a product fault the code is not shown to reach; `TestASceneWhoseIssueCannotBeReadStaysRaised` pins that settling returns the read's error.
- `false` -- `ReadIssue` takes row 0 while the scene process wants exactly one row (blind-hunter): the `uid` filter narrows the list (measured: an unknown uid lists no row) and `uid` is the issue's primary key, so the list holds at most one row.
- `false` -- `ResetWorkDouble.cls` is untracked (acceptance-auditor): QA's files stay uncommitted by design; the lead commits them.
- `false` -- AC tests without a `mutation:` line (verification-gap): every AC has a demonstrated mutation; Rule 19 asks one per AC.
- `low` -- `WriteScene` does not capture output (acceptance-auditor): it runs only in the production job, where nothing reaches a reply, and no output from it was shown; reopen_if the product's option or analysis save is seen to write to the device.
- `low` -- `ProductionNeedsUpdate` for an item outside the list makes every run update the production (edge-case-hunter): the contract says exactly this (Boundaries, DW-44), as the earlier triage found.
- `low` -- a purchase-order line with no value understates the unit cost (edge-case-hunter): every measured line carries a value; the guard is not worth it; reopen_if a season's dataset holds a line with an empty value.
- `low` -- `ForActiveSeason` throwing in `OnAfterOneTest` would skip the clean-up (edge-case-hunter): no test of those classes leaves the season unreadable; reopen_if one does.
- `low` -- `ReadyThroughRoutes` stops with `<INVALID OREF>` when the first advance fails (edge-case-hunter): the test still fails, at the line; a guard adds nothing a reader needs.
- `low` -- the Auto Run Result says `ClearWork` clears options and still lists DW-79 as deferred (edge-case-hunter; acceptance-auditor): a fix would edit the implement stage's report; the code's doc is right, and DW-79 is now `resolved-by:2-5-the-scene-appears` in the ledger (QA's held-queue tests and mutations).
- `low` -- the 500 of `GET issues/<uid>` is missing from the suggested spine edits (acceptance-auditor): a spine edit is the lead's (Rule 20); passed to the lead.
- `low` -- the spec's `deferred: []` does not match the Auto Run Result (acceptance-auditor): the lead harvested both items into the ledger (DW-78, DW-79); no code change.

## Spec Change Log

- 2026-12-04, implement stage (measured on throwaway stacks; the contract block is unchanged):
  - Reading an issue: as the service user, `GET issues/<uid>` answers 500 while the issue's latest analysis is `running custom bp` (see `docs/handoff/platform-facts.md`, "The scene process"), so `SceneProcess` step 2 reads the issue through `Dataset.ListRecords("issues", …, {"uid": <issueId>})`, and `Settle` reads each scene's issue the same way (an empty list is "gone"). The list carries `status` and no `latestAnalysis`, so `Settle` runs `StampAnalyses()` once per call whenever a scene of the open day is `raised`, instead of only when the analysis is `running custom bp`. No grant is added for the service user.
  - `Advance.Settle`: any issue status but `workflow` fails the scene after 10 s, as the contract says; `Raise` is unchanged.
  - Shared surfaces updated: `ci/install-test.sh` (the `Production:` line now also says `added OcuRush Scene`), `Test.Advance` (`AdvancedDayOne` takes the advancing class; the three failure tests and the 10 s test advance through `Test.AdvanceNoSceneDouble`), `Test.GameCase.FingerprintDifferences` (`tasks`, `processes`).
  - `ProductionItems` also has `ForActiveSeason()` (`List` with the active season's `maxScenesPerDay`), which `StepProduction` and the production tests use.
  - `EnsureProductionItems` reports `running production updated` only when `ProductionNeedsUpdate` says the running production was behind the saved one, so a saved-only correction (`TestDriftedSettingIsCorrected`) still reports one change.

- 2026-12-04 (lead): accepted the implement-stage deviation as intent-preserving (Rule 5 tier 1): the service user's `GET issues/<uid>` answers 500 while a custom analysis runs, so the scene process and `Settle` read issues through the issues list, and `Settle` stamps once per call whenever a scene is `raised`. The observable outcomes of the ACs are unchanged.

## Review Triage Log

### 2026-12-04 - Review pass
- verdicts: 42 findings - high 0, medium 10, low 30, false 2, maybe-false 0
- findings:
  - `[low]` `[reject]` BH1 Settle aborts when `StampAnalyses` returns an error - it fails loudly (the advance is refused with the error) and the stamp's failure cannot be shown to be reachable; the silent-`failed` case needs the grant, which the role holds (Routes mutation).
  - `[medium]` `[patch]` BH2 the "ready past 10 s is not failed" test was replaced and the order of the `workflow` check against the timer is unpinned - patch A.
  - `[false]` `[reject]` BH3 the unreadable-issue test may no longer exercise its path - the uid `not a uid` is refused by the gateway before sending, so `Settle` returns an error and the test passed on the stack.
  - `[low]` `[reject]` BH4 the whole running production is updated when `ProductionNeedsUpdate` is 1 - the contract says exactly this (Boundaries, DW-44).
  - `[medium]` `[patch]` BH5 the pool rule has one tested input and the drift assertion cannot fail - patch C.
  - `[low]` `[patch]` BH6 the `DayOneFigures` comment claims what `Compose` makes - comment reworded (patch D); the one-page limit (177-184 lines per part) and the unfiltered PO status are rejected, `reopen_if` a part holds 1,000 lines.
  - `[low]` `[reject]` BH7 the composer's reason is not carried to the scene - the contract has the scene fail after 10 s with the generic text; the reason is in the production log.
  - `[low]` `[reject]` BH8 a process past the reset check can still write - AD-5's second `ClearWork` pass takes it; `reopen_if` 2.7's play-through finds a task or process after a reset.
  - `[low]` `[reject]` BH9 a starting snapshot from before this story lacks `tasks` and `processes` - fresh installs take the snapshot with the new keys; `reopen_if` an instance is upgraded in place.
  - `[low]` `[reject]` BH10 names repeated as literals - the process and the item lists name the same two strings; no divergence exists now, and the fix is a rename pass.
  - `[medium]` `[defer]` EC1 `Raise` reads one issue with `GetRecord` and so answers 500 on a phase 2 rerun after the analysis started - real (platform-facts), narrow (only after `MarkOpen` failed), recoverable within the product's minute task; the fix needs another way to tell the issue has an analysis. Deferred.
  - `[low]` `[reject]` EC2 `StampAnalyses` error aborts `Settle` - same as BH1.
  - `[low]` `[reject]` EC3 the list filter may not be exact - `Raise` relies on the same filter (`impactedObjectId`, exactly one expected); `reopen_if` a list answers another issue.
  - `[low]` `[reject]` EC4 in-flight process and reset - same as BH8.
  - `[low]` `[reject]` EC5 a process writing for a `failed` or earlier-day scene - needs a process slower than 10 s; the next reset removes its task and process.
  - `[low]` `[reject]` EC6 `Clock.Today()` against the scene's day - `Compose` runs within a second of the advance and the day gate holds the day.
  - `[low]` `[reject]` EC7 a delivered-twice request would write a second set of options - the product sends one request per analysis; no repeat was seen.
  - `[low]` `[reject]` EC8 `supportingData` over its field - art and mood are short content ids; `TestTheFixtureScenesFitTheProductFields` covers the fixture.
  - `[low]` `[reject]` EC9 an event payload with no item or lot - the detector writes both, and `GetRecord` answers an error naming the path.
  - `[low]` `[reject]` EC10 one page of purchase order lines - same as BH6.
  - `[low]` `[reject]` EC11 expired lot, fractional units or a bad date - the detector picks lots 19 to 21 days out with whole units.
  - `[low]` `[reject]` EC12 `ClearSceneWork` deletes a process that is running - same as BH8, the second pass.
  - `[low]` `[reject]` EC13 `MarkFailed` could overwrite a kept view - `MarkFailed` runs at 10 s, the view is kept within 1 s; failed scenes need no view.
  - `[low]` `[reject]` EC14 an old starting snapshot - same as BH9.
  - `[low]` `[reject]` EC15 a huge `maxScenes` - the season validates `maxScenesPerDay`; not reachable from a player request.
  - `[medium]` `[patch]` EC16 `TestAnAdvanceRaisesTheDaysIssue` can see `ready` at its immediate `Settle` - patch A.
  - `[medium]` `[patch]` EC17 the removed ready-past-10-s test - same as BH2, patch A.
  - `[low]` `[reject]` EC18 "running production updated" appears after a change of our own - the contract says it appears whenever `ProductionNeedsUpdate` says so.
  - `[low]` `[reject]` EC19 the doc claim "a process that starts while the game is resetting" - it states only the start, which the code and `TestAStaleOrResettingRequestWritesNothing` pin.
  - `[false]` `[reject]` EC20 the spec lists `Install/ListData.cls` - the Code Map reads "or an override in `ProductionItems`", which is what the diff does.
  - `[medium]` `[patch]` VG1 no test combines more than 10 s with an issue at `workflow` - same as BH2, patch A.
  - `[medium]` `[defer]` VG2 no test holds a message in an `OcuRush` queue, and neither `ClearWork` pass has its own pin - the contract records that no request can hold a message on demand; a test needs a disabled item that receives a request. Deferred.
  - `[medium]` `[patch]` VG3 the DW-73 test (and `RunStale`) never assert the held analysis is `created`, so they can pass for the wrong reason - patch B.
  - `[medium]` `[patch]` VG4 the pool rule is checked at one input, and the alive-job assertion in the drift test cannot fail without `live` - patch C.
  - `[low]` `[reject]` VG5 no test makes `Compose` fail through the process - the pure rules pin the errors (`Fill`); the process returns the status by one `$$$ThrowOnError`; `reopen_if` a composer error leaves a half scene.
  - `[low]` `[reject]` VG6 `ReadIssue` takes the first row - same as EC3.
  - `[low]` `[reject]` VG7 the AD-2 scan covers four classes - the contract names a static check; `reopen_if` a callee of the process opens the issue.
  - `[medium]` `[patch]` VG8 `TestAnAdvanceRaisesTheDaysIssue` timing - same as EC16, patch A.
  - `[low]` `[patch]` VG9 unfiltered counts of `TaskResponse` in `Test.Scene` - patch E (filter by role).
  - `[low]` `[patch]` VG10 pinning tests without a `mutation:` line - lines for the changed and new tests of patches A and C (patch F); AC 8's other guards and the grants are rejected: each AC has its demonstrated mutation (Rule 19 asks one per AC).
  - `[low]` `[reject]` VG11 a weak negated conjunction in `TestEnsureEngineAccessRepairsDrift` - the shape is older than this story; its other assertions (the revoked INSERT) pin the drift.
  - `[low]` `[reject]` IA the audit is descriptive: the player-visible surface is 2.5b by the split, and the in-process and store surface is where 2.5 puts its ACs. The two deviations from the contract (list read of the issue, stamping on every `Settle` with a raised scene) are in the Spec Change Log; both keep the contract's observable results.

## Design Notes

**Governing ADs:**
- AD-2 (the scene process, the two phases, never opening the issue object);
- AD-1 (letters (a) stamping, (b) writing the analysis, (g) deleting processes and tasks, (h) items; documented REST for every read);
- AD-5 (reset's purge, abort and fingerprint; stale work);
- AD-6 and AD-8 (slots from the vocabulary; figures with sources);
- AD-15 (item and pool);
- AD-16 (`failed` at 10 s; the day gate);
- AD-17 (advance to ready ≤ 2 s);
- AD-13 (engine access for one call);
- AD-19 (`Clock.Today()` only);
- AD-3 and AD-7 (consumers).

Conventions: Concurrency (no product call under the lock), Player-request privileges, Product defects, Public text, Output, Engine state.

**Measured while planning** (throwaway `ocr-2-5-measure`, 2026-12-04, removed; the dev slot was not used). A scratch process built like the one above (`Ens.BusinessProcess`, analysis opened by `issueAnalysisId`, three `ActionScenario`, `SendRequestAsync` of a `TaskRequest` to `OcuRush Workflow`) was added as `OcuRush Scene`, and `analysisService` was set through `EnsureKpiDefinition` (`updated`).
- **Flow:**
  - The product's `Run Issue Analysis` sends `SC.Core.BP.Message.IssueAnalysisRequest` (`issueId` = the issue uid, `issueAnalysisId`, `targetProcess`) about 0.05 s after `Queue Issue Analysis` picks the `created` analysis (1 s poll).
  - After `OnRequest` the analysis is `running custom bp` and the issue `open`. They stay so until stamping: `SC.Core.Tasks.CheckIssueAnalysisStatus.OnTask()` took 1-2 ms, and then the issue and analysis were `workflow`, with `workflowId` = the `TaskResponse` ID.
  - Stamping called inside `OnRequest` left `running custom bp`, because the task does not exist yet.
  - The issue object was never opened (no `syncLatestAnalysisToIssue`). `GET issues/<uid>` showed `latestAnalysis` with our texts, `supportingData` and the three scenarios.
- **Timing:** from the advance's start to `workflow`, 0.61 s, 0.62 s, 0.80 s and 1.06-1.14 s (the 1 s poll's phase). The advance itself took 0.18-0.23 s warm and 1.04 s cold.
- **The workflow operation:**
  - `OcuRush Workflow` (`AutoCreateRole` 1) logs `ErrNoUsersFound` (an error entry) for each task, since the role has no users. The task (`TaskResponse`, `%Status` `Unassigned`, `%RoleName` `OcuRush Workflow`, `TaskStatus_Source` `OcuRush Scene`) is still made, and no `Worklist` row exists.
  - Not changed here: adding a user is a new grant, and the decision goes through `completeissueworkflow` (2.6; the tracker repro saw it work with no users).
- **Leftovers:**
  - Three new games with a scene each left three waiting processes (`Ens.BusinessProcess`, `%ConfigName` `OcuRush Scene`, `%IsCompleted` 0) and three open tasks.
  - The options of earlier games were gone (`DeleteGameAnalyses` deletes them); the live analysis held 3.
  - `%DeleteId` of the two waiting processes and the three tasks took 0.03 s, logged nothing in the next 3 s, and the next game's scene ran normally.
  - `EnsLib.Workflow.Engine.CompleteTask(task, "")` instead resumed the process with `Cancelled` in 0.04 s. Deleting was chosen (decision 4).
- **Engine role** (a scratch `Turn` action under an unauthenticated application like `/ocurush/api`):
  - `CompleteTask` and `%DeleteId` of a task worked with `%DB_SC:RW`.
  - `AbortQueue` was refused (`ERROR #940`) without `%Ens_Queues:W`.
  - SQL on `Ens.BusinessProcess`, `EnsLib_Workflow.TaskResponse` and `ActionScenario` gave -99 without grants.
  - With `%Ens_Queues:W` and `SELECT` on the first two, all worked.
  - `CheckIssueAnalysisStatus` returned OK but marked the analysis `failed`, until `SELECT ON Ens.MessageHeader` was granted too; then it gave `workflow`. Roles after the call equaled roles before.
- **DW-73:**
  - With `Queue Issue Analysis` at 30 s (`DriftQueueAnalysisInterval` plus `UpdateProduction`), an analysis started after an advance was still `created` 3 s later. `NewGame` (0.63 s) left 0 analyses.
  - `EnsureProductionItems` put the interval back (8 ms), and the next game's analysis reached `workflow` 1.1 s after its advance.
  - A reset 0.22 s after a start (analysis `running custom bp`) left 0 analyses too.
- **DW-44:** a saved `PoolSize` change made `Ens.Director.ProductionNeedsUpdate` return 1 ("Job … needs to be terminated"). `UpdateProduction(30)` (9 ms) made it 0, with the listed number of alive jobs.
- **Data:**
  - `GET products/PART010` gives `name` "Roasted Cinnamon Almonds (8 oz)" and no cost field.
  - The lead lot `productinventories/6742eed0-28ce-41d8-9e13-4f691b079fe2` gives `quantity` 1804 and `expirationDate` `2027-01-03T11:24:00Z`.
  - The kit's purchase-order lines carry `Value` and `Quantity` (the spike's unit cost). That every fixture item has one is an inference; the implement stage measures PART010, PART012 and PART011 first.
  - The event's `payload` holds `item`, `lot`, `units`, `expiresOn`, `daysLeft` and `lots`.
- **Inference (not measured):** `%DeleteId` of a waiting process under the engine role. The route test shows it.

**Decided in-stage (small, reversible, inside this story):**
1. A plain `Ens.BusinessProcess`, not BPL: it is what was measured, and it compiles no generated classes for `Test.Boundary` to scan.
2. The process opens no issue object at all, before or after a decision. Its read of the issue is REST.
3. Stamping (a) runs in `Settle` on the request path, only when a `raised` scene's analysis is `running custom bp`.
4. Waiting processes are deleted, not cancelled: deleting is synchronous (no wait in reset, AD-17's 1 s), and a cancelled process would run 2.6's `OnResponse` for a game that is gone.
5. `ClearWork` runs at AD-5's step 2 and again after `ClearIssues`. The process takes no work while the game is `resetting` or for a stale or missing scene.
6. Option letters A to C in content order, outcome as the description, none recommended: the engine never chooses.
7. `severity` and `urgency` are left unset, since no game rule gives them. The task's subject is the scene id, and its message is the situation (content text).
8. The unit cost comes from the part's purchase-order lines, labeled as a game rule. `date` and `daysLeft` are game rules over `Clock.Today()`.
9. The scene pool follows AD-15 through `List(maxScenes)`, set when a season is activated, so no class holds a season fact.
10. A filled text longer than its product field is an error, never cut short: text claims only what the product does.
11. `Issues.OptionCount` is a (g) check, like `AnalysisCount`, because tests get no exemption and test support may name only (h) or (i).
12. The DW-73 test holds the analysis `created` by drifting the poll interval live (test support (h)), so the case is deterministic, and `EnsureProductionItems` puts it back.
13. Between 2.5 and 2.6, a `ready` scene holds day 1: no route can apply a choice yet. Tests that advance past day 1 use the doubles.

**Lead rulings (2026-12-04, unattended):** split accepted (decide, U5; `epics.md` holds 2.5 and 2.5b, every AC kept; this spec implements 2.5 only). Veto window, inbox U-23: the engine-role additions (`%Ens_Queues:W`; `SELECT` on `Ens.BusinessProcess`, `EnsLib_Workflow.TaskResponse`, `EnsLib_Workflow.Worklist`, `Ens.MessageHeader`), `Store.Scene.View` and the `ready` status, and the figure formats — accepted as planned. Spine Conventions rows updated.

**For the lead's ruling (veto window; planned in full, recommended as written):**
- **Privileges (new grants):**
  - `OcuRushEngine` resources `%DB_SC:RW,%Ens_Queues:W`, used only when an `OcuRush` queue holds messages;
  - `SELECT` on `Ens.BusinessProcess`, `EnsLib_Workflow.TaskResponse`, `EnsLib_Workflow.Worklist` and `Ens.MessageHeader`.

  All are measured except `Worklist`, which mirrors `TaskResponse`; no row exists while the role has no users. Alternatives:
  - (A) Skip the queue purge on the request path. Rejected: AD-5 names it, and a queued `TaskRequest` would make a task for a deleted process.
  - (B) Stamp only through the product's minute task. Rejected: a scene would wait up to 60 s, against AD-17's 2 s.

  Suggested Conventions text (Player-request privileges): "…whose role holds `%DB_SC:RW`, `%Ens_Queues:W` and a listed set of SQL privileges…".
- **Stored-data format:** `Store.Scene` gains `View` (JSON text, at most 32,000 characters) and the status `ready`. The view's keys are listed in Boundaries; 2.5b reads them.
- **Public text:**
  - slot text forms: `1,804`, `$7,667.24`, `January 3, 2027`;
  - the analysis fields the product's UI shows: our content texts, letters A to C, `supportingData` JSON.

  No new sentence is written by code.
- **Split:** see below.

**Split (product default 4; for the lead's ruling, decide under U5: siblings planned next in this epic, 2 of a fresh budget of 6).** The written 2.5 holds two independently testable goals:
- the server side of a scene (the process, its product writes, readiness, reset and the production);
- the state route and its written contract.

Each needs its own measurements and tests. Suggested `epics.md` blocks, which keep every AC part of the written 2.5:

### Story 2.5: The scene appears

As a player,
I want the day's issue to arrive as a scene with its situation, stakes and options,
So that I can decide.

**Given** an issue raised for a `Store.Scene` **When** `OcuRush Scene` runs its analysis **Then** it looks the scene up by the issue's record uid (the story adds `OcuRush Scene`, pool at least 3, to the installer's item list), composes it from the content scene with every slot filled through the gateway, writes situation, stakes, recommendation and two or three options into the issue's analysis and action scenarios, and waits on a task to `OcuRush Workflow`
**And** it never chooses content and never opens the issue object before reporting an action status
**And** advance to every scene ready takes at most 2 s on a warm instance
- DW-44 (ledger)
- Reset purges the queue of every OcuRush production item that exists, aborts waiting scene processes and deletes their workflow tasks, and the fingerprint counts zero tasks and processes (moved from 2.3; U-18)
- A reset after a scene leaves none of its options (moved from 2.4; U-19)
- DW-73 (ledger)

### Story 2.5b: The state shows the scene

As a player,
I want to read the game and today's scenes from one route,
So that the page and the play-through see what the product holds.

**Given** the scene is ready **When** `GET /ocurush/api/state` is read **Then** the reply matches `tests/contract/state-shape.json`: the game (season, day, date, phase) and the scene (id, kind, art, mood, text, options, decision, `real` block with the issue, the raising KPI, every figure with its source, and the calls made)
**And** `docs/api.md` describes the routes and the state shape
**And** advance to every scene ready, read through `GET /state`, takes at most 2 s on a warm instance

Order: 2.5 → 2.5b → 2.6 → 2.7. 2.5b needs 2.5's `Store.Scene.View` and `ready`, and 2.6 needs both. If the split is not ruled, all of it stays with 2.5, and this spec covers only the first block.

**Ledger (Rule 17):**
- DW-44: addressed (AC 6; matrix row "DW-44 drift"). It also closes the epic-1 retro action item `epic-1-retro-item-6-route-to-story-2-5-ensureproductionitems`; the lead closes it.
- DW-73: addressed (AC 5; matrix row "DW-73"). `Reset.ClearIssues` already deletes analyses before issues. The test pins that no analysis outlives a reset and that a later analysis completes.
- DW-50 (not in the inbox; the epic context asks to watch it): day 1's `daysLeft` is 20. (inference) Every lot the fixture's detector picks has 19 to 21 days left, so "1 days left" cannot show in `fixture-3day`, and its reopen condition is not met. `TestTheViewHoldsEveryFigureWithItsSource` pins day 1's value.

**Suggested spine edits (Rule 20, the lead's):**
- Conventions "Player-request privileges": the resource and grants above.
- Conventions "Product defects", measured:
  - an analysis run by a custom process stays `running custom bp` until `CheckIssueAnalysisStatus` runs;
  - that task, run without `SELECT` on `Ens.MessageHeader`, marks the analysis `failed` and returns OK;
  - a workflow role with no users logs `ErrNoUsersFound` and still makes the task.
- Possible product defect for the owner (nothing is filed): the silent `failed`. Reproduce: a custom analysis waiting on a workflow task; call `CheckIssueAnalysisStatus.OnTask()` as a user without `SELECT` on `Ens.MessageHeader`. Expected: an error or no change.

**Integration ACs (Rule 1):** AC 9 (the product consumes `OcuRush Scene` over a real advance route). Inside this story, `Engine.Composer` and `Product.Analysis` are consumed by `SceneProcess`, and `Reset.ClearWork` by `NewGame` (AC 4, over `POST /game`).

**Consumed-by:**
- 2.5b: `GET /state` reads `Store.Scene` (`Status` `ready`, `View`'s texts, options and figures with sources) and the call log by `eventUid`, and calls `Settle` through `Turn` as a read action.
- 2.6: the process's `OnResponse` (letters, `IssueUid`, `SceneId`, `Run`; `WorkflowActionStatus` (f) after the effects); a `ready` scene becomes `applied`.
- 2.7: the play-through asserts `ready` within AD-17's bounds and `tasks`/`processes` in the fingerprint.
- 3.x: each new event kind adds its slots' resolution to the composer and its `analysisService`.

**Consumes:**
- `Engine.Advance` (`Raise`, `Settle`, `Tick`, `MarkFailed`'s pattern), `Engine.Reset` (`InProgress`, `Run`, `Execute`), `Engine.Clock`, `Engine.WorldLock`;
- `Season.Active.Copy`, `Content.Vocabulary.Slots`;
- `Product.Dataset` (`GetRecord`, `ListRecords`), `Product.Issues`, `Product.Production`, `Product.Security`;
- `Install.KpiDefinitions`, `Install.ProductionItems`;
- `Store.Scene`, `Store.CallLog`;
- `Test.GameCase`, `Test.AdvanceDouble`, `Test.Routes`' request helpers.

**Extend, don't copy (Rule 2):**
- `Product.Analysis` extends `Gateway` like the other concern classes.
- `OptionCount` follows `AnalysisCount`.
- `MarkReady` follows `MarkFailed`.
- `DriftSceneItem` follows `DriftQueueAnalysisInterval`, which gains `live` instead of a second copy.
- The reconcile goes inside `EnsureProductionItems`, not into a second method.
- `ClearWork` is one `Reset` step like `ClearIssues`.
- `Test.Scene` extends `GameCase`, and the route tests reuse `Test.Routes`' `Request`/`Post`.
- `Test.AdvanceNoSceneDouble` reuses `AdvanceDouble`'s missing-process name. It is a second double, not a switch on `AdvanceDouble`, because `AdvanceDouble`'s `SCENESECONDS` 0 is what its own tests rely on.
- The process's shape follows the spike's measured `Spike.Scene` (outside the repo), rewritten to the gateway.

**Size.** One implement pass, about 2.4d's size: three new classes (process, composer, analysis gateway), seven changed engine, install and product classes, two new test classes (11 tests) and about nine changed ones. Splitting further would cut the process off from the reset that must clear what it leaves.

## Verification

All commands run from `/Users/jbrandt/git/contests/contest-50/OcuRush`, each in the foreground with `timeout: 600000` and finishing under 150 s, one test class or batch per call. At most two `ocr-*` projects exist at once. State-changing work runs only on `ocr-2-5-*` stacks, never on the dev slot.

**Commands:**
- (once) Before coding, on `ocr-2-5-dev`: for PART010, PART012 and PART011, `ListRecords("purchaseorderlines", …, {"productId": <part>})` returns at least one line with `quantity` above 0, and the field names are confirmed. If one has none, halt `blocked` naming it (the unit cost rule needs an owner's choice).
- (loop) `bash ci/stack.sh up 2-5 dev`. Expected: `project=ocr-2-5-dev`. After a class change, `docker cp` the file and `$SYSTEM.OBJ.Load(<path>,"ck")`. After an `Installer`, `Production`, `ProductionItems` or `Security` change, also run `##class(OcuRush.Install.Installer).StepProduction("/opt/ocurush/","test")` and `StepWebApps(...)`. After the `KpiDefinitions` change, run `ActivateSeason` again.
- (loop) One class per call: `ComposerRule`, `Scene`, `Production`, `Routes`, `Advance`, `Issues`, `Reset`, `WebApps`, `Boundary`, `Clock`, `ProductMemberMap`, `Installer`, `SeasonActivation`, each under `OcuRush.Test.`, with `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:OcuRush.Test.<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-2-5-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'`. Expected: each method `passed`.
- (once) `bash ci/stack.sh down ocr-2-5-dev`. Then, each in its own call, `OCR_STORY_KEY=2-5 bash ci/gate.sh shell` and `… install`. Expected: `PASS`.
- (once) The unit gate on a fresh stack: `bash ci/stack.sh up 2-5 f1`. Then one call per batch, `OCR_UNIT_STACK=ocr-2-5-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh`, with:
  - B1 `Advance AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild`;
  - B2 `CustomCubes CustomObjects Gateway`;
  - B3 `Generator Installer Issues Kit ProductMemberMap Production Reset ResetRegistry Routes SeasonActivation ServiceUser`;
  - B4 `Scene WebApps World WorldLock WorldPlan WorldRule`.

  Then `bash ci/stack.sh down ocr-2-5-f1`. Expected: every batch passes, and the declared counts sum to 248 plus the new `Test*` methods. If B3 or B4 nears 150 s, move `Routes` or `Scene` into a batch of its own.
- (once) Run `Test.Scene` and `Test.Routes` again on a second fresh stack `ocr-2-5-f2`, in reverse method order (a scratch copy with the methods reordered, loaded from the scratchpad; the repo file is loaded again after). Expected: all pass (hermeticity).
- (once) Planned mutations (Rule 19). Load each from a scratchpad copy, observe red, load the repo file again, and confirm `git status --short` and `git diff --stat` are unchanged. Record each as `mutation:`:
  - AC 1: `WriteScene` with no scenarios → `TestTheSceneProcessWritesTheSceneAndWaits` red;
  - AC 1: a `##class(SC.Data.Issue).uidIndexOpen(` line in `SceneProcess` → `Test.Boundary:TestTheSceneProcessNeverOpensTheIssueObject` red;
  - AC 2: `Fill` skipping `value`'s figure → `TestTheViewHoldsEveryFigureWithItsSource` red;
  - AC 3: `Settle` without the stamp → `TestEverySceneIsReadyWithinTwoSeconds` red;
  - AC 4: `ClearWork` removed from `Execute` → `TestAResetClearsTheScenesWorkAndOptions` red;
  - AC 4: `DeleteGameAnalyses` skipping options → the same test red on `options`;
  - AC 5: `ClearIssues` without `DeleteGameAnalyses` → `TestAResetRightAfterAnAdvanceLeavesNoOrphan` red (the later analysis stays `created`);
  - AC 6: the reconcile branch removed → `TestADriftedItemIsReconciled` red; the `ProductionNeedsUpdate` check removed → `TestAnOutOfDateRunningProductionIsUpdated` red;
  - AC 7: `SELECT ON Ens.MessageHeader` left out of `ENGINEGRANTS` (role rebuilt by `StepWebApps`) → `Test.Routes:TestAdvanceRouteBringsTheSceneToTheWorkflow` red;
  - AC 7: `%Ens_Queues:W` left out of `ENGINERESOURCES` → `Test.WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` red (its expected resources and privileges are literals). The purge of a non-empty queue under the engine role was measured while planning; no request can hold a message in a queue on demand;
  - AC 8: the run check removed from the process → `TestAStaleOrResettingRequestWritesNothing` red;
  - AC 10: a `$ZHorolog` read in `Composer` → `Test.Clock` red.

  Recorded on `ocr-2-5-dev` (each mutated copy loaded from the scratchpad, then the repo file loaded again; the repo files were never edited for a mutation):
  - mutation: `WriteScene` adds no option (the `addScenario` call replaced) → `Test.Scene:TestTheSceneProcessWritesTheSceneAndWaits` red ("the analysis holds one option for each option of the content", "the product holds the three options").
  - mutation: `Set tProbe = ##class(SC.Data.Issue).uidIndexOpen(pRequest.issueId)` added to `SceneProcess:OnRequest` → `Test.Boundary:TestTheSceneProcessNeverOpensTheIssueObject` red (and `TestRealTreeHasNoFindings`).
  - mutation: `Fill` leaves the `value` figure out of `view.figures` → `Test.Scene:TestTheViewHoldsEveryFigureWithItsSource` red ("the slot value has one figure") and `Test.ComposerRule:TestFillFillsEverySlotWithItsText` red.
  - mutation: the `StampAnalyses` call removed from `Settle` → `Test.Scene:TestEverySceneIsReadyWithinTwoSeconds` red (not ready after 6 s).
  - mutation: both `ClearWork` calls removed from `Reset.Execute` → `Test.Scene:TestAResetClearsTheScenesWorkAndOptions` red ("no task, process, analysis or option is left").
  - mutation: `DeleteGameAnalyses` skips the options (the `ActionScenario` `%DeleteId` removed) → `Test.Scene:TestAResetClearsTheScenesWorkAndOptions` red on the option count (the orphan options had to be deleted from the stack by hand afterwards).
  - mutation: `ClearIssues` without `DeleteGameAnalyses` → `Test.Scene:TestAResetRightAfterAnAdvanceLeavesNoOrphan` red ("no analysis is left", and the later game's scene not ready in 3 s).
  - mutation: the `Reconcile` call removed from `EnsureProductionItems` → `Test.Production:TestADriftedItemIsReconciled` red; `ProductionNeedsUpdate` replaced by 0 → `Test.Production:TestAnOutOfDateRunningProductionIsUpdated` red.
  - mutation: `SELECT ON Ens.MessageHeader` left out of `ENGINEGRANTS` and revoked from the role, `StepWebApps` run → `Test.Routes:TestAdvanceRouteBringsTheSceneToTheWorkflow` red (the analysis is `failed` with `ERROR #5001: Error getting status of Custom BP run`, the scene stays `raised`).
  - mutation: `%Ens_Queues:W` left out of `ENGINERESOURCES` → `Test.WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` red.
  - mutation: the run comparison removed from `SceneProcess:OnRequest` (`tScene.Run '= tRun`) → `Test.Scene:TestAStaleOrResettingRequestWritesNothing` red (mode `run`: a task, a process and a view are written).
  - mutation: `Set tNow = $ZHorolog` added to `Composer:Compose` → `Test.Clock:TestNoClassReadsTheClockOutsideTheAllowedUses` red.
  - mutation: `Settle` checks the 10 s limit before the `workflow` check (a ready scene past 10 s is failed) → `Test.Advance:TestAReadySceneIsNotFailedPastTenSeconds` red ("the scene is ready, not failed, with no message").
  - mutation: the elapsed-time condition removed from `Settle` (`If (tElapsed >= 0) && (tElapsed < ..#SCENESECONDS) Continue`) → `Test.Advance:TestAnIssueNotAtWorkflowAfterTenSecondsFailsItsScene` red (an advance at once is not refused) and `TestAnAdvanceRaisesTheDaysIssue` red ("a scene younger than 10 s is not failed: failed").
  - mutation: `DriftQueueAnalysisInterval` no longer updates the running production when `live` (the queue keeps polling every second) → `Test.Scene:TestAResetRightAfterAnAdvanceLeavesNoOrphan` and `TestAStaleOrResettingRequestWritesNothing` red (the queue's host runs no new job, and the analysis is no longer `created` after 2.5 s).
  - mutation: `ProductionItems.List` gives the scene item the fixed minimum pool (the `maxScenes + 1` branch removed) → `Test.Production:TestThePoolOfTheSceneItemFollowsTheMostScenesOfADay` red (3 scenes a day, 5 scenes a day) and `TestADriftedItemIsReconciled` red (the season's rule).
  - mutation: the `UpdateProduction` call removed from `EnsureProductionItems` → `Test.Production:TestADriftedItemIsReconciled` red on "the running item has the listed number of alive jobs again" (the live drift left no job); `TestAnOutOfDateRunningProductionIsUpdated` red too.

  QA stage tests (QA), each mutated copy loaded from the scratchpad on a throwaway `ocr-2-5-qa*` stack and the repo file loaded again (`git status --short` and `git diff --stat` unchanged); DW-79 closed: a request is held in the `OcuRush Scene` queue by disabling the item live (`DriftSceneItem("", "", 0, 1)`), then advancing; its header is `Queued` (2) until a reset aborts it (7).
  - `src/OcuRush/Test/ResetWorkDouble.cls` (QA): a double of `Engine.Reset` that notes `ClearWork` (with the game status and the analysis count) and `ClearIssues` in order.
  - mutation: `ClearSceneWork` no longer aborts a queue that holds a message (`GetCount > 0` made `> 99999`) → `Test.Scene:TestAResetPurgesTheQueueOfAnItemThatHoldsAMessage` red ("no request waits in the queue after the new game", "the request the queue held was aborted") and `Test.Routes:TestNewGameRoutePurgesAQueueThatHoldsAMessage` red; no earlier test went red on it.
  - mutation: the second `ClearWork` removed from `Execute` → `Test.Scene:TestAResetClearsTheWorkAfterTheMarkAndAgainAfterTheIssues` red; `TestAResetClearsTheScenesWorkAndOptions` stayed green (the second pass had no pin).
  - mutation: the first `ClearWork` (after `Mark`) removed from `Execute` → the same test red; `TestAResetClearsTheScenesWorkAndOptions` stayed green.
  - mutation: `%Ens_Queues:W` left out of `ENGINERESOURCES`, `StepWebApps` run (role holds `%DB_SC:RW`) → `Test.Routes:TestNewGameRoutePurgesAQueueThatHoldsAMessage` red (the new game is not answered 200, the request stays queued); `TestNewGameRouteClearsTheScenesWork` stayed green, so the purge of a non-empty queue under the engine role had no behavioral pin before.
  - mutation: `AND Run = ?` removed from `KeepView`'s `UPDATE` → `Test.Scene:TestKeepingAViewUpdatesOnlyTheSceneOfItsRun` red ("no row of another run is updated"); `TestAStaleOrResettingRequestWritesNothing` stayed green (the process's own run check ends it first).
  - mutation: `Composer.ExpiryFigures` without its "no purchase order line" guard (a <DIVIDE> instead) → `Test.Scene:TestASceneThatCannotBeComposedIsAnErrorThatNamesIt` red (the error does not name the missing lines). The event is for `PROD001`, a part with no purchase order line, inserted through `Product.World.InsertEvent`.
  - mutation: `Composer.Compose` picks the first content scene of the row's kind instead of the row's `ContentId` → `Test.Scene:TestTheSceneProcessComposesTheContentSceneTheRowNames` red (view, options and task are `expiry-whole-lot`'s); `TestTheSceneProcessWritesTheSceneAndWaits` stayed green.
  - mutation: the `EnsureProductionItems` call removed from `ActivateSeason` → `Test.Production:TestActivatingTheSeasonPutsThePoolOfTheSceneItemBack` red (the saved pool stays 1).
  - mutation: `WorldLock.Take`/`Release` added to `SceneProcess:OnRequest` → `Test.Boundary:TestTheSceneProcessTakesNoLock` red; `Test.Reset:TestNoCallToTheProductRunsUnderTheWorldLock` and `TestRealTreeHasNoFindings` stayed green.
  - Stability of the implement stage's waits (`HoldAnalysisQueue`, the live drift, `AliveJobs`): `Test.Scene` four runs (three forward, one in reverse method order on a fresh stack), `Test.Production` four (three forward, one reverse), `Test.Routes` and `Test.Advance` forward and reverse: no failure, no instability. The unit gate batches on `ocr-2-5-qa2` after the QA tests: B1 71, B3a 81, B3b 42, B4 50 passed, each equal to its declared count.

  Code review patches (code review), each mutated copy loaded from the scratchpad on the throwaway stack `ocr-2-5-cr` and the repo file loaded again (`git status --short` and `git diff --stat` unchanged); the stack was removed:
  - mutation: `Raise` throws the 500 answer of the issue read again (`ElseIf tHttp = 500` made `ElseIf 0`) → `Test.Advance:TestRerunningPhaseTwoWhileTheSceneProcessRunsStartsNoSecondAnalysis` red ("the rerun succeeds": HTTP 500 `<UNDEFINED>` in `GetIssueById`).
  - mutation: `Raise` throws the product's 400 still-running refusal (its acceptance removed) → the same test red ("the rerun succeeds": HTTP 400 "... is still running").
  - mutation: the `%Reload` removed from `MarkScene` → `Test.Advance:TestASceneChangedAfterItWasReadIsNotMarkedReady` red and `TestASceneChangedAfterItWasReadIsNotMarkedFailed` red ("the row keeps the status the other process gave it").
  - mutation: the game's `%Reload` removed from `Commit` → `Test.Advance:TestPhaseOneReadsTheGameAgainUnderTheLock` red (phase 1 not refused, rows written).
  - mutation: the game's `%Reload` removed from `MarkOpen` → `Test.Advance:TestOpeningTheDayDoesNothingWhenTheGameMovedOn` red ("a day that is not raising: no row changed").
  - mutation: `Settle` fails only a gone or `open` issue (a `Continue` for any other status before the time check) → `Test.Advance:TestASceneWhoseIssueIsClosedFails` red.
  - mutation: a literal `%ExecDirect` on `EnsLib_Workflow.TaskResponse` added to `Test.Scene:TestTheSceneProcessComposesTheContentSceneTheRowNames` → `Test.Boundary:TestRealTreeHasNoFindings` red ("SQL text on a product schema"); `Test.Boundary`'s `SQLSCHEMA` cut back to the `SC_` schemas → `TestDetectorFlagsEveryCallForm` and `TestLetterRules` red on the new interoperability fixtures.
  - mutation: the `UpdateProduction` call removed from `EnsureProductionItems` → `Test.Production:TestActivatingTheSeasonPutsThePoolOfTheSceneItemBack` red on "and the running item has that many alive jobs", the assertion that could not fail before its drift was made live.
  - observed (test set-up, no AC): with one `ActionScenario` row left after a reset, `Test.GameCase.Unclean()` returns "the product holds 1 option(s) (action scenarios) that no reset removed."; with none, "".
  - Shared surfaces changed by the patches, each searched and updated: `GameCase.Unclean` (options), `Test.Boundary`'s fixtures, the `ProductMemberMap` totals (65 methods), `Test.Reset`'s lock-region message (`MarkScene`), the declared `Test*` count (`Test.Advance` 21 → 26).

**Shared surfaces:**
- the starting fingerprint's keys (`GameCase.Unclean`, `Test.Reset`, every game test);
- `Store.Scene.Status` values (`Test.Advance`'s settle tests);
- the day gate after a `ready` scene (any test that advances twice with the real `Advance`);
- the engine role's resources and privileges (`Test.WebApps`);
- the production item list and pool (`Test.Production:CheckListedConfiguration`, `TestStepReportsUnchanged`, `TestSecondRunChangesNothing`);
- the expiry KPI definition (`Test.Issues`, `Test.SeasonActivation`);
- `ProductMemberMap` totals;
- `Test.Clock`'s `Allowed`;
- `Test.Boundary`'s letter scan;
- the call log;
- the declared `Test*` count.

The implement stage searches `src/OcuRush/Test`, `ci/` and `tests/` for each and updates every assertion of the old shape. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-5-*`.
- `git ls-files '*.csv'` lists nothing new.
- On a fresh stack, `Security.RoleResources("OcuRushPlayer")` = `%DB_SC:R`.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** The scene server side of Story 2.5 is implemented. The production host `OcuRush Scene` (`OcuRush.Production.SceneProcess`) composes each scene through `OcuRush.Engine.Composer`, writes it into the issue's analysis and options through `OcuRush.Product.Analysis`, keeps the view in `Store.Scene.View`, and waits on a task to `OcuRush Workflow`. `Settle` stamps and marks scenes `ready`. `Reset.ClearWork` clears queues, waiting processes, tasks and options; the fingerprint counts `tasks` and `processes`. `EnsureProductionItems` reconciles class, pool and enabled flag (DW-44), the engine role gained `%Ens_Queues:W` and four `SELECT` grants, and a test pins that no analysis outlives a reset (DW-73). `GET /state` and its contract are left to 2.5b.

**Files changed.**
- New: `src/OcuRush/Production/SceneProcess.cls` (the process), `src/OcuRush/Engine/Composer.cls` (slots and figures with sources), `src/OcuRush/Product/Analysis.cls` (stamp, write scene, clear and count work), `src/OcuRush/Test/Scene.cls`, `Test/ComposerRule.cls`, `Test/AdvanceNoSceneDouble.cls`.
- Changed: `Engine/Advance.cls` (`Settle`, `MarkReady`), `Engine/Reset.cls` (`ClearWork`), `Engine/Snapshot.cls` (fingerprint), `Install/Installer.cls`, `Install/KpiDefinitions.cls`, `Install/ProductionItems.cls`, `Product/Issues.cls` (`OptionCount`), `Product/Production.cls` (reconcile, drift helpers), `Product/Security.cls` (engine access), `Store/Scene.cls` (`View`, `KeepView`, `ready`), the tests `Advance`, `Boundary`, `Clock`, `GameCase`, `Issues`, `ProductMemberMap`, `Production`, `Routes`, `WebApps`, `ci/install-test.sh`, and `docs/handoff/platform-facts.md` (section "The scene process", with the reproduction of the silent `failed` stamp, facts only).

**Deviations from the contract (Spec Change Log; the contract block is unchanged):** the issue is read through the list of issues (the single-issue read answers 500 while a custom analysis runs), so `Settle` stamps once per call whenever a scene of the open day is `raised`. The contract's observable results hold. The lead may amend the contract's step 2 and Readiness text.

**Review.** Four layers, 42 findings: high 0, medium 10, low 30, false 2. Patched (one fresh patch pass, tests and one comment only): A the ready-past-10-s test and the timing of `TestAnAdvanceRaisesTheDaysIssue` (medium), B the DW-73 and stale-request tests assert the held analysis is `created` (medium), C the scene pool rule tested at several inputs and the drift test run live (medium), D one comment, E task reads filtered by role, F six `mutation:` lines. Deferred (frontmatter `deferred:`): `Raise` reads one issue with `GetRecord` (500 on a phase 2 rerun after the analysis started), and no test holds a message in an OcuRush queue. Rejected with reasons: see the Review Triage Log.

**Follow-up review recommended: true.** Three medium entries were patched. The unverified risk is the new timing waits in patches B and C (`HoldAnalysisQueue`, the live drift and its job-count waits): they passed on one fresh stack each and were not run in reverse order or twice.

**Verification performed.** On throwaway stacks, all removed (`ci/stack.sh names` is empty): the purchase-order check (PART010 177 lines, PART012 177, PART011 184, all with quantity above 0); the unit suite on a fresh stack after the patches, B1 70, B2 30, B3 121, B4 45 passed, 266 declared (248 plus 18 new); `ci/gate.sh shell` `PASS`; `ci/gate.sh install` `PASS`; `Test.Scene` and `Test.Routes` in reverse method order on a second stack (before the patches); 17 mutation lines, each shown red and reverted (`## Verification`). The dev slot was only checked with `iris_server_info`.

**Residual risks.** A starting snapshot taken before this story lacks the `tasks` and `processes` keys (fresh installs are fine). A process already past its reset check can still write; the second `ClearWork` pass takes it. Item reconcile can restart the item's jobs. One stray issue with an empty `impactedObjectId` blocked a B4 run once during the implement pass and did not recur; not shown to come from the new analysis service (inference: an existing race of event-row tests with the product's minute task).
