#!/usr/bin/env bash
# Measures AD-17's timings on the machine it runs on, on a throwaway stack that it starts and removes (Story 8.2b, owner conditions U-154):
#
#   bash ci/host-timings.sh
#
# Run it from a clone or a `git archive` export of the release commit (it needs no git and no .git folder), in a folder other than the live demo's, at a quiet
# time. The live demo's instance must be stopped first: on a small host the live instance and this stack together do not fit, and the script refuses to start while
# another IRIS container runs (a running container whose image is the Dockerfile's FROM image or a build of it; when the host does not hold that image, so that its
# layers cannot be compared, any running container whose image carries InterSystems' product label). It never stops, starts or changes any container, project,
# network, volume, image or port that it did not start, and it never calls the demo's public address.
#
# What it starts, in order, and prints:
#   1. Preflight, before anything starts: bash, docker with the compose plugin, curl, jq and sha256sum or shasum are there; no project named ocr-host-timings
#      exists; fewer than two ocr-* projects exist (the stack cap of ci/stack.sh); no other IRIS container runs. Then the "host:" lines: architecture, CPUs,
#      CPU model, memory total and available, free disk of the current folder, the load average, and what docker sees.
#   2. "pull_seconds=": docker pull of the Dockerfile's FROM image. When the host already holds the image, the line says so: only the check of the image was timed.
#   3. "install_seconds=": ci/stack.sh up host timings with the demo profile (the project is ocr-host-timings, its web port is bound to 127.0.0.1), timed. A stamp makes the
#      install step run again, so that a layer cache of an earlier build of the same files does not make the number small.
#   4. OCR_HOST_RUNS (default 3) runs of ci/content-gate.sh ocr-host-timings rush-week, in recorded weather, each with an engine-log mark. Each run prints its advance, click
#      and reset maxima against AD-17's targets and limits and their slowest steps with their probes (a click's probe ends with the board's sync attempts, the product's
#      synchronization and the ledger build, and the lock rows the cube event log gained meanwhile: n/a when that read made no board), after OcuRush.Product.Gateway.SecretIn, inside the instance, has found
#      the service password nowhere in the run's report; otherwise the script prints nothing of the report and stops. The gate's own report file in the clone is saved
#      first and put back.
#   5. A forecast of damp air for the next week, in the shape the engine reads, served by the pinned nginx image on 127.0.0.1:18080 inside the stack's own network
#      namespace (no port is published), and the stack's weather set to live at that address.
#   6. OCR_HOST_LIVE (default 5) trials of OcuRush.Engine.PlayThrough.TimeAdvance: a new game and one timed advance of day 1 in live weather (the first trial's new game
#      fetches the stub's forecast; a later one reuses that kept forecast, as any new game does within the hour), each trial printing its advance seconds, scenes, kinds,
#      call, queue, reraised and the reading's mode and fallback code.
#   7. A scan of the result lines this script printed on its standard output (everything that "say" printed, before the summary) for the stack's service password
#      (OcuRush.Product.Gateway.SecretIn), then the "summary:" block, which holds each number against its AD-17 target and limit, says "over-limit" for any number past its
#      limit and "not-ok" for a gate run that did not pass, a number nothing measured or a trial whose reading was not live, and the line "three_kind_trials=<n> of <m>".
# An advance over its limit prints its probe and the engine-log rows written during it; the rows pass OcuRush.Product.Gateway.SecretIn first, inside the instance, and are withheld,
# with one line, when they hold the password or the check could not be made. The script reads no credential or password: only that check does.
# A step that cannot measure prints "host-timings: <step> could not be measured: <reason>", removes what the script started and exits 1. The last lines of a failed gate
# run go to the error output only after the same check; the last lines of a failed pull or install go there unchecked (docker's output of the pull and of the image
# build, written before there is an instance to ask).
# On exit, also on INT and TERM (130 and 143), the stub container and the stack ocr-host-timings (its containers, network, volumes and image) are removed and the report file
# content/rush-week/playthrough.json is put back as it was found.
#
# What to send back: the "host:" lines, "pull_seconds=", "install_seconds=", "output_scan=", the "summary:" block and "three_kind_trials=", and any "over-limit" block.
# OCR_HOST_RUNS, OCR_HOST_LIVE: counts of gate runs and live trials, positive whole numbers. OCR_HOST_ALLOW_OTHER_IRIS=1 skips only the check for another running IRIS
# container, for a development machine that runs other instances, and prints a "host:" line that says so; it is never for the demo host.
# Needs: docker with the compose plugin, curl, jq, pgrep, sha256sum or shasum, and the tools of ci/stack.sh and ci/content-gate.sh.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=ci/bounded.sh
. "$REPO/ci/bounded.sh"
STACK=ocr-host-timings
STUB=ocr-host-timings-stub
STUB_PORT=18080
NGINX=nginx:1.28.0-alpine@sha256:30f1c0d78e0ad60901648be663a710bdadf19e4c10ac6782c235200619158284
SEASON=rush-week
REPORT_FILE=$REPO/content/$SEASON/playthrough.json
# AD-17: target and limit of each timing, in seconds.
ADVANCE_TARGET=2
ADVANCE_LIMIT=4
CLICK_TARGET=0.5
CLICK_LIMIT=1
RESET_TARGET=1
RESET_LIMIT=2
INSTALL_LIMIT=180
RUNS=${OCR_HOST_RUNS:-3}
LIVE=${OCR_HOST_LIVE:-5}

