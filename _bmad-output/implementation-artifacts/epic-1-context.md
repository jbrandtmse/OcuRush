# Epic 1 Context: Install from a clean clone

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

A judge clones the repository, runs one command, and gets the contest image (`supplychainorchestrator-community:2026.1-1.7.3`, namespace `SC`) running with the contest kit fetched at its pinned commit, loaded with the product's own loader and checked, OcuRush's custom objects, cubes, production items and web applications in place, and a health route answering, on both arm64 macOS and amd64 Linux. This is the foundation every later epic installs and tests on, and it meets the contest's hard rule: ready to run from a clean clone in a fresh container, with the data fetched by the setup script and never committed.

## Stories

- Story 1.1: Throwaway stacks and the one-command form
- Story 1.2: The installer loads the supplied data
- Story 1.3: The product gateway and the service user
- Story 1.4: OcuRush's product objects and a health page
- Story 1.5: The amd64 install check on GitHub Actions

## Requirements & Constraints

- One command from a clean clone installs everything; it must work on arm64 macOS and amd64 Linux. Clean install to playable: at most 3 minutes after the image pull (spike measured 17 s).
- Kit: 17 CSV files at commit `90f15b90705043aab2cd79092db925acc3604a62`, each checked against a committed SHA-256 manifest; a mismatch or a short row count stops the install with a plain message. The product's loaders report success even when rows are rejected, so row counts are the real check (e.g. 120 inventory lots / 122,783 units, 1,777 supply shipments, 1,510 purchase orders, 110 shipments in transit).
- The installer is idempotent: a second run finishes without error and leaves counts unchanged.
- No CSV (kit or generated) is ever committed; `.gitignore` excludes `*.csv` outside test fixtures.
- Security: ports bind to 127.0.0.1 by default; no `%All` on any unauthenticated application; secrets never printed, logged or written to a file; no shipped account is changed. A fresh image answers 401 to REST until the shipped accounts' forced password change is cleared; whether the unauthenticated `/ocurush` apps work without changing a shipped account must be measured and recorded, and if not, stop with a question for the owner.
- Tests and installs run only on throwaway stacks, never as gate evidence on the dev slot.
- CI: one workflow, amd64 only, included Actions minutes only; more than 10 runs to get it green goes back to the planner.
- Readiness items routed here: create a minimal README install section (1.2; tests run its commands verbatim, Epic 8 completes it); confirm whether kit CSV headers load unchanged through the product's loader or need mapping (1.2); decide `HumidityReading`'s record shape so the humidity KPI raises one issue per day, and list `RushLedger`'s and `HumidityReading`'s attributes in the spine (or give each a payload JSON attribute) before creating them (1.4); add the step enabling IRIS BI for `/csp/sc` (1.4).

## Technical Decisions

