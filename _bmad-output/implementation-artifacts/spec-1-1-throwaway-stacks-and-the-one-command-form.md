---
title: 'Story 1.1: Throwaway stacks and the one-command form'
type: 'chore'
created: '2026-12-03'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
warnings: [oversized]
deferred:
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

## Verification

**Commands:**
- `bash tests/ci/repo.test.sh` (loop) -- expected: exit 0, every check reported as passed. mutation (record when run): change the compose port to `"${OCURUSH_WEB_PORT-52773}:52773"` → repo test red.
- `bash tests/ci/stack.test.sh` (loop, `timeout: 600000`) -- expected: exit 0, every matrix row reported, no `ocr-1-1-*` container, volume or network left (`docker ps -a --filter label=com.docker.compose.project --format '{{.Labels}}' | grep -c ocr-1-1` is 0). mutations (record when run): drop the trap in `stack.sh` → failure-after-start case red; drop the cap check → third-stack case red.
- `bash ci/gate.sh` (once, `timeout: 600000`) -- expected: `PASS shell`, exit 0.
- `uv run --no-cache .claude/skills/bmad-architecture/scripts/lint_spine.py --workspace _bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03` (once) -- expected: `"ok": true`, no `ad_id`/`ad_fields`/`placeholder` finding.

**Shared surfaces:** `ci/gate.sh`'s suite list, `docker-compose.yml`'s service name `iris`, published port and the `OCURUSH_WEB_PORT` variable, `ci/stack.sh`'s printed `project=`/`web=` lines, `.gitignore`. No other test asserts on them yet. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- `### Measurements` under Design Notes lists M1 to M4 with commands and results, and the spine's Deferred item names the chosen form and the exact one command.
- After the stage, `docker ps -a` and `docker volume ls` show nothing named `ocr-1-1-*`, and `docker image ls` shows no `ocr-1-1-measure`.

## Auto Run Result

Status: ready-for-dev
Blocking condition: none

Planned only (halt after planning). Spec meets the READY FOR DEVELOPMENT standard; no intent gap found. One planning observation is in frontmatter `deferred:` (AD-18 profile selection on the demo host) for the lead's harvest.
