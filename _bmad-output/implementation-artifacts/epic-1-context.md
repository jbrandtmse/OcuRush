# Epic 1 Context: Install from a clean clone

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

A judge clones the repository, runs one command, and gets the contest image (`supplychainorchestrator-community:2026.1-1.7.3`, namespace `SC`) running with the contest kit fetched at its pinned commit, loaded with the product's own loader and checked, OcuRush's service user, custom objects, cubes, production items and web applications in place, and a health route answering, on both arm64 macOS and amd64 Linux. This is the base every later epic installs and tests on, and it meets the contest's hard rule: ready to run from a clean clone in a fresh container, with the data fetched by the setup and never committed. Stories 1.1 and 1.2 are done; 1.3 to 1.5 remain.

## Stories

- Story 1.1: Throwaway stacks and the one-command form (done)
- Story 1.2: The installer loads the supplied data (done)
- Story 1.3: The product gateway and the service user
- Story 1.4: OcuRush's product objects and a health page
- Story 1.5: The amd64 install check on GitHub Actions

## Requirements & Constraints

- One command from a clean clone installs everything, on arm64 macOS and amd64 Linux; clean install to playable at most 3 minutes after the image pull (measured on arm64: 28 to 35 s build-to-healthy). The install test fails past 360 s.
- The installer is idempotent: a second run succeeds and changes no counts. Kit row counts are the real check (loaders report success even when rows are rejected).
- No CSV (kit or generated) is ever committed or enters the build context.
- Security: ports bind to 127.0.0.1; no `%All` on an unauthenticated application; secrets never printed, logged or written to a file; no shipped account changed or its password used. A fresh image answers 401 to REST until the shipped accounts' forced password change is cleared, so whether unauthenticated `/ocurush` apps work without changing a shipped account must be measured on a throwaway stack and recorded; if not, stop with a question for the owner (the spine's one Open Question).
- Gating tests and installs run only on throwaway `ocr-*` stacks (at most two); the dev slot is for loading, compiling and trying, never gate evidence.
- CI: one workflow, amd64 only, included Actions minutes only; more than 10 runs to get it green goes back to the planner.
- Ledger items still open in this epic:
  - 1.3: decide whether test classes may query product tables outside the gateway (a test class already runs rolled-back SQL on `SC_Data`); the gateway-boundary test enforces the answer, and any exemption is written into the spine.
  - 1.4: decide `HumidityReading`'s record shape so the humidity KPI raises one issue per day (daily row or payload JSON); list `RushLedger`'s and `HumidityReading`'s attributes in the spine before creating them, or give each a payload JSON attribute; add the installer step that enables IRIS BI for `/csp/sc`.
  - 1.5: change the README's port-override line for `sudo` users to `sudo OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait` (sudo drops a variable set before it).

## Technical Decisions

