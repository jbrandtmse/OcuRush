#!/usr/bin/env bash
# Live checks of every ci/stack.sh behavior against real Docker: refusal of bad
# and foreign names (with a stub docker that must never be called), down of a
# project that does not exist, a full up with the instance answering HTTP on
# the printed 127.0.0.1 port, a second up of the same name, removal by down,
# the two-project cap (two stand-in containers labeled as ocr projects), and
# the removal of a project whose up fails (OCR_STACK_READY_TIMEOUT=1).
# Needs: docker with the compose plugin, curl, jq, and no other ocr-* project.
# Starts only projects named ocr-1-1-stacktest-<purpose> and containers named
# ocr-1-1-captest-<a|b>-fake; removes them on exit.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
STACK="$REPO/ci/stack.sh"
KEY=1-1-stacktest
IMAGE=$(docker compose -f "$REPO/docker-compose.yml" config --format json | jq -r '.services.iris.image')
LABEL=com.docker.compose.project

# stack_out <args...>: run stack.sh, keep stdout and stderr in $OUT, status in $RC.
stack_out() {
  OUT=$(bash "$STACK" "$@" 2>&1)
  RC=$?
}
out_has() { grep -q -E -- "$1" <<<"$OUT"; }
project_leftovers() {
  { docker ps -a -q --filter "label=$LABEL=$1"
    docker network ls -q --filter "label=$LABEL=$1"
    docker volume ls -q --filter "label=$LABEL=$1"; } | grep -c .
}
ocr_project_count() {
  docker ps -a --filter "label=$LABEL" --format "{{.Label \"$LABEL\"}}" | grep '^ocr-' | sort -u | grep -c .
}

if [ "$(ocr_project_count)" != 0 ]; then
  echo "FAIL precondition: an ocr-* project already exists; remove it first"
  exit 1
fi

# Armed only after the precondition, so a refused run never removes another run's stack.
STUB_DIR=$(mktemp -d)
cleanup() {
  local p
  for p in smoke failcase third; do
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
  OUT=$(PATH="$STUB_DIR:$PATH" bash "$STACK" "$@" 2>&1)
  RC=$?
}
refused() {
  # refused <description> <args...>: non-zero exit, usage, the ocr- rule or the timeout rule named, docker never called.
  local what=$1
  shift
  stub_stack "$@"
  if [ "$RC" -ne 0 ] && out_has 'usage|ocr-|OCR_STACK_READY_TIMEOUT' && [ ! -s "$STUB_LOG" ]; then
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
NAME=ocr-$KEY-smoke
stack_out up "$KEY" smoke
UP_RC=$RC UP_OUT=$OUT
PORT=$(printf '%s\n' "$UP_OUT" | sed -n 's/^web=127\.0\.0\.1:\([0-9][0-9]*\)$/\1/p')
if [ "$UP_RC" -eq 0 ] && printf '%s\n' "$UP_OUT" | grep -q "^project=$NAME\$" && [ -n "$PORT" ]; then
  PASSED=$((PASSED + 1)); echo "ok   up prints project=$NAME and web=127.0.0.1:<port>"
else
  FAILED=$((FAILED + 1)); echo "FAIL up (rc=$UP_RC out=$UP_OUT)"
fi

CID=$(docker ps -a -q --filter "label=$LABEL=$NAME")
loopback_only() {
  docker inspect "$CID" | jq -e '
    [.[0].NetworkSettings.Ports | to_entries[] | .value // [] | .[]] as $b
    | ($b | length) > 0 and ($b | all(.HostIp == "127.0.0.1"))'
}
check "the project's container publishes only on 127.0.0.1" loopback_only

http_status=$(curl -s -o /dev/null -w '%{http_code}' --max-time 20 "http://127.0.0.1:${PORT:-0}/csp/sys/UtilHome.csp")
check "the instance answers HTTP on the printed port (got $http_status)" test "$http_status" -ge 100 -a "$http_status" -le 599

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

# --- The two-project cap ----------------------------------------------------
docker run -d --name ocr-1-1-captest-a-fake --label "$LABEL=ocr-1-1-captest-a" --entrypoint sleep "$IMAGE" 600 >/dev/null
docker run -d --name ocr-1-1-captest-b-fake --label "$LABEL=ocr-1-1-captest-b" --entrypoint sleep "$IMAGE" 600 >/dev/null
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

finish
