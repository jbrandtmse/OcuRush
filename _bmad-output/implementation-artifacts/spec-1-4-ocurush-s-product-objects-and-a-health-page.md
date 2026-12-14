---
title: 'Story 1.4: OcuRush''s product objects and a health page'
type: 'feature'
created: '2026-12-03'
status: 'done'
baseline_revision: 'b6d3ef5e2892f11e625f8fa5f48d2f45023c0648'
baseline_commit: 'b6d3ef5e2892f11e625f8fa5f48d2f45023c0648'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/.claude/rules/iris-mcp-objectscript-pre-write.md'
warnings: [multiple-goals, oversized]
deferred:
  - summary: >-
      The correction branches of EnsurePlayerRole, EnsureWebApplication and EnableProductBI have no drift test.
    evidence: |-
      Test.WebApps only runs these methods on already-correct state and asserts changed = 0; deleting the Modify calls leaves every test green. A re-run on an instance where the role or an application was widened would not be caught.
    location: >-
      src/OcuRush/Product/Gateway.cls, src/OcuRush/Test/WebApps.cls
    severity: medium
---

<intent-contract>

## Intent

This contract covers the side of Story 1.4 that does not need Story 1.3. The custom objects and the cube classes over them are recommended to move to a new sibling story (see Design Notes, "Split").

**Problem:** An installed instance has the kit loaded, but nothing for the game. IRIS BI is off for `/csp/sc`. The production has no OcuRush item, and `Queue Issue Analysis` polls every 30 s. There are no `/ocurush` web applications and no health route. Nobody has checked whether an unauthenticated application works on a fresh image without changing a shipped account.

**Approach:** Add three install steps at AD-15's positions. `StepEnableBI` turns on IRIS BI for `/csp/sc`, under letter (i). `StepProduction` adds the items of one committed list (`OcuRush.Install.ProductionItems`), plus settings on shipped items, through `Ens.Config`, under letter (h). `StepWebApps` creates the role `OcuRushPlayer` and the two unauthenticated applications, under letter (i). The applications are `/ocurush`, a page server for `root/web/`, and `/ocurush/api`, with `GET /health`. Each step goes through new lettered gateway methods, can run again safely and reports what it changed. The install test checks the HTTP surface from the host.

## Boundaries & Constraints

**Always:**
- Every in-process call to `SC.*`, `Ens*` or `Security.*` is in a `OcuRush.Product.Gateway` method whose doc comment names its AD-1 letter: (h) for production configuration, (i) for security setup (`/csp/sc` BI flag, role, applications). The read methods that the steps use to stay idempotent are lettered the same way. Test classes use only these gateway methods, per the 1.3 ruling on DW-26 (no exemption for `OcuRush.Test.*`).
- `Installer.STEPS` = `StepConfig,StepEnableBI,StepFetchKit,StepLoadKit,StepProduction,StepWebApps`. 1.3 inserts `StepServiceUser` after `StepConfig`. The sibling story inserts `StepCustomObjects,StepLateCubes` after `StepLoadKit`.
- Production changes go only through `Ens.Config.Production` and `Ens.Config.Item`, then `Ens.Director.UpdateProduction` when the production is running. The product's production class is never edited or saved to (`SaveToClass` is not called).
- The workflow role comes from the item's `AutoCreateRole` setting (`EnsLib.Workflow.Operation` creates the role named after the item when it starts). The installer makes no direct `EnsLib.Workflow.RoleDefinition` call.
- Both applications: namespace `SC`, `AutheEnabled` 64 (unauthenticated only), `MatchRoles` exactly `:OcuRushPlayer`, no `Resource`, `DeepSeeEnabled` 0. Each dispatch class has `UseSession = 0`. The role `OcuRushPlayer` holds exactly `%DB_SC:R` (measured minimum). The resource list is one gateway parameter that later stories extend.
- `/ocurush/api` answers JSON with camelCase keys. Errors use `{"error":{"code":"<kebab-code>","message":"<plain words>"}}` with the matching status. No engine, gateway or Api code writes to the current device; `Ens.Director`'s output is captured and discarded with `CaptureStart`/`CaptureStop`.
- A second `Run` succeeds and changes nothing. Each step prints a line saying `unchanged`.
- Stacks and gating tests run only on throwaway `ocr-1-4-*` projects bound to 127.0.0.1 (AD-12). The slot `ocurush-slot-a` (namespace `SC`, `%SYS` for security reads) is used only to compile and try things.

**Never:**
- No shipped account created, changed or signed in as (AD-13); `UnknownUser` keeps `Enabled` 1, `ChangePassword` 0 and no roles. No `%All` anywhere in what this story creates.
- No change to `/csp/sc` beyond `DeepSeeEnabled`; no change to any other product application.
- Not in this story: custom objects, `BI/Late/` cubes, DW-4, DW-5 (sibling story); the service user and `Gateway.Rest` (1.3); weather mode and seat status in health (3.3, 4.2); the game page (4.1); the viewer account and dashboard (7.1); README changes (1.5, 8.3).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Install, happy path | README command on a clean scratch tree | Build log has `BI: IRIS BI enabled for /csp/sc`, `Production: added OcuRush Workflow; Queue Issue Analysis Adapter CallInterval 30 -> 1`, `Web: /ocurush and /ocurush/api ready (role OcuRushPlayer)`, `Install: done` | install stops with a plain message naming the step and the object |
| Second run | `Run` again on the stack | Same three steps each print `... unchanged`; items, settings, applications and role identical | none |
| Drifted setting | `Queue Issue Analysis` CallInterval set to 30 through the gateway, then `StepProduction` | Back to 1, reported as changed; the test restores 1 in teardown either way | none |
| Restart keeps config | `Gateway.RestartProduction()` on the unit stack | Production running again; every listed item present with its class and settings; CallInterval 1; role `OcuRush Workflow` exists | test fails naming the item or setting |
| Health | `GET /ocurush/api/health` from the host | `200`, `application/json`, `{"status":"ok","version":"<Config.Version()>"}`, no `Set-Cookie` | none |
| Unknown API route | `GET /ocurush/api/nosuch` | `404`, `{"error":{"code":"not-found","message":...}}` | none |
| Page | `GET /ocurush/` and `GET /ocurush/index.html` | `200`, `text/html`, the placeholder | none |
| Page path refused | `Page.FilePath` with `../x`, `a/../b`, `/etc/passwd`, `x%2e%2e`, `` (empty means `index.html`) | `""` for each refused path; `GET /ocurush/missing.js` and `GET /ocurush/../x` answer `404` | none |
| Applications and role | Gateway reads on the stack | Both applications as in Always; role resources exactly `%DB_SC:R`; `/csp/sc` `DeepSeeEnabled` 1 | test fails naming the property |
| Unauthenticated on a fresh image (AC 4) | Stack from the README command; `UnknownUser` read in a `%SYS` session | Health and page answer `200` with no credentials; `UnknownUser` `Enabled` 1, `ChangePassword` 0, `Roles` empty | install test fails; on a `401`/`403`, the story stops with the owner question (AD-13) |