TMP=
LOG=
CHILD=
STARTED=0
STUB_STARTED=0
HAD_REPORT=-1
CID=
BASE_PIN=

# say <text>: prints a line and keeps it for the scan of the output.
say() {
  printf '%s\n' "$*"
  [ -z "$LOG" ] || printf '%s\n' "$*" >>"$LOG"
}

fail() {
  echo "host-timings: $*" >&2
  exit 1
}

# could_not <step> <reason>: ends the run, which removes what it started.
could_not() {
  echo "host-timings: $1 could not be measured: $2" >&2
  exit 1
}

# cleanup: runs on every exit. Ends the child that is running, removes the stub and the stack this script started, puts the report file back and removes the scratch folder.
cleanup() {
  local rc=$? left
  trap '' INT TERM
  trap - EXIT
  stop_child
  if [ "$STUB_STARTED" -eq 1 ]; then
    docker rm -f "$STUB" >/dev/null 2>&1
  fi
  if [ "$STARTED" -eq 1 ]; then
    bash "$REPO/ci/stack.sh" down "$STACK" >&2 || rc=1
    left=$(docker ps -a -q --filter "label=com.docker.compose.project=$STACK"
      docker ps -a -q --filter "name=$STUB"
      docker network ls -q --filter "label=com.docker.compose.project=$STACK"
      docker volume ls -q --filter "label=com.docker.compose.project=$STACK")
    if [ -n "$left" ]; then
      echo "host-timings: the stack $STACK left a container, network or volume behind" >&2
      rc=1
    fi
  fi
  restore_report
  if [ -n "$TMP" ] && [ -d "$TMP" ]; then
    rm -rf "$TMP"
  fi
  exit "$rc"
}

# save_report / restore_report: the gate copies its report into the clone on a pass; the file is put back as it was found (or removed when there was none).
save_report() {
  if [ -f "$REPORT_FILE" ]; then
    cp "$REPORT_FILE" "$TMP/report.saved" || fail "cannot save $REPORT_FILE"
    HAD_REPORT=1
  else
    HAD_REPORT=0
  fi
}

restore_report() {
  if [ "$HAD_REPORT" -eq 1 ] && [ -f "$TMP/report.saved" ]; then
    cp "$TMP/report.saved" "$REPORT_FILE"
  elif [ "$HAD_REPORT" -eq 0 ]; then
    rm -f "$REPORT_FILE"
  fi
}

# stop_child: ends the running child and what it started: TERM to the child first, so that it can clean up after itself (the gate gives the seat up), and for what is
# still running after 15 seconds TERM and then KILL.
stop_child() {
  local pids p tries=0 left
  [ -n "$CHILD" ] || return 0
  pids=$(tree_pids "$CHILD" 2>/dev/null)
  kill -TERM "$CHILD" 2>/dev/null
  while [ "$tries" -lt 150 ] && kill -0 "$CHILD" 2>/dev/null; do
    sleep 0.1
    tries=$((tries + 1))
  done
  kill -KILL "$CHILD" 2>/dev/null
  wait "$CHILD" 2>/dev/null
  left=
  for p in $pids; do
    kill -0 "$p" 2>/dev/null && left="$left $p"
  done
  if [ -n "$left" ]; then
    # shellcheck disable=SC2086
    kill -TERM $left 2>/dev/null
    sleep 2
    # shellcheck disable=SC2086
    kill -KILL $left 2>/dev/null
  fi
  CHILD=
}

# run_child <outfile> <command...>: runs the command in the background with its output in <outfile> and waits for it, so that a signal ends the wait at once and cleanup ends the child.
run_child() {
  local out=$1 rc
  shift
  "$@" >"$out" 2>&1 &
  CHILD=$!
  wait "$CHILD"
  rc=$?
  CHILD=
  return "$rc"
}

now() { date +%s; }

# is_number <text>: true for a non-negative decimal number.
is_number() { [[ $1 =~ ^[0-9]+(\.[0-9]+)?$ ]]; }

# gt <a> <b>: true when a is greater than b (decimal numbers).
gt() { awk -v a="$1" -v b="$2" 'BEGIN { exit !(a + 0 > b + 0) }'; }

# max_of <a> <b>: the greater of two numbers, "" counts as none.
max_of() {
  if [ -z "$1" ]; then printf '%s' "$2"; elif [ -z "$2" ]; then printf '%s' "$1"; elif gt "$2" "$1"; then printf '%s' "$2"; else printf '%s' "$1"; fi
}

