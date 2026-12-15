#!/usr/bin/env bash
# ci/unit-test.sh behaviors (DW-74), run against a stub docker that answers the two
# calls the script makes to an existing stack (the liveness check and the IRIS
# session), so no instance and no real docker are needed. The stub records every call
# it gets and prints the session output the test sets up, so the checks cover what the
# script sends to the session and what it prints and exits with:
#   OCR_UNIT_CLASSES: one RunTest("Test:OcuRush.Test.<class>") per class, in the order
#     given, never the whole-suite RunTest, and a declared count that is the Test*
#     methods of those files; a name that is not a test file is refused before any
#     docker call;
#   OCR_UNIT_STACK: a name that is not an ocr-* project is refused before any docker
#     call, a stack that is not running is refused, and a stack given this way is
#     neither started nor removed (no docker "up" or "down"); without it, a refusal
#     before the stack is started removes no stack;
#   a red run prints the text of each failure as a FAIL line (collected by a second
#     session that gets the run's mark) and exits 1; a short run (fewer methods ran than
#     declared) does the same; a second session that gives no FAIL line, and a session
#     output with no MARK line, each say so on stderr; a session that cannot start exits 1.
# Needs: bash, grep. No Docker.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

SCRATCH=$(mktemp -d) || exit 1
cleanup() { rm -rf "$SCRATCH"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir -p "$SCRATCH/bin" "$SCRATCH/elsewhere"

# The stub docker: logs its arguments; "exec -T iris true" answers with $SHIM_UP; an IRIS
# session reads its commands, and answers the failure listing when they hold the second
# session's "Set mark=" line and the run's output otherwise, exiting $SHIM_RC.
cat >"$SCRATCH/bin/docker" <<'EOF'
#!/usr/bin/env bash
echo "docker $*" >>"$SHIM_DIR/calls.log"
case "$*" in
  *" exec -T iris true"*) exit "${SHIM_UP:-0}" ;;
  *"iris session IRIS"*)
    commands=$(cat)
    if grep -q '^Set mark=' <<<"$commands"; then
      printf '%s\n' "$commands" >"$SHIM_DIR/session2.in"
      cat "$SHIM_DIR/fails.out"
    else
      printf '%s\n' "$commands" >"$SHIM_DIR/session1.in"
      cat "$SHIM_DIR/run.out"
    fi
    exit "${SHIM_RC:-0}"
    ;;
esac
exit 0
EOF
chmod +x "$SCRATCH/bin/docker"

# declared <class...>: the Test* methods those test files declare themselves.
declared() {
  local c n=0
  for c in "$@"; do
    n=$((n + $(grep -c -E '^Method Test[A-Za-z0-9]*\(' "$REPO/src/OcuRush/Test/$c.cls")))
  done
  echo "$n"
}
# inherited <class...>: the Test* methods those classes inherit: for each that extends a class of src/OcuRush/Test, the
# methods that class declares (one level, which is all the test files use; none of them declares an inherited method again).
inherited() {
  local c p n=0
  for c in "$@"; do
    p=$(sed -n -E 's/^Class OcuRush\.Test\.[A-Za-z0-9]+ Extends OcuRush\.Test\.([A-Za-z0-9]+)( .*)?$/\1/p' "$REPO/src/OcuRush/Test/$c.cls")
    if [ -n "$p" ] && [ -f "$REPO/src/OcuRush/Test/$p.cls" ]; then n=$((n + $(declared "$p"))); fi
  done
  echo "$n"
}
# run_lines <mark> <class...>: the session output of a run of those classes in which every
# declared method passes (class lines have 4 leading spaces, method lines 6).
run_lines() {
  local mark=$1 c m
  shift
  echo "MARK=$mark"
  for c in "$@"; do
    echo "    OcuRush.Test.$c begins ..."
    while read -r m; do echo "      $m passed"; done < <(grep -E '^Method Test[A-Za-z0-9]*\(' "$REPO/src/OcuRush/Test/$c.cls" | sed -E 's/^Method (Test[A-Za-z0-9]*)\(.*/\1/')
    echo "    OcuRush.Test.$c passed"
  done
}

