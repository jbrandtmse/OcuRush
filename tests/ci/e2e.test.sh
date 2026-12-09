#!/usr/bin/env bash
# ci/e2e.sh behaviors, run on a scratch copy of ci/e2e.sh and ci/bounded.sh with a stub docker, node, curl and
# ci/stack.sh, so no Docker, no Node and no browser are needed. The stubs log every call. The checks cover what
# runs before any docker call (an unknown suite, a stack name that is no ocr-* project, Node under 26, no
# tests/node_modules, a @playwright/test that is not 1.65.2, and for browser a missing Chromium headless shell),
# and what the script does with a stack: one that OCR_E2E_STACK names is neither started nor removed, one it
# starts is removed on exit, also after a red run, and each suite runs its projects, specs and base URL.
# A stub sleep (a no-op while SHIM_NO_SLEEP is set) lets the 60-try health wait end at once, and a stub node
# that hangs lets a one-second time limit expire, so neither branch takes real time.
# Needs: bash, jq, grep, sed, pgrep. No Docker, no Node.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

SCRATCH=$(mktemp -d) || exit 1
cleanup() { rm -rf "$SCRATCH"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

TREE=$SCRATCH/repo
mkdir -p "$SCRATCH/bin" "$SCRATCH/elsewhere" "$SCRATCH/shell" "$TREE/ci" "$TREE/tests/node_modules/@playwright/test"
: >"$SCRATCH/shell/INSTALLATION_COMPLETE"
cp "$REPO/ci/e2e.sh" "$REPO/ci/bounded.sh" "$TREE/ci/"
printf '{"name":"@playwright/test","version":"1.65.2"}\n' >"$TREE/tests/node_modules/@playwright/test/package.json"

cat >"$SCRATCH/bin/docker" <<'STUB'
#!/usr/bin/env bash
echo "docker $*" >>"$SHIM_DIR/calls.log"
case "$*" in
  *" exec -T iris true"*) exit "${SHIM_UP:-0}" ;;
  *" port iris 52773"*) echo "${SHIM_PORT:-127.0.0.1:55555}" ;;
esac
exit 0
STUB
cat >"$SCRATCH/bin/node" <<'STUB'
#!/usr/bin/env bash
echo "node $*" >>"$SHIM_DIR/calls.log"
case "$*" in
  "-v") echo "${SHIM_NODE_V:-v26.8.1}" ;;
  *"install --dry-run"*) echo "Chrome Headless Shell 1 (playwright chromium-headless-shell v1)"; echo "  Install location:    ${SHIM_SHELL_DIR}" ;;
  *" test "*)
    echo "OCR_BASE_URL=$OCR_BASE_URL" >>"$SHIM_DIR/calls.log"
    echo "OCR_E2E_PROJECT=$OCR_E2E_PROJECT" >>"$SHIM_DIR/calls.log"
    [ -n "${SHIM_NODE_HANG:-}" ] && exec "$SHIM_REAL_SLEEP" 30
    exit "${SHIM_NODE_RC:-0}"
    ;;
esac
exit 0
STUB
cat >"$SCRATCH/bin/curl" <<'STUB'
#!/usr/bin/env bash
echo "curl $*" >>"$SHIM_DIR/calls.log"
printf '%s' "${SHIM_HEALTH:-200}"
STUB
cat >"$SCRATCH/bin/sleep" <<'STUB'
#!/usr/bin/env bash
[ -n "${SHIM_NO_SLEEP:-}" ] && exit 0
exec "$SHIM_REAL_SLEEP" "$@"
STUB
cat >"$TREE/ci/stack.sh" <<'STUB'
#!/usr/bin/env bash
echo "stack $*" >>"$SHIM_DIR/calls.log"
case "$1" in
  up) echo "project=ocr-$2-$3"; echo "web=127.0.0.1:44444" ;;
esac
exit "${SHIM_STACK_RC:-0}"
STUB
REAL_SLEEP=$(command -v sleep)
chmod +x "$SCRATCH/bin/docker" "$SCRATCH/bin/node" "$SCRATCH/bin/curl" "$SCRATCH/bin/sleep" "$TREE/ci/stack.sh"

# e2e <env assignments...> -- <args...>: runs the scratch copy from outside the repository with the stubs first on
# the PATH; output in $OUT, status in $RC, the stubs' record in $SCRATCH/calls.log.
e2e() {
  local envs=()
  while [ "$1" != -- ]; do envs+=("$1"); shift; done
  shift
  : >"$SCRATCH/calls.log"
  OUT=$(cd "$SCRATCH/elsewhere" && env SHIM_DIR="$SCRATCH" SHIM_SHELL_DIR="$SCRATCH/shell" SHIM_REAL_SLEEP="$REAL_SLEEP" PATH="$SCRATCH/bin:$PATH" ${envs[@]+"${envs[@]}"} bash "$TREE/ci/e2e.sh" "$@" 2>&1)
  RC=$?
}
no_docker_call() { ! grep -qE '^(docker|stack) ' "$SCRATCH/calls.log"; }
no_run() { ! grep -qE '^node .* test ' "$SCRATCH/calls.log"; }

