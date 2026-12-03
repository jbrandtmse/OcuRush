# Shared helpers for tests/ci/*.test.sh: source this file, call check (and out_has
# on a captured $OUT), end with finish. Needs bash.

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

# out_has <regex>: true when $OUT matches the extended regular expression.
out_has() { grep -q -E -- "$1" <<<"$OUT"; }

# finish: print the totals and exit non-zero if anything failed or nothing ran.
finish() {
  echo "$PASSED passed, $FAILED failed"
  [ "$FAILED" -eq 0 ] && [ "$PASSED" -gt 0 ]
  exit $?
}

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
