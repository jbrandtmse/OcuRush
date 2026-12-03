# Epic 1 Context: Install from a clean clone

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

A judge clones the repository, runs one command, and gets the contest image (`supplychainorchestrator-community:2026.1-1.7.3`, namespace `SC`) running with the contest kit fetched at its pinned commit, loaded with the product's own loader and checked, OcuRush's custom objects, cubes, production items and web applications in place, and a health route answering, on both arm64 macOS and amd64 Linux. This is the foundation every later epic installs and tests on, and it meets the contest's hard rule: ready to run from a clean clone in a fresh container, with the data fetched by the setup and never committed.

## Stories

- Story 1.1: Throwaway stacks and the one-command form
- Story 1.2: The installer loads the supplied data
- Story 1.3: The product gateway and the service user
- Story 1.4: OcuRush's product objects and a health page
- Story 1.5: The amd64 install check on GitHub Actions

## Requirements & Constraints

- One command from a clean clone installs everything, on arm64 macOS and amd64 Linux. Clean install to playable: at most 3 minutes after the image pull (the spike measured 17 s; a cold container start is about 6 s).
- Kit: 17 CSV files at commit `90f15b90705043aab2cd79092db925acc3604a62`, each checked against a committed SHA-256 manifest; a mismatch or a short row count stops the install with a plain message. The product's loaders report success even when rows are rejected, so row counts are the real check (for example 120 inventory lots / 122,783 units, 1,777 supply shipments, 1,510 purchase orders, 110 shipments in transit). The kit's CSV headers do not match the product's column names directly.
- The installer is idempotent: a second run finishes without error and leaves counts unchanged.
- No CSV (kit or generated) is ever committed; `.gitignore` excludes `*.csv` outside test fixtures.
- Security: ports bind to 127.0.0.1 by default; no `%All` on any unauthenticated application; secrets never printed, logged or written to a file; no shipped account is changed. A fresh image answers 401 to REST until the shipped accounts' forced password change is cleared, so whether the unauthenticated `/ocurush` apps work without changing a shipped account must be measured and recorded; if not, stop with a question for the owner.
- Tests and installs run only on throwaway stacks; the dev slot is for loading, compiling and trying, never gate evidence.
- CI: one workflow, amd64 only, included Actions minutes only; more than 10 runs to get it green goes back to the planner.
- Ledger items routed into this epic:
  - 1.2: create a minimal README install section (1.2's and 1.5's tests run its commands verbatim; Epic 8 completes it); confirm whether the kit's CSV headers load unchanged through the product's loader or need mapping, and record which route needs it; once `build:` is in `docker-compose.yml`, make `ci/stack.sh` remove a built image left by a failed `up`, make `down` remove the built image, and bound the build by a timeout; add a `.dockerignore` so the build context takes only what a clean clone has; say and test how OcuRush's classes get into the image before `Installer.Run` runs at build; the README names `OCURUSH_WEB_PORT` for a judge whose port 52773 is taken.
  - 1.4: decide `HumidityReading`'s record shape so the humidity KPI raises one issue per day (daily row, or payload JSON) and record it in the spine; list `RushLedger`'s and `HumidityReading`'s attributes in the spine before creating them, or give each a payload JSON attribute; add the installer step that enables IRIS BI for `/csp/sc`.

## Technical Decisions

