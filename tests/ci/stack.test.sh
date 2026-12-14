#!/usr/bin/env bash
# Live checks of every ci/stack.sh behavior against real Docker, each call run
# from a directory outside the repository (the script finds the repository from
# its own path): refusal of bad and foreign names (with a stub docker that must
# never be called), down of a project that does not exist, a full up that ignores
# a caller's OCURUSH_WEB_PORT, with the instance answering HTTP on the printed
# 127.0.0.1 port, the compose healthcheck failing when either of its halves fails,
# a second up of the same name, removal by down, the two-project cap (two stand-in
# containers labeled as ocr projects, one of them only created), and the removal
# of a project whose up fails (OCR_STACK_READY_TIMEOUT=1), the refusal of a bad
# profile, build timeout or CPU cap (OCR_STACK_CPUS) before any docker call, the live up capped at 1.5 CPUs with
# its cpus= line and cgroup quota read back, the default profile test read back
# from ^OcuRush.Config, the build bound (OCR_STACK_BUILD_TIMEOUT=1), and the removal of the
# built image by down (after an up, and after a build with no container) and after a failed up.
# Needs: docker with the compose plugin, curl, jq, and no other ocr-* project.
# Starts only projects named ocr-1-1-stacktest-<purpose> and containers named
# ocr-1-1-captest-<a|b>-fake; removes them on exit.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
STACK="$REPO/ci/stack.sh"
KEY=1-1-stacktest
IMAGE=$(sed -n 's/^FROM \([^ ]*\).*/\1/p' "$REPO/Dockerfile" | head -1)
LABEL=com.docker.compose.project

# stack_out <args...>: run stack.sh from outside the repository, keep stdout and
# stderr in $OUT, status in $RC.
stack_out() {
  OUT=$(cd "$ELSEWHERE" && bash "$STACK" "$@" 2>&1)
  RC=$?
}
# project_leftovers <name>: how many containers, networks and volumes the project
# owns; prints error (and so fails any numeric check) when docker fails.
project_leftovers() {
  local found
  found=$(docker ps -a -q --filter "label=$LABEL=$1" \
    && docker network ls -q --filter "label=$LABEL=$1" \
    && docker volume ls -q --filter "label=$LABEL=$1") || { echo error; return 1; }
  grep -c . <<<"$found"
}
# ocr_project_count: how many ocr-* projects have a container; error when docker fails.
ocr_project_count() {
  local labels
  labels=$(docker ps -a --filter "label=$LABEL" --format "{{.Label \"$LABEL\"}}") || { echo error; return 1; }
  grep '^ocr-' <<<"$labels" | sort -u | grep -c .
}

if [ "$(ocr_project_count)" != 0 ]; then
  echo "FAIL precondition: an ocr-* project already exists, or docker is unreachable"
  exit 1
fi

