---
title: "Story 2.4: The product raises an event's issue, and reset removes it (first child of the planned 2.4 split)"
type: 'feature'
created: '2026-12-03'
status: 'done'
baseline_revision: '9155999de5532334a9230daa3ca6440cd8f93a19'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
warnings: [oversized, multiple-goals]
deferred:
  - summary: >-
      No test makes ClearIssues fail, so nothing shows that an error there stops the reset with the game still resetting.
    evidence: |-
      Test.Reset pins the stop only for RestoreTables. Ignoring the ClearIssues status would let Finish mark the game ready with game issues left; no test reads red. A test needs a seam that makes one issue delete or the analysis delete fail (a gateway double or a refused call), which a real stack cannot give.
    location: >-
      src/OcuRush/Engine/Reset.cls (Execute, ClearIssues)
    severity: medium
  - summary: >-
      The 1 s reset bound is shown with one game issue; ClearIssues sends one DELETE (about 19 ms) per game issue.
    evidence: |-
      Unverified. Settled by timing Reset on a game with a full five-day set of issues (Story 2.6's run check or 2.7's report); at about 19 ms a delete the bound holds to roughly 40 issues.
    location: >-
      src/OcuRush/Engine/Reset.cls (ClearIssues)
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** Nothing makes the product raise an issue from a game event yet. The documented `POST /api/SC/scbi/v1/kpiissues` answered HTTP 500 for a KPI over `OcuRushEventCube` (DW-41), no KPI definition is created at activation, and reset leaves issues and analyses behind, so a raised issue would break every later reset fingerprint. Story 2.4 as written is too large for one pass (Design Notes, "Split"), so this spec plans its first child only.

**Approach:**
- DW-41 was diagnosed while planning: the service user lacks SQL `SELECT` on the event cube's listing table. The fix stays within REST: a new role for `ocurushsvc` with that one SQL privilege (for the lead's ruling). Letter (j) is not used.
- `ActivateSeason` creates or updates the issue-raising KPI definition of each event kind its scenes use.
- A gateway concern class raises a KPI's issues through the documented call.
- Reset deletes the game's issues (documented REST) and their analyses and options (AD-1 (g)), and the fingerprint counts analyses.
- The product cube sync checks its `synch` rows (DW-55).

## Boundaries & Constraints

**Always:**
- Product access only through `OcuRush.Product.*` (AD-1). Documented REST needs no letter. In-process access to the analysis tables is letter (g). Test classes reach the product only through gateway methods, and test-support methods carry only (h) or (i).
- The KPI list `OcuRush.Install.KpiDefinitions` (extends `ListData`) holds one entry per event kind: `{"kind", "definition"}`. Today it has one entry, `expiry`, whose definition is the measured shape:
  - `name` `OcuRushExpiry`, `label` `OcuRush expiry events`, `description` `Raises one issue per expiry event of an OcuRush game.`;
  - `type` `DeepSee`, `baseObject` `RushEvent`, `status` `Active`;
  - `watchingThreshold` 0, `warningThreshold` 1, `issueKpi` JSON `true` (the number 1 is refused as invalid JSON, measured), `defaultIssueSeverity` 2;
  - `deepseeKpiSpec`: `namespace` `SC`, `cube` `OcuRushEventCube`, `kpiMeasure` `%COUNT`, `valueType` `raw`, `kpiConditions` `["[Kind].[H1].[Kind].&[expiry]"]`;
  - no `analysisService` (2.5 adds `OcuRush Scene`).
- `ActivateSeason` gains one step, `Installer.EnsureKpis(season)`, between the count check and the product cube rebuild (AD-4 order). It takes each distinct `scene.trigger.kind` of the accepted copy's `sceneObjects`, in declared order. First it resolves every kind's entry; a kind with none listed is an error that names it, and then nothing is sent. Then, for each kind:
  1. `Security.EnsureKpiListingAccess(cube)`;
  2. `Issues.EnsureKpiDefinition(definition, .change)`, where `change` is `created`, `updated` or `unchanged`. It sends `GET kpi/definitions/<name>`, then `POST kpi/definitions` on 404, or `PUT kpi/definitions/<name>` only when a key of the wanted definition (nested keys included) differs from the reply. `PUT` keeps keys it is not sent (measured).
  
  No new install line. The `Season:` line keeps its text.
- `OcuRushKpiRead` is a role with no resources and no granted roles.
  - `ServiceUser.EnsureServiceUser` makes it exist, and `SERVICEROLES` becomes `SC_SC_API_Analytics,SC_SC_API_CRUD,SC_SC_API_Datamodel_Admin,OcuRushKpiRead`.
  - `Security.EnsureKpiListingAccess(cube)`, Exception (i), grants it SQL `SELECT` on that cube's listing table only. The table is the cube class's `.Listing` class, with its SQL name read from `%Dictionary.CompiledClass`. The method checks `SQLCODE`, and running it again is harmless.
  - `OcuRushPlayer` is unchanged.
- `Issues.RaiseKpiIssues(kpiName, Output result, context)` sends `POST /api/SC/scbi/v1/kpiissues` with body `{"kpi": <kpiName>}` and returns the reply (`totalImpactedRecords`, `newIssue`, `existIssue`, `closedIssue`). The product's minute task may raise the same issues first, so a caller judges by the issues held, never by `newIssue`.
- Reset's order becomes `Precondition`, `Mark`, `RestoreTables`, `SyncCubes`, **`ClearIssues`**, `Finish`. `ClearIssues` runs after the event cube is rebuilt empty, so the product's minute task cannot raise the deleted issues again from a stale cube:
  1. `Issues.DeleteGameAnalyses(.count)`, Exception (g), deletes every issue analysis whose issue is a game issue (`impactedObjectId` starts `OCR-`) or no longer exists, and each `ActionScenario` (option) the analysis lists.
  2. Every issue that `ListRecords("issues", …, context)` returns whose `impactedObjectId` starts `OCR-` is deleted with `DeleteRecord("issues", uid, context)`. Each call carries the run context.
  
  An error stops the reset, and the game stays `resetting`. No step holds the world lock.
- `Snapshot.Fingerprint` adds `analyses`, the count of every issue analysis (`Issues.AnalysisCount()`, (g)), after `issues`. Equality stays `%ToJSON()` equality.
- `Gateway.Rest` gains a sixth argument, `Output httpStatus` (0 when no answer came); existing callers are unchanged. `ErrorText` uses the reply's `summary` when it has no `Message`, with the `ERROR #n: ` prefix removed and `&lt;`, `&gt;`, `&amp;` decoded, so a product 500 no longer reads "no message".
- DW-55: `Cubes.SynchProductCubes` runs a new instance method, `SynchAllCubes`, through `RetryOnLock($CLASSNAME(), …)`. It notes `LastCubeEventId`, runs `SYNCHTASK`, and checks every `synch` row written after the noted ID. The check is a private helper shared with `RebuildAllCubes`:
  - no row is an error;
  - a failure that is not the lock error is returned at once;
  - lock failures are combined, so the call is retried.
