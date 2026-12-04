---
title: 'Story 2.6: A choice is accepted at once (the choice route, the decision, the polling entry and the issue cache)'
type: 'feature'
created: '2026-12-04'
status: 'done'
baseline_revision: 'dc256037e824ac419c88de7f4da3dc825acc54dc'
baseline_commit: 'dc256037e824ac419c88de7f4da3dc825acc54dc'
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

**Problem:** A ready scene shows its options (2.5b), but no route takes a choice. The scene process waits on its workflow task, and a `ready` scene holds the day forever. AD-3 gives the shape. `POST /scenes/<sceneId>/choice` records a `Decision`, a request goes through `OcuRush Entry` to `OcuRush Choice`, and the route answers `202`. `OcuRush Choice` then completes the product's workflow with `completeissueworkflow`. The product completes the task at once, but the call takes 5 s, and during it a single read of the issue waits about 4.8 s (measured). AD-3 therefore says no code reads that issue until the product's status is final: reads use an issue cache. This is Story 2.6 of the split (sprint key `2-6-a-choice-is-accepted-at-once`): the choice is accepted and sent. Carrying it out is 2.6b, and the product's confirmation and the 15 s rule are 2.6c.

**Approach:**
- Add the route, a `choose` action of `Engine.Turn`, and a new engine class `OcuRush.Engine.Choice`. Under the turn, the class finishes the day the way an advance starts (phase 2 while `raising`, then `Settle`). It checks the scene and the option, reads the issue once, and records the `Decision` (unsent) and the issue cache row under the world lock. The route then answers `202`. The engine makes no `Ens*` call (AD-1 as written).
- Add two production items. `OcuRush Entry` is a business service whose polling inbound adapter, `OcuRush.Production.DecisionAdapter`, reads the unsent `Decision` rows from the store every 0.1 s, claims each one and hands it to the service, which sends an `OcuRush.Production.ChoiceRequest` to `OcuRush Choice`. `OcuRush Choice` is an operation that calls the new documented REST method `Issues.CompleteWorkflow`.
- The state fills `decision` and reads `real.issue` from the cache while a choice is unconfirmed.
- Pin AD-5: a reset 100 ms after a choice leaves the starting fingerprint 15 s later, and a reset clears a decision not yet sent.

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

     `same` answers with the stored decision and records nothing.
  3. **Issue read, outside the lock.** It reads the scene's issue once with `Dataset.ListRecords("issues", …, {run, day, eventUid: sceneId}, {uid: IssueId})`. When the product holds no such issue, the answer is `not-ready` and nothing is written.
  4. **Record, under the world lock, in one transaction.** It runs the same reads and `Verdict` again; the result under the lock is authoritative. On `""` it inserts or updates the `IssueCache` row of the issue (the status and `triggerObjectId` just read, and the run), then inserts the `Decision` as the transaction's last write (`status` `pending`, `productStatus` `awaiting`, `Sent` 0, the run, the day, the option id and letter, the issue uid, `ChosenAt` = `Advance.Now()`). It makes no product call and no `Ens*` call. Nothing else sends: the decision reaches the product through `OcuRush Entry`'s poll.
  5. `result.decision` is the decision as the state shows it (below).
- **Refusal words** (public text, ruled U-26):
  - `not-found`: "There is no such scene today."
  - `not-ready`: "This scene is not open for a choice."
  - `no-such-option`: "This scene has no such option."
  - `choice-made`: "Another option was already chosen for this scene."
  - `no-game`: `State.NOGAMETEXT`, "There is no game yet."
- **Store.**
  - `OcuRush.Store.Decision` holds `SceneId` (unique index `SceneIdIdx`), `Run`, `Day`, `OptionId`, `Letter`, `IssueId`, `Status` (`pending`, `applied` or `failed`), `ProductStatus` (`awaiting`, `confirmed`, `actionError` or `repaired`), `ChosenAt` (`%Numeric(SCALE=6)`, the elapsed-time counter) and `Sent` (`%Boolean`, initial 0). There is one decision per scene.
    - `Unsent()` returns the ids of the rows with `Sent` 0 in id order, as a `$List`, by one SQL `SELECT` (no lock).
    - `Claim(id, Output row)` runs one SQL `UPDATE … SET Sent = 1 WHERE ID = ? AND Sent = 0` with no `TSTART` around it. It returns 0 when no row was updated (gone, or claimed already). Otherwise it reads the row and returns 1 with `row` = `{run, day, sceneId, issueId, letter}`. A statement error is thrown as a status. The statement's row lock waits for a decision whose transaction has not committed, and finds no row after a rollback (measured).
  - `OcuRush.Store.IssueCache` holds `IssueId` (unique index `IssueIdIdx`), `Run`, `Status` and `Kpi`.
  - `Reset.ClearStore` already clears both, unsent rows included.
- **Production.**
  - `OcuRush.Production.ChoiceRequest` extends `Ens.Request` with `Run`, `Day`, `SceneId`, `IssueId` and `Letter`.
  - `OcuRush.Production.DecisionAdapter` extends `Ens.InboundAdapter`. Its setting `PollSeconds` (`%Numeric(MINVAL=0.01)`, initial `0.1`) replaces `CallInterval`, which `SETTINGS` hides. `OnTask`, in order:
    1. Unless `Reset.InProgress()`, for each id of `Decision.Unsent()` that `Claim` takes, it builds a `ChoiceRequest` from the row and calls `..BusinessHost.ProcessInput(request)`. It stops at the first error.
    2. It then hangs `PollSeconds` and sets `..BusinessHost.%WaitForNextCallInterval = 0`, so the service calls it again at once. The service's own wait never drops below 1 s, whatever `CallInterval` says (`Ens.BusinessService` `OnTask`, measured).
    3. It returns the error, if any; the service logs it.

    It takes no lock of its own, opens no transaction and makes no product call. A claim is never undone: a request whose send failed is not sent again (2.6c's 15 s rule fails its decision).
  - `OcuRush.Production.EntryService` extends `Ens.BusinessService` with `ADAPTER` `OcuRush.Production.DecisionAdapter`. Its `OnProcessInput` sends a `ChoiceRequest` with `SendRequestAsync("OcuRush Choice", …)`; any other input is an error.
  - `OcuRush.Production.ChoiceOperation` extends `Ens.BusinessOperation` with no adapter. A `MessageMap` sends `ChoiceRequest` to `Complete`. While `Reset.InProgress()`, or when the request's `Run` is not `Reset.Run()`, `Complete` returns OK and sends nothing (AD-5's refusal; there is no log yet, DW-68). Otherwise it calls `Issues.CompleteWorkflow(IssueId, Letter, {run, day, eventUid: SceneId})` and returns its status. It writes nothing in the store and takes no lock.
  - `Install.ProductionItems` lists, in this order: `OcuRush Workflow`, `OcuRush Scene`, `OcuRush Entry` (`OcuRush.Production.EntryService`, pool 1: one polling job) and `OcuRush Choice` (`OcuRush.Production.ChoiceOperation`). `List` gives the season pool, `max(3, maxScenesPerDay + 1)`, to both `OcuRush Scene` and `OcuRush Choice` (AD-15).
- **Gateway.** `Issues.CompleteWorkflow(issueUid, option, context = "", Output httpStatus)` is documented REST with no letter: `POST /api/SC/scbi/v1/completeissueworkflow/<uid>` with `{"selectedOption": option}`. A non-2xx answer is an error. `ROUTES` gains `POST /api/SC/scbi/v1/completeissueworkflow/{uid}`. No other gateway method is added, and AD-1 keeps its letters (a) to (j).
- **State.** In `Engine.State`, a scene's `decision` comes from its `Decision` row, read by SQL with the run: `{status, productStatus, outcome: null, option: {id, letter}}`. With no row it is `{status: null, productStatus: null, outcome: null, option: null}`. `Sent` is not shown. While the decision's `productStatus` is neither `confirmed` nor `repaired`, `real.issue` is `{uid, status, kpi}` from the `IssueCache` row (both `null` when there is no row), and that issue is not read from the product. `real.kpi` is read as before. The phase rules are unchanged: a chosen scene is still `ready` until 2.6b.
- **Contract.** `tests/contract/state-shape.json` gains `decision.option`, required, nullable, `{id, letter}` with the letter enum. `docs/api.md` gains the route, its errors, the decision and the issue-cache sentence (Design Notes, "Public text").
- Destructive work runs only on throwaway `ocr-2-6-*` stacks bound to 127.0.0.1. Read-only probing of the dev slot `c50-rush-a` uses profile `ocurush-slot-a`, with the namespace named on every call.

**Never:**
- No effect, ledger row, `applied` status, `WorkflowActionStatus` call or change to `SceneProcess.OnResponse` (2.6b). No product-status polling, no repair, no 15 s rule and no re-choice of a failed decision (2.6c). No seat or `423` (4.2).
- No product read of a chosen scene's issue while its `productStatus` is not final, except the one read in step 3, which happens before the decision exists.
- No world lock around a product call. The turn is taken before the world lock, never under it.
- No `Ens*` call outside `OcuRush.Product.*` (the hosts only call their own inherited methods), no new AD-1 letter, no `Production.SendChoice`, and no second role adder.
- The polling job never takes the world lock or the turn lock, never opens a transaction, and holds no row lock beyond its one claim statement.
- No change to `irislib/`, `irissys/`, `_bmad/`, `.claude/`, `CLAUDE.md`, the spine or `epics.md`.

