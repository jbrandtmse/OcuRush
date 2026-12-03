---
title: 'Story 1.4: OcuRush''s product objects and a health page'
type: 'feature'
created: '2026-12-03'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/.claude/rules/iris-mcp-objectscript-pre-write.md'
warnings: [multiple-goals, oversized]
deferred: []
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

## Spec Change Log

- 2026-12-03 (lead, unattended): split applied — Story 1.6 takes the custom objects and cubes; the spine task records the unauthenticated-application result under Open Questions, not in AD-13's Rule text; `OcuRushPlayer` = `%DB_SC:R` kept as a veto ruling.

## Review Triage Log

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

**Shared surfaces:** `Installer.STEPS` and the install's progress lines (grepped by `ci/install-test.sh`); the second-run expectations in `ci/install-test.sh`; the declared `Test*` count; the `SC` production's items and `Queue Issue Analysis` settings in every built image (the unit restart test leaves the production running); the instance's application and role lists, and `/csp/sc`'s BI flag; `Engine.Config` (new `VERSION`). Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- After the stage, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-1-4-*`, and the pinned base image is still present.

## Auto Run Result

Status: ready-for-dev
Blocking condition: none

The split was applied by the lead (unattended ruling, 2026-12-03): the custom objects, the `BI/Late/` cubes, DW-4 and DW-5 moved to Story 1.6 `1-6-the-game-s-custom-objects-and-their-cubes`, which uses Story 1.3's gateway. This spec covers the rest of Story 1.4 as planned.
