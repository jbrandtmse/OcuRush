#!/usr/bin/env bash
# ci/host-timings.sh, the script the Contest Planner runs on the demo host (Story 8.2b, owner conditions U-154). No container and no instance: the static checks read the script's
# text and each one also runs against a broken copy that it must reject; the dynamic checks run a copy of the script in a scratch tree (no .git folder) with a docker shim that logs
# each call and a stand-in for ci/stack.sh.
# Static: every compose project the script names is ocr-host-timings, started and removed only through ci/stack.sh (up host timings, down "$STACK", names), and the stub's name is
# ocr-host-timings-stub; the stub is a docker run with no -p, --publish or -P and with --network container:<the iris container>; a trap on EXIT, INT and TERM runs cleanup, which
# removes the stub and calls ci/stack.sh down; no non-comment line reads Credentials, Security.Users, StoredPassword or a Password property; the gate's report file is saved and
# put back (also by cleanup); the nginx image is the digest pin of ci/demo-test.sh; AD-17's numbers (advance 2 and 4, click 0.5 and 1, reset 1 and 2, install 180) are in the script;
# the instance session writes engine-log rows and a trial's result only under "If ok=0" (OcuRush.Product.Gateway.SecretIn answered 0) and sets a trial's log to "withheld" otherwise.
# Dynamic: with another IRIS container running (an image that is the Dockerfile's FROM image, or a build of it, or, when the host does not hold that image, an image with
# InterSystems' product label) the script refuses with one plain line and exit 1 before it pulls or starts anything; OCR_HOST_ALLOW_OTHER_IRIS=1 is the only way past that
# check, prints a host: line that says so and skips nothing else (the stack cap still refuses, and any other value of the variable still refuses); with two ocr-* projects
# the script refuses naming them and removes nothing; a TERM while the stack is being started ends the script with exit 143,
# calls ci/stack.sh down for ocr-host-timings once, leaves no child running and puts the report file back; a second TERM while that removal runs is ignored (the removal finishes, the
# report file is put back, the scratch folder is gone, exit 143); the output scan refuses a printed line that holds a dummy secret, and its refusal does not repeat the line.
# Behavior (the script sourced, on canned inputs): verdicts, the summary, a gate run (nothing of its report printed unless the instance found no password in it, a run that
# exited non-zero not counted as passed, the last lines of a run without a report printed only after the same check), the live trials, the output scan, and the removal of the
# stub when its start fails.
# Needs: bash, jq, pgrep.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO" || exit 1

SCRIPT=ci/host-timings.sh
for tool in jq pgrep; do
  command -v "$tool" >/dev/null || {
    echo "host-timings.test: $tool is required" >&2
    exit 1
  }
done
WORK=$(mktemp -d) || exit 1
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT

# code <file>: the file's lines that are not comments.
code() { grep -v -E '^[[:space:]]*#' "$1"; }
# q <grep arguments>: grep that reads all its input and prints nothing (grep -q ends early, which makes the pipeline's writer fail under pipefail).
q() { grep "$@" >/dev/null; }

# --- Static checks, each against its broken copy ---------------------------------------------------------------------------------------------------------------------

# Every ocr-* name in the code is the project or its stub, and every call of ci/stack.sh is up host timings, down "$STACK" or names.
projects_ok() {
  local names calls
  names=$(code "$1" | grep -o -E 'ocr-[a-z0-9][a-z0-9-]*' | sort -u | tr '\n' ' ')
  [ "$names" = "ocr-host-timings ocr-host-timings-stub " ] || { echo "names: $names"; return 1; }
  calls=$(code "$1" | grep -o -E 'bash "\$REPO/ci/stack\.sh" [a-z]+( host timings| "\$STACK")?' | sort -u | tr '\n' '|')
  [ "$calls" = 'bash "$REPO/ci/stack.sh" down "$STACK"|bash "$REPO/ci/stack.sh" names|bash "$REPO/ci/stack.sh" up host timings|' ] || { echo "calls: $calls"; return 1; }
  [ "$(code "$1" | grep -c -E '^STACK=ocr-host-timings$')" -eq 1 ] || { echo "STACK is not set once to ocr-host-timings"; return 1; }
}
check "every compose project the script names is ocr-host-timings, started and removed only through ci/stack.sh" projects_ok "$SCRIPT"
broken_other_project() { { cat "$SCRIPT"; echo 'bash "$REPO/ci/stack.sh" down ocr-8-2b-u1'; } >"$WORK/b1.sh"; ! projects_ok "$WORK/b1.sh" >/dev/null 2>&1; }
check "  the check rejects a copy that removes another project" broken_other_project
broken_other_stack() { { cat "$SCRIPT"; echo 'bash "$REPO/ci/stack.sh" up 8-2b other'; } >"$WORK/b2.sh"; ! projects_ok "$WORK/b2.sh" >/dev/null 2>&1; }
check "  the check rejects a copy that starts another stack" broken_other_stack
broken_direct_compose_project() { { cat "$SCRIPT"; echo 'docker compose -p ocr-host-other up -d'; } >"$WORK/b3.sh"; ! projects_ok "$WORK/b3.sh" >/dev/null 2>&1; }
check "  the check rejects a copy that names another compose project" broken_direct_compose_project