## I/O & Edge-Case Matrix

Measured on `ocr-2-6-measure` and `ocr-2-6-poll` (Design Notes). All rows are sent over real HTTP after a new game and `POST /day/advance`, with `GET /state` read until the phase is `scenes`.

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Choice | `POST /scenes/<id>/choice` `{"option": "whole-lot-markdown"}` | `202` within 500 ms. The body is `{run, scene: <id>, decision: {status: pending, productStatus: awaiting, outcome: null, option: {id: whole-lot-markdown, letter: A}}}`. One `Decision` row and one `IssueCache` row (`workflow`, `OcuRushExpiry`) exist. Within 0.5 s the decision is `Sent` and one `ChoiceRequest` was sent (measured 22-97 ms after the commit). Within 1 s, the product's task for the issue is `Completed` with `%Action` `A` and the scene process has ended. Within 7 s, the scene's `real.calls` holds `POST …/completeissueworkflow/<uid>` with `200` (the call returns after 5.0 s) | — |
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
| Roles | Probe app like `/ocurush/api`, `POST /engine/choice/<id>/<option>` | `202`-equivalent reply; the decision is recorded and sent by the poll. Roles after equal roles before, and the request cannot write `%DB_SC` after | — |
| Poll latency | Eight unsent `Decision` rows of run − 1, inserted by the test at staggered times | Each is `Sent` within 0.5 s of its insert (measured max 97 ms over 30) and refused by `OcuRush Choice`; nothing reaches the product | — |
| Stale request | An unsent `Decision` of run − 1 carrying the ready scene's issue and letter `A` | It is sent; no completion call is logged, and the task still waits | — |
| Unsent at a reset | The game marked `resetting`; an unsent `Decision` of the current run; `POST /game` | Nothing is claimed or sent while `resetting` (still unsent 1 s later); after the new game no `Decision` row is left and `Unclean()` is `""` (measured; new game 0.28 s) | — |
| Reset 100 ms after a choice | Choice; `POST /game` 100 ms later; wait 15 s | `Test.GameCase.Unclean()` is `""`: the starting fingerprint (issues, analyses, tasks, processes 0) and no store row (measured 3 of 3 with the poll; new game 4.96-5.02 s) | — |

</intent-contract>

## Code Map

- **New** `src/OcuRush/Engine/Choice.cls` (extends `%RegisteredObject`; not named `Choose`, because `Engine.Scenes.Choose` is the trigger evaluator): `Accept(sceneId, optionId, Output result) As %Status`, the pure `Verdict(...)`, the refusal words as parameters, the private `Look` (the no-lock reads, by SQL, like `Engine/State.cls:81` `Rows`) and `Record` (under the world lock). `Record` follows `Engine/Advance.cls` `MarkScene` (the world lock, `TSTART`, a SQL re-read, release on every path).
- **New** `src/OcuRush/Store/Decision.cls` and `src/OcuRush/Store/IssueCache.cls` (`%Persistent`). Follow `Store/Scene.cls:40`: a unique index gives `SceneIdIdxOpen`/`IssueIdIdxOpen`. `Decision.Claim` follows `Store/Scene.cls` `KeepView` (one SQL statement, the row count as the answer, a thrown status on SQLCODE < 0). Leave the `Storage` blocks to the compiler.
- **New** `src/OcuRush/Production/ChoiceRequest.cls`, `Production/DecisionAdapter.cls`, `Production/EntryService.cls` and `Production/ChoiceOperation.cls`. Shape them on `Production/SceneProcess.cls` (plain ObjectScript; the run and reset check at l.29-36; no lock; it already reads `OcuRush.Store.*` directly). The adapter's loop rests on `irislib/Ens/InboundAdapter.cls` `OnTask` and `irislib/Ens/BusinessService.cls` `OnTask`, which raises a `CallInterval` under 1 to 1 and calls the adapter again at once when `%WaitForNextCallInterval` is 0 (read them; cite by name only).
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
- **Changed** `src/OcuRush/Product/Issues.cls`: `CompleteWorkflow` on `BIPATH` (l.8), shaped like `StartAnalysis` (l.116), with its uid check.
- **Changed** `src/OcuRush/Product/Gateway.cls:43` `ROUTES`.
- **Unchanged** `src/OcuRush/Product/Production.cls`: no new method (no `SendChoice`, no `ENTRYITEM`).
- **Changed** `src/OcuRush/Product/Analysis.cls:149` `Tasks()`, a (g) check: each task also gives `status` (`%Status`) and `action` (`%Action`). `Test.Scene:202` and `:417` read fields by name, so the added keys break nothing.
- **Changed** `src/OcuRush/Install/ProductionItems.cls`: the XData (l.43-46) and `List` (l.21-29). Replace the single `SCENEITEM` test in `List` with a list parameter `SEASONPOOLED` = `OcuRush Scene,OcuRush Choice`, and keep `SCENEITEM`, which `Test.Production`, `Test.Scene` and `Analysis.SceneRequestCount` use. `OcuRush Entry` has `poolSize` 1 and no settings. Update the class doc (l.1-8). `Analysis.ClearSceneWork` (l.96) already aborts the queue of every listed item, so reset purges `OcuRush Choice`'s queue (AD-5 step 2) with no change.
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
- **Unchanged** `src/OcuRush/Product/Security.cls:41` `ENGINEGRANTS` and `ENGINERESOURCES`. The route now only writes the store, which the existing `OcuRush_Store` schema grant covers. The polling job runs as the production's user and read and updated `Decision` rows on `ocr-2-6-poll` (measured).
- **Tests:**
  - **New** `src/OcuRush/Test/ChoiceRule.cls` (pure, extends `%UnitTest.TestCase` like `Test/ComposerRule.cls`).
  - **New** `src/OcuRush/Test/Choice.cls` (extends `Test.ApiCase`).
    - It counts the requests sent as rows of `OcuRush_Production.ChoiceRequest` before and after; messages outlive a reset, so it compares the difference.
    - It reads `Sent` from `OcuRush_Store.Decision`, and inserts and deletes its own run − 1 rows (scene ids `OCR-<run−1>-D1-test-<n>`) by SQL, so it leaves no row behind.
    - It sees the process end with `Analysis.WaitingProcessCount()` and the task with `Analysis.Tasks()`.
    - Its waits are `Hang` loops (no clock read): a wait "within 0.5 s" is at most 25 rounds of `Hang 0.02`. Its route timings come from `ApiCase.Send`'s `ms`.
  - **Changed** `Test/ApiCase.cls`: `Send` (l.55) and `Post` (l.71) gain `entity = ""`, passed to `Request` (l.29, which already takes it), so the one clock read stays in `Send`. A `Choose(sceneId, option, .body, .ms)` helper posts the JSON. `Test.State`'s helpers move up into `ApiCase` unchanged, so `Test.Choice` shares them and does not copy them:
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
    - the totals (l.86-87) become 68 methods and 21 parameters;
    - the docs (l.1-12, l.63-66) name Story 2.6.
  - **Changed** `Test/Boundary.cls`. The letters stay (a) to (j); `Letters()` and its texts are unchanged.
    - `TestTheSceneProcessTakesNoLock` (l.669-679) also scans `OcuRush.Production.ChoiceOperation`, `OcuRush.Production.EntryService` and `OcuRush.Production.DecisionAdapter`, with the class doc updated; its "more than 15 methods" bound stays.
    - A new `TestTheProductionHostsOpenNoTransaction` scans the four host classes and `OcuRush.Store.Decision`'s `Unsent` and `Claim` through `ScanSceneClasses` for `(?i)\bTSTART\b|\bLock\s+\+?\^`. The detector is first shown red on `TSTART` and on `Lock +^X(1)` and green on `Set x = 1`.
    - `Engine.Choice` is not added to the lock scans, because it takes the world lock through `WorldLock`. `Test.Reset`'s region scan already covers its `Record` region (six regions now; it expects at least 5): no product call, no `TurnLock` and no `Turn` call inside it.
  - **Changed** `Test/StateRule.cls`: the `ReadyScene` fixture (l.30) gains `option: null`, and `TestEveryKeyOfAFullStateIsRequired` (l.102) covers `decision.option`.
  - **Changed** `Test/State.cls`: l.123 and l.242 also expect `option` `null`, and the helpers listed under `ApiCase` are gone from it.
  - **Changed** `Test/Production.cls`: l.130 (the count) and l.253 (`items.%Get(0)`) checked against the longer list; a pool assertion for `OcuRush Choice` next to the scene item's (l.127), and `OcuRush Entry` keeps 1 job.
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
- `src/OcuRush/Store/Decision.cls`, `Store/IssueCache.cls`: the store, `Sent`, `Unsent` and `Claim` (AD-3, AD-5, Concurrency).
- `src/OcuRush/Production/ChoiceRequest.cls`, `DecisionAdapter.cls`, `EntryService.cls`, `ChoiceOperation.cls`, and `src/OcuRush/Install/ProductionItems.cls`, `ci/install-test.sh`: the hosts, the poll and the items (AD-1, AD-3, AD-5, AD-15).
- `src/OcuRush/Engine/Choice.cls`: the check and the record (AD-2, AD-3, AD-5, Concurrency).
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
  - `TestEachDecisionIsSentWithinHalfASecond` (matrix "Poll latency");
  - `TestARequestOfAnEarlierRunSendsNothing`;
  - `TestAResetClearsADecisionNotYetSent` (matrix "Unsent at a reset");
  - `TestAResetAHundredMillisecondsAfterAChoiceLeavesTheStartingFingerprint`.

  Every `202` and `200` body passes `Shape.Check` where it is a state, and the 202's `decision` passes the shape file's `decision` schema.
