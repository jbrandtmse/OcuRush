---
title: 'Story 1.5: The amd64 install check on GitHub Actions'
type: 'feature'
created: '2026-12-03'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** The install is proven only on arm64 macOS. Nothing shows that a judge on amd64 Linux, the most common platform, can clone the repository and run the README's one command. The README's port override also fails for a judge who needs `sudo`, because `sudo` drops a variable set before it (DW-27).

**Approach:** Add one small GitHub Actions workflow, `.github/workflows/amd64-install.yml`. It checks out the pushed commit on `ubuntu-24.04` and runs the README's install block verbatim. Then it runs a new committed health check, `ci/health-check.sh`, against `GET /ocurush/api/health`. Local `tests/ci/` checks pin the workflow's shape. The local install test runs the same health check on its throwaway stack. The README gains the `sudo` form of the port override. After the story's commit, the lead pushes the epic head to `ci-check/epic1-amd64` and records the green run's link here.

## Boundaries & Constraints

**Always:**
- The workflow triggers only on `push` to the branches `main` and `ci-check/**`. It has no other event, no `paths`/`tags` filter and no `workflow_dispatch`. It has `permissions: contents: read` at the top, and no job sets `permissions`. It has one job, `runs-on: ubuntu-24.04` (a standard runner, so included minutes only), with `timeout-minutes: 30` and `defaults.run.shell: bash` (GitHub runs this as `bash -eo pipefail`, so any failing command fails the step).
- The workflow uses no secrets. The file never contains `secrets.`, `github.token`, `GITHUB_TOKEN` or a `token:` input. The one action is `actions/checkout` pinned to the full commit SHA `3d3c42e5aac5ba805825da76410c181273ba90b1` (v7.0.1, MIT), with `persist-credentials: false`. Its automatic read-only job token is the only credential, and it is scoped by `contents: read`.
- The steps, in order: (1) checkout; (2) `df -h /` (a measurement for the record); (3) the README's install block, character for character, as one `run:`; (4) `bash ci/health-check.sh`; (5) a diagnostics step with `if: failure()` that prints `docker compose ps -a` and `docker compose logs --no-color --tail 200 iris`. No step has `continue-on-error`, `working-directory` or its own `shell`. Steps 3 and 4 have no `if:`.
- The README block is read from one place: `ci/readme-block.sh` prints the lines between `<!-- install-commands -->` and `<!-- /install-commands -->` without the fences. `ci/install-test.sh` and `tests/ci/workflow.test.sh` both use it.
- `ci/health-check.sh [base-url]`: with no argument, the base is `http://127.0.0.1:<port>`, where the port is read from `docker compose port iris 52773` in the current folder (this honors `COMPOSE_PROJECT_NAME`). It sends `GET <base>/ocurush/api/health` with no credentials and a 30 s cap. It passes only on `200` with JSON `.status == "ok"` and `.version` equal to the `Parameter VERSION` value in `src/OcuRush/Engine/Config.cls`, read from the script's own repository. Extra keys are allowed, since 3.3 and 4.2 add fields. On success it prints one line, `health: <url> 200 <body>`, and exits 0. Otherwise it writes `health-check: <what failed, with the URL and what came back>` to stderr and exits 1.
- Local stacks are throwaway `ocr-1-5-*` projects from `ci/stack.sh` and `ci/install-test.sh` (`OCR_STORY_KEY=1-5`), bound to 127.0.0.1, at most two at once, and removed before the stage ends (AD-12).