# dc <compose args...>: docker compose against the stack's project.
dc() { docker compose -f "$REPO/docker-compose.yml" -f "$REPO/docker-compose.demo.yml" -p "$STACK" "$@"; }

# session: runs the commands on stdin in an iris session in SC inside the stack's instance; prints its output.
session() { dc exec -T iris iris session IRIS -U SC 2>&1; }

# ----------------------------------------------------------------------------------------------------------------------------------------------------------------
# Preflight
# ----------------------------------------------------------------------------------------------------------------------------------------------------------------

preflight_tools() {
  local tool
  for tool in docker curl jq pgrep; do
    command -v "$tool" >/dev/null || fail "refusing to run: $tool is required"
  done
  command -v sha256sum >/dev/null || command -v shasum >/dev/null || fail "refusing to run: sha256sum or shasum is required"
  docker compose version >/dev/null 2>&1 || fail "refusing to run: the docker compose plugin is required"
  docker info >/dev/null 2>&1 || fail "refusing to run: cannot reach the Docker daemon"
  [[ $RUNS =~ ^[1-9][0-9]*$ ]] || fail "refusing to run: OCR_HOST_RUNS must be a positive whole number"
  [[ $LIVE =~ ^[1-9][0-9]*$ ]] || fail "refusing to run: OCR_HOST_LIVE must be a positive whole number"
  [ -f "$REPO/content/$SEASON/season.json" ] || fail "refusing to run: content/$SEASON/season.json is missing; run from a clone or an export of the release commit"
  [ -f "$REPO/Dockerfile" ] && [ -f "$REPO/ci/stack.sh" ] && [ -f "$REPO/ci/content-gate.sh" ] || fail "refusing to run: the clone lacks the Dockerfile or the ci scripts"
}

# The Dockerfile's first FROM image: the pin.
read_pin() {
  BASE_PIN=$(sed -n 's/^FROM \([^ ]*\).*/\1/p' "$REPO/Dockerfile" | head -1)
  [ -n "$BASE_PIN" ] || fail "refusing to run: the Dockerfile has no FROM line"
}

preflight_stack_cap() {
  local names count
  if docker ps -a -q --filter "label=com.docker.compose.project=$STACK" | grep -q . \
    || docker network ls -q --filter "label=com.docker.compose.project=$STACK" | grep -q . \
    || docker volume ls -q --filter "label=com.docker.compose.project=$STACK" | grep -q . \
    || docker ps -a -q --filter "name=$STUB" | grep -q .; then
    fail "refusing to run: $STACK already exists; it is left untouched (remove it with: bash ci/stack.sh down $STACK)"
  fi
  names=$(bash "$REPO/ci/stack.sh" names) || fail "refusing to run: cannot list the ocr-* projects"
  count=$(printf '%s\n' "$names" | grep -c . || true)
  if [ "$count" -ge 2 ]; then
    fail "refusing to run: 2 ocr-* projects already exist ($(printf '%s' "$names" | tr '\n' ' ')); nothing was removed"
  fi
}

# other_iris: prints the names of the running containers whose image is the pin or a build of it (the pin's layers are the first layers of the container's image). When
# the host does not hold the pin, its layers cannot be compared, and a container whose image carries InterSystems' product label counts instead (a build keeps the labels
# of the image it starts from).
other_iris() {
  local base_layers id name image ref layers label
  base_layers=$(docker image inspect "$BASE_PIN" --format '{{json .RootFS.Layers}}' 2>/dev/null || true)
  docker ps --format '{{.ID}}|{{.Names}}|{{.Image}}' | while IFS='|' read -r id name image; do
    [ -n "$id" ] || continue
    if [ "$image" = "$BASE_PIN" ]; then
      echo "$name"
      continue
    fi
    ref=$(docker inspect --format '{{.Image}}' "$id" 2>/dev/null)
    [ -n "$ref" ] || continue
    if [ -z "$base_layers" ]; then
      label=$(docker image inspect "$ref" --format '{{index .Config.Labels "com.intersystems.product-name"}}' 2>/dev/null || true)
      [ -z "$label" ] || [ "$label" = "<no value>" ] || echo "$name"
      continue
    fi
    layers=$(docker image inspect "$ref" --format '{{json .RootFS.Layers}}' 2>/dev/null || true)
    [ -n "$layers" ] || continue
    if jq -n -e --argjson base "$base_layers" --argjson mine "$layers" '($base | length) > 0 and ($mine[0:($base | length)] == $base)' >/dev/null 2>&1; then
      echo "$name"
    fi
  done
}

preflight_other_iris() {
  local running
  [ "${OCR_HOST_ALLOW_OTHER_IRIS:-}" = 1 ] && { say "host: other_iris_check=skipped (the override for a development machine that runs other instances; never for the demo host)"; return 0; }
  running=$(other_iris | tr '\n' ' ')
  if [ -n "${running// /}" ]; then
    fail "refusing to run: another IRIS container is running ($running); stop it first (the demo host's live instance is stopped for this run and started again after it)"
  fi
}

