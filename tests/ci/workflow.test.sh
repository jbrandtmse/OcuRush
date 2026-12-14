#!/usr/bin/env bash
# Checks of .github/workflows/amd64-install.yml, ci/readme-block.sh and ci/health-check.sh,
# no container.
# Workflow shape (read through the system Ruby's YAML): the triggers are pushes to main and
# ci-check/** only; top-level permissions are contents: read and no job sets its own; one job
# on ubuntu-24.04 with a time limit and the bash shell; no secret or token text; every action
# is pinned to a full commit SHA and the only action is actions/checkout without persisted
# credentials; the steps are checkout, df, the runner's CPUs (nproc and the model name), the pull of the Dockerfile's FROM pin (the check also fails on a pull of
# another image, a workflow without the pull and a pull after the install), the README's install block (from
# ci/readme-block.sh), the health check, the content gate (bash ci/content-gate.sh . rush-week,
# with no condition) and the failure diagnostics, last; no step continues on
# error or sets its own shell or folder; the workflow, its job and its steps use only known
# keys (no env, and no job-level if, continue-on-error or defaults); the checkout SHA is in
# the spine's Stack table.
# ci/readme-block.sh on fixture READMEs: no markers, an empty block, a missing file, an
# unclosed block, two blocks and a marker inside a line each fail; a fenced block prints
# without its fences.
# Health check: a python3 standard-library server on a port the OS picks serves
# ocurush/api/health from a scratch folder. The right body passes, also with extra keys; a
# status other than ok, a wrong version, a body that is not a JSON object, an empty body, a
# 404 and a closed port each exit 1 with a message that names the URL. With no argument and
# COMPOSE_PROJECT_NAME unset, as in the workflow, a docker shim stands in for
# `docker compose port iris 52773`: the port it gives is used, and no port fails naming the
# compose service.
# Needs: ruby, python3, jq, curl.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO" || exit 1

WF=.github/workflows/amd64-install.yml
SPINE=_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md
SHA=3d3c42e5aac5ba805825da76410c181273ba90b1
WANT=$(sed -n 's/^Parameter VERSION = "\([^"]*\)";.*/\1/p' src/OcuRush/Engine/Config.cls | head -1)

for tool in ruby python3 jq curl; do
  command -v "$tool" >/dev/null || {
    echo "workflow.test: $tool is required" >&2
    exit 1
  }
done

WORK=$(mktemp -d) || exit 1
SERVER_PID=
cleanup() {
  [ -n "$SERVER_PID" ] && kill "$SERVER_PID" 2>/dev/null
  rm -rf "$WORK"
}
trap cleanup EXIT

# The workflow as JSON. Psych reads the key "on" as the Boolean true.
J="$WORK/workflow.json"
ruby -ryaml -rjson -e 'puts JSON.generate(YAML.load_file(ARGV[0]))' "$WF" >"$J" 2>"$WORK/ruby.err"
yaml_parses() { [ -s "$J" ] && jq -e . "$J" >/dev/null || { cat "$WORK/ruby.err"; return 1; }; }
check "the workflow YAML parses" yaml_parses

# jq_ok <filter>: true when the filter gives true over the workflow JSON.
jq_ok() { jq -e "$1" "$J" >/dev/null; }

check "triggers are pushes to main and ci-check/** only" \
  jq_ok '(.on // .["true"]) as $t | ($t | keys) == ["push"] and ($t.push | keys) == ["branches"] and (($t.push.branches | sort) == ["ci-check/**","main"])'
check "top-level permissions are contents: read" jq_ok '.permissions == {"contents":"read"}'
check "no job sets permissions" jq_ok '[.jobs[] | has("permissions")] | any | not'
check "there is exactly one job" jq_ok '.jobs | length == 1'
check "the job runs on ubuntu-24.04" jq_ok '.jobs | to_entries[0].value["runs-on"] == "ubuntu-24.04"'
check "the job has a time limit of 1 to 60 minutes" \
  jq_ok '.jobs | to_entries[0].value["timeout-minutes"] | (type == "number") and . >= 1 and . <= 60'
check "the default shell is bash" jq_ok '.defaults.run.shell == "bash"'

