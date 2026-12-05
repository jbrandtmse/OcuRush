---
title: 'Story 2.0: Epic 1 deferred cleanup (split the product gateway by concern)'
type: 'refactor'
created: '2026-12-03'
status: 'done'
baseline_revision: 'dffa16e9e75abf05ea114498c14d7867f16599f8'
baseline_commit: 'dffa16e9e75abf05ea114498c14d7867f16599f8'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** `OcuRush.Product.Gateway` is one 1,359-line class with 58 methods and 21 parameters covering every product call of Epic 1. Story 2.4 adds AD-1 letters (a), (e), (f) and (g); in one class the letters and the letter test get hard to read (Epic 1 retro, action item 1).

**Approach:** Move the gateway's members, verbatim, into six concern classes under `OcuRush.Product.*` that each extend `OcuRush.Product.Gateway`. The gateway keeps only the REST client, the call log, the credential read and the output-capture helpers. Every caller moves to the new homes in this story. It is a pure refactor: same install output, same call log, same security setup.

## Boundaries & Constraints

**Always:**
- Each moved method keeps its name, signature, body, `[ Private ]` flag and doc-comment letter. Each parameter keeps its name and value. Doc comments change only where a reference to another method, parameter or class has to name its new home.
- The member map in the Code Map is the contract: 58 methods and 21 parameters across 7 classes, each defined exactly once.
- `ServiceCredential` stays in `OcuRush.Product.Gateway`, and so does the literal `"OcuRush.Product.Gateway:"` in `CredentialRoutine`. The privileged routine application `OcuRushCredentialRead` keeps listing only `OcuRush.Product.Gateway`.
- The three doubles keep their names and override points: `GatewayDouble` (`CUBETASK`, `PORT`), `GatewayLogDouble` (`CALLLOG`) and `GatewayNoCredential` (`CREDENTIAL`).
- `OcuRush.Test.Boundary` keeps scanning the whole `OcuRush.Product.` package, and every Product method that calls the product still names its letter.

**Never:**
- No forwarding or alias methods left on `OcuRush.Product.Gateway` for moved members, and no new behavior, step, product call, role, resource or application.
- No change to `ci/install-test.sh`, `ci/unit-test.sh`, the Dockerfile or the README. None of them names a moved member.
- No edit to `irislib/`, `irissys/`, `_bmad/`, `.claude/` or `CLAUDE.md`. The lead edits the spine's Structural Seed line (Design Notes), not this story.
- No use of the dev slot, and no other IRIS instance. Tests run on `ocr-2-0-*` throwaway stacks.

</intent-contract>

## Code Map

Line numbers are those of `src/OcuRush/Product/Gateway.cls` at the story base (1,359 lines).

