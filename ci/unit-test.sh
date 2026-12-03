#!/usr/bin/env bash
# Runs every OcuRush.Test.* class that is compiled into the built image, on a throwaway
# stack (ocr-<OCR_STORY_KEY|gate>-unit, from ci/stack.sh), through %UnitTest.Manager in
# the SC namespace. Prints one line per class and a total; exits non-zero when a test
# failed, when no test ran, or when fewer Test* methods ran than src/OcuRush/Test/*.cls
# declares. The stack is removed on exit, also on failure.
# Needs: docker with the compose plugin, bash.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
STACK="$REPO/ci/stack.sh"
KEY=${OCR_STORY_KEY:-gate}
NAME=ocr-$KEY-unit

cleanup() {
  local rc=$?
  trap - EXIT INT TERM
  bash "$STACK" down "$NAME" >&2 || rc=1
  exit "$rc"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

declared=$(cat "$REPO"/src/OcuRush/Test/*.cls | grep -c -E '^Method Test[A-Za-z0-9]*\(')
if [ "$declared" -eq 0 ]; then
  echo "unit-test: no Test* method is declared in src/OcuRush/Test/*.cls" >&2
  exit 1
fi

bash "$STACK" up "$KEY" unit || exit 1

out=$(printf '%s\n' \
  'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' \
  'Do ##class(%UnitTest.Manager).RunTest("Test","/noload/nodelete/run")' \
  'Halt' \
  | docker compose -f "$REPO/docker-compose.yml" -p "$NAME" exec -T iris iris session IRIS -U SC 2>&1)
rc=$?
if [ "$rc" -ne 0 ]; then
  printf '%s\n' "$out" >&2
  echo "unit-test: the test run could not start (exit $rc)" >&2
  exit 1
fi

# Class lines have 4 leading spaces, method lines 6.
classes=$(printf '%s\n' "$out" | grep -E '^    OcuRush\.Test\.[A-Za-z0-9.]+ (passed|failed)$')
methods=$(printf '%s\n' "$out" | grep -E '^      Test[A-Za-z0-9]+ (passed|failed)$')
passed=$(printf '%s\n' "$methods" | grep -c ' passed$')
failed=$(printf '%s\n' "$methods" | grep -c ' failed$')

printf '%s\n' "$classes" | sed 's/^ *//'
if [ "$failed" -gt 0 ]; then
  printf '%s\n' "$out" | grep -E '\(failed\)|failed$' | sed 's/^/  | /'
fi
echo "unit: $passed passed, $failed failed, $declared declared"

if [ "$failed" -gt 0 ]; then exit 1; fi
if [ "$((passed + failed))" -lt "$declared" ]; then
  printf '%s\n' "$out" | grep -E 'LogStateStatus|OnBeforeAllTests' | sed 's/^/  | /' >&2
  echo "unit-test: only $((passed + failed)) of $declared declared Test* methods ran" >&2
  exit 1
fi
exit 0
