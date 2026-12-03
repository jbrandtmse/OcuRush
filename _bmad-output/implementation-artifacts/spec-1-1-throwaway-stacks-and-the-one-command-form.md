---
title: 'Story 1.1: Throwaway stacks and the one-command form'
type: 'chore'
created: '2026-12-03'
status: 'done'
baseline_revision: '0e118b29749b48a32f9909dbd4457bd85d041eec'
baseline_commit: '0e118b29749b48a32f9909dbd4457bd85d041eec'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
warnings: [oversized]
deferred:
  - summary: >-
      Once Story 1.2 adds a `build:` section, `ci/stack.sh` may leave a built image behind when `up` fails before any container exists, `down --rmi local` skips an image that also carries an `image:` tag, and `OCR_STACK_READY_TIMEOUT` does not bound the build.
    evidence: |-
      Today the service has a pinned `image:` and no `build:`, so `--build` and `--rmi local` are no-ops and cannot be exercised; `project_exists` looks only at containers, networks and volumes.
      Edge-case review of the diff; unverified until a Dockerfile exists.
    location: >-
      ci/stack.sh (up/down), docker-compose.yml
    severity: medium (unverified)
  - summary: 'AD-18 says the demo host overrides only ports and the restart policy, yet the demo needs the installer profile `demo`; the one-command form must take the profile from something the demo host can set'
    evidence: 'spine AD-18 Rule vs AD-15 (Run(root, profile)) and AD-18 (profile sets Config); found while planning 1.1'
    location: '_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md (AD-18)'
    severity: 'med'
---

<intent-contract>

## Intent

**Problem:** Every later story must install and test on a fresh instance of the contest image, never on the dev slot (AD-12, Rule 21), and nothing in the repository can start or remove one yet. How a judge's one command installs OcuRush (at image build, at first start, or by a wrapper) is still an open item in the spine's `## Deferred`, and Stories 1.2 and 1.5 build on that answer.

**Approach:** Add the repository's `docker-compose.yml` (pinned image, every port on 127.0.0.1), `ci/stack.sh` to start and remove `ocr-<story-key>-<purpose>` compose projects from that same file on free loopback ports, `ci/gate.sh` as the local gate entry point, the `*.csv` ignore rule and the Structural Seed folders. Measure on a throwaway stack how the image keeps its data and how ObjectScript can run inside it, decide the one-command form against the criteria in Design Notes, and write the decision into the spine's Deferred item as resolved.

## Boundaries & Constraints

**Always:**
- Every published port is bound to `127.0.0.1` in `docker-compose.yml` itself; the host IP is not configurable (AD-13).
- `ci/stack.sh` and every test use the repository's `docker-compose.yml` (no second compose file), with the project name passed by `-p` and ports by environment, so throwaway stacks run what a judge runs (AD-15).
- `ci/stack.sh` acts only on projects named `ocr-<story-key>-<purpose>` (each part `[a-z0-9][a-z0-9-]*`); a failing `up` removes only the project that invocation created (trap).
- At most two `ocr-*` compose projects exist at once (AD-12); `up` refuses a third.
- Measurements run on throwaway `ocr-1-1-throwaway-stacks-and-the-one-command-form-<purpose>` stacks (or a scratch image tagged `ocr-1-1-measure:local`), which the stage removes before it ends; results are recorded in this spec.
- Shell scripts are `bash`, run unchanged on macOS (bash 3.2, BSD tools) and `ubuntu-24.04`; they need only Docker with the `docker compose` plugin, `curl`, `git` and `jq`.
- Script output and comments: plain US English; no secret is printed or written.

