# Epic 1 Context: Install from a clean clone

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

A judge clones the repository, runs one command, and gets the contest image running with the contest kit fetched at its pinned commit, checked and loaded by the product's own loader, OcuRush's product objects in place (service user, production items, web applications, custom objects and their cubes) and a health route answering, on arm64 macOS and amd64 Linux. Every later epic installs and tests through this one installer on throwaway stacks, so the epic also delivers the stack scripts, the local gate and the one amd64 CI check. It must leave the gate trustworthy: a red gate or a red amd64 run means a real defect, never a flake. It also builds the one product gateway that every later story uses to reach the product.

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
- Timing: clean install to playable in at most 3 minutes after the image pull. The install test fails past 360 s; it measures about 30 s on arm64.
- A fresh install never prints "Install: done" with a product cube left unbuilt: it retries or fails with a plain message naming the cube.
- The unit suite passes repeatedly on a long-lived stack, not only on fresh ones.
- Public text: plain US English. The owner is "the owner" (they/them). Reference source is cited by class and method, never pasted.

## Technical Decisions

- **Install at image build.** The pinned image is the `Dockerfile` `FROM` line; compose has `build:` and no `image:`. One `RUN` starts IRIS, compiles only `OcuRush.Install.Installer`, calls `Run("/opt/ocurush/", PROFILE)` as `irisowner` (OS authentication), stops IRIS, and fails the build on an error. Profile from `OCURUSH_PROFILE`: `local` (default), `demo` or `test`; `ci/stack.sh` uses `test`. `Run` first loads and compiles every class under `root/src/OcuRush/` except `BI/Late/` and the installer.
- **Ordered, idempotent installer steps** (`Installer.STEPS`). The spine's order: service user and roles, enable BI for `/csp/sc`, fetch and check the kit, fix BOM, load and count, custom objects, compile `BI/Late/` cubes, production items, web applications (later epics append the dashboard, `ActivateSeason`, reset). 1.3 adds the service-user step after config; 1.6 adds custom objects and late cubes after the kit load. Each step prints a plain line, or `unchanged` on a re-run. Config lives in `^OcuRush.Config` through `OcuRush.Engine.Config` (holds `VERSION`).
- **Product cube builds.** The product's rebuild-all task reports success even when a cube's build lost its lock to the product's every-minute synch. So after each rebuild the gateway checks every cube's latest build row in the cube event log; a lost lock (#20005) is retried through `RetryOnLock` (at most 5 tries, 2 s apart), and any other failure stops the install naming the cube.
- **One product gateway (`OcuRush.Product.Gateway`).** Only `OcuRush.Product.*` calls `SC.*`, `Ens*` or `Security.*`. Product operations with a documented route go over loopback REST (`/api/SC/...`) as the service user. In-process exceptions are one gateway method each, whose doc comment names its letter; the ones this epic uses: (c) dataset load and product cube rebuild, (d) our cubes, (h) production configuration (`Ens.Config.*`, `Ens.Director`), (i) security setup in `%SYS` **and the service user's interoperability credential, stored at install and read by the gateway to sign in**. Letters (h) and (i) also cover test-support methods called only from `OcuRush.Test.*`; each names its letter, and the letter test checks no non-test class calls them. Tests get no package exemption: they reach product state only through lettered gateway methods or doubles. The gateway captures and discards product output; it never writes to the current device.
- **Gateway to Store.** The gateway may write `OcuRush.Store.CallLog` and nothing else in Store. `Gateway.Rest` logs one row per call (method, path, status, milliseconds, run, day, event uid when known); a non-2xx reply becomes an error holding the product's message once, without a repeated `ERROR #` prefix.
- **Service user and credential (1.3).** `ocurushsvc`: random password every run, no forced change, only the product API roles the gateway needs. Password stored only as the interoperability credential `OcuRushService`. `OcuRushPlayer` never holds `%Ens_Credentials` or any credential-store access. If the gateway must read the credential while serving a player request, it gains access for that one read only: a privileged routine application with `$SYSTEM.Security.AddRoles`, or a production business operation using its Credentials setting. Measure which works under the real `OcuRushPlayer` application on a throwaway stack and record it; if neither works, stop for the owner. Never widen the role.
- **Production.** Items and settings change only through `Ens.Config` plus `Ens.Director.UpdateProduction`, from the single list `OcuRush.Install.ProductionItems`. They survive production and container restarts. Compiling the product's production class drops them, so it is never compiled.
- **Web.** `/ocurush` (static, path-guarded) and `/ocurush/api` (`%CSP.REST`) are unauthenticated, `MatchRoles` exactly `:OcuRushPlayer` (`%DB_SC:R`), no resource, `UseSession = 0`. `GET /health` answers `200 {"status":"ok","version":...}`. Errors are `{"error":{"code","message"}}`. IRIS BI is enabled for `/csp/sc` only.
- **Custom objects (1.6).** `RushEvent` (with a `payload` JSON attribute), `RushLedger` and `HumidityReading`, created through the data model API via `Gateway.Rest` as `ocurushsvc`. Create-only, never deletable, so decide `HumidityReading`'s shape first (the KPI raises one issue per day) and record every attribute in the spine before creating. `BI/Late/` cubes compile only after the objects exist, and build through `RetryOnLock`.
- **amd64 CI.** `.github/workflows/amd64-install.yml`: push to `main` and `ci-check/**` only, `permissions: contents: read`, `ubuntu-24.04`, no secrets, `actions/checkout` pinned by SHA with `persist-credentials: false`; runs the README block, then `ci/health-check.sh`. `tests/ci/workflow.test.sh` pins its shape. It does not gate stories.
- **Testing.** Gating runs only on throwaway `ocr-<story-key>-<purpose>` stacks (at most two, 127.0.0.1, removed on failure, `OCR_STORY_KEY`), never on the dev slot. `ci/gate.sh` runs `shell`, `unit` (every `OcuRush.Test.*`; total must equal the declared `Test*` count) and `install`.
- **Spine edits** follow Rule 20 (memlog entry, `lint_spine.py` ok). An AD Rule cited by done stories is amended only by the owner.

## Cross-Story Dependencies

- **Done: 1.1, 1.2, 1.4, 1.5, 1.7.** Extend their work, don't copy it: stack scripts, gate, `Dockerfile`, `Installer`, `Gateway` (`RetryOnLock`, `RestartProduction`, cube-row checks, lettered test-support methods such as `Drift*` and `HostJobs`), `Engine.Config`, `ProductionItems`, test helpers `ScratchCase`, `KitDouble`, `GatewayDouble`, `CubeTaskDouble`, and `ci/install-test.sh`, `ci/readme-block.sh`, `ci/health-check.sh`.
- **1.3 is next, re-planned** after the owner's answers. Its spec predates 1.4, 1.5 and 1.7: re-plan against the current tree and re-letter existing test-support gateway methods under (h)/(i). Its letter test must decide its scope for gateway subclasses in `OcuRush.Test` (e.g. `GatewayDouble`). 1.2's partial-state test must stop writing `SC_Data` directly and use a lettered gateway method or a double.
- **1.6 waits on 1.3** for `Rest` and the service user. After 1.6 commits, the lead pushes the epic head to `ci-check/epic1-amd64` for a green amd64 run of the whole install. Building with REST calls during `docker build` is not yet measured.
- **Downstream:** 2.5, 2.6 and 3.3 append to `ProductionItems`; 2.7 adds the play-through to the workflow; 3.3 and 4.2 add health fields; Epic 2 widens `OcuRushPlayer` (never with credential access); 7.1 uses BI on `/csp/sc`; 8.1's `module.xml` version must equal `Engine.Config`'s; 8.3 completes the README.
