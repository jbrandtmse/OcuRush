---
title: 'Story 1.2: The installer loads the supplied data'
type: 'feature'
created: '2026-12-03'
status: 'done'
baseline_revision: '91d7ce5053db3dac9bed411c5fc062deb49ad0b6'
baseline_commit: '91d7ce5053db3dac9bed411c5fc062deb49ad0b6'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/.claude/rules/iris-mcp-objectscript-pre-write.md'
warnings: [oversized]
deferred:
  - summary: >-
      A repeat Run on an instance whose first cube build failed finds the kit loaded and skips the cubes.
    evidence: |-
      StepLoadKit returns at "already loaded" before BuildProductCubes; the lock-failure message now says to remove the instance and install again. A cubes-built flag in ^OcuRush.Config would let a repeat run finish the cubes, but it changes how stored config is kept (veto-window item) and the spec's second-run wording.
    location: >-
      src/OcuRush/Install/Installer.cls StepLoadKit
    severity: low
  - summary: >-
      The build-bound test asserts no built image right after the kill, before a daemon that kept building could tag one.
    evidence: |-
      tests/ci/stack.test.sh checks image absence within seconds of the timeout; a plain kill of the build instead of the process-tree kill would pass until the daemon finishes (about 30 s).
    location: >-
      tests/ci/stack.test.sh (build bound case)
    severity: low
  - summary: >-
      Kit.Fetch's retry loop and its failure message have no unit test, and the gateway's no-device-output rule has no capture test.
    evidence: |-
      The manifest's base URL is fixed, so no test can make Fetch fail end to end; a seam (a base URL argument defaulting to the manifest) is needed. LoadKit and BuildProductCubes redirect product output to a file; no test redirects the device around them.
    location: >-
      src/OcuRush/Install/Kit.cls Fetch; src/OcuRush/Product/Gateway.cls CaptureStart
    severity: low
  - summary: >-
      ci/install-test.sh checks elapsed time only after the README command returns, so a hung build is not cut off at 360 s.
    evidence: |-
      The stack.sh bound (900 s) is not used by the README command; a hang ends only when the CI job itself times out.
    location: >-
      ci/install-test.sh
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** The judge's one command (`docker compose up -d --build --wait`, decided in 1.1) has nothing to build: there is no `Dockerfile`, no installer and no README install section, so a clean clone gets the bare product with empty `SC_Data` tables instead of the contest kit, fetched at its pinned commit, checked and loaded.