- `src/OcuRush/Product/Gateway.cls` -- **stays**: params `CREDENTIAL` (40-41), `CREDENTIALROLE` (43-45), `CREDENTIALRESOURCES` (47-49), `CREDENTIALAPP` (51-53), `HOST` (55-56), `PORT` (58-59), `TIMEOUT` (61-62), `RESTPREFIX` (64-65) and `CALLLOG` (73-75); methods `CredentialResource` (944-949), `ServiceCredential` (978-1006), `Rest`, `Refusal`, `ReadReply`, `ErrorText` and `ProductMessage` (1008-1146), `SecretIn`, `Contains`, `SearchControl` and `CredentialReadProbe` (1228-1262), and `CaptureStart` and `CaptureStop` (1337-1357). That is 9 parameters and 13 methods. The class comment is rewritten: the `OcuRush.Product` package is the gateway (AD-1), and this class is its REST client, call log and credential read, which every concern class extends.
- **New** `src/OcuRush/Product/Dataset.cls` (`Extends OcuRush.Product.Gateway`) -- letter (c), the dataset load: param `LOADER` (8-9); `LoadKit` and `KitTableCounts` (77-127).
- **New** `src/OcuRush/Product/Cubes.cls` (`Extends OcuRush.Product.Gateway`) -- letters (c) and (d): params `CUBETASK` (11-12) and `LOCKERROR` (14-15); `BuildProductCubes`, `RebuildAllCubes`, `LastCubeEventId`, `LatestCubeBuild`, `RetryOnLock`, `BuildOwnCubes` and `BuildOwnCube` (129-285).
- **New** `src/OcuRush/Product/DataModel.cls` (`Extends OcuRush.Product.Gateway`) -- the data model API over `Rest` (no in-process call, so no letter): params `MODELPATH` (67-68) and `PRODUCTATTRIBUTES` (70-71); `CustomObjectPlan`, `ProductAttribute`, `AttributeText` and `EnsureCustomObjects` (287-449).
- **New** `src/OcuRush/Product/Production.cls` (`Extends OcuRush.Product.Gateway`) -- letter (h): param `PRODUCTION` (17-18); methods at 451-608 (`EnsureProductionItems`, `ProductionItems`, `RestartProduction`, `ProductionStartedAt`, `WorkflowRoleExists`, `FindItem` and `SetItemSetting`) and 819-860 (`DriftQueueAnalysisInterval` and `HostJobs`).
- **New** `src/OcuRush/Product/Security.cls` (`Extends OcuRush.Product.Gateway`) -- letter (i), roles, web applications and the BI flag: params `APPNAMESPACE` (20-21), `BIAPP` (23-24), `PLAYERROLE` (26-27) and `PLAYERRESOURCES` (29-31); methods at 610-817 (`EnableProductBI` through `DriftProductBI`), `ModifyInSys` (862-885), `AccountFingerprint` (1192-1226) and `DeleteTestApplication` (1317-1335). That is 15 methods.
- **New** `src/OcuRush/Product/ServiceUser.cls` (`Extends OcuRush.Product.Security`) -- letter (i), the service user and its credential's storage and access: params `SERVICEUSER` (33-34) and `SERVICEROLES` (36-38); methods `EnsureServiceUser` and `EnsureCredentialAccess` (887-933), `CredentialRoutine` (935-942), `EnsureUserInSys` (951-976), `ServiceUserState` (1148-1190), and `DriftServiceUser`, `DriftCredentialAccess` and `CredentialAccessState` (1264-1315). It uses `EnsureRoleInSys`, `EnsureApplicationInSys` and `ModifyInSys`, which are private methods inherited from Security, and calls `ServiceCredential`, a private method inherited from Gateway. `EnsureServiceUser`'s doc says the routine application lists `OcuRush.Product.Gateway`, the class that holds `ServiceCredential`, not "this class".
- `src/OcuRush/Install/Installer.cls` -- callers at lines 135-138 (ServiceUser), 145 (Security), 158 (DataModel), 200 (Cubes), 214 (Production), 229-234 (Security), 292 (Dataset) and 304 (Cubes), plus the `<method>` references in its doc comments. The `Install: loaded and compiled N classes` line goes from 30 to 36 by itself, because `ClassFiles` walks the tree.
- `src/OcuRush/Install/Kit.cls` -- `KitTableCounts` (lines 184, 198 and 213) moves to Dataset.
- Doc references to update (comments only): `src/OcuRush/Install/CustomObjects.cls:6` (DataModel) and `src/OcuRush/Install/ProductionItems.cls:7` (Production), and `src/OcuRush/BI/Late/{EventCube,HumidityCube,LedgerCube}.cls` (`BuildOwnCubes`, Cubes).
- No change: `src/OcuRush/Store/CallLog.cls`, `src/OcuRush/Test/CallLogDouble.cls`, `src/OcuRush/Test/NeedleSearch.cls`, `src/OcuRush/Test/PlayerProbe.cls` and `src/OcuRush/Test/GatewayLogDouble.cls`, `src/OcuRush/Test/GatewayNoCredential.cls` -- they name only `Rest`, `SecretIn` or `CredentialReadProbe`, which stay in Gateway.
- `src/OcuRush/Test/GatewayDouble.cls` -- becomes `Extends (OcuRush.Product.Cubes, OcuRush.Product.DataModel)` and keeps `CUBETASK` and `PORT`. Its users: `CubeBuild` (`RebuildAllCubes`, `RetryOnLock`), `CustomObjects:TestUnreachableProductIsAnError` (`EnsureCustomObjects`) and `Gateway` (`Rest`). `GatewayLogDouble` and `GatewayNoCredential` are unchanged: `Rest` and `SecretIn` stay in Gateway.
- `src/OcuRush/Test/CubeTaskDouble.cls` (its doc names `OcuRush.Product.Cubes.CUBETASK`) and `src/OcuRush/Test/SynchDouble.cls` (`LatestCubeBuild` calls at lines 36 and 47, plus its doc) -- their references point at Cubes.
- Test callers, by the tally of `##class(OcuRush.Product.Gateway).<member>` plus string class names used with `$ClassMethod`, `CallText` or `CallCaptured`:
  - `Test/Kit.cls`: 191 and 204 hold the strings `"OcuRush.Product.Gateway"` with LoadKit and with BuildProductCubes; 313-385.
  - `Test/CubeBuild.cls`: 45-70 and 105.
  - `Test/CustomCubes.cls`: 20, 48 and 77.
  - `Test/CustomObjects.cls`: 34, 74-77, 235-292, 349-376, 399-432 and 444. These lines also hold `#MODELPATH`, which goes to DataModel.
  - `Test/Production.cls`: every member goes to Production.
  - `Test/ServiceUser.cls`: `#SERVICEROLES` and the ServiceUser methods go to ServiceUser; `#PLAYERROLE`, `#PLAYERRESOURCES`, `RoleResources`, `WebApplication`, `EnsureWebApplication`, `AccountFingerprint` and `DeleteTestApplication` go to Security. These stay: `#CREDENTIAL`, `#CREDENTIALROLE`, `#HOST`, `#PORT`, `Rest`, `SecretIn`, `SearchControl`, the `searcher` defaults, and the `"OcuRush.Product.Gateway"` routine check at line 119.
  - `Test/WebApps.cls`: every member goes to Security.
  - `Test/Gateway.cls`: only `ServiceUserState` (line 24) moves, to ServiceUser.
- `src/OcuRush/Test/Boundary.cls` -- `PRODUCTPACKAGE` is already `OcuRush.Product.`, so the scan is package-wide as written. `TestOnlyTheCredentialReadAddsARole` still expects exactly `OcuRush.Product.Gateway:ServiceCredential`. Changes: the class comment says "the classes of the OcuRush.Product package (the gateway)"; the `callers` fixture at line 95 names `OcuRush.Product.Production`; fixtures are added (Tasks).
- `ci/install-test.sh` -- no change. It calls `OcuRush.Test.ServiceUser.LogHoldsPassword`, whose default searcher `SecretIn` stays in Gateway, and `OcuRush.Test.Production.WorkflowRoleInstalled`, which this story updates.

## Tasks & Acceptance