</intent-contract>

## Code Map

- `src/OcuRush/Install/Installer.cls` -- `Parameter STEPS` (line 12); `Run` calls each `Step*(root, profile)` in order. `StepLoadKit`/`BuildProductCubes` show the step and message style.
- `src/OcuRush/Product/Gateway.cls` -- letter-(c) methods; private `CaptureStart`/`CaptureStop` (device capture to discard). New lettered methods go here.
- `src/OcuRush/Engine/Config.cls` -- `Get`/`Put`/`Root()`. The version is added here.
- `src/OcuRush/Install/KitManifest.cls` -- the XData-JSON list pattern that `ProductionItems` follows (Rule 2).
- `src/OcuRush/Test/ScratchCase.cls`, `src/OcuRush/Test/Kit.cls` (`CallCaptured`, line ~86, runs a method with the device on a file) -- test-class patterns. `ci/unit-test.sh` picks up new `OcuRush.Test.*` classes and counts their `^Method Test` lines; it needs no change.
- `ci/install-test.sh` -- `install_block` runs the README block; `$LOG` holds the build output (checked for `Install: done`, line ~109); `session()` (line ~120) runs ObjectScript in the stack; the second-run checks are at line ~165. Extend it here; the web port comes from `docker compose port`.
- `irislib/Ens/Config/Production.cls` -- `FindItemByConfigName`, `Items`, `%Save`. `irislib/Ens/Config/Item.cls` -- `FindSettingByName(name, target)`, `Settings`. `irislib/Ens/Director.cls` -- `GetProductionStatus`, `UpdateProduction`, `StopProduction`, `StartProduction`. `irislib/EnsLib/Workflow/Operation.cls` -- `AutoCreateRole` setting, `OnInit`. `irislib/SC/Core/BP/SCDefaultProduction.cls` -- `Queue Issue Analysis` (`SC.Core.BP.Service.QueueIssueAnalysis`, Adapter `CallInterval` 30). `irissys/Security/Applications.cls` (deployed stub; `Create`/`Modify`/`Get`/`Exists` with a property array; properties `AutheEnabled`, `MatchRoles`, `DispatchClass`, `DeepSeeEnabled`, `NameSpace`, `Resource`). `irissys/Security/Roles.cls` (stub; `Create(name, desc, resources)`, `Modify`, `Get`, `Exists`). `irislib/%CSP/StreamServer.cls` -- `FileClassify(ext, .type, .bin, .charset)` for content types. `irislib/%CSP/REST.cls` -- `UseSession` parameter.
- `src/OcuRush/Api/.gitkeep`, `web/` (only `art/`, `js/`, `theme/` seed folders; no `index.html` yet).
- Spine `ARCHITECTURE-SPINE.md` -- `## Open Questions` (the unauthenticated item, line ~305) and `## Deferred` bullet "How persistent the `Ens.Config` changes are across a production restart" (line ~318): this story settles both (Rule 20).
- Measured while planning: see Design Notes.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Engine/Config.cls` -- add `Parameter VERSION = "0.1.0"` and `ClassMethod Version()`. This is the version that health reports; 8.1's `module.xml` must carry the same value.
- `src/OcuRush/Install/ProductionItems.cls` -- XData JSON: `items` = [`{"name":"OcuRush Workflow","className":"EnsLib.Workflow.Operation","poolSize":1,"settings":[{"target":"Host","name":"AutoCreateRole","value":"1"}]}`], `shipped` = [`{"item":"Queue Issue Analysis","target":"Adapter","name":"CallInterval","value":"1"}`], and `ClassMethod List() As %DynamicObject`. This is the one list that 2.5, 2.6 and 3.3 append to.
- `src/OcuRush/Product/Gateway.cls` -- add the methods below. Each states its contract and letter and writes nothing to the device.
  - (h) `EnsureProductionItems(list, Output changes As %DynamicArray)`: add missing items; set each listed setting; set each `shipped` setting on an existing item (an error names an item that is not there); `%Save`; `UpdateProduction` only when something changed and the production is running.
  - (h) `ProductionItems() As %DynamicArray`, a read: name, className, poolSize, enabled, settings.
  - (h) `RestartProduction()`: stop and start with timeouts, then wait until the production is running.
  - (h) `WorkflowRoleExists(name)`.
  - (i) `EnableProductBI(Output changed)`: `DeepSeeEnabled` 1 on `/csp/sc` only.
  - (i) `EnsurePlayerRole(Output changed)`, with `Parameter PLAYERRESOURCES = "%DB_SC:R"`.
  - (i) `EnsureWebApplication(name, dispatchClass, Output changed)`.
  - (i) `WebApplication(name) As %DynamicObject` and `RoleResources(name)`, reads.
  - The (i) methods use `New $NAMESPACE`, switch to `%SYS`, and return to the caller's namespace on every path.
- `src/OcuRush/Install/Installer.cls` -- `STEPS` as in Always. `StepEnableBI`, `StepProduction` (from `ProductionItems.List()`) and `StepWebApps` (role, then `/ocurush` → `OcuRush.Api.Page`, `/ocurush/api` → `OcuRush.Api.Game`) print the matrix lines, or `unchanged`.
- `src/OcuRush/Api/Game.cls` -- `%CSP.REST`, `UseSession = 0`. Routes: `GET /health` → `{"status":"ok","version":...}`, and a catch-all for the not-found JSON error. Shared `Error(status, code, message)` helper. Remove `src/OcuRush/Api/.gitkeep` with `git rm`.
- `src/OcuRush/Api/Page.cls` -- `%CSP.REST`, `UseSession = 0`. One catch-all `GET` route serves `Config.Root()_"web/"_path`, with an empty path or `/` meaning `index.html`. `ClassMethod FilePath(rel) As %String` accepts only `[A-Za-z0-9._/-]`, no `..` segment and no leading `/`, and returns `""` otherwise. The type comes from `%CSP.StreamServer.FileClassify`. A missing or refused file gets a plain `404`.
- `web/index.html` -- placeholder: a valid HTML5 page whose title and only heading are `OcuRush`. It holds no other text.
- `src/OcuRush/Test/Production.cls` -- matrix rows "Drifted setting", "Restart keeps config" and "Second run" (production part), all through gateway methods. `OnBeforeAllTests` fails with a named message unless the install ran (the list's items are present).
- `src/OcuRush/Test/WebApps.cls` -- matrix rows "Applications and role" and "Page path refused" (`FilePath` cases), plus `StepEnableBI`/`StepWebApps` run again with each reporting `unchanged`.
- `ci/install-test.sh` -- after the counts: require the three step lines in `$LOG`; read the port from `docker compose port iris 52773`; `curl` the Health, Unknown API route, Page and Page path refused rows (status, content type, body, no `Set-Cookie` on health; version equal to `Config.Version()` read in `session`); in a `%SYS` session read `UnknownUser`'s `Enabled`, `ChangePassword` and `Roles` and require `1|0|`; poll up to 30 s for `##class(OcuRush.Product.Gateway).WorkflowRoleExists("OcuRush Workflow")` = 1. In the second-run block require the three `unchanged` lines.
- `ARCHITECTURE-SPINE.md` (Rule 20) -- replace the Open Questions item with a resolved note that records the measured result (unauthenticated applications work on a fresh image with `UnknownUser` unchanged; the application role needs `%DB_SC:R`), dated and naming this story. Do NOT edit AD-13's Rule text: an AD that done stories cite is amended only by the owner (unattended ruling). Move the `Ens.Config` persistence Deferred bullet to resolved and state the measurement: items and settings saved through `Ens.Config` survive `StopProduction`/`StartProduction` and a container restart; the production class is not edited. Refresh `updated:`, run `memlog.py append --type decision`, and require `"ok": true` from `lint_spine.py`.
- `tests/ci/repo.test.sh` -- add a check next to 1.2's spine check that the spine has no open unauthenticated question and that the persistence item says resolved. This pins AC 5.

