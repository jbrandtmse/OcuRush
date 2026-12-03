# Epic 1 Context: Install from a clean clone

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

A judge clones the repository, runs one command, and gets the contest image running with the contest kit fetched at its pinned commit, checked and loaded by the product's own loader, OcuRush's product objects in place (service user, production items, web applications, custom objects and their cubes) and a health route answering, on arm64 macOS and amd64 Linux. Every later epic installs and tests through this one installer on throwaway stacks, so the epic also delivers the stack scripts, the local gate and the one amd64 CI check.

## Stories

- Story 1.1: Throwaway stacks and the one-command form
- Story 1.2: The installer loads the supplied data
- Story 1.3: The product gateway and the service user
- Story 1.4: OcuRush's product objects and a health page
- Story 1.5: The amd64 install check on GitHub Actions
- Story 1.6: The game's custom objects and their cubes

## Requirements & Constraints

- The judge's one command, from a clean clone: `docker compose up -d --build --wait`. Port 52773 taken: `OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait`; with sudo, the variable goes after `sudo` (`sudo OCURUSH_WEB_PORT=52774 docker compose ...`). Tests run the README's marked install block verbatim.
- Kit: 17 files at commit `90f15b90705043aab2cd79092db925acc3604a62`, each checked against the committed SHA-256 manifest, BOM fixed, loaded with the product's loader, row counts checked. Any mismatch stops the install with a plain message naming the file or table. A second run changes nothing. No CSV is committed or enters the build context.
- Security: ports bind to 127.0.0.1; no `%All` on an unauthenticated application; no shipped account created, changed or signed in as; secrets never printed, logged or written to files, build args or image files.
- Timing: clean install to playable at most 3 minutes after the image pull. The install test fails past 360 s; it measures 28 to 35 s on arm64.
- amd64 proof: one workflow on `ubuntu-24.04`, triggered only by pushes to `ci-check/**` and `main`, `permissions: contents: read`, no secrets, included Actions minutes only. It runs the README command, then `GET /ocurush/api/health` (later the play-through), and fails on any error. It must run green at least once from a `ci-check/` push, with the run link recorded. If getting it green takes more than 10 runs, stop and ask the planner.
- Public text: plain US English; the owner is "the owner" (they/them); reference source is cited by class and method, never pasted.

## Technical Decisions

- **Install at image build.** The pin is in the `Dockerfile` `FROM`; compose has `build:` and no `image:`. One `RUN` starts IRIS, compiles only `OcuRush.Install.Installer`, calls `Run("/opt/ocurush/", PROFILE)` as `irisowner` (OS authentication, no password), stops IRIS, and fails the build on an error. The profile comes from `OCURUSH_PROFILE`: `local` (default), `demo` or `test`. `ci/stack.sh` uses `test` by default. `Run` first loads and compiles every class under `root/src/OcuRush/` except `BI/Late/` and the installer itself.
- **One installer with ordered, idempotent steps** (`Installer.STEPS`). Each step prints a plain progress line, or `unchanged` on a re-run. The steps today are `StepConfig, StepEnableBI, StepFetchKit, StepLoadKit, StepProduction, StepWebApps`. Story 1.3 inserts `StepServiceUser` after `StepConfig`, and 1.6 inserts `StepCustomObjects, StepLateCubes` after `StepLoadKit`. Config lives in `^OcuRush.Config` through `OcuRush.Engine.Config`, which also holds the version (`0.1.0`). Kit files live under the manager directory, never under `root`.
- **One product gateway (`OcuRush.Product.Gateway`).** Only the gateway calls `SC.*`, `Ens*` or `Security.*`, and each such method names its AD-1 letter in its doc comment: (c) the dataset load and product cube rebuild, (d) our cubes, (h) production configuration, (i) security setup. Test classes get no exemption: they reach product state only through lettered gateway methods or doubles. Product operations that have a documented route (custom objects, KPIs, issues, workflow) go over loopback REST as the service user. The gateway writes nothing to the current device: product output is captured and discarded.
- **Planned service user (1.3, not built yet).** `ocurushsvc` gets a random password from `GenCryptRand`, rotated on every run, with `ChangePassword` 0, no expiry, and exactly the roles `SC_SC_API_Analytics`, `SC_SC_API_CRUD` and `SC_SC_API_Datamodel_Admin`. The password is stored only as the interoperability credential `OcuRushService`. `Gateway.Rest` accepts only `/api/SC/...` paths and calls `127.0.0.1:52773`. It writes one `OcuRush.Store.CallLog` row per call: method, path, status, ms, run, day and event uid, with status 0 on a transport failure. A non-2xx reply becomes an error status that holds the product's message once, without `ERROR #`. Adopted for this: the dependency arrow `Product -->|call log only| Store`.
- **Production (built in 1.4).** Items and settings change only through `Ens.Config` (plus `Ens.Director.UpdateProduction`), never by editing the product's production class. The changes survive a production restart and a container restart. A compile of the production class drops them, so the installer never compiles it, and a second `Run` puts them back. There is one list, `OcuRush.Install.ProductionItems`: `items` holds ours, and `shipped` holds settings on the product's own items. Later stories append to it. `OcuRush Workflow` (`EnsLib.Workflow.Operation`) gets its role through `AutoCreateRole`. `Queue Issue Analysis` has adapter `CallInterval` 1. `OcuRush.Test.Production` restarts the production through the gateway and checks the items.
- **Web (built in 1.4).** Both applications are unauthenticated (`AutheEnabled` 64), with `MatchRoles` exactly `:OcuRushPlayer`, no resource, and `UseSession = 0`:
  - `/ocurush` is served by `OcuRush.Api.Page`, a file server for `root/web/`. Its path guard (`FilePath`) refuses `..`, dot segments and non-ASCII. Only `/ocurush/` is served, not `/ocurush`.
  - `/ocurush/api` is served by `OcuRush.Api.Game`, a `%CSP.REST` class.

  The role `OcuRushPlayer` is `%DB_SC:R`, the measured minimum. It is set in `Gateway.PLAYERRESOURCES`, and Epic 2 widens it. Measured: these applications work on a fresh image with `UnknownUser` unchanged. `GET /health` answers `200 {"status":"ok","version":"0.1.0"}` with no cookie. Errors are `{"error":{"code":"<kebab>","message":"..."}}`: unknown routes get `404 not-found` and a wrong method gets `405 method-not-allowed`. IRIS BI is turned on for `/csp/sc` only.