**Never:**
- No call, `docker` command or test against the dev slot `c50-rush-a`, any other `c50-*` container, `iris-community-edition`, any `ocd-*` project or any MCP profile; no IRIS MCP call is needed in this story.
- No `container_name:` in the compose file (it would stop two projects running at once); no bind mount (host UID problems on Linux).
- No installer, ObjectScript class, README section or CI workflow here: `OcuRush.Install.Installer` and the README install section are Story 1.2, the workflow is 1.5.
- No shipped account changed and no password entered for one while measuring (AD-13); no `rm` on a computed path (Rule 22).
- No change to any AD's Rule; the spine edit is limited to the Deferred item (and `updated:`).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Up, happy path | `ci/stack.sh up 1-1-x smoke`, no `ocr-*` project exists | Project `ocr-1-1-x-smoke` starts from the pinned image, waits until the instance is healthy, prints `project=ocr-1-1-x-smoke` and `web=127.0.0.1:<port>` lines; the port is free, chosen by Docker; `curl` to it gets an HTTP status | exit 0 |
| Down | `ci/stack.sh down ocr-1-1-x-smoke` after up | containers, network and volumes of that project are gone (`docker ps -a` / `docker volume ls` with the project label return nothing) | exit 0 |
| Down, nothing there | `down ocr-1-1-x-gone`, no such project | prints that there is nothing to remove | exit 0 (safe in traps) |
| Down, foreign name | `down c50-rush-a` or `down ocd-foo` | nothing is touched | non-zero, message names the `ocr-` rule |
| Bad arguments | `up` with a missing part, upper case, `_` or space, or an unknown verb | usage line; nothing started | non-zero |
| Name taken | `up` for a project that already exists | the existing project is left running, untouched | non-zero, says it exists |
| Third stack | two `ocr-*` projects already exist | nothing started | non-zero, says the limit is two |
| Failure after start | instance not healthy within `OCR_STACK_READY_TIMEOUT` seconds (test: `OCR_STACK_READY_TIMEOUT=1`) | the trap runs `down` for the project this call created; afterwards no container or volume of it exists | non-zero |
| Compose ports | `docker compose -f docker-compose.yml config --format json`, with and without `OCURUSH_WEB_PORT` set | every published port has `host_ip` `127.0.0.1` | test fails otherwise |
| CSV rule | `git check-ignore` on `content/x.csv`, `kit/BOM.csv`, `tests/fixtures/x.csv`, `tests/unit/fixtures/a/b.csv` | the first two ignored, the fixture paths not ignored | test fails otherwise |
| Gate (integration) | `ci/gate.sh` with no arguments; `ci/gate.sh shell`; `ci/gate.sh nosuch` | runs every listed suite (today: `shell` = every `tests/ci/*.test.sh`), prints one pass/fail line per suite, exits non-zero if any fails; a named suite runs alone; an unknown name exits non-zero with the suite list | as stated |

</intent-contract>

## Code Map

- (repository) -- No code exists yet: only planning artifacts, `docs/handoff/`, `CLAUDE.md`, `LICENSE`, a stub `README.md` and `.gitignore`. No sibling to extend.
- `.gitignore` -- exists; append the CSV rule. Keep every existing line.
- `_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md` -- `## Deferred`, first bullet "The one-command form" (line ~309): the item this story resolves. `## Structural Seed` (line ~240): the folder list. Stack table: image `supplychainorchestrator-community:2026.1-1.7.3`, `docker compose` plugin v2+.
- `.memlog.md` beside the spine -- exists locally, gitignored; Rule 20 appends to it.
- `docs/handoff/contest-facts.md` line 17 -- the full image reference `containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3` (pulls without login).
- `docs/handoff/platform-facts.md` -- a fresh instance answers 401 to REST until the shipped accounts' forced password change is cleared; about 1.6 GB per idle instance.
- Image facts measured while planning (read-only `docker image inspect` and one self-removing probe container): user `irisowner`, entrypoint `/tini -- /iris-main`, exposed 1972 and 52773 among others, no `VOLUME`, no `HEALTHCHECK`, no `ISC_DATA_DIRECTORY`; `curl` is at `/usr/bin/curl`; the CPF puts the product's databases inside the install's manager folder: `SC=/usr/irissys/mgr/sc/data/`, plus `scenstemp/` and `scsecondary/` under it. The dev slot runs the same image with `ISC_DATA_DIRECTORY=/durable/iris` on a bind mount (durable %SYS).
- Compose fact measured while planning (Compose v5.7.1): `"127.0.0.1:${OCURUSH_WEB_PORT-52773}:52773"` gives `published: 52773` when the variable is unset, and no published port (Docker picks a free one on 127.0.0.1) when it is set to empty.
- `.claude/skills/bmad-architecture/scripts/lint_spine.py`, `_bmad/scripts/memlog.py` -- the Rule 20 light-path tools.

## Tasks & Acceptance