**Acceptance Criteria:**
- Given a clean scratch tree, when the README command builds and starts the stack, then IRIS BI is on for `/csp/sc`, `OcuRush Workflow` (`EnsLib.Workflow.Operation`) is in the production with its role, `Queue Issue Analysis` polls at 1 s, and both applications exist as in Always, with no shipped account changed (DW-11: the BI step).
- Given the built stack, when `OcuRush.Test.Production` restarts the production through the gateway, then every listed item and the 1 s interval remain.
- Given a browser on the host, when it opens `/ocurush/` and `GET /ocurush/api/health` with no credentials, then the placeholder loads and health answers `200` with the version and sets no cookie. This is the integration AC: consumer `ci/install-test.sh` reads the route over real HTTP; 1.5's workflow is the next consumer.
- Given the installed stack, when `Run` runs again, then it succeeds, every step reports `unchanged`, and the row counts are unchanged.
- Given a fresh image, when the unauthenticated applications are tried without changing any shipped account, then the result is recorded in this spec and in the spine (AD-13, Rule 20), and `lint_spine.py` reports `"ok": true`.

### Review Findings

Code review 2026-12-03 (first review; tier full-opus: blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor). 44 raw rows grouped into 30 entries: 9 patch (all applied), 2 defer, 19 rejected. After the patches: `ci/gate.sh` shell PASS, unit PASS (46 of 46 declared), install PASS (elapsed 28 s); `lint_spine.py` `"ok": true`.

