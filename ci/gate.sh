#!/usr/bin/env bash
# The local gate: runs the listed suites, prints one PASS or FAIL line per suite
# and a total, and exits non-zero if any suite fails or a named suite is unknown.
#
#   ci/gate.sh             run every suite, in order
#   ci/gate.sh <suite>...  run only the named suites
#
# Suites:
#   shell    every tests/ci/*.test.sh, in name order, each in its own process
#   unit     ci/unit-test.sh: the OcuRush.Test.* classes on a throwaway stack
#   install  ci/install-test.sh: the README's install command on a throwaway stack
#
# A story that adds a gating suite appends it to SUITES and defines suite_<name>.
# Needs: bash, git, jq, curl and docker with the compose plugin.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
SUITES="shell unit install"

suite_shell() {
  local rc=0 f found=0
  for f in "$REPO"/tests/ci/*.test.sh; do
    [ -e "$f" ] || continue
    found=1
    echo "== bash ${f#"$REPO"/}"
    bash "$f" || rc=1
  done
  if [ "$found" -eq 0 ]; then
    echo "gate.sh: no tests/ci/*.test.sh found" >&2
    return 1
  fi
  return "$rc"
}

suite_unit() { bash "$REPO/ci/unit-test.sh"; }

suite_install() { bash "$REPO/ci/install-test.sh"; }

list_suites() { echo "suites: $SUITES" >&2; }

is_suite() {
  local s
  for s in $SUITES; do [ "$s" = "$1" ] && return 0; done
  return 1
}

if [ $# -eq 0 ]; then
  set -- $SUITES
fi

for s in "$@"; do
  if ! is_suite "$s"; then
    echo "gate.sh: unknown suite '$s'" >&2
    list_suites
    exit 2
  fi
done

cd "$REPO" || exit 1
passed=0
failed=0
for s in "$@"; do
  if "suite_$s"; then
    echo "PASS $s"
    passed=$((passed + 1))
  else
    echo "FAIL $s"
    failed=$((failed + 1))
  fi
done
echo "gate: $passed passed, $failed failed"
[ "$failed" -eq 0 ]