- `src/OcuRush/Test/Boundary.cls`: `TestTheProductionHostsOpenNoTransaction` and the wider lock scan.

**Acceptance Criteria:**
- AC 1 (AD-3, AD-9): Given a ready scene, when `POST /ocurush/api/scenes/<id>/choice` is sent with one of its option ids, then it answers `202` with `{run, scene, decision: {pending, awaiting, null, {id, letter}}}` within 500 ms. One `Decision` (run-stamped) and one `IssueCache` row are recorded. Within 0.5 s `OcuRush Entry`'s poll has marked the decision sent, and one `ChoiceRequest` went to `OcuRush Choice` (`TestAChoiceIsAcceptedAtOnceAndTheProductCompletesTheWorkflow`).
- AC 2 (Integration, Rule 1): Given that choice, when `OcuRush Choice` consumes the request, then within 1 s of the `202` the product's workflow task of the scene's issue is completed with the option's letter and the scene process has ended. Within 7 s, `GET /state` shows `POST /api/SC/scbi/v1/completeissueworkflow/<uid>` with `200` in the scene's `real.calls` (the same test).
- AC 3 (AD-3): Given a choice, when the same option is posted again, then `202` with the same decision and no second request. When another option is posted, then `409 choice-made` and the decision is unchanged (`TestTheSameOptionAgainIsAcceptedAndAnotherIsRefused`; `Test.ChoiceRule`).
- AC 4 (AD-3, issue cache): Given a choice, when `GET /state` is read 0.2 s and 6 s after it, then each answers `200` within 1 s and fits the shape. `decision` is as in the `202`. `real.issue.status` is the cached `workflow` in both reads, while the product's own list holds `workflow action triggered` at 6 s. No call-log row reads that issue after the choice except `OcuRush Choice`'s completion (`TestTheStateShowsThePendingDecisionAndTheCachedIssueWithoutWaiting`).
- AC 5 (edges): Given a bad body, an unknown option, an unknown scene, a scene not ready, no game or a reset in progress, when a choice is posted, then `400 bad-request`, `400 no-such-option`, `404 not-found`, `409 not-ready`, `409 no-game` or `409 reset-in-progress`, and no `Decision`, `IssueCache` or `ChoiceRequest` is made (`TestAChoiceThatCannotBeTakenWritesAndSendsNothing`).
- AC 6 (AD-13, Concurrency): Given another job holds the turn, when a choice is posted, then `409 busy` after about 5 s and nothing is written. Given a request under an application like `/ocurush/api`, when it chooses through `Turn`, then the decision is recorded and later sent, its roles after equal its roles before, and it cannot write `%DB_SC` afterwards (`TestAChoiceWaitsItsTurnAndHoldsTheEngineRoleForThatCallOnly`; `Test.WebApps` green).
- AC 7 (AD-3 timing, AD-5): Given eight unsent decisions of an earlier run inserted at staggered times, when the poll runs, then each is sent within 0.5 s of its insert and none reaches the product (`TestEachDecisionIsSentWithinHalfASecond`). Given a decision of an earlier run with the ready scene's issue, when `OcuRush Choice` takes it, then it sends nothing and the task still waits (`TestARequestOfAnEarlierRunSendsNothing`). Given the game marked `resetting` and an unsent decision, when a new game runs, then nothing was sent and no `Decision` row is left (`TestAResetClearsADecisionNotYetSent`). Given a choice, when a new game starts 100 ms later, then 15 s later `Test.GameCase.Unclean()` is `""`: the starting fingerprint with no issue, analysis, task or waiting process, and no store row (`TestAResetAHundredMillisecondsAfterAChoiceLeavesTheStartingFingerprint`).
- AC 8 (contract, static): Given the tree, when `Test.StateRule`, `Test.Boundary`, `Test.Reset`, `Test.Clock`, `Test.Gateway`, `Test.ProductMemberMap`, `Test.Production` and `Test.WebApps` run, then they pass:
  - the shape file requires `decision.option`;
  - no new letter, and no `Ens*` call sits outside the gateway;
  - the hosts and `Engine.State` take no engine lock, and the hosts and the claim open no transaction and take no lock;
  - the completion is on the allowlist;
  - the items are listed with their pools;
  - the engine role holds exactly its listed access.

  `docs/api.md` describes the route, its errors and the decision, and claims only what the route does (manual check). Every `tests/ci/*.test.sh` and `ci/install-test.sh` exit 0, and every unit batch passes.

### Review Findings