# The stub is one docker run, with no published port, in the iris container's network namespace.
stub_ok() {
  local runs
  runs=$(code "$1" | grep -E 'docker run' | wc -l | tr -d ' ')
  [ "$runs" -eq 1 ] || { echo "docker run lines: $runs"; return 1; }
  if code "$1" | grep -E 'docker run' | q -E -- '(^|[[:space:]])(-p|-P|--publish|--publish-all)([[:space:]=]|$)'; then
    echo "the stub publishes a port"
    return 1
  fi
  code "$1" | grep -E 'docker run' | q -F -- '--network "container:$CID"' || { echo "the stub is not in the iris container's network namespace"; return 1; }
  code "$1" | grep -E 'docker run' | q -F -- '--name "$STUB"' || { echo "the stub is not named by STUB"; return 1; }
}
check "the stub is a docker run with no -p, --publish or -P, in the iris container's network namespace" stub_ok "$SCRIPT"
broken_publish() { sed 's|docker run -d --name|docker run -d -p 0.0.0.0:18080:18080 --name|' "$SCRIPT" >"$WORK/b4.sh"; ! stub_ok "$WORK/b4.sh" >/dev/null 2>&1; }
check "  the check rejects a stub with -p 0.0.0.0:...:..." broken_publish
broken_publish_long() { sed 's|docker run -d --name|docker run -d --publish 18080:18080 --name|' "$SCRIPT" >"$WORK/b5.sh"; ! stub_ok "$WORK/b5.sh" >/dev/null 2>&1; }
check "  the check rejects a stub with --publish" broken_publish_long
broken_network() { sed 's|--network "container:$CID"|--network host|' "$SCRIPT" >"$WORK/b6.sh"; ! stub_ok "$WORK/b6.sh" >/dev/null 2>&1; }
check "  the check rejects a stub that is not in the iris container's network namespace" broken_network

# The traps: EXIT, INT and TERM; the exit trap runs cleanup, which removes the stub and calls ci/stack.sh down.
cleanup_body() { awk '/^cleanup\(\) \{/ { f = 1 } f { print } f && /^}/ { exit }' "$1"; }
traps_ok() {
  code "$1" | q -x -F '  trap cleanup EXIT' || { echo "no EXIT trap on cleanup"; return 1; }
  code "$1" | q -x -F "  trap 'exit 130' INT" || { echo "no INT trap"; return 1; }
  code "$1" | q -x -F "  trap 'exit 143' TERM" || { echo "no TERM trap"; return 1; }
  cleanup_body "$1" | q -F 'bash "$REPO/ci/stack.sh" down "$STACK"' || { echo "cleanup does not call ci/stack.sh down"; return 1; }
  cleanup_body "$1" | q -F 'docker rm -f "$STUB"' || { echo "cleanup does not remove the stub"; return 1; }
  cleanup_body "$1" | q -F 'restore_report' || { echo "cleanup does not put the report back"; return 1; }
}
check "a trap on EXIT, INT and TERM runs cleanup, which removes the stub, calls ci/stack.sh down and puts the report back" traps_ok "$SCRIPT"
broken_no_down() { grep -v -F 'bash "$REPO/ci/stack.sh" down "$STACK" >&2 || rc=1' "$SCRIPT" >"$WORK/b7.sh"; ! traps_ok "$WORK/b7.sh" >/dev/null 2>&1; }
check "  the check rejects a cleanup without ci/stack.sh down" broken_no_down
broken_no_term() { grep -v -x -F "  trap 'exit 143' TERM" "$SCRIPT" >"$WORK/b8.sh"; ! traps_ok "$WORK/b8.sh" >/dev/null 2>&1; }
check "  the check rejects a copy with no TERM trap" broken_no_term
broken_no_int() { grep -v -x -F "  trap 'exit 130' INT" "$SCRIPT" >"$WORK/b9.sh"; ! traps_ok "$WORK/b9.sh" >/dev/null 2>&1; }
check "  the check rejects a copy with no INT trap" broken_no_int
broken_no_exit_trap() { grep -v -x -F '  trap cleanup EXIT' "$SCRIPT" >"$WORK/b10.sh"; ! traps_ok "$WORK/b10.sh" >/dev/null 2>&1; }
check "  the check rejects a copy with no EXIT trap" broken_no_exit_trap

# No read of a credential or a password.
no_secret_read() {
  if code "$1" | grep -n -E 'Credentials|Security\.Users|StoredPassword|Password'; then
    return 1
  fi
  return 0
}
check "no line of code reads Credentials, Security.Users, StoredPassword or a Password property" no_secret_read "$SCRIPT"
broken_reads_password() { { cat "$SCRIPT"; echo 'Write ##class(OcuRush.Product.ServiceUser).StoredPassword()'; } >"$WORK/b11.sh"; ! no_secret_read "$WORK/b11.sh" >/dev/null 2>&1; }
check "  the check rejects a copy that reads StoredPassword" broken_reads_password
broken_reads_credentials() { { cat "$SCRIPT"; echo 'Set c=##class(Ens.Config.Credentials).%OpenId("x")'; } >"$WORK/b12.sh"; ! no_secret_read "$WORK/b12.sh" >/dev/null 2>&1; }
check "  the check rejects a copy that reads Credentials" broken_reads_credentials

# The instance session writes a text t only under "If ok=0", ok being what OcuRush.Product.Gateway.SecretIn answered for t, and a trial's log becomes "withheld" when the
# search does not answer 0 for it (the engine-log rows of an over-limit advance and a trial's result are never written unchecked).
# The script's text of the trial's withholding: "If <log is an array>,SecretIn(<log>)'=0 Set r.log="withheld"", as the shell quotes it.
IFS= read -r WITHHOLD_LOG <<'EOF'
SecretIn(r.log.%ToJSON())'"'"'=0 Set r.log="withheld"'
EOF
guards_ok() {
  local writes
  writes=$(code "$1" | grep -c -F "Write t'")
  [ "$writes" -eq 2 ] || { echo "session lines that write t: $writes"; return 1; }
  [ "$(code "$1" | grep -c -F "'If ok=0 Write t'")" -eq 2 ] || { echo "a session line writes t without If ok=0"; return 1; }
  [ "$(code "$1" | grep -c -F "'Set ok=##class(OcuRush.Product.Gateway).SecretIn(t)'")" -eq 2 ] || { echo "ok is not SecretIn(t) in both sessions"; return 1; }
  code "$1" | q -F -- "$WITHHOLD_LOG" || { echo "a trial's log is not withheld"; return 1; }
}
check "the instance session writes engine-log rows and a trial's result only when SecretIn answered 0, and withholds a trial's log otherwise" guards_ok "$SCRIPT"
broken_unguarded_write() { awk '!d && sub(/If ok=0 Write t/, "Write t") { d = 1 } { print }' "$SCRIPT" >"$WORK/b18.sh"; ! guards_ok "$WORK/b18.sh" >/dev/null 2>&1; }
check "  the check rejects a copy whose session writes the rows unguarded" broken_unguarded_write
broken_log_not_withheld() { grep -v -F 'Set r.log="withheld"' "$SCRIPT" >"$WORK/b19.sh"; ! guards_ok "$WORK/b19.sh" >/dev/null 2>&1; }
check "  the check rejects a copy that does not withhold a trial's log" broken_log_not_withheld