host_facts() {
  local arch cpus model memtotal memavail free load dcpus dmem
  arch=$(uname -m)
  if [ -r /proc/cpuinfo ]; then
    cpus=$(grep -c '^processor' /proc/cpuinfo)
    model=$(grep -m1 'model name' /proc/cpuinfo | sed 's/^[^:]*: *//')
    memtotal=$(awk '/^MemTotal:/ { printf "%d", $2 / 1024 }' /proc/meminfo)
    memavail=$(awk '/^MemAvailable:/ { printf "%d", $2 / 1024 }' /proc/meminfo)
  else
    cpus=$(sysctl -n hw.ncpu 2>/dev/null)
    model=$(sysctl -n machdep.cpu.brand_string 2>/dev/null)
    memtotal=$(( $(sysctl -n hw.memsize 2>/dev/null || echo 0) / 1048576 ))
    memavail=$(vm_stat 2>/dev/null | awk '/page size of/ { size = $8 } /Pages free/ { free = $3 } /Pages inactive/ { inactive = $3 } END { if (size > 0) printf "%d", (free + inactive) * size / 1048576 }')
  fi
  free=$(df -Pk "$REPO" | awk 'NR == 2 { printf "%d", $4 / 1024 }')
  load=$(uptime | sed -e 's/.*load averages*: *//' -e 's/,//g')
  dcpus=$(docker info --format '{{.NCPU}}' 2>/dev/null)
  dmem=$(docker info --format '{{.MemTotal}}' 2>/dev/null)
  say "host: architecture=${arch:-unknown}"
  say "host: cpus=${cpus:-unknown}"
  say "host: cpu_model=${model:-unknown}"
  say "host: memory_total_mb=${memtotal:-unknown}"
  say "host: memory_available_mb=${memavail:-unknown}"
  say "host: disk_free_mb=${free:-unknown} (folder $(df -Ph "$REPO" | awk 'NR == 2 { print $4 }') free of $(df -Ph "$REPO" | awk 'NR == 2 { print $2 }'))"
  say "host: load_average=${load:-unknown}"
  say "host: docker_cpus=${dcpus:-unknown} docker_memory_mb=$(( ${dmem:-0} / 1048576 ))"
}

# ----------------------------------------------------------------------------------------------------------------------------------------------------------------
# Steps
# ----------------------------------------------------------------------------------------------------------------------------------------------------------------

# step_pull: the pull of the base image, timed.
step_pull() {
  local had=0 start rc
  docker image inspect "$BASE_PIN" >/dev/null 2>&1 && had=1
  start=$(now)
  run_child "$TMP/pull.out" docker pull -q "$BASE_PIN"
  rc=$?
  [ "$rc" -eq 0 ] || could_not "the pull" "docker pull $BASE_PIN failed: $(tail -n 1 "$TMP/pull.out")"
  PULL_SECONDS=$(( $(now) - start ))
  say "pull_seconds=$PULL_SECONDS"
  [ "$had" -eq 0 ] || say "pull_note=the host already held the image, so only its check was timed; a pull of a missing image is not measured here"
}

# step_install: the demo-profile stack, timed after the pull.
step_install() {
  local start rc web
  start=$(now)
  STARTED=1
  run_child "$TMP/up.out" env OCR_STACK_PROFILE=demo OCURUSH_INSTALL_STAMP="host-timings-$(now)-$$" bash "$REPO/ci/stack.sh" up host timings
  rc=$?
  if [ "$rc" -ne 0 ]; then
    echo "host-timings: the install step could not be measured: ci/stack.sh up failed (exit $rc); its last lines:" >&2
    tail -n 12 "$TMP/up.out" >&2
    exit 1
  fi
  INSTALL_SECONDS=$(( $(now) - start ))
  web=$(sed -n 's/^web=//p' "$TMP/up.out" | head -1)
  CID=$(dc ps -q iris | head -1)
  [ -n "$CID" ] || could_not "the install step" "the stack has no iris container"
  say "install_seconds=$INSTALL_SECONDS (a demo-profile stack, built after the pull, web port bound to ${web:-127.0.0.1})"
  say "image_size_mb=$(( $(docker image inspect "$STACK-iris" --format '{{.Size}}' 2>/dev/null || echo 0) / 1048576 ))"
}

# engine_mark: the greatest id of the engine log.
engine_mark() {
  local out
  out=$(printf '%s\n' 'Write "MARK=",##class(OcuRush.Engine.Log).LastId(),!' 'Halt' | session)
  printf '%s\n' "$out" | sed -n 's/.*MARK=\([0-9][0-9]*\).*/\1/p' | tail -1
}