**Execution:**
- Before any edit, record the baselines (Verification, the two "before" commands) -- AC 4's comparison needs measurements of the untouched tree.
- `src/OcuRush/Product/{Dataset,Cubes,DataModel,Production,Security,ServiceUser}.cls` -- create each one with its Code Map members, copied verbatim and in their current order -- this is the split.
- `src/OcuRush/Product/Gateway.cls` -- delete the moved members, keep the 13 methods and 9 parameters, and rewrite the class comment -- the gateway keeps only REST and the credential read.
- `src/OcuRush/Install/Installer.cls`, `src/OcuRush/Install/Kit.cls` and the doc-only files in the Code Map -- point each call and `<method>` or `<parameter>` reference at its new class -- these are the production callers.
- `src/OcuRush/Test/{GatewayDouble,CubeTaskDouble,SynchDouble,Kit,CubeBuild,CustomCubes,CustomObjects,Production,ServiceUser,WebApps,Gateway}.cls` -- update the superclasses, calls, string class names and `#PARAM` references as the Code Map lists them -- these are the test callers and doubles.
- `src/OcuRush/Test/Boundary.cls` -- edit the class comment and the line-95 fixture, and add fixtures that pin the package-wide rule on a non-Gateway class: under `rules`, `OcuRush.Product.Production` `Plain` ("Reads a thing.", `Do ##class(Ens.Director).Z()`, 1 finding) and `Lettered` ("Exception (h), the items.", same source, 0 findings); under `callers`, `OcuRush.Product.Security` `Other` calling `##class(OcuRush.Product.Production).HostJobs("a")` with names `["HostJobs"]`, 1 finding. No new `Test*` method -- the letter test covers the split classes.

**Acceptance Criteria:**
- AC 1: Given the story's tree compiled on `ocr-2-0-dev`, when the dictionary is read for `OcuRush.Product.*`, then exactly 7 classes define 58 methods and 21 parameters, each name once. Gateway's own members are exactly the 13 methods and 9 parameters in the Code Map, and each concern class subclasses `OcuRush.Product.Gateway`.
- AC 2: Given the split tree, when `OcuRush.Test.Boundary` runs, then every test passes: there are no findings over the whole tree, the only role adder is `OcuRush.Product.Gateway:ServiceCredential`, and the new fixtures behave as written. And when the letter is taken out of the doc comment of a moved, lettered method (for example `OcuRush.Product.Production.EnsureProductionItems`), then `TestRealTreeHasNoFindings` fails with a finding that names `OcuRush.Product.Production:EnsureProductionItems`.
- AC 3: Given every caller and double, when the stale-home check runs, then it prints nothing. And when each touched test class runs on its own, then it passes. This shows the double overrides still apply: `PORT` in `Rest` and `EnsureCustomObjects`, `CUBETASK` in `RebuildAllCubes`, `CALLLOG` and `CREDENTIAL` in `Rest` and `SecretIn`.
- AC 4 (Integration AC): Given the gate's install output and a fresh install's call-log rows recorded on the untouched tree, and the consumer `OcuRush.Install.Installer.Run` calling the new homes, when the gate's install suite runs on the story's tree and the two outputs are diffed after normalization, then the only difference is `Install: loaded and compiled 30 classes` becoming `36 classes`. The call-log rows that a fresh install writes (method, path and status, in order) are identical before and after. The gate suites `shell`, `unit` (total = declared) and `install` each PASS.
- AC 5: Given an installed stack, when `OcuRush.Test.ServiceUser` runs, then the security setup is unchanged. `OcuRushCredentialRead` lists only `OcuRush.Product.Gateway`, and its role holds exactly `%DB_SCSECONDARY:R`. The credential read under the unauthenticated probe application still succeeds, and the process has the same roles after it as before.

### Review Findings

Code review 2026-12-03 (layers: blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor; 20 raw findings). Moved members were compared member by member against `dffa16e:src/OcuRush/Product/Gateway.cls`: the 58 signatures and bodies are byte-identical, and only the two allowed doc lines changed (`Rest`, `EnsureServiceUser`).