# The gate's report file is saved before the gates and put back.
report_ok() {
  code "$1" | q -F 'cp "$REPORT_FILE" "$TMP/report.saved"' || { echo "the report is not saved"; return 1; }
  code "$1" | q -F 'cp "$TMP/report.saved" "$REPORT_FILE"' || { echo "the report is not put back"; return 1; }
  code "$1" | q -x -F '  save_report' || { echo "save_report is not called"; return 1; }
  [ "$(code "$1" | grep -c -x -F '  restore_report')" -ge 2 ] || { echo "restore_report is not called after a gate run and by cleanup"; return 1; }
}
check "the gate's report file is saved before the gate runs and put back after each run and on exit" report_ok "$SCRIPT"
broken_report_not_restored() { grep -v -x -F '  restore_report' "$SCRIPT" >"$WORK/b13.sh"; ! report_ok "$WORK/b13.sh" >/dev/null 2>&1; }
check "  the check rejects a copy that never puts the report back" broken_report_not_restored
broken_report_not_saved() { grep -v -x -F '  save_report' "$SCRIPT" >"$WORK/b14.sh"; ! report_ok "$WORK/b14.sh" >/dev/null 2>&1; }
check "  the check rejects a copy that never saves the report" broken_report_not_saved

# The nginx image is the digest pin of ci/demo-test.sh.
nginx_ok() {
  local mine theirs
  mine=$(code "$1" | sed -n 's/^NGINX=//p')
  theirs=$(sed -n 's/^NGINX=//p' ci/demo-test.sh)
  [ -n "$mine" ] && [ "$mine" = "$theirs" ] && [[ $mine =~ ^nginx:[0-9.]+-alpine@sha256:[0-9a-f]{64}$ ]]
}
check "the nginx image is the digest pin ci/demo-test.sh uses" nginx_ok "$SCRIPT"
broken_nginx() { sed 's|^NGINX=nginx:1.28.0-alpine@sha256:[0-9a-f]*|NGINX=nginx:latest|' "$SCRIPT" >"$WORK/b15.sh"; ! nginx_ok "$WORK/b15.sh" >/dev/null 2>&1; }
check "  the check rejects a copy with an image that is not the pin" broken_nginx

# AD-17's numbers.
numbers_ok() {
  code "$1" | q -x -F 'ADVANCE_TARGET=2' && code "$1" | q -x -F 'ADVANCE_LIMIT=4' && code "$1" | q -x -F 'CLICK_TARGET=0.5' \
    && code "$1" | q -x -F 'CLICK_LIMIT=1' && code "$1" | q -x -F 'RESET_TARGET=1' && code "$1" | q -x -F 'RESET_LIMIT=2' && code "$1" | q -x -F 'INSTALL_LIMIT=180'
}
check "the script holds AD-17's targets and limits: advance 2 and 4, click 0.5 and 1, reset 1 and 2, install 180" numbers_ok "$SCRIPT"
broken_numbers() { sed 's/^ADVANCE_LIMIT=4$/ADVANCE_LIMIT=5/' "$SCRIPT" >"$WORK/b16.sh"; ! numbers_ok "$WORK/b16.sh" >/dev/null 2>&1; }
check "  the check rejects a copy with a raised limit" broken_numbers

# The other-IRIS refusal has one override, and only that override is in the code.
override_ok() {
  [ "$(code "$1" | grep -c 'OCR_HOST_ALLOW_OTHER_IRIS')" -eq 1 ] && code "$1" | q -F '[ "${OCR_HOST_ALLOW_OTHER_IRIS:-}" = 1 ] && { say "host: other_iris_check=skipped'
}
check "OCR_HOST_ALLOW_OTHER_IRIS is read in one place, where the other-IRIS check starts" override_ok "$SCRIPT"
broken_override() { { cat "$SCRIPT"; echo '[ -n "${OCR_HOST_SKIP_PREFLIGHT:-}" ] && exit 0; : "${OCR_HOST_ALLOW_OTHER_IRIS:-}"'; } >"$WORK/b17.sh"; ! override_ok "$WORK/b17.sh" >/dev/null 2>&1; }
check "  the check rejects a copy with a second place that reads the override" broken_override
header_documents_override() { sed -n '1,45p' "$SCRIPT" | grep -q -F 'never for the demo host'; }
check "the header says that the override is never for the demo host" header_documents_override

# --- Dynamic checks in a scratch tree --------------------------------------------------------------------------------------------------------------------------------

TREE="$WORK/tree"
mkdir -p "$TREE/ci" "$TREE/content/rush-week" "$TREE/bin" || exit 1
cp "$SCRIPT" ci/bounded.sh "$TREE/ci/"
printf 'FROM example.invalid/base/iris:1 AS source\nRUN true\nFROM example.invalid/base/iris:1\n' >"$TREE/Dockerfile"
: >"$TREE/docker-compose.yml"
printf '{"id":"rush-week"}\n' >"$TREE/content/rush-week/season.json"
printf '{"saved":"original"}\n' >"$TREE/content/rush-week/playthrough.json"
: >"$TREE/ci/content-gate.sh"
# The stand-in for ci/stack.sh: names prints $SHIM_PROJECTS; up logs, then hangs when SHIM_UP_HANG is set; down logs the project.
cat >"$TREE/ci/stack.sh" <<'STACKEOF'
#!/usr/bin/env bash
echo "stack $*" >>"$SHIM_LOG"
case "${1:-}" in
  names) [ -z "${SHIM_PROJECTS:-}" ] || printf '%s\n' $SHIM_PROJECTS ;;
  up)
    [ -n "${SHIM_UP_HANG:-}" ] && sleep 41
    exit 1
    ;;
  down)
    [ -z "${SHIM_DOWN_SLOW:-}" ] || sleep 2
    echo "stack down finished $2" >>"$SHIM_LOG"
    exit 0
    ;;