no_secret_text() { ! grep -n -E 'secrets[.[]|\$\{\{[^}]*(secrets|token)|github[.[].?token|GITHUB_TOKEN|token:' "$WF"; }
check "the file has no secrets., secrets[, github.token, GITHUB_TOKEN, token: or expression naming secrets or a token" no_secret_text

pinned_actions() {
  local uses
  uses=$(jq -r '.jobs[].steps[] | .uses // empty' "$J")
  [ -n "$uses" ] || return 1
  ! printf '%s\n' "$uses" | grep -v -E '^[A-Za-z0-9._-]+/[A-Za-z0-9._/-]+@[0-9a-f]{40}$'
}
check "every action is pinned to a full commit SHA" pinned_actions
check "the only action is actions/checkout at the pinned SHA, without persisted credentials" \
  jq_ok '[.jobs[].steps[] | select(has("uses"))] | length == 1 and .[0].uses == "actions/checkout@'"$SHA"'" and .[0].with["persist-credentials"] == false'

# The README block, from the one reader.
BLOCK=$(bash ci/readme-block.sh) || BLOCK=
check "the README has an install block" test -n "$BLOCK"

# ci/readme-block.sh on fixture READMEs: no markers, an empty block, a missing file, an
# unclosed block, two blocks and a marker inside a line each exit 1 with nothing on stdout;
# a fenced block prints without its fences.
block_fails() {
  local out rc
  out=$(bash ci/readme-block.sh "$1" 2>/dev/null)
  rc=$?
  [ "$rc" -eq 1 ] && [ -z "$out" ] || { echo "rc=$rc out=$out"; return 1; }
}
printf 'no markers here\n' >"$WORK/none.md"
printf '<!-- install-commands -->\n```\n```\n<!-- /install-commands -->\n' >"$WORK/empty.md"
printf 'x\n<!-- install-commands -->\n```\ndocker compose up\n```\n<!-- /install-commands -->\ny\n' >"$WORK/fenced.md"
check "readme-block fails on a README with no markers" block_fails "$WORK/none.md"
check "readme-block fails on an empty block" block_fails "$WORK/empty.md"
check "readme-block fails on a missing file" block_fails "$WORK/absent.md"
printf '<!-- install-commands -->\n```\ndocker compose up\n```\nprose\n' >"$WORK/unclosed.md"
printf '<!-- install-commands -->\na\n<!-- /install-commands -->\n<!-- install-commands -->\nb\n<!-- /install-commands -->\n' >"$WORK/two.md"
printf 'see <!-- install-commands --> here\n```\ndocker compose up\n```\n' >"$WORK/inline.md"
check "readme-block fails on an unclosed block" block_fails "$WORK/unclosed.md"
check "readme-block fails on two marked blocks" block_fails "$WORK/two.md"
check "readme-block fails on a marker inside a line" block_fails "$WORK/inline.md"
block_prints_unfenced() { [ "$(bash ci/readme-block.sh "$WORK/fenced.md")" = "docker compose up" ]; }
check "readme-block prints a fenced block without its fences" block_prints_unfenced