- [x] [Review][Patch] AC 4's recorded evidence predates QA's `ProductMemberMap`: the reviewed tree prints `loaded and compiled 37 classes`, and the recorded `unit`/`install` gate runs are of the pre-QA tree (medium) [src/OcuRush/Test/ProductMemberMap.cls] -- fixed: `shell`, `unit` (110 of 110 declared) and `install` re-run on the final tree, PASS; the only install-output difference is 30 -> 37 classes, the 37th being the test class (Verification).
- [x] [Review][Patch] AC 4 (Integration AC) has no `mutation:` line (low, Rule 19) [src/OcuRush/Install/Installer.cls:214] -- fixed: mutation demonstrated on `ocr-2-0-cr` and recorded in Verification. A standing in-order call-log check is `by-design`: AC 4 is a before/after comparison, and `ci/install-test.sh` is on the Never list.
- [x] [Review][Patch] `TestTheGatewayKeepsOnlyItsOwnMembers`: `tCount > 1` cannot fail once `OnBeforeAllTests` has passed (it needs `ServiceUser`, so `Security` and `Gateway` exist too) (low) [src/OcuRush/Test/Gateway.cls:278] -- fixed: `tCount >= 7`, which still lets a later story add a class.
- [x] [Review][Patch] `ProductMemberMap`: the 45 and 12 totals check the test's own list, not the classes, but their messages read as AC 1 coverage (low) [src/OcuRush/Test/ProductMemberMap.cls:66] -- fixed: the doc comment and messages now say these check the map itself.
- [x] [Review][Patch] `ProductMemberMap`: a legacy line-form `Else` depends on `$TEST` from the line above (low) [src/OcuRush/Test/ProductMemberMap.cls:61] -- fixed: block `If { } Else { }`.
- [x] [Review][Patch] `Boundary`: every test-support letter fixture uses `OcuRush.Product.Gateway`, although the split moved the test-support methods to `Production`, `Security` and `ServiceUser`; narrowing the marker branch to Gateway would stay green (low) [src/OcuRush/Test/Boundary.cls:93] -- fixed: fixture `test support of another Product class with (c)` on `OcuRush.Product.Security` (1 finding); mutation recorded in Verification.
- [x] [Review][Patch] DW-39 and DW-43 do not record what this story measured (a `Rest` call under the player probe application signs in, then fails on the call-log write with `<PROTECT>`) (low) [_bmad-output/implementation-artifacts/deferred-work.md] -- fixed: `occurrence` trailers with the measurement, written through `ledger.sh`.
- [x] [Review][Patch] The AD-13 inheritance measurement (inherited `ServiceCredential` elevates, a subclass copy is refused) is not in the platform handoff that later stories read first (low) [docs/handoff/platform-facts.md:18] -- fixed: one bullet of measured facts. The incomplete residual-risk sentence in Auto Run Result (it leaves out parameter overrides) is a spec edit and is rejected; the no-name-twice check covers overrides inside the package.

Rejected:
- `false` Edge+Blind: `ProductMemberMap.cls` is untracked -- the lead commits QA's tests; review and QA stages may not commit.
- `false` Edge: `$ClassMethod(tClass, "%IsA", ...)` throws for an uncompiled Product class -- a class that does not compile fails the install first, and a throw is a loud test error, not a false pass.
- `false` Edge: `SuperOf` compares the whole `Super` string, so a second superclass goes red -- that red is the intended pin of the Code Map's hierarchy.
- `low` `by-design` Edge+Auditor: `RetryOnLock`'s give-up text now names `OcuRush.Product.Cubes` at both call sites (`RebuildAllCubes` and `BuildOwnCube`), and Design Note 5 names only the first -- the bodies must stay verbatim, the text follows `$CLASSNAME()` exactly as Note 5 accepts, it shows only on a cube locked on every attempt, and no test pins either text. Completing Note 5 is a spec edit.
- `low` Verification-gap: the new Production `Plain` fixture counts findings only, so it cannot tell "no letter" from "outside the package" -- the `Lettered` fixture goes red under that narrowing (recorded mutation); a text check would add a branch for no new signal.
- `low` Verification-gap: no fixture exercises the test-package scoping in `TreeFindings` for callers -- pre-existing (the Gateway "inside its own class" fixture shares it), and a fix needs a tree-level fixture class.
- `low` Verification-gap: `ProductMemberMap`'s superclass check adds little beyond the compile for `ServiceUser` -- redundant, not wrong; the `Security` check carries its own signal.
- `false` Blind: the DataModel `Rest` probe accepts OK or the call-log failure, so it pins neither -- it fails on any sign-in or elevation failure (the call-log text exists only after HTTP success); asserting the call-log failure would make the test's green depend on DW-39's defect (Rule 19).
- `low` Blind: `epic-2-context.md` line 32 still says "a single large `Product.Gateway`" -- the context (`392900a`) predates the spine Seed edit (`121764c`), so the lead's Rule 20 pre-warm regenerates it before the next plan spawn; editing the cache here would hide that staleness. Flagged to the lead.
- Blind+Auditor: the Code Map lists `PlayerProbe.cls` under "No change" and the Spec Change Log is empty -- spec edits; lead ruling U-15 required the probe routes, and the earlier triage log records it.
- Blind: the Verification sentence "the unit total ... is unchanged" is stale -- spec edit; the unit gate compares total with declared.
- `low` Blind: the dictionary pin is split between `Test.Gateway` (which needs an install) and `ProductMemberMap` -- every gate runs on an installed stack (AD-12), and each class pins a different half; merging them is a restructure, not a correction.

## Spec Change Log

## Review Triage Log