# engine_rows <mark> <day>: the engine-log rows after <mark> of the game day <day>, read in the instance and printed only when OcuRush.Product.Gateway.SecretIn finds the service
# password in none of them; otherwise one line says they were withheld.
engine_rows() {
  [[ $1 =~ ^[0-9]+$ ]] && [[ $2 =~ ^[0-9]+$ ]] || return 0
  printf '%s\n' \
    'Set t="",rs=##class(%SQL.Statement).%ExecDirect(,"SELECT TOP 60 ID, Kind, Code, Source, Run, Day, Subject, Text FROM OcuRush_Engine.Log WHERE ID > '"$1"' AND Day = '"$2"' ORDER BY ID")' \
    'If rs.%SQLCODE<0 Set t="SQLCODE "_rs.%SQLCODE_" "_rs.%Message_$Char(10)' \
    'While rs.%Next() { Set t=t_rs.%GetData(1)_" "_rs.%GetData(2)_" "_rs.%GetData(3)_" "_rs.%GetData(4)_" run "_rs.%GetData(5)_" day "_rs.%GetData(6)_" "_rs.%GetData(7)_" "_$Extract(rs.%GetData(8),1,300)_$Char(10) }' \
    'Set ok=##class(OcuRush.Product.Gateway).SecretIn(t)' \
    'If ok=0 Write t' \
    'If ok=1 Write "withheld: the rows held the service password",!' \
    'If ok=-1 Write "withheld: the service credential could not be read, so the rows were not checked",!' \
    'Halt' | session | sed -e '/^SC>/d' -e '/^$/d' -e 's/^/    | /'
}

# the maxima and the over-limit notes of the whole run
ADVANCE_MAX=
CLICK_MAX=
RESET_MAX=
LIVE_MAX=
OVER=
NOTES=
GATE_PASSED=0
GATE_RUNS_DONE=0
THREE=0
LIVE_READ=0
TRIALS_DONE=0

note_over() { OVER="${OVER:+$OVER, }$1"; }

# note_verdict <verdict> <label> <value>: an over-limit number goes to OVER, a number nothing measured to NOTES.
note_verdict() {
  case $1 in
    over-limit) note_over "$2 ${3}s" ;;
    no-sample) NOTES="${NOTES:+$NOTES, }$2 not measured" ;;
  esac
}

# print_slowest <report-json> <timing>: the slowest steps of one timing with their probes.
print_slowest() {
  local report=$1 timing=$2 prefix=$3
  case $timing in
    advanceToReady)
      printf '%s' "$report" | jq -r --arg p "$prefix" '.timings.advanceToReady.slowest[]? | "\($p): advance slowest \(.seconds) s: game \(.game), day \(.day), call \(.probe.call // "n/a") s, queue \(.probe.queue // "n/a") s, scenes \(.probe.scenes // "n/a"), reraised \(.probe.reraised // "n/a")"' ;;
    clickToApplied)
      printf '%s' "$report" | jq -r --arg p "$prefix" 'def n: if . == null or . == "" then "n/a" else . end; .timings.clickToApplied.slowest[]? | "\($p): click slowest \(.seconds) s: game \(.game), day \(.day), scene \(.scene), option \(.option), sent \(.probe.sent // "n/a"), facts \(.probe.facts // "n/a"), read \(.probe.read // "n/a") (settle \(.probe.settle // "n/a"), close \(.probe.close // "n/a"), state \(.probe.state // "n/a")), sync attempts \(.probe.synchAttempts | n)/\(.probe.buildAttempts | n), lock rows \(.probe.lockRows | n)"' ;;
    reset)
      printf '%s' "$report" | jq -r --arg p "$prefix" '.timings.reset.slowest[]? | "\($p): reset slowest \(.seconds) s: after game \(.game), settle wait \(.settle // "n/a") s (not counted)"' ;;
  esac
}