esac
STACKEOF
SHIM="$WORK/shim"
mkdir -p "$SHIM"
# The docker shim: the calls the script makes before it starts anything. A running container comes from SHIM_RUNNING (id|name|image lines).
cat >"$SHIM/docker" <<'SHIMEOF'
#!/usr/bin/env bash
echo "docker $*" >>"$SHIM_LOG"
case "$*" in
  "compose version") echo "Docker Compose version v2" ;;
  "info") ;;
  "info --format"*) echo 4 ;;
  "ps -a -q"*) [ -z "${SHIM_EXISTS:-}" ] || echo cid ;;
  "network ls -q"* | "volume ls -q"*) ;;
  "ps --format"*) [ -z "${SHIM_RUNNING:-}" ] || printf '%s\n' "$SHIM_RUNNING" ;;
  "image inspect example.invalid/base/iris:1"*) [ -z "${SHIM_NO_BASE:-}" ] || exit 1; echo '["l1","l2"]' ;;
  "inspect --format {{.Image}} abc123") echo "sha256:other" ;;
  "inspect --format {{.Image}} def456") echo "sha256:nginx" ;;
  "image inspect sha256:other --format {{index .Config.Labels"*) echo "IRIS for Supply Chain" ;;
  "image inspect sha256:nginx --format {{index .Config.Labels"*) echo "<no value>" ;;
  "image inspect sha256:other"*) echo '["l1","l2","l3"]' ;;
  "image inspect sha256:nginx"*) echo '["n1"]' ;;
  "image inspect ocr-host-timings-iris"*) echo 0 ;;
  "pull"*) exit 0 ;;
  *) ;;
esac
exit 0
SHIMEOF
chmod +x "$SHIM/docker" "$TREE/ci/stack.sh"
export SHIM_LOG="$WORK/shim.log"

# ht <env assignments...>: runs the scratch copy with the shim first on PATH; OUT and RC.
ht() {
  : >"$SHIM_LOG"
  OUT=$(cd "$TREE" && env "$@" PATH="$SHIM:$PATH" bash "$TREE/ci/host-timings.sh" 2>&1)
  RC=$?
}
no_start_calls() { ! grep -q -E '^docker (pull|run|rm|compose -f)|^stack up|^stack down' "$SHIM_LOG"; }

refuses_another_iris() {
  ht SHIM_RUNNING='abc123|live-demo-iris-1|example.invalid/base/iris:1'
  [ "$RC" -eq 1 ] && out_has '^host-timings: refusing to run: another IRIS container is running \(live-demo-iris-1' && no_start_calls && [ "$(printf '%s\n' "$OUT" | grep -c .)" -eq 1 ]
}
check "a running container of the Dockerfile's image makes the script refuse with one line and exit 1, before it pulls or starts anything" refuses_another_iris

refuses_a_build_of_the_image() {
  ht SHIM_RUNNING='abc123|demo-iris-1|demo-iris'
  [ "$RC" -eq 1 ] && out_has 'another IRIS container is running \(demo-iris-1' && no_start_calls
}
check "a running container whose image is a build of the Dockerfile's image (it starts with the image's layers) makes the script refuse" refuses_a_build_of_the_image

ignores_other_containers() {
  ht SHIM_RUNNING='def456|proxy-1|nginx:1.28.0-alpine'
  ! out_has 'another IRIS container' && grep -q -E '^docker pull' "$SHIM_LOG"
}
check "a running container of another image does not make it refuse: the script goes on to the pull" ignores_other_containers

override_skips_only_that_check() {
  ht OCR_HOST_ALLOW_OTHER_IRIS=1 SHIM_RUNNING='abc123|live-demo-iris-1|example.invalid/base/iris:1'
  ! out_has 'another IRIS container' && grep -q -E '^docker pull' "$SHIM_LOG" && out_has '^host: architecture=' && out_has '^host: other_iris_check=skipped .*never for the demo host\)$'
}
check "OCR_HOST_ALLOW_OTHER_IRIS=1 skips the other-IRIS refusal, says so on a host: line, and the script goes on to the host lines and the pull" override_skips_only_that_check

refuses_a_build_when_the_base_image_is_not_here() {
  ht SHIM_NO_BASE=1 SHIM_RUNNING='abc123|demo-iris-1|demo-iris'
  [ "$RC" -eq 1 ] && out_has 'another IRIS container is running \(demo-iris-1' && no_start_calls
}
check "when the host does not hold the Dockerfile's image, a running container whose image carries InterSystems' product label makes the script refuse" refuses_a_build_when_the_base_image_is_not_here
ignores_other_containers_without_the_base_image() {
  ht SHIM_NO_BASE=1 SHIM_RUNNING='def456|proxy-1|nginx:1.28.0-alpine'
  ! out_has 'another IRIS container' && grep -q -E '^docker pull' "$SHIM_LOG"
}
check "  and a running container of an image without that label still does not make it refuse" ignores_other_containers_without_the_base_image

any_other_value_still_refuses() {
  ht OCR_HOST_ALLOW_OTHER_IRIS=yes SHIM_RUNNING='abc123|live-demo-iris-1|example.invalid/base/iris:1'
  [ "$RC" -eq 1 ] && out_has 'another IRIS container is running' && no_start_calls
}
check "any other value of the override still refuses" any_other_value_still_refuses

