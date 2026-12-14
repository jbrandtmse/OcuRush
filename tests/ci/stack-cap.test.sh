#!/usr/bin/env bash
# Checks of ci/stack.sh's CPU cap (OCR_STACK_CPUS) against a stand-in docker that is first on PATH and never
# starts anything: a stack whose `docker update --cpus` fails is removed and prints no project= or web= line
# (the failed update is the stand-in's), and a stack whose update works prints the cpus= line before project=
# and web= and is not removed. The stand-in answers like a docker that has no ocr-* project until the
# stack's `compose up`, and one container after it, and logs each call. No real docker call is made, so it
# needs no daemon and starts no container.
# Needs: bash.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
STACK="$REPO/ci/stack.sh"
DIR=$(mktemp -d) || exit 1
ELSEWHERE=$DIR/elsewhere
mkdir -p "$ELSEWHERE" || exit 1
trap 'rm -rf "$DIR"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

cat >"$DIR/docker" <<'STUB'
#!/bin/sh
# A stand-in docker: STUB_DIR holds its state (up) and its log (calls.log).
echo "$@" >>"$STUB_DIR/calls.log"
up() { [ -e "$STUB_DIR/up" ]; }
case $1 in
  info) exit 0 ;;
  ps)
    up || exit 0
    case " $* " in
      *" --format "*) echo "ocr-3-5-captest-$STUB_PURPOSE" ;;
      *) echo fakecid ;;
    esac
    exit 0 ;;
  network | volume) exit 0 ;;
  image) exit 1 ;;
  update) exit "${STUB_UPDATE_RC:-0}" ;;
  exec) echo "150000 100000"; exit 0 ;;
  compose)
    case $6 in
      up) : >"$STUB_DIR/up" ;;
      down) rm -f "$STUB_DIR/up" ;;
      port) echo "0.0.0.0:49321" ;;
      ps) echo fakecid ;;
    esac
    exit 0 ;;
esac
exit 0
STUB
chmod +x "$DIR/docker"

# run_up <purpose> <update-status>: ci/stack.sh up with OCR_STACK_CPUS=1.5 against the stand-in, output in $OUT, status in $RC.
run_up() {
  rm -f "$DIR/up" "$DIR/calls.log"
  : >"$DIR/calls.log"
  OUT=$(cd "$ELSEWHERE" && STUB_DIR=$DIR STUB_PURPOSE=$1 STUB_UPDATE_RC=$2 OCR_STACK_PROFILE= OCR_STACK_READY_TIMEOUT= OCR_STACK_BUILD_TIMEOUT= OCR_STACK_CPUS=1.5 PATH="$DIR:$PATH" bash "$STACK" up 3-5-captest "$1" 2>&1)
  RC=$?
}
# called <regex>: true when a call of the stand-in matches the regex; call_line <regex> prints the number of the first match.
called() { grep -qE -- "$1" "$DIR/calls.log"; }
call_line() { grep -nE -- "$1" "$DIR/calls.log" | head -1 | cut -d: -f1; }

# --- A failed update removes the stack ----------------------------------------
run_up refused 1
check "a failed docker update makes the up fail" test "$RC" -ne 0
check "the failure says docker refused the cap" out_has 'docker refused OCR_STACK_CPUS=1\.5'
check "the stack is removed, and the removal says so" out_has 'up failed; removing ocr-3-5-captest-refused'
check "the stand-in saw the update of the iris container with 1.5 CPUs" called '^update --cpus 1\.5 fakecid$'
check "and then the removal of the project" called 'compose .* -p ocr-3-5-captest-refused down -v'
check "the update came before the removal" test "$(call_line '^update ')" -lt "$(call_line ' down -v')"
check "no project= or web= line is printed" bash -c '! grep -qE "^(project|web)=" <<<"$1"' _ "$OUT"
check "no cpus= line is printed" bash -c '! grep -q "^cpus=" <<<"$1"' _ "$OUT"
check "the stand-in holds no container afterwards" test ! -e "$DIR/up"

# --- A working update caps and keeps the stack --------------------------------
run_up capped 0
check "an up whose update works exits 0" test "$RC" -eq 0
check "it prints the cpus= line, then project= and web=" bash -c '[ "$(grep -E "^(cpus|project|web)=" <<<"$1" | cut -d= -f1 | tr "\n" " ")" = "cpus project web " ]' _ "$OUT"
check "the cpus= line holds the cap and the cgroup quota" bash -c 'grep -qx "cpus=1.5 cpu.max=150000 100000" <<<"$1"' _ "$OUT"
check "the stack is not removed" bash -c '! grep -q "removing" <<<"$1"' _ "$OUT"
check "the stand-in saw no removal call" bash -c '! grep -qE " down( |$)" "$1"' _ "$DIR/calls.log"

finish