**Execution:**
- `.gitignore` -- add `*.csv` and `!tests/**/fixtures/**/*.csv` with a one-line comment (kit and generated data are never committed; AD-15).
- Structural Seed folders -- add a `.gitkeep` in each seed folder that has no file yet: `src/OcuRush/{Content,Season,Engine,Store,Product,Production,Api,BI,BI/Late,Install,Test}`, `content/{fixture-3day,rush-week,weather}`, `web/{js,theme,art}`, `tests/contract`, `tests/e2e`, `.github/workflows`, `docs` (has `handoff/`). `ci/` gets real files. Seed files owned by later stories (`index.html`, `tokens.css`, `module.xml`, `ASSETS.md`, ...) are not created.
- `docker-compose.yml` -- one service `iris`, `image:` the full pinned reference, `ports: ["127.0.0.1:${OCURUSH_WEB_PORT-52773}:52773"]`, a `healthcheck` that is healthy only when the instance is running and its web server answers (for example `iris qlist` reports running and `curl` to `localhost:52773` returns a status; confirm the command on a stack), no `container_name`. Apply any compose-level part of the one-command decision that needs no installer (for example a named volume for durable data); the installer call itself lands in 1.2.
- `ci/stack.sh` -- `up <story-key> <purpose>` and `down <name>` per the I/O matrix: validates names, enforces the two-project cap (count `ocr-*` projects by the `com.docker.compose.project` label, any container state), runs `docker compose -f <repo>/docker-compose.yml -p <name> up -d --wait --wait-timeout <OCR_STACK_READY_TIMEOUT, default 300>` with `OCURUSH_WEB_PORT=` empty, then prints `project=` and `web=127.0.0.1:<port>` (read with `docker compose port`); a trap removes the project on any failure after it created it. `down` runs `docker compose -p <name> down -v --remove-orphans` (with the repo file). Locates the repo from the script's own path, so it runs from any directory.
- `ci/gate.sh` -- the local gate: a fixed, ordered suite list (today `shell`: run every `tests/ci/*.test.sh` in name order, each in its own process); optional suite names as arguments; prints `PASS|FAIL <suite>` per suite and a total; exits non-zero on any failure or unknown suite. Later stories append their suite to the list (no silent skips).
- `tests/ci/repo.test.sh` -- static checks, no container: compose config ports (both env cases), no `container_name`, CSV ignore rule, no tracked `*.csv` outside fixtures (`git ls-files`), every seed folder present.
- `tests/ci/stack.test.sh` -- live checks of every `stack.sh` matrix row, self-contained: unique purpose names per case, a `trap` that downs everything it started; the cap case fakes two projects with `docker run -d --label com.docker.compose.project=ocr-1-1-captest-<a|b> --entrypoint sleep <pinned image> 600` and removes them with `docker rm -f` on the literal names; the happy case asserts the printed name, `HostIp` `127.0.0.1` (`docker inspect`), an HTTP answer on the printed port, and nothing left after `down`.
- Measurements (implement stage, before deciding) -- on a throwaway stack from `ci/stack.sh` and, for build-time questions, a scratch Dockerfile in the session scratchpad built as `ocr-1-1-measure:local` (removed after with `docker image rm ocr-1-1-measure:local`): M1 where the instance keeps the product's databases and what persists across `docker compose restart` and across `down` then `up` without `-v` (marker global `^OcuRush.Measure` in `SC`); M2 with `ISC_DATA_DIRECTORY` on a named volume: first start time, whether namespace `SC` and its production come up, what lands on the volume; M3 whether ObjectScript runs inside the container (`docker compose exec ... iris session IRIS -U SC`, and in a `docker build` `RUN` step) without a shipped account's password and without changing one, and as which user; M4 cold `up` to healthy time. Record each result, with its command, under `## Design Notes` → `### Measurements`.
- `_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md` -- after deciding, rewrite the Deferred bullet "The one-command form" as resolved: the chosen form, the judge's exact one command, the profile mechanism, the measurements it rests on (one line each), "Resolved by Story 1.1, <date>"; refresh `updated:`. Then `uv run --no-cache _bmad/scripts/memlog.py append --workspace <spine-dir> --type decision --text "..."` and `uv run --no-cache .claude/skills/bmad-architecture/scripts/lint_spine.py --workspace <spine-dir>` must report `"ok": true` with no `ad_id`/`ad_fields`/`placeholder` finding (Rule 20).