override_keeps_the_stack_cap() {
  ht OCR_HOST_ALLOW_OTHER_IRIS=1 SHIM_PROJECTS='ocr-1-a-b ocr-2-c-d'
  [ "$RC" -eq 1 ] && out_has '^host-timings: refusing to run: 2 ocr-\* projects already exist \(ocr-1-a-b ocr-2-c-d\)' && no_start_calls && [ "$(grep -c '^stack down' "$SHIM_LOG")" -eq 0 ]
}
check "two ocr-* projects make the script refuse naming them and removing nothing, also with the override" override_keeps_the_stack_cap

keeps_an_existing_project() {
  ht OCR_HOST_ALLOW_OTHER_IRIS=1 SHIM_EXISTS=1
  [ "$RC" -eq 1 ] && out_has 'refusing to run: ocr-host-timings already exists; it is left untouched' && [ "$(grep -c '^stack down' "$SHIM_LOG")" -eq 0 ]
}
check "an existing ocr-host-timings project makes the script refuse and removes nothing" keeps_an_existing_project

needs_no_git() { [ ! -e "$TREE/.git" ] && ! grep -q -E '(^|[^a-z-])git ' <(code "$SCRIPT"); }
check "the script needs no git and no .git folder (the scratch tree has none, and the code never calls git)" needs_no_git

# A TERM while the stack is being started: exit 143, one removal of the project, no child left, the report file as found.
term_during_the_install() {
  local pid rc tries=0 started=$SECONDS
  : >"$SHIM_LOG"
  printf '{"saved":"original"}\n' >"$TREE/content/rush-week/playthrough.json"
  (cd "$TREE" && SHIM_UP_HANG=1 OCR_HOST_ALLOW_OTHER_IRIS=1 PATH="$SHIM:$PATH" exec bash "$TREE/ci/host-timings.sh" >"$WORK/term.out" 2>&1) &
  pid=$!
  while ! grep -q '^stack up host timings' "$SHIM_LOG" && [ "$tries" -lt 100 ]; do
    sleep 0.1
    tries=$((tries + 1))
  done
  grep -q '^stack up host timings' "$SHIM_LOG" || { kill -KILL "$pid" 2>/dev/null; echo "the install step never started"; return 1; }
  printf '{"changed":"by a gate run"}\n' >"$TREE/content/rush-week/playthrough.json"
  kill -TERM "$pid"
  wait "$pid"
  rc=$?
  [ "$rc" -eq 143 ] && [ "$(grep -c '^stack down ocr-host-timings$' "$SHIM_LOG")" -eq 1 ] && ! pgrep -f 'sleep 41' >/dev/null \
    && [ "$(jq -r .saved "$TREE/content/rush-week/playthrough.json")" = original ] && [ $((SECONDS - started)) -lt 30 ] \
    || { echo "rc=$rc"; cat "$SHIM_LOG"; return 1; }
}
check "a TERM while the stack starts ends the script with exit 143, one ci/stack.sh down of ocr-host-timings, no child left running and the report file put back" term_during_the_install

# A second TERM while the first one's cleanup runs (the stack's removal takes 2 s in the shim) is ignored: the removal finishes, the report file is put back, the scratch folder is
# gone and the exit status is still 143. <script> is the file of the scratch tree's ci folder to run.
second_term_during_cleanup() {
  local script=$1 pid rc tries=0 started=$SECONDS
  : >"$SHIM_LOG"
  rm -rf "$WORK/tmp2" && mkdir -p "$WORK/tmp2" || return 1
  printf '{"saved":"original"}\n' >"$TREE/content/rush-week/playthrough.json"
  (cd "$TREE" && TMPDIR="$WORK/tmp2" SHIM_UP_HANG=1 SHIM_DOWN_SLOW=1 OCR_HOST_ALLOW_OTHER_IRIS=1 PATH="$SHIM:$PATH" exec bash "$TREE/ci/$script" >"$WORK/term2.out" 2>&1) &
  pid=$!
  while ! grep -q '^stack up host timings' "$SHIM_LOG" && [ "$tries" -lt 100 ]; do
    sleep 0.1
    tries=$((tries + 1))
  done
  grep -q '^stack up host timings' "$SHIM_LOG" || { kill -KILL "$pid" 2>/dev/null; echo "the install step never started"; return 1; }
  printf '{"changed":"by a gate run"}\n' >"$TREE/content/rush-week/playthrough.json"
  kill -TERM "$pid"
  tries=0
  while ! grep -q '^stack down ocr-host-timings$' "$SHIM_LOG" && [ "$tries" -lt 100 ]; do
    sleep 0.1
    tries=$((tries + 1))
  done
  grep -q '^stack down ocr-host-timings$' "$SHIM_LOG" || { kill -KILL "$pid" 2>/dev/null; echo "the removal never started"; return 1; }
  kill -TERM "$pid"
  wait "$pid"
  rc=$?
  [ "$rc" -eq 143 ] && [ "$(grep -c '^stack down finished ocr-host-timings$' "$SHIM_LOG")" -eq 1 ] && [ "$(jq -r .saved "$TREE/content/rush-week/playthrough.json")" = original ] \
    && [ -z "$(ls -A "$WORK/tmp2")" ] && [ $((SECONDS - started)) -lt 30 ] \
    || { echo "rc=$rc"; cat "$SHIM_LOG"; ls -A "$WORK/tmp2"; return 1; }
}
check "a second TERM while the cleanup removes the stack is ignored: the removal finishes, the report file is put back, the scratch folder is removed and the exit is 143" second_term_during_cleanup host-timings.sh
second_term_check_rejects_a_script_that_does_not_ignore_it() {
  grep -v -F -x "  trap '' INT TERM" "$SCRIPT" >"$TREE/ci/host-timings-broken.sh" || return 1
  [ "$(grep -c -F -x "  trap '' INT TERM" "$SCRIPT")" -eq 1 ] || return 1
  ! second_term_during_cleanup host-timings-broken.sh >/dev/null 2>&1
}
check "  the check rejects a copy whose cleanup does not ignore a second INT or TERM" second_term_check_rejects_a_script_that_does_not_ignore_it

