---
title: "Story 1.6: The game's custom objects and their cubes"
type: 'feature'
created: '2026-12-03'
status: 'done'
baseline_revision: '2e23650dd5ba9b660bf0e1c1acee4f58234757d1'
baseline_commit: '2e23650dd5ba9b660bf0e1c1acee4f58234757d1'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** Later stories write game events, ledger lines and humidity readings that the product's own KPIs must read, but the instance has no place for them. The three custom objects `RushEvent`, `RushLedger` and `HumidityReading` do not exist, and neither do the cubes over them. Custom objects can never be deleted and their attributes can never be changed, so their shapes must be right at the first install (DW-4, DW-5).

**Approach:** Keep one list of the three objects and their attributes, plus the three cubes over them. Add two installer steps after the kit load, at AD-15's position. The first creates each missing object through the documented data model API (`/api/SC/scmodel/v1`) via `Gateway.Rest` as `ocurushsvc`. The second loads and compiles the cube classes in `src/OcuRush/BI/Late/` and builds those cubes (AD-1 letter (d)). A second run finds every object as listed and sends no change. The record shapes are under Design Notes and are for the lead's ruling.

## Boundaries & Constraints

**Always:**
- Objects, attributes and cubes come from one list, `OcuRush.Install.CustomObjects` (an XData JSON block, as in `OcuRush.Install.ProductionItems`). The shapes are those under Design Notes "Record shapes", as the lead rules them. Every attribute names its `dataType`, `required` (0 or 1) and, for String, `maxLength`. The product refuses an attribute without `required`.
- Product calls for objects go only through `Gateway.Rest` (documented REST, signed in as `ocurushsvc`): `GET /api/SC/scmodel/v1/objects`, `GET .../objects/<Name>`, `POST .../objects` and `POST .../attributes/<Name>`. Nothing in-process creates or changes an object.
- Plan first, then write. The gateway reads every listed object and compares it with the list. If any object differs in a way it cannot fix, it stops before sending any POST. Cannot fix means: a listed attribute with another `dataType`, `maxLength` or `required`, or a custom attribute that the list does not have. It ignores the product's own attributes (`uid`, `recordCreatedTime`, `lastUpdatedTime`), descriptions and Numeric `scale`. It compares `required` (the reply gives true/false) and `maxLength` (the reply gives a number or a string) after normalizing them. An absent object is created. A listed attribute missing from an existing object is added (the documented call is additive only).
- Step order in `Installer.STEPS`: `...,StepLoadKit,StepCustomObjects,StepLateCubes,StepProduction,StepWebApps` (AD-15). The cube classes compile only in `StepLateCubes`, never in the package's normal compile, and only after `StepCustomObjects` has succeeded.
- `StepLateCubes` loads and compiles every class under `src/OcuRush/BI/Late/`. Then it builds each listed cube through a new lettered gateway method (AD-1 (d)), which retries a build that loses its lock (the product-defect convention). It checks each cube's latest build row through `Gateway.LatestCubeBuild`, so the install never prints success over an unbuilt cube.
- Cube names start `OcuRush`, are at most 32 characters (the product's KPI spec keeps 32), and each cube has a default listing `Records` with the field `uid`.
- Output lines: `Objects: created RushEvent, RushLedger, HumidityReading`. On a rerun, `Objects: unchanged (RushEvent, RushLedger, HumidityReading)`. When an attribute is added, `Objects: added <Object>.<attribute>[, ...]`. Every run prints `Cubes: compiled 3 classes; built OcuRushEventCube <n>, OcuRushLedgerCube <n>, OcuRushHumidityCube <n> facts`. Errors are plain words that name the step, the object and, where it applies, the attribute (`StepError`).
- Tests that write records use uids starting `OCRTEST-1-6-` (never `OCR-`). They delete them through the documented data API and rebuild the cubes after the test.

**Never:**
- Never create, or POST anything to `scmodel`, on the dev slot `ocurush-slot-a` or any instance other than a throwaway `ocr-1-6-*` stack. A custom object can never be removed again. On the slot, only reads and loads or compiles of classes that need no custom object are allowed.
- The installer never deletes a custom object or record, and never changes or removes an attribute. Its only change to an existing object is to add a listed attribute that is missing. No Boolean or DateTime attribute (tracker issue 10; DateTime refuses ISO 8601 with `Z`, measured). No index or validation rule (the API has none).
- No KPI definition, issue, production item, Store class or engine code in this story (Epics 2 and 3). No spine edit by the stage: the lead writes the ruled shapes (Rule 20). No change to the product's classes or to `irislib/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Fresh install | Fresh image build; no OcuRush object | The three objects are created via `POST /objects` as `ocurushsvc` (call log rows) with exactly the listed attributes. The three cube classes compile and each cube builds with 0 facts. The build log has the `Objects: created ...` and `Cubes: ...` lines; the install ends `Install: done` | none |
| Second run (create-only) | `Installer.Run` again on the same instance | `Objects: unchanged (...)`. Every call the objects step sends is a GET (call log). The cubes are rebuilt with unchanged fact counts | none |
| Listed attribute missing on the instance | An object exists without one listed attribute (test: a scratch object on the unit stack, see Tasks) | `POST /attributes/<Name>` adds it; `Objects: added <Object>.<attribute>`; the next run reports unchanged | none |
| Object differs from the list | An attribute has another dataType, maxLength or required, or there is an extra custom attribute | Nothing is POSTed; the install stops | `StepCustomObjects stopped on the custom object <Name>: attribute <a> is <actual> on the instance but <wanted> in the list; custom objects cannot be changed, so the install stops. Remove the instance and install again.` |
| Product does not answer | `Rest` fails (no answer, 401, 5xx) | The install stops before `StepLateCubes`; no cube class compiles | the gateway's message, once, inside `StepError` |
| Cube lock lost | Another process holds a cube's build lock | The build is retried (5 attempts, 2 s apart) and then succeeds | All attempts locked: `StepLateCubes stopped on the cube <Name>: The cube build ... was locked on all 5 attempts ...` |
| Record reaches its cube (Integration, DW-5) | The test writes one `OCRTEST-1-6-*` row to each object via `POST /api/SC/scdata/v1/<path>` (`rushevents`, `rushledgers`, `humidityreadings`) | After `BuildOwnCubes`, each cube's latest build size is its earlier size + 1. After `DELETE` and a rebuild, it is back | test fails naming the object |
| Humidity day record (DW-4) | The list's `HumidityReading` | One row per run and game day; its `uid` `OCR-<run>-D<day>-humidity-1` is the event uid, so it is the issue's record uid and the `sceneId` (AD-16); `TestListIsValid` pins the attributes | none |
| Invalid list | A name or type outside the product's rules, a String without maxLength, a duplicate or reserved attribute, a cube name over 32 characters | `TestListIsValid` red before anything reaches the create-only call | none |

</intent-contract>

## Code Map

- `src/OcuRush/Install/Installer.cls` -- `STEPS` (line 13): insert `StepCustomObjects,StepLateCubes` after `StepLoadKit`. `LATE` = "BI/Late". `ClassFiles`/`Walk` (lines 63-89) skip `LATE`. Extend them with a `late` flag (default 0): with 1, list only the files under `BI/Late/`, relative to `src/OcuRush/`. `LoadClasses(root)` (92-114) loads with `k-d` and compiles with `ck-d`. Give it the same `late` flag, which changes only its file list and its `Install:` line. `StepEnableBI`/`StepProduction` (136-157) show the step shape: one gateway call, one line, `StepError`.
- `src/OcuRush/Install/ProductionItems.cls` -- the list pattern: `List()` reads its XData `Items` as JSON.
- `src/OcuRush/Product/Gateway.cls` -- `Rest` (798) returns parsed JSON or an error status whose text holds `HTTP <n>` and the product's message once. `RetryOnLock(class, method, maxAttempts, pauseSeconds, .attempts)` (210) retries on error 20005; it takes no method arguments today. `RebuildAllCubes` (143) reads the build rows after a task. `LatestCubeBuild(cube)` (190) returns `{found,id,size,ok,codes,message}`. `CaptureStart`/`CaptureStop` (1118) discard device output. `EnsureProductionItems` (242) is the model for a plan-then-change method that returns plain `changes`.
- `src/OcuRush/Test/ScratchCase.cls` -- `MarkCallLog`, `CallLogRowsSince`, `CallText`, and cleanup in `OnAfterOneTest`.
- `src/OcuRush/Test/SynchDouble.cls` -- `Start(cube, releaseAfterOneFailure, seconds)` holds `^DeepSee.Build(<KEY>,"SYNC")` for any cube name; `Stop(cube)`. Reuse it for the lock test on an own cube.
- `src/OcuRush/Test/Production.cls` -- the shape of an installed-instance test: `OnBeforeAllTests` stops with a plain message when the install is missing; `TestStepReportsUnchanged` uses `CallText`.
- `src/OcuRush/Test/Installer.cls` -- `Touch` and the `ClassFiles` tests (`TestClassFilesLeavesOutLateAndInstaller`).
- `src/OcuRush/Test/Boundary.cls` -- the letter test scans every OcuRush class's methods. It flags `SC.*`/`Ens*`/`Security.*` calls and SQL on `SC_Data`. It does not flag `%DeepSee` or a cube's XData, but AD-1 still wants letter (d) on the cube-build methods. Tests must not run SQL on `SC_Data`: use REST or `LatestCubeBuild`.
- `ci/install-test.sh` -- build-log line checks at about 116-128. Second run at about 270-287: the regex `^(Kit|Install|Service user|BI|Production|Web):` and the `for step in BI Production Web` unchanged loop. The kit cube-built check is at about 175-191 (reads `%DeepSee_CubeManager.CubeEvent` through `session`).
- `ci/unit-test.sh` counts `^Method Test` lines, so new test classes need no change there. `tests/ci/repo.test.sh` `SEED_DIRS` (line 158) has `src/OcuRush/BI/Late`, which must hold a tracked file.
- `docs/handoff/platform-facts.md` -- the measured-facts record (1.3 added its measurements there).
- Reference, read only and cited by name: `irislib/scmodelAPI/spec.cls` (stub) defines `CreateCustomObject` (POST `/objects`, body `ObjectDefinition`: `objectName`, `description`, `attributes`), `AddAttribute` (POST `/attributes/{objectName}`) and `PropertyDefinition` (`name`, `dataType` one of String, Integer, Boolean, Numeric, DateTime, Date; `maxLength`; `required`; `description`). `SC.Core.API.Data.CustomObjectApiImpl` (stub): parameters OBJECTREGEX and PROPERTYREGEX (object names: an upper-case letter then letters and digits; attribute names: a lower-case letter then letters and digits; 2 to 32 characters). `SC.Core.Data.CustomObjectBase`: `uid` with a unique index. `SC.Core.Analytics.KPI.DeepseeKpiSpec`: `cube` keeps 32 characters; `valueType` is `raw` or `percentage`, required. `SC.Core.Util.KpiIssueUtil.updateIssuesForKpi` raises one issue per uid in the KPI listing and closes issues whose uid drops out.
- Measured while planning (2026-12-03). An image build on the pinned base (`ocr-1-6-buildprobe`, removed) ran `iris start` in a `RUN` step, and the web server answered `/api/SC/scmodel/v1/objects` with 401 in 7-17 ms, so `Rest` is reachable during `docker build` (1.3 left this unmeasured). The throwaway stack `ocr-1-6-probe` (built from this tree, then removed) gave the rest of the record. A create as `ocurushsvc` took 1.27 s and answered `{"status":"Success",...,"Custom Objects:":[{"className":"SC.Data.<Name>","objName":"<Name>","APIPath":"<name lower-case>s"}]}`. A second create answered 400 "Failed to create object <Name> as the object already exists". `GET /objects/<Name>` returns `attributes` sorted by name with `required` true/false and the product's own `uid` (maxLength "50"), `recordCreatedTime` and `lastUpdatedTime`; an absent object gives 404 "Object [<Name>] not found." The class is `SC.Data.<Name>` (superclass `SC.Core.Data.CustomObjectBase`, table `SC_Data.<Name>`, `DSTIME` empty). String `maxLength` 32000 held a 29,008-character JSON value, and maxLength 3641144 was accepted. Numeric has scale 2 (1.234 became 1.23). Date takes `YYYY-MM-DD` over the data API, and in SQL in ODBC mode. DateTime refused `2026-12-15T09:00:00Z`. The uid is unique (a duplicate gave SQLCODE -119) and limited to 50 characters. Every planned attribute name was accepted, and an object name with `_` was refused. `POST /attributes/<Name>` added an attribute in 0.12 s with the rows kept; a second identical add gave 400 "already exists". Data API `POST`, `GET` and `DELETE /api/SC/scdata/v1/<path>[/<uid>]` worked, and the reply has the record with ISO times. A cube class over the object compiled once the object existed, `%DeepSee.Utils.%BuildCube` built it in 0.03-0.12 s and wrote a `build` event row with its size, and `%SynchronizeCube` was refused ("does not support %SynchronizeCube"). An issue-raising KPI whose condition picked one day raised 3 issues for that day's 3 rows, with `impactedObjectId` equal to each row's uid.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Install/ListData.cls` -- new, abstract: `ClassMethod List() As %DynamicAbstractObject` reads the XData `Items` of the class it is called on (`$CLASSNAME()`), with the existing error when it is missing. `ProductionItems` extends it and drops its own `List` body. -- extend, don't copy (Rule 2).
- `src/OcuRush/Install/CustomObjects.cls` -- new, extends `ListData`. Its XData `Items` is `{"objects":[...],"cubes":["OcuRushEventCube","OcuRushLedgerCube","OcuRushHumidityCube"]}` with the three shapes from Design Notes, each attribute with `name`, `dataType`, `required`, `description` and, for String, `maxLength`. The class doc says the list is append-only: an attribute is never removed or changed, only added.
- `src/OcuRush/Product/Gateway.cls` -- add the following.
  - `CustomObjectPlan(wanted As %DynamicObject, actual) As %DynamicObject`: makes no product call. `actual` is the `GET /objects/<Name>` reply, or "" when absent. Returns `{"action":"create"|"add"|"unchanged"|"mismatch","add":[attribute objects],"problems":[plain words]}` under the comparison rules in Always.
  - `EnsureCustomObjects(objects As %DynamicArray, Output changes As %DynamicArray) As %Status`: documented REST only, so no letter. It plans every object first, then returns one error naming every mismatch and sends no POST, or creates and adds. `changes` holds `created <Name>` and `added <Name>.<attr>`, empty when nothing changed. After each POST it re-reads the object and fails if the object still differs from the list.
  - `BuildOwnCubes(cubes As %DynamicArray, maxAttempts=5, pauseSeconds=2, Output attempts, Output facts) As %Status`, letter (d): builds each cube through `RetryOnLock`; `facts(cube)` is its latest build's size.
  - Instance `BuildOwnCube(cube As %String) As %Status`, letter (d): `%DeepSee.Utils.%BuildCube(cube,0,0)` with output captured, then that cube's latest build row: a lock failure comes back as its 20005 status, and a missing or not-OK row is an error.
  - `RetryOnLock` gains a trailing `args...` passed to `$Method(tObj, method, args...)`, so existing calls are unchanged.
- `src/OcuRush/Install/Installer.cls` -- `STEPS` as in Always. `StepCustomObjects` calls `EnsureCustomObjects(CustomObjects.List().objects)` and prints the `Objects:` line. `StepLateCubes` calls `LoadClasses(root, 1)` and then `BuildOwnCubes(CustomObjects.List().cubes)`, and prints the `Cubes:` line. `ClassFiles`, `Walk` and `LoadClasses` get the `late` flag; with 0 the behavior is unchanged. Doc comments state the order (AD-15).
- `src/OcuRush/BI/Late/EventCube.cls`, `LedgerCube.cls`, `HumidityCube.cls` -- new `%DeepSee.CubeDefinition` classes `OcuRush.BI.Late.<X>Cube` with `DependsOn = SC.Data.<Object>` and the cubes in Design Notes "Cubes". `git rm src/OcuRush/BI/Late/.gitkeep`.
- `src/OcuRush/Test/CustomObjects.cls` -- new, extends `ScratchCase`. `OnBeforeAllTests` stops with a plain message when an object is missing. Tests:
  - `TestListIsValid` (pure): the product's name rules, the dataType set without Boolean/DateTime, maxLength on every String, required 0/1, unique names, no product-owned names, cube names starting `OcuRush` and at most 32 characters.
  - `TestPlanCases` (pure): absent→create; equal→unchanged; with true/false and "50"/50 normalized; a missing attribute→add; another type, maxLength or required→mismatch naming the attribute; an extra custom attribute→mismatch; the product attributes ignored.
  - `TestObjectsMatchList`: GET each object; `CustomObjectPlan` says unchanged.
  - `TestSecondRunChangesNothing`: `MarkCallLog`, then `EnsureCustomObjects`. Changes are empty, and every new call log row is a GET.
  - `TestStepReportsUnchanged`: `CallText` of `StepCustomObjects` gives `Objects: unchanged (RushEvent, RushLedger, HumidityReading)`.
  - `TestRecordReachesCube`: the integration row of the matrix, for all three objects; `OnAfterOneTest` deletes the `OCRTEST-1-6-` records (a 404 is fine) and rebuilds.
  - `TestLockedOwnCubeIsBuiltOnRetry`: `SynchDouble.Start("OcuRushLedgerCube",1,60)`, then `BuildOwnCubes` gives attempts ≥ 2 and an OK latest build; the double is stopped after the test.
  - `TestAttributeIsAdded`: creates a scratch object `OcrTestAdd<n>` on the unit stack, with `n` = `$Increment(^OcuRush.Test.ScratchObject)`. That stack is throwaway, which allows a permanent object there. It calls `EnsureCustomObjects` with a list that has one more attribute, then checks the `added` change and a rerun reporting unchanged. The class doc says these objects stay on that stack.
- `src/OcuRush/Test/Installer.cls` -- `TestLateClassFilesListsOnlyLate` (`ClassFiles(root,.list,1)` gives only `BI/Late/*`); `TestStepOrder` (`StepCustomObjects` then `StepLateCubes`, after `StepLoadKit` and before `StepProduction`).
- `ci/install-test.sh` -- build-log lines: `Objects: created RushEvent, RushLedger, HumidityReading`, and a `Cubes: compiled 3 classes; built OcuRushEventCube 0, OcuRushLedgerCube 0, OcuRushHumidityCube 0 facts` line. An own-cube check: each latest build row of the three cubes exists with size 0. Second run: add `Objects|Cubes` to the printed regex and `Objects` to the unchanged loop. Update the header comment.
- `docs/handoff/platform-facts.md` -- add a "Custom objects (measured, Story 1.6)" section that restates the planning measurements in plain words, and the `kpiissues` 500 note as unresolved, citing classes by name only.

**Acceptance Criteria:**
- Given a fresh throwaway stack built from the README command, when the install runs, then `RushEvent`, `RushLedger` and `HumidityReading` exist with exactly the listed attributes. They were created through `POST /api/SC/scmodel/v1/objects` by `Gateway.Rest` as `ocurushsvc` (call log rows with status 200). After that, the cube classes in `src/OcuRush/BI/Late/` were loaded, compiled and built (0 facts each), in AD-15's order.
- Given an installed instance, when `Installer.Run` runs again, then it reports `Objects: unchanged (...)`, sends only GETs to `scmodel`, and the objects and kit counts are unchanged (create-only).
- Given an object on the instance that differs from the list, when the objects step runs, then it stops with the plain message naming the object and attribute, and sends no POST.
- Given a record written to each object through the documented data API, when `BuildOwnCubes` runs, then the object's cube counts it. This is the integration AC: the consumer, the cube classes, reads the custom object's rows, which is what 2.4, 2.6, 3.3 and 3.4 rely on.
- Given the list, when `TestListIsValid` runs, then every name, type, length, required flag and cube name passes the product's measured rules, and the shapes match the lead-ruled record shapes (DW-4, DW-5).

### Review Findings

Code review 2026-12-03 (first review; full mode; layers blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor, plus the reviewer's own Rule 2 and Rule 6 checks). Fields: severity | fix-risk | footprint | spec-status.

- [x] [Review][Patch] HIGH: the letter test's `ClassNames` leaves out every generated class, so code in a BPL's `<code>` or `<assign>` escapes AD-1's letter test [src/OcuRush/Test/Boundary.cls:316] — high | fix-risk low (test class only; measured on a throwaway stack) | in-story | clear. `GeneratedBy IS NULL OR GeneratedBy = ''` drops the context and thread classes the BPL compiler generates (`GeneratedBy = Ens.BPL.Compiler.CLS`), which hold the process's own code, and any class whose source names a generator. Measured on `ocr-1-6-cr`: a probe BPL in `OcuRush.Production` whose `<code>` calls `SC.Data.Carrier` in-process compiled into `ProbeBpl.Thread1:S1`, and `TreeFindings` returned `[]`. Rule 6: a hole in the letter test is HIGH. Fix: leave out only a cube's generated classes (generator is a compiled OcuRush `%DeepSee.CubeDefinition` subclass, name under it) and the stubs (Deployed 2, no code, do not open); add `TestOnlyACubesGeneratedClassesAreLeftOut` and `TestEverySourceClassIsScanned`. (acceptance-auditor + edge-case-hunter + blind-hunter + reviewer)
- [x] [Review][Patch] MED: `CustomCubes` copies `CustomObjects`' data-API delete helper and path with no stated reason (Rule 2) [src/OcuRush/Test/CustomCubes.cls:12,64; src/OcuRush/Test/CustomObjects.cls:14,93] — med | fix-risk low | in-story | clear. `DeleteRows` repeats `DeleteRecords` line for line and both declare `DATAPATH`; one helper in the shared base `ScratchCase` (the spec's Code Map) serves both. (reviewer)
- [x] [Review][Patch] LOW: the new test classes leave call log rows behind, against `ScratchCase`'s contract, and `CustomCubes` claims it leaves nothing behind [src/OcuRush/Test/CustomObjects.cls, src/OcuRush/Test/CustomCubes.cls:7] — low | fix-risk low | in-story | clear. Neither class marks the call log before its REST calls, so `RemoveCallLogRows` removes nothing. Fix: `OnBeforeOneTest` marks it, as `Test.Gateway` does. (edge-case-hunter + verification-gap + blind-hunter)
- [x] [Review][Patch] LOW: `TestCubesReadTheirRows` compares member labels and listing uids in an order no level `sort` or listing `orderBy` fixes [src/OcuRush/Test/CustomCubes.cls:95,130] — low | fix-risk low | in-story | clear. A leftover row of another run can reorder them; compare them sorted. (edge-case-hunter + verification-gap)
- [x] [Review][Patch] LOW: `TestUnreachableProductIsAnError` asserts `changes` is empty, which no code path can make false [src/OcuRush/Test/CustomObjects.cls:1474 of the diff] — low | fix-risk low | in-story | clear. `EnsureCustomObjects` sets `changes = []` and returns on the first GET; remove the assertion. (verification-gap)
- [x] [Review][Patch] LOW: AC 2's `Objects: unchanged (...)` line has no `mutation:` line (Rule 19) [src/OcuRush/Install/Installer.cls ObjectsLine] — low | fix-risk low | in-story | clear. Apply, observe red, revert, record. (verification-gap)
- [x] [Review][Patch] LOW: the error after a change that did not take names the object but not the attributes [src/OcuRush/Product/Gateway.cls EnsureCustomObjects] — low | fix-risk low | in-story | clear. Always: errors name the attribute where it applies; `tAfter` already holds the words. (blind-hunter)
- [x] [Review][Patch] LOW: the `CustomObjects` class doc gives AD-5's event and reading uid format for every uid [src/OcuRush/Install/CustomObjects.cls:13] — low | fix-risk low | in-story | clear. AD-5 gives `OCR-<run>-D<day>-<kind>-<seq>` for events and readings only; every other row starts `OCR-<run>-`. (blind-hunter)
- [x] [Review][Patch] LOW: dead variable `tBase` in `CustomObjects.Records` [src/OcuRush/Test/CustomObjects.cls Records] — low | fix-risk low | in-story | clear. (blind-hunter)
- [x] [Review][Patch] LOW: what the product's per-minute cube task does with the three cubes is not recorded [docs/handoff/platform-facts.md] — low | fix-risk low | in-story | clear. Measured on `ocr-1-6-cr`: in 11 rounds it wrote `synch` rows for the six product cubes and nothing for the `OCURUSH*` cubes, with no error in the interoperability log; record it for 2.4. (blind-hunter; feared outcome measured false)
- [x] [Review][Defer] MED (unverified): `BuildOwnCube` does not read `%BuildCube`'s build statistics, so rows that fail to load into the fact table would leave an OK build row [src/OcuRush/Product/Gateway.cls BuildOwnCube] — deferred: DW-42 `wontfix-theoretical`; the 1.6 cubes read only typed source properties the product validates, so no failing row was shown reachable; real once a level or measure gets a source expression or an untyped source. (edge-case-hunter)

**Applied (all ten patches, reviewer, 2026-12-03):** `Test/Boundary.cls` (`ClassNames` with `CubeGenerated` and the stub rule; two new tests), `Test/ScratchCase.cls` (`DATAPATH`, `DeleteRows`), `Test/CustomObjects.cls` (inherits the helper; `OnBeforeOneTest` marks the call log; dead `tBase` and the assertion that cannot fail removed), `Test/CustomCubes.cls` (inherits the helper; marks the call log; labels and uids compared sorted through `Joined`), `Product/Gateway.cls` (the after-change error names each attribute), `Install/CustomObjects.cls` (uid doc), `docs/handoff/platform-facts.md` (the per-minute task fact). Mutations are under Verification. `OCR_STORY_KEY=1-6 bash ci/unit-test.sh` on a fresh `ocr-1-6-unit` stack: exit 0, 106 passed, 0 failed, 106 declared. What remains of the call log leak: `CustomObjects.OnBeforeAllTests` (one GET a run) and the setup of `TestDifferingObjectStopsBeforeAnyPost`, which marks the call log again on purpose, still leave rows (4 a run, measured); no test reads them.

**Rejected:**
- AA2 + VG8 + BH4 (low): the Auto Run Result's residual risk and file list predate QA's `CustomCubes.cls`, and the file is untracked: the fix edits the spec's implement record; the lead commits QA's file with this review.
- AA3 (false): `ProductAttribute` also skips attributes the product marks `isCustom` false; those are the product's own attributes, which Always says to ignore, and a listed one reported as not custom fails its POST loudly.
- AA4 (low): the scratch-object tests carry no throwaway check: spec-bound (Tasks: the objects stay on that stack; Rule 21: tests run only on `ocr-*` stacks), adjudicated as BH2 at implement.
- AA5 + VG6 (false): MDX and DRILLTHROUGH on our own cubes in `CustomCubes` are not an AD-1 call: AD-1 names `SC.*`, `Ens*`, `Security.*` and the listed product operations, and the letter test leaves `%DeepSee` out by design (Code Map); the test writes no SQL on `SC_Data`.
- AA6 (false): the call log has no user column, but `Rest` has no identity other than the service user (1.3's tests pin the sign-in).
- AA7 (low): return type `%DynamicObject`, a reworded missing-XData message, added outputs, and a 120 s lock double: no caller or behavior affected.
- EC2 (low): a build row with an empty status after a synchronous build needs `%BuildCube` to fail mid-build; the install still stops; the fix adds a guard.
- EC3 (low): a listed object named like a product object would have attributes added to it; the spine's Custom objects row fixes the three names, so a fourth object is a spine change; the fix adds a branch.
- EC4 (false): an attribute add on the second run answering 201 would escape the POST count, but the second run's `Objects: unchanged (...)` grep fails first.
- EC7 (false): an empty name makes `ListProblems` error instead of report; the test still goes red.
- EC8 (false): a failed build in `TestRecordReachesCube` is reported by its `AssertStatusOK` before the `<UNDEFINED>`; the test is red either way.
- VG1 (low): `TestObjectsMatchList`'s cube half cannot pin the install's build in a full run; the recorded AC 1 mutation already names `ci/install-test.sh` as the pin, and the fix is to the spec's planned-mutation text.
- VG3 (low): no test runs a step on a failing path, so the step's `$Select` that passes `stoppedOn` or `failed` to `StepError` is unpinned; the gateway outputs are pinned (IA2, BH6 at implement), and a step-level test needs a seam.
- BH5 (low): the slot check's `SC.Data.Rush` prefix misses `HumidityReading` and the scratch objects; the reviewer ran the wider query on `ocurush-slot-a` (SC): 0 `SC.Data.Rush*`, `SC.Data.Humidity*`, `SC.Data.Ocr*` and `OcuRush.BI.Late*` classes. The fix is a spec edit.
- BH9 (low): `Run`, `Day` and `PeakHumidity` levels have no numeric sort; no query in this story uses a member range, and the cubes are open to 3.3 and 7.1, which own their queries.

## Spec Change Log

## Review Triage Log

### 2026-12-03 — Review pass
- verdicts: 37 findings — high 0, medium 0, low 37, false 0, maybe-false 0 (11 patched, 26 rejected as theoretical, duplicate or spec-bound)
- findings (BH = blind hunter, EC = edge case hunter, VG = verification gap, IA = intent alignment):
  - BH1 `[low]` `[patch]` class doc of `CustomObjects` says only run/day/gameDate are required, but `RushEvent.kind` is required (ruled shape) — doc corrected.
  - EC1 `[low]` `[patch]` same defect as BH1 (grouped) — the same doc fix.
  - BH2 `[low]` `[reject]` scratch-object tests create permanent objects on whichever instance runs them — spec-bound (Tasks: "the class doc says these objects stay on that stack"); tests never run on a slot (Rule 21).
  - BH3 `[low]` `[patch]` mutation lines missing for the no-POST, step-order and install POST-count pins, and the Boundary line described a failure not a mutation — five mutations applied and recorded, Boundary line restated (see Verification).
  - BH4 `[low]` `[reject]` no test reads the cubes' measures, levels or `Records` listing — no AC pins them; the first KPI stories (2.4, 3.3, 3.4) query them; fix is an MDX/listing test beyond a direct correction.
  - BH5 `[low]` `[patch]` `TestStepReportsUnchanged` calls `MarkCallLog` and never reads it — call removed (the GET-only claim is `TestSecondRunChangesNothing`).
  - BH6 `[low]` `[reject]` `RetryOnLock`'s locked message does not name the cube — the spec's error is `StepError` naming the cube, which `failed` carries and the test pins; title wording only.
  - BH7 `[low]` `[reject]` `KitManifest` keeps its own XData lookup — it reads a different block (`Manifest`), not a copy of `List`; the changed message text is plain wording.
  - BH8 `[low]` `[reject]` nothing ties the list's cube names to the late classes — a missing class fails the build with a message, and an unlisted class is not a spec case; theoretical.
  - BH9 `[low]` `[patch]` platform-facts sentence about 3641144 lacked its subject, and 32000 was not labelled as the project's cap — reworded.
  - BH10 `[low]` `[reject]` `Walk` states the late folder rule twice — works, two lines, no named drift risk.
  - EC2 `[low]` `[reject]` GET of an existing listed object answering 200 with an empty body plans a create — theoretical (the product answers JSON).
  - EC3 `[low]` `[reject]` an object answer without an `attributes` array raises — theoretical for the documented reply.
  - EC4 `[low]` `[reject]` an entry without `objectName`, or a paged object list — the API stub documents no paging or missing names; 2 runs on the real product list found all three objects.
  - EC5 `[low]` `[reject]` duplicate object name in the list — `TestListIsValid` rejects it before the list can ship (now pinned by a needle).
  - EC6 `[low]` `[reject]` objects created before a later POST fails are not reported — a rerun reports and continues the rest; the failing call's own message is printed once.
  - EC7 `[low]` `[reject]` another process's build row could be read as this build's — theoretical at install and in the tests.
  - EC8 `[low]` `[reject]` `late` other than 0 or 1 — internal flag, callers pass 0 or 1.
  - EC9 `[low]` `[patch]` `TestGeneratedClassesAreNotScanned` fails when the late classes are not compiled (an instance without the objects) — now skips with `$$$AssertSkipped` in that case.
  - EC10 `[low]` `[reject]` scratch name counter lost while objects stay — theoretical.
  - EC11 `[low]` `[reject]` install check of a size-0 build row with an error status or a CR — `BuildOwnCube` returns only OK rows; the check ran green on a real stack.
  - EC12 `[low]` `[reject]` zero late class files — the three classes are in the repository; `repo.test.sh` seed check holds the folder.
  - VG1 `[low]` `[reject]` same claim as BH4.
  - VG2 `[low]` `[patch]` `TestGeneratedClassesAreNotScanned` negative assertion could pass vacuously — positive control that the Fact class exists added; mutation recorded naming this test.
  - VG3 `[low]` `[patch]` AC pinning tests without a `mutation:` line (Rule 19, closed in-pass) — recorded for `TestDifferingObjectStopsBeforeAnyPost`, `TestStepOrder` and the install POST count; tests that pin no AC (`TestRetryOnLockPassesArguments`, `TestUnreachableProductIsAnError`, `TestStepReportsUnchanged`, `TestLateStepReportsCubes`) carry none.
  - VG4 `[low]` `[patch]` `TestListIsValid` did not exercise four validator branches — empty description, `maxLength` over 32000, duplicate object and duplicate cube added to the bad list with needles.
  - VG5 `[low]` `[reject]` scratch name counter state — same claim as EC10.
  - VG6 `[low]` `[reject]` `TestObjectsMatchList` needs good cube builds from the install or the earlier tests' rebuild — the install builds them and `OnAfterOneTest` rebuilds; no order in which they are missing.
  - VG7 `[low]` `[reject]` step tests need the installed tree and rebuild cubes — intended; they run on the unit stack.
  - VG8 `[low]` `[reject]` `TestDifferingObjectStopsBeforeAnyPost` asserts GET on the rows it finds but not their count — the 404 check on the absent object and the `changes` check back the claim; now also pinned by the recorded mutation.
  - VG9 `[low]` `[patch]` the install check counted only `POST /objects` — it now counts answered POSTs to `/api/SC/scmodel/v1/`, so an attribute add on either run is seen.
  - IA1 `[low]` `[patch]` the step's `Objects: added ...` and mixed lines had no test (matrix row 3) — formatting moved to `Installer.ObjectsLine`, pinned by `TestObjectsLineFormats`.
  - IA2 `[low]` `[reject]` `StepError` wording is not asserted at step level — `StepError` is shared and private; the gateway message and `stoppedOn` that feed it are pinned.
  - IA3 `[low]` `[reject]` same claim as BH2.
  - IA4 `[low]` `[reject]` same claim as BH8.
  - IA5 `[low]` `[reject]` the ruled shapes are a fixture inside the test class — they are the spine's U-10 text pinned in one place; reading the spine from a test would couple the build to a planning file.
  - IA6 `[low]` `[reject]` "compile only after the objects step succeeded" rests on `Run`'s stop-on-error loop and `TestStepOrder` — the loop is 1.2's, tested there; scope extras (`ListData`, the `Boundary` filter, the facts section) are in the spec's Tasks or forced by the new generated classes.

## Design Notes

**Governing decisions:**
- AD-15: one installer; custom objects come after the kit load, then the cube classes in `BI/Late`, then production.
- AD-1: documented REST first; letter (d) covers building our own cubes.
- AD-13: `ocurushsvc` holds `SC_SC_API_Datamodel_Admin`, measured enough to create.
- AD-2: events exist only as `RushEvent` or `HumidityReading` records that a KPI raises.
- AD-5: uids are `OCR-<run>-D<day>-<kind>-<seq>`, and reset deletes `OCR-` rows.
- AD-16: `sceneId` is the event uid.
- AD-14: task 3's readings.
- AD-19: business dates are game dates; real times are provenance only.
- AD-12: throwaway stacks only.
- Conventions: Custom objects, Ids, Dates, Money and units, Product defects (no Boolean attribute; retry and check cube builds), Production items, KPIs and cubes (`OcuRush` prefix), Class names.

**Lead ruling (2026-12-03, unattended, veto window — inbox U-10):** shape (A) above is adopted as written, including additive attributes on a rerun; it is in the spine's Conventions "Custom objects" row. AD-2's and AD-14's "rows" wording is left unchanged (it stays true across days; no AD amendment). Rejected: (B) hourly rows with a peak flag, (C) payload-only objects. The plan's deferred `kpiissues` 500 finding is harvested as DW-41, routed to Story 2.4; do not re-defer it.

**Record shapes (for the lead's ruling: veto window, stored-data format; DW-4, DW-5). Rule 20 has the lead write them into the spine's Custom objects row.**
Every object has the product's `uid` (at most 50 characters, unique) with AD-5's format. Every object has `run` Integer, `day` Integer and `gameDate` Date, all required. Every other attribute is `required` 0, because a required flag can never be relaxed later; the engine checks values instead. There are no Boolean or DateTime attributes. Real times are String(20) ISO 8601 UTC with `Z` (Conventions, Dates). `payload` is always String(32000) of JSON object text.
- `RushEvent`, one row per supplier or expiry event (an issue per row is an issue per event): `kind` String(16), required, `supplier` or `expiry` (AD-2's closed list; humidity is `HumidityReading`); `payload` (the event's details, including AD-16's grouped list).
- `RushLedger`, one row per ledger line: `sceneId` String(50) is the scene whose decision caused the line, including a later consequence; `optionId` String(64); `verb` String(32), the effect verb; `account` String(32), what the line counts toward on the board and in the score (3.4 fixes the vocabulary); `amount` Numeric, signed dollars, two decimals; `units` Integer, signed; `payload` (lots, supplier, item, the scheduled day of a consequence).
- `HumidityReading`, one row per run and game day, which answers DW-4. The product raises one issue per record in the KPI's listing; measured, 3 rows on one day gave 3 issues. Hourly rows would therefore give one issue per wet hour. With one row per day, the row's uid `OCR-<run>-D<day>-humidity-1` is the event uid, the issue's `impactedObjectId`, and the `sceneId`. The attributes: `peakHumidity` Integer, the day's highest relative humidity in percent; `peakAt` String(20), the forecast hour of the peak; `fetchedAt` String(20), the real fetch time, or the sample's recorded fetch time; `mode` String(16), `live` or `recorded`; `source` String(128), where the forecast came from; `payload` (the hourly series as `[{"at":"…Z","rh":n}]`, the rounded coordinates, a fallback reason). The row is written whether or not the day is wet. 3.3's KPI picks wet days by a condition on the cube's `PeakHumidity` level that `ActivateSeason` writes from the season's threshold (inference for 3.3).
- Alternatives considered. (B) Hourly rows plus an engine-set peak flag that the KPI filters on. This keeps AD-2's and AD-14's plural "rows" literally, but adds a flag the engine decides and a uid known only after the readings. (C) One `payload` attribute per object, as the spine's fallback for DW-5. That leaves the KPIs, the board and the dashboard nothing to filter or sum, since a cube cannot dimension inside JSON cheaply. The recommendation is the shape above. If the lead rules it, the spine's Custom objects row should name the attributes and "one HumidityReading row per game day". AD-2's and AD-14's "rows" stays true across days; the lead decides whether those words change.
- New measured fact for the ruling: attributes can be added later (`POST /attributes`, rows kept), but never changed or removed. So the shapes are final in what they hold, not in what may be added. The installer's rerun adds a newly listed attribute (matrix row 3). This is additive data-format behavior, so it is also for the lead's ruling.

**Cubes (our classes; they may change in later stories):**
- `OcuRushEventCube` over `SC.Data.RushEvent`: dimensions Kind, Run, Day and GameDate (day level); `%COUNT`.
- `OcuRushLedgerCube` over `SC.Data.RushLedger`: dimensions Account, Verb, Scene, Run, Day and GameDate; measures Amount (SUM) and Units (SUM).
- `OcuRushHumidityCube` over `SC.Data.HumidityReading`: dimensions Run, Day, GameDate, Mode and PeakHumidity (the value as a level); measure PeakHumidity (MAX).
- Each cube has `defaultListing="Records"` with `fieldList="uid"`, so the product's KPI listing has the record uid.
- The objects have no `DSTIME`, so `%SynchronizeCube` is refused. Phase 2 of 2.4 and reset in 2.3 rebuild these cubes through `BuildOwnCubes` (letter (d), 0.03-0.12 s measured).

**Ledger inbox (Rule 17):** DW-4 and DW-5 are addressed by the record shapes, matrix rows "Humidity day record (DW-4)" and "Record reaches its cube (Integration, DW-5)", and AC 5. DW-35 is addressed by the lead, not by implement. After this story commits, the lead pushes the epic head to `ci-check/epic1-amd64` and records the run, following 1.5's "Lead-run CI step" (at most 10 runs; never force-push).

**Integration ACs:** in this story the consumers are the cube classes `OcuRush.BI.Late.*`, which read rows written through the documented data API (`TestRecordReachesCube`), and the Docker build, which runs both steps (`ci/install-test.sh`).
**Consumes:** 1.3's `Gateway.Rest`, `ocurushsvc` with `SC_SC_API_Datamodel_Admin`, and `CallLog`; 1.2's `Installer`, `LoadClasses`/`ClassFiles` and `ci/install-test.sh`; 1.7's `RetryOnLock`, `LatestCubeBuild` and `SynchDouble`; 1.4's `ProductionItems` list pattern.
**Consumed-by:**
- 2.3 (reset deletes `OCR-` rows of all three objects and rebuilds the cubes; the fingerprint reads the ledger cube's fact count).
- 2.4 (writes `RushEvent` rows; the issue-raising KPIs over `OcuRushEventCube` with `valueType` `raw`; it must settle the deferred `kpiissues` 500 first).
- 2.6 and 3.1/3.2 (ledger rows).
- 3.3 (`HumidityReading` day rows; the humidity KPI).
- 3.4 (board and result KPIs over `OcuRushLedgerCube`).
- 7.1 (the dashboard over all three cubes).
- 8.1 (IPM's `Run` runs the same steps).

**Extend, don't copy (Rule 2):**
- `CustomObjects` and `ProductionItems` share `ListData.List`.
- `EnsureCustomObjects` follows `EnsureProductionItems`: plan, then change, then report `changes`.
- `BuildOwnCubes` reuses `RetryOnLock`, extended with `args...`, and `LatestCubeBuild`.
- The late compile extends `ClassFiles`/`Walk`/`LoadClasses` with a flag.
- The lock test reuses `SynchDouble`; the step test reuses `CallText`.
- No copy.

**Decided in-stage:**
- Cube names `OcuRushEventCube`, `OcuRushLedgerCube` and `OcuRushHumidityCube`, and class names `OcuRush.BI.Late.EventCube` and so on.
- Building the cubes at install is part of the late step, so a later KPI never meets an unbuilt cube. It rebuilds on every run because the cubes only reflect their source.
- An extra custom attribute stops the install (safe default) rather than being ignored.
- The test uid prefix is `OCRTEST-1-6-`, so 2.3's reset never touches test rows.

## Verification

**Commands:**
- `OCR_STORY_KEY=1-6 bash ci/unit-test.sh` (loop, `timeout: 600000`) -- expected: exit 0; every declared `Test*` ran and passed, including `OcuRush.Test.CustomObjects` and the two new `Installer` tests.
- `OCR_STORY_KEY=1-6 bash ci/install-test.sh` (loop, `timeout: 600000`) -- expected: exit 0; the `Objects: created ...` and `Cubes: ...` build lines, own-cube builds of size 0, and a second run with `Objects: unchanged (...)`; elapsed within the limit.
- `bash tests/ci/repo.test.sh` (loop) -- expected: exit 0 (`BI/Late` holds tracked files after `.gitkeep` is removed).
- `OCR_STORY_KEY=1-6 bash ci/gate.sh shell` (once, `timeout: 600000`), then `OCR_STORY_KEY=1-6 bash ci/gate.sh unit` (once, `timeout: 600000`), then `OCR_STORY_KEY=1-6 bash ci/gate.sh install` (once, `timeout: 600000`) -- each prints `PASS <suite>`.
- Planned mutations (Rule 19; implement records each as a `mutation:` line):
  - AC 1: drop `StepLateCubes` from `STEPS`, and the own-cube install check and `TestObjectsMatchList`'s cube check go red. Change `payload`'s maxLength in the list after the install, and `TestObjectsMatchList` goes red.
  - AC 2: make `EnsureCustomObjects` POST without planning, and `TestSecondRunChangesNothing` goes red (400 already exists).
  - AC 3: make `CustomObjectPlan` ignore maxLength, and `TestPlanCases` goes red.
  - AC 4: make `BuildOwnCube` return OK without building, and `TestRecordReachesCube` goes red.
  - AC 5: add a Boolean attribute to the list, and `TestListIsValid` goes red.
  - Lock: pass `maxAttempts` 1 inside `BuildOwnCubes`, and `TestLockedOwnCubeIsBuiltOnRetry` goes red.
  - Late list: make `ClassFiles(...,1)` ignore the flag, and `TestLateClassFilesListsOnlyLate` goes red.
- Recorded mutations (Rule 19; each applied on a throwaway `ocr-1-6-dev` stack, observed red, reverted from a backup copy, and the tree's `git status` and file hashes were identical before and after):
  - mutation: AC 1, `payload`'s maxLength in `CustomObjects` changed from 32000 to 31000 after the install -> `TestObjectsMatchList` red ("attribute payload is String(32000), optional on the instance but String(31000), optional in the list").
  - mutation: AC 1, `StepLateCubes` dropped from `Installer.STEPS` -> `ci/install-test.sh` red on a throwaway `ocr-1-6-install` stack ("the build log has no line 'Cubes: compiled 3 classes; ...'"); the stack was removed and the tree was identical after the revert.
  - mutation: AC 2, `EnsureCustomObjects` takes every object as `create` without planning -> `TestSecondRunChangesNothing` red (400 "object already exists").
  - mutation: AC 3, `AttributeText` leaves the maxLength out of a String's text, so `CustomObjectPlan` ignores maxLength -> `TestPlanCases` red.
  - mutation: AC 4, `BuildOwnCube` returns OK before building -> `TestRecordReachesCube` red (all three cubes fail "counts the record").
  - mutation: AC 5, a Boolean attribute `flag` added to RushEvent in `CustomObjects` -> `TestListIsValid` red (type and ruled shape).
  - mutation: lock, `BuildOwnCubes` passes `maxAttempts` 1 to `RetryOnLock` -> `TestLockedOwnCubeIsBuiltOnRetry` red (locked on all 1 attempts).
  - mutation: late list, `ClassFiles` passes `late` 0 to `Walk` -> `TestLateClassFilesListsOnlyLate` red.
  - mutation: Boundary scan, `ClassNames` without its `GeneratedBy` filter -> `TestGeneratedClassesAreNotScanned` red ("the generated fact class is not scanned"), and `TestRealTreeHasNoFindings` red on the compiler-generated `OcuRush.BI.Late.*Cube.Fact` classes (seen in the first unit gate run).
  - mutation: AC 3, the `If tBad {` stop in `EnsureCustomObjects` replaced by `If 0 {` (the plan no longer stops before the POSTs) -> `TestDifferingObjectStopsBeforeAnyPost` red (message, `changes`, GET-only call log and "absent object was not created" all fail).
  - mutation: AC 1 order (AD-15), `StepLateCubes` and `StepCustomObjects` swapped in `Installer.STEPS` -> `TestStepOrder` red (three assertions).
  - mutation: AC 1 and AC 2 install level, the expected count of answered POSTs to `/api/SC/scmodel/v1/` in `ci/install-test.sh` changed from 3 to 2 -> `install-test` red ("the call log does not hold exactly 3 answered POSTs"); the same query runs after the second run.
  - mutation: AC 5, the `maxLength > 32000` check removed from `ListProblems` -> `TestListIsValid` red ("the validator reports 'maximum length over 32000'"); the empty-description, duplicate-object and duplicate-cube needles are in the same bad list.
  - mutation: matrix row 3 (step line), the semicolon between `created` and `added` in `Installer.ObjectsLine` changed to a comma -> `TestObjectsLineFormats` red ("both").

- QA additions (Rule 19, each applied on the throwaway `ocr-1-6-qa` stack, observed red, reverted from a backup copy, `shasum -c` of the three cube classes OK and `git status` showing only the new test file):
  - (QA) New test file `src/OcuRush/Test/CustomCubes.cls` (`TestCubesReadTheirRows`): writes two ledger rows, two humidity rows and one event row (run 9161, uids `OCRTEST-1-6-qa-*`), builds the three cubes, and reads Amount/Units SUM, PeakHumidity MAX, `%COUNT`, the Account, Verb, Scene, Kind, Mode and PeakHumidity members, and each cube's default listing `Records` (the uids) by MDX and DRILLTHROUGH. It closes the residual risk "the cubes' measures, levels and `Records` listing are not read by a test". It deletes its rows and rebuilds the cubes after the test.
  - mutation: Always (cube measures), `aggregate="MAX"` of `PeakHumidity` in `HumidityCube` changed to `SUM` -> `TestCubesReadTheirRows` red ("humidity: PeakHumidity is the maximum (81, not the sum)").
  - mutation: Always (default listing `Records` with `uid`), `fieldList="uid"` of `LedgerCube` changed to `amount` -> `TestCubesReadTheirRows` red ("ledger: the default listing gives the uids").
  - After the additions: `OCR_STORY_KEY=1-6 bash ci/unit-test.sh` exit 0, 104 passed, 0 failed, 104 declared (`OcuRush.Test.CustomCubes` passed, `OcuRush.Test.Boundary` passed).

- Code review additions (Rule 19; each mutation applied only to a copy loaded into the throwaway `ocr-1-6-cr` stack, observed red, and the tree's version loaded back; the tree held the patched files unchanged throughout):
  - Probe (evidence for the HIGH, not a test): a BPL `OcuRush.Production.ProbeBpl` whose `<code>` calls `SC.Data.Carrier` in-process compiled the call into `ProbeBpl.Thread1:S1` (`GeneratedBy = Ens.BPL.Compiler.CLS`); with the old `ClassNames`, `TreeFindings` gave `[]`; with the fix it gave one finding, `OcuRush.Production.ProbeBpl.Thread1:S1 ... calls the class SC.Data.Carrier`. The probe was deleted from the stack.
  - mutation: AD-1 letter scan, `ClassNames` leaves out every class with a `GeneratedBy` again (`(tRS.%GetData(2) '= "")` in place of `CubeGenerated`) -> `TestOnlyACubesGeneratedClassesAreLeftOut` red ("the scan lists a class that a BPL compile generated").
  - mutation: AD-1 letter scan, `ClassNames` also leaves out the hand-written `OcuRush.Engine.Config` -> `TestEverySourceClassIsScanned` red ("every source class is scanned").
  - mutation: AC 2 (`Objects: unchanged (...)`), the unchanged branch of `Installer.ObjectsLine` returns `Objects: unchanged ()` -> `TestObjectsLineFormats` red ("no change names the objects") and `TestStepReportsUnchanged` red ("the step says unchanged and names the objects").
  - After the patches, on `ocr-1-6-cr`: `OcuRush.Test.Boundary` 11 of 11 passed, `OcuRush.Test.CustomObjects` 14 of 14 passed, `OcuRush.Test.CustomCubes` 1 of 1 passed; the call log held 7 rows before and after `CustomCubes`.

**Shared surfaces:**
- The installer's `STEPS` and its output lines, which `ci/install-test.sh` checks in the build log and on the second run.
- The product's custom object list (`GET /objects`; `Test.Gateway` looks only for `BOM`).
- The IRIS BI cube event log (the `CubeBuild` tests read per cube; new cubes add rows).
- The unit total that `ci/unit-test.sh` counts.
- The `Boundary` letter scan, which covers the new gateway methods.
- `repo.test.sh`'s seed check on `src/OcuRush/BI/Late`.
- `ProductionItems.List` callers.
- `docs/handoff/platform-facts.md`.

Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- After the stage, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-1-6-*`. No `scmodel` POST was sent to `ocurush-slot-a`: confirm with `iris_sql_query` on the slot that `SELECT COUNT(*) FROM %Dictionary.ClassDefinition WHERE Name %STARTSWITH 'SC.Data.Rush'` is 0.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** The three custom objects `RushEvent`, `RushLedger` and `HumidityReading` and the cubes `OcuRushEventCube`, `OcuRushLedgerCube` and `OcuRushHumidityCube` exist after the install. Two installer steps, `StepCustomObjects` and `StepLateCubes`, run after the kit load and before the production. The objects are created through the documented data model API with a plan-first, create-only call; a rerun sends only GETs and adds a listed attribute that is missing.

**Files changed.**
- `src/OcuRush/Install/ListData.cls`, new: the shared base of the install's lists (`ProductionItems` extends it).
- `src/OcuRush/Install/CustomObjects.cls`, new: the one list of objects, attributes and cubes.
- `src/OcuRush/Install/Installer.cls`: `STEPS`, `StepCustomObjects`, `ObjectsLine`, `StepLateCubes`, and the `late` flag of `ClassFiles`, `Walk` and `LoadClasses`.
- `src/OcuRush/Product/Gateway.cls`: `CustomObjectPlan`, `EnsureCustomObjects`, `BuildOwnCubes`, `BuildOwnCube` (letter (d)), and `RetryOnLock` with `args...`.
- `src/OcuRush/BI/Late/EventCube.cls`, `LedgerCube.cls`, `HumidityCube.cls`, new; `.gitkeep` removed.
- `src/OcuRush/Test/CustomObjects.cls`, new; `src/OcuRush/Test/Installer.cls` (two tests); `src/OcuRush/Test/Boundary.cls` (generated classes are not scanned; one test).
- `ci/install-test.sh`: the `Objects:` and `Cubes:` lines, the own-cube builds, and the POST count to the data model API.
- `docs/handoff/platform-facts.md`: "Custom objects (measured, Story 1.6)".

**Review.** Four layers reported 37 findings: no high, no medium, all low; 11 patched in-pass, the rest rejected with a reason. Patches applied: the `CustomObjects` class doc on required attributes, an unused call in `TestStepReportsUnchanged`, the platform-facts wording, the skip and positive control in `TestGeneratedClassesAreNotScanned`, four more faults in `TestListIsValid`, the install POST count, `Installer.ObjectsLine` with `TestObjectsLineFormats`, and five new `mutation:` lines. Nothing deferred (`deferred:` is empty; the `kpiissues` 500 is DW-41). Follow-up review recommended: false (no high, no medium patched).

**Verification.**
- After the review patches: `bash tests/ci/repo.test.sh` 46 passed; `ci/gate.sh shell` PASS (33 passed); `ci/gate.sh unit` PASS (unit: 103 passed, 0 failed, 103 declared); `ci/gate.sh install` PASS. `docker ps -a`, `volume ls`, `network ls` and `image ls` show nothing named `ocr-1-6-*`.
- Mutations (Rule 19) applied on the throwaway `ocr-1-6-dev` stack and the `ocr-1-6-install` stack, each observed red and restored byte-identical (`cmp` against the backup).
- No `scmodel` POST was sent to `ocurush-slot-a`: `SELECT COUNT(*) FROM %Dictionary.ClassDefinition WHERE Name %STARTSWITH 'SC.Data.Rush'` on the slot (profile `ocurush-slot-a`, namespace `SC`) is 0.

**Residual risks.**
- `TestAttributeIsAdded` and `TestDifferingObjectStopsBeforeAnyPost` leave scratch objects on any instance that runs them: run them only on a throwaway stack.
- The cubes' measures, levels and `Records` listing are not read by a test yet; 2.4, 3.3 and 3.4 read them.
- The issue-raising KPI listing call answers 500 on a custom object (DW-41, Story 2.4).
- The lead pushes the epic head to `ci-check/epic1-amd64` after this commit (1.5's lead-run CI step); DW-35 is the lead's.