### 2026-12-03 — Review pass
- verdicts: 17 findings — high 0, medium 1, low 15, false 1, maybe-false 0
- findings:
  - `[low]` `[reject]` Blind: spec says no test added for AC 1, 4, 5 although a test was added — fix edits the spec; the Verification line was corrected in the same pass as a tracking edit.
  - `[low]` `[reject]` Blind: spec records no results for the dictionary, install diff and gates — fix edits the spec; the results are in Auto Run Result.
  - `[medium]` `[patch]` Blind and Verification-gap, same root cause: the member map (13 and 9 on Gateway, no name defined twice, every class extends Gateway) is pinned only by one-off commands, so a forwarder or a duplicate would stay green — added `OcuRush.Test.Gateway:TestTheGatewayKeepsOnlyItsOwnMembers` with a `mutation:` line (red, reverted).
  - `[false]` `[reject]` Blind: `ServiceUser` extends `Security`, contradicting AC 1 — the Code Map specifies it, and `Security` extends Gateway; the new test asserts every class `IsA` Gateway.
  - `[low]` `[defer]` Blind: the new probe test accepts "worked but its call log row was not written" and the player role cannot write the call log — pre-existing product behavior, deferred (owner DW-39, Story 2.4).
  - `[low]` `[reject]` Blind: `ProbeAnswer` does not guard a failed request — a failed request still fails the test loudly; a guard adds a branch for no reachable gain.
  - `[low]` `[patch]` Blind: the `Test.CustomObjects` header claims every product call goes through DataModel — header reworded to name DataModel and Cubes. The Gateway header listing the concern classes is by design (Code Map); the Cubes letters were moved verbatim by rule.
  - `[low]` `[reject]` Edge: `ProbeAnswer` guard (same as above).
  - `[low]` `[reject]` Edge: `RestViaDataModel` has no Try/Catch — a throw gives HTTP 500 and the test fails; test-only probe.
  - `[low]` `[reject]` Edge: `<parameter>` tag in the `Rest` doc names a class-qualified parameter — cosmetic, and the spec requires the reference to name its new home.
  - `[low]` `[reject]` Edge: new probe routes and test are not in the Tasks list — the lead ruling in Design Notes requires them.
  - `[low]` `[patch]` Verification-gap: the new Boundary fixtures and AC 1 have no `mutation:` line — lines written after demonstrating both (see Verification); closed in-pass per Rule 19.
  - `[low]` `[reject]` Verification-gap: other double halves, AC 4 and AC 5 have no mutation line — one demonstrated mutation per AC is the bar and AC 3 has one; AC 4 and AC 5 are pinned by the diffs and existing assertions.
  - `[low]` `[reject]` Verification-gap: the probe test depends on installed state and has no readiness wait — same as the existing tests of the class.
  - `[low]` `[reject]` Verification-gap: `Install.Kit.Report` has no unit test — covered by the install gate's output diff (AC 4).
  - `[low]` `[reject]` Verification-gap: the "unit total unchanged" sentence is stale — spec edit; the unit gate compares total with declared and passed.
  - `[low]` `[reject]` Intent-alignment: R1 has no committed test — resolved by the member-map patch above; R4 and R5 divergences are descriptive and match the Code Map and the lead ruling.

## Design Notes

**Governing ADs:** AD-1 (`OcuRush.Product.*` is the gateway; one lettered method per in-process call); AD-13 (the credential read and its privileged routine application are unchanged); AD-15 (`LoadClasses` compiles every file under `src/OcuRush/`, so new files need no installer step); AD-12 (tests run on throwaway stacks).

**Integration ACs and linkage (Rules 1 and 2):** AC 4 is the Integration AC: the consumer is `Installer.Run`, the observable is the install output plus the call log. Consumed-by:
- 2.2: `Dataset` for the season's product load and counts (c), and `Cubes` for the rebuild after activation.
- 2.3: reset's product deletions (g), placed in a concern class or a new class that extends Gateway.
- 2.4: letters (a), (e), (f) and (g), each placed in the matching concern class or a new class that extends Gateway. DW-39 tests `Rest` under an `OcuRushPlayer` request.
- 2.5: `Production`, for the production-item convergence (DW-44).

Consumes: the existing `OcuRush.Product.Gateway` (Story 1.3) as the base class. Extend, don't copy: each new class extends Gateway (and ServiceUser extends Security), so `CaptureStart`/`CaptureStop`, `Rest`, the in-%SYS helpers and the shared parameters are inherited, never copied.

**Lead rulings (2026-12-03, unattended):**
- Spine Structural Seed: the `Product/` line now names the concern classes, as planned (Rule 20 light path; no AD change).
- Credential read through inheritance (veto window, inbox U-15): accepted, with one added check. The concern classes inherit the private `ServiceCredential`; the grant, the role and `New $ROLES` are unchanged. Because the privileged application `OcuRushCredentialRead` lists only the routine of `OcuRush.Product.Gateway`, the implement stage MUST measure, on a throwaway stack under the player probe application, that a REST call reached through a concern subclass (for example `DataModel`) still reads the credential and drops the role afterwards — extend the existing probe test in `OcuRush.Test.ServiceUser` with that one subclass case and a `mutation:` line. If it does not elevate (inherited code compiled into the subclass routine), HALT as an intent gap with the measurement; never add the subclass routines to the privileged application without a ruling.

**Decided in-stage:**
1. Concern boundaries and names follow the retro: Dataset (c), Cubes (c, d), DataModel (custom objects over REST), Production (h), Security (i), ServiceUser (i). No class is named after a test-support method, because `Boundary.CallerFindings` matches `.Name`. The full class name `OcuRush.Product.Production` cannot collide with the `OcuRush.Production` package.
2. Gateway keeps `ServiceCredential` and the credential test probes, so the routine entry, `RoleAdders` and `CheckCredentialAccess` stay as they are. Moving the read would change the privileged application's `Routines` list.
3. Parameters move with the only concern that uses them. The credential and REST parameters stay in Gateway, where `ServiceCredential`, `Rest` and the `CREDENTIAL`, `PORT` and `CALLLOG` overrides need them.
4. `GatewayDouble` uses multiple inheritance, which keeps its name and both override points. Cubes and DataModel share only Gateway's members, so nothing conflicts (inference). Fallback, if it does not compile: `OcuRush.Test.CubesDouble Extends OcuRush.Product.Cubes` takes `CUBETASK`, `GatewayDouble Extends OcuRush.Product.DataModel` keeps `PORT`, and `CubeBuild` names the new double.
5. One text changes, by design. The give-up text of `RetryOnLock` names `$CLASSNAME()`, so a cube locked on every attempt reads `OcuRush.Product.Cubes:RebuildAllCubes` where it read `OcuRush.Product.Gateway:...`. No test or gate pins the old name. Installs that succeed never show the text.
6. The before/after comparison uses the gate's install output with `elapsed=`, the web port and the stack name normalized, plus a dump of the call log taken from fresh dev stacks.