bad_run_count() {
  ht OCR_HOST_ALLOW_OTHER_IRIS=1 OCR_HOST_RUNS=0
  [ "$RC" -eq 1 ] && out_has 'OCR_HOST_RUNS must be a positive whole number' && no_start_calls
}
check "OCR_HOST_RUNS that is not a positive whole number makes the script refuse before it starts anything" bad_run_count
bad_trial_count() {
  ht OCR_HOST_ALLOW_OTHER_IRIS=1 OCR_HOST_LIVE=two
  [ "$RC" -eq 1 ] && out_has 'OCR_HOST_LIVE must be a positive whole number' && no_start_calls
}
check "OCR_HOST_LIVE that is not a positive whole number makes the script refuse before it starts anything" bad_trial_count

# --- The measuring functions, sourced into a subshell (the script only defines them when it is sourced) ----------------------------------------------------------------------

# lib <commands>: runs the commands in a subshell that has the script's functions, a scratch folder and an empty printed-lines file; LIBOUT and LIBRC.
lib() {
  LIBOUT=$(
    exec 2>&1
    set +e
    . "$TREE/ci/host-timings.sh"
    TMP="$WORK/lib"
    mkdir -p "$TMP"
    LOG="$TMP/printed.log"
    : >"$LOG"
    eval "$1"
  )
  LIBRC=$?
}
lib_has() { printf '%s\n' "$LIBOUT" | grep -q -E -- "$1"; }

report_json() {
  jq -n -c --argjson adv "$1" --arg result "$2" '{result: $result, games: 5, faults: [], timings: {advanceToReady: {max: $adv, slowest: [{seconds: $adv, game: 2, day: 3, probe: {call: 1.1, queue: 3.1, scenes: 3, reraised: 0}}]},
    clickToApplied: {max: 0.31, slowest: [{seconds: 0.31, game: 1, day: 1, scene: "s-1", option: "o-a", probe: {sent: 0.04, facts: 0.1, read: 0.14, settle: 0.01, close: 0.1, state: 0.03, synchAttempts: 1, buildAttempts: 2, lockRows: 1}}]},
    reset: {max: 0.4, slowest: [{seconds: 0.4, game: 1, settle: 0}]}}}'
}

verdicts_ok() {
  lib 'echo "$(verdict 4 4)|$(verdict 4.01 4)|$(verdict "" 4)|$(verdict 0.5 1)"'
  [ "$LIBOUT" = "ok|over-limit|no-sample|ok" ]
}
check "a number at its limit is ok, past it over-limit, and none at all no-sample" verdicts_ok

SUMMARY_OK='PULL_SECONDS=1 INSTALL_SECONDS=100 ADVANCE_MAX=2.5 CLICK_MAX=0.4 RESET_MAX=0.5 LIVE_MAX=3.4 GATE_PASSED=3 GATE_RUNS_DONE=3 THREE=5 LIVE_READ=5 TRIALS_DONE=5'
summary_says_ok() {
  lib "$SUMMARY_OK; summary"
  lib_has '^summary: result=ok$' && lib_has '^three_kind_trials=5 of 5$' && lib_has '^summary: install_seconds=100 limit=180 ok$' && lib_has '^summary: gate_advance_max=2.5 target=2 limit=4 ok$'
}
check "the summary says ok, with each number against its target and limit, when every number is within its limit" summary_says_ok
summary_says_over_limit() {
  lib "$SUMMARY_OK; ADVANCE_MAX=4.2; summary"
  lib_has '^summary: gate_advance_max=4.2 target=2 limit=4 over-limit$' && lib_has '^summary: result=over-limit \(gate advance 4.2s\)$'
  lib "$SUMMARY_OK; INSTALL_SECONDS=181 CLICK_MAX=1.01 RESET_MAX=2.01 LIVE_MAX=4.01; summary"
  lib_has '^summary: result=over-limit \(install 181s, click 1.01s, reset 2.01s, live advance 4.01s\)$'
}
check "the summary says over-limit and names each number past its limit (install 180, click 1, reset 2, advance 4)" summary_says_over_limit
summary_says_not_ok() {
  lib "$SUMMARY_OK; GATE_PASSED=2; summary"
  lib_has '^summary: result=not-ok \(gate runs not passed 2 of 3\)$' || return 1
  lib "$SUMMARY_OK; LIVE_READ=4; summary"
  lib_has '^summary: result=not-ok \(live readings 4 of 5\)$' || return 1
  lib "$SUMMARY_OK; CLICK_MAX=; summary"
  lib_has '^summary: gate_click_max=none target=0.5 limit=1 no-sample$' && lib_has '^summary: result=not-ok \(click not measured\)$'
}
check "the summary does not say ok for a gate run that did not pass, a trial whose reading was not live, or a number nothing measured" summary_says_not_ok