**Never:**
- The stage never pushes, never starts a workflow run, never calls `gh workflow run` and never creates or deletes a branch. The GitHub run is the lead's step (Design Notes, "Lead-run CI step").
- No `pull_request`, `schedule` or `workflow_dispatch` trigger; no larger or self-hosted runner; no paid minutes; no stored secret; no registry login (the base image pulls anonymously).
- The workflow does not replace the local gate and gates no story (AD-12). It does not run `ci/install-test.sh`, the unit classes or the play-through (2.7 does not exist yet).
- No change to the Dockerfile, `docker-compose.yml`, the installer or any ObjectScript class. The README changes only by the `sudo` port line (8.3 completes the README).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| CI happy path | Lead pushes the epic head to `ci-check/epic1-amd64` | One run on `ubuntu-24.04`: checkout, `df`, the README command builds and starts the stack, the health check prints `health: http://127.0.0.1:52773/ocurush/api/health 200 {"status":"ok","version":"0.1.0"}`; the run is green | Red: a `[CI]` rework item for this story (Lead-run CI step) |
| Other refs | Push to `OCR-epic1`, a tag, a pull request | No run | none |
| Install fails on CI | Build error or unhealthy container | The install step is red; the health check is skipped; the diagnostics step prints `ps` and the logs | job red |
| Health wrong | `404`, `.status` not `ok`, `.version` not `VERSION`, or no answer | `health-check.sh` exits 1 with a plain message naming the URL and what it got | step red |
| Health check locally (integration) | `ci/install-test.sh` after the install, in the scratch copy with `COMPOSE_PROJECT_NAME=ocr-1-5-install`, no argument | Prints the `health:` line; the install test goes on | install test fails |
| Health stub cases | `tests/ci/workflow.test.sh` runs a python3 standard-library HTTP server on 127.0.0.1 that serves `ocurush/api/health` from a scratch folder | Right body passes; `"status":"down"`, version `0.0.0`, a missing file (`404`) and a closed port each fail with exit 1 | test fails naming the case |
| Workflow drift | The README block changes, or the workflow gains a trigger, a secret, a wider permission, another runner or an unpinned action | `tests/ci/workflow.test.sh` red, naming the check | none |
| sudo port override (DW-27) | README | Holds the line `sudo OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait` and no line that puts the variable before `sudo` | `tests/ci/repo.test.sh` red |

</intent-contract>

## Code Map

- `README.md` -- install section. The marked block (lines 9–13) is `docker compose up -d --build --wait`. The port override is at lines 17–21. Line 5 says to put `sudo` before each `docker` command. Add the `sudo` form after the port override.
- `ci/install-test.sh` -- line ~52: `BLOCK=$(awk …)` extracts the README block. Replace it with `ci/readme-block.sh`, and keep its failure message. `$SCRATCH` is a copy of `git ls-files -co --exclude-standard`, so it holds `ci/`. `install_block` runs with `COMPOSE_PROJECT_NAME=$NAME`. The health `fetch` is at line ~195. Add a call to `ci/health-check.sh` from `$SCRATCH` with `COMPOSE_PROJECT_NAME=$NAME` and no argument, beside the existing detailed checks, which stay. Update the header comment.
- `tests/ci/build.test.sh` lines ~111–124 -- the time-limit case copies `ci/*.sh` into a scratch folder and runs `ci/install-test.sh` there. The new `ci/readme-block.sh` comes along through that glob. Keep it working.
- `tests/ci/repo.test.sh` -- static checks. `SEED_DIRS` (line ~146) includes `.github/workflows`, and the folder must hold a tracked file: the new workflow replaces `.github/workflows/.gitkeep`. Add the DW-27 README check here.
- `tests/ci/lib.sh` -- `check`, `out_has`, `finish`; `REPO`. New tests use it.
- `ci/gate.sh` -- the `shell` suite runs every `tests/ci/*.test.sh`, so the new test joins it with no edit.
- `src/OcuRush/Engine/Config.cls` line 12 -- `Parameter VERSION = "0.1.0";`, the value health reports.
- `src/OcuRush/Api/Game.cls` -- `GET /health` (Story 1.4). It is read only, never changed.
- YAML locally: `ruby -ryaml -rjson` (the macOS system Ruby 2.6, standard library). Psych reads the unquoted key `on:` as the Boolean `true`, so after `JSON.generate` it appears as `"true"`. Read the triggers as `.on // .true`. PyYAML is not installed; do not add it.
- Spine `## Stack` (line ~224) has `CI runner | GitHub Actions ubuntu-24.04`. Add the checkout row next to it.
- Measured while planning (2026-12-03): the base image's manifest list has `linux/amd64` and `linux/arm64/v8`. The amd64 layers total 1.62 GB compressed (6.5 GB unpacked). An anonymous pull token from `containers.intersystems.com` reads the manifest (`200`), so CI needs no login. The repository is private; Actions are enabled, with all actions allowed and no SHA-pinning requirement. `actions/checkout` latest is v7.0.1 at `3d3c42e5aac5ba805825da76410c181273ba90b1`, MIT. The free disk on the runner is not measured (inference: the image plus the built layer, about 9–11 GB, fits). Step 2's `df` records it.

