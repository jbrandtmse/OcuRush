# Epic 1 Context: Install from a clean clone

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

A judge clones the repository, runs one command, and gets the contest image running with the contest kit fetched at its pinned commit, checked and loaded by the product's own loader, OcuRush's product objects in place (service user, production items, web applications, custom objects and their cubes) and a health route answering, on arm64 macOS and amd64 Linux. Every later epic installs and tests through this one installer on throwaway stacks, so the epic also delivers the stack scripts, the local gate and the one amd64 CI check, and it must leave that gate trustworthy: a red gate or a red amd64 run means a real defect, never a flake.

## Stories

- Story 1.1: Throwaway stacks and the one-command form
- Story 1.2: The installer loads the supplied data
- Story 1.3: The product gateway and the service user
- Story 1.4: OcuRush's product objects and a health page
- Story 1.5: The amd64 install check on GitHub Actions
- Story 1.6: The game's custom objects and their cubes
- Story 1.7: Epic 1 gap-fill

## Requirements & Constraints

- The judge's one command, from a clean clone: `docker compose up -d --build --wait`. If port 52773 is taken: `OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait`. With sudo, the variable goes after `sudo`. Tests run the README's marked install block verbatim.
- Kit: 17 files at commit `90f15b90705043aab2cd79092db925acc3604a62`, each checked against the committed SHA-256 manifest. The BOM file is fixed, the data is loaded with the product's loader, and row counts are checked. Any mismatch stops the install with a plain message naming the file or table. A second run changes nothing. No CSV is committed or enters the build context.
- Security: ports bind to 127.0.0.1. No `%All` on an unauthenticated application. No shipped account is created, changed or signed in as. Secrets are never printed, logged or written to files, build args or image files.
- Timing: clean install to playable in at most 3 minutes after the image pull. The install test fails past 360 s; it measures about 30 s on arm64, and the first amd64 CI run took 2 min 44 s in total.
- A fresh install must never print "Install: done" with a product cube left unbuilt. It either retries until the cube is built or fails with a plain message.
- The unit suite must pass repeatedly on a long-lived stack, not only on fresh ones.
- Public text: plain US English. The owner is "the owner" (they/them). Reference source is cited by class and method, never pasted.

## Technical Decisions