# A second block, named: the README's ipm-commands block prints on its own, the default block is untouched by it, a name that is not lower-case letters, digits and hyphens is refused,
# and a block of another name is not read as the default one.
printf 'x\n<!-- install-commands -->\n```\ndocker compose up\n```\n<!-- /install-commands -->\n<!-- ipm-commands -->\n```\nzpm "install a"\n```\n<!-- /ipm-commands -->\n' >"$WORK/named.md"
printf 'x\n<!-- ipm-commands -->\n```\nzpm "install a"\n```\n<!-- /ipm-commands -->\n' >"$WORK/only-ipm.md"
named_block_prints() { [ "$(bash ci/readme-block.sh "$WORK/named.md" ipm-commands)" = 'zpm "install a"' ] && [ "$(bash ci/readme-block.sh "$WORK/named.md")" = "docker compose up" ]; }
check "readme-block prints the named block, and the default block beside it" named_block_prints
printf 'x\n<!-- task-2-commands -->\n```\ncurl "http://127.0.0.1:52773/x"\n```\n<!-- /task-2-commands -->\n' >"$WORK/digit-name.md"
digit_block_prints() { [ "$(bash ci/readme-block.sh "$WORK/digit-name.md" task-2-commands)" = 'curl "http://127.0.0.1:52773/x"' ]; }
check "readme-block prints a block whose name holds a digit" digit_block_prints
named_block_missing_fails() {
  local out rc
  out=$(bash ci/readme-block.sh "$WORK/only-ipm.md" 2>/dev/null)
  rc=$?
  [ "$rc" -eq 1 ] && [ -z "$out" ] || { echo "rc=$rc out=$out"; return 1; }
}
check "readme-block fails for the default block when the README has only the IPM block" named_block_missing_fails
# A name that is not lower-case letters, digits and hyphens (a space, a slash, a semicolon, a leading digit, a dot and a star, a capital) is refused even when
# the README marks a block of exactly that name: without the name check, the block would print.
odd_name_refused() {
  local out rc
  printf 'x\n<!-- %s -->\n```\nodd\n```\n<!-- /%s -->\n' "$1" "$1" >"$WORK/odd-name.md"
  out=$(bash ci/readme-block.sh "$WORK/odd-name.md" "$1" 2>/dev/null)
  rc=$?
  [ "$rc" -eq 1 ] && [ -z "$out" ] || { echo "rc=$rc out=$out"; return 1; }
}
check "readme-block refuses a marked block whose name holds a space" odd_name_refused 'task 2'
check "readme-block refuses a marked block whose name holds a slash" odd_name_refused 'task/2'
check "readme-block refuses a marked block whose name holds a semicolon" odd_name_refused 'task;2'
check "readme-block refuses a marked block whose name begins with a digit" odd_name_refused '2task'
check "readme-block refuses a marked block whose name holds a dot and a star" odd_name_refused 'ipm.*'
check "readme-block refuses a marked block whose name holds a capital" odd_name_refused 'Task-2'
# The README's IPM block is one line, and one of two: the load form from the clone folder (D3), or the release-day form once the package is in the registry.
ipm_block_is_allowed() {
  local block
  block=$(bash ci/readme-block.sh "$1" ipm-commands) || return 1
  [ "$block" = 'zpm "load /home/irisowner/OcuRush"' ] || [ "$block" = 'zpm "install ocurush"' ]
}
readme_has_ipm_command() { ipm_block_is_allowed README.md; }
check "the README's ipm-commands block is the one command zpm \"load /home/irisowner/OcuRush\" or zpm \"install ocurush\"" readme_has_ipm_command
ipm_fixture() { printf 'x\n<!-- ipm-commands -->\n```\n%b\n```\n<!-- /ipm-commands -->\n' "$1" >"$WORK/ipm-fixture.md"; }
ipm_fixture_allowed() { ipm_fixture "$1" && ipm_block_is_allowed "$WORK/ipm-fixture.md"; }
ipm_fixture_refused() { ipm_fixture "$1" && ! ipm_block_is_allowed "$WORK/ipm-fixture.md"; }
check "an ipm-commands block of the load form is allowed" ipm_fixture_allowed 'zpm "load /home/irisowner/OcuRush"'
check "an ipm-commands block of the release form is allowed" ipm_fixture_allowed 'zpm "install ocurush"'
check "an ipm-commands block that loads another folder is refused" ipm_fixture_refused 'zpm "load /home/irisowner/Elsewhere"'
check "an ipm-commands block of another package is refused" ipm_fixture_refused 'zpm "install ocurush-x"'
check "an ipm-commands block of two lines is refused" ipm_fixture_refused 'zpm "load /home/irisowner/OcuRush"\nzpm "install ocurush"'
PIN=$(sed -n 's/^FROM \([^ ]*\).*/\1/p' Dockerfile | head -1)
steps_match_in() {
  jq -e --arg block "$BLOCK" --arg pin "$PIN" '
    .jobs | to_entries[0].value.steps as $s
    | ($s | length) == 8
      and ($s[0].uses | startswith("actions/checkout@"))
      and ($s[1].run | rtrimstr("\n")) == "df -h /"
      and $s[2].name == "Show the runner'"'"'s CPUs"
      and ($s[2].run | rtrimstr("\n")) == "nproc && grep -m1 '"'"'model name'"'"' /proc/cpuinfo"
      and $s[3].name == "Pull the base image"
      and ($s[3].run | rtrimstr("\n")) == ("docker pull " + $pin)
      and ($s[4].run | rtrimstr("\n")) == $block
      and ($s[5].run | rtrimstr("\n")) == "bash ci/health-check.sh"
      and ($s[6].run | rtrimstr("\n")) == "bash ci/content-gate.sh . rush-week"
      and $s[7].if == "failure()"
      and ($s[7].run | rtrimstr("\n")) == "docker compose ps -a\ndocker compose logs --no-color --tail 200 iris"
      and ([$s[1], $s[2], $s[3], $s[4], $s[5], $s[6]] | all(has("if") | not))' "$1" >/dev/null
}
steps_match() { steps_match_in "$J"; }
check "the steps are checkout, df, the runner's CPUs, the pull of the Dockerfile's pin, the README block, the health check, the content gate and the failure diagnostics, in that order" steps_match
# The pull step pulls exactly the Dockerfile's FROM pin, and the check fails on a copy with another image, a copy without the step and a copy with the step moved after the install.
check "the Dockerfile has a FROM pin" test -n "$PIN"
pull_step_is_the_pin() { [ "$(jq -r '.jobs | to_entries[0].value.steps[] | select(.name == "Pull the base image") | .run' "$J" | sed 's/[[:space:]]*$//')" = "docker pull $PIN" ]; }
check "the step Pull the base image runs docker pull on exactly the Dockerfile's pin" pull_step_is_the_pin
broken_copy_fails() {
  local filter=$1
  jq "$filter" "$J" >"$WORK/broken.json" && ! steps_match_in "$WORK/broken.json"
}
check "the step check fails on a pull of another image" broken_copy_fails '.jobs |= with_entries(.value.steps |= map(if .name == "Pull the base image" then .run = "docker pull example.invalid/other:1" else . end))'
check "the step check fails on a workflow without the pull step" broken_copy_fails '.jobs |= with_entries(.value.steps |= map(select(.name != "Pull the base image")))'
check "the step check fails on a pull after the install" broken_copy_fails '.jobs |= with_entries(.value.steps |= (.[0:3] + [.[4], .[3]] + .[5:]))'
check "no step continues on error or sets its own shell or folder" \
  jq_ok '[.jobs[].steps[] | has("continue-on-error") or has("working-directory") or has("shell")] | any | not'