## Tasks & Acceptance

**Execution:**
- `ci/readme-block.sh` -- new. `ci/readme-block.sh [README]` (default: the repository's `README.md`) prints the marked block without fences and exits 1, with nothing printed, when the block is missing or empty. -- one reader of the block (Rule 2).
- `ci/health-check.sh` -- new, as in Always. Needs curl and jq, plus docker compose when no argument is given.
- `ci/install-test.sh` -- use `ci/readme-block.sh`. After the existing health checks, run `(cd "$SCRATCH" && COMPOSE_PROJECT_NAME=$NAME bash ci/health-check.sh)`, print its line, and fail on a non-zero exit. -- the integration consumer; it rehearses the workflow's step 4 text locally.
- `.github/workflows/amd64-install.yml` -- new, as in Always, with `name: amd64 install` and a top comment saying what it proves and that it gates no story. Step 3's `run:` is the README block exactly (a `|` block if it has more than one line). `git rm .github/workflows/.gitkeep`.
- `tests/ci/workflow.test.sh` -- new, static plus a stub server; no container. Needs ruby, python3, jq and curl. Checks: the YAML parses; the triggers equal `{"push":{"branches":["ci-check/**","main"]}}` (order-free) and nothing else; top-level `permissions` equals `{"contents":"read"}` and no job has `permissions`; there is exactly one job, with `runs-on` `ubuntu-24.04`, `timeout-minutes` from 1 to 60, and shell `bash`; the file text has no `secrets.`, `github.token`, `GITHUB_TOKEN` or `token:`; every `uses:` matches `@[0-9a-f]{40}$`, and the only action is `actions/checkout` with `persist-credentials` false; the step sequence equals [checkout, `df -h /`, the README block from `ci/readme-block.sh`, `bash ci/health-check.sh`, the diagnostics with `if: failure()`]; no step has `continue-on-error`, `working-directory` or `shell`; the checkout SHA appears in the spine's Stack table. Then the matrix's "Health stub cases". The server is a python3 standard-library server on a port the OS picks, stopped on exit.
- `tests/ci/repo.test.sh` -- DW-27: README has the `sudo OCURUSH_WEB_PORT=52774 …` line and no line matching `OCURUSH_WEB_PORT=[0-9]* sudo`.
- `README.md` -- after the port override block add: "With `sudo`, put the variable after `sudo`, which drops variables set before it:" and a fenced block `sudo OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait` (DW-27, unattended ruling U-1).
- `ARCHITECTURE-SPINE.md` (Rule 20) -- add a Stack row: `actions/checkout (CI only) | v7.0.1, pinned to commit 3d3c42e5aac5ba805825da76410c181273ba90b1 (MIT)`. Refresh `updated:`. Run `uv run --no-cache _bmad/scripts/memlog.py append --workspace <spine-dir> --type decision --text "Stack: actions/checkout v7.0.1 pinned by SHA for the amd64 workflow (AD-12); prevents an unpinned action"`, then `lint_spine.py`, and require `"ok": true`.
- Lead, after the story's commit (not the stage): the Lead-run CI step in Design Notes.

**Acceptance Criteria:**
- Given `.github/workflows/amd64-install.yml`, when `tests/ci/workflow.test.sh` reads it, then it runs on `ubuntu-24.04`, triggers only on pushes to `ci-check/**` and `main`, has `permissions: contents: read`, and uses no secrets. Its steps run the README's block verbatim from the checked-out clone, then `ci/health-check.sh`, and any failing command fails the run.
- Given a stack installed by the README block, when `ci/install-test.sh` runs `ci/health-check.sh` the way the workflow does (no argument, project from `COMPOSE_PROJECT_NAME`), then it prints the `health:` line with `200` and the version. This is the integration AC: the consumers are the install test locally and the workflow on GitHub.
- Given the story's commit pushed by the lead to `ci-check/epic1-amd64`, when the workflow runs, then it is green on amd64 Linux, and the run's link, head SHA, duration and `df` reading are recorded under `## Verification`. If more than 10 runs are needed, the story stops with a question for the planner.
- Given the README, when a judge who needs `sudo` reads the port override, then it shows `sudo OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait` (DW-27).

## Spec Change Log

## Review Triage Log

## Design Notes

**Governing decisions:** AD-12 above all: one workflow on `ubuntu-24.04` that runs the README's one-command install from a clean clone and then the check; triggers only `ci-check/**` and `main`; `contents: read`; no secrets; included minutes only; it does not gate stories; at most 10 runs, then the planner is asked. Also AD-13 (no secrets; the only credential is the read-only, unpersisted job token), AD-15 (the README's command calls the one installer; verbatim), AD-18 (health answers `200` with the version; the demo-time amd64 check is 8.x's), AD-7 (the play-through step comes with 2.7). Conventions: README, Public text. Stack: CI runner.

**Lead-run CI step (after the story's commit; the stages never push):**
1. Push the epic head: `git push origin OCR-epic1:refs/heads/ci-check/epic1-amd64`. Later pushes only fast-forward; never force-push.
2. Poll in foreground calls about 60 s apart, never `Monitor`: `gh run list --workflow amd64-install.yml --branch ci-check/epic1-amd64 --limit 5 --json databaseId,headSha,status,conclusion,url`. Wait until the run whose `headSha` equals the pushed SHA has `status` `completed` (inference: about 10 to 20 minutes).
3. Green: record under `## Verification` → `CI run:` the URL, head SHA, conclusion, duration and step 2's `df -h /` line, then make a bookkeeping commit.
4. Red: `gh run view <id> --log-failed`. That is a `[CI]` rework item for this story (the failed-smoke path); fix it, commit, and push the new head to the same branch. Count every run of this workflow on `ci-check/**` for this story, re-runs included. If it is not green within 10 runs, stop the story with a question for the planner.
5. Leave `ci-check/epic1-amd64` in place. Deleting branches is owner-only. A push to `main` also runs the workflow; that is the owner's.
- Prepared rework, if a run fails with "no space left on device" (inference that it will not): add a step before the install, `sudo rm -rf /usr/share/dotnet /usr/local/lib/android /opt/ghc` (literal paths on the throwaway runner), and update the expected step list in `tests/ci/workflow.test.sh`.

**Veto-window items (for the lead):**
- New third-party dependency: `actions/checkout` v7.0.1 (GitHub's own action, MIT, pinned by full SHA). The repository is private, so a clone needs a credential. Hand-rolled `git clone` with the job token would handle a credential in the workflow's own text, which is less safe (default 2). Recorded in the spine's Stack (Rule 20).
- Security posture: the job token is GitHub's automatic token, read-only through `contents: read`, and not persisted (`persist-credentials: false`). No stored secret is used, which matches the owner's "no secrets".
- Public text: one README sentence and line, as unattended ruling U-1 worded it.

**Decided in-stage:**
- The health check is a committed script, not inline YAML, so that it is tested locally (stub cases) and rehearsed on a real stack by `ci/install-test.sh`. That matters with a budget of 10 runs. It checks `.status` and `.version` with jq rather than comparing the whole body, so 3.3 and 4.2 can add fields. It makes one attempt with no retry: `--wait` returns after the healthcheck passes, and 1.4's install test reads health immediately and passes.
- `df -h /` and the failure diagnostics are the only extra steps. There is no `concurrency` group and no `docker compose down`, because the runner is thrown away.
- The YAML is parsed with the system Ruby's standard library. That adds no dependency, where PyYAML or actionlint would.
- The DW-27 check is in `repo.test.sh` (static README checks). The workflow's checks are in the new `workflow.test.sh`.

**Ledger inbox (Rule 17):** DW-27 is addressed by the README task, the matrix row "sudo port override" and AC 4.

**Integration ACs:** consumer `ci/install-test.sh` runs `ci/health-check.sh` against the real stack and prints its line (AC 2). Consumer `.github/workflows/amd64-install.yml` runs it on GitHub (AC 3).
**Consumes:** 1.4's `GET /ocurush/api/health` and `Engine.Config` `VERSION`; 1.2's README block, `ci/install-test.sh` and `ci/stack.sh`; 1.1's gate.
**Consumed-by:** 2.7 (adds the play-through step after the health check, per AD-12, and updates the expected step list); 3.3 and 4.2 (new health fields, with no change needed here); 8.x (the amd64 check at the first demo deployment, AD-18; the release on `main` runs it too); 8.3 (completes the README; the block stays marked).
**Extend, don't copy (Rule 2):** the block reader moves out of `ci/install-test.sh` into `ci/readme-block.sh`, used by both. The health check is new; `install-test.sh` keeps its detailed HTTP rows (cookies, content type, errors), which the workflow does not need.

**Observation for the lead:** Story 2.7's ACs do not say to add the play-through to this workflow, though AD-12 and this story's AC ("once it exists") expect it. Routing a bullet to 2.7 is the lead's call (another epic's unplanned story: veto window).

## Verification

**Commands:**
- `bash tests/ci/workflow.test.sh` (loop) -- expected: exit 0, every check `ok`.
- `bash tests/ci/repo.test.sh` (loop) -- expected: exit 0.
- `OCR_STORY_KEY=1-5 bash ci/install-test.sh` (loop, `timeout: 600000`) -- expected: exit 0; a `health: http://127.0.0.1:<port>/ocurush/api/health 200 {"status":"ok","version":"0.1.0"}` line; `elapsed=` at most 360.
- `bash tests/ci/build.test.sh` (loop, `timeout: 600000`) -- expected: exit 0 (the time-limit case still works with `ci/readme-block.sh`).
- `OCR_STORY_KEY=1-5 bash ci/gate.sh shell` (once, `timeout: 600000`), then `OCR_STORY_KEY=1-5 bash ci/gate.sh unit` (once, `timeout: 600000`), then `OCR_STORY_KEY=1-5 bash ci/gate.sh install` (once, `timeout: 600000`) -- each prints `PASS <suite>`.
- `uv run --no-cache .claude/skills/bmad-architecture/scripts/lint_spine.py --workspace _bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03` (once) -- expected: `"ok": true`.
- Planned mutations (Rule 19; the implement stage records each as a `mutation:` line):
  - AC 1: add `pull_request:` → workflow test red; `contents: write` → red; `runs-on: ubuntu-latest` → red; an `env:` with `${{ secrets.X }}` → red; checkout by `@v7` → red; step 3 becomes `docker compose up -d --build` → red; step 3 and step 4 swapped → red.
  - AC 2: `health-check.sh` ignores the version → the stub's version-`0.0.0` case red; exits 0 when curl fails → the closed-port case red; with no argument it reads port 52774 instead of 52773 → `ci/install-test.sh` red.
  - AC 4: the `sudo` line removed → `repo.test.sh` red.
  - AC 3 has no mutation; its evidence is the run link.
- CI run: (the lead records it here.)

**Shared surfaces:** the README install section (the marked block is read by `ci/install-test.sh` and now the workflow test; the removal line is grepped by the install test); the `ci/*.sh` set that `build.test.sh` copies; the `shell` suite's file list (`tests/ci/*.test.sh`); `repo.test.sh`'s seed check on `.github/workflows`; the install test's output lines; the spine's Stack table. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- After the stage, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-1-5-*`, and the pinned base image is still present.

## Auto Run Result

Status: ready-for-dev
Blocking condition: none