# Armed only after the precondition, so a refused run never removes another run's stack.
STUB_DIR=$(mktemp -d) || exit 1
ELSEWHERE=$STUB_DIR/elsewhere
mkdir -p "$ELSEWHERE" || exit 1
cleanup() {
  local p
  for p in smoke failcase third buildbound imageonly; do
    bash "$STACK" down "ocr-$KEY-$p" >/dev/null 2>&1
  done
  docker rm -f ocr-1-1-captest-a-fake ocr-1-1-captest-b-fake >/dev/null 2>&1
  rm -rf "$STUB_DIR"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# --- Refusals never reach docker -------------------------------------------
cat >"$STUB_DIR/docker" <<'STUB'
#!/bin/sh
echo "$@" >>"$STUB_LOG"
exit 99
STUB
chmod +x "$STUB_DIR/docker"
STUB_LOG="$STUB_DIR/calls.log"
: >"$STUB_LOG"
export STUB_LOG

stub_stack() {
  : >"$STUB_LOG"
  OUT=$(cd "$ELSEWHERE" && PATH="$STUB_DIR:$PATH" bash "$STACK" "$@" 2>&1)
  RC=$?
}
refused() {
  # refused <description> <args...>: non-zero exit, usage, the ocr- rule or the timeout rule named, docker never called.
  local what=$1
  shift
  stub_stack "$@"
  if [ "$RC" -ne 0 ] && out_has 'usage|ocr-|OCR_STACK_READY_TIMEOUT|OCR_STACK_PROFILE|OCR_STACK_BUILD_TIMEOUT|OCR_STACK_CPUS' && [ ! -s "$STUB_LOG" ]; then
    PASSED=$((PASSED + 1)); echo "ok   refused: $what"
  else
    FAILED=$((FAILED + 1)); echo "FAIL refused: $what (rc=$RC out=$OUT calls=$(cat "$STUB_LOG"))"
  fi
}
refused "no arguments"
refused "unknown verb" bogus
refused "up without parts" up
refused "up with one part" up 1-1-x
refused "up with three parts" up 1-1-x smoke extra
refused "up with an upper-case part" up 1-1-x Smoke
refused "up with an underscore" up 1-1-x a_b
refused "up with a space" up 1-1-x "a b"
refused "up with an empty part" up 1-1-x ""
refused "up with a leading dash" up -1-1-x smoke
refused "down without a name" down
refused "down of a c50 name" down c50-nosuch-a
refused "down of an ocd name" down ocd-nosuch-a
refused "down of a name without the ocr prefix" down xocr-1-1-x-smoke
refused "down of an upper-case name" down OCR-1-1-x-smoke
refused "down of a one-part name" down ocr-x
OCR_STACK_READY_TIMEOUT=0 refused "up with a zero timeout" up 1-1-x smoke
OCR_STACK_READY_TIMEOUT=abc refused "up with a non-numeric timeout" up 1-1-x smoke
refused "down of a name with a slash" down ocr-1-1-x/../y
OCR_STACK_PROFILE=nosuch refused "up with an unknown profile" up 1-1-x smoke
OCR_STACK_PROFILE=Test refused "up with an upper-case profile" up 1-1-x smoke
OCR_STACK_BUILD_TIMEOUT=0 refused "up with a zero build timeout" up 1-1-x smoke
OCR_STACK_BUILD_TIMEOUT=abc refused "up with a non-numeric build timeout" up 1-1-x smoke
for cpus in 0 -1 abc 1e3 .; do
  OCR_STACK_CPUS=$cpus refused "up with the CPU cap '$cpus'" up 1-1-x smoke
  check "the CPU cap '$cpus' is refused with exit 2" test "$RC" -eq 2
done
refused "names with an argument" names extra

# The profile refusal names the choices.
OCR_STACK_PROFILE=nosuch stub_stack up 1-1-x smoke
if out_has 'local, demo, test'; then
  PASSED=$((PASSED + 1)); echo "ok   the profile refusal names local, demo and test"
else
  FAILED=$((FAILED + 1)); echo "FAIL the profile refusal does not name the choices (out=$OUT)"
fi

# --- Down with the daemon unreachable (the stub's docker always fails) ----------
stub_stack down ocr-1-1-stacktest-gone
if [ "$RC" -ne 0 ] && ! out_has 'nothing to remove'; then
  PASSED=$((PASSED + 1)); echo "ok   down fails, and does not claim there is nothing to remove, when docker is unreachable"
else
  FAILED=$((FAILED + 1)); echo "FAIL down with docker unreachable (rc=$RC out=$OUT)"
fi

# --- Down of nothing --------------------------------------------------------
stack_out down ocr-1-1-stacktest-gone
if [ "$RC" -eq 0 ] && out_has 'nothing to remove'; then
  PASSED=$((PASSED + 1)); echo "ok   down of a missing project exits 0 and says so"
else
  FAILED=$((FAILED + 1)); echo "FAIL down of a missing project (rc=$RC out=$OUT)"
fi

# --- Up, name taken, down ---------------------------------------------------
# The caller's OCURUSH_WEB_PORT is ignored: a stack always gets a port Docker picks.
NAME=ocr-$KEY-smoke
# No OCR_STACK_PROFILE either: the default profile is read back below.
OCURUSH_WEB_PORT=52773 OCR_STACK_PROFILE= OCR_STACK_CPUS=1.5 stack_out up "$KEY" smoke
UP_RC=$RC UP_OUT=$OUT
PORT=$(printf '%s\n' "$UP_OUT" | sed -n 's/^web=127\.0\.0\.1:\([0-9][0-9]*\)$/\1/p')
if [ "$UP_RC" -eq 0 ] && printf '%s\n' "$UP_OUT" | grep -q "^project=$NAME\$" && [ -n "$PORT" ]; then
  PASSED=$((PASSED + 1)); echo "ok   up prints project=$NAME and web=127.0.0.1:<port>"
else
  FAILED=$((FAILED + 1)); echo "FAIL up (rc=$UP_RC out=$UP_OUT)"
fi

if printf '%s\n' "$UP_OUT" | grep -qx 'cpus=1.5 cpu.max=150000 100000'; then
  PASSED=$((PASSED + 1)); echo "ok   up with OCR_STACK_CPUS=1.5 prints cpus=1.5 cpu.max=150000 100000"
else
  FAILED=$((FAILED + 1)); echo "FAIL the cpus line of the capped up (out lines: $(printf '%s\n' "$UP_OUT" | grep -c '^cpus='))"
fi

CID=$(docker ps -a -q --filter "label=$LABEL=$NAME")
loopback_only() {
  docker inspect "$CID" | jq -e '
    [.[0].NetworkSettings.Ports | to_entries[] | .value // [] | .[]] as $b
    | ($b | length) > 0 and ($b | all(.HostIp == "127.0.0.1"))'
}
check "the project's container publishes only on 127.0.0.1" loopback_only
check "up ignores a caller's OCURUSH_WEB_PORT=52773 and prints the port Docker picked (got ${PORT:-none})" \
  test "${PORT:-52773}" != 52773

# No OCR_STACK_PROFILE was given: the stack was installed with the default profile, test.
profile_in_config() {
  printf '%s\n' 'Write "profile=",##class(OcuRush.Engine.Config).Profile(),!' 'Halt' \
    | docker exec -i "$CID" iris session IRIS -U SC 2>&1 | sed -n 's/^profile=//p'
}
check "the default profile test is stored in ^OcuRush.Config (got $(profile_in_config))" test "$(profile_in_config)" = test

http_status=$(curl -s -o /dev/null -w '%{http_code}' --max-time 20 "http://127.0.0.1:${PORT:-0}/csp/sys/UtilHome.csp")
check "the instance answers HTTP on the printed port (got $http_status)" test "$http_status" -ge 100 -a "$http_status" -le 599

# The healthcheck that up --wait relies on: run its resolved command in the smoke
# container as is, and with iris or curl replaced by a failing stub.
HEALTHCHECK=$(docker compose -f "$REPO/docker-compose.yml" config --format json | jq -r '.services.iris.healthcheck.test[1]')
# healthcheck_status <none|iris|curl|notready>: prints the command's exit status, or nothing. notready replaces curl with a stub that answers
# every request with a health body whose "ready" is false.
healthcheck_status() {
  docker exec "$CID" sh -c '
    d=$(mktemp -d) || exit 1
    case $1 in
      iris) printf "#!/bin/sh\necho down\n" >"$d/iris"; chmod +x "$d/iris" ;;
      curl) printf "#!/bin/sh\nexit 7\n" >"$d/curl"; chmod +x "$d/curl" ;;
      notready) printf "#!/bin/sh\necho \047{\"status\":\"ok\",\"ready\":false}\047\nexit 0\n" >"$d/curl"; chmod +x "$d/curl" ;;
    esac
    PATH="$d:$PATH" sh -c "$2"
    echo "healthcheck-status=$?"
    rm -rf "$d"' healthcheck "$1" "$HEALTHCHECK" 2>/dev/null | sed -n 's/^healthcheck-status=//p'
}
check "the healthcheck passes on the running instance" test "$(healthcheck_status none)" = 0
check "the healthcheck fails when iris qlist does not report running" test "$(healthcheck_status iris)" -gt 0
check "the healthcheck fails when the web server does not answer" test "$(healthcheck_status curl)" -gt 0
check "the healthcheck fails when the health answer says ready is false" test "$(healthcheck_status notready)" -gt 0