# Only known keys at each level, so no env, job-level if, continue-on-error or defaults can let
# a failing install pass or change what the README command runs.
check "the workflow, its job and its steps use only known keys" \
  jq_ok '(keys - ["name","on","true","permissions","defaults","jobs"]) == [] and .defaults == {"run":{"shell":"bash"}} and ([.jobs[] | keys - ["runs-on","timeout-minutes","steps"]] | add // [] | length == 0) and ([.jobs[].steps[] | keys - ["name","uses","with","run","if"]] | add // [] | length == 0)'

spine_has_sha() { grep -q "actions/checkout.*$SHA" "$SPINE"; }
check "the spine's Stack table has the checkout SHA" spine_has_sha

# --- ci/health-check.sh against a stub server ---------------------------------
SERVE="$WORK/serve"
mkdir -p "$SERVE/ocurush/api" || exit 1
PORTFILE="$WORK/port"
python3 -I -c '
import functools, http.server, sys
handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=sys.argv[1])
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
open(sys.argv[2], "w").write(str(server.server_address[1]))
server.serve_forever()
' "$SERVE" "$PORTFILE" >/dev/null 2>&1 &
SERVER_PID=$!
disown "$SERVER_PID"
for _ in $(seq 1 50); do
  [ -s "$PORTFILE" ] && break
  sleep 0.1
done
PORT=$(cat "$PORTFILE" 2>/dev/null)
[[ $PORT =~ ^[0-9]+$ ]] || {
  echo "workflow.test: the stub server did not start" >&2
  exit 1
}
BASE=http://127.0.0.1:$PORT

# run_health <body|-> : serves the body (or no file for -), runs the health check against it.
run_health() {
  if [ "$1" = - ]; then
    rm -f "$SERVE/ocurush/api/health"
  else
    printf '%s' "$1" >"$SERVE/ocurush/api/health"
  fi
  OUT=$(bash ci/health-check.sh "$BASE" 2>&1)
  RC=$?
}