- [x] [Review][Patch] (medium) Test-support drift methods could widen the setup: `DriftWebApplication` wrote any caller value (for example `MatchRoles` `:%All`) on any application whose name starts with `/ocurush`, and `DriftPlayerRole` set `%DB_SC:RW`, the value Epic 2 plans for the role [src/OcuRush/Product/Gateway.cls `DriftWebApplication`, `DriftPlayerRole`, `DriftProductBI`] — now exact names, no caller value, each drift grants no more than the install's (role without resources; password only, no application role, a resource requirement, the application off, or the other dispatch class), one `ModifyInSys` helper (Rule 2), and the test pins every drifted value. AD-1: the methods keep letter (i), as the spec's test-only reads and AD-15's restart test do under (h)/(i); the reading is recorded as an occurrence on DW-26 (1.3's ruling).
- [x] [Review][Patch] (medium) DW-30 left two repairs unpinned: a granted role on `OcuRushPlayer` and a disabled application [src/OcuRush/Product/Gateway.cls `EnsurePlayerRole`; src/OcuRush/Test/WebApps.cls] — `PlayerRoleDiffers` (no product call) holds the role check and is tested on values, so no role is widened; `Enabled` is a drift case and `CheckApplication` asserts it.
- [x] [Review][Patch] (medium) `OnAfterOneTest` repairs the setup after every test, so `TestProductBIIsOn`, `TestPageApplication`, `TestApiApplication` and the role test read the harness's repair, not the install, and AC 1's mutation no longer turned them red [src/OcuRush/Test/WebApps.cls] — `OnBeforeAllTests` keeps the installed setup in `Installed`; those tests read it; AC 1's mutation re-run on a fresh stack is red.
- [x] [Review][Patch] (medium) `ScratchCase.CallText` was a near-copy of `Kit.CallCaptured`, which the spec said to reuse (Rule 2) [src/OcuRush/Test/ScratchCase.cls `CallText`, src/OcuRush/Test/Kit.cls `CallCaptured`] — `CallCaptured` now calls `CallText` and returns the length.
- [x] [Review][Patch] (low) QA's DW-30 mutations were observed on the dev slot (AD-12: never gate evidence) [spec ## Verification] — all re-demonstrated on the throwaway stack `ocr-1-4-cr` and the lines rewritten. The claim that the slot was left drifted is false: the slot read as installed at the start of this review.
- [x] [Review][Patch] (low) Both test classes' `OnAfterOneTest` stopped at the first failed repair and skipped the base clean-up [src/OcuRush/Test/WebApps.cls, src/OcuRush/Test/Production.cls] — every repair is tried and the statuses are combined with `$$$ADDSC`.
- [x] [Review][Patch] (low) `CheckListedConfiguration` required `settings` and `poolSize`, which the gateway treats as optional [src/OcuRush/Test/Production.cls; src/OcuRush/Install/ProductionItems.cls doc] — same defaults as the gateway.
- [x] [Review][Patch] (low) Step tests passed a literal root and profile (AD-15) [src/OcuRush/Test/WebApps.cls, src/OcuRush/Test/Production.cls] — `Config.Root()` and `Config.Profile()`.
- [x] [Review][Patch] (low) The spine's resolved persistence item and `EnsureProductionItems`' doc did not say that a compile of the product's production class drops OcuRush's items and settings [ARCHITECTURE-SPINE.md ## Deferred; src/OcuRush/Product/Gateway.cls] — measured on `ocr-1-4-cr` (the compile removed `OcuRush Workflow` and reset `CallInterval` to 30; a second `EnsureProductionItems` put both back); one sentence added to each; no AD text changed; lint ok.
- [x] [Review][Defer] (medium) `TestDriftedSettingIsCorrected` restores the interval milliseconds after the drifted `Queue Issue Analysis` job starts, and `UpdateProduction` then sometimes cannot stop that job within 30 s [src/OcuRush/Test/Production.cls] — deferred: DW-31 `escalated owner=burndown` (found by this review on the long-lived stack, 4 of 7 runs red; green in every fresh-stack gate run; no documented readiness signal to wait on).
- [x] [Review][Defer] (low) `FileClassify` answers `application/octet-stream` for `mjs`, `json`, `woff2`, `webp`, `map` [src/OcuRush/Api/Page.cls `Serve`] — deferred: DW-32 `by-design` (the spec names `FileClassify`; reopen when a story serves such a file).

Rejected:
- (low) Stale DW-30 records (frontmatter `deferred:`, triage row VG6, Auto Run Result "41 of 41", DW-30 `open`, DW-11 `routed`): the fix is an edit of the spec under review or the lead's adjudication; the current counts are above.
- (low) `ProductionStartedAt` reads Ens's own activity global, not a named API: test-only read on the pinned image; reopen_if the image pin changes.
- (low) The "Drifted setting" row is not run through `StepProduction`: the step's change-line join is pinned by the install test's first-run line.
- (low) `POST /ocurush/api/<unknown>` answers 405, not 404: the fix needs routing logic; reopen_if a client or contract test needs 404 there.
- (low) Only `UnknownUser` is read for "no shipped account changed": nothing in the diff writes `Security.Users`; the matrix names the check.
- (low) The workflow-role check after the restart passes on the role the install created: matrix-specified; the restart is pinned by `ProductionStartedAt`; reopen_if a story needs the workflow operation running after a restart.
- (low) No drift test for a setting of OcuRush's own item: the test tried in this review made back-to-back production updates that hit DW-31's race; reopen with DW-31.
- (low) Route errors are not traced: no route can return an error today; the Output convention sends logging to `Engine.Log` once it exists.
- (low) `NameSpace` and `/ocurush` are not drifted: the same per-key loop as the five pinned keys.
- (low) Extension taken from a dotted folder name in `Serve`: `web/` holds only our own files.
- (low) A 403 from `AccessCheck` has no JSON body: no route uses `AccessCheck`.
- (low) A save while the production is starting or stopping is not applied to it: no such state at install.
- (low) A list without `items`, `shipped` or with `"settings": null` fails: a loud failure on malformed committed data.
- (low) Several resources in `PLAYERRESOURCES` stored in another order would always report changed: theoretical while it holds one resource.
- (low) `EscalationOnly` on the role is not compared: theoretical.
- (low) `RestartProduction` leaves the production stopped when the start fails: test-only, and the failure is returned.
- (low) `StepError` shows only the first error of a multi-error status: the fix adds a loop for no seen case.
- (false) `TestRestartKeepsConfig` fails on an empty item list: the list holds an item and stories only append.
- (false) The record of the applied split was removed: the Spec Change Log keeps it.

## Spec Change Log

- 2026-12-03 (lead, unattended): split applied — Story 1.6 takes the custom objects and cubes; the spine task records the unauthenticated-application result under Open Questions, not in AD-13's Rule text; `OcuRushPlayer` = `%DB_SC:R` kept as a veto ruling.

## Review Triage Log

### 2026-12-03 -- Review pass
- verdicts: 32 rows (findings of the four layers, duplicates grouped by root cause) -- high 0, medium 4, low 27, false 1, maybe-false 0
- findings:
  - `[medium]` `[patch]` (VG1) `TestRestartKeepsConfig` passes if `RestartProduction` does nothing -- real; added `Gateway.ProductionStartedAt` (letter h read) and an assertion that the start time changed; mutation line added.
  - `[low]` `[reject]` (VG2) `UpdateProduction` on a running production is not observed -- real but the saved configuration is what AC 2 pins; fix needs a running-config read for little gain; reopen_if a later story depends on the running host's settings.
  - `[medium]` `[patch]` (VG3, ECH10) traversal guard pinned only on `FilePath`, not in `Serve` -- added `Test.WebApps:TestServeAnswers404ForAFileOutsideWeb` (a real file outside web/ answers 404 with no text); mutation line added.
  - `[medium]` `[patch]` (BH3, VG4) no-cookie checked only on health -- install test now requires zero `Set-Cookie` on the page rows; mutation line added.
  - `[low]` `[patch]` (VG5, BH3 part) framework-status error mapping untested -- install test sends `POST /ocurush/api/health` and requires `405` with `method-not-allowed`; mutation line added.
  - `[low]` `[patch]` (BH4, ECH5) unlisted 4xx statuses map to `server-error` -- added `bad-request` and `unauthorized`, and any other 4xx now maps to `bad-request`.
  - `[medium]` `[defer]` (VG6) correction branches of `EnsurePlayerRole`, `EnsureWebApplication`, `EnableProductBI` are not exercised by a drift test -- real; needs test-side tamper methods in the gateway; deferred.
  - `[low]` `[patch]` (VG7a) "nothing was saved" assertion cannot fail -- the list now holds a valid drift before the unknown item.
  - `[low]` `[patch]` (VG7b) drift test ignored `tDriftChanges` -- now asserts one change.
  - `[low]` `[patch]` (BH6, VG7d, ECH14) `OnAfterOneTest` discards the restore status -- it now returns an error status.
  - `[low]` `[reject]` (VG7c, VG7e, VG7f) other self-containment notes (guards check only item and application presence; restart leaves the production running; the AC 1 mutation names the BI facet) -- the guard is its stated purpose, the running production is the installed state, and one mutation per AC is the rule.
  - `[low]` `[reject]` (VG, AC 5) AC 5 pin is a text check -- by design: the AC is a recorded result in the spine.
  - `[low]` `[patch]` (BH10, ECH8, VG other) `FilePath` accepts dot segments such as `.env` -- now refuses any segment that starts with a dot; cases added to the test.
  - `[low]` `[patch]` (VG other, ECH7) pattern code `A` accepts non-ASCII letters -- `FilePath` now refuses any non-ASCII path; case added.
  - `[low]` `[reject]` (BH1, ECH1, ECH17) `EnsureProductionItems` does not reconcile class, pool size or enabled of an existing item -- the spec says "add missing items; set each listed setting"; fix would change specified behavior (by-design).
  - `[low]` `[patch]` (BH2, ECH4) an item without `settings` raises `<INVALID OREF>` -- `settings` is now optional.
  - `[low]` `[reject]` (BH5) `WebApplication` and `RoleResources` swallow errors -- a read for tests that already fails on the next assertion; reopen_if a caller needs the cause.
  - `[low]` `[reject]` (BH7) version duplicated for 8.1's module.xml -- the spec assigns the match to 8.1.
  - `[false]` `[reject]` (BH8, intent E) container restart not tested -- the spine text rests on the spec's measurement of a `docker restart` of the probe stack (Design Notes, "Measured while planning").
  - `[low]` `[reject]` (BH9) the role test pins the literal `%DB_SC:R` -- the AC states exactly that value; Epic 2 updates it with the parameter.
  - `[low]` `[reject]` (ECH2, ECH3) `UpdateProduction` failure rerun and a different running production -- theoretical on a fresh single-production image.
  - `[low]` `[reject]` (ECH6) 405 without an `Allow` header -- not specified; reopen_if a client needs it.
  - `[low]` `[reject]` (ECH9) `OutputToDevice` failure after headers -- theoretical for a file `Exists` just confirmed.
  - `[low]` `[patch]` (ECH11) install test traversal row may be normalized away by the gateway -- now covered by the `Serve` unit test.
  - `[low]` `[patch]` (ECH12) `docker compose port` may print two lines -- `head -1`.
  - `[low]` `[reject]` (ECH13) first-run line pinned to `30 -> 1` -- the matrix states that exact line.
  - `[low]` `[reject]` (ECH15) `CallText` ignores a `LinkToFile` failure -- the next assertion fails with the text shown.
  - `[low]` `[reject]` (ECH17 claim, `/`) `FilePath("/")` is refused -- the route gives `""` for `/ocurush/`; the spec's "no leading /" rule governs.
  - `[low]` `[reject]` (ECH19, `Error` name) helper is `Fail` -- `%CSP.REST` already has `Error` with another signature; decided in-stage, recorded in Auto Run Result.
  - `[low]` `[reject]` (ECH20, intent) `Security.*` methods are not output-captured -- the install log shows no stray output.
  - `[low]` `[reject]` (intent D) `ci/install-test.sh` reads `UnknownUser` directly -- decided in the spec's Design Notes.
  - `[low]` `[reject]` (intent, Dockerfile COPY) page depends on the `web` COPY -- present at line 14 of the Dockerfile; the install test proves it.

## Design Notes

**Split (recommended; this is the blocking condition).** AD-1 routes custom-object operations through the documented REST API "as the service user of AD-13". `ocurushsvc`, its credential and `Gateway.Rest` are Story 1.3's, and 1.3 is stopped for the owner (U-2). This plan invents no substitute.

| AC part (epics.md, Story 1.4) | Side | Why |
| --- | --- | --- |
| AC 1: `RushEvent` (payload), `RushLedger`, `HumidityReading` created through the data model API | New sibling | AD-1: a product operation over REST as `ocurushsvc`; needs 1.3's `Rest` and service user |
| AC 1: `src/OcuRush/BI/Late/` cube classes loaded and compiled by the installer | New sibling | Cubes over the custom objects fail with ERROR #5373 until those objects exist (spike fact 6) |
| AC 1, And: production items from one list through `Ens.Config`, `OcuRush Workflow` with its role, 1 s poll | 1.4 | Letter (h); no REST |
| AC 1, And: restart keeps items and the poll (test) | 1.4 | Letter (h), `Ens.Director` |
| AC 2: `/ocurush`, `/ocurush/api`, health `200` with the version, `OcuRushPlayer`, no `%All`, no CSP session | 1.4 | Letter (i), `Security.*`; no REST |
| AC 3: unauthenticated apps on a fresh image, recorded | 1.4 | Measured while planning (works); no REST |
| DW-11: enable IRIS BI for `/csp/sc` | 1.4 | Letter (i) |
| DW-4: `HumidityReading` record shape, one issue per day | New sibling | Decided before that create-only object is made |
| DW-5: attributes of `RushLedger` and `HumidityReading` in the spine | New sibling | Same |

Recommended sibling: **"The game's custom objects and their cubes"**, placed right after 1.3 and depending on it. Its number is the lead's choice; 1.6 is the next free number. It adds `StepCustomObjects` and `StepLateCubes` after `StepLoadKit`, and the cube classes under `BI/Late/`. It also takes DW-4 and DW-5, retargeted with `ledger.sh append ... owner=<new key>`. Starting point for its plan (inference, not decided here): give `HumidityReading` one row per run and game day (uid = the `sceneId`, the day's peak humidity, the hourly readings in a `payload` JSON attribute, source, fetch time); give `RushLedger` a `payload` JSON attribute like `RushEvent`; write both shapes into the spine's Custom objects convention (Rule 20).