- **Custom objects (1.6).** `RushEvent` (with a `payload` JSON attribute), `RushLedger` and `HumidityReading` are created through the data model API, via `Gateway.Rest` as `ocurushsvc`. They are create-only: the names are final and no delete exists. Before creating them, decide `HumidityReading`'s record shape so that the humidity KPI raises one issue per day, and record `RushLedger`'s and `HumidityReading`'s attributes in the spine (or give each a `payload` JSON attribute). The cube classes in `src/OcuRush/BI/Late/` compile only after the objects exist (ERROR #5373 otherwise). Cube builds go through `RetryOnLock`, which retries lock error #20005 up to 5 times, 2 s apart. Not measured: whether the web server answers REST calls during `docker build`.
- **Testing.** Gating runs only on throwaway `ocr-<story-key>-<purpose>` stacks from `ci/stack.sh`: at most two at once, on 127.0.0.1, removed on failure, named with `OCR_STORY_KEY`. Never gate on the dev slot. `ci/gate.sh` runs three suites:
  - `shell`: `tests/ci/*.test.sh`
  - `unit`: `ci/unit-test.sh`, which runs every `OcuRush.Test.*` class; the total must equal the declared `Test*` count.
  - `install`: `ci/install-test.sh`, which runs the README block and checks counts, cube facts, the HTTP rows, `UnknownUser`, a second run and leftovers.
- **Spine edits** follow Rule 20 (a memlog entry, and `lint_spine.py` reports ok). An AD Rule cited by done stories is amended only by the owner. Record measured answers under Open Questions or Deferred instead. The spine has no open question left for this epic.

## Cross-Story Dependencies

- Stories 1.1, 1.2 and 1.4 are done. Build on their work instead of copying it:
  - their stack scripts, gate, `Dockerfile`, `Installer`, `Gateway`, `Engine.Config` and `ProductionItems`
  - the test helpers `ScratchCase` (`CallText`/`CallCaptured`) and `KitDouble`
  - `ci/install-test.sh`'s `session()` and port lookup (`docker compose port iris 52773`)
- **1.5 is next.** It needs nothing from 1.3. It runs the README command and 1.4's health route on amd64. It is the epic's first CI run, and it puts the sudo form of the port override in the README.
- **1.3 is stopped, waiting on the owner (U-2).** AD-1 has no letter for the gateway's runtime read of the credential from `Ens.Config.Credentials`. When the owner answers: write the answer into AD-1, apply the Store arrow, set the spec back to draft, and re-plan.
- **1.6 waits on 1.3.** It needs 1.3's `Rest` and service user.
- **Open debt:** DW-31 (escalated). `Test.Production`'s drifted-interval test sometimes fails on a long-lived stack, but it passes on a fresh stack.
- **Downstream:**
  - 2.5, 2.6 and 3.3 append items to `ProductionItems`.
  - 3.3 and 4.2 add the weather mode and seat status to health.
  - Epic 2 widens `OcuRushPlayer`, clears `CallLog` on reset, and passes the run and day to the gateway.
  - 2.2 decides how a re-run treats a loaded season.
  - 7.1 uses BI on `/csp/sc`.
  - 8.1's `module.xml` version must equal `Engine.Config`'s.
  - 8.3 completes the README.