stack_out up "$KEY" smoke
if [ "$RC" -ne 0 ] && out_has 'exists' && [ "$(docker inspect -f '{{.State.Running}}' "$CID" 2>/dev/null)" = true ]; then
  PASSED=$((PASSED + 1)); echo "ok   a second up of the same name fails and leaves the project running"
else
  FAILED=$((FAILED + 1)); echo "FAIL second up (rc=$RC out=$OUT)"
fi

stack_out down "$NAME"
DOWN_RC=$RC
check "down exits 0" test "$DOWN_RC" -eq 0
check "nothing of $NAME is left after down" test "$(project_leftovers "$NAME")" -eq 0
check "the pinned image survives down" docker image inspect "$IMAGE"
image_absent() { ! docker image inspect "$1" >/dev/null 2>&1; }
check "the built image of $NAME is gone after down" image_absent "$NAME-iris"

# --- Down removes a built image that has no container ------------------------
ONLY=ocr-$KEY-imageonly
OCURUSH_WEB_PORT= docker compose -f "$REPO/docker-compose.yml" -p "$ONLY" build >/dev/null 2>&1
check "a compose build leaves the image $ONLY-iris" docker image inspect "$ONLY-iris"
stack_out down "$ONLY"
check "down after a build with no container exits 0" test "$RC" -eq 0
check "down removes the built image when there is no container" image_absent "$ONLY-iris"
check "the pinned image survives that down" docker image inspect "$IMAGE"