gate_run_reads_the_report() {
  local fixture="$WORK/gate-out.txt"
  { echo 'content-gate: 2. reloading'; echo 'content-gate: 3. playing'; printf '  | %s\n' "$(report_json 4.5 pass)"; echo 'content-gate: 4. done'; } >"$fixture"
  lib 'secret_in() { echo 0; }; engine_mark() { echo 7; }; engine_rows() { echo "    | 8 warn code src run 1 day 3 subject text"; }; run_child() { local o=$1; shift; cp "'"$fixture"'" "$o"; return 0; }; gate_run 1; echo "MAX=$ADVANCE_MAX CLICK=$CLICK_MAX RESET=$RESET_MAX PASSED=$GATE_PASSED DONE=$GATE_RUNS_DONE"'
  lib_has '^gate run 1: result=pass exit=0 ' && lib_has '^gate run 1: advance max=4.5 s \(target 2, limit 4\), click max=0.31 s \(target 0.5, limit 1\), reset max=0.4 s \(target 1, limit 2\)$' \
    && lib_has '^gate run 1: advance slowest 4.5 s: game 2, day 3, call 1.1 s, queue 3.1 s, scenes 3, reraised 0$' \
    && lib_has '^gate run 1: click slowest 0.31 s: game 1, day 1, scene s-1, option o-a, sent 0.04, facts 0.1, read 0.14 \(settle 0.01, close 0.1, state 0.03\), sync attempts 1/2, lock rows 1$' \
    && lib_has '^gate run 1: over-limit: an advance took 4.5 s on day 3; the engine-log rows since the run.s mark \(id 7\)' && lib_has '^    \| 8 warn code src run 1 day 3 subject text$' \
    && lib_has '^MAX=4.5 CLICK=0.31 RESET=0.4 PASSED=1 DONE=1$'
}
check "a gate run's report gives the advance, click and reset maxima with their slowest probes, and an advance over 4 s prints its engine-log rows" gate_run_reads_the_report
gate_run_in_limits_prints_no_rows() {
  local fixture="$WORK/gate-out2.txt"
  { echo 'content-gate: 3. playing'; printf '  | %s\n' "$(report_json 2.2 pass)"; } >"$fixture"
  lib 'secret_in() { echo 0; }; engine_mark() { echo 7; }; engine_rows() { echo "    | rows"; }; run_child() { local o=$1; shift; cp "'"$fixture"'" "$o"; return 0; }; gate_run 2'
  lib_has '^gate run 2: advance max=2.2 s' && ! lib_has 'over-limit' && ! lib_has '^    \| rows$'
}
check "a gate run within its limits prints no engine-log rows" gate_run_in_limits_prints_no_rows
gate_run_prints_n_a_for_a_read_with_no_board() {
  local fixture="$WORK/gate-out4.txt"
  { echo 'content-gate: 3. playing'; printf '  | %s\n' "$(report_json 2.2 pass | jq -c '.timings.clickToApplied.slowest[0].probe |= (.synchAttempts = "" | .buildAttempts = null | .lockRows = 0)')"; } >"$fixture"
  lib 'secret_in() { echo 0; }; engine_mark() { echo 7; }; engine_rows() { echo "    | rows"; }; run_child() { local o=$1; shift; cp "'"$fixture"'" "$o"; return 0; }; gate_run 2'
  lib_has '^gate run 2: click slowest 0.31 s: .*, sync attempts n/a/n/a, lock rows 0$'
}
check "a click's probe prints n/a for sync attempts that are empty or null and keeps a lock row count of 0" gate_run_prints_n_a_for_a_read_with_no_board
gate_run_without_a_report_stops() {
  local fixture="$WORK/gate-out3.txt"
  echo 'content-gate: 1. nothing played' >"$fixture"
  lib 'engine_mark() { echo 7; }; run_child() { local o=$1; shift; cp "'"$fixture"'" "$o"; return 1; }; gate_run 1'
  [ "$LIBRC" -eq 1 ] && lib_has '^host-timings: gate run 1 could not be measured: the gate gave no report \(exit 1\)'
}
check "a gate run that gave no report ends the script with 'could not be measured' and exit 1" gate_run_without_a_report_stops
gate_run_tail_only_after_the_check() {
  local fixture="$WORK/gate-out4.txt"
  printf 'content-gate: 1. nothing played\ncontent-gate: the last line\n' >"$fixture"
  lib 'secret_in() { echo 0; }; engine_mark() { echo 7; }; run_child() { local o=$1; shift; cp "'"$fixture"'" "$o"; return 1; }; gate_run 1'
  [ "$LIBRC" -eq 1 ] && lib_has "^host-timings: the gate's last lines:$" && lib_has '^content-gate: the last line$' || return 1
  lib 'secret_in() { echo 1; }; engine_mark() { echo 7; }; run_child() { local o=$1; shift; cp "'"$fixture"'" "$o"; return 1; }; gate_run 1'
  [ "$LIBRC" -eq 1 ] && lib_has "^host-timings: the gate's last lines were withheld" && ! lib_has 'the last line$'
}
check "the last lines of a gate run without a report are printed only when the instance found no password in them" gate_run_tail_only_after_the_check
gate_run_report_withheld() {
  local fixture="$WORK/gate-out5.txt"
  { echo 'content-gate: 3. playing'; printf '  | %s\n' "$(report_json 4.5 pass | jq -c '.faults = ["a fault text"]')"; } >"$fixture"
  lib 'secret_in() { echo 1; }; engine_mark() { echo 7; }; engine_rows() { echo "    | rows"; }; run_child() { local o=$1; shift; cp "'"$fixture"'" "$o"; return 0; }; gate_run 1'
  [ "$LIBRC" -eq 1 ] && lib_has '^host-timings: gate run 1 could not be measured: its report held the service password or could not be checked, so nothing of it was printed$' \
    && ! lib_has 'a fault text' && ! lib_has 'advance max' && ! lib_has 'result=pass' && ! lib_has 'rows'
}
check "a gate run whose report the instance did not find clean prints nothing of the report (result, faults, maxima or rows) and ends the script with exit 1" gate_run_report_withheld
gate_run_that_exited_non_zero_is_not_passed() {
  local fixture="$WORK/gate-out6.txt"
  { echo 'content-gate: 3. playing'; printf '  | %s\n' "$(report_json 2.2 pass)"; } >"$fixture"
  lib 'secret_in() { echo 0; }; engine_mark() { echo 7; }; run_child() { local o=$1; shift; cp "'"$fixture"'" "$o"; return 1; }; gate_run 1; echo "PASSED=$GATE_PASSED DONE=$GATE_RUNS_DONE"'
  lib_has '^gate run 1: result=pass exit=1 ' && lib_has '^PASSED=0 DONE=1$'
}
check "a gate run whose report passes but whose gate exited non-zero is not counted as passed" gate_run_that_exited_non_zero_is_not_passed