# unit <env assignments...>: runs ci/unit-test.sh from outside the repository with the stub
# first on the PATH; output (stdout and stderr) in $OUT, status in $RC, the stub's record
# in $SCRATCH/calls.log and the sessions' commands in $SCRATCH/session1.in and session2.in.
unit() {
  rm -f "$SCRATCH/calls.log" "$SCRATCH/session1.in" "$SCRATCH/session2.in"
  : >"$SCRATCH/calls.log"
  OUT=$(cd "$SCRATCH/elsewhere" && env SHIM_DIR="$SCRATCH" PATH="$SCRATCH/bin:$PATH" OCR_UNIT_STACK=ocr-9-9-shim "$@" bash "$REPO/ci/unit-test.sh" 2>&1)
  RC=$?
}
no_docker_call() { [ ! -s "$SCRATCH/calls.log" ]; }

# --- a green batch -------------------------------------------------------------
green_batch_runs_each_class_in_the_given_order() {
  run_lines 7 Reset WorldLock >"$SCRATCH/run.out"
  : >"$SCRATCH/fails.out"
  local n
  n=$(declared Reset WorldLock)
  unit OCR_UNIT_CLASSES='Reset WorldLock'
  [ "$RC" -eq 0 ] || { echo "rc=$RC $OUT"; return 1; }
  out_has "^unit: $n passed, 0 failed, $n declared$" || { echo "$OUT"; return 1; }
  [ "$(grep -c '^Do ##class(%UnitTest.Manager).RunTest(' "$SCRATCH/session1.in")" -eq 2 ] || return 1
  [ "$(grep '^Do ##class(%UnitTest.Manager).RunTest(' "$SCRATCH/session1.in" | sed -E 's/.*"Test:([A-Za-z.]+)".*/\1/' | paste -sd, -)" = "OcuRush.Test.Reset,OcuRush.Test.WorldLock" ]
}
check "OCR_UNIT_CLASSES runs one RunTest per class in the order given and counts only those files' methods" green_batch_runs_each_class_in_the_given_order

stack_is_neither_started_nor_removed() {
  run_lines 7 WorldLock >"$SCRATCH/run.out"
  : >"$SCRATCH/fails.out"
  unit OCR_UNIT_CLASSES='WorldLock'
  [ "$RC" -eq 0 ] || { echo "rc=$RC $OUT"; return 1; }
  ! grep -qE ' (up|down|rm|stop)( |$)' "$SCRATCH/calls.log" || { cat "$SCRATCH/calls.log"; return 1; }
  grep -q ' exec -T iris true' "$SCRATCH/calls.log" && grep -q -- '-p ocr-9-9-shim ' "$SCRATCH/calls.log"
}
check "a stack named by OCR_UNIT_STACK is used as given: no up, no down, no other docker call than the liveness check and the session" stack_is_neither_started_nor_removed