**For the lead's ruling (veto window, security posture):** the concern classes extend Gateway, so `ServiceCredential` (private) becomes callable from six more classes of the same package. Today only Gateway's own methods and the test doubles can call it. The grant itself does not change: same routine entry, same role, and `New $ROLES` on every path. AD-1 and AD-13 already treat the whole package as "the gateway". Recommended: accept. The alternative is an abstract base class without the credential read for Dataset, Cubes, Production and Security, with only DataModel and ServiceUser extending Gateway. It is safer, and it needs a base class plus multiple inheritance for ServiceUser. (Inference: an inherited method runs in Gateway's routine unless a subclass overrides a parameter it uses, so a player request that reaches `Rest` through a concern class still elevates. This story has no such caller. 2.4's DW-39 measures it.)

**For the lead (spine Seed edit, Rule 20 Conventions/Seed path, not an AD change):** in `## Structural Seed`, replace `    Product/      # Gateway` with `    Product/      # Gateway (REST client, call log, credential read) and the concern classes that extend it: Dataset, Cubes, DataModel, Production, Security, ServiceUser`. `tests/ci/repo.test.sh` greps no Seed text.

## Verification

All commands run from `/Users/jbrandt/git/contests/contest-50/OcuRush`. `S` is the session scratchpad, and its files have fixed names and are never removed (Rule 22). Each call passes `timeout: 600000`, and at most two `ocr-*` projects exist at once.

**Commands:**
- (once, before any edit) `OCR_STORY_KEY=2-0-before bash ci/gate.sh install > "$S/install-before.txt" 2>&1` -- expected: `PASS install`.
- (once, before any edit) `bash ci/stack.sh up 2-0-before dev`, then the call-log dump below with `-p ocr-2-0-before-dev` into `"$S/calllog-before.txt"`, then `bash ci/stack.sh down ocr-2-0-before-dev`.
  - Call-log dump: `printf '%s\n' 'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT Method,Path,Status FROM OcuRush_Store.CallLog ORDER BY ID") While rs.%Next() { Write "call ",rs.Method," ",rs.Path," ",rs.Status,! }' 'Halt' | docker compose -f docker-compose.yml -p <project> exec -T iris iris session IRIS -U SC 2>&1 | grep '^call '`.
- (loop) `bash ci/stack.sh up 2-0 dev` -- the stack of the current tree. After a code change, run `bash ci/stack.sh down ocr-2-0-dev` and then `up` again. Right after the final `up`, before any test, take the call-log dump into `"$S/calllog-after.txt"`; `diff "$S/calllog-before.txt" "$S/calllog-after.txt"` -- expected: no output, and the before file is not empty.
- (loop) One class per call, never two in one message:
  - Classes, in turn: `Boundary`, `Gateway`, `Kit`, `CubeBuild`, `CustomObjects`, `CustomCubes`, `Production`, `ServiceUser`, `WebApps`, `Installer`, each under `OcuRush.Test`.
  - Command: `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-2-0-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'`.
  - Expected: each class and method `passed`.
- (once) Dictionary check on `ocr-2-0-dev` -- expected (AC 1): 58 own methods and 21 own parameters across the 7 `OcuRush.Product.%` classes, and the totals without `GROUP BY` give `COUNT(DISTINCT Name)` = `COUNT(*)` (58 and 21), so no name is defined twice; Gateway has 13 methods and 9 parameters.
  - Run as SQL through the same `iris session`.
  - Queries: `SELECT parent, COUNT(*), COUNT(DISTINCT Name) FROM %Dictionary.MethodDefinition WHERE parent %STARTSWITH 'OcuRush.Product.' GROUP BY parent`, and the same query on `%Dictionary.ParameterDefinition`.
- (once) The stale-home check -- expected: no output.
  - Command: `git grep -nE 'Product\.Gateway(\)\.#?|\.|", ")(LOADER|CUBETASK|LOCKERROR|MODELPATH|PRODUCTATTRIBUTES|PRODUCTION|APPNAMESPACE|BIAPP|PLAYERROLE|PLAYERRESOURCES|SERVICEUSER|SERVICEROLES|LoadKit|KitTableCounts|BuildProductCubes|RebuildAllCubes|LastCubeEventId|LatestCubeBuild|RetryOnLock|BuildOwnCubes|BuildOwnCube|CustomObjectPlan|ProductAttribute|AttributeText|EnsureCustomObjects|EnsureProductionItems|ProductionItems|RestartProduction|ProductionStartedAt|WorkflowRoleExists|FindItem|SetItemSetting|DriftQueueAnalysisInterval|HostJobs|EnableProductBI|PlayerRoleDiffers|RoleDiffers|EnsureRoleInSys|EnsureApplicationInSys|EnsurePlayerRole|EnsureWebApplication|WebApplication|RoleResources|DriftWebApplication|DriftPlayerRole|DriftProductBI|ModifyInSys|AccountFingerprint|DeleteTestApplication|EnsureServiceUser|EnsureCredentialAccess|CredentialRoutine|EnsureUserInSys|ServiceUserState|DriftServiceUser|DriftCredentialAccess|CredentialAccessState)([^A-Za-z0-9]|$)' -- src ci tests docs README.md`.