# --- The two-project cap ----------------------------------------------------
# One stand-in runs and one is only created: the cap counts any container state.
docker run -d --name ocr-1-1-captest-a-fake --label "$LABEL=ocr-1-1-captest-a" --entrypoint sleep "$IMAGE" 600 >/dev/null
docker create --name ocr-1-1-captest-b-fake --label "$LABEL=ocr-1-1-captest-b" --entrypoint sleep "$IMAGE" 600 >/dev/null
stack_out up "$KEY" third
if [ "$RC" -ne 0 ] && out_has 'limit is 2' && [ "$(project_leftovers "ocr-$KEY-third")" -eq 0 ]; then
  PASSED=$((PASSED + 1)); echo "ok   a third project is refused and nothing is started"
else
  FAILED=$((FAILED + 1)); echo "FAIL third stack (rc=$RC out=$OUT)"
fi
docker rm -f ocr-1-1-captest-a-fake ocr-1-1-captest-b-fake >/dev/null 2>&1
check "the stand-in containers are gone" test "$(ocr_project_count)" -eq 0

# --- A failing up removes what it started ----------------------------------
OCR_STACK_READY_TIMEOUT=1 stack_out up "$KEY" failcase
if [ "$RC" -ne 0 ] && out_has 'removing ocr-1-1-stacktest-failcase'; then
  PASSED=$((PASSED + 1)); echo "ok   an up that is not healthy in time fails and removes its project"
else
  FAILED=$((FAILED + 1)); echo "FAIL failing up (rc=$RC out=$OUT)"
fi
check "no container, network or volume of the failed project is left" test "$(project_leftovers "ocr-$KEY-failcase")" -eq 0
check "no built image of the failed project is left" image_absent "ocr-$KEY-failcase-iris"

# --- The build is bounded ----------------------------------------------------
# A fresh install stamp makes the install step run, so a 1 second bound is passed.
OCURUSH_INSTALL_STAMP="bound-$$-$RANDOM" OCR_STACK_BUILD_TIMEOUT=1 stack_out up "$KEY" buildbound
if [ "$RC" -ne 0 ] && out_has 'passed its time limit'; then
  PASSED=$((PASSED + 1)); echo "ok   a build that passes OCR_STACK_BUILD_TIMEOUT fails and says so"
else
  FAILED=$((FAILED + 1)); echo "FAIL build bound (rc=$RC out=$OUT)"
fi
check "no built image of the bounded project is left" image_absent "ocr-$KEY-buildbound-iris"
check "the pinned image survives the bounded build" docker image inspect "$IMAGE"
# DW-23: the install step takes about 30 s, so a build that kept running after the kill would tag
# its image within a minute. Wait for it (60 s) and look again.
SETTLED=1
for _ in $(seq 20); do
  sleep 3
  if ! image_absent "ocr-$KEY-buildbound-iris"; then SETTLED=0; break; fi
done
check "no image of the bounded project appears in the 60 s after the kill" test "$SETTLED" -eq 1

finish