# gate_run <n>: one run of the content gate on the stack, with an engine-log mark, and what its report says of the timings.
gate_run() {
  local n=$1 mark start rc out report prefix adv click reset result slow day secs
  prefix="gate run $n"
  mark=$(engine_mark)
  [[ $mark =~ ^[0-9]+$ ]] || could_not "$prefix" "the engine-log mark could not be read"
  out=$TMP/gate-$n.out
  start=$(now)
  run_child "$out" bash "$REPO/ci/content-gate.sh" "$STACK" "$SEASON"
  rc=$?
  restore_report
  report=$(awk '/content-gate: 3\. playing/ { f = 1; next } f && /^  \| / { print substr($0, 5) }' "$out" | jq -s -c '.[0] // empty' 2>/dev/null)
  if [ -z "$report" ] || ! printf '%s' "$report" | jq -e '.timings' >/dev/null 2>&1; then
    echo "host-timings: $prefix could not be measured: the gate gave no report (exit $rc)" >&2
    tail -n 12 "$out" >"$TMP/gate-$n.tail"
    if [ "$(secret_in "$TMP/gate-$n.tail")" = 0 ]; then
      echo "host-timings: the gate's last lines:" >&2
      cat "$TMP/gate-$n.tail" >&2
    else
      echo "host-timings: the gate's last lines were withheld: they held the service password or could not be checked" >&2
    fi
    exit 1
  fi
  # Nothing of the report is printed before the instance has found the service password nowhere in it.
  printf '%s\n' "$report" >"$TMP/gate-$n.report"
  [ "$(secret_in "$TMP/gate-$n.report")" = 0 ] || could_not "$prefix" "its report held the service password or could not be checked, so nothing of it was printed"
  result=$(printf '%s' "$report" | jq -r '.result')
  say "$prefix: result=$result exit=$rc seconds=$(( $(now) - start )) games=$(printf '%s' "$report" | jq -r '.games // 0')"
  printf '%s' "$report" | jq -r '.faults[]? | "gate run '"$n"': fault: \(.[0:300])"' | head -n 5 | while IFS= read -r line; do say "$line"; done
  adv=$(printf '%s' "$report" | jq -r '.timings.advanceToReady.max // ""')
  click=$(printf '%s' "$report" | jq -r '.timings.clickToApplied.max // ""')
  reset=$(printf '%s' "$report" | jq -r '.timings.reset.max // ""')
  say "$prefix: advance max=${adv:-none} s (target $ADVANCE_TARGET, limit $ADVANCE_LIMIT), click max=${click:-none} s (target $CLICK_TARGET, limit $CLICK_LIMIT), reset max=${reset:-none} s (target $RESET_TARGET, limit $RESET_LIMIT)"
  for slow in advanceToReady clickToApplied reset; do
    print_slowest "$report" "$slow" "$prefix" | while IFS= read -r line; do say "$line"; done
  done
  ADVANCE_MAX=$(max_of "$ADVANCE_MAX" "$adv")
  CLICK_MAX=$(max_of "$CLICK_MAX" "$click")
  RESET_MAX=$(max_of "$RESET_MAX" "$reset")
  [ "$result" = pass ] && [ "$rc" -eq 0 ] && GATE_PASSED=$((GATE_PASSED + 1))
  GATE_RUNS_DONE=$((GATE_RUNS_DONE + 1))
  # An advance over its limit: its probe was printed above; the engine-log rows of its day since the run's mark follow.
  printf '%s' "$report" | jq -r --argjson limit "$ADVANCE_LIMIT" '.timings.advanceToReady.slowest[]? | select(.seconds > $limit) | "\(.day) \(.seconds) \(.game)"' | while read -r day secs _; do
    say "$prefix: over-limit: an advance took $secs s on day $day; the engine-log rows since the run's mark (id $mark) for that day:"
    engine_rows "$mark" "$day" | while IFS= read -r line; do say "$line"; done
  done
}

# step_gates: saves the report file, sets the weather to recorded, runs the gate OCR_HOST_RUNS times.
step_gates() {
  local i out
  out=$(printf '%s\n' \
    'Write "POINT=",##class(OcuRush.Engine.Config).WeatherPoint(),!' \
    'Write "MODE=",##class(OcuRush.Engine.Config).WeatherMode(),!' \
    'Set sc=##class(OcuRush.Engine.Config).SetWeather("recorded")' \
    'Write "SET=",$System.Status.IsOK(sc),!' \
    'Halt' | session)
  printf '%s\n' "$out" | grep -q 'SET=1' || could_not "the gate runs" "the stack's weather could not be set to recorded"
  POINT=$(printf '%s\n' "$out" | sed -n 's/.*POINT=\([-0-9.,]*\).*/\1/p' | head -1)
  for i in $(seq 1 "$RUNS"); do
    gate_run "$i"
  done
}

# write_forecast: a damp forecast in the shape the engine reads (OcuRush.Engine.Weather.Parse), every hour at 95 percent, from the current UTC hour.
write_forecast() {
  local start
  start=$(( $(now) / 3600 * 3600 ))
  mkdir -p "$TMP/stub/forecast" || return 1
  jq -n --argjson start "$start" '{properties: {periods: [range(0; 192) | ($start + . * 3600) as $t | {number: (. + 1), startTime: ($t | strftime("%Y-%m-%dT%H:%M:%S+00:00")), endTime: (($t + 3600) | strftime("%Y-%m-%dT%H:%M:%S+00:00")), relativeHumidity: {unitCode: "wmoUnit:percent", value: 95}}]}}' >"$TMP/stub/forecast/forecast.json" || return 1
  cat >"$TMP/stub/default.conf" <<EOF
server {
    listen 127.0.0.1:$STUB_PORT;
    default_type application/geo+json;
    location / {
        root /srv/forecast;
        try_files /forecast.json =404;
    }
}
EOF
  chmod -R a+rX "$TMP/stub"
}