- **One-command form (decided):** the installer runs at image build. A `Dockerfile` plus a `build:` section in `docker-compose.yml`; one `RUN` step starts IRIS, calls `Installer.Run(root, profile)` through `iris session IRIS -U SC`, and stops IRIS. The judge's command is `docker compose up -d --build --wait`. `root` is the fixed in-image folder `/opt/ocurush/`; the profile is the build argument `PROFILE`, from the environment variable `OCURUSH_PROFILE` (default `local`). Measured: databases live in the container's writable layer (survive `restart`, gone after `down`/`up`); `iris session` in a build step runs as `irisowner` with `%All` and no password, so the installer needs no shipped account's password. A first-start form was rejected (it would refetch the kit on every restart).
- **One installer (AD-15):** `OcuRush.Install.Installer.Run(root, profile)` (profiles `local`, `demo`, `test`; `root` holds `content/` and `web/`, stored in config, the only way paths are built). Docker, IPM and test stacks call only this; shell scripts only start containers and call it. Step order: service user and roles; enable IRIS BI for `/csp/sc`; fetch and verify the kit; fix the BOM file (lowercase file name, headers without spaces, YES/NO to 1/0); load with `SC.Core.Util.DataLoader` and check counts; custom objects; load and compile the cube classes from `src/OcuRush/BI/Late/` (outside the normal package compile; they fail with ERROR #5373 until their custom object exists); production items and settings; web applications; dashboard; `ActivateSeason`; reset to day 0 (the last three belong to later epics). Retry a cube build that fails on its lock (ERROR #20005).
- **One gateway (AD-1):** only `OcuRush.Product.*` calls the product, `Ens*` or `Security.*`. Product operations use the documented REST API (`/api/SC/...`) over loopback as `ocurushsvc`. In-process exceptions are lettered, each one gateway method naming its letter in its doc comment; those Epic 1 touches: (c) the dataset load via `DataLoader` (the Workbench route drops columns), (d) building our own cubes, (h) production configuration at install (`Ens.Config.*`, `Ens.Director`), (i) security setup at install (`Security.*` in `%SYS`). A unit test fails on any such in-process call without a letter or outside `OcuRush.Product.*`. Every call is logged (method, path, status, ms, run, day, event uid). A non-2xx reply becomes an error status with the product's message, its `ERROR #` prefix not repeated.
- **Service user:** `ocurushsvc`, random password, no forced change, only the product API roles needed; the password is stored as an interoperability credential.
- **Custom objects** are create-only and cannot be deleted, so names and shapes are final at first install: `RushEvent` (with a `payload` JSON attribute), `RushLedger`, `HumidityReading`, created through the data model API (the product names them `SC.Data.<Name>`). Called outside a REST request, the create implementation needs a `%response` object.
- **Production:** items added from one list via the `Ens.Config` API, idempotently, never by editing `SC.Core.BP.SCDefaultProduction`. Epic 1 adds `OcuRush Workflow` (`EnsLib.Workflow.Operation`, with its role) and sets the `Queue Issue Analysis` poll interval to 1 s; later stories append to the same list. A test restarts the production and checks the items and the poll interval remain (persistence is still unmeasured).
- **Web apps:** `/ocurush` (static) and `/ocurush/api`, unauthenticated, application role `OcuRushPlayer` with only the resources needed, never `%All`; `/ocurush/api` uses no CSP session. `GET /ocurush/api/health` answers `200` with the version (weather mode and seat status come later). API JSON is camelCase; errors are `{"error":{"code":"<kebab-code>","message":"<plain words>"}}`.
- **Throwaway stacks (AD-12):** compose projects named `ocr-<story-key>-<purpose>`, at most two at once, ports on 127.0.0.1, started and removed by `ci/stack.sh` (removed on failure too). `ci/gate.sh` is the local gate; `ci/install-test.sh` runs the README's commands verbatim and reports elapsed time and counts.
- **CI workflow:** `.github/workflows/amd64-install.yml` on `ubuntu-24.04`, triggers only on pushes to `ci-check/**` and `main`, `permissions: contents: read`, no secrets; runs the README's one command, then the health check (and later the play-through); it proves amd64 and does not gate stories.
- **Conventions:** classes `OcuRush.<Layer>.<Name>` at `src/OcuRush/<Layer>/<Name>.cls`, no `_`; production item, KPI and cube names start with `OcuRush`; globals only under `^OcuRush.*`; config in `OcuRush.Engine.Config`; no engine, gateway or Api code writes to the current device (log through `OcuRush.Engine.Log`); the only external requests are the kit fetch and the weather fetch, with an application-only `User-Agent`. Public text: plain US English, the owner is "the owner" (they/them), reference source cited by class and method, never pasted.

## Cross-Story Dependencies

- 1.1 is done: its stacks and the build-time one-command form shape 1.2's Dockerfile, README commands and install test, and 1.5's workflow.
- 1.2's install test and 1.5's workflow both run the README's commands verbatim, so 1.2 creates the minimal README install section.
- 1.3's gateway and service user are what 1.4 uses to create custom objects through the data model API.
- 1.4 fixes the create-only object shapes that Epic 2 (`RushEvent`, ledger) and Epic 3 (`HumidityReading`, one humidity issue per day) depend on; it starts the production item list that 2.5, 2.6 and 3.3 extend, and the IRIS BI enablement that Epic 7's dashboard needs.
- 1.5's first run comes right after Epic 1; it later also runs Epic 2's play-through.