unknown_suite_exits_2() {
  e2e -- nosuch
  [ "$RC" -eq 2 ] && out_has '^usage: ci/e2e.sh <contract\|browser>' && no_docker_call && no_run
}
check "an unknown suite exits 2 before any docker call" unknown_suite_exits_2

no_suite_exits_2() {
  e2e --
  [ "$RC" -eq 2 ] && no_docker_call
}
check "no suite exits 2 before any docker call" no_suite_exits_2

refuses_a_stack_that_is_no_ocr_project() {
  e2e OCR_E2E_STACK=c50-rush-a -- contract
  [ "$RC" -eq 1 ] && out_has "OCR_E2E_STACK 'c50-rush-a' is not an ocr-<story-key>-<purpose> project name" && no_docker_call && no_run
}
check "OCR_E2E_STACK naming something other than an ocr-* project (the dev slot, say) is refused before any docker call" refuses_a_stack_that_is_no_ocr_project

refuses_node_under_26() {
  e2e SHIM_NODE_V=v25.9.0 -- contract
  [ "$RC" -eq 1 ] && out_has 'Node 26 or newer is needed' && out_has 'ci/e2e-setup.sh' && no_docker_call && no_run
}
check "Node under 26 is refused with the setup message and no docker call" refuses_node_under_26

refuses_missing_node_modules() {
  mv "$TREE/tests/node_modules" "$SCRATCH/node_modules.away"
  e2e -- contract
  local rc=$RC
  mv "$SCRATCH/node_modules.away" "$TREE/tests/node_modules"
  [ "$rc" -eq 1 ] && out_has 'tests/node_modules/@playwright/test is missing' && out_has 'ci/e2e-setup.sh' && no_docker_call && no_run
}
check "a missing tests/node_modules is refused with the setup message and no docker call" refuses_missing_node_modules

refuses_another_version() {
  printf '{"name":"@playwright/test","version":"1.64.0"}\n' >"$TREE/tests/node_modules/@playwright/test/package.json"
  e2e -- contract
  local rc=$RC
  printf '{"name":"@playwright/test","version":"1.65.2"}\n' >"$TREE/tests/node_modules/@playwright/test/package.json"
  [ "$rc" -eq 1 ] && out_has '@playwright/test is 1.64.0, not 1.65.2' && out_has 'ci/e2e-setup.sh' && no_docker_call && no_run
}
check "a @playwright/test version other than 1.65.2 is refused with the setup message and no docker call" refuses_another_version

refuses_a_missing_browser_for_browser_only() {
  e2e SHIM_SHELL_DIR="$SCRATCH/no-such-shell" OCR_E2E_STACK=ocr-9-9-shim -- browser
  local browser_rc=$RC browser_out=$OUT browser_docker=0
  no_docker_call || browser_docker=1
  e2e SHIM_SHELL_DIR="$SCRATCH/no-such-shell" OCR_E2E_STACK=ocr-9-9-shim -- contract
  [ "$browser_rc" -eq 1 ] && [ "$browser_docker" -eq 0 ] && grep -q 'the Chromium headless shell is missing' <<<"$browser_out" && grep -q 'ci/e2e-setup.sh' <<<"$browser_out" \
    && [ "$RC" -eq 0 ]
}
check "browser refuses a missing Chromium headless shell before any docker call, and contract needs none" refuses_a_missing_browser_for_browser_only

refuses_a_bad_time_limit() {
  e2e OCR_E2E_TIMEOUT=soon -- contract
  [ "$RC" -eq 1 ] && out_has 'OCR_E2E_TIMEOUT must be a positive number of seconds' && no_docker_call
}
check "a time limit that is not a number of seconds is refused before any docker call" refuses_a_bad_time_limit

external_stack_is_neither_started_nor_removed() {
  e2e OCR_E2E_STACK=ocr-9-9-shim -- contract contract/contract.spec.js
  [ "$RC" -eq 0 ] || { echo "rc=$RC $OUT"; return 1; }
  ! grep -qE '^docker .* (up|down|rm|stop)( |$)' "$SCRATCH/calls.log" && ! grep -q '^stack ' "$SCRATCH/calls.log" \
    && grep -q '^docker compose .* -p ocr-9-9-shim exec -T iris true' "$SCRATCH/calls.log" \
    && grep -q '^OCR_BASE_URL=http://127.0.0.1:55555$' "$SCRATCH/calls.log" && grep -q '^OCR_E2E_PROJECT=ocr-9-9-shim$' "$SCRATCH/calls.log" \
    && grep -q 'curl .*http://127.0.0.1:55555/ocurush/api/health' "$SCRATCH/calls.log" \
    && grep -qE '^node .*/cli.js test --config tests/playwright.config.js --project=contract contract/contract.spec.js$' "$SCRATCH/calls.log"
}
check "a stack named by OCR_E2E_STACK is used as given: no up and no down, the health route is waited for, and the contract project runs the given spec" external_stack_is_neither_started_nor_removed