Code review 2026-12-04 (follow-up review after QA; full mode; layers blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor, plus the reviewer's own Rule 2 check). 32 raw findings, 23 entries: 12 patch, 0 decision-needed, 0 defer, 11 rejected or closed.

- [x] [Review][Patch] (high, AD-1, Rule 6) `Test.ChoiceHosts` builds production hosts in the test process: `ChoiceOperation.%New("OcuRush Choice")` and `EntryService.%New("OcuRush Entry")` run `Ens.Host`'s constructor (production configuration, `OnInit`) outside the production and outside the gateway; AD-1 gives tests no package exemption. Fix: the operation's refusal and the service's input check become pure class methods (`ChoiceOperation.Refuses(run)`, `EntryService.Takes(input)`) that the hosts call and the test calls directly [src/OcuRush/Test/ChoiceHosts.cls:70,89]
- [x] [Review][Patch] (medium, Rule 19) The restart check "the entry item runs one job again" cannot fail: `HostJobs` gives "" with no job and `$Length("", ",")` is 1 [src/OcuRush/Test/Production.cls:262-266]
- [x] [Review][Patch] (medium, Rule 19 readiness) The reset-after-a-choice test posts the new game 100 ms after the request row, before anything shows `OcuRush Choice` passed its reset check; a late dequeue makes the operation refuse and the test fail on correct code. It now waits for the product's task to be completed (the completion is under way) and posts at once, about 100 ms after the choice (also answers the acceptance auditor's "100 ms after the claim, not the choice") [src/OcuRush/Test/Choice.cls:398-405]
- [x] [Review][Patch] (medium, Rule 19 readiness) The state test reads the call log and the product's list after fixed sleeps of about 6 s, before the completion has answered; a product answer a little over 5 s turns it red. It now waits for the completion first [src/OcuRush/Test/Choice.cls:235-248]
- [x] [Review][Patch] (medium, Rule 19) The unsent-at-reset test has only negative assertions, so it is green when the polling job is not running; it now first shows the poll claims a decision of the earlier run [src/OcuRush/Test/Choice.cls:372-391]
- [x] [Review][Patch] (medium) The option-to-letter mapping is only tested with option A: a `Look` or `Record` that always wrote `A` would complete a player's B as A in the product with every test green. The AC 1 test now chooses the second option and checks `B` in the answer, the row and the product's task [src/OcuRush/Test/Choice.cls:146-173]
- [x] [Review][Patch] (medium, Rule 2) `Test.ChoiceHosts.Count`, `Insert` and its inline `DELETE` copy `Test.Choice.Count`, `InsertDecision` and `DeleteDecisions`; the three move up into `Test.GameCase`, the base both extend [src/OcuRush/Test/ChoiceHosts.cls:17-30,62; src/OcuRush/Test/Choice.cls:27-31,101-111]
- [x] [Review][Patch] (low) The entry-service test's "no request was sent" cannot fail (neither input is a `ChoiceRequest`); gone with the rewrite of the first finding [src/OcuRush/Test/ChoiceHosts.cls:98]
- [x] [Review][Patch] (low) The state's cache rule is tested for `awaiting` and `confirmed` only; `repaired` (read live) and `actionError` (cached) are now set by SQL and read too [src/OcuRush/Test/Choice.cls:249-251]
- [x] [Review][Patch] (low) `TestAChoiceRightAfterTheAdvanceFinishesTheDayItself` retries on any 409 though its doc says `not-ready`; every 409 it gets is now checked to be `not-ready` [src/OcuRush/Test/Choice.cls:434-437]
- [x] [Review][Patch] (low) AC 1's 0.5 s and AC 2's 1 s are measured from points after the store checks and the other waits (up to about 2 s from the 202); one loop from the 202 now records when the decision is sent, the request made and the task completed [src/OcuRush/Test/Choice.cls:165-173]
- [x] [Review][Patch] (low) `OcuRush.Store.Decision` (the polling job's `Unsent` and `Claim`) is not in the engine-lock scan, so a `WorldLock` call added there would pass both scans [src/OcuRush/Test/Boundary.cls:677]

**Rejected and closed** (one line each; terminal, no ledger entry):
- `false` (blind-hunter) The choice route reads a body without requiring `application/json`, a CORS simple request: the routes take no ambient credential, so a cross-site post can do nothing a direct request cannot; the seat token of 4.2 travels in a header, which forces a preflight.
- `false` (acceptance-auditor) The reset test's `tMs >= 3000` goes against AD-17: the wait is the product's (DW-52, owned by 2.7) and pins the ruled `docs/api.md` sentence; a red when the wait disappears correctly flags that sentence.
- `false` (verification-gap) Another scene's live issue read may wait during a completion: the state and `Accept` read issues with the list call, which measured 6-8 ms even for the issue under completion (Design Notes, "Reads during the 5 s").
- `false` (verification-gap) AC 8 and AC 6's roles half lack `mutation:` lines: Rule 19 asks one demonstrated mutation per AC, and AC 1 to AC 8 each have one or more.
- `low` `by-design` (edge-case-hunter) The `POST /game` sentence of `docs/api.md` does not hold for a new game in the first ~0.1 s after a choice (the choice is dropped, nothing waits): ruled public text U-26; changing it is a veto-window item.
- `low` rejected (blind-hunter, verification-gap) `Test.ChoiceHosts` is missing from this spec's unit batches and declared count: the fix edits the spec; `ci/unit-test.sh` with no class list runs it (Rule 8 holds). For the lead: the batches gain `ChoiceHosts`, and the declared count is 300 + 18.
- `low` rejected (blind-hunter, acceptance-auditor) Bookkeeping: DW-83 still `open`, the Auto Run Result's "unverified risk" and test counts, `deferred: []`: the fix edits the spec or the ledger, and DW-83 is the lead's `ledger_adjudicated` call (QA's rewrite and this review's readiness patch address it).
- `low` `wontfix-theoretical` (blind-hunter) No test shows `Claim` waits for an uncommitted decision and finds nothing after a rollback: `Record` writes nothing fallible after the insert; real if `Claim`'s `UPDATE` gained `%NOLOCK` or `Record` wrote after the decision.
- `low` `wontfix-theoretical` (blind-hunter) A real earlier-day scene's `not-found` is untested: the advance refuses while any scene of the day is not `failed`, so an earlier day's scene is `failed` and dropping `Look`'s day filter turns 404 into 409 with nothing written; real if 2.6b lets a day advance past a scene that can still take a choice.
- `low` `wontfix-accepted` (blind-hunter) The 2.6 product measurements are not in `docs/handoff/platform-facts.md`: `docs/handoff/spike-findings.md` already holds the 5 s completion, the task completed at the call's start and the waiting single read, and the spine's "Product defects" row holds the rest; new public text is a veto-window item. reopen_if: a later story's plan relies on a completion fact found in neither.
- `low` rejected (verification-gap) The poll-latency test counts completions 1 s after its fake earlier-run requests, before a wrongly sent completion might be logged: the run refusal's pinning test is `TestARequestOfAnEarlierRunSendsNothing` (task and process assertions, mutation recorded); a stronger check here would read `Ens.MessageHeader` from a test (AD-1).

## Spec Change Log

- 2026-12-04 (lead spec gate): split accepted; AD-1 letter (k) not accepted (U7 comply) — re-plan with the polling inbound adapter on `OcuRush Entry`. Status reset to draft.
- 2026-12-04 (re-plan, plan stage): applied the rulings. The intent contract changed where the ruling named it: the Approach, step 4 and the former step 5 (no send from the engine), the `Sent` flag with `Unsent`/`Claim`, the adapter and the hosts, the Gateway block (`SendChoice` dropped), the Never list, and the matrix (rows "Choice", "Roles", "Poll latency", "Stale request", "Unsent at a reset", "Reset 100 ms after a choice"). Measured on `ocr-2-6-poll` (Design Notes): `Ens.BusinessService` floors `CallInterval` at 1 s, so the adapter waits its own 0.1 s and asks to be called again at once. Added `TestEachDecisionIsSentWithinHalfASecond`, `TestAResetClearsADecisionNotYetSent` and `Test.Boundary:TestTheProductionHostsOpenNoTransaction`. `Production.SendChoice`, `ENTRYITEM` and the `Test.Boundary` letter-range change are gone.

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 32 findings — high 0, medium 4, low 26, false 2, maybe-false 0
- findings:
  - `[low]` `[reject]` Blind: a send or completion that fails leaves the decision `pending` forever — 2.6c's 15 s rule fails and re-offers it; the spec's Never list excludes it and the docs say a decision stays `pending`.
  - `[medium]` `[patch]` Blind: the `not-ready` refusal for a scene whose issue the product no longer holds is untested — added `TestAChoiceForAnIssueTheProductNoLongerHoldsWritesNothing` with its mutation line.
  - `[low]` `[reject]` Blind: the docs' new-game wait is neither implemented nor asserted — ruled public text U-26, measured 4.96-5.02 s (the product's own analysis lock); no code of ours is meant to produce it.
  - `[low]` `[patch]` Blind: `CompleteWorkflow` has no direct test — added `Test.Issues:TestCompleteWorkflowRefusesABadUidAndAnEmptyOption` (uid with a slash, empty option) with its mutation line.
  - `[low]` `[reject]` Blind: the `TRANSACTIONS` regex misses abbreviations — the spec names the detector; hosts are reviewed code, and nobody abbreviates `TSTART` here; the fix adds regex complexity.
  - `[low]` `[reject]` Blind: `Look` reads the decision without the run while `State.Rows` joins with it — a scene id embeds its run and `SceneId` is unique, so a cross-run row cannot answer for today's scene.
  - `[low]` `[reject]` Blind: wall-clock bounds are fragile on a loaded host — the bounds are the measured AC values; loosening them would weaken AC 1 and AC 7.
  - `[low]` `[reject]` Blind: the poll runs ten times a second even when idle — ruled design (AD-1 comply path), cost measured at about 3 ms CPU a second.
  - `[low]` `[reject]` Blind: the state does not show that the issue is a cached copy — shape and sentence ruled U-26; adding a key is a public-text change.
  - `[false]` `[reject]` Blind: an oversized `option` is not bounded — an option that is none of the scene's ids never reaches the store (`$ListFind` fails first, `no-such-option`).
  - `[low]` `[reject]` Edge: a claimed decision is never sent again after a failed send — ruled (Design Notes 13): no second completion of an issue; 2.6c fails and re-offers it.
  - `[low]` `[reject]` Edge: a failed completion is only logged — same ruling; 2.6c owns it.
  - `[low]` `[reject]` Edge: no re-check of the reset after the 5 s call — the completion has been sent; a late error is logged and the reset's cleanup handles the issue (measured: 3 of 3 clean).
  - `[low]` `[reject]` Edge: an issue whose status is not `workflow` is not refused — a ready scene's issue is in workflow, and a second completion answers 400 harmlessly (measured); the fix adds a status rule the spec does not give.
  - `[low]` `[reject]` Edge: a ready scene's `View` without options — the view is written by the engine with its options; no path produces one without.
  - `[low]` `[reject]` Edge: the `TRANSACTIONS` regex weakness — same as the Blind row on the regex.
  - `[low]` `[reject]` Edge: the no-transaction scan pins its regex, not the property — a source scan by design (spec); the claim statement is read as one statement.
  - `[low]` `[reject]` Edge: the docs' new-game wait depends on the product's locking — same as the Blind row; the text states the measured fact.
  - `[medium]` `[patch]` Verification gap: `Accept`'s own phase 2 and settle steps are pinned by no test — added `TestAChoiceRightAfterTheAdvanceFinishesTheDayItself` (no state read between the advance and the choice), mutation recorded.
  - `[medium]` `[patch]` Verification gap: the issue-gone `not-ready` branch is untested — the same test as the Blind row.
  - `[medium]` `[defer]` Verification gap: the reset-after-choice pin may run before the claim and so not overlap a completion — a timing assertion would flake the other way (reset before the claim takes 0.3 s); deferred with the unexplained single failure, severity medium (unverified).
  - `[low]` `[patch]` Verification gap: a `confirmed` decision reading the issue live is unpinned — added a SQL-set `confirmed` read at the end of the state test, mutation recorded.
  - `[low]` `[patch]` Verification gap: the choice route's "sets no cookie" is unpinned after `Test.Routes` was narrowed — added the cookie check to the same-option test, mutation recorded.
  - `[low]` `[patch]` Verification gap: `CompleteWorkflow`'s guards are untested — the same test as the Blind row.
  - `[false]` `[reject]` Verification gap: ACs without a `mutation:` line — every AC 1 to 8 has at least one recorded mutation; Rule 19 asks one per AC, not per assertion.
  - `[low]` `[reject]` Verification gap: tests ignore `WaitCompleted`'s result and do not check the polling job is up — a late completion shows in the next test's `Unclean`; a down job turns the test red, never green.
  - `[low]` `[reject]` Verification gap (other): the `TRANSACTIONS` regex — same as above.
  - `[low]` `[reject]` Verification gap (other): `Record`'s under-lock `same`/refusal branch has no test — the turn lock serializes requests, so the branch is defensive and cannot be reached over HTTP.
  - `[low]` `[reject]` Verification gap (other): nothing observes a failed completion in the event log — 2.6c owns the follow-up.
  - `[low]` `[reject]` Intent: the cookie-free claim is unpinned — carried to the patched cookie check above.
  - `[low]` `[reject]` Intent: `Claim` returning 0, the adapter stopping at the first error, `PollSeconds` and the `500` path have no test of their own — each is exercised or mutated through the poll tests; a direct test adds no AC.
  - `[low]` `[reject]` Intent: the docs sentence on `POST /game` after a choice rests on a measurement and no assertion of the wait — ruled text U-26.