**Governing decisions:** AD-1 (letters (h) and (i); test classes go through the gateway, per the 1.3 ruling on DW-26); AD-13 (unauthenticated apps, `OcuRushPlayer`, no `%All`, no shipped account changed, the Open Question); AD-15 (step order, `Ens.Config` only, restart test, root from config); AD-18 (health answers `200` with the version; later fields added by 3.3 and 4.2); AD-12 (throwaway stacks); AD-9 (the page is a static renderer: `/ocurush` only serves files). Conventions: Class names, Production items (`OcuRush ` prefix), API JSON, Output, Config, Public text.

**Measured while planning (2026-12-03)** on slot `ocurush-slot-a` (2026.1 Build 234U, in-container ports 1972/52773; reads only) and on the throwaway stack `ocr-1-4-probe` (a fresh build, profile `test`, removed afterwards):
- Fresh image: `UnknownUser` `Enabled` 1, `ChangePassword` 0, no roles. The system's unauthenticated authentication is on. `/csp/sc` has `DeepSeeEnabled` 0 and `AutheEnabled` 32. The production has 7 items, `Queue Issue Analysis` Adapter `CallInterval` 30, and no workflow roles.
- Unauthenticated probe applications (`AutheEnabled` 64, `MatchRoles` `:<role>`, no shipped account touched) answered `200` from the host, running as `UnknownUser` with the application role. A `%CSP.REST` class with `UseSession = 0` sent no `Set-Cookie`. The role needed `%DB_SC:R`: with no resources the API answered `403`, and with `%DB_SC:R` it answered `200`. This answers AC 3 in principle; the install test confirms it on the real applications.
- A static application (`ServeFiles`) answered `404` for `/<app>/` (as did `/csp/sys/`), and served `/<app>/index.html`. Once the application had a dispatch class, the class received every URL, so `index.html` answered `404`. Hence `OcuRush.Api.Page`. A nested `/<app>/api` application still received its own routes.
- `Ens.Config.Production` changes (a new `EnsLib.Workflow.Operation` item, `CallInterval` 30 to 1), saved with `%Save` and applied with `UpdateProduction`, survived `StopProduction`/`StartProduction` and a `docker restart`. The class's XData was unchanged.
- `Security.Applications.Modify("/csp/sc", DeepSeeEnabled=1)` worked. `EnsLib.Workflow.RoleDefinition.CreateRole` worked once, and the second call failed on the unique ID, so the operation's own `AutoCreateRole` setting is preferred.