external_stack_not_running_is_refused() {
  e2e OCR_E2E_STACK=ocr-9-9-shim SHIM_UP=1 -- contract
  [ "$RC" -eq 1 ] && out_has 'the stack ocr-9-9-shim is not running' && no_run && ! grep -qE '^(docker .* (up|down)( |$)|stack )' "$SCRATCH/calls.log"
}
check "an OCR_E2E_STACK that is not running is refused, with no run and no start or removal" external_stack_not_running_is_refused

browser_runs_both_browser_projects() {
  e2e OCR_E2E_STACK=ocr-9-9-shim -- browser e2e/phases.spec.js
  [ "$RC" -eq 0 ] && grep -qE '^node .*/cli.js test --config tests/playwright.config.js --project=desktop --project=tablet e2e/phases.spec.js$' "$SCRATCH/calls.log"
}
check "browser runs the desktop and tablet projects on the given spec" browser_runs_both_browser_projects

own_stack_is_started_and_removed() {
  e2e OCR_STORY_KEY=9-9 -- browser
  [ "$RC" -eq 0 ] || { echo "rc=$RC $OUT"; return 1; }
  grep -q '^stack up 9-9 browser$' "$SCRATCH/calls.log" && grep -q '^stack down ocr-9-9-browser$' "$SCRATCH/calls.log" \
    && grep -q '^OCR_BASE_URL=http://127.0.0.1:44444$' "$SCRATCH/calls.log" && grep -q '^OCR_E2E_PROJECT=ocr-9-9-browser$' "$SCRATCH/calls.log"
}
check "without OCR_E2E_STACK it starts ocr-<key>-<suite> and removes it on exit" own_stack_is_started_and_removed

own_stack_is_removed_after_a_red_run() {
  e2e OCR_STORY_KEY=9-9 SHIM_NODE_RC=1 -- contract
  [ "$RC" -eq 1 ] && grep -q '^stack up 9-9 contract$' "$SCRATCH/calls.log" && grep -q '^stack down ocr-9-9-contract$' "$SCRATCH/calls.log"
}
check "a red run exits non-zero and still removes the stack it started" own_stack_is_removed_after_a_red_run

default_key_names_the_gate_stack() {
  e2e -- contract
  [ "$RC" -eq 0 ] && grep -q '^stack up gate contract$' "$SCRATCH/calls.log" && grep -q '^stack down ocr-gate-contract$' "$SCRATCH/calls.log"
}
check "the default story key is gate" default_key_names_the_gate_stack

a_stack_that_fails_to_start_runs_nothing() {
  e2e SHIM_STACK_RC=1 -- contract
  [ "$RC" -eq 1 ] && no_run && ! grep -q '^stack down' "$SCRATCH/calls.log"
}
check "a stack that fails to start runs nothing and is not removed by e2e.sh (ci/stack.sh removes its own failed start)" a_stack_that_fails_to_start_runs_nothing

a_stack_not_bound_to_127_runs_nothing() {
  e2e SHIM_PORT=0.0.0.0:55555 OCR_E2E_STACK=ocr-9-9-shim -- contract
  [ "$RC" -eq 1 ] && out_has 'no web address on 127.0.0.1' && no_run && ! grep -q '^curl ' "$SCRATCH/calls.log"
}
check "a stack that is not bound to 127.0.0.1 is refused before any request or run" a_stack_not_bound_to_127_runs_nothing

a_stack_whose_health_never_answers_200_runs_nothing() {
  e2e SHIM_HEALTH=000 SHIM_NO_SLEEP=1 OCR_STORY_KEY=9-9 -- contract
  [ "$RC" -eq 1 ] && out_has 'api/health did not answer 200' && no_run \
    && [ "$(grep -c '^curl .*api/health' "$SCRATCH/calls.log")" -eq 60 ] && grep -q '^stack down ocr-9-9-contract$' "$SCRATCH/calls.log"
}
check "a stack whose health route never answers 200 is tried 60 times, runs nothing, exits 1 and is still removed" a_stack_whose_health_never_answers_200_runs_nothing

a_run_that_passes_its_time_limit_is_stopped() {
  e2e SHIM_NODE_HANG=1 OCR_E2E_TIMEOUT=1 OCR_STORY_KEY=9-9 -- contract
  [ "$RC" -eq 124 ] && out_has 'the contract run passed its time limit of 1 seconds' && grep -q '^stack down ocr-9-9-contract$' "$SCRATCH/calls.log"
}
check "a run that passes OCR_E2E_TIMEOUT is stopped, exits 124 with the time-limit message, and still removes the stack" a_run_that_passes_its_time_limit_is_stopped

finish