- (once) `bash ci/stack.sh down ocr-2-0-dev`, then the gate suites, each in its own call:
  - `OCR_STORY_KEY=2-0 bash ci/gate.sh shell`
  - `OCR_STORY_KEY=2-0 bash ci/gate.sh unit` -- the unit total equals the declared count, which is unchanged.
  - `OCR_STORY_KEY=2-0 bash ci/gate.sh install > "$S/install-after.txt" 2>&1`
  - Expected: each prints `PASS`.
- (once) The install comparison (AC 4):
  - Command: `N='s/elapsed=[0-9]+/elapsed=N/g; s/127\.0\.0\.1:[0-9]+/127.0.0.1:PORT/g; s/ocr-2-0(-before)?-/ocr-KEY-/g'; diff <(sed -E "$N" "$S/install-before.txt") <(sed -E "$N" "$S/install-after.txt")`.
  - Expected: only `Install: loaded and compiled 30 classes` becoming `36 classes`.
  - Any other line is a behavior change, to be fixed, or a Docker progress line shown to be environment-only and recorded here.
- (once) Planned mutations (Rule 19). For each one: apply it, see the named test go red, revert, and confirm with `git status --short` that the tree is byte-identical. Record each as `mutation:`.
  - AC 2: delete `(h)` from `OcuRush.Product.Production.EnsureProductionItems`'s doc → `Boundary:TestRealTreeHasNoFindings` red, naming `OcuRush.Product.Production:EnsureProductionItems`.
  - AC 3, the doubles: `GatewayDouble` `Extends OcuRush.Product.Cubes` only → `CustomObjects:TestUnreachableProductIsAnError` red.
  - AC 3, the callers: `Install.Kit.CheckCounts` back on `##class(OcuRush.Product.Gateway).KitTableCounts` → the stale-home check lists it, and `Kit:TestCheckCountsAtTheManifest` is red.
  - AC 1 is pinned by the dictionary check and by `Gateway:TestTheGatewayKeepsOnlyItsOwnMembers`. AC 4 and AC 5 are pinned by the diffs and the `ServiceUser` assertions, including the subclass case below.
  - mutation: deleted `(h)` from the doc of `OcuRush.Product.Production.EnsureProductionItems` -> `Boundary:TestRealTreeHasNoFindings` red, finding `OcuRush.Product.Production:EnsureProductionItems reaches into the product ... names no exception letter`; reverted, tree byte-identical.
  - mutation: `OcuRush.Test.GatewayDouble` `Extends OcuRush.Product.Cubes` only -> `CustomObjects:TestUnreachableProductIsAnError` red (`<METHOD DOES NOT EXIST> *EnsureCustomObjects,OcuRush.Test.GatewayDouble`); reverted, tree byte-identical.
  - mutation: `OcuRush.Install.Kit.CheckCounts` calling `OcuRush.Product.Gateway.KitTableCounts` -> the stale-home check lists `Kit.cls:198`, and `Kit:TestCheckCountsAtTheManifest` and `Kit:TestCheckCountsOneRaised` red; reverted, tree byte-identical.
  - mutation (the added subclass case, `ServiceUser:TestRequestThroughAConcernClassReadsTheCredentialForOneRead`): a copy of `ServiceCredential` added to `OcuRush.Product.DataModel` (its own routine is not on the privileged application's list) -> that test red twice (`Routine OcuRush.Product.DataModel.1 ... is not authorized to add roles for application OcuRushCredentialRead`), while `TestUnauthenticatedRequestReadsTheCredentialForOneRead` stays green; reverted, tree byte-identical.
  - mutation (`Gateway:TestTheGatewayKeepsOnlyItsOwnMembers`, AC 1): `ClassMethod CaptureStop()` added to `OcuRush.Product.DataModel` (a name Gateway also defines) -> `no Method name is defined by two classes of the package` red; the mutated class was loaded into the throwaway stack only, the working tree was never changed, and the original class was loaded back.
  - mutation (`Boundary` fixtures, AC 2): the letter rule's package test narrowed to `class = "OcuRush.Product.Gateway"` -> the `Lettered` fixture of `OcuRush.Product.Production` red (and `TestRealTreeHasNoFindings`); `CallerFindings` returning early for Product classes other than Gateway -> only the `OcuRush.Product.Security` callers fixture red. Both loaded into the throwaway stack only; the working tree was never changed.
  - Measurement (subclass credential read, unmutated tree): under the player probe application, the credential read through `OcuRush.Product.DataModel` elevates (read, roles after = roles before, no read access after), and a `Rest` call through `DataModel` signs in and reaches the product. The inherited `ServiceCredential` runs in the Gateway routine. The request's role cannot write the call log, so that call answers OK or "worked but its call log row was not written"; the test accepts exactly those two.

  - (QA) `src/OcuRush/Test/ProductMemberMap.cls` (new; reads only the class dictionary): `TestEveryMovedMemberLivesInItsConcernClass` pins each of the 45 moved methods and 12 moved parameters to the class the Code Map names, and `TestTheConcernClassesExtendTheClassesTheCodeMapNames` pins the superclasses (`ServiceUser` extends `Security`, the other five extend `Gateway`). Closes the AC 1 gap that `Gateway:TestTheGatewayKeepsOnlyItsOwnMembers` leaves: a member dropped from the split or put in a neighboring class.
  - mutation (QA, AC 1): `KitTableCounts` renamed in `OcuRush.Product.Dataset` -> `ProductMemberMap:TestEveryMovedMemberLivesInItsConcernClass` red (`Dataset defines every method the Code Map gives it`); loaded into the throwaway stack `ocr-2-0-qa-dev` only, the working tree was never changed, and the original class was loaded back (test green again).
  - mutation (QA, AC 1): `OcuRush.Product.ServiceUser` `Extends OcuRush.Product.Gateway` instead of `Security` -> `ProductMemberMap:TestTheConcernClassesExtendTheClassesTheCodeMapNames` red (`ServiceUser extends OcuRush.Product.Security`); loaded into the throwaway stack only, working tree never changed.
  - mutation (code review, AC 4, the consumer `Installer.Run`): `StepProduction` calling `##class(OcuRush.Product.Gateway).EnsureProductionItems` -> `Installer.Run("/opt/ocurush/","test")` stopped with `<METHOD DOES NOT EXIST> ... StepProduction+1^OcuRush.Install.Installer.1 EnsureProductionItems,OcuRush.Product.Gateway`; the mutated copy was loaded into the throwaway stack `ocr-2-0-cr` only, the original class was loaded back, and the next `Run` printed `Install: done`; working tree never changed.
  - mutation (code review, AC 2, the added fixture `test support of another Product class with (c)` on `OcuRush.Product.Security`): `MethodFindings`'s test-support branch narrowed to `class = "OcuRush.Product.Gateway"` -> `Boundary:TestLetterRules` red on that fixture only (`[]` where 1 finding was expected), while `TestRealTreeHasNoFindings` stayed green; loaded into `ocr-2-0-cr` only, the patched class was loaded back.
  - (code review, AC 4 on the final tree, with QA's class and the review patches) `OCR_STORY_KEY=2-0-cr bash ci/gate.sh shell` PASS (33 of 33), `... unit` PASS (`110 passed, 0 failed, 110 declared`), `... install` PASS. The normalized diff of `install-before.txt` against the final install output shows exactly one line: `Install: loaded and compiled 30 classes` became `37 classes`. The 37th class is the test class `OcuRush.Test.ProductMemberMap`, because `Installer.ClassFiles` also loads `src/OcuRush/Test/`. All 11 test classes also passed one at a time on `ocr-2-0-cr`, before and after the review patches.

**Shared surfaces:**
- the member list of `OcuRush.Product.*`, and every test that names a member (all updated here);
- the `Install: loaded and compiled N classes` count (no test asserts it);
- the `rules` and `callers` fixtures of `Boundary`;
- the call log of the unit and dev stacks (each test removes its rows).

Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-0-*`.

## Auto Run Result

Status: done
Blocking condition: none

Summary: `OcuRush.Product.Gateway` is split by concern. Gateway keeps 13 methods and 9 parameters (REST client, call log, credential read, output capture). Six new classes carry the other 45 methods and 12 parameters, copied verbatim: `Dataset`, `Cubes`, `DataModel`, `Production`, `Security` and `ServiceUser` (which extends `Security`). Every caller, double and doc reference points at the new homes. A line-level comparison showed only class headers and the allowed doc references changed.

Files changed: `src/OcuRush/Product/{Gateway,Dataset,Cubes,DataModel,Production,Security,ServiceUser}.cls` (the split); `src/OcuRush/Install/{Installer,Kit,CustomObjects,ProductionItems}.cls` and `src/OcuRush/BI/Late/{EventCube,HumidityCube,LedgerCube}.cls` (callers and doc references); `src/OcuRush/Test/{GatewayDouble,CubeTaskDouble,SynchDouble,Kit,CubeBuild,CustomCubes,CustomObjects,Production,ServiceUser,WebApps,Gateway,Boundary,PlayerProbe}.cls` (callers, doubles, Boundary fixtures, the subclass credential-read case and the member-map test).

Lead ruling measurement: under the player probe application, the credential read through `OcuRush.Product.DataModel` still elevates and drops the role; a `Rest` call through `DataModel` signs in. The inherited `ServiceCredential` runs in the Gateway routine, so `OcuRushCredentialRead` still lists only Gateway.

Review: 1 medium patched (the member-map test, with its mutation lines; also covers the missing mutation lines for AC 1 and the Boundary fixtures), 1 low patched (the `Test.CustomObjects` header), 1 low deferred (the player role cannot write the call log; owner DW-39), the rest rejected with reasons in the triage log. Follow-up review recommended: false.

Verification: dictionary check 7 classes, 58 methods, 21 parameters, no name twice, Gateway 13 and 9; stale-home check prints nothing; call-log dump identical to the baseline (7 rows); classes `Boundary`, `Gateway`, `Kit`, `CubeBuild`, `CustomObjects`, `CustomCubes`, `Production`, `ServiceUser`, `WebApps` and `Installer` each passed on `ocr-2-0-dev`; gates `shell` (33 of 33), `unit` and `install` PASS; the install output differs from the baseline only by `30 classes` becoming `36 classes`. After the patch, `Gateway`, `Boundary` and the `unit` gate were run again and passed. No `ocr-2-0-*` container, volume, network or image remains.

Residual risks: the concern classes inherit the private `ServiceCredential`; it stays safe only while none of them overrides or copies it, and `ServiceUser:TestRequestThroughAConcernClassReadsTheCredentialForOneRead` and the member-map test guard that. The unit gate also moved to the background after 180 s on this harness, and each run was waited out.