**Approach:** Add the `Dockerfile` and the compose `build:` section, `OcuRush.Install.Installer.Run(root, profile)` with its kit steps (fetch the 17 files at commit `90f15b90705043aab2cd79092db925acc3604a62`, verify each against a committed SHA-256 manifest, fix the BOM file, load with `SC.Core.Util.DataLoader` through the product gateway, check row counts, rebuild the product's cubes with a lock retry), the README's minimal install section, `ci/install-test.sh` (the README's commands verbatim), `ci/unit-test.sh` (the `OcuRush.Test.*` classes on a stack), and the `ci/stack.sh` fixes the build needs (DW-16).

## Boundaries & Constraints

**Always:**
- `Run(root, profile)` is the only install entry (AD-15): the Dockerfile's one `RUN` starts the instance, compiles `OcuRush.Install.Installer` alone, calls `Run("/opt/ocurush/", <PROFILE>)`, stops the instance, and fails the build (non-zero) with the installer's plain message when `Run` returns an error. `Run` first loads and compiles every `.cls` under `root/src/OcuRush/` except `BI/Late/` and the Installer class itself (the one definition of the package's normal compile, DW-19), then runs its steps.
- Idempotent: a second `Run` in the same instance succeeds, does not refetch files whose hashes match, skips the load when every kit table already holds its manifest count, and leaves counts unchanged.
- Only `OcuRush.Product.Gateway` calls `SC.*` (AD-1): the 17 loader calls, the kit table counts (SQL on `SC_Data`) and the product cube rebuild are gateway methods whose doc comments name letter (c); the gateway writes nothing to the current device (the loaders' terminal output is captured or discarded, per the pre-write checklist).
- The kit is fetched with Embedded Python's standard library (`urllib.request`, HTTPS), `User-Agent` `OcuRush` only, from `https://raw.githubusercontent.com/isc-chlangle/sc-developer-contest-setup/<commit>/dataset/<file>`, into a folder under the instance's manager directory, never under `root` and never in the repository.
- Every failure message is plain US English and names the file or table, what was expected and what was found; no `ERROR #` prefix doubled.
- Stacks, builds and tests run only on throwaway `ocr-*` projects bound to 127.0.0.1 (AD-12); the dev slot `ocurush-slot-a` (namespace `SC`) is only for compiling and trying.
- Install time stays within AD-17: the install test fails past 360 s (twice the 3-minute target).

**Never:**
- No CSV (kit, fixed BOM or other) is committed or enters the build context; no `*.csv` rule is weakened.
- No `image:` key beside `build:` (Compose would tag the built image with the upstream pin); the pin lives in the Dockerfile's `FROM`.
- No `LoadData` (it also calls `LoadSLA` and `LoadProductSupplier`, whose files the kit does not have); no deletion of product data (`DeleteAll`, `PurgeData`) by the installer; no SSL configuration created in `%SYS`.
- Not in this story: service user, roles, gateway REST and call logging (1.3); IRIS BI enablement, custom objects, cubes of ours, production items, web apps, health route, viewer account (1.4); the CI workflow (1.5); profile-specific config beyond storing `root` and `profile` (later epics).
- No shipped account changed or its password used (AD-13); no `rm` on a computed path in a tool call (Rule 22).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Install, happy path | Clean scratch tree, README command, profile unset | Build log shows plain progress lines: 17 files fetched and verified, BOM fixed, loaded, 17 counts match, product cubes built; container healthy; `^OcuRush.Config` holds root `/opt/ocurush/` and profile `local` | none |
| Hash mismatch | Manifest hash of one file altered (scratch tree) | Build fails non-zero; output names the file and says it does not match the manifest; nothing loaded | stack/test removes what it started |
| File missing or fetch fails | Verify on a folder lacking a file; unreachable URL | Error naming the file (and the HTTP status or reason) | `Run` returns the error; build fails |
| Short count | A table holds fewer rows than the manifest | Error: `<table> holds <n> rows; the kit has <m>` | install stops |
| Second run | `Run` again in the running container | Succeeds, says already loaded, no refetch, counts unchanged | none |
| Partly loaded | Kit tables neither all empty nor all at manifest counts | Stops naming the first table out of line; deletes nothing | install stops |
| Cube lock | Build attempt returns ERROR #20005 | Retried (at most 5 attempts, 2 s apart); success after a retry is success; another error is returned at once; 5 lock failures return a plain message | as stated |
| Bad profile | `Run(root, "nosuch")`; `OCR_STACK_PROFILE=nosuch ci/stack.sh up ...` | Error naming `local`, `demo`, `test`; config unchanged / refused before any docker call | non-zero |
| Class set | Scratch tree with `BI/Late/X.cls`, `Install/Installer.cls`, `Engine/Y.cls` | The class-file list holds only `Engine/Y.cls` | none |
| Build bound (DW-16) | `OCR_STACK_BUILD_TIMEOUT=1 ci/stack.sh up ...` | Fails saying the build passed its time limit; no container, network or built image of that project left | non-zero |
| Built image removed (DW-16) | `down` after `up`; `down` after a `compose build` with no container | Image `<project>-iris` gone; the pinned base image still present | exit 0 |
| Build context (DW-18) | Scratch tree with `content/x.csv`, `web/dist/a.js`, `src/OcuRush/.DS_Store` | Context listing has none of them and has `src/OcuRush/Install/Installer.cls` | test fails otherwise |
| Install test (integration) | `ci/install-test.sh` | Runs the README's marked block verbatim in a scratch tree from `git ls-files -co --exclude-standard`, with `COMPOSE_PROJECT_NAME=ocr-<key>-install`, `OCURUSH_WEB_PORT=` empty, `OCURUSH_PROFILE` unset; prints `elapsed=<s>`, whether the install step ran, the 17 counts; runs `Run` again and compares counts; removes the stack and image | non-zero on any miss, missing markers or > 360 s |

</intent-contract>

## Code Map

- `docker-compose.yml` -- service `iris`; replace `image:` with `build:` (context `.`, args `PROFILE: ${OCURUSH_PROFILE:-local}`, `INSTALL_STAMP: ${OCURUSH_INSTALL_STAMP:-}`); keep the port line and healthcheck byte-for-byte.
- `ci/stack.sh` -- `compose()` (line ~31) sets env; `down_project` uses `down -v --remove-orphans --rmi local`; `project_exists` checks containers, networks, volumes only; `cmd_up` runs `up -d --build --wait`. DW-16 changes land here.
- `ci/gate.sh` -- `SUITES="shell"`; add `suite_unit`, `suite_install` the documented way.
- `tests/ci/lib.sh` (`check`, `finish`, `out_has`), `tests/ci/repo.test.sh` (`IMAGE_PIN`, `image_is_pinned` reads compose `.services.iris.image` at line ~53), `tests/ci/stack.test.sh` (`IMAGE=` from compose at line 20; "the pinned image survives down" line ~184) -- these assert the old compose shape and must read the pin from the Dockerfile's `FROM` instead (shared surface).
- `README.md` -- 10-byte stub (`# OcuRush`).
- `src/OcuRush/{Install,Product,Engine,Test}/` -- empty seed folders (`.gitkeep`).
- `docs/handoff/platform-facts.md` -- "The data" bullet "The CSV headers do not match the product's column names; they need mapping." (DW-13 correction target).
- `_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md` -- `## Deferred`, first bullet "The one-command form (resolved)" (line ~309).
- `irislib/SC/Core/Util/DataLoader.cls` -- deployed stub: `LoadLocation`, `LoadCarrier`, `LoadProduct`, `LoadBOM`, `LoadCustomer`, `LoadSupplier`, `LoadInventoryThreshold`, `LoadProductInventory`, `LoadSalesOrder`, `LoadSalesOrderLine`, `LoadSalesShipment`, `LoadSalesShipmentLine`, `LoadPurchaseOrder`, `LoadPurchaseOrderLine`, `LoadSupplyShipment`, `LoadSupplyShipmentLine`, `LoadDemandPlan` (each `(filedir) As %Status`).
- `irislib/SC/Core/Tasks/BuildCubes.cls` -- deployed stub, task `RebuildAllCubes`, `Method OnTask() As %Status`; product cubes in `irislib/SC/Core/Analytics/Cube/` (fallback: `%DeepSee.Utils` build per cube).
- `irislib/SC/Data/*.cls` -- the `SC_Data` tables the counts read.
- Measured while planning (slot `ocurush-slot-a`, namespace `SC`, and a host fetch to the session scratchpad; see Design Notes): file names each loader reads, the kit's hashes and data-row counts, the HTTPS fetch route.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Install/KitManifest.cls` -- XData JSON: commit, base URL, and per file in load order: `file`, `sha256`, `rows`, `loader`, `table`, plus `loadAs` for the BOM -- the committed manifest; values from Design Notes, re-derived by a fresh fetch in this stage (they must match).
- `src/OcuRush/Engine/Config.cls` -- class methods to set and read `root` and `profile` in `^OcuRush.Config` -- AD-15 "root stored in config"; later stories add keys.
- `src/OcuRush/Product/Gateway.cls` -- `LoadKit(dir)`, `KitTableCounts(.counts)`, `BuildProductCubes()` (prefer `SC.Core.Tasks.BuildCubes`'s `OnTask`, confirmed on the slot; it builds every product cube and reports a failure), and `RetryOnLock(class, method, maxAttempts, pauseSeconds)` used by it; each doc comment names letter (c); no device output -- AD-1; 1.3 extends this class with REST and logging.
- `src/OcuRush/Install/Kit.cls` -- `Fetch(dir)` (Embedded Python, skip a present file whose hash matches, 30 s timeout, 2 attempts), `Verify(dir)`, `PrepareLoad(kitDir, loadDir)` (copies the 16 files, writes the fixed `bom.csv`: lowercase name, header spaces removed, `Is Alternate` YES/NO to 1/0, CRLF kept), `State()` (empty / loaded / partial from gateway counts), `CheckCounts(.expected)`, `Report()` (one `<file> <table> <count>` line each) -- the kit steps, writing plain progress lines.
- `src/OcuRush/Install/Installer.cls` -- `Run(root, profile) As %Status`: validate profile and root, `ClassFiles(root, .list)` + load/compile them, store config, then the kit steps (skip load when loaded, stop when partial, load + check + cubes when empty); structured as an ordered list of step methods so 1.3/1.4 insert theirs at AD-15's positions.
- `Dockerfile` -- `FROM` the pin; `ARG PROFILE=local`, `ARG INSTALL_STAMP=`; `COPY --chown=irisowner:irisowner` `src`, `content`, `web` to `/opt/ocurush/`; one `RUN` as in Boundaries (reference `INSTALL_STAMP` in it so a new value reruns only that step); keep the base image's user and entrypoint.
- `.dockerignore` -- exclude everything except `src/`, `content/`, `web/`, `Dockerfile`, then exclude inside them every pattern `.gitignore` ignores there (`*.csv`, `.DS_Store`, `node_modules/`, `web/dist*/`, `web/.angular/`, `web/src/generated/`, `web/test-results/`, `web/playwright-report/`, `__pycache__/`, `*.pyc`) -- DW-18.
- `docker-compose.yml` -- as in Code Map -- DW-16 (`image:` beside `build:`).
- `ci/stack.sh` -- `OCR_STACK_PROFILE` (default `test`, `local|demo|test`, refused otherwise before any docker call) exported as `OCURUSH_PROFILE`; build first with `compose build` bounded by `OCR_STACK_BUILD_TIMEOUT` (default 900 s, positive integer, portable watchdog: no GNU `timeout`), then `up -d --no-build --wait`; `down` (and the failure trap) also removes the image `<name>-iris` when present, even with no container; new verb `names` prints the `ocr-*` projects -- DW-16.
- `src/OcuRush/Test/Kit.cls`, `src/OcuRush/Test/Installer.cls` -- `%UnitTest.TestCase` classes, each creating and removing its own scratch folder and state: Verify pass / altered byte / missing file; `PrepareLoad`'s BOM output on a written sample; `CheckCounts` with one expected count raised by 1; partial state inside `TSTART`/`TROLLBACK`; `RetryOnLock` against test doubles in the test class (fails with ERROR #20005 once then succeeds; another error; always #20005); `Run` with a bad profile; `ClassFiles` on a scratch tree -- the matrix rows below the integration level.
- `ci/unit-test.sh` -- `ci/stack.sh up ${OCR_STORY_KEY:-gate} unit`, run every `OcuRush.Test.*` class already compiled in the image through `%UnitTest.Manager` via `docker compose exec -T iris iris session IRIS -U SC`, print per-class and total pass/fail, fail if any failed or if fewer `Test*` methods ran than `src/OcuRush/Test/*.cls` declares; trap removes the stack.
- `README.md` -- DW-6, DW-20: after the title, `## Install`: requirements (Docker with the `docker compose` plugin v2 or later; disk and memory for the 6.5 GB image and about 2.3 GB in use; arm64 or amd64; if your Docker needs `sudo`, put it before each `docker` command); "Clone this repository, then from its folder run:" and the marked block holding only `docker compose up -d --build --wait`; one sentence on what the first run does (fetch at the pinned commit, SHA-256 check, product loader, row counts, a plain message on failure); port 52773 taken: `OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait`; remove: `docker compose down --rmi local`. Claims only what this story delivers; 8.3 completes it.
- `ci/install-test.sh` -- the matrix row "Install test"; extracts the fenced block between `<!-- install-commands -->` and `<!-- /install-commands -->` in `README.md`; enforces the two-project cap with `ci/stack.sh names`; sets `OCURUSH_INSTALL_STAMP` to a fresh value so the install step runs; counts through `Kit.Report()` checked against the manifest; trap calls `ci/stack.sh down`.
- `ci/gate.sh` -- `SUITES="shell unit install"`; `suite_unit` runs `ci/unit-test.sh`, `suite_install` runs `ci/install-test.sh`.
- `tests/ci/repo.test.sh`, `tests/ci/stack.test.sh` -- read the pin from the Dockerfile `FROM`; add: compose has `build:` and no `image:`, the `PROFILE` arg defaults to `local`; stack rows for profile refusal, build bound, built image removed (both cases), default profile `test` read back from `^OcuRush.Config` in the smoke stack.
- `tests/ci/build.test.sh` -- context probe (builds `ocr-1-2-ctxprobe:local` from the pin with `COPY . /ctx` in a scratch tree, lists files with `docker run --rm`, removes the image by literal name) and the hash-mismatch build (scratch tree, one manifest hash altered, `docker compose -p ocr-1-2-buildtest-badhash build` fails and prints the file's name; removed after).
- `docs/handoff/platform-facts.md` -- DW-13: replace the mapping bullet with the measured route: `SC.Core.Util.DataLoader` maps the kit's headers itself and loads the kit unchanged except the BOM fix; a direct `LOAD DATA`, the data API or the Workbench route needs mapping (confirmed by Story 1.2).
- `ARCHITECTURE-SPINE.md` -- Rule 20: append to the resolved Deferred item "The one-command form": the pin moves to the Dockerfile's `FROM` and the service has no `image:`; the `RUN` compiles only `OcuRush.Install.Installer` and calls `Run`, whose first act loads and compiles every class under `root/src/OcuRush/` except `BI/Late/` (the one definition of the package's normal compile; 8.1's IPM path calls the same `Run`); refresh `updated:`; `memlog.py append --type decision`; `lint_spine.py` must report `"ok": true`.

**Acceptance Criteria:**
- Given a clean scratch tree of the repository, when the README's marked command runs, then the build fetches the 17 kit files at the pinned commit, verifies each against the manifest, fixes the BOM, loads them with `DataLoader` through the gateway, finds each table at its manifest count (e.g. `SC_Data.ProductInventory` 120, `SC_Data.SupplyShipment` 1,777) and rebuilds the product cubes, and the instance is healthy.
- Given a manifest whose hash for one file differs from the fetched bytes, when the image builds, then the build fails with a message naming that file.
- Given an installed instance, when `Run` runs again, then it finishes without error and every count is unchanged.
- Given `ci/install-test.sh`, when it runs, then it prints the elapsed time and the 17 counts, fails past 360 s, and leaves no `ocr-*` container, network, volume or built image; and `git ls-files` lists no `*.csv` outside test fixtures.
- Given `ci/gate.sh`, when run with no arguments, then it runs `shell`, `unit` and `install` and prints one line each.
- Given the spine after this story, when `lint_spine.py` runs, then it reports `"ok": true` and the Deferred item says how classes are loaded before `Run`.

### Review Findings

Code review 2026-12-03, first review, tier `full-opus`, layers Blind Hunter, Edge Case Hunter, Verification Gap and Acceptance Auditor (44 raw findings; 9 rejected; the other 26 grouped into entries: 0 high, 10 medium, 16 low; 22 patched, 4 filed in the ledger). Each entry gives severity, fix-risk and footprint.

- [x] [Review][Patch] (medium; fix-risk low; in-story; DW-22) A repeat `Run` after a failed cube build found the kit loaded and skipped the cubes, and the lock message, worded for the kit inside the general `RetryOnLock`, told the user to reinstall. `Installer.BuildProductCubes` now records `productCubesBuilt` in `^OcuRush.Config` (through `Config.ProductCubesBuilt`/`SetProductCubesBuilt`), `StepLoadKit` builds the cubes when the kit is loaded but the record is 0, and the remedy text moved to the Installer. Test `TestLoadStepBuildsCubesAnEarlierRunLeftUnbuilt`. [src/OcuRush/Install/Installer.cls:135, src/OcuRush/Product/Gateway.cls:102]
- [x] [Review][Patch] (medium; fix-risk med; in-story; DW-25, AC 4) `ci/install-test.sh` checked the 360 s bound only after the README command returned. The watchdog now lives in `ci/bounded.sh` (`run_bounded`), shared by `ci/stack.sh`'s build bound and the install test, which stops the README command at `OCR_INSTALL_LIMIT` (default 360). Test in `tests/ci/build.test.sh` ("the install test's time limit"). [ci/install-test.sh:95]
- [x] [Review][Patch] (low; fix-risk low; in-story) After the TERM pass killed the build's subshell, the watchdog was killed before its KILL pass, and survivors were no longer findable as descendants. `run_bounded` now saves the process list before TERM and lets the watchdog finish. [ci/bounded.sh:20]
- [x] [Review][Patch] (medium; fix-risk low; in-story; AC 1) The cube check passed by timing and covered one cube. Measured on a throwaway stack with no rebuild: the product's minute `SC_MasterTask` filled all five kit cubes from the load's sync entries 65 s after start. The check now reads each kit cube's latest build in IRIS BI's cube event log (`%DeepSee_CubeManager.CubeEvent`) and expects its table's row count, for ProductInventory, SalesOrder, SalesOrderLine, SalesShipment and SupplyShipment. [ci/install-test.sh:147]
- [x] [Review][Patch] (medium; fix-risk low; in-story; AC 4) Nothing checked that the install test leaves no container, network, volume or built image. The cleanup now fails the test when any is left. [ci/install-test.sh:27]
- [x] [Review][Patch] (medium; fix-risk low; in-story) A class that does not compile had no test proving it fails the build. Added a `tests/ci/build.test.sh` case with a broken class in a scratch copy. [tests/ci/build.test.sh]
- [x] [Review][Patch] (medium; fix-risk low; in-story) `Kit.Fetch` downloading again a present file that differs from the manifest had no test. Added `TestFetchReplacesAnAlteredFile`. [src/OcuRush/Test/Kit.cls]
- [x] [Review][Patch] (medium; fix-risk low; in-story; second half of DW-24) `BuildProductCubes` keeping the device silent had no test. Measured: the product's cube task prints every cube's progress. Added `TestBuildProductCubesWritesNothingToTheCurrentDevice`. [src/OcuRush/Test/Kit.cls]
- [x] [Review][Patch] (medium; fix-risk low; in-story; Rule 2) `OcuRush.Test.Kit` and `OcuRush.Test.Installer` each carried the same `Dirs`, `NewDir` and `OnAfterOneTest`. Both now extend the abstract `OcuRush.Test.ScratchCase`, which the test manager skips. The three device-capture tests share `CallCaptured`. [src/OcuRush/Test/ScratchCase.cls]
- [x] [Review][Patch] (low; fix-risk low; in-story; DW-18) `.dockerignore` lacked `.gitignore`'s `.env`, `.env.*`, `.vscode/settings.json`, `*.code-workspace` and `.memlog.md`, and its other patterns had no probe. Added the patterns and the probes. [.dockerignore:10]
- [x] [Review][Patch] (low; fix-risk low; in-story) The install clock could include the 6.5 GB base-image pull. The pinned image is now pulled before the clock starts (AD-17 counts "after the image is pulled"). [ci/install-test.sh:81]
- [x] [Review][Patch] (low; fix-risk low; in-story) `ci/unit-test.sh` hid `OnBeforeAllTests` messages when fewer methods ran than declared. It now prints the `LogStateStatus` lines. [ci/unit-test.sh:60]
- [x] [Review][Patch] (low; fix-risk low; in-story) `RetryOnLock` makes the product call but named no letter. Its doc comment now names (c) for `BuildProductCubes`. A class allow-list was not added (theoretical). [src/OcuRush/Product/Gateway.cls:86]
- [x] [Review][Patch] (low; fix-risk low; in-story) `LoadKit` returned a loader's error status unwrapped. It now names the loader and the folder. Cube errors are wrapped by the Installer. [src/OcuRush/Product/Gateway.cls:37]
- [x] [Review][Patch] (low; fix-risk low; in-story) `TestLoadKitWritesNothingToTheCurrentDevice` ran a product loader on the installed tables outside a transaction. It now runs inside `TSTART`/`TROLLBACK`; with the capture removed it still goes red. [src/OcuRush/Test/Kit.cls]
- [x] [Review][Patch] (low; fix-risk low; in-story) `Test.Kit.WriteFile` did not check the open or restore the device. Fixed. [src/OcuRush/Test/Kit.cls]
- [x] [Review][Patch] (low; fix-risk low; in-story) The doubles' `^||` counters relied on a clean start. They are now also cleared in `OnBeforeOneTest`. [src/OcuRush/Test/Kit.cls]
- [x] [Review][Patch] (low; fix-risk low; in-story) Two checks read the caller's environment: the compose `PROFILE` default (`OCURUSH_PROFILE` or a `.env` file) and the smoke stack's default profile (`OCR_STACK_PROFILE`). Both are now isolated. [tests/ci/repo.test.sh:67, tests/ci/stack.test.sh:149]
- [x] [Review][Patch] (low; fix-risk low; in-story) `ci/stack.sh names` exited 1 on an empty list (grep under `pipefail`). It now exits 0. [ci/stack.sh:45]
- [x] [Review][Patch] (low; fix-risk low; in-story; Rule 19) Some assertions could not fail and were dropped: `State() = "loaded"` in `TestCheckCountsAtTheManifest` (the precondition restated), and the two "no container, network or volume of the bounded project" checks, since a build-only failure creates none. The bad-hash "no image" check now removes any leftover first, so it observes this run. [src/OcuRush/Test/Kit.cls, tests/ci/stack.test.sh, tests/ci/build.test.sh]
- [x] [Review][Patch] (low; fix-risk low; in-story) `TestPartialStateInsideATransaction` passed the literal root. It now passes `Config.Root()`/`Profile()`. [src/OcuRush/Test/Kit.cls]
- [x] [Review][Patch] (low; fix-risk low; in-story) `ci/install-test.sh`'s header omitted its later checks. Rewritten. [ci/install-test.sh:2]
- [x] [Review][Defer] (medium; fix-risk med; in-epic) `OcuRush.Test.Kit` runs SQL on `SC_Data.Carrier` (rolled back) outside `OcuRush.Product.*`, and AD-1 names no test exemption. Deferred: DW-26, routed owner=1-3-the-product-gateway-and-the-service-user, whose letter test sets its scope; an exemption is a Rule 20 spine call. [src/OcuRush/Test/Kit.cls]
- [x] [Review][Defer] (medium; fix-risk low; in-story) The README port override fails for `sudo` users: `sudo` drops `OCURUSH_WEB_PORT` set before it. Deferred: DW-27, decision-pending (public README text, veto window); recommended `sudo OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait`. [README.md:20]
- [x] [Review][Defer] (low; fix-risk low; in-story) The kit work folders are built from the manager directory, not `root` (AD-15's path rule). Deferred: DW-28, by-design (Boundaries: "never under root"). [src/OcuRush/Install/Kit.cls:16]
- [x] [Review][Defer] (low; fix-risk low; in-story) A kit table with more rows than the manifest classifies as partial. Deferred: DW-29, by-design (matrix row "Partly loaded"; 2.2 decides re-runs over a loaded season). [src/OcuRush/Install/Kit.cls:160]

Rejected:
- `low`: stale records after QA (Auto Run Result counts, the `deferred:` list, DW-23 and DW-24 states). The fix edits build-auto's sections; the lead adjudicates the ledger. The spec `status` against sprint `review` is `false`: the spec status is build-auto's machine state.
- `low`: `KitDouble.cls` is untracked. The lead commits QA's files. The `-co` scratch copy is the matrix row's choice.
- `low`: the DW-23 60 s settle check costs 60 s without an isolated red. It is the guard DW-23 asked for.
- `low`: the spine says "`Run`'s first act" although the argument checks come first. Those checks have no effect, and the spine prose is the lead's.
- `low`: an interrupted `stack.sh up` or install test orphans the bounded command. This is a developer interrupt only, and the fix adds trap plumbing.
- `low`: a host without `pgrep`. Theoretical: macOS and Ubuntu ship it, and the Needs lines name it.
- `low`: the README says "room" rather than disk and memory. Public text that 8.3 completes.
- `false`: `RetryOnLock` parses a lock status shape never observed. Measured on slot A: with `SALESORDERCUBE`'s build lock held by another process, `SC.Core.Tasks.BuildCubes`' `OnTask` returned a top-level `ERROR #20005` (`GetErrorCodes` = `20005`).
- `low`: `TestLoadKitWritesNothingToTheCurrentDevice` asserts the loader's OK on an empty folder. The image is pinned, so a product fix cannot arrive unseen.

## Spec Change Log

## Review Triage Log

### 2026-12-03 -- Review pass
- verdicts: 46 findings (Blind 10, Edge 24, Verification 11 including its two others, Intent 1), grouped below by shared root cause or reject reason: high 0; medium 6 rows (Dockerfile exit, install-test elapsed bound, the three pinning gaps, Test.Kit hermeticity); low 12 rows; false 2 rows (profile list, shipped Test classes)
- findings:
  - `[medium]` `[patch]` Blind 1 / Edge 1, 2, 22: an exception in `Run` or before its status is assigned left `sc` at the load status 1, so the build exited 0 -- Dockerfile now clears `sc` before `Run`, `Run` has Try/Catch returning a plain status; the semantics were probed in a throwaway `ocr-1-2-semprobe` container (exit 1).
  - `[low]` `[patch]` Blind 2, Edge 5: a repeat run after a cube lock failure skips the cubes -- the failure message now says to remove the instance and install again; the flag fix is deferred (config change).
  - `[low]` `[patch]` Blind 3, Edge 6: the partial-state stop gave no way out -- the message now adds "Remove the instance and install again."
  - `[low]` `[reject]` Blind 4: product output discarded -- row counts and the cube status carry the failure; low and the fix adds plumbing.
  - `[low]` `[patch]` Blind 5, Edge 8: `.part` file left after a failed read -- Download removes it in the failure path.
  - `[low]` `[reject]` Blind 6, Edge 13: `build_bounded` does not clean on INT/TERM -- developer-run interrupt only; the gate's trap runs `down`.
  - `[false]` `[reject]` Blind 7, Verification other 1: profile list in three places, `Config.IsProfile` unused -- the Installer is compiled alone before `Config` exists, so `Check` cannot call it.
  - `[low]` `[patch]` Blind 8: README omits the internet requirement -- one sentence added; the post-install URL is Story 1.4's.
  - `[low]` `[reject]` Blind 9, Verification other 2: installer tests cover argument checks only; `Config` has no test class -- the Docker-level tests and the install test cover the paths; low.
  - `[low]` `[reject]` Blind 10: spine prose grep and the 360 s bound -- the 360 s bound is the spec's; the grep pins the Rule 20 text on purpose.
  - `[low]` `[reject]` Edge 3, 4, 7, 9, 10, 11, 12, 14, 15, 16, 17, 18, 19, 20, 21, 24: unreadable file, quote in PROFILE, truncated read, slow trickle, no pause between attempts, upper-case `.CLS`, only the first compile error, multi-word profile, masked `names`, log outside scratch, `-e` in the block, git quoting, unit-test hang, `maxAttempts` below 1, capture open failing -- not reachable on the judge's path (single README command, fixed manifest, own environment); each fix adds guards.
  - `[medium]` `[defer]` Edge 23: install-test checks elapsed only after the command returns -- recorded in `deferred`.
  - `[medium]` `[patch]` Verification 1: cube rebuild never observed (AC 1) -- install-test now reads the ProductInventory cube's fact count (120); mutation recorded.
  - `[medium]` `[patch]` Verification 2: partly-loaded branch of `StepLoadKit` untested -- the transaction test now calls the step and asserts the stop, the table name and the unchanged count; mutation recorded.
  - `[medium]` `[patch]` Verification 3: AC 5 pinned only by the suite-name string -- repo.test.sh now checks each suite's script; mutation recorded.
  - `[low]` `[defer]` Verification 4: build-bound image check races the daemon -- recorded in `deferred`.
  - `[low]` `[patch]` Verification 5: the README removal command never run alone -- install-test now runs it and asserts the image is gone.
  - `[low]` `[defer]` Verification 6, 7: Fetch failure path and gateway device silence untested -- recorded in `deferred`.
  - `[medium]` `[patch]` Verification 8: `OcuRush.Test.Kit` depends on the installed instance without saying so -- `OnBeforeAllTests` fails with a named message unless the kit is loaded and verified; the suite runs only on the built image.
  - `[low]` `[reject]` Verification 9: mutation coverage beyond the pinning tests -- one mutation per AC is the rule; lines added for the new pinning tests.
  - `[false]` `[reject]` Intent audit: `src/OcuRush/Test/` ships in the image -- decided in-stage (Design Notes).

## Design Notes

**Governing decisions:** AD-1 (gateway; letter (c) the dataset load), AD-12 (throwaway stacks, gate), AD-13 (no shipped account; 127.0.0.1), AD-15 (one installer, step order, manifest, `*.csv`), AD-17 (install at most 3 minutes after the pull; gate fails past twice), AD-18 (profiles `local|demo|test` set config). Conventions: Class names, Engine state (`^OcuRush.*`), Output, Config, External requests, Product defects (retry a cube build on its lock), README, Public text. The spine's resolved Deferred item "The one-command form" is the Dockerfile's contract.

**Measured while planning (2026-12-03):**
- Slot probe, each loader called on an empty folder: every loader is a SQL `LOAD DATA` from a fixed file name (`locations.csv`, `carriers.csv`, `products.csv`, `bom.csv`, `sla.csv`, `customers.csv`, `suppliers.csv`, `partsupplier.csv`, `inventoryThresholds.csv`, `productInventory.csv`, `salesOrders.csv`, `salesOrderLines.csv`, `salesShipments.csv`, `salesShipmentLines.csv`, `purchaseOrders.csv`, `purchaseOrderLines.csv`, `supplyShipments.csv`, `supplyShipmentLines.csv`, `demandPlan.csv`), writes its SQL error and "Loaded" text to the current device, and returns OK even when the file is missing. The kit has no `sla.csv` or `partsupplier.csv` and names the BOM `BOM.csv`.
- `SC_Data` column names differ from the kit headers (for example `productInventory.csv` `id,LocationId,...` against `uid`, `siteLocationId`, `expirationDate`), so the mapping is inside `DataLoader` (DW-13; the counts in this stage confirm it).
- Embedded Python `urllib.request` fetched `carriers.csv` over HTTPS from the slot (same image) with no IRIS SSL configuration: status 200, 101 bytes, SHA-256 equal to the host's. Python `bytes` arrive in ObjectScript as an 8-bit string.
- Kit at the pinned commit (fetched to the session scratchpad; CRLF line endings; quoted fields with commas in `locations.csv`, `salesShipments.csv`, `supplyShipments.csv`). Data rows (lines minus header) and SHA-256: `BOM.csv` 39 `840d398e22e3787031881cc6ba788cf7108c64499f54f41ca6bff1e911a77c16`; `carriers.csv` 3 `d695064972435872dfd46cdd3e29888eba22b99d1dc3c247952b970f65859d34`; `customers.csv` 10 `b81852662e326fd924b3231fe566041f185a6e4264d051e755691530128526f3`; `demandPlan.csv` 38 `a2dba63922291d3984ebfdd737bc74f3830248ce4d3fb9bd367d3c8c4fcd95d3`; `inventoryThresholds.csv` 24 `43ce0abefbb8a17e045eb98ae79722fa1f2767dc8fde9300d0399d1c90497047`; `locations.csv` 17 `d11d1ab784af399a3680ebda2fd6a6583256a9888f6579a7f300c7bbad6e6b45`; `productInventory.csv` 120 `18791bc28acfb60d9817953a66834a31b1417be0d794702c0a09ca5274315104`; `products.csv` 24 `f94d761d56e7a3d0efee4edc5bdb36565413592c5e1f941d370077978b98de52`; `purchaseOrderLines.csv` 2974 `7a3a2ff748127ff2f2e4744740a2c31e927806a5fd913aa55aa6a8753246de08`; `purchaseOrders.csv` 1510 `86835e24850b17af4c3d89dbeb044234d479276cff82198ef716b465b89788a3`; `salesOrderLines.csv` 7161 `3f3366b587f2eb19a53517fe208662f3e0b62023d812f618ec6ce438ece23496`; `salesOrders.csv` 3620 `c69f348703a51cf5eddb7a8397734d513f77bf786a12e9806473c65badaad0f1`; `salesShipmentLines.csv` 6625 `77244e2237fb9b971f25c6221fa4e8ae69796a2efd84e772ec76907fd8731c53`; `salesShipments.csv` 4204 `36029ccddf1173d4a2b91f51c79fbbd0cdad23180e7912ed8c4f27e4f24dc705`; `suppliers.csv` 6 `dcda6dc4e0ec31760853ec4651e1a1b28d5cb7ed8fd6bd1bbfe87755a12d7db9`; `supplyShipmentLines.csv` 2786 `74df38c647adc75e397775025e56079981e613de021ce441bb2d8fe25ae28967`; `supplyShipments.csv` 1777 `e36b47be75ba9384c4f289753d9b31daa949ffcf823e5a4809be90283b7cdf88`. `productInventory.csv` quantities sum to 122,783; 110 supply shipments are `Shipped`. A count the loader cannot reach (for example a quoted field) is a finding for the manifest, not a reason to lower it silently: record it here.
- The slot's `SC_Data` tables were empty (0 rows in `ProductInventory`, `SupplyShipment`, `BOM`).

**Ledger inbox (Rule 17):** DW-6 README install section (task `README.md`, AC 1 and 4); DW-13 which route needs mapping (measurement above, task `platform-facts.md`, AC 1's counts); DW-16 `stack.sh` with `build:` (tasks `docker-compose.yml`, `ci/stack.sh`, matrix rows "Build bound", "Built image removed", "Bad profile"); DW-18 `.dockerignore` (task, matrix row "Build context"); DW-19 class loading before `Run` (Boundaries, task `Installer.cls`, matrix row "Class set", spine task); DW-20 `OCURUSH_WEB_PORT` in the README (task `README.md`). None declined.

**Not an AD amendment:** AD-15's install steps and their order are unchanged; loading the package's classes precedes them, and is recorded in the resolved Deferred item, which 1.1 created for exactly this contract. If the implement stage finds `Run` cannot compile the package from inside itself, it stops with an `intent gap` instead of moving the class load into the Dockerfile.

**Integration ACs:** consumer `ci/install-test.sh` (run by `ci/gate.sh install`) runs the README's command and reads the counts `Kit.Report()` prints after the Docker build called `Run` (matrix row "Install test"); consumer the Docker build reads `Run`'s status (matrix row "Hash mismatch").
**Consumed-by:** 1.3 (adds the service-user step at AD-15's first position; extends `OcuRush.Product.Gateway` with REST, call logging and the letter test; adds unit classes to `ci/unit-test.sh`); 1.4 (BI enablement, custom objects, `BI/Late/` cubes through `RetryOnLock`, production items, web apps, health route; more `^OcuRush.Config` keys); 1.5 (the workflow runs the README's marked command); 2.2 (`ActivateSeason` changes kit tables, so it decides how a re-run of `Run` treats a loaded season against `Kit.State()`); 8.1 (IPM calls `Run`); 8.3 (completes the README).
**Consumes:** `ci/stack.sh` and `ci/gate.sh` (1.1), extended per Rule 2; `tests/ci/lib.sh` helpers; no story's classes.
**Extend, don't copy (Rule 2):** `install-test.sh` and `unit-test.sh` remove stacks through `ci/stack.sh down` and count projects with `ci/stack.sh names` instead of repeating its logic; new shell cases go into `stack.test.sh` and `repo.test.sh` where their siblings are; `build.test.sh` is new because its cases need scratch trees and builds that no sibling makes.

**Decided in-stage:**
- Kit files go to `<manager dir>/ocurush/kit/`; the loader reads `<manager dir>/ocurush/load/` (16 copies plus the fixed `bom.csv`), so `BOM.csv` and `bom.csv` never share a folder on a case-insensitive file system. Files are kept for a re-run.
- The product cube rebuild after the load belongs to letter (c), the dataset load (the spike timed "full reload, cubes included"); lock retry 5 attempts, 2 s apart.
- `INSTALL_STAMP` build argument (default empty) exists so the install test measures a real install step on a machine with a warm build cache; the judge never sets it.
- `ci/stack.sh` default profile `test`; build bound 900 s; `names` verb.
- `ci/unit-test.sh` is the `unit` gate suite 1.1 anticipated for 1.3/1.4; 1.2 needs it first. Test classes are compiled into every image (they live under `src/OcuRush/Test/`).
- Gate suite scripts name projects `ocr-${OCR_STORY_KEY:-gate}-<purpose>`; this story runs them with `OCR_STORY_KEY=1-2`.
- `OcuRush.Product.Gateway.LoadKit(dir, loaders)` and `KitTableCounts(tables, .counts)` take the loader names and table names from the manifest (through `Kit.Loaders()` and `Kit.Tables()`), so the manifest stays the one list of files and order; the gateway accepts only `Load*` names other than `LoadData` and only `SC_Data.<name>` tables. `BuildProductCubes` is `RetryOnLock("SC.Core.Tasks.BuildCubes", "OnTask", 5, 2)`; on the slot it took 3.7 s and left the product cubes at the row counts of their tables.
- The gateway captures the loaders' and the cube task's terminal output in a temporary file and discards it. The header fix writes `UnitofMeasure` (the kit's "Unit of Measure" with its spaces removed); the loader accepted it and every count matched.
- `Kit.State()`/`Classify` name the first table out of line in load order. `Installer.Run` checks the profile and root first, then loads and compiles the classes (`Load` with `k-d` per file, then `CompileList`), then runs the steps `StepConfig,StepFetchKit,StepLoadKit` named in `Installer.#STEPS`. `$SYSTEM.OBJ.LoadList` does not exist in this release.
- The Dockerfile's `RUN` sets `ok=0` and clears `sc` before `Run` is called, so an exception raised outside `Run` is a failure too (a session that hits a runtime error would otherwise go on and exit 0), and `Run` turns an exception inside it into an error status; the build fails through `Do $SYSTEM.Process.Terminate($JOB,1)` (exit 1, measured).
- The seed `.gitkeep` files in `src/OcuRush/Install`, `Engine`, `Product` and `Test` are removed because real classes now keep those folders tracked.
- `ci/stack.sh` kills the whole process tree of a timed-out build (a plain kill of `docker compose build` left the daemon finishing the build and tagging the image afterwards).
- Measured on the arm64 build host: the full install, from `docker compose up --build` to healthy, takes 28 to 35 s with the base image present.
- README carries no clone URL ("Clone this repository"), so it names no account.

## Verification

**Commands:**
- `bash tests/ci/repo.test.sh` (loop) -- expected: exit 0, every check passes, including the new compose-shape checks.
- `bash tests/ci/stack.test.sh` (loop, `timeout: 600000`) -- expected: exit 0; nothing `ocr-1-1-stacktest-*` or its `-iris` image left.
- `bash tests/ci/build.test.sh` (loop, `timeout: 600000`) -- expected: exit 0; no `ocr-1-2-*` image or project left.
- `OCR_STORY_KEY=1-2 bash ci/unit-test.sh` (loop, `timeout: 600000`) -- expected: every `OcuRush.Test.*` method passes; total equals the declared `Test*` count.
- `OCR_STORY_KEY=1-2 bash ci/install-test.sh` (loop, `timeout: 600000`) -- expected: exit 0, `elapsed=` at most 360, the install step ran, 17 counts equal the manifest, second run unchanged.
- `OCR_STORY_KEY=1-2 bash ci/gate.sh shell` (once, `timeout: 600000`), then `OCR_STORY_KEY=1-2 bash ci/gate.sh unit` (once), then `OCR_STORY_KEY=1-2 bash ci/gate.sh install` (once) -- together the full gate; each prints `PASS <suite>`. If one call nears the cap, the shell suite's files run as separate `bash tests/ci/<file>` calls instead.
- `uv run --no-cache .claude/skills/bmad-architecture/scripts/lint_spine.py --workspace _bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03` (once) -- expected: `"ok": true`, no `ad_id`/`ad_fields`/`placeholder` finding.
- Each AC's pinning test carries a `mutation:` line here (Rule 19).
- mutation (AC 1, `ci/install-test.sh` cube check, changed in review to read each kit cube's latest build in IRIS BI's cube event log): `Installer.BuildProductCubes`'s gateway call made `Set tSC = $$$OK` -> "the product cubes' latest builds differ from their tables" red (all five kit cubes at 0); reverted, tree byte-identical. On a stack built that way, the same check still read 0 after the product's minute `SC_MasterTask` had synced the facts to their table counts, so it does not depend on timing.
- mutation (AC 1, `OcuRush.Test.Kit.TestPartialStateInsideATransaction`, matrix row "Partly loaded"): `StepLoadKit`'s partial-state error made `Return $$$OK` -> `AssertStatusNotOK` red (unit 20 of 21 passed); reverted.
- mutation (AC 1, `ci/install-test.sh` count check): manifest `rows` for `SC_Data.ProductInventory` 120 to 121 -> the build failed with "SC_Data.ProductInventory holds 120 rows; the kit has 121" and `ci/install-test.sh` went red; reverted, tree byte-identical.
- mutation (AC 2, `tests/ci/build.test.sh` hash-mismatch build): `Kit.Verify`'s `If tHash '= tEntry.sha256` made `If 0` -> the three hash-mismatch checks went red (the build exited 0); reverted.
- mutation (AC 3, `ci/install-test.sh` second run): `Installer.StepLoadKit`'s `If tState = "loaded"` made `If 0` -> "the second run did not succeed" red; reverted.
- mutation (AC 4, time bound, `tests/ci/build.test.sh` "the install test's time limit", added in review): `ci/install-test.sh`'s `run_bounded "$LIMIT" install_block` made `install_block` -> "the install test says the install passed its limit and was stopped" and "stops it within 20 s (took 48 s)" red; reverted, tree byte-identical.
- mutation (AC 4, leftovers, `ci/install-test.sh` cleanup check, added in review): cleanup's `bash "$STACK" down "$NAME"` made `true`, in a run that also skipped the cube rebuild so it failed after the install -> "ocr-1-2-install left a container, network, volume or built image behind" red; reverted, tree byte-identical; the stack left behind was removed with `ci/stack.sh down`.
- mutation (AC 5, `tests/ci/repo.test.sh` gate suite bodies): `suite_install` made to run `ci/unit-test.sh` in `ci/gate.sh` -> "ci/gate.sh's unit suite runs ci/unit-test.sh and its install suite ci/install-test.sh" red; reverted.
- mutation (AC 5, `tests/ci/repo.test.sh` gate suites): `SUITES="shell unit install"` made `SUITES="shell unit"` in `ci/gate.sh` -> "ci/gate.sh lists the suites shell, unit and install" red; reverted.
- mutation (AC 6, `tests/ci/repo.test.sh` spine check): "load and compile every class" made "load every class" in the spine's Deferred item -> "the spine's one-command item says Run loads and compiles the classes first" red; reverted (`lint_spine.py` reports `"ok": true`).

- (QA) `src/OcuRush/Test/KitDouble.cls` (new; a `Kit` subclass whose `Download` is a double, no tests of its own) and `src/OcuRush/Test/Kit.cls` gains `TestFetchRetriesAFailedDownload`, `TestFetchGivesUpNamingTheFileAddressAndReason` and `TestLoadKitWritesNothingToTheCurrentDevice` (DW-24); `tests/ci/stack.test.sh` gains a 60 s settle check after the build-bound case (DW-23).
- mutation (QA, matrix row "File missing or fetch fails", `OcuRush.Test.Kit.TestFetchRetriesAFailedDownload` and `TestFetchGivesUpNamingTheFileAddressAndReason`): `Kit.Fetch`'s `For tTry = 1:1:..#ATTEMPTS` made `1:1:1` -> both tests red (18 of 20 passed); reverted, tree byte-identical.
- mutation (QA, gateway no-device-output rule, `OcuRush.Test.Kit.TestLoadKitWritesNothingToTheCurrentDevice`): `Gateway.CaptureStart`'s `Use tFile` commented out -> the "wrote nothing to the current device" assertion red (the loader prints 227 bytes on an empty folder); reverted.
- mutation (QA, DW-23, `tests/ci/stack.test.sh` build bound; re-observed in review after the watchdog moved to `ci/bounded.sh`): `run_bounded`'s saved process list `pids=$(tree_pids "$pid")` made `pids=$pid` (signal only the build's own process) -> "no built image of the bounded project is left" and "no image of the bounded project appears in the 60 s after the kill" red (51 of 53 passed); reverted, tree byte-identical. The immediate check also went red, so the 60 s wait is not isolated; it stays as a guard against a slower daemon.
- mutation (review, DW-22 `OcuRush.Test.Kit.TestLoadStepBuildsCubesAnEarlierRunLeftUnbuilt`; VG `TestFetchReplacesAnAlteredFile`; DW-24 `TestBuildProductCubesWritesNothingToTheCurrentDevice`, one run): `StepLoadKit`'s `If ##class(OcuRush.Engine.Config).ProductCubesBuilt()` made `If 1`; `Kit.Fetch`'s keep test made `If ##class(%File).Exists(tPath)`; `Gateway.BuildProductCubes`'s `..CaptureStart()` made `$ListBuild($IO, "")` -> exactly those three tests red (24 of 27 passed); reverted, tree byte-identical.
- mutation (review, the changed `TestLoadKitWritesNothingToTheCurrentDevice`, now inside a rolled-back transaction): `Gateway.CaptureStart`'s `Use tFile` commented out -> that test and `TestBuildProductCubesWritesNothingToTheCurrentDevice` red (25 of 27 passed); reverted, tree byte-identical.
- mutation (review, `tests/ci/build.test.sh`, one run with the AC 4 time-bound mutation): `.dockerignore`'s `**/.env` and `**/.env.*` removed -> "the context has no .env file or editor settings" red; `Installer.LoadClasses`' compile-error check made `If 0` -> "a class that does not compile fails the build (exit 0)" red; reverted, tree byte-identical.

**Shared surfaces:** `docker-compose.yml`'s service shape (`image:` removed, `build:` added) and the pin's location, which `repo.test.sh` (`image_is_pinned`) and `stack.test.sh` (`IMAGE`) assert on; `ci/gate.sh`'s suite list (`gate.test.sh` runs scratch copies with its own list, unaffected); `ci/stack.sh`'s verbs, environment and printed lines; the `SC_Data` kit tables and `^OcuRush.Config` in every built image; `README.md`'s marked install block, which 1.5's workflow will run. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- After the stage, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-1-2-*` (nor a leftover `ocr-1-1-stacktest-*`), and the pinned base image is still present.
- The README install section reads as plain US English and claims only what the install does.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** The Dockerfile, compose `build:` section and `.dockerignore`; `OcuRush.Install.Installer.Run` with the kit steps (`KitManifest`, `Kit`, `Engine.Config`, `Product.Gateway`); the README install section; `ci/stack.sh` fixes (profile, bounded build, built-image removal, `names`); `ci/unit-test.sh`, `ci/install-test.sh`, `ci/gate.sh` suites; unit, shell and build tests; the platform-facts correction (DW-13) and the spine's Deferred item (Rule 20, lint ok).

**Files changed.** `Dockerfile`, `.dockerignore`, `docker-compose.yml`, `README.md`, `ci/{stack,gate,unit-test,install-test}.sh`, `tests/ci/{repo,stack,build}.test.sh`, `src/OcuRush/{Install/{Installer,Kit,KitManifest},Engine/Config,Product/Gateway,Test/{Kit,Installer}}.cls`, `docs/handoff/platform-facts.md`, `ARCHITECTURE-SPINE.md`, this spec; the four seed `.gitkeep` files removed.

**Review.** Four layers, 46 findings (see the Review Triage Log). Patched: the Dockerfile exit on an exception (medium), the cube check, the partial-state test, the gate suite check, the `Test.Kit` precondition, the README removal check, the `.part` cleanup, two message remedies, a README requirement line. Deferred: 4 (see `deferred`). Rejected: the rest, each with a reason in the log.

**Follow-up review recommended: true.** Six medium findings were patched on a first pass; the unverified risk is that the new install-test cube and removal checks and the Dockerfile's `sc` clearing have each been observed red or probed once, on one machine (arm64).

**Verification.** `repo.test.sh` 42 passed; `stack.test.sh` 53 passed; `build.test.sh` 9 passed; `gate.sh shell`, `unit` (21 of 21 declared), `install` (elapsed 29 s, 17 counts, cube facts 120, second run unchanged, removal command leaves no image) each `PASS`; `lint_spine.py` `"ok": true`; no `ocr-*` container, volume, network or image left; pinned base image present.

**Residual risks.** amd64 build and the `demo` profile not exercised (Story 1.5); the dev slot now holds the loaded kit and OcuRush classes; deferred items above.