# step_stub: serves the forecast inside the stack's network namespace and sets the stack's weather to live at it.
step_stub() {
  local i out point code
  write_forecast || could_not "the damp forecast" "the forecast file could not be written"
  STUB_STARTED=1
  docker run -d --name "$STUB" --network "container:$CID" -v "$TMP/stub/default.conf:/etc/nginx/conf.d/default.conf:ro" -v "$TMP/stub/forecast:/srv/forecast:ro" "$NGINX" >/dev/null 2>"$TMP/stub.err" \
    || could_not "the damp forecast" "the stub server did not start: $(head -n 1 "$TMP/stub.err")"
  code=
  for i in $(seq 1 30); do
    code=$(docker exec "$CID" curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:$STUB_PORT/hourly" 2>/dev/null)
    [ "$code" = 200 ] && break
    sleep 1
  done
  [ "$code" = 200 ] || could_not "the damp forecast" "the stub answered '$code' at 127.0.0.1:$STUB_PORT inside the stack"
  point=${POINT:-40.2641,-76.7954}
  out=$(printf '%s\n' \
    'Set sc=##class(OcuRush.Engine.Config).SetWeather("live","http://127.0.0.1:'"$STUB_PORT"'/hourly","'"$point"'")' \
    'Write "SET=",$System.Status.IsOK(sc),!' \
    'Halt' | session)
  printf '%s\n' "$out" | grep -q 'SET=1' || could_not "the live trials" "the stack's weather could not be set to live at the stub"
  say "live weather: a damp forecast (every hour at 95 percent) is served at 127.0.0.1:$STUB_PORT inside the stack, no port is published"
}

# trial <n>: one TimeAdvance on the stack; prints its result.
trial() {
  local n=$1 out result status three secs
  out=$(printf '%s\n' \
    'Set sc=##class(OcuRush.Engine.PlayThrough).TimeAdvance(.r)' \
    'If r.%GetTypeOf("log")="array",##class(OcuRush.Product.Gateway).SecretIn(r.log.%ToJSON())'"'"'=0 Set r.log="withheld"' \
    'Set t="RESULT="_r.%ToJSON()_$Char(10)_"TRIALSTATUS="_$Select($System.Status.IsOK(sc):"ok",1:$System.Status.GetOneStatusText(sc))_$Char(10)' \
    'Set ok=##class(OcuRush.Product.Gateway).SecretIn(t)' \
    'If ok=0 Write t' \
    'If ok'"'"'=0 Write "WITHHELD",!' \
    'Halt' | session)
  if printf '%s\n' "$out" | grep -q 'WITHHELD'; then
    could_not "live trial $n" "its result held the service password or could not be checked, so it was withheld"
  fi
  result=$(printf '%s\n' "$out" | sed -n 's/.*RESULT=//p' | tail -1)
  status=$(printf '%s\n' "$out" | sed -n 's/.*TRIALSTATUS=//p' | tail -1)
  if ! printf '%s' "$result" | jq -e '.seconds' >/dev/null 2>&1; then
    could_not "live trial $n" "the instance gave no result (${status:-no status})"
  fi
  if [ "$status" != ok ]; then
    could_not "live trial $n" "the advance did not finish: ${status:0:300}"
  fi
  say "live trial $n: advance=$(printf '%s' "$result" | jq -r '.seconds') s scenes=$(printf '%s' "$result" | jq -r '.scenes') kinds=$(printf '%s' "$result" | jq -r '.kinds | join(",")') call=$(printf '%s' "$result" | jq -r '.call') s queue=$(printf '%s' "$result" | jq -r 'if .queue == "" then "none" else "\(.queue) s" end') reraised=$(printf '%s' "$result" | jq -r '.reraised') mode=$(printf '%s' "$result" | jq -r '.mode') fallback=$(printf '%s' "$result" | jq -r 'if .fallback == "" then "none" else .fallback end') log_rows=$(printf '%s' "$result" | jq -r 'if (.log | type) == "array" then (.log | length | tostring) else "withheld" end')"
  secs=$(printf '%s' "$result" | jq -r '.seconds')
  LIVE_MAX=$(max_of "$LIVE_MAX" "$secs")
  TRIALS_DONE=$((TRIALS_DONE + 1))
  three=$(printf '%s' "$result" | jq -r '.kinds | (index("supplier") != null) and (index("expiry") != null) and (index("humidity") != null)')
  [ "$three" = true ] && THREE=$((THREE + 1))
  [ "$(printf '%s' "$result" | jq -r '(.mode == "live") and (.fallback == "")')" = true ] && LIVE_READ=$((LIVE_READ + 1))
  if gt "$secs" "$ADVANCE_LIMIT"; then
    say "live trial $n: over-limit: the advance took $secs s; the engine-log rows written during it:"
    if [ "$(printf '%s' "$result" | jq -r '.log | type')" = array ]; then
      printf '%s' "$result" | jq -r '.log[] | "    | \(.ID) \(.Kind) \(.Code) \(.Source) run \(.Run) day \(.Day) \(.Subject) \(.Text[0:300])"' | while IFS= read -r line; do say "$line"; done
    else
      say "    | withheld: the rows held the service password or could not be checked"
    fi
  fi
}

step_trials() {
  local i
  for i in $(seq 1 "$LIVE"); do
    trial "$i"
  done
}

# secret_in <file>: copies the file into the stack's instance and prints what OcuRush.Product.Gateway.SecretIn answers for its text there: 0 (the service password is not in
# it), 1 (it is) or -1 (nothing was searched: the credential could not be read, or the file could not be copied or read in the instance). Only the answer leaves the instance.
secret_in() {
  local out answer
  [ -n "$CID" ] && chmod a+r "$1" 2>/dev/null && docker cp "$1" "$CID:/tmp/host-timings.check" >/dev/null 2>&1 || { echo -1; return 0; }
  out=$(printf '%s\n' \
    'Set f=##class(%Stream.FileCharacter).%New()' \
    'Set sc=f.LinkToFile("/tmp/host-timings.check")' \
    'Set t="" While '"'"'f.AtEnd { Set t=t_f.Read(30000) }' \
    'Write "SCAN=",$Select($System.Status.IsError(sc)||(t=""):-1,1:##class(OcuRush.Product.Gateway).SecretIn(t)),!' \
    'Halt' | session)
  answer=$(printf '%s\n' "$out" | sed -n 's/.*SCAN=\(-\{0,1\}[0-9]*\).*/\1/p' | tail -1)
  echo "${answer:--1}"
}

# scan_output: asks the instance whether the service password occurs in anything this script printed (secret_in); only the answer is used.
scan_output() {
  case $(secret_in "$LOG") in
    0) say "output_scan=clean (the service password occurs in no printed line)" ;;
    1) echo "host-timings: the printed lines held the service password; do not keep or send this output" >&2; exit 1 ;;
    *) could_not "the output scan" "the instance could not check the printed lines" ;;
  esac
}