health_passes() {
  local body="{\"status\":\"ok\",\"version\":\"$WANT\"}"
  run_health "$body"
  [ "$RC" -eq 0 ] && [ "$OUT" = "health: $BASE/ocurush/api/health 200 $body" ] || { echo "rc=$RC $OUT"; return 1; }
}
check "the right body passes and prints the health: line" health_passes

health_extra_keys() {
  run_health "{\"status\":\"ok\",\"version\":\"$WANT\",\"weather\":\"clear\"}"
  [ "$RC" -eq 0 ] || { echo "rc=$RC $OUT"; return 1; }
}
check "extra keys in the body pass" health_extra_keys

# health_fails <body|-> <regex>: the health check exits 1 with a health-check: line that names
# the URL and matches the regex.
health_fails() {
  run_health "$1"
  [ "$RC" -eq 1 ] || { echo "rc=$RC $OUT"; return 1; }
  printf '%s\n' "$OUT" | grep -q '^health-check: ' || { echo "no health-check: message: $OUT"; return 1; }
  printf '%s\n' "$OUT" | grep -q -- "$BASE/ocurush/api/health" || { echo "the message does not name the URL: $OUT"; return 1; }
  printf '%s\n' "$OUT" | grep -q -E -- "$2" || { echo "the message does not match $2: $OUT"; return 1; }
}
check 'status "down" fails' health_fails "{\"status\":\"down\",\"version\":\"$WANT\"}" "status 'down'"
check 'a version other than VERSION fails' health_fails "{\"status\":\"ok\",\"version\":\"not-$WANT\"}" "version 'not-$WANT'"
check 'a body that is not a JSON object fails' health_fails '[1]' 'not a JSON object'
check 'an empty body fails' health_fails '' 'not a JSON object'
check 'a missing file (404) fails' health_fails - 'answered 404'

closed_port_fails() {
  local free
  free=$(python3 -I -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
  OUT=$(bash ci/health-check.sh "http://127.0.0.1:$free" 2>&1)
  RC=$?
  [ "$RC" -eq 1 ] && printf '%s\n' "$OUT" | grep -q "^health-check: no answer from http://127.0.0.1:$free/ocurush/api/health" || { echo "rc=$RC $OUT"; return 1; }
}
check "a closed port fails" closed_port_fails

# --- the no-argument path: the port comes from `docker compose port iris 52773` -------------
# A docker shim on PATH answers only that exact call. The checks run with COMPOSE_PROJECT_NAME
# unset, as the workflow's step 4 does (compose names the project after the folder), and use no
# container. ci/install-test.sh runs the same path on a real stack whose project
# COMPOSE_PROJECT_NAME names.
SHIM="$WORK/shim"
mkdir -p "$SHIM" || exit 1
cat >"$SHIM/docker" <<'SHIMEOF'
#!/usr/bin/env bash
if [ "$*" = "compose port iris 52773" ]; then
  printf '%s\n' "${SHIM_ANSWER:-}"
  exit 0
fi
echo "docker shim: unexpected call: $*" >&2
exit 2
SHIMEOF
chmod +x "$SHIM/docker"

noarg_health() {
  OUT=$(unset COMPOSE_PROJECT_NAME; PATH="$SHIM:$PATH" SHIM_ANSWER="$1" bash ci/health-check.sh 2>&1)
  RC=$?
}
noarg_reads_port() {
  local body="{\"status\":\"ok\",\"version\":\"$WANT\"}"
  printf '%s' "$body" >"$SERVE/ocurush/api/health"
  noarg_health "0.0.0.0:$PORT"
  [ "$RC" -eq 0 ] && [ "$OUT" = "health: $BASE/ocurush/api/health 200 $body" ] || { echo "rc=$RC $OUT"; return 1; }
}
check "with no argument the port is read from docker compose port iris 52773" noarg_reads_port
noarg_bad_port() {
  noarg_health ""
  [ "$RC" -eq 1 ] && printf '%s\n' "$OUT" | grep -q '^health-check: cannot read the web port of the compose service iris' || { echo "rc=$RC $OUT"; return 1; }
}
check "with no argument and no published port it fails naming the service" noarg_bad_port

finish