- **One installer:** `OcuRush.Install.Installer.Run(root, profile)` (profiles `local`, `demo`, `test`; `root` holds `content/` and `web/`, stored in config, the only way paths are built). Docker, IPM and test stacks call only this; shell scripts just start containers and call it. Step order: service user and roles; enable IRIS BI for `/csp/sc`; fetch and verify kit; fix the BOM file (lowercase file name, headers without spaces, YES/NO to 1/0); load with `SC.Core.Util.DataLoader` and check counts; custom objects; load and compile cube classes from `src/OcuRush/BI/Late/` (outside the normal package compile; they fail with ERROR #5373 until the custom object exists); production items and settings; web applications; dashboard; `ActivateSeason`; reset to day 0 (the last three belong to later epics). Retry a cube build that fails on its lock (ERROR #20005).
- **One gateway (AD-1):** only `OcuRush.Product.*` calls the product, `Ens*` or `Security.*`. Product operations use the documented REST API (`/api/SC/...`) over loopback as `ocurushsvc`. In-process exceptions are lettered, each one gateway method naming its letter in its doc comment; the ones Epic 1 touches: (c) the dataset load via `DataLoader`, (d) building our own cubes, (h) production configuration at install (`Ens.Config.*`, `Ens.Director`), (i) security setup at install (`Security.*` in `%SYS`). A unit test fails on any in-process `SC.*`/`Ens*`/`Security.*` call without a letter or outside `OcuRush.Product.*`. Every call is logged (method, path, status, ms, run, day, event uid). Non-2xx becomes an error status with the product's message, without a repeated `ERROR #` prefix.
- **Service user:** `ocurushsvc`, random password, no forced change, only the product API roles needed; password stored as an interoperability credential.
- **Custom objects** are create-only and cannot be deleted: names final at first install: `RushEvent` (with a `payload` JSON attribute), `RushLedger`, `HumidityReading`, created through the data model API (the product names them `SC.Data.<Name>`). Outside a REST request the create implementation needs a `%response` object.
- **Production:** items added from one list via the `Ens.Config` API, idempotently, never by editing `SC.Core.BP.SCDefaultProduction`. Epic 1 adds `OcuRush Workflow` (`EnsLib.Workflow.Operation`, with its role) and sets `Queue Issue Analysis` poll interval to 1 s; later stories append to the same list. A test restarts the production and checks items and the poll interval persist (persistence across restart is still unmeasured).
- **Web apps:** `/ocurush` (static) and `/ocurush/api`, unauthenticated, application role `OcuRushPlayer` with only needed resources; `/ocurush/api` uses no CSP session. `GET /ocurush/api/health` answers `200` with the version (weather mode and seat status come later). API JSON is camelCase; errors are `{"error":{"code":"<kebab-code>","message":"<plain words>"}}`.
- **Throwaway stacks (AD-12):** compose projects named `ocr-<story-key>-<purpose>`, at most two at once, ports on 127.0.0.1 on free ports, started and removed by committed `ci/` scripts (removed on failure via trap). `ci/gate.sh` is the local gate entry point; `ci/install-test.sh` runs the README's commands verbatim and reports elapsed time and counts.
- **One-command form** (install at image build, first start, or a wrapper) is deliberately deferred to Story 1.1: measure how the image keeps durable data (the slot's manager directory is `/durable/iris/mgr`), decide, and mark the spine's Deferred item resolved.
- **CI workflow:** `.github/workflows/amd64-install.yml` on `ubuntu-24.04`, triggers only on pushes to `ci-check/**` and `main`, `permissions: contents: read`, no secrets; runs the README's one command then the health check (and later the play-through); proves amd64, does not gate stories.
- **Conventions:** classes `OcuRush.<Layer>.<Name>` at `src/OcuRush/<Layer>/<Name>.cls`, no `_`; item, KPI and cube names start with `OcuRush`; globals only under `^OcuRush.*`; config in `OcuRush.Engine.Config`; no engine/gateway/Api code writes to the current device (log via `OcuRush.Engine.Log`); external requests only the kit fetch and the weather fetch, with an application-only `User-Agent`. Repository folders follow the spine's Structural Seed. Public text: plain US English, owner is "the owner" (they/them), reference source cited by class and method, never pasted.

## Cross-Story Dependencies

- 1.1 comes first: every later story installs and tests on its stacks, and its one-command decision shapes 1.2's README commands and 1.5's workflow.
- 1.2's install test and 1.5's workflow both run the README's commands verbatim, so 1.2 must create the minimal README install section.
- 1.3's gateway and service user are what 1.4 uses to create custom objects through the data model API.
- 1.4 decides the create-only object shapes that Epic 2 (`RushEvent`, events and ledger) and Epic 3 (`HumidityReading`, humidity KPI with one issue per day) depend on; it establishes the production item list that 2.5, 2.6 and 3.3 extend, and the BI enablement Epic 7's dashboard and viewer account rely on.
- 1.5 runs right after Epic 1 completes; it later also runs the play-through from Epic 2.
