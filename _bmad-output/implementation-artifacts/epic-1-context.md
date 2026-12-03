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

- The judge's one command, from a clean clone: `docker compose up -d --build --wait`. Port 52773 taken: `OCURUSH_WEB_PORT=52774 ...`; with sudo: `sudo OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait`. Tests run the README's marked install block verbatim.
- Kit: 17 files at commit `90f15b90705043aab2cd79092db925acc3604a62`, each checked against the committed SHA-256 manifest; BOM fixed; loaded with the product's loader; row counts checked (e.g. 120 inventory lots, 1,777 supply shipments); a short count, a hash mismatch or a partial load stops the install with a plain message naming the file or table. A re-run is idempotent. No CSV is ever committed or enters the build context.
- Security: ports bind to 127.0.0.1; no `%All` on an unauthenticated application; no shipped account created, changed or signed in as; secrets never printed, logged, written to files, build args or image files.
- Timing: clean install to playable at most 3 minutes after the image pull (the install test fails past 360 s; measured 28 to 35 s on arm64).
- amd64 proof: one workflow on `ubuntu-24.04`, triggered only by pushes to `ci-check/**` and `main`, `permissions: contents: read`, no secrets, included Actions minutes only; it runs the README command then the health check (later the play-through); green at least once from a `ci-check/` push with the run link recorded; more than 10 runs to get green stops for the planner.
- Public text: plain US English; the owner is "the owner" (they/them); reference source cited by class and method, never pasted.

## Technical Decisions

- **Install at image build.** The `Dockerfile` `FROM` holds the image pin (compose has `build:` and no `image:`). One `RUN` starts IRIS, compiles only `OcuRush.Install.Installer`, calls `Run("/opt/ocurush/", PROFILE)` as `irisowner` (OS auth, no password), stops IRIS, and fails the build on an error. `PROFILE` comes from `OCURUSH_PROFILE` (default `local`; `ci/stack.sh` defaults `test`; `local|demo|test` only). `Run` first loads and compiles every class under `root/src/OcuRush/` except `BI/Late/` and itself.
- **One installer, ordered idempotent steps** (`Installer.STEPS`), each printing a plain progress line and `unchanged` on a re-run. Target order for the epic: `StepConfig, StepServiceUser (1.3), StepEnableBI, StepFetchKit, StepLoadKit, StepCustomObjects, StepLateCubes (1.6), StepProduction, StepWebApps`. Config lives in `^OcuRush.Config` via `OcuRush.Engine.Config`. Kit files live under the manager directory, never under `root`.
- **One product gateway (`OcuRush.Product.Gateway`).** Only it calls `SC.*`, `Ens*` or `Security.*`; each such method names its lettered exception in its doc comment: (c) dataset load and product cube rebuild, (d) building our cubes, (h) production configuration, (i) security setup at install. A boundary test enforces this over every `OcuRush.*` class. Ruling: no exemption for `OcuRush.Test.*`; tests reach product state only through lettered gateway methods or doubles (1.2's partial-state test is to be rewritten that way). Product operations with a documented route (custom objects, KPIs, issues, workflow) go over loopback REST as the service user. The gateway writes nothing to the current device (product output is captured and discarded).
- **Service user and REST.** `ocurushsvc`: random password from `GenCryptRand`, rotated every run, `ChangePassword` 0, never-expiring, roles exactly `SC_SC_API_Analytics`, `SC_SC_API_CRUD`, `SC_SC_API_Datamodel_Admin`; the password is stored only as interoperability credential `OcuRushService`. `Gateway.Rest` accepts only `/api/SC/...` paths, calls `127.0.0.1:52773`, logs one `OcuRush.Store.CallLog` row per call (method, path, status, ms, run, day, event uid; status 0 on transport failure), and turns a non-2xx reply into a status holding the product's message once, without `ERROR #`. A new user with those roles is answered at once (the fresh-image 401 applies only to shipped accounts). Adopted: the arrow `Product -->|call log only| Store`.
- **Production.** Items and settings change only through `Ens.Config` (plus `Ens.Director.UpdateProduction`), never by editing the product's production class; changes survive a production and container restart (measured). One list, `OcuRush.Install.ProductionItems` (our items plus settings on shipped items), which later stories append to. `OcuRush Workflow` (`EnsLib.Workflow.Operation`) gets its role through `AutoCreateRole`; `Queue Issue Analysis` adapter `CallInterval` 1.
- **Web.** `/ocurush` is served by `OcuRush.Api.Page` (a file-serving dispatch class, path-guarded) and `/ocurush/api` by `OcuRush.Api.Game` (`%CSP.REST`, `UseSession = 0`); both unauthenticated (`AutheEnabled` 64), `MatchRoles` `:OcuRushPlayer`, role `OcuRushPlayer` = `%DB_SC:R` (measured minimum; Epic 2 widens it). Unauthenticated apps work on a fresh image with `UnknownUser` unchanged (measured). `GET /health` answers `{"status":"ok","version":"0.1.0"}` with no cookie (version in `Engine.Config`); errors are `{"error":{"code":"<kebab>","message":"..."}}`. IRIS BI is turned on for `/csp/sc` only.
- **Custom objects.** `RushEvent` (with a `payload` JSON attribute), `RushLedger`, `HumidityReading` are created through the data model API via `Gateway.Rest` as `ocurushsvc`; create-only, names final, no delete exists. Before creating them, decide `HumidityReading`'s record shape so the humidity KPI raises one issue per day, and list `RushLedger`'s and `HumidityReading`'s attributes (or give each a `payload` JSON attribute) in the spine. Cube classes in `src/OcuRush/BI/Late/` compile only after the objects exist (ERROR #5373 otherwise). Cube builds retry on the lock error #20005 (5 attempts, 2 s apart).
- **Testing.** Gating runs only on throwaway `ocr-<story-key>-<purpose>` stacks from `ci/stack.sh` (at most two, 127.0.0.1, removed on failure), never on the dev slot. `ci/gate.sh` runs suites `shell`, `unit` (`ci/unit-test.sh`: every `OcuRush.Test.*` class; the total must equal the declared `Test*` count) and `install` (`ci/install-test.sh`: README block, counts, cube facts, second run, nothing left behind). Name stacks with `OCR_STORY_KEY`.
- **Spine edits** follow Rule 20 (memlog entry, `lint_spine.py` ok). An AD Rule cited by done stories is amended only by the owner; record measured answers under Open Questions or Deferred instead.

## Cross-Story Dependencies

- 1.1 and 1.2 are done; everything builds on their stack scripts, gate, Dockerfile, `Installer`, `Gateway`, `Engine.Config` and test helpers (`ScratchCase`, `CallCaptured`, `KitDouble`). Extend these; do not copy them.
- 1.3 is stopped, waiting on the owner (U-2): AD-1 has no letter for the gateway's runtime read of the credential from `Ens.Config.Credentials`. When the owner answers: write it into AD-1, apply the Store arrow, set the spec back to draft and re-plan. The spec's Design Notes hold the unattended rulings.
- 1.4 does not need 1.3 (letters (h) and (i), no REST) and can proceed.
- 1.6 needs 1.3's `Rest` and service user, and its steps go after `StepLoadKit`.
- 1.5 runs the README command and 1.4's health check; it is the first CI run, right after the epic's install work.
- Downstream: Epic 2 appends production items, widens `OcuRushPlayer`, clears `CallLog` on reset, passes run and day into the gateway context, and decides how a re-run treats a loaded season; 8.1's IPM path calls the same `Run`, with `module.xml`'s version equal to `Engine.Config`'s; 8.3 completes the README.