- **One-command form (resolved):** install at image build. The judge runs `docker compose up -d --build --wait`. The pinned image is the `Dockerfile`'s `FROM`; the compose service has `build:` and no `image:`. One `RUN` starts IRIS, compiles only `OcuRush.Install.Installer`, calls `Run("/opt/ocurush/", PROFILE)` through `iris session IRIS -U SC` (as `irisowner`, `%All`, no password), stops IRIS, and fails the build with the installer's plain message on error. `Run` first loads and compiles every class under `root/src/OcuRush/` except `BI/Late/` and the installer itself: that is the one definition of the package's normal compile (IPM later calls the same `Run`). Profile comes from `OCURUSH_PROFILE` (default `local`); `ci/stack.sh` builds with profile `test` unless `OCR_STACK_PROFILE` says otherwise. State lives in the container's writable layer: it survives `restart`, not `down`/`up`.
- **One installer (AD-15):** `Run(root, profile)` (profiles `local`, `demo`, `test`) runs an ordered list of step methods; later stories insert theirs at AD-15's positions: service user and roles (1.3); enable IRIS BI for `/csp/sc`; kit fetch, verify, BOM fix, load, counts, product cubes (done); custom objects; load and compile the `BI/Late/` cube classes (they fail with ERROR #5373 until their custom object exists); production items and settings; web applications; dashboard; `ActivateSeason`; reset to day 0 (the last three belong to later epics). `root` and profile live in config (`OcuRush.Engine.Config`, `^OcuRush.Config`); later stories add keys there.
- **One gateway (AD-1):** only `OcuRush.Product.*` calls `SC.*`, `Ens*` or `Security.*`. Product operations use the documented REST API (`/api/SC/...`) over loopback as `ocurushsvc`. In-process exceptions are lettered, one gateway method each, naming its letter in its doc comment; Epic 1 uses (c) the dataset load and product cube rebuild, (d) building our own cubes, (h) production configuration (`Ens.Config.*`, `Ens.Director`), (i) security setup (`Security.*` in `%SYS`). The gateway writes nothing to the current device (product loaders and cube tasks print; capture and discard). 1.3 adds REST, a call log (method, path, status, ms, run, day, event uid), non-2xx replies as error statuses without a repeated `ERROR #` prefix, and the unit test that fails on any unlettered in-process call or one outside `OcuRush.Product.*`.
- **Service user:** `ocurushsvc`, random password, no forced change, only the product API roles the gateway needs; password stored as an interoperability credential.
- **Custom objects** are create-only and cannot be deleted: `RushEvent` (with a `payload` JSON attribute), `RushLedger`, `HumidityReading`, created through the data model API (the product names them `SC.Data.<Name>`); outside a REST request the create implementation needs a `%response` object.
- **Production:** items from one list via the `Ens.Config` API, idempotently, never by editing the product's production class. 1.4 adds `OcuRush Workflow` (`EnsLib.Workflow.Operation`, with its role) and sets `Queue Issue Analysis` polling to 1 s; 2.5, 2.6 and 3.3 append. A test restarts the production and checks items and poll interval remain (persistence still unmeasured).
- **Web apps:** `/ocurush` (static) and `/ocurush/api`, unauthenticated, role `OcuRushPlayer` with only needed resources, never `%All`; `/ocurush/api` uses no CSP session. `GET /ocurush/api/health` answers `200` with the version. API JSON camelCase; errors `{"error":{"code":"<kebab-code>","message":"<plain words>"}}`.
- **Gate:** `ci/gate.sh` runs suites `shell`, `unit`, `install`. `unit` (`ci/unit-test.sh`) runs every `OcuRush.Test.*` class compiled into a built stack and fails if fewer `Test*` methods ran than declared; `install` (`ci/install-test.sh`) runs the README's marked install block verbatim. Stack names are `ocr-${OCR_STORY_KEY:-gate}-<purpose>`. New suites are appended to the gate's list.
- **CI workflow (1.5):** `.github/workflows/amd64-install.yml` on `ubuntu-24.04`, triggers only on pushes to `ci-check/**` and `main`, `permissions: contents: read`, no secrets; runs the README's one command, then the health check (later the play-through); proves amd64, does not gate stories; the green run's link is recorded in the story.
- **Conventions:** classes `OcuRush.<Layer>.<Name>` at `src/OcuRush/<Layer>/<Name>.cls`, no `_`; production item, KPI and cube names start with `OcuRush`; globals only under `^OcuRush.*`; logging through `OcuRush.Engine.Log`, never the current device; only external requests are the kit and weather fetches, `User-Agent` naming only the application. Product defects to step around: retry a cube build on its lock (ERROR #20005); guard percentage KPIs against a zero denominator; never list a custom-object KPI through the listings call. Public text: plain US English, the owner is "the owner" (they/them), reference source cited by class and method, never pasted.

## Cross-Story Dependencies

- 1.1 and 1.2 delivered the stacks, gate, Dockerfile/compose build, the installer's step list, `Engine.Config`, the gateway (letter (c) methods) and the README install block; 1.3 and 1.4 extend these classes and scripts rather than adding parallel ones.
- 1.3's gateway REST and service user are what 1.4 uses to create custom objects through the data model API.
- 1.4 fixes the create-only object shapes that Epic 2 (`RushEvent`, ledger) and Epic 3 (`HumidityReading`, one humidity issue per day) depend on; it starts the production item list 2.5, 2.6 and 3.3 extend, and the IRIS BI enablement Epic 7's dashboard needs.
- 1.5 runs the README's marked command, so any README change (the `sudo` line) lands with it; its first run comes right after Epic 1 and later also runs Epic 2's play-through.
- 2.2 decides how a repeat `Run` treats a loaded season: today a kit table with more rows than the manifest counts as partly loaded and stops the install.