## Design Notes

**Governing ADs:**
- AD-3: the route, `Decision` and its two statuses, `202`/`409`, Entry → Choice, the issue cache, the 15 s window the send must fit (measured: the poll adds at most about 0.1 s);
- AD-1, as written: the gateway; `CompleteWorkflow` is documented REST; no new letter, and no `Ens*` call outside `OcuRush.Product.*` (the hosts extend `Ens` classes and call only their own inherited methods, as `SceneProcess` does);
- AD-2: the next mutating call reruns phase 2; the hosts never open the issue object;
- AD-5: the run on every unit of work, the stale refusal, reset after a choice, reset of an unsent decision;
- AD-9: the route list, the shape, keys only added;
- AD-13 and Conventions "Player-request privileges": the engine role for one call;
- AD-15: the items and pools;
- AD-17: timing (click to outcome 0.5 s is 2.6b's; the poll keeps it reachable);
- AD-19: no clock but the counter `Advance.Now`.

Conventions: API JSON, Concurrency (turn, then world; no lock around a product call; the polling job holds neither), Engine state (re-read under the lock), Output, Product defects (the measured `completeissueworkflow` 5 s facts), Public text.

**Measured while planning, first pass** (throwaway `ocr-2-6-measure`, 2026-12-04, removed; the dev slot was not used; scratch classes on the stack only; 3 runs a row unless noted):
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
- **New game 100 ms after a choice.** The new game answered `200` in 4.91-4.93 s; it waits on the issue's analysis lock until the completion returns. 15 s later, `Test.GameCase.Unclean()` was `""` all 3 times. Started 1 s into a completion, a new game took 4.02 s.
- **Action status (for 2.6b and 2.6c).**
  - `SC.Core.Util.IssueUtil.WorkflowActionStatus(uid, $$$OK)` inside `OnResponse` blocks 5.0 s (it waits for `workflow action triggered`). The issue is then `closed` at 5.04 s.
  - With an error status, it blocks 5 or 10 s, and the issue ends in `workflow action error`.
  - Called from another job after the completion returned, it took under 1 ms and closed the issue (or set the error).
  - Called on an issue already in `workflow action error`, it took 25 s, returned an error and left the issue in error. (Inference: AD-3's repair works for an issue still at `workflow action triggered` and not for one in `workflow action error`; 2.6c must settle it.)

**Measured for the re-plan** (throwaway `ocr-2-6-poll`, 2026-12-04, built and started by this stage and removed by it; the dev slot was not used; scratch copies of `Store.Decision` with `Sent`, `ChoiceRequest`, `DecisionAdapter`, `EntryService`, `ChoiceOperation`, a `ProductionItems` with the two items, and a `Gateway` with the completion route, loaded on the stack only):
- **The service floors the interval.** With the adapter's `CallInterval` at `0.1` and the default `OnTask`, the service polled 5 times in 5 s: `Ens.BusinessService` `OnTask` raises a `CallInterval` under 1 to 1. With the adapter hanging 0.1 s and setting `%WaitForNextCallInterval = 0`, it polled 49 times in 5 s (19-20 in 2 s after a restart).
- **Latency.** Decision commit to claim: 0.1 / 46.3 / 96.5 ms (min / mean / max, 30 decisions at random offsets); to the operation's `Complete`: 0.4 / 46.6 / 96.9 ms. Real choices: claim 22-89 ms after the commit (5 runs), the completion `200` after 5.03-5.10 s, then the task `Completed` with `%Action` `A` and no waiting process. So click to `OnResponse` is at most about 0.1 s + 68 ms.
- **Cost.** The polling job used 30 ms of CPU and 2,184 global references in 10 s (about 0.3 ms and 22 references a poll). The container sat at 0.2-0.7 % CPU.
- **Locks and transactions.** Over 53 samples of `^$LOCK`, the only lock the polling job held was the product's own per-job lock `^Ens.JobLock("sys",<pid>)`, which every host job holds (the `OcuRush Choice` jobs too). A decision inserted in an open transaction was claimed exactly at its commit (2.000 s after the insert, at the 2.000 s commit). After a rollback it was never claimed or sent.
- **Reset.**
  - New game 100 ms after a polled choice: `200` in 4.96-5.02 s. 15 s later `Unclean()` was `""` with 0 decisions, waiting processes and tasks (3 of 3).
  - A decision inserted unsent while the game was `resetting` was still unsent 1 s later. The new game then took 0.28 s, left 0 decisions, and nothing was claimed or sent; `Unclean()` was `""`.
  - Production stop with the poll running: 0.08 s, start 0.04 s, polling resumed.
- **Events.** No event-log row came from `OcuRush Entry` or `OcuRush Choice`.
- **Stale run.** Every decision of run − 1 reached `Complete` and was refused (30 of 30); nothing reached the product.

**Decided in-stage (small, reversible, inside this story):**
1. The option is named by its content id (`{"option": "whole-lot-markdown"}`), which the state shows next to the letter. The letter is the product's `selectedOption`.
2. A choice finishes the day first, as an advance does: phase 2 while `raising` (AD-2), then `Settle`. So a choice made right after the scene turned `ready` needs no state read before it.
3. The decision is written under the world lock (Concurrency: a game-state write, re-checked there), as the transaction's last write. The engine does not send; the `202` answers right after the commit, and the poll sends the decision within about 0.1 s (measured max 97 ms). AD-3's "records a `Decision`, sends a request through `OcuRush Entry` … and answers `202`" holds with the send just after the answer, as the ruling directs.
4. The issue is read once, before the lock, to fill the cache with the product's own status at the click. A scene whose issue the product no longer holds is `not-ready`, and nothing is recorded (the safe choice: no decision that can never be carried out).
5. One decision per scene (a unique `SceneId`). The same option posted again records nothing new, so nothing is sent twice.
6. `OcuRush Choice` checks the run and the reset without a lock: it writes nothing in the store, and the world lock may not be held around a product call. The authoritative stale-run refusal under the lock is 2.6b's apply step. Its silent exit matches the scene process's (DW-68, with the owner).
7. `decision.outcome` stays `null` until 2.6b applies the choice. `decision.option` is added so the page can mark the chosen option. `Sent` is internal and not shown.
8. The phase is unchanged: a chosen scene stays `ready`, so the phase stays `scenes` until 2.6b's `applied`.
9. The cache is a store class of its own (`IssueCache`, as the spine's Structural Seed names it), not columns of `Decision`, so 2.6c's polling updates one row per issue.
10. Measured: the issue list does not wait during the completion; only the single read does. The cache is kept anyway, because AD-3's rule and the 2.5b bullet ask for it, and because the product's status moves on (`workflow action triggered`) before it is final. The cache pin is the call log, not a time bound.
11. `OcuRush Choice` returns the completion's status. An error answer (for example the product's `400`) goes to the event log, and the decision stays `pending` until 2.6c's 15 s rule. In this story a chosen scene holds the day.
12. **The poll interval is 0.1 s, by the adapter's own wait.** The service never waits less than 1 s between calls, which would add up to 1 s to every click and put AD-17's 0.5 s click-to-outcome target (2.6b) out of reach. The adapter therefore hangs `PollSeconds` (0.1) and asks to be called again at once. The service still checks for a stop between calls (stop measured 0.08 s). The cost is about 3 ms of CPU a second; 0.1 s is the adapter base class's own `CallInterval` minimum. `CallInterval` is hidden from the settings, because it no longer governs the poll.
13. **Claim, then send, at most once.** The claim is one conditional `UPDATE` in its own statement, so one row is sent once even if a second poller ever ran. A send that fails after the claim is not retried: its decision stays `pending`, and 2.6c's 15 s rule fails it and offers the choice again. The safe side: no second completion of an issue.
14. **The poll pauses during a reset.** While `Reset.InProgress()`, the adapter claims nothing, and `Reset.ClearStore` (step 8, under the world lock) deletes the unsent rows. A claim that happened just before the reset sends a request that `OcuRush Choice` refuses while the reset runs, or by its run after it. The reset's queue abort (`Analysis.ClearSceneWork`, over every listed item) takes a request still queued for `OcuRush Choice`.
15. **The polling job holds nothing a reset or a turn needs.** It never names the world or turn lock (`Test.Boundary` scan), never opens a transaction (new scan), and its only row lock is the claim statement's own. That lock waits on a `Decision` insert until the commit, measured. A reset's `DELETE` of the store and a `Record` transaction can meet it only for the length of one statement.
16. `OcuRush Entry` has pool 1, since one polling job is the point. AD-15's "pool `maxScenesPerDay + 1`, at least 3" is applied to `OcuRush Scene` and `OcuRush Choice`, as ruled in U-26.
17. The adapter is its own class (`OcuRush.Production.DecisionAdapter`) because the ruling says the adapter reads the unsent rows; the service only sends. The hosts read and claim `OcuRush.Store.Decision` directly, as `SceneProcess` already reads and writes `OcuRush.Store.Scene`.

**Lead rulings (2026-12-04, unattended) — RE-PLAN against these (applied):**
- **Split: accepted** (decide, U5; `epics.md` now holds 2.6 "A choice is accepted at once", 2.6b, 2.6c, every AC kept). This spec implements 2.6 only; its sprint key is now `2-6-a-choice-is-accepted-at-once` (the spec file keeps its name). DW-14 and DW-72 are re-owned to 2.6b, DW-10 to 2.6c.
- **AD-1 letter (k): NOT accepted** (doctrine U7 step 1, comply): AD-1 is cited by done stories, so the run cannot add an exception. Re-plan with the **comply alternative**: `OcuRush Entry` gets a polling inbound adapter that reads unsent `Decision` rows from the store (a `Sent` flag on `Decision`), so no `Ens*` call is made outside the production. Choose the poll interval to keep the confirmation path inside AD-3's 15 s window with margin (measure it), note the added latency and the always-polling job, and keep the 202 answer immediate. Update steps 5, the hosts, the Code Map, the matrix, the tests and the verification; drop `Production.SendChoice` and the `Test.Boundary` letter-range change. **Applied:** poll 0.1 s, added latency at most about 0.1 s (measured max 97 ms), always-polling cost about 3 ms CPU a second, `202` with no send in it.
- **Veto window, inbox U-26: accepted as planned**: `Store.Decision` (plus the `Sent` flag), `Store.IssueCache`, `Production.ChoiceRequest`; the items `OcuRush Entry` (now with its polling adapter) and `OcuRush Choice` (pool at least 3) and the changed `Production:` install line; the route, its JSON body, the `202` reply, the five new errors, `decision.option`, the issue-cache sentence and the new-game wait note in `docs/api.md`.
- The four measured product facts are now in the spine's "Product defects" row. DW-52 carries the measured 4–5 s new-game wait after a choice.

**For the lead's ruling (veto window, new in the re-plan; recommended as written):**
- **Public text, one wording change forced by the poll.** The accepted routes-table sentence "The choice is recorded and sent to the product at once" would claim a send that now follows the answer by up to about 0.1 s. Recommended: "The choice is recorded at once and sent to the product within a fraction of a second; the answer does not wait for the product." Everything else in the accepted text is unchanged.
- Stated for the record, not new: no new grant, role or resource. The route writes only the store, and the polling job runs as the production's user (measured). No new class beyond the ruled ones except `OcuRush.Production.DecisionAdapter`, which stores nothing.

**Public text and API surface** (`docs/api.md`, US English, plain words; ruled U-26 except the marked wording):
- l.3 becomes "… and only `POST /scenes/<sceneId>/choice` reads a request body."
- The routes table gains `POST /scenes/<sceneId>/choice`: "Chooses an option of a scene of today that is ready. The body is `{"option": "<option id>"}`. The choice is recorded at once and sent to the product within a fraction of a second; the answer does not wait for the product. Posting the same option again answers the same; another option is refused." (the wording change above). Answer: `202` `{"run", "scene", "decision"}`.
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
- The `POST /game` row adds: "Started within about 5 seconds of a choice, a new game waits until the product has finished completing that choice's workflow." (Measured: 4.0-5.0 s.)

**Heads-up for later stories (no ruling needed now):**
- 2.6b: the click reaches `OnResponse` in at most about 0.1 s + 68 ms (measured pieces). The apply step and the page fetch must fit the rest of AD-17's 0.5 s.
- 2.6c: AD-3's repair ("re-report the action status from another job") is measured to fail on an issue already in `workflow action error`, and to work on an issue still at `workflow action triggered`. 2.6c's plan must settle which `actionError` it can repair, or ask for an AD-3 amendment. A claimed decision whose send failed stays `pending` with `Sent` 1; 2.6c's 15 s rule and re-choice must cover it (a re-choice may clear `Sent`).
- 2.7 (DW-52): a reset right after the season's last choice waits up to 5 s for that completion. That is above AD-17's 1 s reset target and past twice it. The play-through should measure its reset after the last completion has returned, or 2.7's plan should raise it.

**Ledger (Rule 17):** no inbox for this story after the split (DW-10, DW-14 and DW-72 moved to 2.6c and 2.6b). Measured for 2.6b's DW-14: route to `OnResponse` is now at most about 0.1 s (poll) + 68 ms. The 2.5b bullet (the state reads the issue cache while a choice is unconfirmed) is addressed by AC 4 and the matrix row "State while the product completes".

**Integration ACs (Rule 1):** AC 2. Over real HTTP, `Api.Game` → `Turn.Choose` → `Engine.Choice` → `Store.Decision` → `OcuRush Entry`'s `DecisionAdapter` → `EntryService` → `OcuRush Choice` → `Issues.CompleteWorkflow` → the product, which completes the scene process's task. The effects are observable on the product's task and on the state's `real.calls`.

**Consumed-by:**
- 2.6b: the scene process's `OnResponse` reads the `Decision` (pending, letter, run) under the lock and sets `applied`; `decision.outcome`; the scene status `applied`; the reset test gains effects.
- 2.6c: `OcuRush Choice` polls after `CompleteWorkflow` and writes `ProductStatus` and the `IssueCache`; the 15 s rule uses `ChosenAt`; re-choice changes `Verdict` for a `failed` decision.
- 2.7: the play-through chooses through the route or `Engine.Choice.Accept`.
- 4.1: the page posts the choice and reads `decision`.
- 4.2: the choice route checks the seat (`423`).

**Consumes:**
- `Engine.Turn`, `TurnLock`, `WorldLock`;
- `Advance.Raise`, `Settle` and `Now`;
- `Reset.Run`, `InProgress` and `ClearStore`;
- `Store.Game`, `Store.Scene` (`View`, `Status`, `IssueId`);
- `Product.Dataset.ListRecords`;
- `Engine.State`;
- `Analysis.ClearSceneWork` (the queue abort over the listed items);
- `Test.ApiCase`, `Test.GameCase`, `Test.WorldLock` holders, `Test.PlayerProbe`, `Test.Shape`;
- `Product.Production.DriftSceneItem`.

**Extend, don't copy (Rule 2):**
- `Turn.Choose` is one more `Serve` action.
- `Api.Game.Choose` answers through `Answer`, which gains the success status.
- `Engine.Choice.Record` follows `Advance.MarkScene`'s lock shape. A shared helper is not worth it for two short methods in two classes, and `Test.Reset`'s region scan reads them alike.
- `Decision.Claim` follows `Scene.KeepView` (one statement, the row count).
- `DecisionAdapter` extends `Ens.InboundAdapter`, overriding only `OnTask`.
- `CompleteWorkflow` is shaped like `StartAnalysis`.
- `ProductionItems.List` gives the season pool to a list of items instead of a second branch.
- `ApiCase.Send` and `Post` take a body instead of a second timed helper, and `Test.State`'s read helpers move up into `ApiCase`.
- `PlayerProbe`'s third engine route goes through `EngineCall`.
- `Unclean` counts store tables in one loop.
- The hosts follow `SceneProcess`'s run and reset check.
- `Test.Boundary`'s new transaction scan reuses `ScanSceneClasses`.

**Size.** About 2.5's size:
- seven new classes (an engine class, two store classes, four production classes);
- seven changed engine, product, install and Api classes (`Turn`, `Api.Game`, `State`, `Issues`, `Gateway`, `Analysis`, `ProductionItems`);
- the shape file and the docs;
- two new test classes (11 tests) and one new `Test.Boundary` test;
- about eleven changed test files.

It is one pass. Splitting the route from the hosts would leave a decision that nothing sends.

## Verification

Run every command from `/Users/jbrandt/git/contests/contest-50/OcuRush`. Each runs in the foreground with `timeout: 600000`, one test class or batch per call, and finishes in under 150 s. At most two `ocr-*` projects exist at once. State-changing work runs only on `ocr-2-6-*` stacks, never on the dev slot. If the harness moves an image build to the background, do not start a second build: wait for it in short foreground checks (for example `timeout 150 bash -c 'until docker image ls --format "{{.Repository}}" | grep -qx ocr-2-6-<purpose>-iris; do sleep 5; done'`), never with `Monitor`.

**Commands:**
- (once per source change, before `up`) `OCURUSH_WEB_PORT= OCURUSH_PROFILE=test docker compose -f docker-compose.yml -p ocr-2-6-<purpose> build`, in a call of its own. Then (loop) `bash ci/stack.sh up 2-6 <purpose>`. Expected: `project=ocr-2-6-<purpose>`.
- (loop) On `ocr-2-6-dev`, after a class change: `docker compose -f docker-compose.yml -p ocr-2-6-dev cp <file> iris:/opt/ocurush/<same path>` and `$SYSTEM.OBJ.Load(<path>,"ck")`; after a shape-file change, the same `cp` into `/opt/ocurush/tests/contract/`. After a change to `ProductionItems`, run `Do ##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), .c)` once. After a change to `DecisionAdapter` or `EntryService`, run `Do ##class(OcuRush.Product.Production).RestartProduction()` once, since a running job keeps the old code.
- (loop) One class per call: `ChoiceRule`, `Choice`, `State`, `StateRule`, `Routes`, `Gateway`, `ProductMemberMap`, `Clock`, `Boundary`, `Reset`, `Production`, `Scene` and `WebApps`, each under `OcuRush.Test.`: `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:OcuRush.Test.<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-2-6-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'`. Expected: each method `passed`. `Test.Choice` takes about 90 s (inference: nine tests, most with a new game and an advance, plus 15 s, 7 s and 6 s waits); if it passes 150 s, split it into two batches with a scratch copy that keeps half the methods.
- (once) `bash ci/stack.sh down ocr-2-6-dev`. Then run the shell suite one file per call, `bash tests/ci/<name>.test.sh` for each of `build`, `gate`, `repo`, `stack`, `unit-test` and `workflow`. Then run `OCR_STORY_KEY=2-6 bash ci/install-test.sh` in its own call (it checks the new `Production:` line). Expected: no `FAIL` line, and every script exits 0.
- (once) The unit gate on a fresh stack `ocr-2-6-f1`, built and started as above, one call per batch: `OCR_UNIT_STACK=ocr-2-6-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh`. The batches:
  - B1 `Advance AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild`;
  - B2 `CustomCubes CustomObjects Gateway`;
  - B3a `Generator Installer Issues Kit ProductMemberMap Production Reset ResetRegistry SeasonActivation ServiceUser`;
  - B3b `Routes`;
  - B4 `Scene WebApps World WorldLock WorldPlan WorldRule`;
  - B5 `ChoiceRule KpiRead State StateRule`;
  - B6 `Choice`.

  Then `bash ci/stack.sh down ocr-2-6-f1`. Expected: every batch passes, and the declared counts sum to 300 plus the new `Test*` methods (15).
- (once) Hermeticity, on a second fresh stack `ocr-2-6-f2`. Run `Test.Choice`, `Test.State` and `Test.Routes` in reverse method order: load a scratch copy with the methods renamed from the scratchpad, then load the repo file again. Expected: all pass, and `SELECT COUNT(*) FROM OcuRush_Store.Decision` is 0 after each class.
- (once) Mutations (Rule 19), each loaded from a scratchpad copy on `ocr-2-6-dev` (production restarted after a host change), observed red, then the repo file loaded again; `git status --short`, `git diff --stat` and the md5 of every changed and new file were the same afterwards. Recorded (2026-12-04):
  - mutation: AC 1, `Engine.Choice.Record` inserts the decision with `Sent` 1 → `Test.Choice:TestAChoiceIsAcceptedAtOnceAndTheProductCompletesTheWorkflow` red (no request, task still `Unassigned`, no completion in the calls).
  - mutation: AC 1, the decision is written with `productStatus` `""` → the same test red (stored status and the shape fault `'' is not one of awaiting, ...`).
  - mutation: AC 2, `ChoiceOperation.Complete` sends the option id instead of the letter → the same test red (task not `Completed/A`, no `200` completion in the scene's calls).
  - mutation: AC 3, `Verdict` answers `""` for another option → `Test.ChoiceRule:TestTheVerdictOfEachSceneDecisionAndOption` and `Test.Choice:TestTheSameOptionAgainIsAcceptedAndAnotherIsRefused` red.
  - mutation: AC 3, `Claim` drops `AND Sent = 0` and `Unsent` lists every row, so the adapter claims every row each poll → `Test.Choice:TestTheSameOptionAgainIsAcceptedAndAnotherIsRefused` red ("no second request was sent").
  - mutation: AC 4, `Engine.State.Scene` ignores the cache (always reads the issue) → `Test.Choice:TestTheStateShowsThePendingDecisionAndTheCachedIssueWithoutWaiting` red (the cached copy and the live read in the call log).
  - mutation: AC 5, `Verdict` skips the scene's `ready` check → `Test.Choice:TestAChoiceThatCannotBeTakenWritesAndSendsNothing` red (`not-ready` answered 202 and written).
  - mutation: AC 5, `Api.Game.Choose` sends a body without `option` to the engine → the same test red (the `bad-request` words).
  - mutation: AC 6, the `choose` action skips `TurnLock.Take` → `Test.Choice:TestAChoiceWaitsItsTurnAndHoldsTheEngineRoleForThatCallOnly` red (202 in 8 ms, a decision written).
  - mutation: AC 7, the adapter keeps the default wait (no `Hang`, `%WaitForNextCallInterval` 1) → `Test.Choice:TestEachDecisionIsSentWithinHalfASecond` red (decisions 1 to 7 slow).
  - mutation: AC 7, `ChoiceOperation.Complete` drops the run check → `Test.Choice:TestARequestOfAnEarlierRunSendsNothing` red (the task completes, the process ends).
  - mutation: AC 7, the adapter drops its `Reset.InProgress()` check → `Test.Choice:TestAResetClearsADecisionNotYetSent` red (the decision is sent while `resetting`).
  - mutation: AC 7, `Reset.ClearStore` skips `OcuRush.Store.Decision` → `Test.Choice:TestAResetClearsADecisionNotYetSent` red (a row is left) and, from a clean start, `Test.Choice:TestAResetAHundredMillisecondsAfterAChoiceLeavesTheStartingFingerprint` red (the start is not clean).
  - mutation: AC 8, `DecisionAdapter.OnTask` opens a transaction (`TStart`) → `Test.Boundary:TestTheProductionHostsOpenNoTransaction` red.
  - mutation: AC 8, `EntryService.OnProcessInput` calls `Ens.Director` → `Test.Boundary:TestRealTreeHasNoFindings` red (`reaches into the product outside OcuRush.Product.`).
  - mutation: AC 8, `decision.option` taken out of `required` in the shape file → `Test.StateRule:TestEveryKeyOfAFullStateIsRequired` and `TestTheShapeFileUsesOnlyCheckedKeywordsAndTheArchitecturesEnums` red.
  - mutation: AC 1, `Engine.Choice.Accept` without its `Raise` and `Settle` calls → `Test.Choice:TestAChoiceRightAfterTheAdvanceFinishesTheDayItself` red (a choice with no state read stays `not-ready`).
  - mutation: AC 5, the `Accept` issue-gone branch never taken (`tFound.%Size() = -1`) → `Test.Choice:TestAChoiceForAnIssueTheProductNoLongerHoldsWritesNothing` red.
  - mutation: AC 4, `Engine.State.Scene` reads the cache whatever the decision's `productStatus` → `Test.Choice:TestTheStateShowsThePendingDecisionAndTheCachedIssueWithoutWaiting` red (the `confirmed` read).
  - mutation: AC 5, `Api.Game` `UseSession` 1 → `Test.Choice:TestTheSameOptionAgainIsAcceptedAndAnotherIsRefused` red (the route sets no cookie).
  - mutation: AC 8, `Issues.CompleteWorkflow` with the empty-option check made `option = "x"` → `Test.Issues:TestCompleteWorkflowRefusesABadUidAndAnEmptyOption` red.

**QA stage (2026-12-04, `/bmad-qa-generate-e2e-tests`).** Throwaway stacks `ocr-2-6-qa1`, `ocr-2-6-qa2` and `ocr-2-6-qa3`, removed (at most two at once); the dev slot was not used. New file `src/OcuRush/Test/ChoiceHosts.cls` (QA, three tests, extends `Test.GameCase`); changed `src/OcuRush/Test/Choice.cls` (DW-83: `TestAResetAHundredMillisecondsAfterAChoiceLeavesTheStartingFingerprint`).
- (QA) DW-83: the test now waits for the claim (`Sent` 1 and the `ChoiceRequest` row), waits 100 ms, asserts the product's completion is not yet in the call log, asserts the new game took at least 3000 ms (the `docs/api.md` sentence on `POST /game`), then waits 15 s for `Unclean()`. First run on three fresh stacks: `ocr-2-6-qa1` passed (new game 4925 ms), `ocr-2-6-qa2` passed (4919 ms), `ocr-2-6-qa3` passed (4928 ms); three more runs on `ocr-2-6-qa2` passed (4908, 4917, 4907 ms); the full `Test.Choice` (11 methods, 72 s) passed on `ocr-2-6-qa3`. No failure occurred.
- (QA) mutation: AC 7 (DW-83 overlap), `ChoiceOperation.Complete` returns before the completion call → `Test.Choice:TestAResetAHundredMillisecondsAfterAChoiceLeavesTheStartingFingerprint` red (the new game took 291 ms, not at least 3000: without a completion in flight the reset would not overlap one).
- (QA) mutation: AC 7, `Decision.Unsent` returns "" (the poll never claims) → the same test red (the poll claimed, the request reached `OcuRush Choice`, and the new game waited).
- (QA) mutation: AC 7, `Reset.ClearStore` skips `OcuRush.Store.Decision` → the same test red (`the store holds 1 decision row(s)`).
- (QA) mutation: AC 3 and AC 7, `Decision.Claim` drops `AND Sent = 0` → `Test.ChoiceHosts:TestTheUnsentDecisionsAreListedInOrderAndEachIsClaimedOnce` red (a second claim of the same row takes it).
- (QA) mutation: AC 7, `Decision.Unsent` lists every row, newest first → the same test red (order, and the claimed row still listed).
- (CR) mutation: AC 7 (AD-5), `ChoiceOperation.Refuses` drops its `Reset.InProgress()` check → `Test.ChoiceHosts:TestAChoiceRequestIsRefusedDuringAResetAndForAnotherRun` red (a request of the current run is not refused while the game is `resetting`). (Replaces QA's line on `Complete`: the test now calls `Refuses` and makes no host object.)
- (CR) mutation: AC 8 (AD-3), `EntryService.Takes` answers 1 → `Test.ChoiceHosts:TestTheEntryServiceTakesOnlyAChoiceRequest` red (a text and a `Store.Decision` are taken). (Replaces QA's line on `OnProcessInput`, for the same reason.)
- (QA) `Test.ChoiceHosts`, `Test.Boundary` and `Test.ChoiceRule` passed together through `OCR_UNIT_STACK=ocr-2-6-qa3 OCR_UNIT_CLASSES='ChoiceHosts Boundary ChoiceRule' bash ci/unit-test.sh` (19 of 19). After each mutation the repo file was loaded again and its md5 equalled the file in the container; `git status` shows only `Test/Choice.cls` changed and `Test/ChoiceHosts.cls` new.

**Code review stage (2026-12-04, `/bmad-code-review`).** Throwaway stack `ocr-2-6-cr`, built from the tree, started and removed by this stage; the dev slot was not used. The patches of `### Review Findings` were loaded (with `GameCase`'s subclasses compiled, then the whole `OcuRush.Test` package compiled with no error) and the production restarted. Passed after the patches: `Test.Choice` 11 of 11 (74 s; twice, the second after every mutation was reverted), `Test.ChoiceHosts` 3 of 3 (twice), `Test.Boundary`, `Test.Production` 10 of 10 and `Test.Clock`. Each mutation below was loaded from a scratchpad copy into the container only (production restarted after a host change), observed red, then the repo file loaded again; afterwards the md5 of every touched class in the container equalled the repo's, and `git status` showed only the review's own patches.
- (CR) mutation: AC 1 and AC 2 (the letter), `Engine.Choice.Look` takes the letter `A` for any option → `Test.Choice:TestAChoiceIsAcceptedAtOnceAndTheProductCompletesTheWorkflow` red (the 202 and the stored row say `A` for the second option, and the product's task is `Completed/A`).
- (CR) mutation: AC 4, `Engine.State.Scene` shows the cache for a `repaired` decision → `Test.Choice:TestTheStateShowsThePendingDecisionAndTheCachedIssueWithoutWaiting` red (the `repaired` read).
- (CR) mutation: AC 7 (readiness), `ChoiceOperation.Complete` returns before the completion call → `Test.Choice:TestAResetAHundredMillisecondsAfterAChoiceLeavesTheStartingFingerprint` red ("the completion is under way": task `Unassigned`; the new game took 349 ms).
- (CR) mutation: AC 7, the adapter claims nothing (as if the polling job were down) → `Test.Choice:TestAResetClearsADecisionNotYetSent` red ("the poll is running"); before the review it stayed green. The adapter without its `Reset.InProgress()` check still turns it red ("still unsent a second later").
- (CR) mutation: AC 8 (the items, AD-15), `EntryService.OnInit` returns an error, so no polling job runs → `Test.Production:TestRestartKeepsConfig` red ("the entry item runs one job again").
- (CR) mutation: AC 8 (locks), `Store.Decision.Unsent` names `WorldLock` → `Test.Boundary:TestTheSceneProcessTakesNoLock` red.

**Shared surfaces:**
- `Api.Game`'s routes, the 404/405 lists and the "no body read" claim (`Test.Routes`, `ci/install-test.sh`, `docs/api.md`);
- `Turn`'s reply keys and actions (`Test.Routes`, `Test.PlayerProbe`, `Test.State`);
- the production item list, its order and pools (`Test.Production`, `ci/install-test.sh`'s `Production:` line, `Analysis.ClearSceneWork`);
- the gateway's `ROUTES` (`Test.Gateway`);
- the `ProductMemberMap` totals;
- `Test.Boundary`'s scans;
- the shape file's `decision` (`Test.StateRule`, `Test.State`, the docs example);
- `Test.GameCase.Unclean` (every `GameCase` test);
- the `OcuRush_Store.Decision` table, which the always-running poll reads (every test that inserts a row deletes it);
- `Test.ApiCase`'s helpers;
- the declared `Test*` count.

The implement stage searches `src/OcuRush/Test`, `ci/` and `tests/` for each and updates every assertion of the old shape. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- `docs/api.md`: every route that `Api.Game`'s `UrlMap` serves is listed, every error code the route can answer is in the table, and no sentence claims behavior the route lacks (no `applied`, outcome, confirmation, re-choice or seat).
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-6-*`.
- On a fresh stack, `Security.RoleResources("OcuRushPlayer")` = `%DB_SC:R`, and the engine role's privileges are the listed ones (`Test.WebApps` green).

## Auto Run Result

Status: done
Blocking condition: none

**Re-planned (stage: plan, halted after planning as directed)** against the lead's rulings of 2026-12-04. This spec is Story 2.6 only (`2-6-a-choice-is-accepted-at-once`).
- AD-1 is kept as written, with no letter (k) and no `Production.SendChoice`. `OcuRush Entry` gets a polling inbound adapter, `OcuRush.Production.DecisionAdapter`, which claims unsent `Decision` rows (`Sent` flag) and hands them to the service. The engine makes no `Ens*` call, and the `202` answers right after the decision commits.
- The poll interval is 0.1 s. `Ens.BusinessService` never waits less than 1 s, so the adapter waits on its own (measured).
- Measured on the throwaway `ocr-2-6-poll`, which this stage started and removed; the dev slot was not used:
  - commit to send at most 97 ms (mean 46 ms, 30 runs), far inside AD-3's 15 s window, and AD-17's 0.5 s click-to-outcome stays reachable for 2.6b;
  - the polling job costs about 3 ms of CPU a second;
  - the job holds no lock but the product's own per-job lock, and opens no transaction;
  - its claim waits for an uncommitted decision's commit and takes nothing after a rollback;
  - a reset 100 ms after a choice left the starting fingerprint (3 of 3), and a reset cleared an unsent decision with nothing sent.
- Three tests were added for the re-plan: poll latency, reset of an unsent decision, and a no-transaction scan.
- **For the lead's ruling (veto window):** one public wording change forced by the poll, in the routes-table sentence of `docs/api.md` (Design Notes). Everything else is as ruled under U-26. No new grant, role or resource.

**Implement and review pass (2026-12-04).**
- **Summary.** The choice route, `Turn.Choose`, `Engine.Choice`, `Store.Decision` (with `Sent`, `Unsent`, `Claim`) and `Store.IssueCache`, the polling `OcuRush Entry` (`DecisionAdapter`, `EntryService`), `OcuRush Choice` (`ChoiceOperation`, `ChoiceRequest`) calling `Issues.CompleteWorkflow`, the state's `decision` and cached issue, the shape file and `docs/api.md`, and the reset tests. Nothing of 2.6b or 2.6c was built; AD-1 keeps its letters.
- **Files.** 29 files besides this spec: 7 new source classes (`Engine/Choice`, `Store/Decision`, `Store/IssueCache`, four `Production/*`), changed `Api/Game`, `Engine/Turn`, `Engine/State`, `Product/Issues`, `Product/Gateway`, `Product/Analysis`, `Install/ProductionItems`, `ci/install-test.sh`, `docs/api.md`, `tests/contract/state-shape.json`, and the tests `Test/Choice`, `ChoiceRule` (new) and `ApiCase`, `Boundary`, `GameCase`, `Gateway`, `Issues`, `PlayerProbe`, `ProductMemberMap`, `Production`, `Routes`, `State`, `StateRule` (changed).
- **Deviation recorded.** `Choice.Record` reads the counter with `$ClassMethod(..#COUNTER, "Now")`, as `Advance.Tick` does, because `Test.Clock` flags a direct `Now(` call outside its allowed members.
- **Review.** 32 findings: 5 patched (4 added tests, one added assertion in each of two tests, with 5 mutation lines; 2 medium, 3 low by entry), 1 deferred (medium, unverified), 26 rejected with reasons in the triage log, 2 false.
- **Verification (lead).** Fresh stack `ocr-2-6-v1`: B1 77, B2 30, B3a 110, B3b 13, B4 50, B5 23, B6 9 passed (312 declared, 300 + 12), then `tests/ci/{build,gate,repo,stack,unit-test,workflow}.test.sh` and `OCR_STORY_KEY=2-6 bash ci/install-test.sh` exit 0. After the review patches, fresh stack `ocr-2-6-v2`: `Test.Choice` 11 of 11 and `Test.Issues` 8 of 8 passed (15 new methods in all); five mutations each observed red and the repo files loaded again, with `git status` and `git diff --stat` unchanged. The implement pass also recorded 15 mutations and the reverse-order hermeticity run. All `ocr-2-6-*` stacks are removed.
- **Follow-up review recommended: true.** Unverified risk: `TestAResetAHundredMillisecondsAfterAChoiceLeavesTheStartingFingerprint` failed once in the implement pass with no captured cause and may race the poll (deferred item).
- **Residual risks.** The slot `c50-rush-a` was used by the implement pass to compile the new classes and was left with HEAD versions of `Engine.State`, `Engine.Turn` and `Api.Game` (it deleted and reloaded them). A failed or refused completion leaves the decision `pending` until 2.6c.