- Test hermeticity: every test makes and removes its own event rows, issues and analyses, uses its own uids (`OCR-<run>-D1-<kind>-<n>`, a fresh `<n>` per test), and leaves a game at day 0 with the starting fingerprint. Destructive work runs only on throwaway `ocr-2-4-*` stacks, never on the dev slot.

**Never:**
- No letter (j), no in-process KPI raise, no change to `OcuRushPlayer`, no credential-store access for any role.
- No advance, no world writes, no `Store.Scene`, no route, no `409`, no `Refusal` allowlist. Those belong to the siblings 2.4b–2.4d (Design Notes).
- Never use the KPI listings call (`kpi/listings`) for a custom-object KPI (Conventions; it answers 500 even for `%All`, measured).
- No change to `irislib/`, `irissys/`, `_bmad/`, `.claude/`, `CLAUDE.md`, the spine or `epics.md`. Those are the lead's (Design Notes lists the suggested edits).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Install | Clean build, `test` profile | `GET kpi/definitions/OcuRushExpiry` answers 200 with `issueKpi` true and the listed spec. The `Service user:` line lists `OcuRushKpiRead` | No error expected |
| Repeat activation | `ActivateSeason("fixture-3day")` again | Change `unchanged`: the call log holds the GET and no POST or PUT to `kpi/definitions` | — |
| Drifted definition | `label` changed through PUT, then `ActivateSeason` | One PUT, and the label is restored | — |
| Raise | Expiry row `OCR-<r>-D1-expiry-<n>` plus supplier row `OCR-<r>-D1-supplier-<n>`, the event cube rebuilt, then `RaiseKpiIssues("OcuRushExpiry")` | 2xx. Exactly one issue with `impactedObjectId` = the expiry uid, `triggerObjectId` `OcuRushExpiry` and `impactedObjectType` `RushEvent`. None for the supplier uid | No error expected |
| Raise without the grant (shown by the AC 2 mutation, not a test) | Listing `SELECT` not granted | Error naming `POST /api/SC/scbi/v1/kpiissues`, HTTP 500, and the product's summary text (`<INVALID OREF>` …) | Status returned |
| Reset after a raise | One game issue with one analysis made by `POST /api/SC/scbi/v1/runissueanalysis/<uid>` `{"processName":"OcuRush No Such Process"}` (makes a `failed` analysis, measured) | Before: fingerprint `issues` 1, `analyses` 1. After `Reset`: fingerprint = `Starting()` (`issues` 0, `analyses` 0); the reset added no call-log row without a run (its deletes carry the run) | Status stays `resetting` on error |
| Orphan analysis | The issue deleted through REST first (its analysis stays, measured) | `Reset` → `analyses` 0 | — |
| Synch rows (double) | `SYNCHTASK` double writes a non-lock failure row, or no row | Error at once naming the failure, or "wrote no synch row" | Status returned |

</intent-contract>

## Code Map