- **Install at image build.** The pinned image is the `Dockerfile` `FROM` line; compose has `build:` and no `image:`. One `RUN` starts IRIS, compiles only `OcuRush.Install.Installer`, calls `Run("/opt/ocurush/", PROFILE)` as `irisowner` (OS authentication), stops IRIS, and fails the build on an error. The profile is `OCURUSH_PROFILE`: `local` (default), `demo` or `test`; `ci/stack.sh` uses `test`. `Run` first loads and compiles every class under `root/src/OcuRush/` except `BI/Late/` and the installer.
- **Ordered, idempotent installer steps** (`Installer.STEPS`): today `StepConfig, StepEnableBI, StepFetchKit, StepLoadKit, StepProduction, StepWebApps`. Story 1.3 inserts `StepServiceUser` after `StepConfig`; 1.6 inserts `StepCustomObjects, StepLateCubes` after `StepLoadKit`. Each step prints a plain line, or `unchanged` on a re-run. Config lives in `^OcuRush.Config` through `OcuRush.Engine.Config`, which also holds `VERSION` (`0.1.0`).
- **Product cube builds.** `Installer.BuildProductCubes` calls the gateway, which runs the product's rebuild-all-cubes task through `RetryOnLock` (lock error #20005, at most 5 tries, 2 s apart). It records `productCubesBuilt` in config, so a re-run finishes cubes an earlier run left unbuilt. The install test checks each kit cube's latest build in the IRIS BI cube event log. Known gap: one fresh install read a kit cube empty, and the gap was not reproduced. The inferred cause is that the product saves the build's log row before it takes the cube lock, so when the product's every-minute synch holds the lock, the build fails with #20005 and the row has no size, yet no error reaches the installer. To confirm it, read that row's EventStatus. The planned fix is for the installer to check each kit cube's size after the build.
- **One product gateway (`OcuRush.Product.Gateway`).** Only the gateway calls `SC.*`, `Ens*` or `Security.*`, and each such method names its AD-1 letter in its doc comment: (c) dataset load and product cube rebuild, (d) our cubes, (h) production configuration, (i) security setup. Test classes reach product state only through lettered gateway methods or doubles. Product operations that have a documented route go over loopback REST as the service user. The gateway captures and discards product output, so it never writes to the current device.
- **Planned service user (1.3, not built).** `ocurushsvc` gets a random password on every run, with no forced change and only the roles `SC_SC_API_Analytics`, `SC_SC_API_CRUD` and `SC_SC_API_Datamodel_Admin`. The password is stored only as the interoperability credential `OcuRushService`. `Gateway.Rest` accepts only `/api/SC/...` paths on `127.0.0.1:52773` and logs one `OcuRush.Store.CallLog` row per call. A non-2xx reply becomes an error that holds the product's message once.
- **Production.** Items and settings change only through `Ens.Config` plus `Ens.Director.UpdateProduction`, from the single list `OcuRush.Install.ProductionItems`. The changes survive a production or container restart. Compiling the product's production class drops them, so it is never compiled. `OcuRush.Test.Production` restarts the production through the gateway (`RestartProduction`, checked with `ProductionStartedAt`). Its drifted-interval test restores the setting milliseconds after the `Queue Issue Analysis` job starts. On a long-lived stack, `UpdateProduction` then sometimes cannot stop that job within 30 s (`ErrJobNotStopped`). No documented readiness signal for a just-started host is known: find one, or restructure the test.
- **Web.** `/ocurush` (`OcuRush.Api.Page`, a file server with a path guard) and `/ocurush/api` (`OcuRush.Api.Game`, `%CSP.REST`) are both unauthenticated, with `MatchRoles` exactly `:OcuRushPlayer` (`%DB_SC:R`), no resource and `UseSession = 0`. `GET /health` answers `200 {"status":"ok","version":"0.1.0"}`. Errors are `{"error":{"code","message"}}`. IRIS BI is enabled for `/csp/sc` only.
- **Custom objects (1.6).** `RushEvent` (with a `payload` JSON attribute), `RushLedger` and `HumidityReading` are created through the data model API, via `Gateway.Rest` as `ocurushsvc`. They are create-only and can never be deleted. First decide `HumidityReading`'s shape, so that the KPI raises one issue per day, and record the attributes in the spine. The `BI/Late/` cubes compile only after the objects exist (#5373), and they build through `RetryOnLock`.
- **amd64 CI (built in 1.5).** `.github/workflows/amd64-install.yml` triggers only on `push` to `main` and `ci-check/**`. It has `permissions: contents: read`, one job on `ubuntu-24.04` with a 30-minute timeout and the `bash` shell, and no secrets. Its one action is `actions/checkout`, pinned by SHA (recorded in the spine's Stack table) with `persist-credentials: false`. The steps are checkout, `df -h /`, the README block verbatim, `bash ci/health-check.sh`, and diagnostics on failure. `ci/readme-block.sh` is the only reader of the README block. `ci/health-check.sh` passes on `200`, `.status == "ok"` and `.version` equal to `Config.VERSION`, with extra keys allowed. `tests/ci/workflow.test.sh` pins the workflow's shape, including a key allowlist. The workflow does not gate stories.
- **Testing.** Gating runs only on throwaway `ocr-<story-key>-<purpose>` stacks (at most two, on 127.0.0.1, removed on failure, `OCR_STORY_KEY`), never on the dev slot. `ci/gate.sh` runs three suites: `shell` (`tests/ci/*.test.sh`), `unit` (every `OcuRush.Test.*`; the total must equal the declared `Test*` count) and `install` (`ci/install-test.sh`: counts, cube builds, HTTP rows, the health check, `UnknownUser`, a second run, leftovers).
- **Spine edits** follow Rule 20: a memlog entry, and `lint_spine.py` must report ok. An AD Rule cited by done stories is amended only by the owner. Record measured answers under Open Questions or Deferred instead.

## Cross-Story Dependencies

- **Done:** 1.1, 1.2, 1.4 and 1.5. Extend their work rather than copying it:
  - the stack scripts, gate, `Dockerfile`, `Installer`, `Gateway` (`RetryOnLock`, `RestartProduction`), `Engine.Config` and `ProductionItems`
  - the test helpers `ScratchCase` and `KitDouble`
  - `ci/install-test.sh`, `ci/readme-block.sh` and `ci/health-check.sh`

  1.5's workflow ran green on amd64 on its first run.
- **1.7 is next.** It needs nothing from 1.3. It fixes the cube lock race (DW-34) and the flaky drifted-interval production test (DW-31).
- **1.3 is stopped for the owner (U-2).** AD-1 has no letter for the gateway's runtime read of the service user's credential from `Ens.Config.Credentials`. The recommended answer widens letter (i). Once the owner answers: write the answer into AD-1, apply the `Product -->|call log only| Store` arrow, set the spec back to draft, and re-plan.
- **1.6 waits on 1.3** for `Rest` and the service user. After 1.6 commits, the lead pushes the epic head to `ci-check/epic1-amd64` again for a green amd64 run of the whole install (DW-35). Building with REST calls during `docker build` is not yet measured.
- **Downstream:**
  - 2.5, 2.6 and 3.3 append items to `ProductionItems`.
  - 2.7 adds the play-through step to the workflow and its expected step list (DW-33).
  - 3.3 and 4.2 add fields to health.
  - Epic 2 widens `OcuRushPlayer`.
  - 7.1 uses BI on `/csp/sc`.
  - 8.1's `module.xml` version must equal `Engine.Config`'s.
  - 8.3 completes the README.