# verdict <value> <limit>: ok, over-limit, or no-sample when nothing was measured.
verdict() {
  if [ -z "$1" ]; then echo no-sample; elif gt "$1" "$2"; then echo over-limit; else echo ok; fi
}

summary() {
  local v
  say "summary:"
  say "summary: pull_seconds=$PULL_SECONDS (AD-17's install limit counts after the pull)"
  v=$(verdict "$INSTALL_SECONDS" "$INSTALL_LIMIT")
  say "summary: install_seconds=$INSTALL_SECONDS limit=$INSTALL_LIMIT $v"
  note_verdict "$v" "install" "$INSTALL_SECONDS"
  v=$(verdict "$ADVANCE_MAX" "$ADVANCE_LIMIT")
  say "summary: gate_advance_max=${ADVANCE_MAX:-none} target=$ADVANCE_TARGET limit=$ADVANCE_LIMIT $v"
  note_verdict "$v" "gate advance" "$ADVANCE_MAX"
  v=$(verdict "$CLICK_MAX" "$CLICK_LIMIT")
  say "summary: gate_click_max=${CLICK_MAX:-none} target=$CLICK_TARGET limit=$CLICK_LIMIT $v"
  note_verdict "$v" "click" "$CLICK_MAX"
  v=$(verdict "$RESET_MAX" "$RESET_LIMIT")
  say "summary: gate_reset_max=${RESET_MAX:-none} target=$RESET_TARGET limit=$RESET_LIMIT $v"
  note_verdict "$v" "reset" "$RESET_MAX"
  v=$(verdict "$LIVE_MAX" "$ADVANCE_LIMIT")
  say "summary: live_advance_max=${LIVE_MAX:-none} target=$ADVANCE_TARGET limit=$ADVANCE_LIMIT $v"
  note_verdict "$v" "live advance" "$LIVE_MAX"
  say "summary: gate_runs_passed=$GATE_PASSED of $GATE_RUNS_DONE"
  [ "$GATE_PASSED" -eq "$GATE_RUNS_DONE" ] || NOTES="${NOTES:+$NOTES, }gate runs not passed $GATE_PASSED of $GATE_RUNS_DONE"
  say "summary: live_reading_trials=$LIVE_READ of $TRIALS_DONE (the day's reading was live, with no fallback code)"
  [ "$LIVE_READ" -eq "$TRIALS_DONE" ] || NOTES="${NOTES:+$NOTES, }live readings $LIVE_READ of $TRIALS_DONE"
  if [ -n "$OVER" ]; then
    say "summary: result=over-limit ($OVER${NOTES:+; also: $NOTES})"
  elif [ -n "$NOTES" ]; then
    say "summary: result=not-ok ($NOTES)"
  else
    say "summary: result=ok"
  fi
  say "three_kind_trials=$THREE of $TRIALS_DONE"
}

# ----------------------------------------------------------------------------------------------------------------------------------------------------------------

PULL_SECONDS=
INSTALL_SECONDS=
POINT=

main() {
  START=$(now)
  preflight_tools
  read_pin
  TMP=$(mktemp -d "${TMPDIR:-/tmp}/host-timings.XXXXXX") || fail "cannot make a scratch folder"
  LOG=$TMP/printed.log
  trap cleanup EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  preflight_stack_cap
  preflight_other_iris
  save_report
  host_facts
  step_pull
  step_install
  step_gates
  step_stub
  step_trials
  scan_output
  summary
  say "elapsed_seconds=$(( $(now) - START ))"
  exit 0
}

# Sourced by tests/ci/host-timings.test.sh, the script only defines its functions.
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  main
fi
