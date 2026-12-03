---
title: 'Story 1.5: The amd64 install check on GitHub Actions'
type: 'feature'
created: '2026-12-03'
status: 'done'
baseline_revision: '32b86f8421545788b0ed45474935b1f0de22a986'
baseline_commit: '32b86f8421545788b0ed45474935b1f0de22a986'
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

### Review Findings

Code review 2026-12-03, first review, tier full-opus (layers: blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor). 31 raw findings: 12 entries, 6 rejected.

- [x] [Review][Patch] (medium; fix-risk low; in-story; AC 1) The workflow test checked keys only on steps. A job-level `continue-on-error: true`, `if: false` or `defaults`, or an `env:` at any level, passed all 28 checks, though each makes a failing install green or the install not verbatim. Add a key allowlist for the top level, the job and each step. [tests/ci/workflow.test.sh:105]
- [x] [Review][Patch] (low) `ci/readme-block.sh` accepted an unclosed block (exit 0, printing the rest of the README, removal line included, which the install test then runs), joined two marked blocks, and matched a marker quoted inside a line. [ci/readme-block.sh:18]
- [x] [Review][Patch] (low) `ci/health-check.sh` dropped the reason it failed: `curl -s` hid curl's error and exit code, and `docker compose port` errors went to /dev/null, so refused, timed out and no container read the same. [ci/health-check.sh:31,40]
- [x] [Review][Patch] (low) The JSON checks compared `jq -r` output in the shell: a 200 with an empty or `null` body was reported as "status ''", and a trailing newline in `status` or `version` was stripped before the compare. [ci/health-check.sh:43]
- [x] [Review][Patch] (low) "The way the workflow does" was not so: the workflow sets no `COMPOSE_PROJECT_NAME` (compose names the project after the checkout folder), and the docker shim refused that call shape, so the runner's shape was never tried locally. [tests/ci/workflow.test.sh:182; ci/install-test.sh:16,199]
- [x] [Review][Patch] (low) Test comments: the `jq_ok` and `health_fails` usage lines named arguments the functions do not take, and the header did not list the readme-block fixtures, the non-object and extra-key cases or the no-argument checks. [tests/ci/workflow.test.sh:2,46,159]
- [x] [Review][Patch] (low) The no-secrets check missed `secrets['X']`, `toJSON(secrets)` and `github['token']`. [tests/ci/workflow.test.sh:59]
- [x] [Review][Patch] (low; Rule 19) The AC 2 `mutation:` line named a check, "version 0.0.0 fails", that the implement-stage review renamed. [## Verification]
- [x] [Review][Patch] (low) DW-34 carried no QA result and no cause. Trailers added: QA's non-reproduction, the cause (inference: `%BuildCube` saves the `build` row before taking the cube lock for 1 s; when the minute synch holds it, the build fails with #20005 and the row keeps no `CubeSize`) and a probe. [deferred-work.md DW-34]
- [x] [Review][Defer] (medium; fix-risk low; in-epic) The green run of AC 3 will prove an install without 1.3's service user and 1.6's custom objects and late cubes (REST calls during the build, not measured). AD-12 puts the first run right after the install epic, and no `ci-check/` run is planned after 1.6. [.github/workflows/amd64-install.yml] — deferred: routed to 1-6 (DW-35).
- [x] [Review][Defer] (maybe-false; medium if true) One health attempt right after `--wait`. The compose healthcheck counts any HTTP answer as healthy (`curl -s` without `-f`), and the reason under "Decided in-stage" is inaccurate: 1.4's install test reads health only after the build-log checks and four `iris session` calls, not at once. [ci/health-check.sh:40] — deferred: by-design (DW-37). Measured on arm64: three fresh container starts each answered health 0 s after `--wait`; the CI run's step 4 settles it on amd64.
- [x] [Review][Defer] (low) README line 5 ("put it before each `docker` command") read with line 20 gives the DW-27 form; the new lines right after correct it. [README.md:5] — deferred: by-design, the README changes only by the `sudo` line and 8.3 completes it (DW-36).

Rejected:
- false: AC 3 has no mutation and no run. By design: its evidence is the lead's run after the commit.
- low: `closed_port_fails` frees a port, then connects to it. Another process taking that port within milliseconds is theoretical.
- low: stale spec records (the matrix's `0.0.0` example, the Auto Run Result's 26 checks, no mutation for the non-object case). The fix is a spec edit; Rule 19 asks one mutation per AC, and QA's line says 28.
- low: hanging probes can outlast the 30-minute job, and a cancelled job skips `if: failure()`. A hang is not shown, and a step timeout is a new guard; reopen_if a run times out with no logs (as triaged before).
- low: the diagnostics do not print the health probe's log. The spec fixes the step's two commands.
- low: a sudoers rule without SETENV refuses `sudo OCURUSH_WEB_PORT=...`. The README line is ruling U-1's.

## Spec Change Log

## Review Triage Log

### 2026-12-03 -- Review pass
- verdicts: 31 findings -- high 0, medium 3, low 28, false 0, maybe-false 0 (one medium root cause, the hard-coded version, in three rows)
- findings:
  - `[low]` `[reject]` Blind: diagnostics step skipped when the job times out or is cancelled (`if: failure()`) -- the intent contract fixes `if: failure()`; a hang is not shown reachable. reopen_if a run times out with no logs.
  - `[low]` `[reject]` Blind: one health attempt, compose healthcheck probes UtilHome not the route -- decided in-stage; the installer registers the web app at build time, and the 1.4 install test reads health at once and passes. reopen_if a CI run is red with 404 or refused right after `--wait`.
  - `[low]` `[patch]` Blind: step "Free disk before the install" only prints `df` -- renamed "Show free disk before the install".
  - `[medium]` `[patch]` Blind: the stub tests hard-code version 0.1.0 -- the test now reads `Parameter VERSION` from Config.cls like the script (same finding as Edge 9 and verification-gap 3).
  - `[low]` `[patch]` Blind: valid non-object JSON reported as "not JSON" -- message is now "not a JSON object", and a `[1]` case pins it.
  - `[low]` `[patch]` Blind: `tests/ci/workflow.test.sh` mode 644, the other tests 755 -- made executable.
  - `[low]` `[reject]` Blind: no `workflow_dispatch` -- excluded by the intent's Never list.
  - `[low]` `[patch]` Edge 1: non-object JSON misreported -- same as the Blind row above.
  - `[low]` `[reject]` Edge 2: numeric `.version` equal to VERSION -- VERSION is "0.1.0"; no JSON number prints equal to it. Theoretical.
  - `[low]` `[patch]` Edge 3: curl honors `http_proxy` for the loopback URL -- added `--noproxy '*'`.
  - `[low]` `[reject]` Edge 4: `docker compose port` printing `:0` -- not reachable for a published port; the failure message still names the URL.
  - `[low]` `[reject]` Edge 5: no retry -- same as Blind row 2.
  - `[low]` `[reject]` Edge 6: `cancelled()` -- same as Blind row 1.
  - `[low]` `[reject]` Edge 7: disk step frees nothing -- the rename covers the naming; the spec prepares a cleanup rework only if a run needs it.
  - `[low]` `[reject]` Edge 8: no `concurrency` group -- decided in-stage (Design Notes).
  - `[medium]` `[patch]` Edge 9: hard-coded version in stub tests -- same as the Blind version row.
  - `[low]` `[reject]` Edge 10: secrets check lists only four strings -- the list is the spec's own.
  - `[low]` `[reject]` Edge 11: a second workflow file or job key goes unchecked -- not part of the spec's checks; a new workflow is its own story's review.
  - `[low]` `[reject]` Edge 12: spine SHA grep not limited to the table -- the pattern needs `actions/checkout` and the SHA on one line; only the Stack row has that.
  - `[low]` `[reject]` Edge 13: missing README makes the negated grep pass -- the positive README check fails first.
  - `[low]` `[reject]` Edge 14: `sudo env VAR=...` -- the README line is fixed by AC 4 and ruling U-1.
  - `[low]` `[reject]` Edge 15: two messages when readme-block fails -- cosmetic.
  - `[low]` `[reject]` Edge 16: claim that `--wait` covers the route -- same as Blind row 2.
  - `[low]` `[patch]` verification-gap 1: `ci/readme-block.sh` missing/empty/fenced behavior untested -- four fixture checks added to `workflow.test.sh`; mutation recorded.
  - `[low]` `[reject]` verification-gap 2: AC 3 has no test -- by design; its evidence is the lead's CI run.
  - `[medium]` `[patch]` verification-gap 3: hard-coded version -- same as the Blind version row.
  - `[low]` `[reject]` verification-gap other: several workflow checks have no recorded mutation -- Rule 19 asks one per AC; each filter is falsifiable.
  - `[low]` `[patch]` verification-gap other: `log_message` assignment on a partial does nothing -- removed; stub output is discarded anyway.
  - `[low]` `[reject]` verification-gap other: curl proxy sensitivity -- same as Edge 3 (patched).
  - `[low]` `[reject]` verification-gap other: sudo regex misses `$P sudo` forms -- the regex is the spec's.
  - `[low]` `[reject]` intent-alignment: the amd64 proof (reading B) needs the lead's push -- by design (Lead-run CI step).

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
- mutation: AC 1 -- adding `pull_request:` to the triggers turned "triggers are pushes to main and ci-check/** only" red; `contents: write` turned "top-level permissions are contents: read" red; `runs-on: ubuntu-latest` turned "the job runs on ubuntu-24.04" red; a job `env:` with `${{ secrets.X }}` turned "the file has no secrets., ..." red; checkout by `@v7` turned "every action is pinned to a full commit SHA" and the checkout-pin check red; step 3 as `docker compose up -d --build` and steps 3 and 4 swapped each turned the step-sequence check red. Each reverted; the workflow file is byte-identical to the backup.
- mutation: AC 2 -- `health-check.sh` ignoring the version turned "a version other than VERSION fails" red (re-run in code review); exiting 0 when curl fails turned "a closed port fails" red; reading port 52774 instead of 52773 made `ci/install-test.sh` fail with "health-check: cannot read the web port of the compose service iris" (exit 1). Reverted, byte-identical.
- mutation: AC 4 -- removing the `sudo OCURUSH_WEB_PORT=52774 ...` line turned "README shows the port override after sudo" red in `tests/ci/repo.test.sh`. Reverted, byte-identical.
- mutation: ci/readme-block.sh -- both `exit 1` lines changed to `exit 0` turned "readme-block fails on a README with no markers", "... on an empty block" and "... on a missing file" red in `workflow.test.sh`. Reverted, byte-identical.
- Results (implement stage, 2026-12-03): `workflow.test.sh` 22 passed; `repo.test.sh` 46 passed; `build.test.sh` 17 passed; `ci/install-test.sh` ok, elapsed=30 with `health: http://127.0.0.1:62366/ocurush/api/health 200 {"status":"ok","version":"0.1.0"}`; `gate.sh shell`, `unit` and `install` each PASS; `lint_spine.py` `"ok": true`. One earlier install-test run (the port mutation's first try) failed on the pre-existing cube-built check (SalesShipmentCube read empty); a rerun passed, so it is a flake in that check, not in this story.
- (QA) `tests/ci/workflow.test.sh` gains two checks on the no-argument path of `ci/health-check.sh` (28 checks now): a `docker` shim on PATH answers only `compose port iris 52773` and only with `COMPOSE_PROJECT_NAME` set; one check reads the port from it and passes against the stub server, one gets no port and fails naming the compose service. No new file.
- mutation: (QA) AC 2, no-argument path -- `health-check.sh` asking `port iris 52774` instead of `52773` turned "with no argument the port is read from docker compose port iris 52773" red (27 passed, 1 failed) with no container. Reverted; `git status --short` unchanged.
- (QA) DW-34 not reproduced: `gate.sh install`, two more `ci/install-test.sh` runs and one extra fresh stack gave all five cube-built lines with sizes; 60 repeats of the cube-built read on a settled stack, across a minute-task synch, gave no empty value.
- (code review) `workflow.test.sh` has 33 checks: a key allowlist, a wider no-secrets pattern, three more readme-block fixtures and an empty-body case. The docker shim now answers with `COMPOSE_PROJECT_NAME` unset, as on the runner.
- mutation: (code review) AC 1, keys -- `continue-on-error: true` on the job, and `env:` on the install step, each turned "the workflow, its job and its steps use only known keys" red (32 passed, 1 failed); a comment `# ${{ secrets['X'] }}`, which the old pattern let through, turned "the file has no secrets., ..." red. Each reverted; the workflow file is byte-identical.
- mutation: (code review) AC 2 -- dropping the JSON-object type check turned "a body that is not a JSON object fails" and "an empty body fails" red; asking `port iris 52774` turned "with no argument the port is read from docker compose port iris 52773" red with `COMPOSE_PROJECT_NAME` unset. Reverted, byte-identical.
- mutation: (code review) ci/readme-block.sh -- dropping `END { if (on) exit 2 }` turned "readme-block fails on an unclosed block" red. Reverted, byte-identical.
- (code review) Results: `gate.sh shell`, `unit` and `install` each PASS (install elapsed=29, all five cube-built lines with sizes, the `health:` line 200). The workflow's steps 3 and 4 back to back, in a scratch copy whose folder names the project `ocr-1-5-cicheck` (no `COMPOSE_PROJECT_NAME`): the health check answered 200 at 0 s after `--wait` on three fresh container starts (arm64); the project was removed.
- CI run: https://github.com/jbrandtmse/OcuRush/actions/runs/47125637520 -- push of `f3a3121` to `ci-check/epic1-amd64`, `ubuntu-24.04` amd64, conclusion `success` on the first run (1 of at most 10), 2 min 44 s (14:20:57Z to 14:23:41Z, 2026-12-03). `df -h /`: `/dev/root 72G 60G 13G 84% /`. Health step: `200 {"status":"ok","version":"0.1.0"}`. The branch is left in place (deleting branches is the owner's).

**Shared surfaces:** the README install section (the marked block is read by `ci/install-test.sh` and now the workflow test; the removal line is grepped by the install test); the `ci/*.sh` set that `build.test.sh` copies; the `shell` suite's file list (`tests/ci/*.test.sh`); `repo.test.sh`'s seed check on `.github/workflows`; the install test's output lines; the spine's Stack table. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- After the stage, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-1-5-*`, and the pinned base image is still present.

## Auto Run Result

Status: done
Blocking condition: none

Summary: the amd64 workflow `.github/workflows/amd64-install.yml`, the committed health check `ci/health-check.sh`, the shared README block reader `ci/readme-block.sh`, the install test's use of both, the workflow shape and stub-server tests in `tests/ci/workflow.test.sh`, the DW-27 `sudo` README line with its `repo.test.sh` check, and the spine Stack row for `actions/checkout`. The GitHub run is the lead's step and has not happened; `CI run:` under `## Verification` is still empty.

Files changed:
- `.github/workflows/amd64-install.yml` -- new; `.github/workflows/.gitkeep` removed.
- `ci/readme-block.sh`, `ci/health-check.sh` -- new.
- `ci/install-test.sh` -- reads the block through `ci/readme-block.sh`; runs `ci/health-check.sh` and prints its line.
- `tests/ci/workflow.test.sh` -- new, 26 checks.
- `tests/ci/repo.test.sh` -- DW-27 checks.
- `README.md` -- `sudo` form of the port override.
- `ARCHITECTURE-SPINE.md` -- Stack row for `actions/checkout` (lint `"ok": true`).

Review: 31 findings (high 0, medium 3 in one root cause, low 28). Patches applied: stub tests read the expected version from `Config.cls`; "not a JSON object" message; `--noproxy '*'` on the health curl; step renamed "Show free disk before the install"; fixture checks for `ci/readme-block.sh`; dead `log_message` line removed; test file made executable. Deferred: none. Rejected with reasons: see the Review Triage Log.
Follow-up review recommended: false (one medium root cause patched; no high).

Verification performed: `workflow.test.sh` 26 passed; `repo.test.sh` 46 passed; `build.test.sh` 17 passed; `ci/install-test.sh` ok, elapsed=31, with the `health:` line `200 {"status":"ok","version":"0.1.0"}`; `gate.sh shell`, `unit` and `install` each PASS; `lint_spine.py` ok; no `ocr-1-5-*` container, volume, network or image remains.

Residual risks: the amd64 runner's free disk and first pull are unmeasured until the lead's push; the diagnostics step does not run on a job timeout (`if: failure()` is fixed by the intent); one health attempt with no retry.