**Roles (veto-window, chosen within AD-13):** `OcuRushPlayer` = `%DB_SC:R` only, the measured minimum for this story's routes (SC's code and globals are both in database `SC`, resource `%DB_SC`). Epic 2 widens it to `RW` when the engine writes its Store, in `Gateway.PLAYERRESOURCES`, and records that.

**Decided in-stage:**
- `/ocurush` is served by `OcuRush.Api.Page`, a file-serving dispatch class, because of the measurement above. It is not in the Structural Seed's Api list, which names Game and Lots. It is a static file server and holds no game logic.
- Version `0.1.0` in `Engine.Config`. Health body `{"status":"ok","version":"0.1.0"}`. Unknown API routes get the convention's error JSON, code `not-found`.
- The workflow role comes from `AutoCreateRole`. This keeps the step inside the `Ens.Config` API, as AD-15 names it, and needs no direct `EnsLib.Workflow` call. `WorkflowRoleExists` is a lettered (h) read used only to check the result.
- One list, `OcuRush.Install.ProductionItems`, with `items` (ours) and `shipped` (settings on product items).
- The placeholder page holds only the name `OcuRush`, so it makes no claim.
- The browser-level check is `curl` from the host. The response is the same HTTP that a browser receives. Playwright arrives with 4.1's real page.
- `ci/install-test.sh` keeps reading `UnknownUser` in a shell `session`, as 1.2's checks do in-session. The DW-26 ruling binds `OcuRush.Test.*` classes and is respected there.

**Ledger inbox (Rule 17):** DW-11 is addressed by `StepEnableBI`, `Gateway.EnableProductBI` and AC 1, and is tested in `Test.WebApps`. DW-4 and DW-5 go to the recommended sibling story with the custom objects (Split table); they are not declined, and the lead retargets them when the split is applied.

