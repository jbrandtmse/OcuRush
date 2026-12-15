#!/usr/bin/env bash
# Runs OcuRush.Test.* classes that are compiled into the built image, on a throwaway
# stack (ocr-<OCR_STORY_KEY|gate>-unit, from ci/stack.sh), through %UnitTest.Manager in
# the SC namespace. Prints one line per class and a total; exits non-zero when a test
# failed, when no test ran, or when fewer Test* methods ran than the test files declare.
# After a red or short run, a second session prints each failure as
#   FAIL <class>.<method>: <action> <description>
# (a failed assertion, or the error of a method; a case that could not start prints
# FAIL <class>: ...), so the text of a failure is not lost with the stack. The stack the
# script started is removed on exit, also on failure; a stack it did not start (one that
# OCR_UNIT_STACK names, or one it was refused before starting) is never removed.
#
# Environment:
#   OCR_STORY_KEY     the story key of the stack's name (default gate).
#   OCR_UNIT_CLASSES  optional: short class names separated by spaces, for example
#                     "Advance Gateway". Each runs as OcuRush.Test.<name>, in the order
#                     given, in one session; the declared count is then the Test* methods
#                     those classes run, their own and those they inherit from a class of
#                     src/OcuRush/Test. Without it every class runs and every file counts.
#   OCR_UNIT_STACK    optional: the name of an ocr-* compose project that is already up
#                     (for example ocr-2-4d-f1). The script runs on it and neither starts
#                     nor removes it, so batches of classes can share one stack. Batches
#                     on one stack run one at a time: a run lists the failures of every
#                     test instance made on the stack after its MARK line.
# Needs: docker with the compose plugin, bash.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
STACK="$REPO/ci/stack.sh"
KEY=${OCR_STORY_KEY:-gate}
CLASSES=${OCR_UNIT_CLASSES:-}
EXTERNAL=${OCR_UNIT_STACK:-}
NAME=ocr-$KEY-unit
if [ -n "$EXTERNAL" ]; then
  if ! printf '%s\n' "$EXTERNAL" | grep -qE '^ocr-[a-z0-9][a-z0-9-]*-[a-z0-9][a-z0-9-]*$'; then
    echo "unit-test: OCR_UNIT_STACK '$EXTERNAL' is not an ocr-<story-key>-<purpose> project name" >&2
    exit 1
  fi
  NAME=$EXTERNAL
fi

STARTED=0
cleanup() {
  local rc=$?
  trap - EXIT INT TERM
  if [ "$STARTED" -eq 1 ]; then
    bash "$STACK" down "$NAME" >&2 || rc=1
  fi
  exit "$rc"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# The Test* methods the run is expected to run, and the files they are declared in.
if [ -n "$CLASSES" ]; then
  files=()
  for c in $CLASSES; do
    if ! printf '%s\n' "$c" | grep -qE '^[A-Za-z][A-Za-z0-9]*$' || [ ! -f "$REPO/src/OcuRush/Test/$c.cls" ]; then
      echo "unit-test: OCR_UNIT_CLASSES names '$c', which is not a file src/OcuRush/Test/$c.cls" >&2
      exit 1
    fi
    files+=("$REPO/src/OcuRush/Test/$c.cls")
  done
else
  files=("$REPO"/src/OcuRush/Test/*.cls)
fi
# test_methods <file>: the names of the Test* methods the class of <file> runs: those it declares and, when it extends
# a class of src/OcuRush/Test, those that class runs.
test_methods() {
  local parent
  {
    grep -E '^Method Test[A-Za-z0-9]*\(' "$1" | sed -E 's/^Method (Test[A-Za-z0-9]*)\(.*/\1/'
    parent=$(sed -n -E 's/^Class OcuRush\.Test\.[A-Za-z0-9]+ Extends OcuRush\.Test\.([A-Za-z0-9]+)( .*)?$/\1/p' "$1")
    if [ -n "$parent" ] && [ -f "$REPO/src/OcuRush/Test/$parent.cls" ]; then test_methods "$REPO/src/OcuRush/Test/$parent.cls"; fi
  } | sort -u
}
declared=0
for f in "${files[@]}"; do
  declared=$((declared + $(test_methods "$f" | grep -c .)))