- **New** `src/OcuRush/Product/Issues.cls`, which extends `OcuRush.Product.Gateway` (2.0's concern-class pattern):
  - `EnsureKpiDefinition(definition As %DynamicObject, Output change As %String) As %Status` (REST);
  - `RaiseKpiIssues(kpiName, Output result, context = "") As %Status` (REST);
  - `DeleteGameAnalyses(Output count) As %Status`, Exception (g). It works through `SC.Data.Issue` (game IDs by `impactedObjectId`) and `SC.Core.Data.Internal.IssueAnalysis` (`issueId` is the issue's row ID; `scenarios` is a list of `SC.Core.Data.Internal.ActionScenario`, which a delete does not cascade);
  - `AnalysisCount() As %Integer`, Exception (g): the SQL table is `SC_Core_Data_Internal.IssueAnalysis`.
- **New** `src/OcuRush/Install/KpiDefinitions.cls`: `Extends OcuRush.Install.ListData` (as `CustomObjects` does), XData `Items` `{"kpis":[…]}`, and `ForKind(kind) As %DynamicObject` (the definition, or "").
- `src/OcuRush/Product/Gateway.cls`: `Rest` (line ~94) gains `Output httpStatus`; `ErrorText` (line ~192) falls back to `summary`. No new member, so `Test.Gateway:TestTheGatewayKeepsOnlyItsOwnMembers` holds.
- `src/OcuRush/Product/Cubes.cls`:
  - `SynchProductCubes` (line 35) uses the new `Method SynchAllCubes()`;
  - the row check in `RebuildAllCubes` (lines 47-79) becomes a private helper `CheckEventRows(last, event)`, used by both. The `LastCubeEventId` and `SYNCHTASK` parameters stay.
- `src/OcuRush/Product/Security.cls`: **new** `EnsureKpiListingAccess(cube)`, (i); **new** `KpiRoleState()`, (i) test support: `{exists, resources, grantedRoles, listingSelect, listingWrite, productSelect}`, using `$SYSTEM.SQL.Security.CheckPrivilege`.
- `src/OcuRush/Product/ServiceUser.cls`: `SERVICEROLES` (line 12), plus the role made in `EnsureServiceUser` through `EnsureRoleInSys(…, "")` before the user is created or repaired.
- `src/OcuRush/Engine/Reset.cls`: `Execute` (step order) and **new** private `ClearIssues(context)`; the class doc gains the step.
- `src/OcuRush/Engine/Snapshot.cls`: `Fingerprint` (line ~143) adds `analyses`, and its doc changes.
- `src/OcuRush/Install/Installer.cls`: **new** `ClassMethod EnsureKpis(season As OcuRush.Content.Season) As %Status`, the KPI step as Boundaries gives it. Its kinds are resolved before anything is sent, so a missing kind sends nothing. `ActivateSeason` (lines 309-405) calls it after `CheckSeasonCounts`, and its doc list gains the step.
- Tests:
  - **New** `src/OcuRush/Test/GameCase.cls`: abstract, extends `ScratchCase`, **no `Test` method** (DW-61). It holds `Test.Reset`'s `OnBeforeAllTests`, `OnBeforeOneTest` and `OnAfterOneTest` and their helpers (snapshot copy, deleted-lot post-back, stray-uid cleanup).
  - `src/OcuRush/Test/Reset.cls` extends `GameCase`, with the moved code removed.
  - **New** `src/OcuRush/Test/Issues.cls` extends `GameCase`.
  - Changed: `Test.Reset:TestTheStartingFingerprintIsTheKit` (`analyses` 0), `Test.Gateway`, `Test.CubeBuild`, `Test.CubeTaskDouble`, `Test.GatewayDouble`, `Test.Boundary`, `Test.ServiceUser`, `Test.ProductMemberMap` (new `Issues` and `Security` members), and `ci/install-test.sh`.
- `docs/handoff/platform-facts.md`: replace the "Unresolved: … (`kpiissues`) answers 500" bullet with the diagnosis, and add the measured facts from Design Notes. Cite classes and methods by name only.
- Read-only context:
  - `Dataset.ListRecords`, `DeleteRecord`, `RecordPath` (a GUID uid passes);
  - `Cubes.BuildOwnCubes`, `RetryOnLock`, `LatestCubeBuild`;
  - `Season.Active.Copy` (`sceneObjects[].trigger.kind`);
  - `ScratchCase` (`MarkCallLog`, `CallLogRowsSince`, `CallText`, `DATAPATH`);
  - `Test.SynchDouble`;
  - `Test.Boundary.Flags` (lines ~200-235: SQL is flagged only on `SC_Data` today).

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Product/Gateway.cls` -- the `httpStatus` output and the `summary` fallback -- `EnsureKpiDefinition` needs 404, and DW-41 was hidden by "no message".
- `src/OcuRush/Product/Cubes.cls` -- `SynchAllCubes`, `CheckEventRows`, and `SynchProductCubes` through it -- DW-55; extends `RebuildAllCubes` rather than copying it.
- `src/OcuRush/Install/KpiDefinitions.cls`, `src/OcuRush/Product/Issues.cls` -- as in Boundaries.
- `src/OcuRush/Product/Security.cls`, `src/OcuRush/Product/ServiceUser.cls` -- the role, the grant and the state probe -- the DW-41 fix within REST (owner U-12).
- `src/OcuRush/Install/Installer.cls` -- the KPI step in `ActivateSeason` -- moved from 2.2 (U-17).
- `src/OcuRush/Engine/Reset.cls`, `src/OcuRush/Engine/Snapshot.cls` -- `ClearIssues` and `analyses` -- moved from 2.3 (U-18).
- `src/OcuRush/Test/GameCase.cls`, `src/OcuRush/Test/Reset.cls` -- move the shared setup into the base; `TestTheStartingFingerprintIsTheKit` expects `analyses` 0.
- `src/OcuRush/Test/Issues.cls` -- the Matrix rows:
  - `TestActivationDefinesTheKpiOfEachSceneKind`: install, repeat and drift rows. `ActivateSeason` runs through `CallText`; the call log is read since a mark.
  - `TestAnExpiryEventRaisesOneIssue`: the raise row.
  - `TestResetDeletesTheGameIssuesAndAnalyses`: the reset row, plus the ≤ 1 s timing of `Reset`, as `Test.Reset` times it.
  - `TestResetDeletesAnOrphanAnalysis`: the orphan row.
  - `TestTheSecondKindNeedsItsOwnDefinition`: a scratch season with one `expiry` scene and one `supplier` scene (supplier slots: `date` only). Write it with `NewDir` and `WriteFiles`, and load it with `Content.Loader.Load`, not activated. `Installer.EnsureKpis(season)` then returns an error naming `supplier`, and the call log holds nothing sent to `kpi/definitions` since the mark.
- `src/OcuRush/Test/Gateway.cls` -- `TestErrorTextReadsTheSummary` (a 500 reply holding only `errors` and `summary`), and the `httpStatus` checks added to `TestRestHappyPath` (200) and `TestRestProductErrorReply` (its 4xx).
- `src/OcuRush/Test/CubeTaskDouble.cls`, `src/OcuRush/Test/GatewayDouble.cls`, `src/OcuRush/Test/CubeBuild.cls` -- `Arm(mode, event = "build")`, `Parameter SYNCHTASK = "OcuRush.Test.CubeTaskDouble"`, and `TestASynchFailureIsReturned` (`mixed`, `synch`) and `TestASynchThatWritesNoRowFails` (`none`, `synch`).
- `src/OcuRush/Test/Boundary.cls` -- SQL is flagged on any `SC_<word>.` schema (embedded SQL, statement text, Python), with fixtures for `SC_Core_Data_Internal.IssueAnalysis` in both forms and the doc updated -- (g) reaches tables outside `SC_Data`.
- `src/OcuRush/Test/ServiceUser.cls` -- the role-list assertion (line 53), and `TestTheKpiRoleHoldsOnlyTheListingRead`. Through `KpiRoleState`: no resources, no granted roles, `listingSelect` 1, `listingWrite` 0 (INSERT), `productSelect` 0 (`SC_Data.ProductInventory`).
- `src/OcuRush/Test/ProductMemberMap.cls` -- the `Issues` entry and the new `Security` and `Cubes` members.
- `ci/install-test.sh` -- after the first install and after the second run, a session prints `kpi=` with the definition's `issueKpi` and `cube`, and the check expects `kpi=1|OcuRushEventCube`. The header comment says so.
- `docs/handoff/platform-facts.md` -- as in the Code Map.

**Acceptance Criteria:**
- AC 1 (moved from 2.2): Given an installed instance, when `ActivateSeason("fixture-3day")` runs, then the KPI definition of each event kind its scenes use exists through the documented call (`OcuRushExpiry`, issue-raising, over `OcuRushEventCube`). A repeat leaves it unchanged, and a drifted one is put back (`TestActivationDefinesTheKpiOfEachSceneKind`; `ci/install-test.sh`).
- AC 2 (Integration, DW-41): Given an expiry `RushEvent` row and the event cube rebuilt, when the gateway sends the documented `kpiissues` call as `ocurushsvc`, then the product holds exactly one issue for that row, raised by `OcuRushExpiry`, and none for a row of another kind (`TestAnExpiryEventRaisesOneIssue`).
- AC 3 (Integration, moved from 2.3): Given a game issue with an analysis, and an orphan analysis, when `Engine.Reset` runs, then the game's issues and analyses (with the options they list) are gone, and the fingerprint, which now counts `analyses`, equals the starting fingerprint within 1 s (`TestResetDeletesTheGameIssuesAndAnalyses`, `TestResetDeletesAnOrphanAnalysis`).
- AC 4 (DW-55): Given a product synch that writes a failed `synch` row or none, when `SynchProductCubes` runs, then it returns an error instead of trusting the task's status (`Test.CubeBuild`).
- AC 5: Given the tree, when `Test.Boundary` runs, then SQL on an `SC_` schema outside `SC_Data` is flagged, and every (g) method names its letter. When `Test.ServiceUser` runs, `OcuRushKpiRead` holds only the listing `SELECT`.
- AC 6: Given the tree, when the gate suites `shell`, `unit` and `install` run, then each prints `PASS`, the unit total equals the declared count, and `Boundary` and `ContentReaders` report no finding.

## Spec Change Log

- Implement stage: `Installer.EnsureKpis` takes `season As %RegisteredObject`, not `OcuRush.Content.Season`: the install's first act compiles only the installer class, and a typed parameter made it fail on the missing content class (`gate.sh install` and every stack build). The behavior is as the Boundaries give it.

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 42 findings — high 0, medium 1, low 22, false 18, maybe-false 1
- findings:
  - `[low]` `[patch]` Blind: the game prefix `OCR-` is defined in both `Issues` and `Snapshot` — two constants decide "game issue" for the two halves of the deletion; patched with `TestTheIssuePrefixIsTheSnapshotPrefix` (mutation line added). Same root as Edge: prefix, VG: prefix.
  - `[low]` `[patch]` Blind, Edge: `DeleteGameAnalyses` read the issues before the analyses, so an analysis of an issue raised between the reads looked like an orphan — patched: the analyses are read first.
  - `[low]` `[patch]` Blind, Edge, VG: `TestActivationDefinesTheKpiOfEachSceneKind` can leave the label drifted when it fails — patched: `Test.Issues.OnAfterOneTest` puts the definition back through `EnsureKpiDefinition`.
  - `[low]` `[patch]` Blind: `ProductMemberMap` comment says Story 2.4 "added" `SYNCHTASK`, which existed — patched: the comment says "put in the map".
  - `[false]` `[reject]` Blind, Edge, IA 9: an old snapshot has no `analyses` key — Boundaries/Decided 5: no installed instance holds one (the slots carry no OcuRush package, every stack is built fresh); the case does not occur.
  - `[low]` `[reject]` Blind: no test that a reset leaves a non-game issue alone — a non-game `RushEvent` row would itself stop the reset (registry check), so the test cannot be built on a real stack; the prefix filter is shown by the prefix mutation.
  - `[false]` `[reject]` Blind, Edge: `CheckEventRows` blames this call for a concurrent task's `synch` rows — the spec says "every `synch` row written after the noted ID"; a failed row is a failure whoever wrote it, and lock rows are retried.
  - `[low]` `[reject]` Blind: `KpiRoleState` hides errors and the test probes three privileges — fails loudly (`exists` false), and the three probes are the spec's stated assertions; the fix is more than a direct correction.
  - `[false]` `[reject]` Blind: a missing kind is found after the load — AD-4 puts the KPI step between the count check and the cube rebuild; the error is loud and the next run resumes.
  - `[low]` `[reject]` Blind: the `<= 1 s` assertion can fail on a loaded host — AC 3 and AD-17 state the bound.
  - `[low]` `[reject]` Edge: an analysis with an empty `issueId` would raise a null subscript — the product writes none; the error would be loud.
  - `[low]` `[reject]` Edge: an analysis or option delete failing midway aborts the reset — it returns the error and the next reset finishes the work (Decided 2).
  - `[false]` `[reject]` Edge: `ListRecords` fails at 1000 issues — the error is loud by the gateway's convention and 1000 issues is out of reach in a five-day game.
  - `[low]` `[reject]` Edge: a game issue gone before its DELETE answers 404 — nothing else deletes issues; the error is loud and the next reset finishes.
  - `[false]` `[reject]` Edge: `Differs` may always be 1 — the repeat assertion in `TestActivationDefinesTheKpiOfEachSceneKind` (no PUT, measured green) disproves it.
  - `[low]` `[reject]` Edge: a scene with no `trigger.kind` gives a null subscript in `EnsureKpis` — theoretical; the content loader reads the trigger kind of every scene.
  - `[maybe-false]` `[defer]` Edge: `ClearIssues` takes about 19 ms per game issue, so the 1 s bound may not hold for a full game — settled by timing a reset with a full game's issues (2.6, 2.7); in the frontmatter `deferred:` list.
  - `[medium]` `[defer]` VG: nothing makes `ClearIssues` fail, so its stop-on-error is unpinned — needs a failure seam the real stack cannot give; in the `deferred:` list.
  - `[low]` `[reject]` VG: the options loop of `DeleteGameAnalyses` never runs — Decided 7: options exist from 2.5, whose ACs carry the test (ruled).
  - `[low]` `[reject]` VG: reset order (`ClearIssues` after `SyncCubes`) is pinned by nothing — the symptom is a race with a once-a-minute task; a source-order test would not discriminate; reopen_if a re-raised issue appears after a reset.
  - `[low]` `[patch]` VG: planned behaviors with no `mutation:` line — one line per AC exists; added the two cheap ones (drift put back, prefix); the `<= 1 s`, run-context, letter and lock-only synch clauses sit under ACs that already have lines (Rule 19: one per AC).
  - `[low]` `[reject]` VG: `Test.Issues` and `Test.ServiceUser` assume the install-made definition, role and grant — they fail loudly with the product's 404 or 500 text; a precondition adds code for a message only.
  - `[false]` `[reject]` VG: `Analyse` acts before the analysis is ready — measured: `runissueanalysis` answers after the analysis is `failed` (93 ms); the 1 s and exact-one clauses are spec-stated.
  - `[low]` `[reject]` VG: the role's full SQL privilege list is not checked — the spec states the three probes and the mutation extends the grant to INSERT; reopen_if a privilege list query is added to the test support.
  - `[false]` `[reject]` VG: failure message wording of `GameCase` changed — all affected tests passed; no test matches the old text.
  - `[false]` `[reject]` VG: `AnalysisCount` doc says it throws — `$$$ThrowStatus` throws; the doc is true.
  - `[false]` `[reject]` IA 1: the `created` branch is reached only by the install script — `install-test.sh` and its mutation line cover it.
  - `[false]` `[reject]` IA 2: raise-without-grant shown only by mutation — the matrix says so (shown by the AC 2 mutation, not a test).
  - `[false]` `[reject]` IA 3: DW-55 through a double — the matrix row names the double; every reset also runs the check on the real task.
  - `[false]` `[reject]` IA 4: `DeleteGameAnalyses` reads `SC_Data.Issue` in-process — it names letter (g); the Code Map says it works through `SC.Data.Issue`.
  - `[false]` `[reject]` IA 5: Boundary widened, `KpiRoleState`, `GameCase` — all in the spec's Code Map and Tasks.
  - `[false]` `[reject]` IA 6: the 1 s bound is not in the contract block — the spec's Tasks and AC 3 state it.
  - `[false]` `[reject]` IA 7: `EnsureKpis` takes `%RegisteredObject` — the logged deviation (the install compiles the installer class first); behavior as the Boundaries give it.
  - `[low]` `[reject]` IA 8: the throwaway-stack rule is not enforced in code — same as `Test.Reset` before this story; reopen_if a test run on a slot is reported.

## Design Notes

**Governing ADs:**
- AD-1: documented REST first; letters (a), (g) and (i); letter (j) is not used, because REST was fixed.
- AD-2: an issue-raising KPI per event kind raises the issue, and the engine never creates one.
- AD-4: `ActivateSeason` creates the KPI definitions before the cube sync and the snapshot.
- AD-5: reset deletes issues, analyses and options, and the fingerprint counts analyses.
- AD-13: the service user gets only what it needs; `OcuRushPlayer` is unchanged.
- AD-17: reset takes at most 1 s.
- AD-19: no clock read is added.
- Conventions: Product defects (listings call), Concurrency, Output.

**Measured while planning** (throwaway `ocr-2-4-measure`, 2026-12-04 UTC, removed; the dev slot was not used):
- **DW-41 cause.**
  - As `ocurushsvc`, `POST kpiissues` answered 500. The body held `errors` and `summary`, and the gateway reported "no message" because it reads only `Message`. The summary was `<INVALID OREF>` in `SC.Core.API.KPI.KpiApiImpl` `ExtractDrillThroughSelect`.
  - A throwaway user with the same three roles got the same 500, and adding `SC_SC_Developer` did not help. A `%All` user got 201 (`newIssue` 1).
  - Running the drillthrough in-process as the three-role user gave SQLCODE -99 (not privileged). The listing SQL selects from `SC_Data.RushEvent` and `OcuRush_BI_Late_EventCube.Listing`.
  - Granting `SELECT` on `SC_Data.RushEvent` alone: still 500. Granting `SELECT` on `OcuRush_BI_Late_EventCube.Listing` alone: 201. The same grant made to a role with no resources, given to the user: 201.
  - Then the real `ocurushsvc`, with that role, through `Gateway.Rest`: 201 in 8 ms, `newIssue` 1.
  - The grant survives a recompile of the cube class.
  - The product's own role `SC_SC_KPI_Select` holds the same `SELECT` on the product's cube listing tables. The service roles hold none.
- **Product behavior, all measured.**
  - `kpi/listings/<name>` answers 500 for a KPI whose `baseObject` is a custom object, even for `%All`: `<CLASS DOES NOT EXIST>` in `GetKpiListing`, looking for `SC.Core.API.Data.RushEventApiImpl` (tracker issue 7).
  - `issueKpi` must be a JSON boolean. `PUT kpi/definitions/<name>` (6 ms) keeps keys it is not sent. A missing definition answers 404 "No Kpi with given name". A KPI definition's description accepted a hyphen and a colon.
  - An issue lists `uid` (a GUID), `triggerType` `KPI`, `triggerObjectId` (the KPI), `impactedObjectType` `RushEvent`, `impactedObjectId` (the row's uid) and `status` `open`.
  - The product's minute task raised an issue for a new row on its own, within a minute.
  - With no `analysisService`, `AnalyzeAllNewIssues` made no analysis.
  - `POST runissueanalysis/<uid>` with an absent `processName` made a `failed` analysis in 93 ms. `GET issues/<uid>` then shows `latestAnalysis`.
  - `DELETE scdata/v1/issues/<uid>` (19 ms) deletes the issue and leaves its analysis and option rows.
  - The synch task with `PRODUCTINVENTORYCUBE`'s lock held for 30 s waited 29.96 s, returned OK and wrote OK `synch` rows. So a held lock delays it and does not fail it silently, and DW-55's check guards only the case not seen.
- **DW-39, for 2.4d.**
  - A player-app request (`MatchRoles :OcuRushPlayer`, `%DB_SC:R`) calling `NewGame` failed with `<PROTECT>` on `^OcuRush.Store.GameD`.
  - The same call made inside a privileged routine application succeeded in 0.06-0.13 s, with the run, the game row, the store and the call log all written. That application was set up as the credential read's is (type 4, `Routines` naming the probe class, `New $ROLES` plus `AddRoles`). The role it added held `%DB_SC:RW` and these SQL privileges:
    - `SELECT` on `%DeepSee_CubeManager.CubeEvent`;
    - `SELECT` on `%Dictionary.CompiledClass`;
    - `SELECT`, `INSERT`, `UPDATE` and `DELETE` on schema `OcuRush_Store`.
    
    Our dynamic SQL is privilege-checked, so without the grants `BuildOwnCubes` saw no build row and `ClearStore` failed with -99.
  - The roles after the call equaled the roles before, and `%DB_SC` could not be written afterwards.

**Lead rulings (2026-12-04, unattended):**
- Split (decide, doctrine U5: siblings planned next in the same epic, 4 of 6): accepted; `epics.md` now holds 2.4, 2.4b, 2.4c, 2.4d with every AC kept. This spec implements the FIRST child only, whose sprint key is `2-4-the-product-raises-an-event-s-issue-and-reset-removes-it` (the spec file keeps its old name). DW-41 and DW-55 are re-owned to it; DW-1 and DW-9 to 2.4b; DW-39, DW-43 and DW-58 to 2.4d.
- Veto window, inbox U-19: the role `OcuRushKpiRead` for `ocurushsvc` holding only SQL `SELECT` on `OcuRush_BI_Late_EventCube.Listing` (and the same for each later issue-raising cube's listing); the KPI definition's label and description; moving "a reset after a scene leaves none of its options" to 2.5 — all accepted as planned. `OcuRushPlayer` is unchanged.
- AD-1 reading (decide): counting analyses for the fingerprint is part of letter (g)'s reset subject; issues deleted over REST, analyses and options in-process under (g). No AD text changes; letter (j) stays unused (recorded in the spine's memlog).
- The DW-39 privileged-routine option (P1) is ruled when 2.4d is planned, not now.
- Spine: the measured facts are added to the Conventions "Product defects" row. Write the two possible product defects' minimal reproductions into `docs/handoff/platform-facts.md` (for the owner; nothing is filed).

**Split (product default 4; for the lead's ruling).** The written 2.4 holds four independently testable goals: the product raise, the world step, the two-phase advance, and the routes with the player-path privileges. Each needs its own measurements and tests, so one implement pass cannot do them safely. Suggested `epics.md` blocks, which keep every AC part of the written 2.4:

### Story 2.4: The product raises an event's issue, and reset removes it

As a player,
I want each event row to become the product's own issue, raised by its kind's KPI through the documented call, and every issue gone after a reset,
So that every scene stands on a real product issue and no issue reaches the next game.

**Given** an installed instance **When** `ActivateSeason` runs **Then** it creates or updates the issue-raising KPI definition of each event kind its scenes use through the documented call (expiry: `OcuRushExpiry` over `OcuRushEventCube`) (moved from 2.2; U-17)
**Given** an expiry `RushEvent` row and the event cube rebuilt **When** the gateway sends `POST /api/SC/scbi/v1/kpiissues` as `ocurushsvc` **Then** the product holds one issue for the row, raised by that KPI (DW-41: a missing SQL `SELECT` on the cube's listing table, fixed within REST; letter (j) not used)
**Given** a game with issues and analyses **When** reset runs **Then** it deletes the game's issues, analyses and options (AD-1 (g)), and the fingerprint counts zero analyses (moved from 2.3; U-18)
- DW-41, DW-55 (ledger)

### Story 2.4b: The day's world step

As a player,
I want each game day to move the warehouse's stock by a written rule,
So that every day starts from what the last one left.

**Given** the recorded world-step rule (DW-1: the tables and columns written, a delivery becoming stock, packing need as daily demand times BOM quantity, packing from the oldest good stock first, order fulfilment, a late sales order) and the calendar rule (DW-9: what an advance does with the dates between day 0, Friday December 11, and day 1, Monday December 14, and the fixture's dates recorded) **When** the engine's world step runs for a game day under the world lock **Then** arrivals land and packing uses the oldest good stock first as the rule says, each write goes through one AD-1 (e) gateway method whose declaration is in the reset registry, and a reset afterwards returns the starting fingerprint
**And** the same season, seed and day give the same writes (test)
- DW-1, DW-9 (ledger)

### Story 2.4c: An advance raises the day's issue

As a player,
I want "advance" to move the warehouse one day and have the product raise the day's issue,
So that every scene is the product's own issue.

**Given** a new game on the fixture at day 0 **When** the engine's advance runs **Then** phase 1 (under the world lock, in one transaction) applies the day's world writes (2.4b), writes the day's `RushEvent` rows with `OCR-<run>-D<day>-<kind>-<seq>` uids, chooses each event's scene by trigger (AD-16) and writes `Store.Scene` rows with `sceneId` = the event uid, and commits with the day `raising`
**And** phase 2 syncs cubes, raises the KPI issues through the documented `kpiissues` call and starts analysis, then marks the day `open`; rerunning phase 2 changes nothing
**Given** one event kind wired end to end (expiry, using a first version of the next-good-lot rule) **When** the advance completes **Then** the product holds one issue per event, raised by the event kind's issue-raising KPI
**And** an event whose issue has not reached `workflow` 10 s after phase 2 is marked `failed` with a plain message and does not block the day

### Story 2.4d: The game's routes

As a player,
I want to start a new game and advance a day through the API,
So that the page and the play-through drive the real engine.

**Given** an installed instance **When** `POST /ocurush/api/game` is sent **Then** it starts a new game through `Engine.Reset.NewGame`, also while `Engine.Reset.InProgress()`, because a new game is the only recovery from a stopped reset (DW-58); `POST /ocurush/api/day/advance` runs the advance (2.4c), and every other mutating route answers `409 reset-in-progress` while `InProgress()` (moved from 2.3; U-18)
**Given** a request to `/ocurush/api` (`OcuRushPlayer`, `%DB_SC:R`) **When** it writes the run, the game row, the store and the call log **Then** it succeeds through the access the lead rules for DW-39, `OcuRushPlayer` never gains credential-store access, and a test runs `Gateway.Rest` from such a request (call-log row written, output captured, reply intact) (DW-39, DW-43)
**And** `Gateway.Refusal` sends only the methods and paths on an allowlist of the product routes the game uses (DW-43)
- DW-39, DW-43, DW-58 (ledger)

Order: 2.4 → 2.4b → 2.4c → 2.4d. Then 2.5 → 2.6 → 2.7 as before (2.5's scene needs 2.4c's issue; 2.4d's routes need 2.4c's advance). If the tracker does not take a letter suffix, the lead renumbers. Four children are within the cap of six. 2.4c needs 2.4b; 2.4d needs 2.4c and the DW-39 ruling.

**Ledger (Rule 17):**
- DW-41: addressed here (AC 2; the role, the grant and the `summary` text). The owner's U-12 diagnosis is above: REST-fixable, so letter (j) is not used.
- DW-55: addressed here (AC 4).
- DW-1, DW-9: owned by 2.4b under the split.
- DW-39, DW-43, DW-58: owned by 2.4d under the split. DW-39's measurement is above.
- If the split is not ruled, all seven stay with 2.4 and this spec covers only DW-41 and DW-55.

**Decided in-stage (small, reversible, inside this child):**
1. Issues are deleted through the documented `DELETE issues/<uid>` (measured), so no letter is needed. Analyses and options have no documented call, so they take (g). The analysis count for the fingerprint is (g) too: it is the check of that deletion, and no REST call sees an orphan.
2. A game issue is one whose `impactedObjectId` starts `OCR-`. Orphan analyses go too, so a reset that stopped part-way is finished by the next one.
3. `ClearIssues` runs after the cube rebuild: the minute task could otherwise raise a deleted issue again from a cube that still lists the row.
4. The KPI definition carries no `analysisService` until 2.5, so analysis is not started for these issues (measured).
5. No migration for a starting fingerprint without `analyses`. No installed instance holds one: the slots have no OcuRush package (Rule 21), and every test stack is built fresh.
6. `Test.GameCase` takes `Test.Reset`'s setup, rather than `Test.Issues` copying it or extending a class that has tests.
7. The test analysis is made with the documented `runissueanalysis` and an absent process name. Options cannot be made without the scene process, so AC 3's options clause is first exercised in 2.5 (see the lead items).

**For the lead's ruling (veto window):**
- **Privileges (DW-41 fix):** a new role `OcuRushKpiRead` (no resources) for `ocurushsvc`, holding SQL `SELECT` on `OcuRush_BI_Late_EventCube.Listing` only, granted by `ActivateSeason` for each KPI's cube. Recommended: accept. It is the narrowest grant that worked, and `%All`, `SC_SC_Developer` and the product role `SC_SC_KPI_Select` were not needed or not enough. Rejected alternatives:
  - letter (j) in-process, because REST can raise the issues and U-12 allows (j) only when it cannot;
  - granting to the product role `SC_SC_KPI_Select`, because that changes a shipped role.
- **Privileges (DW-39, for 2.4d; recorded here because it was measured now):**
  - (P1, recommended) a privileged routine application `OcuRushEngine` that adds a role `OcuRushEngine` (`%DB_SC:RW`, with the three SQL grants above, no credential access) around each engine call of `/ocurush/api`, the same mechanism the credential read uses. `OcuRushPlayer` stays `%DB_SC:R`.
  - (P2) widen `OcuRushPlayer` to `%DB_SC:RW` with the same SQL grants. Simpler, but every request, including file serving, could then write.
  - (P3) run the engine in a production host. This is unmeasured, and sending a message itself writes the SC database.
  
  Both P1 and P2 keep the owner's condition (no credential access).
- **AD-1 reading:** (g) also covers the analysis count, and issue deletion uses REST instead of (g)'s SQL. This follows "documented REST first" and is no amendment. Recommended: accept.
- **Public text:** the KPI's `label` and `description`, which show in the product's UI. Recommended: accept.
- **Moved test:** add to 2.5's ACs "a reset after a scene leaves none of its options (test)", since options first exist there. Recommended: accept.
- **Split:** the four blocks above (moving AC parts to siblings planned next in this epic).

**Suggested spine edits (Rule 20, the lead's):**
- Conventions, "Product defects" row: "an issue-raising KPI over one of our cubes needs the service user to hold SQL `SELECT` on that cube's listing table (the product answers 500 without it); deleting an issue through the data API leaves its analyses".
- AD-1: note on DW-41 that (j) stays unused.
- Possible product defects, for the owner to file (never filed here), with minimal reproductions written into `platform-facts.md`:
  1. With the listing `SELECT` missing, `kpiissues` answers 500 `<INVALID OREF>` instead of a privilege error.
  2. `DELETE issues/<uid>` leaves orphan analyses and options.

**Integration ACs (Rule 1):**
- AC 2: `RaiseKpiIssues` on a real instance, after the `ActivateSeason` that made the definition.
- AC 3: `Engine.Reset` consumes `Issues` deletion, and `Snapshot` consumes `AnalysisCount`, on a real instance.
- AC 1: `Installer.ActivateSeason` consumes `EnsureKpiDefinition` (install test).

**Consumed-by:**
- 2.4c: phase 2 raises through `RaiseKpiIssues` with `KpiDefinitions.ForKind`, and `SynchProductCubes` checks its rows.
- 2.5: `analysisService` `OcuRush Scene` is added to the list and applied by the update path; the options test.
- 2.6: the run check over issues.
- 2.7: `analyses` in the report.
- 3.1 and 3.3: their kinds' entries.
- 5.1: `ReloadSeason` reuses the step.

**Consumes:** `Dataset.ListRecords`/`DeleteRecord`, `Gateway.Rest`, `Cubes.BuildOwnCubes`/`RetryOnLock`, `Season.Active.Copy`, `Engine.Reset` (2.3), `Snapshot`, `ScratchCase`, `Security.EnsureRoleInSys`.

**Extend, don't copy (Rule 2):**
- `Issues` extends `Gateway`.
- `KpiDefinitions` extends `ListData`.
- `SynchAllCubes` shares `CheckEventRows` with `RebuildAllCubes`.
- `CubeTaskDouble` gains an event kind.
- `Test.GameCase` is extracted from `Test.Reset`.
- `Rest` gains an output argument rather than a sibling method.

## Verification

All commands run from `/Users/jbrandt/git/contests/contest-50/OcuRush`, each in the foreground with `timeout: 600000`. At most two `ocr-*` projects exist at once. State-changing work runs only on `ocr-2-4-dev` and the gates' own `ocr-2-4-unit` and `ocr-2-4-install`, never on the dev slot `c50-rush-a`.

**Commands:**
- (loop) `bash ci/stack.sh up 2-4 dev` -- expected: `project=ocr-2-4-dev`. After a class change, copy the file into the stack and load it with `$SYSTEM.OBJ.Load(<path>,"ck")`. After an installer change, run `down` and then `up`.
- (loop) Run one class per call, never two in one message: `Issues`, `Reset`, `Gateway`, `CubeBuild`, `Boundary`, `ServiceUser`, `SeasonActivation`, `ProductMemberMap`, `Installer`, `ResetRegistry`, `Clock`, `ContentReaders`, each under `OcuRush.Test`. Use `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-2-4-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'` -- expected: each method `passed`.
- (once) `bash ci/stack.sh down ocr-2-4-dev`. Then, each in its own call: `OCR_STORY_KEY=2-4 bash ci/gate.sh shell`, `… unit` and `… install` -- expected: `PASS` each, with the unit total equal to the declared count.
- (once) Planned mutations (Rule 19). Load each into `ocr-2-4-dev` from a scratchpad copy. The install ones are written into the repo file with a scratchpad backup and run through `… install`. Restore the file, confirm that `git status --short` and `git diff --stat` are unchanged, and record each line as `mutation:`:
  - AC 1: the KPI step skipped → `TestActivationDefinesTheKpiOfEachSceneKind` red (404) and `install-test.sh` red. `EnsureKpiDefinition` always sending PUT → the repeat assertion red.
  - AC 2: `EnsureKpiListingAccess` granting nothing → `TestAnExpiryEventRaisesOneIssue` red (HTTP 500 with the summary text). The condition changed to `[Kind].[H1].[Kind].&[supplier]` → red.
  - AC 3: `DeleteGameAnalyses` skipped → `TestResetDeletesTheGameIssuesAndAnalyses` red (`analyses` 1). The issue deletes skipped → red (`issues` 1). The orphan rule dropped → `TestResetDeletesAnOrphanAnalysis` red.
  - AC 4: `CheckEventRows` skipped for `synch` → both new `CubeBuild` tests red.
  - AC 5: the Boundary SQL pattern set back to `SC_Data` only → its new fixtures red. The grant extended to `INSERT` → `TestTheKpiRoleHoldsOnlyTheListingRead` red.
  - The `summary` fallback removed → `TestErrorTextReadsTheSummary` red.
  - AC 6: an `OnBeforeAllTests` error in `Test.Issues` → `gate.sh unit` FAIL (declared count).

**Mutations run (Rule 19, implement stage):** each applied to a scratchpad copy and loaded into `ocr-2-4-dev` (the install ones written into the repo file with a scratchpad backup), observed red, and reverted byte-identical (`shasum` of the repo file equal to the backup; `git status --short` unchanged apart from the story's own files).
- mutation: AC 1, the KPI step skipped in `ActivateSeason` (the definition deleted first) -> `Test.Issues:TestActivationDefinesTheKpiOfEachSceneKind` red (`GET kpi/definitions/OcuRushExpiry` answers 404); `gate.sh install` with the step skipped -> FAIL, "the KPI definition OcuRushExpiry reads 'kpi=error' after the install".
- mutation: AC 1, `EnsureKpiDefinition` always sending PUT (the `unchanged` branch removed) -> `TestActivationDefinesTheKpiOfEachSceneKind` red (the repeat assertion, a PUT was written).
- mutation: AC 2, `EnsureKpiListingAccess` granting nothing (the existing grant revoked) -> `TestAnExpiryEventRaisesOneIssue` red: `POST /api/SC/scbi/v1/kpiissues` answered HTTP 500 with the summary text `<INVALID OREF>ExtractDrillThroughSelect+2^SC.Core.API.KPI.KpiApiImpl.1`; the reset tests that raise an issue red too.
- mutation: AC 2, the condition changed to `[Kind].[H1].[Kind].&[supplier]` (the list loaded and the season activated, so the product held it) -> `TestAnExpiryEventRaisesOneIssue` red (no issue for the expiry row, one for the supplier row).
- mutation: AC 3, `DeleteGameAnalyses` skipped -> `TestResetDeletesTheGameIssuesAndAnalyses` red (`analyses` 1 after the reset) and `TestResetDeletesAnOrphanAnalysis` red.
- mutation: AC 3, the issue deletes in `ClearIssues` skipped -> `TestResetDeletesTheGameIssuesAndAnalyses` red (`issues` 1, the game issue still there).
- mutation: AC 3, the orphan rule dropped (only analyses of game issues deleted) -> `TestResetDeletesAnOrphanAnalysis` red (`analyses` 1).
- mutation: AC 4, `CheckEventRows` skipped in `SynchAllCubes` -> `TestASynchFailureIsReturned` and `TestASynchThatWritesNoRowFails` red.
- mutation: AC 5, the Boundary SQL pattern set back to `SC_Data.` only -> the three new fixtures (embedded SQL, `%ExecDirect` text and Python on `SC_Core_Data_Internal.IssueAnalysis`) red in `TestDetectorFlagsEveryCallForm`; the `\b` removed from the pattern -> the new not-a-schema fixture red in `TestDetectorIgnoresWhatIsNotACall`.
- mutation: AC 5, the grant extended to `SELECT, INSERT` (granted on the stack) -> `TestTheKpiRoleHoldsOnlyTheListingRead` red (`listingWrite` 1).
- mutation: `SERVICEROLES` without `OcuRushKpiRead` -> `TestInstallLeftTheServiceUser` red (the role-list assertion).
- mutation: the `summary` fallback removed from `ErrorText` -> `TestErrorTextReadsTheSummary` red ("and no message").
- mutation: `Rest` not setting `httpStatus` -> `TestRestHappyPath` red (200 expected).
- mutation: the kinds resolved after the sends instead of before (`EnsureKpis`) -> `TestTheSecondKindNeedsItsOwnDefinition` red (a call log row was sent).
- mutation: `Snapshot.Fingerprint` without `analyses` -> `Test.Reset` red (every test stops at its setup: the fingerprint is not the starting one); `Issues.AnalysisCount` renamed -> `ProductMemberMap:TestEveryMovedMemberLivesInItsConcernClass` red.
- mutation: AC 6, an `OnBeforeAllTests` error in `Test.Issues` -> `gate.sh unit` FAIL ("176 passed, 0 failed, 181 declared"; "only 176 of 181 declared Test* methods ran").
- mutation: AC 1, a drifted definition never put back (`EnsureKpiDefinition` taking the `unchanged` branch always) -> `TestActivationDefinesTheKpiOfEachSceneKind` red (`the label is back`).
- mutation: AC 3, `Issues.GAMEPREFIX` set to `OCX-` -> `TestTheIssuePrefixIsTheSnapshotPrefix` red (and `TestResetDeletesTheGameIssuesAndAnalyses` red: `analyses` 1). Both mutations ran on `ocr-2-4-dev` from scratchpad copies; the repo file's `shasum` equals its pre-mutation value.

**Shared surfaces:**
- `ServiceUser.SERVICEROLES` and the `Service user:` line (`Test.ServiceUser`, `install-test.sh`);
- the fingerprint's keys (`Test.Reset`, and every test that compares with `Starting()`);
- `ActivateSeason`'s call-log rows and steps (`Test.SeasonActivation`, `install-test.sh`'s object-POST count);
- the order of reset's steps (`Test.Reset:TestNoCallToTheProductRunsUnderTheWorldLock`);
- `Cubes` members and `ProductMemberMap`;
- the Boundary fixtures;
- the declared `Test*` count;
- `CubeTaskDouble.Arm`'s callers.

The implement stage searches the test trees and `ci/` for each of these and updates every assertion of the old shape. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-4-*`.
- `git ls-files '*.csv'` lists nothing new.

## Auto Run Result

Status: done
Blocking condition: none

**Implemented (first child of the 2.4 split):**
- The product raises an event's issue: `ActivateSeason` makes the issue-raising KPI definition of each scene kind (`Installer.EnsureKpis`, `Issues.EnsureKpiDefinition`, list in `Install.KpiDefinitions`), and `Issues.RaiseKpiIssues` sends the documented `kpiissues` call.
- DW-41 fixed within REST: role `OcuRushKpiRead` (no resources) for `ocurushsvc`, with SQL `SELECT` on the event cube's listing table only (`Security.EnsureKpiListingAccess`). Letter (j) is not used; `OcuRushPlayer` is unchanged.
- Reset deletes the game's issues (REST) and analyses and options (letter (g), `Issues.DeleteGameAnalyses`) after the event cube rebuild; the fingerprint counts `analyses`.
- DW-55: `Cubes.SynchAllCubes` checks every `synch` row through the shared `CheckEventRows`.
- `Gateway.Rest` returns `httpStatus`; `ErrorText` reads the reply's `summary`.

**Files changed:**
- Product: `Product/Issues.cls` (new), `Product/Gateway.cls`, `Product/Cubes.cls`, `Product/Security.cls`, `Product/ServiceUser.cls`.
- Install: `Install/KpiDefinitions.cls` (new), `Install/Installer.cls`.
- Engine: `Engine/Reset.cls`, `Engine/Snapshot.cls`.
- Tests: `Test/GameCase.cls` and `Test/Issues.cls` (new); `Test/Reset.cls`, `Test/Gateway.cls`, `Test/GatewayDouble.cls`, `Test/CubeBuild.cls`, `Test/CubeTaskDouble.cls`, `Test/Boundary.cls`, `Test/Clock.cls`, `Test/ServiceUser.cls`, `Test/ProductMemberMap.cls`.
- `ci/install-test.sh` (checks `kpi=1|OcuRushEventCube`), `docs/handoff/platform-facts.md` (the DW-41 diagnosis and the two possible product defects with minimal reproductions; nothing filed), this spec (all under `src/OcuRush/` as `src/OcuRush/<path>`).

**Review:** 42 findings from four layers (high 0, medium 1, low 22, false 18, maybe-false 1). Patches applied (4, all low): one game-prefix value pinned by `TestTheIssuePrefixIsTheSnapshotPrefix`; `DeleteGameAnalyses` reads the analyses before the issues; `Test.Issues` puts the KPI definition back after each test; a `ProductMemberMap` comment corrected. Deferred (2, in the frontmatter): the `ClearIssues` stop-on-error has no test (needs a failure seam), and the 1 s reset bound is shown with one issue (unverified, settled in 2.6/2.7). Every rejected finding and its reason is in the Review Triage Log. Follow-up review recommended: false (no high or medium finding was patched).

**Verification:** `gate.sh shell` PASS (33 passed); `gate.sh unit` PASS (182 passed, 0 failed, 182 declared); `gate.sh install` PASS; `Test:OcuRush.Test.Issues` passed on `ocr-2-4-dev` after the patches. Mutations are recorded in `## Verification`. All `ocr-2-4-*` stacks are removed; the dev slot was not used.

**Residual risks:** `Installer.EnsureKpis` takes a loosely typed season (Spec Change Log). A stack built before this change keeps a starting snapshot without `analyses` (no migration, as decided). Options in `DeleteGameAnalyses` are first exercised in 2.5.
