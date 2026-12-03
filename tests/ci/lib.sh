# Shared helpers for tests/ci/*.test.sh: source this file, call check/check_not,
# end with finish. Needs bash.

PASSED=0
FAILED=0

# check <description> <command...>: passes when the command exits 0; on failure
# the command's output is shown.
check() {
  local what=$1 out
  shift
  if out=$("$@" 2>&1); then
    PASSED=$((PASSED + 1))
    echo "ok   $what"
  else
    FAILED=$((FAILED + 1))
    echo "FAIL $what"
    [ -n "$out" ] && printf '%s\n' "$out" | sed 's/^/     | /'
  fi
}

# check_not <description> <command...>: passes when the command exits non-zero.
check_not() {
  local what=$1
  shift
  if "$@" >/dev/null 2>&1; then
    FAILED=$((FAILED + 1))
    echo "FAIL $what"
  else
    PASSED=$((PASSED + 1))
    echo "ok   $what"
  fi
}

# finish: print the totals and exit non-zero if anything failed or nothing ran.
finish() {
  echo "$PASSED passed, $FAILED failed"
  [ "$FAILED" -eq 0 ] && [ "$PASSED" -gt 0 ]
  exit $?
}

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