done
if [ "$declared" -eq 0 ]; then
  echo "unit-test: no Test* method is declared in the test files to run" >&2
  exit 1
fi

if [ -z "$EXTERNAL" ]; then
  bash "$STACK" up "$KEY" unit || exit 1
  STARTED=1
elif ! docker compose -f "$REPO/docker-compose.yml" -p "$NAME" exec -T iris true >/dev/null 2>&1; then
  echo "unit-test: the stack $NAME is not running" >&2
  exit 1
fi

iris_session() {
  docker compose -f "$REPO/docker-compose.yml" -p "$NAME" exec -T iris iris session IRIS -U SC 2>&1
}

commands=('Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Write "MARK=",+$Order(^UnitTest.Result(""),-1),!')
if [ -n "$CLASSES" ]; then
  for c in $CLASSES; do
    commands+=("Do ##class(%UnitTest.Manager).RunTest(\"Test:OcuRush.Test.$c\",\"/noload/nodelete/run\")")
  done
else
  commands+=('Do ##class(%UnitTest.Manager).RunTest("Test","/noload/nodelete/run")')
fi
commands+=('Halt')
out=$(printf '%s\n' "${commands[@]}" | iris_session)
rc=$?
if [ "$rc" -ne 0 ]; then
  printf '%s\n' "$out" >&2
  echo "unit-test: the test run could not start (exit $rc)" >&2
  exit 1
fi

# Prints each failure of the instances the run made (those after the MARK line), and says
# so on stderr when the second session gives no failure text.
print_failures() {
  local mark fails
  mark=$(printf '%s\n' "$out" | grep -oE 'MARK=[0-9]+' | head -1 | cut -d= -f2)
  if [ -z "$mark" ]; then
    echo "unit-test: no MARK line in the session output, so the text of the failures was not collected" >&2
    return 0
  fi
  fails=$(printf '%s\n' \
    'Set mark='"$mark" \
    'Set sql(1)="SELECT TestMethod->TestCase->Name, TestMethod->Name, Action, Description FROM %UnitTest_Result.TestAssert WHERE Status = 0 AND TestMethod->TestCase->TestSuite->TestInstance > ?"' \
    'Set sql(2)="SELECT TestCase->Name, Name, ErrorAction, ErrorDescription FROM %UnitTest_Result.TestMethod WHERE ErrorDescription IS NOT NULL AND ErrorDescription NOT LIKE '"'There are failed%'"' AND TestCase->TestSuite->TestInstance > ?"' \
    'Set sql(3)="SELECT Name, Name, ErrorAction, ErrorDescription FROM %UnitTest_Result.TestCase WHERE ErrorDescription IS NOT NULL AND ErrorDescription NOT LIKE '"'There are failed%'"' AND TestSuite->TestInstance > ?"' \
    'For i=1:1:3 { Set rs=##class(%SQL.Statement).%ExecDirect(,sql(i),mark) While rs.%Next() { Set t=rs.%GetData(1)_$Select(i=3:"",1:"."_rs.%GetData(2))_": "_$ZStrip(rs.%GetData(3)_" "_rs.%GetData(4),"<>W") Write "FAIL ",$Translate(t,$Char(13,10),"  "),! } }' \
    'Halt' \
    | iris_session | grep -E '^FAIL ' | sort -u)
  if [ -z "$fails" ]; then
    echo "unit-test: the second session gave no failure text for the run after MARK=$mark" >&2
    return 0
  fi
  printf '%s\n' "$fails"
}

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

if [ "$failed" -gt 0 ]; then
  print_failures
  exit 1
fi
if [ "$((passed + failed))" -lt "$declared" ]; then
  printf '%s\n' "$out" | grep -E 'LogStateStatus|OnBeforeAllTests' | sed 's/^/  | /' >&2
  print_failures
  echo "unit-test: only $((passed + failed)) of $declared declared Test* methods ran" >&2
  exit 1
fi
exit 0
