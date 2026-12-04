---
title: 'Story 2.6: A choice is accepted at once (first child of the planned 2.6 split: the choice route, the decision and the issue cache)'
type: 'feature'
created: '2026-12-04'
status: 'draft'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/docs/handoff/platform-facts.md'
warnings: [oversized, multiple-goals]
deferred: []
---

<intent-contract>

## Intent

**Problem:** A ready scene shows its options (2.5b), but no route takes a choice. The scene process waits on its workflow task, and a `ready` scene holds the day forever. AD-3 gives the shape. `POST /scenes/<sceneId>/choice` records a `Decision`, sends a request through `OcuRush Entry` to `OcuRush Choice`, and answers `202`. `OcuRush Choice` then completes the product's workflow with `completeissueworkflow`. The product completes the task at once, but the call takes 5 s, and during it a single read of the issue waits about 4.8 s (measured). AD-3 therefore says no code reads that issue until the product's status is final: reads use an issue cache. Story 2.6 as written is too large for one pass (Design Notes, "Split"). This spec plans its first child: the choice is accepted and sent. Carrying it out (effects, ledger, `applied`) goes to 2.6b, and the product's confirmation and the 15 s rule go to 2.6c.

**Approach:**
- Add the route, a `choose` action of `Engine.Turn`, and a new engine class `OcuRush.Engine.Choice`. Under the turn, the class finishes the day the way an advance starts (phase 2 while `raising`, then `Settle`). It checks the scene and the option, reads the issue once, and records the `Decision` and the issue cache row under the world lock. It then sends an `OcuRush.Production.ChoiceRequest` into the production through one new gateway method.
- Add two production items. `OcuRush Entry` is an adapterless business service. `OcuRush Choice` is an operation that calls the new documented REST method `Issues.CompleteWorkflow`.
- The state fills `decision` and reads `real.issue` from the cache while a choice is unconfirmed.
- Pin AD-5: a reset 100 ms after a choice leaves the starting fingerprint 15 s later.

## Boundaries & Constraints

**Always:**
- **Route.** `<Route Url="/scenes/:sceneId/choice" Method="POST" Call="Choose"/>` goes before the catch-all. `Choose(sceneId)` reads the body as JSON. A body that does not parse to an object, or has no `option` that is a non-empty string, answers `400 bad-request` with the existing words "The request could not be understood." This check runs before any engine call. Otherwise `Choose` calls `Turn.Choose(sceneId, option, .reply)` and answers through `Answer`: `202` `{run, scene, decision}`, or a refusal with its status (below), or `500 server-error`. `Answer` gains the success status as a parameter, default `200`. A public, pure `RefusalStatus(code)` maps `not-found` to `404`, `bad-request` and `no-such-option` to `400`, and every other code to `409`. The route sets no cookie.
- **Turn.** `Choose(sceneId, optionId, Output reply)` returns `Serve("choose", .reply, {sceneId, optionId})`. `Serve` gains `args As %DynamicObject = ""`, and the reply gains `scene` and `decision` (`""` unless the action is `choose`). Everything else stays as it is: `New $ROLES`, `AddRoles` only when needed, the turn lock (`busy`), `reset-in-progress` for every action but `newgame` and `state`, and the release on every path. The `choose` branch calls `Choice.Accept(sceneId, optionId, .result)`. A `refusal` in the result becomes `refusal` and `message`.
- **`Engine.Choice.Accept(sceneId, optionId, Output result)`**, where `result` is `{refusal, message, decision}`. In order:
  1. When the game is `raising`, it runs `Advance.Raise()` (AD-2: the next mutating call reruns phase 2). Then it runs `Advance.Settle()`. An error in either is returned.
  2. **Check, with no lock.** It reads the game row, the scene row of `Reset.Run()` and the game's day, the scene's `View` options, and the scene's `Decision` row, all by SQL. The pure `Verdict(gameStatus, sceneStatus, decision, optionId, options)` returns `""` (record), `same`, or a refusal code:
     - no game row: `no-game`;
     - no scene of that id in the current run and the game's day: `not-found`;
     - a game that is not `open`, or a scene that is not `ready`: `not-ready`;
     - an `optionId` that is none of the view's option ids: `no-such-option`;
     - a decision with the same option: `same`;
     - a decision with another option: `choice-made`.

     `same` answers with the stored decision and sends nothing.
  3. **Issue read, outside the lock.** It reads the scene's issue once with `Dataset.ListRecords("issues", …, {run, day, eventUid: sceneId}, {uid: IssueId})`. When the product holds no such issue, the answer is `not-ready` and nothing is written.
  4. **Record, under the world lock, in one transaction.** It runs the same reads and `Verdict` again; the result under the lock is authoritative. On `""` it inserts the `Decision` (`status` `pending`, `productStatus` `awaiting`, the run, the day, the option id and letter, the issue uid, `ChosenAt` = `Advance.Now()`). It also inserts or updates the `IssueCache` row of the issue with the status and `triggerObjectId` just read, and the run. It makes no product call.
  5. **Send, outside the world lock, still under the turn.** Only for a new decision, it calls `Product.Production.SendChoice(request)` with a `ChoiceRequest` `{Run, Day, SceneId, IssueId, Letter}`. A send error is returned as an error. The decision stays recorded, and the route answers `500`.
  6. `result.decision` is the decision as the state shows it (below).