**Integration ACs:** `ci/install-test.sh` (gate suite `install`) reads `GET /ocurush/api/health` over real HTTP from the host (AC 3). The Docker build reads each new step's status (AC 1).
**Consumed-by:** 1.5 (the CI workflow's health check); the sibling story (inserts its steps after `StepLoadKit`); 2.5, 2.6 and 3.3 (append items to `ProductionItems`); 2.x (`Api.Game` routes; widen `PLAYERRESOURCES`); 3.3 and 4.2 (weather mode and seat status in health); 4.1 (the page served by `Api.Page`); 7.1 (BI on `/csp/sc`); 8.1 (`module.xml` version = `Config.VERSION`).
**Consumes:** 1.2's `Installer.STEPS`, `Gateway` (`CaptureStart`/`CaptureStop`), `Engine.Config`, `ci/install-test.sh`, `ci/unit-test.sh`, `ci/stack.sh`.
**Extend, don't copy (Rule 2):** `ProductionItems` follows `KitManifest`'s XData-JSON pattern. The new gateway methods go in the existing `Gateway`. The new steps follow `STEPS`. HTTP and session checks extend `ci/install-test.sh`. Test classes reuse `ScratchCase`/`CallCaptured` where they need device capture.

**Observation for the lead:** `epics.md` holds Epic 1's story blocks twice (lines ~157–268 and ~309–434). The first copy has DW-27, which `ledger.sh` owns as 1.5's, listed under Story 1.4. This plan reads the second copy, and no planning artifact was edited.

## Verification

**Commands:**
- `OCR_STORY_KEY=1-4 bash ci/unit-test.sh` (loop, `timeout: 600000`) -- expected: every `OcuRush.Test.*` method passes; the total equals the declared `Test*` count.
- `OCR_STORY_KEY=1-4 bash ci/install-test.sh` (loop, `timeout: 600000`) -- expected: exit 0; the three step lines, the HTTP rows, `UnknownUser 1|0|`, the workflow role and the second run's `unchanged` lines; `elapsed=` at most 360.
- `bash tests/ci/repo.test.sh` (loop) -- expected: exit 0.
- `OCR_STORY_KEY=1-4 bash ci/gate.sh shell` (once, `timeout: 600000`), then `OCR_STORY_KEY=1-4 bash ci/gate.sh unit` (once), then `OCR_STORY_KEY=1-4 bash ci/gate.sh install` (once) -- each prints `PASS <suite>`.
- `uv run --no-cache .claude/skills/bmad-architecture/scripts/lint_spine.py --workspace _bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03` (once) -- expected: `"ok": true`.
- Planned mutations (Rule 19; the implement stage records each as a `mutation:` line):
  - AC 1: drop `StepEnableBI` from `STEPS` → `Test.WebApps` BI check red.
  - AC 2: `EnsureProductionItems` skips `%Save` → `Test.Production` restart check red.
  - AC 3: `Api.Game` health returns `500` → the install test's health row red. `UseSession = 1` → the no-cookie check red.
  - AC 4: `EnsureWebApplication` always reports `changed` → the second-run `unchanged` check red.
  - AC 5: the spine's Open Question restored → the `repo.test.sh` spine check red.
  - Path guard: `FilePath` skips the `..` test → the `Test.WebApps` path cases red.
- Recorded mutations (Rule 19; each applied, red observed, reverted with the tree byte-identical):
  - mutation: AC 1 — `StepEnableBI` dropped from `Installer.STEPS` → `ci/unit-test.sh` red (review, fresh stack `ocr-1-4-unit`, 45 passed, 1 failed, 46 declared): `OcuRush.Test.WebApps:TestProductBIIsOn` ("the install turned IRIS BI on for /csp/sc"), which reads the setup `OnBeforeAllTests` keeps in `Installed` before any `OnAfterOneTest` repair.
  - mutation: AC 2 — `EnsureProductionItems` does not call `%Save` → `ci/unit-test.sh` red: `OcuRush.Test.Production` cannot start (`OnBeforeAllTests`: "the production has no item OcuRush Workflow"); 34 of 40 declared tests ran.
  - mutation: AC 3 — `Api.Game.Health` answers `500` → `ci/install-test.sh` red: "GET /ocurush/api/health answered 500; expected 200 with no credentials".
  - mutation: AC 3 — `Api.Game` `UseSession = 1` → `ci/install-test.sh` red: "GET /ocurush/api/health set a cookie".
  - mutation: AC 4 — `EnsureWebApplication` always reports changed → `ci/install-test.sh` red: "the second run did not report 'Web: unchanged'".
  - mutation: AC 5 — the spine's Open Question restored to its old text → `tests/ci/repo.test.sh` red: "the spine has no open question about the unauthenticated /ocurush".
  - mutation: path guard — `FilePath` without the dot-segment test → `ci/unit-test.sh` red: `OcuRush.Test.WebApps:TestFilePathAcceptsOnlyPlainRelativePaths` (`../x` and `a/../b` not refused).
  - mutation: AC 2 (restart really happens) — `RestartProduction` returns OK at once → `ci/unit-test.sh` red: `OcuRush.Test.Production:TestRestartKeepsConfig` ("the production was started again").
  - mutation: AC 3 (page sets no cookie) — `Api.Page` `UseSession = 1` → `ci/install-test.sh` red: "GET /ocurush/ set a cookie".
  - mutation: error convention — `Api.Game.ReportHttpStatusCode` without the 405 case → `ci/install-test.sh` red: "POST /ocurush/api/health answered ... bad-request".
  - mutation: page server guard — `Api.Page.Serve` uses the raw path instead of `FilePath` → `ci/unit-test.sh` red: `OcuRush.Test.WebApps:TestServeAnswers404ForAFileOutsideWeb`.
  - DW-30 tests, in `src/OcuRush/Test/WebApps.cls` (QA, narrowed in review): `TestEnsurePlayerRoleRepairsDrift`, `TestPlayerRoleDiffersOnResourcesOrGrantedRoles`, `TestEnsureWebApplicationRepairsEachDriftedProperty` (AutheEnabled, MatchRoles, Resource, Enabled, DispatchClass, one at a time, each drifted value asserted), `TestEnableProductBIRepairsDrift`, `TestDriftMethodsRefuseWhatIsNotOurs`. The test-support gateway methods `DriftPlayerRole` (takes every resource from the role), `DriftWebApplication(name, property)` (`/ocurush` or `/ocurush/api` only; a fixed value per property that grants no more than the install's) and `DriftProductBI` (the value the product ships) share `ModifyInSys`; none takes a value from the caller. `ci/unit-test.sh`: 46 declared, 46 passed. Each mutation below was applied to a scratch copy, loaded into the throwaway stack `ocr-1-4-cr` (never the slot), red observed, and the stack put back; the repository tree was not touched.
  - mutation: DW-30 role — `EnsurePlayerRole` without its `Security.Roles.Modify` call → `OcuRush.Test.WebApps:TestEnsurePlayerRoleRepairsDrift` red ("the role holds exactly %DB_SC:R again").
  - mutation: DW-30 granted roles — `PlayerRoleDiffers` without its `grantedRoles` clause → `OcuRush.Test.WebApps:TestPlayerRoleDiffersOnResourcesOrGrantedRoles` red ("a granted role is drift").
  - mutation: DW-30 application — `EnsureWebApplication` without its `Security.Applications.Modify` call → `OcuRush.Test.WebApps:TestEnsureWebApplicationRepairsEachDriftedProperty` red (all five properties).
  - mutation: DW-30 BI — `EnableProductBI` without its `Modify` call → `OcuRush.Test.WebApps:TestEnableProductBIRepairsDrift` red ("IRIS BI is on for /csp/sc again").
  - mutation: drift never widens (application) — `DriftWebApplication`'s MatchRoles value `":%Developer"` → `TestEnsureWebApplicationRepairsEachDriftedProperty` red ("MatchRoles was narrowed to '', never widened").
  - mutation: drift never widens (role) — `DriftPlayerRole` sets `%DB_SC:RW` → `TestEnsurePlayerRoleRepairsDrift` red ("the drift is in place").
  - mutation: drift guard — `DriftWebApplication` admits DeepSeeEnabled → `TestDriftMethodsRefuseWhatIsNotOurs` red ("a property whose drift would not narrow the application is refused").

**Shared surfaces:** `Installer.STEPS` and the install's progress lines (grepped by `ci/install-test.sh`); the second-run expectations in `ci/install-test.sh`; the declared `Test*` count; the `SC` production's items and `Queue Issue Analysis` settings in every built image (the unit restart test leaves the production running); the instance's application and role lists, and `/csp/sc`'s BI flag; `Engine.Config` (new `VERSION`). Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- After the stage, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-1-4-*`, and the pinned base image is still present.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** Three install steps (`StepEnableBI`, `StepProduction`, `StepWebApps`) at AD-15's positions, over new lettered gateway methods ((h) production, (i) security). `OcuRush Workflow` and the 1 s `Queue Issue Analysis` poll come from one list, `OcuRush.Install.ProductionItems`. The role `OcuRushPlayer` (`%DB_SC:R`) and the unauthenticated applications `/ocurush` (`Api.Page`) and `/ocurush/api` (`Api.Game`, `GET /health`) exist. `web/index.html` is the placeholder. The spine's unauthenticated Open Question and `Ens.Config` persistence Deferred item are resolved (AD Rule text untouched). Measured: unauthenticated applications work on a fresh image with `UnknownUser` unchanged (Enabled 1, ChangePassword 0, no roles).

**Files.** `src/OcuRush/Engine/Config.cls` (VERSION, Version), `src/OcuRush/Install/ProductionItems.cls` (new list), `src/OcuRush/Install/Installer.cls` (STEPS and three steps), `src/OcuRush/Product/Gateway.cls` (lettered (h)/(i) methods), `src/OcuRush/Api/Game.cls` and `Page.cls` (new; `.gitkeep` removed), `web/index.html`, `src/OcuRush/Test/Production.cls`, `WebApps.cls`, `ScratchCase.cls` (`CallText`), `ci/install-test.sh`, `tests/ci/repo.test.sh`, the spine (Open Questions, Deferred, `updated:`).

**Decided in-stage.** The shared error helper is named `Fail`, not `Error`: `%CSP.REST` already has an `Error` method with another signature. `Api.Game` also overrides `ReportHttpStatusCode`, so framework errors use the same JSON body. `GET /ocurush` without a trailing slash is a gateway `404`; only `/ocurush/` is served. `Gateway.ProductionStartedAt` is a lettered (h) read added so the restart test can show a restart happened. `FilePath` refuses any segment that starts with a dot and any non-ASCII character.

**Review.** 32 rows: patches applied 13 (3 medium: restart really happens, `Serve` guard, page cookie; plus LOWs: 405 and 4xx error mapping, three test fixes, dot and non-ASCII paths, optional `settings`, `head -1`), deferred 1 (medium: no drift test for the security `Ensure*` correction branches), rejected 18 with their reasons in the triage log.

**Follow-up review recommended: true.** Three medium findings were patched in this pass (the restart start-time assertion, the `Serve` unit test, the page cookie check). Each was shown red by a recorded mutation, but no fresh reviewer has read the patched tests.

**Verification.** After the last patch: `bash tests/ci/repo.test.sh` 44 passed; `ci/gate.sh shell` PASS (53); `unit` PASS (41 of 41 declared); `install` PASS (elapsed 29 s; health, 405, page and refused-path rows; `UnknownUser 1|0|`; workflow role; second run `unchanged` for BI, Production and Web, counts unchanged); `lint_spine.py` `"ok": true`; no `ocr-1-4-*` container, volume, network or image remains.

**Residual risks.** The dev slot `ocurush-slot-a` was left changed by the handoff while trying things (BI on for `/csp/sc`, the item, the role, both applications). The slot is not a test target, and nothing was changed on a shipped account.