**Acceptance Criteria:**
- Given a clean clone with Docker and the `docker compose` plugin, when `ci/stack.sh up <story-key> <purpose>` runs, then a compose project `ocr-<story-key>-<purpose>` runs the pinned image with its port on 127.0.0.1 on a free port, and the script prints the project name and port; `ci/stack.sh down <name>` removes it and its volumes, and a failing `up` removes what it started.
- Given `docker-compose.yml`, when its resolved config is read, then every published port is bound to 127.0.0.1.
- Given the measurements recorded in this spec, when the story closes, then the spine's Deferred item "The one-command form" reads as resolved with the chosen form and the exact one command, the memlog has the decision and `lint_spine.py` reports `"ok": true`.
- Given `ci/gate.sh`, when run with no arguments, then it runs the `shell` suite (whose stack test reads `ci/stack.sh`'s printed port and gets an HTTP answer from the instance), prints one result line per suite and exits 0.
- Given the repository, when `tests/ci/repo.test.sh` runs, then `*.csv` is ignored outside `tests/**/fixtures/` and every Structural Seed folder exists.

## Spec Change Log

## Review Triage Log

### 2026-12-03 — Review pass
- verdicts: 42 findings — high 0, medium 5, low 30, false 2, maybe-false 5
- findings:
  - `[low]` `[reject]` blind: spec `deferred:` entry and spine `updated:` untouched — `updated:` is already 2026-12-03; the frontmatter item is the lead's to harvest, not for this story to rewrite.
  - `[low]` `[reject]` blind: amd64 not measured — the spine item states the measurements as arm64 and Story 1.5 proves amd64; no claim is made.
  - `[maybe-false]` `[defer]` blind: build step has no bound or offline contingency — no `build:` exists yet; grouped with the edge-case build findings in the frontmatter `deferred:` item.
  - `[low]` `[patch]` blind: `check` discards a failing command's output — `lib.sh` `check` now prints the output indented on failure.
  - `[low]` `[reject]` blind: stack test fails when another ocr-* project exists, and the static and live checks share one suite — the spec fixes the `shell` suite and the precondition (fails closed, never green). The trap-before-precondition part is patched under the edge-case row below.
  - `[medium]` `[patch]` blind: no tests for timeout validation, signals, network-only leftovers — timeout validation rows added to `stack.test.sh`; signal traps and network-only leftovers rejected as low (see verification-gap row).
  - `[low]` `[reject]` blind: healthcheck does not check the SC production — the spec decides the healthcheck (instance running and web server answering); the installer and production are Story 1.2.
  - `[low]` `[reject]` blind: `*.csv` ignore hides new CSVs under `_bmad/` and `.claude/` — those folders are not ours to change and tracked files stay tracked; a new CSV there needs `git add -f`.
  - `[medium]` `[patch]` edge: `down` with the daemon unreachable prints "nothing to remove" and exits 0 — `cmd_down` now fails when `docker info` fails; new test row.
  - `[maybe-false]` `[defer]` edge: failed build leaves an image and `down` skips it — frontmatter `deferred:` item.
  - `[low]` `[reject]` edge: cap check not atomic, counts only projects with a container — documented in Decided in-stage; reopen_if two concurrent `up` calls are ever used.
  - `[low]` `[reject]` edge: STARTED set before `compose up` can remove a project another process created in the gap — a sub-second race between the exists check and `up`; the name-taken check covers sequential use.
  - `[low]` `[reject]` edge: SIGTERM handling is delayed while compose runs in the foreground — the EXIT trap still runs once compose returns.
  - `[low]` `[reject]` edge: very long names fail late — Docker reports it and the trap removes the project.
  - `[low]` `[reject]` edge: key/purpose pairs that join to the same name — the name is the identity by spec.
  - `[low]` `[patch]` edge: `no_tracked_csv` passes when git errors or on SIGPIPE — rewritten to capture `git ls-files` and test for emptiness.
  - `[low]` `[patch]` edge: `check_not` passes on any non-zero exit, so a git error passes "not ignored" — replaced by `not_ignored`, which requires exit 1.
  - `[low]` `[patch]` edge: `out_has` pipe plus pipefail can give false negatives on large output — now a here-string grep.
  - `[medium]` `[patch]` edge: the cleanup trap is armed before the precondition and would remove another run's stack — trap and temp dir moved after the precondition.
  - `[low]` `[reject]` edge: failing `docker run` of the stand-ins starts a real third stack — the stack is removed by the cleanup trap and the case reports red.
  - `[low]` `[reject]` edge: empty `IMAGE` gives confusing errors — the run still fails loudly.
  - `[low]` `[patch]` edge: timeout validation untested — rows added (zero, non-numeric).
  - `[low]` `[reject]` edge: `.gitignore` exceptions for `_bmad/` and `.claude/` — as the blind row above.
  - `[low]` `[reject]` edge: healthcheck weak — as the blind row above.
  - `[maybe-false]` `[defer]` edge: `--rmi local` keeps an image that also has `image:` — frontmatter `deferred:` item.
  - `[false]` `[reject]` edge: `rm -rf "$STUB_DIR"` breaks Rule 22 — Rule 22 binds shell commands typed in tool calls and exempts a committed script's cleanup of its own `mktemp -d` folder.
  - `[low]` `[reject]` edge: cap holds only for sequential calls — duplicate of the cap row above.
  - `[maybe-false]` `[defer]` edge: the timeout does not bound the build — frontmatter `deferred:` item.
  - `[medium]` `[patch]` verification-gap: gate failure propagation pinned by no committed test — three hermetic scratch-tree cases added to `repo.test.sh`; mutation recorded.
  - `[medium]` `[patch]` verification-gap: pinned image and healthcheck pinned by no test — image-equality and healthcheck-content checks added; mutation recorded.
  - `[low]` `[reject]` verification-gap: INT/TERM traps untested — signal timing makes the test slow and flaky; reopen_if a leaked stack is ever seen after Ctrl-C or a CI cancel.
  - `[low]` `[patch]` verification-gap: seed folder check tests the working tree, not git — now requires a tracked file in the folder; mutation recorded.
  - `[low]` `[patch]` verification-gap: several `repo.test.sh` checks and AC3 lack a mutation line — the three behaviors this pass added carry one; the rest are one-line static checks, and AC3 is pinned by `lint_spine.py` plus the recorded memlog entry.
  - `[low]` `[reject]` verification-gap: stack test depends on no other ocr-* project — fails closed by design; see the blind row.
  - `[low]` `[reject]` verification-gap: failing-up assertion cannot tell started-then-removed from never-started — the recorded trap mutation turns it red; the trap message is asserted.
  - `[low]` `[patch]` verification-gap: `no_tracked_csv` SIGPIPE inversion — same fix as the edge row.
  - `[low]` `[patch]` verification-gap (own check): the stub docker call log was cumulative across refusal rows, so one failure cascaded — cleared per call.
  - `[false]` `[reject]` intent-alignment: spine `updated:` not changed — already `2026-12-03`.
  - `[low]` `[reject]` intent-alignment: spec `deferred:` frontmatter item not edited — the lead harvests it; the Design Notes name how it was resolved.
  - `[low]` `[reject]` intent-alignment: `stack.sh` always forces an empty `OCURUSH_WEB_PORT` — the matrix requires a Docker-chosen port.
  - `[low]` `[reject]` intent-alignment: cap test uses forged-label containers — the spec prescribes that method.
  - `[maybe-false]` `[reject]` intent-alignment: decision rests on prose, not a repo test — the spec's AC3 is the spine text, the memlog and `lint_spine.py`; the install itself is Story 1.2.

## Design Notes

**Governing decisions:** AD-12 (throwaway `ocr-*` stacks, at most two, `ci/gate.sh` is the local gate), AD-13 (127.0.0.1 by default, no shipped account changed), AD-15 (one installer; Docker setup only starts containers and calls `Run(root, profile)`; `*.csv` ignore rule), AD-17 (clean install at most 3 minutes after the pull), AD-18 (the demo runs the release's `docker-compose.yml` with an override for ports and restart policy; a game does not survive a restart). Stack rows: image tag, `docker compose` v2+. Conventions: Public text, Structural Seed.

**Deferred item resolved (Rule 20):** `## Deferred` → "The one-command form (`docker compose up` with install at build or first start, or a wrapper script)". Resolving a Deferred item is not an AD amendment; if the decision would change any AD's Rule, the stage stops with an `intent gap` instead. The spine edit makes the planning folder newer than `epic-1-context.md`, so the lead re-runs the pre-warm before 1.2's plan.

**Decision criteria for the one-command form** (in order; the first that separates the options decides):
1. AD-18: on the demo host a plain `docker compose up` of the release file, with an override, must yield an installed instance. A wrapper-only form fails this (inference from AD-18's wording), so prefer install at build or at first start; a wrapper is acceptable only as a thin `docker compose ...` alias.
2. AD-13: the installer runs without a shipped account's password and without changing one (M3). If no form can, stop with an `intent gap` naming AD-13; the owner decides.
3. AD-15: the container setup calls only `Installer.Run(root, profile)`, idempotently, so a restart or a second `up` is safe; name where `root` and the profile come from (an environment variable the override may set, or a build argument), and note the AD-18 tension recorded under `deferred:`.
4. AD-17 and portability: within 3 minutes after the pull (M4, plus the spike's 17 s install), the same on arm64 and amd64, no `sudo`, named volumes only.
5. Otherwise the simplest for a judge.

**Integration ACs:** consumer in this story: `tests/ci/stack.test.sh`, run by `ci/gate.sh`, reads `ci/stack.sh`'s printed port and gets an HTTP answer (matrix row "Gate (integration)").
**Consumed-by:** 1.2 (`ci/install-test.sh` runs the README's commands with `COMPOSE_PROJECT_NAME=ocr-...` and `OCURUSH_WEB_PORT=`, and appends its suite to `ci/gate.sh`; the README's one command comes from this decision); 1.3 and 1.4 (`OcuRush.Test.*` unit classes on a `stack.sh` stack, a `unit` suite in the gate); 1.5 (the workflow runs the same one command); 2.7 (content gate suite); 4.x (browser tests on a stack).
**Consumes:** nothing of ours.

**Ledger inbox:** none owned by this story (`ledger.sh slice` empty at planning).

**Decided in-stage:**
- Only the web port (52773) is published; the superserver is not needed from the host (tests run inside the container). Default host port 52773, the image's own; stacks always get a Docker-chosen free port.
- Readiness is a compose `healthcheck` plus `up --wait`, timeout `OCR_STACK_READY_TIMEOUT` (default 300 s).
- Shell tests live in `tests/ci/` (a folder the seed does not list) and the gate's first suite is `shell`; test fixtures are any `tests/**/fixtures/` folder.
- `down` of a project that does not exist exits 0, so traps can call it unconditionally.
- The cap counts `ocr-*` projects in any container state.
- Implement-stage choices: `tests/ci/lib.sh` holds the shared `check`/`finish` helpers (the gate runs only `*.test.sh`). `stack.sh up` always passes `--build`, and `down` passes `--rmi local` (a no-op today, since the service has a pinned `image:` and no `build:`; both are needed once Story 1.2 adds the Dockerfile; `OCR_STACK_READY_TIMEOUT` does not cover build time). The no-tracked-CSV check excepts `_bmad/` and `.claude/`, which track the BMAD tooling's own configuration CSVs. The refusal rows of the matrix run `stack.sh` with a stub `docker` first on `PATH` that records any call; they use the made-up names `c50-nosuch-a` and `ocd-nosuch-a` instead of a real slot's name, so a regression in the name check cannot reach a real project. The healthcheck is `iris qlist` reporting `running` plus `curl` getting any HTTP status from `/csp/sys/UtilHome.csp` (it answers 200 on a fresh instance). The cap check is not atomic: two simultaneous `up` calls can both pass it.

### Measurements

Image `supplychainorchestrator-community:2026.1-1.7.3`, arm64, Docker 29.9.3, Compose v5.7.1, 2026-12-03. Stacks were `ocr-1-1-throwaway-stacks-and-the-one-command-form-<m1|m2|m3|m4>`; the build probe was `ocr-1-1-measure:local`. All were removed by name afterwards.

- **M1, where the data lives.** `docker compose -p <p> up -d --wait` of `docker-compose.yml`, then `docker exec -i <c> iris session IRIS -U SC` with `Set ^OcuRush.Measure="m1-marker"`. The product's databases are inside the container's writable layer under `/usr/irissys/mgr/` (`SC` at `/usr/irissys/mgr/sc/data/`, `IRIS.DAT` about 64 MB); the image declares no volume. `docker compose restart iris`: marker present, production running again, healthy after 9 s. `docker compose down` then `up` without `-v`: marker gone (a new container from the image), healthy after 5 s. So nothing outlives `down`, and state lives only as long as the container.
- **M2, `ISC_DATA_DIRECTORY` on a named volume.** An override file in the scratchpad (not in the repository) set `ISC_DATA_DIRECTORY` and mounted a named volume. At `/durable`, which the image does not have, the volume is root-owned and IRIS fails to start (`Cannot create target: /durable/iris/`, container exits 1). Mounted over `/home/irisowner/.cache`, which the image owns as `irisowner`, it starts: first start healthy after 7 s, namespace `SC` present, production running, 311 MB copied to the volume (`iris.cpf`, `mgr/` with `sc/`, `irissecurity/`, `journal/`, `csp/`, `httpd/`). After `down` and `up` without `-v` the marker survived (second start 5 s); `down -v` removed the volume. Durable data works but needs a volume path the image owns or a root init step; the game does not want it (AD-18), so it is not used.
- **M3, ObjectScript without a password.** `docker exec -i <c> iris session IRIS -U SC` runs as `irisowner` with `$ROLES` = `%All` and no password prompt (operating-system authentication); no shipped account was read, entered or changed. In a `docker build` of a scratch Dockerfile (`FROM` the image, `COPY` a script, one `RUN` of `iris start IRIS quietly; iris session IRIS -U SC < script; iris stop IRIS quietly`), the `RUN` step ran as `irisowner`, `$NAMESPACE` was `SC`, `$ROLES` was `%All`, and the product's production was running 5 s after `iris start`. The step took 6.4 s and the whole build 12 s; a global written in the step was present in a container started from the built image (marker `m3-build-marker`), which was running 3 s after start. A `command: ["--after", "<shell command>"]` on the compose service (the image's `iris-main --after`) ran as `irisowner` on every container start, including after `docker compose restart`; it is the first-start alternative.
- **M4, cold `up` to healthy.** `ci/stack.sh up` of the unmodified compose file, three runs with the image already pulled: 6 s each (the instance is running and its web server answers about 5 s after the container starts). This is the floor the installer's time (the spike's 17 s plus the kit fetch) is added to; the image pull itself is not measured.

### Decision: the one-command form

**Install at image build, started by plain `docker compose`.** Story 1.2 adds a `Dockerfile` and a `build:` section to `docker-compose.yml`; the Dockerfile copies `src/`, `content/` and `web/` to `/opt/ocurush`, then one `RUN` starts the instance, calls `##class(OcuRush.Install.Installer).Run("/opt/ocurush/", profile)` through `iris session IRIS -U SC`, and stops the instance. The judge's one command, from a clean clone:

`docker compose up -d --build --wait`

Against the criteria, in order: (1) a plain `docker compose up` of the release file yields an installed instance, so the demo host needs no wrapper; a wrapper-only form is out. (2) AD-13 holds: ObjectScript runs in a build step and in a running container as `irisowner` with no password and no shipped account touched (M3), so no intent gap. (3) AD-15: the only setup call is `Installer.Run(root, profile)`, once at build, so a restart or a second `up` runs no installer and is safe by construction (first start would rerun it, and its kit fetch, on every restart, which a crash-restarting demo cannot rely on); `root` is the fixed in-image folder `/opt/ocurush/` and the profile is the compose build argument `PROFILE`, set from the environment variable `OCURUSH_PROFILE` (default `local`). The demo host sets `OCURUSH_PROFILE=demo` in its environment or its git-ignored `.env`, and its override file still changes only ports and the restart policy, as AD-18 says; the `deferred:` item in the frontmatter is resolved this way. (4) AD-17 and portability: the install time moves into the build and the container is ready about 6 s after the build (M4); no `sudo`, no bind mount, no volume (M1, M2); `iris start` in a `RUN` step worked on arm64 and its amd64 behavior is proven by Story 1.5's workflow. (5) Failure is clearer: a failing installer fails the build step with its message on the judge's console. Each `down` then `up` starts from the installed image, a fresh world, which matches AD-18.

Consequences for later stories: `ci/stack.sh` already builds on `up` and removes locally built images on `down`; every stack builds the current source, so a throwaway stack tests what a judge runs; Story 1.2 chooses the Dockerfile layer order and may raise the build's time budget in `stack.sh`.

## Verification

**Commands:**
- `bash tests/ci/repo.test.sh` (loop) -- expected: exit 0, every check reported as passed. mutations (run 2026-12-03): compose port changed to `"${OCURUSH_WEB_PORT-52773}:52773"` → the three `compose ports on 127.0.0.1` checks of `repo.test.sh` red (3 failed); `*.csv` line removed from `.gitignore` → `git ignores content/x.csv` and `git ignores kit/BOM.csv` red. `exit 2` changed to `exit 0` in the unknown-suite branch of `ci/gate.sh` → `gate.sh refuses an unknown suite and lists the suites` red. Review pass: `bash "$f" || rc=1` changed to `|| true` in `ci/gate.sh` -> `gate.sh fails when its suite file fails` red; image tag changed to `latest` in `docker-compose.yml` -> `compose runs the pinned image` red; `git rm --cached web/art/.gitkeep` -> `seed folder web/art exists and is tracked` red (index restored with `git add -N`). Files restored from copies; checksums identical.
- `bash tests/ci/stack.test.sh` (loop, `timeout: 600000`) -- expected: exit 0, every matrix row reported, no `ocr-1-1-*` container, volume or network left (`docker ps -a --filter label=com.docker.compose.project --format '{{.Labels}}' | grep -c ocr-1-1` is 0). mutations (run 2026-12-03): `trap cleanup EXIT` replaced by `:` in `stack.sh` → `failing up` and `no container, network or volume of the failed project is left` red; cap threshold raised from 2 to 99 → `third stack` red; printed `web=` port replaced by `1` → `the instance answers HTTP on the printed port` red, and `ci/gate.sh shell` prints `FAIL shell` (the gate's pinning case). Review pass: the `docker info` check removed from `cmd_down` in `stack.sh` -> `down with docker unreachable` red; the timeout pattern `^[1-9][0-9]*$` loosened to `^[0-9]+$` -> `refused: up with a zero timeout` red. Files restored from copies; checksums identical; nothing `ocr-1-1*` left in Docker.
- `bash ci/gate.sh` (once, `timeout: 600000`) -- expected: `PASS shell`, exit 0.
- `uv run --no-cache .claude/skills/bmad-architecture/scripts/lint_spine.py --workspace _bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03` (once) -- expected: `"ok": true`, no `ad_id`/`ad_fields`/`placeholder` finding.

**Shared surfaces:** `ci/gate.sh`'s suite list, `docker-compose.yml`'s service name `iris`, published port and the `OCURUSH_WEB_PORT` variable, `ci/stack.sh`'s printed `project=`/`web=` lines, `.gitignore`. No other test asserts on them yet. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- `### Measurements` under Design Notes lists M1 to M4 with commands and results, and the spine's Deferred item names the chosen form and the exact one command.
- After the stage, `docker ps -a` and `docker volume ls` show nothing named `ocr-1-1-*`, and `docker image ls` shows no `ocr-1-1-measure`.

## Auto Run Result

Status: done
Blocking condition: none

**Implemented:** `docker-compose.yml` (pinned image, `127.0.0.1` port, healthcheck), `ci/stack.sh` (`up`/`down`, two-project cap, trap), `ci/gate.sh` (suite `shell`), the `*.csv` ignore rule, the Structural Seed folders, and shell tests under `tests/ci/`. The one-command form is decided and written into the spine's Deferred item: install at image build, the judge's command is `docker compose up -d --build --wait`, the profile comes from `OCURUSH_PROFILE`. Measurements M1 to M4 are under Design Notes.

**Files:** `docker-compose.yml`; `ci/stack.sh`; `ci/gate.sh`; `tests/ci/lib.sh`, `repo.test.sh`, `stack.test.sh`; `.gitignore`; `.gitkeep` seed files; the spine's Deferred item; this spec.

**Review:** 42 findings from four layers: high 0, medium 5, low 30, false 2, maybe-false 5. Patches applied: 5 medium and 9 low rows in the review pass, among them `down` failing when the daemon is unreachable, a hermetic gate-failure test, image and healthcheck pin checks, git-tracked seed check, trap armed after the precondition, timeout validation rows, `check` printing failure output. Deferred: one item (build-related behavior of `stack.sh` once Story 1.2 adds `build:`), in frontmatter. Every rejected finding and its reason is in the triage log.

**Follow-up review recommended:** false (no high patched; two medium patched, converged by re-running every suite).

**Verification:** `repo.test.sh` 39 passed; `stack.test.sh` 32 passed; `ci/gate.sh` printed `PASS shell`, exit 0; `lint_spine.py` `"ok": true`, 0 findings. Mutations recorded under Verification. No `ocr-1-1*` container, volume, network or image remains.

**Residual risks:** amd64 and build-time install not measured (Story 1.5 and 1.2); the cap check is not atomic; the healthcheck says the instance and web server are up, not that a production is.