- **Refusal words** (public text, for the lead's ruling):
  - `not-found`: "There is no such scene today."
  - `not-ready`: "This scene is not open for a choice."
  - `no-such-option`: "This scene has no such option."
  - `choice-made`: "Another option was already chosen for this scene."
  - `no-game`: `State.NOGAMETEXT`, "There is no game yet."
- **Store.**
  - `OcuRush.Store.Decision` holds `SceneId` (unique index `SceneIdIdx`), `Run`, `Day`, `OptionId`, `Letter`, `IssueId`, `Status` (`pending`, `applied` or `failed`), `ProductStatus` (`awaiting`, `confirmed`, `actionError` or `repaired`) and `ChosenAt` (`%Numeric(SCALE=6)`, the elapsed-time counter). There is one decision per scene.
  - `OcuRush.Store.IssueCache` holds `IssueId` (unique index `IssueIdIdx`), `Run`, `Status` and `Kpi`.
  - `Reset.ClearStore` already clears both.
- **Production.**
  - `OcuRush.Production.ChoiceRequest` extends `Ens.Request` with `Run`, `Day`, `SceneId`, `IssueId` and `Letter`.
  - `OcuRush.Production.EntryService` extends `Ens.BusinessService` with `ADAPTER` `""`. Its `OnProcessInput` sends a `ChoiceRequest` with `SendRequestAsync("OcuRush Choice", …)`; any other input is an error.
  - `OcuRush.Production.ChoiceOperation` extends `Ens.BusinessOperation` with no adapter. A `MessageMap` sends `ChoiceRequest` to `Complete`. While `Reset.InProgress()`, or when the request's `Run` is not `Reset.Run()`, `Complete` returns OK and sends nothing (AD-5's refusal; there is no log yet, DW-68). Otherwise it calls `Issues.CompleteWorkflow(IssueId, Letter, {run, day, eventUid: SceneId})` and returns its status. It writes nothing in the store and takes no lock.
  - `Install.ProductionItems` lists, in this order: `OcuRush Workflow`, `OcuRush Scene`, `OcuRush Entry` (`OcuRush.Production.EntryService`, pool 0: `Ens.Director.CreateBusinessService` runs it in the caller's process, measured) and `OcuRush Choice` (`OcuRush.Production.ChoiceOperation`). `List` gives the season pool, `max(3, maxScenesPerDay + 1)`, to both `OcuRush Scene` and `OcuRush Choice` (AD-15).
- **Gateway.**
  - `Issues.CompleteWorkflow(issueUid, option, context = "", Output httpStatus)` is documented REST with no letter: `POST /api/SC/scbi/v1/completeissueworkflow/<uid>` with `{"selectedOption": option}`. A non-2xx answer is an error. `ROUTES` gains `POST /api/SC/scbi/v1/completeissueworkflow/{uid}`.
  - `Production.SendChoice(request)` is exception (k), new (for the lead's ruling, Design Notes). It calls `Ens.Director.CreateBusinessService` of `ENTRYITEM` (`OcuRush Entry`) and that service's `ProcessInput(request)`, with output captured. An error names the item.
- **State.** In `Engine.State`, a scene's `decision` comes from its `Decision` row, read by SQL with the run: `{status, productStatus, outcome: null, option: {id, letter}}`. With no row it is `{status: null, productStatus: null, outcome: null, option: null}`. While the decision's `productStatus` is neither `confirmed` nor `repaired`, `real.issue` is `{uid, status, kpi}` from the `IssueCache` row (both `null` when there is no row), and that issue is not read from the product. `real.kpi` is read as before. The phase rules are unchanged: a chosen scene is still `ready` until 2.6b.
- **Contract.** `tests/contract/state-shape.json` gains `decision.option`, required, nullable, `{id, letter}` with the letter enum. `docs/api.md` gains the route, its errors, the decision and the issue-cache sentence (Design Notes, "Public text").
- Destructive work runs only on throwaway `ocr-2-6-*` stacks bound to 127.0.0.1. Read-only probing of the dev slot `c50-rush-a` uses profile `ocurush-slot-a`, with the namespace named on every call.

**Never:**
- No effect, ledger row, `applied` status, `WorkflowActionStatus` call or change to `SceneProcess.OnResponse` (2.6b). No product-status polling, no repair, no 15 s rule and no re-choice of a failed decision (2.6c). No seat or `423` (4.2).
- No product read of a chosen scene's issue while its `productStatus` is not final, except the one read in step 3, which happens before the decision exists.
- No world lock around a product call or the send. The turn is taken before the world lock, never under it.
- No `Ens*` call outside `OcuRush.Product.*`, and no second role adder.
- No change to `irislib/`, `irissys/`, `_bmad/`, `.claude/`, `CLAUDE.md`, the spine or `epics.md` (the lead applies the split, the AD-1 amendment and the Conventions rows).

## I/O & Edge-Case Matrix

Measured on `ocr-2-6-measure` (Design Notes). All rows are sent over real HTTP after a new game and `POST /day/advance`, with `GET /state` read until the phase is `scenes`.

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Choice | `POST /scenes/<id>/choice` `{"option": "whole-lot-markdown"}` | `202` within 500 ms (a scratch route that only sent answered in 2.4-2.8 ms). The body is `{run, scene: <id>, decision: {status: pending, productStatus: awaiting, outcome: null, option: {id: whole-lot-markdown, letter: A}}}`. One `Decision` row and one `IssueCache` row (`workflow`, `OcuRushExpiry`) exist. One `ChoiceRequest` was sent. Within 1 s, the product's task for the issue is `Completed` with `%Action` `A` and the scene process has ended (measured 6-68 ms). Within 7 s, the scene's `real.calls` holds `POST …/completeissueworkflow/<uid>` with `200` (the call returns after 5.0 s) | — |
| Same option again | The same POST | `202` with the same decision; no second `ChoiceRequest` | — |
| Another option | `{"option": "whole-lot-donate"}` after the choice | `409 choice-made`; the decision is unchanged | — |
| State while the product completes | `GET /state` 0.2 s and 6 s after the choice | Each `200` within 1 s (measured 20-45 ms), fits the shape. `decision` is as in the 202. `real.issue` is `{uid, workflow, OcuRushExpiry}` from the cache in both reads, though at 6 s the product's own list says `workflow action triggered`. No call-log row reads that issue after the choice except `OcuRush Choice`'s completion | — |
| Bad body | No body, `not json`, `{}`, `{"option": 3}` | `400 bad-request`; nothing written or sent | — |
| Unknown option | `{"option": "nosuch"}` | `400 no-such-option`; nothing written or sent | — |
| Unknown scene | `POST /scenes/OCR-x-D1-expiry-9/choice` | `404 not-found` "There is no such scene today." | — |
| Not ready | The scene item disabled live; advance; choice | `409 not-ready`; nothing written or sent | — |
| No game | The game row killed | `409 no-game` | — |
| Reset in progress | The game row `resetting` | `409 reset-in-progress`; nothing run | — |
| Busy | Another job holds the turn | `409 busy` after about 5 s | — |
| Roles | Probe app like `/ocurush/api`, `POST /engine/choice/<id>/<option>` | `202`-equivalent reply. Roles after equal roles before, and the request cannot write `%DB_SC` after. The send worked under the engine role | — |
| Stale request | A `ChoiceRequest` of run − 1 sent through `SendChoice` | No completion call is logged, and the task still waits | — |
| Reset 100 ms after a choice | Choice; `POST /game` 100 ms later; wait 15 s | `Test.GameCase.Unclean()` is `""`: the starting fingerprint (issues, analyses, tasks, processes 0) and no store row | — |

</intent-contract>

## Code Map

- **New** `src/OcuRush/Engine/Choice.cls` (extends `%RegisteredObject`; not named `Choose`, because `Engine.Scenes.Choose` is the trigger evaluator): `Accept(sceneId, optionId, Output result) As %Status`, the pure `Verdict(...)`, the refusal words as parameters, the private `Look` (the no-lock reads, by SQL, like `Engine/State.cls:81` `Rows`) and `Record` (under the world lock). `Record` follows `Engine/Advance.cls` `MarkScene` (the world lock, `TSTART`, `%Reload` or a SQL re-read, release on every path).
- **New** `src/OcuRush/Store/Decision.cls` and `src/OcuRush/Store/IssueCache.cls` (`%Persistent`). Follow `Store/Scene.cls:40`: a unique index gives `SceneIdIdxOpen`/`IssueIdIdxOpen`. Leave the `Storage` blocks to the compiler.
- **New** `src/OcuRush/Production/ChoiceRequest.cls`, `Production/EntryService.cls` and `Production/ChoiceOperation.cls`. Shape them on `Production/SceneProcess.cls` (plain ObjectScript; the run and reset check at l.29-36; no lock).
- **Changed** `src/OcuRush/Engine/Turn.cls`:
  - class doc (l.1-13);
  - new `Choose`;
  - `Serve` (l.53): the `args` parameter, the reply literal (l.55) gains `"scene": ""` and `"decision": ""`, and a `choose` branch in the dispatch (l.67-92). The reset guard at l.67 already refuses it.
- **Changed** `src/OcuRush/Api/Game.cls`:
  - class doc (l.1-14: routes and "no body read");
  - `UrlMap` (l.29-35), the route before l.34;
  - new `Choose(sceneId)`;
  - `Answer` (l.84) gains `okStatus = ..#HTTP200OK`;
  - new public, pure `RefusalStatus(code)`, used by `Answer` (no route calls it).
- **Changed** `src/OcuRush/Engine/State.cls`:
  - class doc (l.1-13);
  - `Rows` (l.81) also reads the day's decisions, joined or in a second query by `SceneId`;
  - `Scene` (l.111-138) builds `decision`;
  - `Issue` (l.141) gains the cache branch, a new private `CachedIssue`.
- **Changed** `src/OcuRush/Product/Issues.cls`: `CompleteWorkflow` on `BIPATH` (l.8), shaped like `StartAnalysis` (l.116).
- **Changed** `src/OcuRush/Product/Production.cls`: `SendChoice`, (k), with `CaptureStart`/`CaptureStop` like `Analysis.ClearSceneWork`; parameter `ENTRYITEM`.
- **Changed** `src/OcuRush/Product/Gateway.cls:43` `ROUTES`.
- **Changed** `src/OcuRush/Product/Analysis.cls:149` `Tasks()`, a (g) check: each task also gives `status` (`%Status`) and `action` (`%Action`). `Test.Scene:202` and `:417` read fields by name, so the added keys break nothing.
- **Changed** `src/OcuRush/Install/ProductionItems.cls`: the XData (l.43-46) and `List` (l.21-29). Replace `SCENEITEM` with a list parameter `SEASONPOOLED` = `OcuRush Scene,OcuRush Choice`, and keep `SCENEITEM`, which `Test.Production` and `Test.Scene` use. Update the class doc (l.1-8).
- **Changed** `ci/install-test.sh:138`: the expected `Production:` line, `Production: added OcuRush Workflow; added OcuRush Scene; added OcuRush Entry; added OcuRush Choice; Queue Issue Analysis Adapter CallInterval 30 -> 1`. It is built in `Install/Installer.cls:221-226`; check that it is printed in list order.
- **Changed** `tests/contract/state-shape.json` `decision` (l.158-198): `option` in `required`, and its property.
- **Changed** `docs/api.md`, as planned under Design Notes, "Public text":
  - l.3 (no body read);
  - the routes table l.7-12;
  - the 404/405 prose l.14;
  - Answers l.16-22;
  - the errors table l.28-39;
  - "A scene" l.75;
  - the `real` sentence l.87;
  - the example l.111.
- **Unchanged** `src/OcuRush/Product/Security.cls:41` `ENGINEGRANTS` and `ENGINERESOURCES`. Measured: the send under the engine role needed no new privilege, and the decision and cache tables fall under the existing `OcuRush_Store` schema grant.
- **Tests:**
  - **New** `src/OcuRush/Test/ChoiceRule.cls` (pure, extends `%UnitTest.TestCase` like `Test/ComposerRule.cls`).
  - **New** `src/OcuRush/Test/Choice.cls` (extends `Test.ApiCase`).
    - It counts the requests sent as rows of `OcuRush_Production.ChoiceRequest` before and after; messages outlive a reset, so it compares the difference.
    - It sees the process end with `Analysis.WaitingProcessCount()` and the task with `Analysis.Tasks()`.
    - Its waits are `Hang` loops (no clock read), and its timings come from `ApiCase.Send`'s `ms`.
  - **Changed** `Test/ApiCase.cls`: `Send` (l.55) and `Post` (l.71) gain `entity = ""`, passed to `Request` (l.29), so the one clock read stays in `Send`. A `Choose(sceneId, option, .body, .ms)` helper posts the JSON. `Test.State`'s helpers move up into `ApiCase` unchanged, so `Test.Choice` shares them and does not copy them:
    - `AssertFits` (`Test/State.cls:19`);
    - `Read` (l.28);
    - `ReadUntilScenes` (l.37);
    - `ReadyScene` (l.47);
    - `CallRows` (l.58);
    - `LastCall` (l.69);
    - `CallsAfter` (l.78).

    `Test.State` keeps `StoredView` and its tests.
  - **Changed** `Test/GameCase.cls` `Unclean` (l.134-170): count the rows of `Store.Scene`, `Store.Decision` and `Store.IssueCache`, one loop over a list, and name each table with rows.
  - **Changed** `Test/Routes.cls`:
    - `TestOtherMethodsAndPathsAreRefusedPlainly` (l.174-185, pairs at l.179): add `GET /scenes/x/choice|404` and `PUT /scenes/x/choice|405`;
    - `TestTheRoutesReadNoBodyAndSetNoCookie` (l.191-204): narrow it to `/game` and `/day/advance`;
    - the class doc (l.1-12).
  - **Changed** `Test/PlayerProbe.cls`: route `POST /engine/choice/:sceneId/:optionId` → `EngineChoice`, through `EngineCall` (l.70), which gains `args`.
  - **Changed** `Test/Gateway.cls:258-286`: `tListed` (l.261) gains `POST /api/SC/scbi/v1/completeissueworkflow/<uid>`, and `tOff` (l.262) gains `…/completeissueworkflow/` and `…/completeissueworkflow/a/b`.
  - **Changed** `Test/ProductMemberMap.cls`:
    - `Issues|M` (l.34) adds `CompleteWorkflow`;
    - `Production|M` (l.38) adds `SendChoice`, and `Production|P` (l.39) adds `ENTRYITEM`;
    - the totals (l.86-87) become 69 methods and 22 parameters;
    - the docs (l.1-12, l.63-66) name Story 2.6.
  - **Changed** `Test/Boundary.cls`:
    - `Letters()` (l.263-273) accepts `[a-k]`, and the "(a) to (i)" texts (l.2, l.263, l.291) are updated;
    - a (k) fixture in XData `rules` (l.96-111);
    - `TestTheSceneProcessTakesNoLock` (l.669-679) also scans `OcuRush.Production.ChoiceOperation` and `OcuRush.Production.EntryService`. `Engine.Choice` is not added there, because it takes the world lock through `WorldLock`. `Test.Reset`'s region scan already covers its `Record` region (six regions now; it expects at least 5): no product call, no `TurnLock` and no `Turn` call inside it.
  - **Changed** `Test/StateRule.cls`: the `ReadyScene` fixture (l.30) gains `option: null`, and `TestEveryKeyOfAFullStateIsRequired` (l.102) covers `decision.option`.
  - **Changed** `Test/State.cls`: l.123 and l.242 also expect `option` `null`, and the helpers listed under `ApiCase` are gone from it.
  - **Changed** `Test/Production.cls`: l.130 (the count) and l.253 (`items.%Get(0)`) checked against the longer list; a pool assertion for `OcuRush Choice` next to the scene item's.
- **Reuse:**
  - `Test/Scene.cls:377` disables the scene item live (`Production.DriftSceneItem("", "", 0, 1)`);
  - `Test/Routes.cls:112-140` holds the turn (`Test.WorldLock.StartHolder("OcuRush.Engine.TurnLock")`);
  - `Test/Routes.cls:343-358` kills the game row;
  - `Test/State.cls:183-210` marks the game `resetting` by SQL;
  - `ApiCase.TurnFree` (l.65);
  - `Analysis.Tasks()`, `TaskCount()` and `WaitingProcessCount()`;
  - `Test.Shape.LoadState`/`Check`.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Product/Issues.cls`, `Product/Gateway.cls`: `CompleteWorkflow` and its route (AD-1, documented REST).
- `src/OcuRush/Product/Production.cls`: `SendChoice`, (k) (AD-1 as amended, AD-3).
- `src/OcuRush/Production/ChoiceRequest.cls`, `EntryService.cls`, `ChoiceOperation.cls`, and `src/OcuRush/Install/ProductionItems.cls`, `ci/install-test.sh`: the two hosts and their items (AD-3, AD-5, AD-15).
- `src/OcuRush/Store/Decision.cls`, `Store/IssueCache.cls`: the store (AD-3, AD-5).
- `src/OcuRush/Engine/Choice.cls`: the check, the record and the send (AD-2, AD-3, AD-5, Concurrency).
- `src/OcuRush/Engine/Turn.cls`, `src/OcuRush/Api/Game.cls`: the `choose` action and the route (AD-9, AD-13, Player-request privileges).
- `src/OcuRush/Engine/State.cls`, `tests/contract/state-shape.json`: the decision and the cached issue (AD-3, AD-8, AD-9).
- `docs/api.md`: the route, its errors, the decision and the cache sentence (AD-9, Public text).
- Shared surfaces: `Test/ApiCase.cls`, `GameCase.cls`, `Routes.cls`, `PlayerProbe.cls`, `Gateway.cls`, `ProductMemberMap.cls`, `Boundary.cls`, `StateRule.cls`, `State.cls` and `Production.cls`. Then search `src/OcuRush/Test`, `ci/` and `tests/` for each surface listed under Verification and update every assertion of its old shape.
- `src/OcuRush/Test/ChoiceRule.cls` (pure):
  - `TestTheVerdictOfEachSceneDecisionAndOption`: every row of `Verdict`;
  - `TestTheRefusalStatusOfEachCode`: `Api.Game.RefusalStatus` for every code the routes answer.
- `src/OcuRush/Test/Choice.cls` (real HTTP, Rule 3):
  - `TestAChoiceIsAcceptedAtOnceAndTheProductCompletesTheWorkflow` (matrix "Choice");
  - `TestTheSameOptionAgainIsAcceptedAndAnotherIsRefused`;
  - `TestTheStateShowsThePendingDecisionAndTheCachedIssueWithoutWaiting`;
  - `TestAChoiceThatCannotBeTakenWritesAndSendsNothing` (bad body, unknown option, unknown scene, not ready, no game, reset in progress);
  - `TestAChoiceWaitsItsTurnAndHoldsTheEngineRoleForThatCallOnly` (busy, roles);
  - `TestARequestOfAnEarlierRunSendsNothing`;
  - `TestAResetAHundredMillisecondsAfterAChoiceLeavesTheStartingFingerprint`.

  Every `202` and `200` body passes `Shape.Check` where it is a state, and the 202's `decision` passes the shape file's `decision` schema.

**Acceptance Criteria:**
- AC 1 (AD-3, AD-9): Given a ready scene, when `POST /ocurush/api/scenes/<id>/choice` is sent with one of its option ids, then it answers `202` with `{run, scene, decision: {pending, awaiting, null, {id, letter}}}` within 500 ms. One `Decision` (run-stamped) and one `IssueCache` row are recorded, and one `ChoiceRequest` goes through `OcuRush Entry` to `OcuRush Choice` (`TestAChoiceIsAcceptedAtOnceAndTheProductCompletesTheWorkflow`).
- AC 2 (Integration, Rule 1): Given that choice, when `OcuRush Choice` consumes the request, then within 1 s the product's workflow task of the scene's issue is completed with the option's letter and the scene process has ended. Within 7 s, `GET /state` shows `POST /api/SC/scbi/v1/completeissueworkflow/<uid>` with `200` in the scene's `real.calls` (the same test).
- AC 3 (AD-3): Given a choice, when the same option is posted again, then `202` with the same decision and no second request. When another option is posted, then `409 choice-made` and the decision is unchanged (`TestTheSameOptionAgainIsAcceptedAndAnotherIsRefused`; `Test.ChoiceRule`).
- AC 4 (AD-3, issue cache): Given a choice, when `GET /state` is read 0.2 s and 6 s after it, then each answers `200` within 1 s and fits the shape. `decision` is as in the `202`. `real.issue.status` is the cached `workflow` in both reads, while the product's own list holds `workflow action triggered` at 6 s. No call-log row reads that issue after the choice except `OcuRush Choice`'s completion (`TestTheStateShowsThePendingDecisionAndTheCachedIssueWithoutWaiting`).
- AC 5 (edges): Given a bad body, an unknown option, an unknown scene, a scene not ready, no game or a reset in progress, when a choice is posted, then `400 bad-request`, `400 no-such-option`, `404 not-found`, `409 not-ready`, `409 no-game` or `409 reset-in-progress`, and no `Decision`, `IssueCache` or `ChoiceRequest` is made (`TestAChoiceThatCannotBeTakenWritesAndSendsNothing`).
- AC 6 (AD-13, Concurrency): Given another job holds the turn, when a choice is posted, then `409 busy` after about 5 s and nothing is written. Given a request under an application like `/ocurush/api`, when it chooses through `Turn`, then the decision is recorded and sent, its roles after equal its roles before, and it cannot write `%DB_SC` afterwards (`TestAChoiceWaitsItsTurnAndHoldsTheEngineRoleForThatCallOnly`; `Test.WebApps` green).
- AC 7 (AD-5): Given a `ChoiceRequest` stamped with an earlier run, when `OcuRush Choice` takes it, then it sends nothing (`TestARequestOfAnEarlierRunSendsNothing`). Given a choice, when a new game starts 100 ms later, then 15 s later `Test.GameCase.Unclean()` is `""`: the starting fingerprint with no issue, analysis, task or waiting process, and no store row (`TestAResetAHundredMillisecondsAfterAChoiceLeavesTheStartingFingerprint`).
- AC 8 (contract, static): Given the tree, when `Test.StateRule`, `Test.Boundary`, `Test.Reset`, `Test.Clock`, `Test.Gateway`, `Test.ProductMemberMap`, `Test.Production` and `Test.WebApps` run, then they pass:
  - the shape file requires `decision.option`;
  - (k) is the only new letter, and no `Ens*` call sits outside the gateway;
  - the hosts and `Engine.State` take no lock;
  - the completion is on the allowlist;
  - the items are listed with their pools;
  - the engine role holds exactly its listed access.

  `docs/api.md` describes the route, its errors and the decision, and claims only what the route does (manual check). Every `tests/ci/*.test.sh` and `ci/install-test.sh` exit 0, and every unit batch passes.

## Spec Change Log

- 2026-12-04 (lead spec gate): split accepted; AD-1 letter (k) not accepted (U7 comply) — re-plan with the polling inbound adapter on `OcuRush Entry`. Status reset to draft.

## Review Triage Log

## Design Notes

**Governing ADs:**
- AD-3: the route, `Decision` and its two statuses, `202`/`409`, Entry → Choice, the issue cache;
- AD-1: the gateway; `CompleteWorkflow` is documented REST; (k) is the proposed new letter;
- AD-2: the next mutating call reruns phase 2; the hosts never open the issue object;
- AD-5: the run on every unit of work, the stale refusal, reset after a choice;
- AD-9: the route list, the shape, keys only added;
- AD-13 and Conventions "Player-request privileges": the engine role for one call;
- AD-15: the items and pools;
- AD-17: timing;
- AD-19: no clock but the counter `Advance.Now`.

Conventions: API JSON, Concurrency (turn, then world; no lock around a product call), Engine state (re-read under the lock), Output, Public text.

**Measured while planning** (throwaway `ocr-2-6-measure`, 2026-12-04, removed; the dev slot was not used; scratch classes on the stack only; 3 runs a row unless noted):
- **Completion.** `POST /api/SC/scbi/v1/completeissueworkflow/<uid>` with `{"selectedOption": "A"}`, as the service user:
  - It answers `200` `{"Status":"Success","Message":"Successfully triggered workflow action …"}` in 5.006-5.040 s.
  - The scene process's `OnResponse` runs 6-68 ms after the call starts. It gets an `EnsLib.Workflow.TaskResponse` with `%Action` `A` and completion key `decision`. The task is `Completed`, and the analysis goes to `completed` (resolution `workflowAction`). The process ends, and its row is gone 0.5 s later.
  - The issue (list read every 0.25 s) is `workflow` until 5.03-5.05 s, then `workflow action triggered`. With no action status reported, it never became `closed` in 25 s.
- **Reads during the 5 s.**
  - The single read `GetRecord("issues", uid)` waits 4.81 s.
  - The list read takes 6-8 ms, `KpiValue` 7-9 ms, and `GET /state` 20-45 ms. None of them waits.
- **Second and wrong completions.**
  - A second completion after the first, with `A` or `B`, answers `400` "Issue with id [<uid>] is not in workflow status." in 6 ms.
  - A second completion started 1 s into the first waits about 4 s, then gets the same `400`. Only the first takes effect.
  - `Z` or a lowercase `a` answers `400` "… does not have option Z in its latest analysis." at once, and the task keeps waiting.
- **Entry path.**
  - A scratch adapterless service (pool 0) and operation (pool 3) worked, through `Ens.Director.CreateBusinessService` and `ProcessInput`, from a `%All` session.
  - They also worked from an unauthenticated `POST` on `/ocurush/api` under the engine role exactly as it is (`OcuRushPlayer` before; `OcuRushEngine,OcuRushPlayer` during). No privilege was added.
  - Route entry to the operation took 1 ms, and to `OnResponse` 6-7 ms (5 runs). The route answered in 2.4-2.8 ms.
  - Nothing was printed to the device. The operation's job runs as `_Ensemble`. No event-log error came from the new hosts; `OcuRush Workflow` logs `ErrNoUsersFound` for every task, as before.
- **New game 100 ms after a choice.**
  - The new game answered `200` in 4.91-4.93 s. It waits on the issue's analysis lock until the completion returns: a process sample showed the completion in a `HANG` and the reset in a `LOCKW`.
  - 15 s later, `Test.GameCase.Unclean()` was `""` all 3 times. Waiting processes, tasks, analyses, options and issues were 0, and no event-log error was written.
  - Started 1 s into a completion, a new game took 4.02 s.
- **Action status (for 2.6b and 2.6c).**
  - `SC.Core.Util.IssueUtil.WorkflowActionStatus(uid, $$$OK)` inside `OnResponse` blocks 5.0 s (it waits for `workflow action triggered`). The issue is then `closed` at 5.04 s.
  - With an error status, it blocks 5 or 10 s, and the issue ends in `workflow action error`.
  - Called from another job after the completion returned, it took under 1 ms and closed the issue (or set the error).
  - Called on an issue already in `workflow action error`, it took 25 s, returned an error ("… is not in Workflow action triggered status.") and left the issue in error. (Inference: AD-3's repair, "re-report the action status from another job", works for an issue still at `workflow action triggered` and not for one in `workflow action error`; 2.6c must settle it.)

**Decided in-stage (small, reversible, inside this story):**
1. The option is named by its content id (`{"option": "whole-lot-markdown"}`), which the state shows next to the letter. The letter is the product's `selectedOption`.
2. A choice finishes the day first, as an advance does: phase 2 while `raising` (AD-2), then `Settle`. So a choice made right after the scene turned `ready` needs no state read before it.
3. The decision is written under the world lock (Concurrency: a game-state write, re-checked there), and the send happens after the commit, outside that lock and still under the turn. A send that fails leaves a `pending` decision, which 2.6c's 15 s rule will fail.
4. The issue is read once, before the lock, to fill the cache with the product's own status at the click. A scene whose issue the product no longer holds is `not-ready`, and nothing is recorded (the safe choice: no decision that can never be carried out).
5. One decision per scene (a unique `SceneId`). The same option posted again re-sends nothing.
6. `OcuRush Choice` checks the run and the reset without a lock: it writes nothing in the store, and the world lock may not be held around a product call. The authoritative stale-run refusal under the lock is 2.6b's apply step. Its silent exit matches the scene process's (DW-68, with the owner).
7. `decision.outcome` stays `null` until 2.6b applies the choice. `decision.option` is added so the page can mark the chosen option.
8. The phase is unchanged: a chosen scene stays `ready`, so the phase stays `scenes` until 2.6b's `applied`.
9. The cache is a store class of its own (`IssueCache`, as the spine's Structural Seed names it), not columns of `Decision`, so 2.6c's polling updates one row per issue.
10. Measured: the issue list does not wait during the completion; only the single read does. The cache is kept anyway, because AD-3's rule and the 2.5b bullet ask for it, and because the product's status moves on (`workflow action triggered`) before it is final. The cache pin is the call log, not a time bound: no state read of that issue after the choice.
11. `OcuRush Choice` returns the completion's status. An error answer (for example the product's `400`) goes to the event log, and the decision stays `pending` until 2.6c's 15 s rule. In this child a chosen scene holds the day: the scene process ends without an outcome, and nothing sets `applied` before 2.6b.

**Lead rulings (2026-12-04, unattended) — RE-PLAN against these:**
- **Split: accepted** (decide, U5; `epics.md` now holds 2.6 "A choice is accepted at once", 2.6b, 2.6c, every AC kept). This spec implements 2.6 only; its sprint key is now `2-6-a-choice-is-accepted-at-once` (the spec file keeps its name). DW-14 and DW-72 are re-owned to 2.6b, DW-10 to 2.6c.
- **AD-1 letter (k): NOT accepted** (doctrine U7 step 1, comply): AD-1 is cited by done stories, so the run cannot add an exception. Re-plan with the **comply alternative**: `OcuRush Entry` gets a polling inbound adapter that reads unsent `Decision` rows from the store (a `Sent` flag on `Decision`), so no `Ens*` call is made outside the production. Choose the poll interval to keep the confirmation path inside AD-3's 15 s window with margin (measure it), note the added latency and the always-polling job, and keep the 202 answer immediate. Update steps 5, the hosts, the Code Map, the matrix, the tests and the verification; drop `Production.SendChoice` and the `Test.Boundary` letter-range change.
- **Veto window, inbox U-26: accepted as planned**: `Store.Decision` (plus the `Sent` flag), `Store.IssueCache`, `Production.ChoiceRequest`; the items `OcuRush Entry` (now with its polling adapter) and `OcuRush Choice` (pool at least 3) and the changed `Production:` install line; the route, its JSON body, the `202` reply, the five new errors, `decision.option`, the issue-cache sentence and the new-game wait note in `docs/api.md`.
- The four measured product facts are now in the spine's "Product defects" row. DW-52 carries the measured 4–5 s new-game wait after a choice.

**For the lead's ruling (veto window; planned in full, recommended as written):**
- **Amend AD-1 (Rule 20), new letter (k).** The Production layer row and AD-3 put `OcuRush Entry` as "the only way in from outside the production". An engine request reaches it only through `Ens.Director.CreateBusinessService`, an `Ens*` call. AD-1 allows `Ens*` calls only in lettered gateway methods, and no letter fits: (h) is configuration at install. Recommended text, appended after (j): "(k) sending the engine's requests into the production through `OcuRush Entry` (`Ens.Director.CreateBusinessService` and the service's `ProcessInput`), one gateway method, `Production.SendChoice`." `Test.Boundary`'s letter range grows to (k). **Comply alternative, if vetoed:** `OcuRush Entry` gets a polling inbound adapter that reads unsent `Decision` rows from the store, so no `Ens*` call is made outside the production. Its cost is up to one poll interval of added latency, a job that polls all the time, and a `Sent` flag on `Decision`. That alternative needs a re-plan of steps 5 and the hosts.
- **Stored data:**
  - `OcuRush.Store.Decision` and `OcuRush.Store.IssueCache` (properties as in Boundaries);
  - the persistent message class `OcuRush.Production.ChoiceRequest` (its body rows stay with the product's message bank, like the product's own requests; reset does not purge messages).
- **Production items:** `OcuRush Entry` (pool 0) and `OcuRush Choice` (the season pool, at least 3), and the new `Production:` install line.
- **Not in the veto window, stated for the record:** no new grant, role or resource. Measured: the engine role as it is (`%DB_SC:RW,%Ens_Queues:W` and the listed grants) sent through `OcuRush Entry` from an unauthenticated request, and the operation job runs as `_Ensemble`.
- **Public text and API surface** (`docs/api.md`, US English, plain words):
  - l.3 becomes "… and only `POST /scenes/<sceneId>/choice` reads a request body."
  - The routes table gains `POST /scenes/<sceneId>/choice`: "Chooses an option of a scene of today that is ready. The body is `{"option": "<option id>"}`. The choice is recorded and sent to the product at once, and the answer does not wait for the product. Posting the same option again answers the same; another option is refused." Answer: `202` `{"run", "scene", "decision"}`.
  - The errors table gains these rows:
    - `400` `bad-request`, the choice's body is not `{"option": "<option id>"}`, "The request could not be understood.";
    - `400` `no-such-option`, "This scene has no such option.";
    - `404` `not-found`, the choice names no scene of today, "There is no such scene today.";
    - `409` `not-ready`, "This scene is not open for a choice.";
    - `409` `choice-made`, "Another option was already chosen for this scene.";
    - `409` `no-game` for the choice, "There is no game yet.".

    The `reset-in-progress` row names `POST /scenes/<sceneId>/choice` too.
  - The 404/405 prose adds the choice route.
  - "A scene": `decision` is `{"status", "productStatus", "outcome", "option"}`. Before a choice every member is `null`. After one, `option` is `{"id", "letter"}` of the chosen option, `status` is `pending`, `productStatus` is `awaiting` and `outcome` is `null`. In this version a decision stays `pending`: the server records and sends a choice but does not carry it out yet.
  - "The `real` block": "While a choice is not confirmed by the product, `issue` is the copy the server read when the choice was made, not a new read. The product's own status for the issue moves on while it completes the workflow."
  - The example is unchanged except `"option": null`.
  - The `POST /game` row adds: "Started within about 5 seconds of a choice, a new game waits until the product has finished completing that choice's workflow." (Measured: 4.0-4.9 s.)
- **Split** (product default 4; decide under U5; for the lead's ruling, since it moves ACs to stories not yet planned in this epic): see below.

**Split.** The written 2.6 holds three goals, each testable alone and each needing its own measurements:
- accepting and sending a choice (route, decision, Entry → Choice, the cache);
- carrying it out (the scene process's `OnResponse` under the lock, two effect verbs, ledger rows, `WorkflowActionStatus` (f), `applied`, the day gate, the phase);
- the product's confirmation (polling, `productStatus`, the repair before an advance, the 15 s rule and re-choice).

Together they touch about twice what 2.5 did. Suggested `epics.md` blocks (3 of a budget of 6). They keep every AC and bullet of the written 2.6.

> ### Story 2.6: A choice is accepted at once
> As a player, I want my choice accepted the moment I make it, so that I never wait five seconds for the product.
> **Given** a ready scene **When** `POST /ocurush/api/scenes/<sceneId>/choice` is sent with an option **Then** it answers `202`, records a `Decision` (`status` `pending`, `productStatus` `awaiting`, run-stamped) and sends a request through `OcuRush Entry` to `OcuRush Choice` (both added to the installer's item list, `OcuRush Choice` with pool at least 3), which calls `completeissueworkflow` through the gateway
> **And** the same option posted again answers `202`; a different option answers `409`
> **And** work stamped with an earlier run is refused, and a reset 100 ms after a choice leaves the starting fingerprint 15 s later (AD-5)
> - While a choice is unconfirmed, `GET /state` reads the issue from the issue cache, not live from the product (AD-3) (from 2.5b)
>
> ### Story 2.6b: The choice is carried out
> As a player, I want my choice carried out on the warehouse, so that tomorrow reflects what I did.
> **Given** a choice was accepted **When** the product completes the workflow **Then** the scene process resumes, the engine applies the option's effects under the lock (at least two effect verbs on the fixture), writes ledger rows, reports the action status, and `status` becomes `applied`
> **And** effect work stamped with an earlier run is refused under the lock (the 2.6 reset test, with effects)
> **And** the new day's world reflects the earlier choice (test)
> - DW-14: 0.5 s target for the outcome shown, 2 s test bound for `applied` (AD-17) (ledger)
> - DW-72: once a choice is applied, the scene no longer blocks the next advance (ledger)
>
> ### Story 2.6c: The product confirms the choice
> As a player, I want to see that the product confirmed my choice, and to choose again when it could not be carried out, so that a choice never hangs.
> **Given** `completeissueworkflow` has returned **When** `OcuRush Choice` reads the issue every 0.5 s for at most 20 s **Then** `productStatus` becomes `confirmed` when the issue is closed, or `actionError` otherwise; until then every read of that issue comes from the issue cache
> **And** the next advance first repairs any `actionError` of earlier days and does not wait on `awaiting`
> - DW-10: AD-3's 15 s pending-to-failed rule and the re-choice semantics (vs the 409 for a different option) (ledger)

Order: 2.6 → 2.6b → 2.6c → 2.7. 2.6b needs the decision and the request; 2.6c needs `applied`, because a scene of an `applied` decision is the one whose product status is polled and repaired. If the split is not ruled, everything stays with 2.6, and this spec covers only the first block.

**Suggested spine edits (Rule 20, the lead's, with the rulings):**
- AD-1: letter (k), as above.
- Conventions "Product defects", measured (Story 2.6):
  - `completeissueworkflow` completes the workflow task within milliseconds but answers only after 5.0 s, and the issue then reads `workflow action triggered`;
  - during those 5 s a single read of the issue (`GET …/issues/<uid>`) and a reset's deletion of its analysis wait, while the issue list does not;
  - a second completion of the same issue answers `400` "not in workflow status", and one sent during the first waits for it first;
  - `WorkflowActionStatus` called before the completion returns blocks until it does (5 or 10 s); on an issue in `workflow action error` it blocks 25 s and fails.

**Heads-up for later stories (no ruling needed now):**
- 2.6c: AD-3's repair ("re-report the action status from another job") is measured to fail on an issue already in `workflow action error`, as above. It works on an issue still at `workflow action triggered`. 2.6c's plan must settle which `actionError` it can repair, or ask for an AD-3 amendment.
- 2.7 (DW-52): a reset right after the season's last choice waits up to 5 s for that completion. That is above AD-17's 1 s reset target and past twice it. The play-through should measure its reset after the last completion has returned, or 2.7's plan should raise it.

**Ledger (Rule 17):**
- Declined DW-14: it moves to 2.6b by the split (the `applied` status it bounds is made there), for the lead to re-own on the ruling. Measured now, so that 2.6b and the lead have the number: route entry to the scene process's `OnResponse` takes 6-7 ms (68 ms on the first run after a class load), and the route answers in under 3 ms. (Inference: the apply step adds a few milliseconds of SQL under the lock.) So `applied` within the 0.5 s target is reachable, and no product-target number needs to change. 2.6b's test bound stays AD-17's 2 s, and the play-through reports the 0.5 s target.
- Declined DW-72: it moves to 2.6b by the split. The `applied` state that releases the day is made there; in this child a chosen scene still holds the day.
- Declined DW-10: it moves to 2.6c by the split. Measured now for its plan: a second completion of the same issue answers `400` "not in workflow status", so a re-choice after the product completed the workflow cannot reach the product again. Re-choice is possible only while the task still waits, for example after a send that never reached the product. Also see the action-status finding above.
- The 2.5b bullet (the state reads the issue cache while a choice is unconfirmed): addressed by AC 4 and the matrix row "State while the product completes".

**Integration ACs (Rule 1):** AC 2. Over real HTTP, `Api.Game` → `Turn.Choose` → `Engine.Choice` → `Production.SendChoice` → `OcuRush Entry` → `OcuRush Choice` → `Issues.CompleteWorkflow` → the product, which completes the scene process's task. The effects are observable on the product's task and on the state's `real.calls`.

**Consumed-by:**
- 2.6b: the scene process's `OnResponse` reads the `Decision` (pending, letter, run) under the lock and sets `applied`; `decision.outcome`; the scene status `applied`; the reset test gains effects.
- 2.6c: `OcuRush Choice` polls after `CompleteWorkflow` and writes `ProductStatus` and the `IssueCache`; the 15 s rule uses `ChosenAt`; re-choice changes `Verdict` for a `failed` decision.
- 2.7: the play-through chooses through the route or `Engine.Choice.Accept`.
- 4.1: the page posts the choice and reads `decision`.
- 4.2: the choice route checks the seat (`423`).

**Consumes:**
- `Engine.Turn`, `TurnLock`, `WorldLock`;
- `Advance.Raise`, `Settle` and `Now`;
- `Reset.Run` and `InProgress`;
- `Store.Game`, `Store.Scene` (`View`, `Status`, `IssueId`);
- `Product.Dataset.ListRecords`;
- `Engine.State`;
- `Test.ApiCase`, `Test.GameCase`, `Test.WorldLock` holders, `Test.PlayerProbe`, `Test.Shape`;
- `Product.Production.DriftSceneItem`.

**Extend, don't copy (Rule 2):**
- `Turn.Choose` is one more `Serve` action.
- `Api.Game.Choose` answers through `Answer`, which gains the success status.
- `Engine.Choice.Record` follows `Advance.MarkScene`'s lock shape. A shared helper is not worth it for two short methods in two classes, and `Test.Reset`'s region scan reads them alike.
- `CompleteWorkflow` is shaped like `StartAnalysis`.
- `SendChoice` uses the gateway's `CaptureStart`/`CaptureStop`.
- `ProductionItems.List` gives the season pool to a list of items instead of a second branch.
- `ApiCase.Send` and `Post` take a body instead of a second timed helper, and `Test.State`'s read helpers move up into `ApiCase`.
- `PlayerProbe`'s third engine route goes through `EngineCall`.
- `Unclean` counts store tables in one loop.
- The hosts follow `SceneProcess`'s run and reset check.

**Size.** About 2.5's size:
- six new classes (an engine class, two store classes, three production classes);
- seven changed engine, product, install and Api classes;
- the shape file and the docs;
- two new test classes (9 tests);
- about eleven changed test files.

It is one pass. Splitting the route from the hosts would leave a decision that nothing sends.

## Verification

Run every command from `/Users/jbrandt/git/contests/contest-50/OcuRush`. Each runs in the foreground with `timeout: 600000`, one test class or batch per call, and finishes in under 150 s. At most two `ocr-*` projects exist at once. State-changing work runs only on `ocr-2-6-*` stacks, never on the dev slot. If the harness moves an image build to the background, do not start a second build: wait for it in short foreground checks (for example `timeout 150 bash -c 'until docker image ls --format "{{.Repository}}" | grep -qx ocr-2-6-<purpose>-iris; do sleep 5; done'`), never with `Monitor`.

**Commands:**
- (once per source change, before `up`) `OCURUSH_WEB_PORT= OCURUSH_PROFILE=test docker compose -f docker-compose.yml -p ocr-2-6-<purpose> build`, in a call of its own. Then (loop) `bash ci/stack.sh up 2-6 <purpose>`. Expected: `project=ocr-2-6-<purpose>`.
- (loop) On `ocr-2-6-dev`, after a class change: `docker compose -f docker-compose.yml -p ocr-2-6-dev cp <file> iris:/opt/ocurush/<same path>` and `$SYSTEM.OBJ.Load(<path>,"ck")`; after a shape-file change, the same `cp` into `/opt/ocurush/tests/contract/`. After a change to `ProductionItems`, run `Do ##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), .c)` once.
- (loop) One class per call: `ChoiceRule`, `Choice`, `State`, `StateRule`, `Routes`, `Gateway`, `ProductMemberMap`, `Clock`, `Boundary`, `Reset`, `Production`, `Scene` and `WebApps`, each under `OcuRush.Test.`: `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:OcuRush.Test.<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-2-6-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'`. Expected: each method `passed`.
- (once) `bash ci/stack.sh down ocr-2-6-dev`. Then run the shell suite one file per call, `bash tests/ci/<name>.test.sh` for each of `build`, `gate`, `repo`, `stack`, `unit-test` and `workflow`. Then run `OCR_STORY_KEY=2-6 bash ci/install-test.sh` in its own call (it checks the new `Production:` line). Expected: no `FAIL` line, and every script exits 0.
- (once) The unit gate on a fresh stack `ocr-2-6-f1`, built and started as above, one call per batch: `OCR_UNIT_STACK=ocr-2-6-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh`. The batches:
  - B1 `Advance AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild`;
  - B2 `CustomCubes CustomObjects Gateway`;
  - B3a `Generator Installer Issues Kit ProductMemberMap Production Reset ResetRegistry SeasonActivation ServiceUser`;
  - B3b `Routes`;
  - B4 `Scene WebApps World WorldLock WorldPlan WorldRule`;
  - B5 `ChoiceRule KpiRead State StateRule`;
  - B6 `Choice`.

  Then `bash ci/stack.sh down ocr-2-6-f1`. Expected: every batch passes, and the declared counts sum to 300 plus the new `Test*` methods (9).
- (once) Hermeticity, on a second fresh stack `ocr-2-6-f2`. Run `Test.Choice`, `Test.State` and `Test.Routes` in reverse method order: load a scratch copy with the methods renamed from the scratchpad, then load the repo file again. Expected: all pass.
- (once) Planned mutations (Rule 19). Load each from a scratchpad copy, observe red, load the repo file again, and confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation:`:
  - AC 1: `Accept` skips the send → `TestAChoiceIsAcceptedAtOnceAndTheProductCompletesTheWorkflow` red (no completion, no task completed).
  - AC 1: the decision is written with `productStatus` `""` → the same test red (shape fault and value).
  - AC 2: `CompleteWorkflow` sends the option id instead of the letter → the same test red (the product's answer, or the task's action).
  - AC 3: `Verdict` answers `""` for another option → `TestTheSameOptionAgainIsAcceptedAndAnotherIsRefused` and `Test.ChoiceRule` red.
  - AC 3: the `same` case sends again → `TestTheSameOptionAgainIsAcceptedAndAnotherIsRefused` red (two requests).
  - AC 4: `Engine.State.Issue` ignores the cache → `TestTheStateShowsThePendingDecisionAndTheCachedIssueWithoutWaiting` red (a live read of the issue in the call log, and `workflow action triggered` instead of the cached `workflow` at 6 s).
  - AC 5: `Accept` skips the `not-ready` check → `TestAChoiceThatCannotBeTakenWritesAndSendsNothing` red.
  - AC 5: `Api.Game.Choose` sends a body without `option` to the engine → the same test red.
  - AC 6: the `choose` branch runs before `TurnLock.Take` → `TestAChoiceWaitsItsTurnAndHoldsTheEngineRoleForThatCallOnly` red.
  - AC 7: `ChoiceOperation.Complete` drops the run check → `TestARequestOfAnEarlierRunSendsNothing` red.
  - AC 7: `Reset.ClearStore` skips `OcuRush.Store.Decision` → `TestAResetAHundredMillisecondsAfterAChoiceLeavesTheStartingFingerprint` red (a store row is left).
  - AC 8: `SendChoice` moved to `Engine.Choice` → `Test.Boundary:TestRealTreeHasNoFindings` red.
  - AC 8: `decision.option` taken out of `required` → `Test.StateRule:TestEveryKeyOfAFullStateIsRequired` red.

**Shared surfaces:**
- `Api.Game`'s routes, the 404/405 lists and the "no body read" claim (`Test.Routes`, `ci/install-test.sh`, `docs/api.md`);
- `Turn`'s reply keys and actions (`Test.Routes`, `Test.PlayerProbe`, `Test.State`);
- the production item list, its order and pools (`Test.Production`, `ci/install-test.sh`'s `Production:` line, `Analysis.ClearSceneWork`);
- the gateway's `ROUTES` (`Test.Gateway`);
- the `ProductMemberMap` totals;
- `Test.Boundary`'s letters and scans;
- the shape file's `decision` (`Test.StateRule`, `Test.State`, the docs example);
- `Test.GameCase.Unclean` (every `GameCase` test);
- `Test.ApiCase`'s helpers;
- the declared `Test*` count.

The implement stage searches `src/OcuRush/Test`, `ci/` and `tests/` for each and updates every assertion of the old shape. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- `docs/api.md`: every route that `Api.Game`'s `UrlMap` serves is listed, every error code the route can answer is in the table, and no sentence claims behavior the route lacks (no `applied`, outcome, confirmation, re-choice or seat).
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-6-*`.
- On a fresh stack, `Security.RoleResources("OcuRushPlayer")` = `%DB_SC:R`, and the engine role's privileges are the listed ones (`Test.WebApps` green).

## Auto Run Result

Status: ready-for-dev
Blocking condition: none

**Planned (stage: plan, halted after planning as directed).** This spec covers the first child of a proposed three-way split of 2.6: the choice route, `Decision`, `IssueCache`, `OcuRush Entry` → `OcuRush Choice` → `completeissueworkflow`, the state's `decision` and cached issue, and the reset-after-choice test. 2.6b (carry out: effects, ledger, `applied`, DW-14, DW-72) and 2.6c (confirmation, repair, the 15 s rule, re-choice, DW-10) are proposed as siblings, and their `epics.md` blocks are under Design Notes, "Split".

**For the lead's ruling (veto window), all planned in full:**
- the split (ACs moved to the not-yet-planned 2.6b and 2.6c);
- an AD-1 amendment, letter (k), for `Production.SendChoice` (`Ens.Director.CreateBusinessService`), with a comply alternative;
- the stored-data classes `Store.Decision`, `Store.IssueCache` and `Production.ChoiceRequest`;
- the two production items and the new `Production:` install line;
- the public text and API surface in `docs/api.md` (route, body, `202` reply, the error codes and words, `decision.option`, the cache sentence, the new-game wait).

No new grant, role or resource is needed (measured). No product-target number changes (DW-14 measured: route to `OnResponse` 6-7 ms).

**Measured** on the throwaway `ocr-2-6-measure`, which was removed; the dev slot was not used. See Design Notes for the numbers. Findings for later stories:
- AD-3's repair fails on an issue already in `workflow action error` (2.6c);
- a reset within 5 s of a choice waits about 4-5 s for the product (2.7, DW-52).