whole_suite_runs_one_run_test() {
  local all=() f
  for f in "$REPO"/src/OcuRush/Test/*.cls; do all+=("$(basename "$f" .cls)"); done
  run_lines 7 WorldLock >"$SCRATCH/run.out"
  : >"$SCRATCH/fails.out"
  unit
  # the stub's output holds one class only, so this is a short run against every file's count
  [ "$RC" -eq 1 ] || { echo "rc=$RC $OUT"; return 1; }
  [ "$(grep -c '^Do ##class(%UnitTest.Manager).RunTest(' "$SCRATCH/session1.in")" -eq 1 ] \
    && grep -q '^Do ##class(%UnitTest.Manager).RunTest("Test","/noload/nodelete/run")$' "$SCRATCH/session1.in" \
    && out_has "^unit: [0-9]+ passed, 0 failed, $(( $(declared "${all[@]}") + $(inherited "${all[@]}") )) declared$"
}
check "without OCR_UNIT_CLASSES the whole suite runs in one RunTest and every test file counts, with the Test* methods its class inherits" whole_suite_runs_one_run_test

# GingerbreadWeekContent runs its own Test* methods and those of RushWeekContent, which it extends; GingerbreadWeek
# cannot start (a failed class line and no method line), so the run is short by GingerbreadWeek's methods.
inherited_methods_keep_a_class_that_cannot_start_short() {
  local m
  {
    echo "MARK=7"
    echo "    OcuRush.Test.GingerbreadWeekContent begins ..."
    while read -r m; do echo "      $m passed"; done < <(cat "$REPO/src/OcuRush/Test/GingerbreadWeekContent.cls" "$REPO/src/OcuRush/Test/RushWeekContent.cls" | grep -E '^Method Test[A-Za-z0-9]*\(' | sed -E 's/^Method (Test[A-Za-z0-9]*)\(.*/\1/' | sort -u)
    echo "    OcuRush.Test.GingerbreadWeekContent passed"
    echo "    OcuRush.Test.GingerbreadWeek failed"
  } >"$SCRATCH/run.out"
  printf '%s\n' 'FAIL OcuRush.Test.GingerbreadWeek: the case could not start' >"$SCRATCH/fails.out"
  unit OCR_UNIT_CLASSES='GingerbreadWeekContent GingerbreadWeek'
  [ "$RC" -eq 1 ] || { echo "rc=$RC $OUT"; return 1; }
  [ "$(inherited GingerbreadWeekContent)" -gt 0 ] \
    && out_has "^unit: $(declared GingerbreadWeekContent RushWeekContent) passed, 0 failed, $(declared GingerbreadWeekContent RushWeekContent GingerbreadWeek) declared$" \
    && out_has "unit-test: only $(declared GingerbreadWeekContent RushWeekContent) of $(declared GingerbreadWeekContent RushWeekContent GingerbreadWeek) declared Test\* methods ran"
}
check "a class's inherited Test* methods are declared, so a class that cannot start beside it still makes a short run" inherited_methods_keep_a_class_that_cannot_start_short

# --- a red run -----------------------------------------------------------------
red_run_prints_each_failure() {
  run_lines 7 WorldLock | awk '!done && /^      Test[A-Za-z0-9]* passed$/ { sub(/ passed$/, " failed"); done = 1 } { print }' >"$SCRATCH/run.out"
  # the failure listing: two failures, one repeated by the three queries, and a noise line
  printf '%s\n' 'SC>' 'FAIL OcuRush.Test.WorldLock.TestA: AssertTrue dw74 probe' 'FAIL OcuRush.Test.WorldLock.TestA: AssertTrue dw74 probe' 'FAIL OcuRush.Test.WorldLock.TestB: <DIVIDE> in x' 'not a failure line' >"$SCRATCH/fails.out"
  unit OCR_UNIT_CLASSES='WorldLock'
  [ "$RC" -eq 1 ] || { echo "rc=$RC $OUT"; return 1; }
  out_has '^unit: [0-9]+ passed, 1 failed, [0-9]+ declared$' || { echo "$OUT"; return 1; }
  [ "$(grep -c '^FAIL ' <<<"$OUT")" -eq 2 ] \
    && out_has '^FAIL OcuRush.Test.WorldLock.TestA: AssertTrue dw74 probe$' \
    && out_has '^FAIL OcuRush.Test.WorldLock.TestB: <DIVIDE> in x$' \
    && ! out_has 'not a failure line' \
    && grep -q '^Set mark=7$' "$SCRATCH/session2.in" \
    && grep -q 'FROM %UnitTest_Result.TestAssert WHERE Status = 0' "$SCRATCH/session2.in" \
    && grep -q 'FROM %UnitTest_Result.TestMethod WHERE ErrorDescription IS NOT NULL' "$SCRATCH/session2.in"
}
check "a red run prints each failure once as a FAIL line from a second session that gets the run's mark, and exits 1" red_run_prints_each_failure

short_run_prints_failures_and_says_so() {
  run_lines 7 WorldLock | awk '!done && /^      Test[A-Za-z0-9]* passed$/ { done = 1; next } { print }' >"$SCRATCH/run.out"
  printf '%s\n' 'FAIL OcuRush.Test.WorldLock: the case could not start' >"$SCRATCH/fails.out"
  unit OCR_UNIT_CLASSES='WorldLock'
  [ "$RC" -eq 1 ] || { echo "rc=$RC $OUT"; return 1; }
  out_has '^FAIL OcuRush.Test.WorldLock: the case could not start$' \
    && out_has "unit-test: only [0-9]+ of $(declared WorldLock) declared Test\* methods ran"
}
check "a short run (fewer methods ran than declared) prints the failures, says how many ran, and exits 1" short_run_prints_failures_and_says_so