trial_result() { # trial_result <seconds> <kinds json> <mode> <fallback>
  printf 'RESULT={"seconds":%s,"call":1,"queue":3,"scenes":3,"kinds":%s,"reraised":0,"run":9,"day":1,"mode":"%s","fallback":"%s","log":[{"ID":5,"Kind":"warn","Code":"c","Source":"s","Run":9,"Day":1,"Subject":"x","Text":"t"}]}\nTRIALSTATUS=ok\n' "$1" "$2" "$3" "$4"
}
trial_counts_three_kinds_and_live_readings() {
  trial_result 4.3 '["supplier","expiry","humidity"]' live '' >"$WORK/trial1.txt"
  trial_result 2.1 '["supplier","expiry"]' recorded fb >"$WORK/trial2.txt"
  lib 'session() { cat "'"$WORK"'/trial1.txt"; }; trial 1; session() { cat "'"$WORK"'/trial2.txt"; }; trial 2; echo "THREE=$THREE LIVE_READ=$LIVE_READ DONE=$TRIALS_DONE MAX=$LIVE_MAX"'
  lib_has '^live trial 1: advance=4.3 s scenes=3 kinds=supplier,expiry,humidity call=1 s queue=3 s reraised=0 mode=live fallback=none log_rows=1$' \
    && lib_has '^live trial 1: over-limit: the advance took 4.3 s; the engine-log rows written during it:$' && lib_has '^    \| 5 warn c s run 9 day 1 x t$' \
    && lib_has '^live trial 2: advance=2.1 s scenes=3 kinds=supplier,expiry call=1 s queue=3 s reraised=0 mode=recorded fallback=fb' && ! lib_has '^live trial 2: over-limit' \
    && lib_has '^THREE=1 LIVE_READ=1 DONE=2 MAX=4.3$'
}
check "a live trial prints its result, counts the three-kind days and the live readings, and prints the engine-log rows of an advance over 4 s" trial_counts_three_kinds_and_live_readings
trial_withheld_stops() {
  printf 'WITHHELD\n' >"$WORK/trial3.txt"
  lib 'session() { cat "'"$WORK"'/trial3.txt"; }; trial 1'
  [ "$LIBRC" -eq 1 ] && lib_has '^host-timings: live trial 1 could not be measured: its result held the service password or could not be checked'
}
check "a live trial whose result could not be checked against the service password ends the script with exit 1 and prints no result" trial_withheld_stops
trial_unfinished_stops() {
  printf 'RESULT={"seconds":1}\nTRIALSTATUS=ERROR something failed\n' >"$WORK/trial4.txt"
  lib 'session() { cat "'"$WORK"'/trial4.txt"; }; trial 1'
  [ "$LIBRC" -eq 1 ] && lib_has 'live trial 1 could not be measured: the advance did not finish: ERROR something failed'
}
check "a live trial whose advance did not finish ends the script with exit 1" trial_unfinished_stops

output_scan_branches() {
  lib 'docker() { return 0; }; CID=cid; session() { echo "SCAN=0"; }; scan_output'
  [ "$LIBRC" -eq 0 ] && lib_has '^output_scan=clean' || return 1
  lib 'docker() { return 0; }; CID=cid; session() { echo "SCAN=1"; }; scan_output'
  [ "$LIBRC" -eq 1 ] && lib_has 'the printed lines held the service password; do not keep or send this output' || return 1
  lib 'docker() { return 0; }; CID=cid; session() { echo "SCAN=-1"; }; scan_output'
  [ "$LIBRC" -eq 1 ] && lib_has 'the output scan could not be measured: the instance could not check the printed lines'
}
check "the output scan prints clean when the password is in no printed line, and stops with exit 1 when it is, or when it cannot tell" output_scan_branches

# The scan of the printed lines. A canned line holding a dummy value (not a credential) stands for the service password: the instance's answer is stood in for by a check of the copy of
# the printed lines that reached it, and the instance's own search (OcuRush.Product.Gateway.SecretIn) is pinned in the unit tests (Test.Routes, whose control shows that it answers 1 for a text that holds the password).
SECRET_DUMMY=dummy-secret-0123456789
scan_refuses_a_secret_bearing_line() {
  local stubs='docker() { [ "$1" = cp ] && cp "$2" "$TMP/instance-copy.out"; return 0; }; CID=cid; session() { if grep -q -F -- "'"$SECRET_DUMMY"'" "$TMP/instance-copy.out" 2>/dev/null; then echo "SCAN=1"; else echo "SCAN=0"; fi; }'
  lib "$stubs"'; printf "%s\n" "a printed line" "the line that holds '"$SECRET_DUMMY"'" >>"$LOG"; scan_output'
  [ "$LIBRC" -eq 1 ] && lib_has 'the printed lines held the service password; do not keep or send this output' && ! lib_has "$SECRET_DUMMY" && ! lib_has '^output_scan=clean' || return 1
  lib "$stubs"'; printf "%s\n" "a printed line" "another printed line" >>"$LOG"; scan_output'
  [ "$LIBRC" -eq 0 ] && lib_has '^output_scan=clean' && ! lib_has "$SECRET_DUMMY"
}
check "the output scan refuses printed lines that hold the secret (a dummy value) with exit 1, its refusal does not repeat the line, and it passes the same lines without it" scan_refuses_a_secret_bearing_line

# A stub whose docker run fails is still removed by the cleanup (it counts as started before docker run).
stub_removed_when_its_start_fails() {
  : >"$WORK/stub-calls.log"
  lib 'CID=cid; docker() { echo "docker $*" >>"'"$WORK"'/stub-calls.log"; [ "$1" = run ] && return 1; return 0; }; trap cleanup EXIT; step_stub'
  [ "$LIBRC" -eq 1 ] && lib_has 'the damp forecast could not be measured: the stub server did not start' && grep -q '^docker run -d --name ocr-host-timings-stub ' "$WORK/stub-calls.log" \
    && grep -q '^docker rm -f ocr-host-timings-stub$' "$WORK/stub-calls.log"
}
check "a stub whose start fails is still removed by the cleanup" stub_removed_when_its_start_fails

finish