empty_failure_listing_is_said() {
  run_lines 7 WorldLock | awk '!done && /^      Test[A-Za-z0-9]* passed$/ { sub(/ passed$/, " failed"); done = 1 } { print }' >"$SCRATCH/run.out"
  printf '%s\n' 'SC>' 'an SQL error line' >"$SCRATCH/fails.out"
  unit OCR_UNIT_CLASSES='WorldLock'
  [ "$RC" -eq 1 ] && [ "$(grep -c '^FAIL ' <<<"$OUT")" -eq 0 ] \
    && out_has '^unit-test: the second session gave no failure text for the run after MARK=7$' \
    && [ -e "$SCRATCH/session2.in" ]
}
check "a red run whose second session gives no FAIL line says so on stderr and exits 1" empty_failure_listing_is_said

missing_mark_is_said() {
  { echo "    OcuRush.Test.WorldLock failed"; echo "      TestA failed"; } >"$SCRATCH/run.out"
  : >"$SCRATCH/fails.out"
  unit OCR_UNIT_CLASSES='WorldLock'
  [ "$RC" -eq 1 ] && out_has 'unit-test: no MARK line in the session output' && [ ! -e "$SCRATCH/session2.in" ]
}
check "a red run whose session output has no MARK line says so and exits 1 without a second session" missing_mark_is_said

session_that_cannot_start() {
  : >"$SCRATCH/run.out"
  : >"$SCRATCH/fails.out"
  unit OCR_UNIT_CLASSES='WorldLock' SHIM_RC=3
  [ "$RC" -eq 1 ] && out_has 'unit-test: the test run could not start \(exit 3\)'
}
check "a session that exits non-zero is reported as a run that could not start, and exits 1" session_that_cannot_start

# --- refusals before any docker call ---------------------------------------------
refuses_a_class_that_is_no_test_file() {
  unit OCR_UNIT_CLASSES='WorldLock Nosuch'
  [ "$RC" -eq 1 ] && out_has "OCR_UNIT_CLASSES names 'Nosuch', which is not a file src/OcuRush/Test/Nosuch.cls" && no_docker_call
}
check "OCR_UNIT_CLASSES naming a class that has no test file is refused before any docker call" refuses_a_class_that_is_no_test_file

refusal_without_a_named_stack_removes_nothing() {
  unit OCR_UNIT_STACK= OCR_UNIT_CLASSES='Nosuch'
  [ "$RC" -eq 1 ] && out_has "OCR_UNIT_CLASSES names 'Nosuch'" && no_docker_call
}
check "without OCR_UNIT_STACK, a refusal before the stack is started calls no docker and removes no stack (ocr-<key>-unit may be another run's)" refusal_without_a_named_stack_removes_nothing

refuses_a_class_name_that_is_a_path() {
  unit OCR_UNIT_CLASSES='../Test/WorldLock'
  [ "$RC" -eq 1 ] && out_has "OCR_UNIT_CLASSES names '../Test/WorldLock'" && no_docker_call
}
check "OCR_UNIT_CLASSES naming a path is refused before any docker call" refuses_a_class_name_that_is_a_path

refuses_a_stack_that_is_no_ocr_project() {
  unit OCR_UNIT_CLASSES='WorldLock' OCR_UNIT_STACK='c50-rush-a'
  [ "$RC" -eq 1 ] && out_has "OCR_UNIT_STACK 'c50-rush-a' is not an ocr-<story-key>-<purpose> project name" && no_docker_call
}
check "OCR_UNIT_STACK naming something other than an ocr-* project (the dev slot, say) is refused before any docker call" refuses_a_stack_that_is_no_ocr_project

refuses_a_stack_that_is_not_running() {
  unit OCR_UNIT_CLASSES='WorldLock' SHIM_UP=1
  [ "$RC" -eq 1 ] && out_has 'unit-test: the stack ocr-9-9-shim is not running' && [ ! -e "$SCRATCH/session1.in" ] \
    && ! grep -qE ' (up|down)( |$)' "$SCRATCH/calls.log"
}
check "an OCR_UNIT_STACK that is not running is refused, with no session and no start or removal" refuses_a_stack_that_is_not_running

finish
