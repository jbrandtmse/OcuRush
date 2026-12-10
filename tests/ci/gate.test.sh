#!/usr/bin/env bash
# ci/gate.sh behaviors, run on copies of gate.sh in scratch trees (so no real suite
# runs) and from a directory outside the repository. Each copy lists two suites,
# shell and two, so "every suite" and "only the named suite" differ: no arguments
# runs every listed suite and prints one result line each and a total; a named
# suite runs alone; an unknown name, alone or among known ones, runs nothing and
# lists the suites; a failing suite file, or none, fails the suite and the gate.
# Needs: bash, awk. No Docker.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

SCRATCH=$(mktemp -d) || exit 1
cleanup() { rm -rf "$SCRATCH"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir -p "$SCRATCH/elsewhere"

# make_tree <tree> <suite file body | none>: a scratch tree holding a copy of gate.sh
# whose suite list is replaced by "shell two" (suite two leaves the marker
# marker-two), and, unless none, one shell suite file with that body.
make_tree() {
  mkdir -p "$SCRATCH/$1/ci" "$SCRATCH/$1/tests/ci"
  awk '/^SUITES=/ {
         print "SUITES=\"shell two\""
         print "suite_two() { echo marker-two >>\"$REPO/ran.log\"; }"
         next
       }
       { print }' "$REPO/ci/gate.sh" >"$SCRATCH/$1/ci/gate.sh"
  cp "$REPO/ci/playthrough-report.sh" "$SCRATCH/$1/ci/"
  [ "$2" = none ] || printf '%s\n' "$2" >"$SCRATCH/$1/tests/ci/x.test.sh"
}
# The passing shell suite file leaves the marker marker-ran.
make_tree passing 'echo marker-ran >>"$(dirname "$0")/../../ran.log"; exit 0'
make_tree failing 'exit 1'
make_tree empty none
check "the scratch copies of gate.sh list the suites shell and two" \
  grep -q '^suite_two()' "$SCRATCH/passing/ci/gate.sh"

# gate <tree> <args...>: run that tree's gate.sh from outside it; output in $OUT,
# status in $RC, markers in $SCRATCH/<tree>/ran.log.
GATE_TREE=
gate() {
  GATE_TREE=$SCRATCH/$1
  shift
  : >"$GATE_TREE/ran.log"
  OUT=$(cd "$SCRATCH/elsewhere" && bash "$GATE_TREE/ci/gate.sh" "$@" 2>&1)
  RC=$?
}
ran() { grep -c "marker-$1" "$GATE_TREE/ran.log"; }
result_lines() { grep -c -E '^(PASS|FAIL) ' <<<"$OUT"; }

no_args_runs_every_suite() {
  gate passing
  [ "$RC" -eq 0 ] && out_has '^PASS shell$' && out_has '^PASS two$' \
    && out_has '^gate: 2 passed, 0 failed$' && [ "$(result_lines)" -eq 2 ] \
    && [ "$(ran ran)" -eq 1 ] && [ "$(ran two)" -eq 1 ]
}
check "gate.sh with no arguments runs every suite, prints one PASS line each and a total, exits 0" no_args_runs_every_suite

named_suite_runs_alone() {
  gate passing shell
  [ "$RC" -eq 0 ] && out_has '^PASS shell$' && out_has '^gate: 1 passed, 0 failed$' \
    && [ "$(result_lines)" -eq 1 ] && [ "$(ran ran)" -eq 1 ] && [ "$(ran two)" -eq 0 ]
}
check "gate.sh shell runs only the named suite" named_suite_runs_alone

other_named_suite_runs_alone() {
  gate passing two
  [ "$RC" -eq 0 ] && out_has '^PASS two$' && [ "$(result_lines)" -eq 1 ] \
    && [ "$(ran ran)" -eq 0 ] && [ "$(ran two)" -eq 1 ]
}
check "gate.sh two runs only the named suite" other_named_suite_runs_alone

unknown_suite_refused() {
  gate passing nosuch
  [ "$RC" -ne 0 ] && out_has "unknown suite 'nosuch'" && out_has 'suites: shell two' \
    && [ "$(ran ran)" -eq 0 ] && [ "$(ran two)" -eq 0 ] && ! out_has '^(PASS|FAIL) '
}
check "gate.sh refuses an unknown suite and lists the suites" unknown_suite_refused

unknown_among_known_runs_nothing() {
  gate passing shell nosuch
  [ "$RC" -ne 0 ] && out_has "unknown suite 'nosuch'" && out_has 'suites: shell two' \
    && [ "$(ran ran)" -eq 0 ] && [ "$(ran two)" -eq 0 ] && ! out_has '^(PASS|FAIL) '
}
check "gate.sh with one unknown suite among known ones runs nothing and lists the suites" unknown_among_known_runs_nothing

failing_suite_counts_in_total() {
  gate failing
  [ "$RC" -ne 0 ] && out_has '^FAIL shell$' && out_has '^PASS two$' \
    && out_has '^gate: 1 passed, 1 failed$'
}
check "gate.sh counts a failing suite in its total and exits non-zero" failing_suite_counts_in_total

no_suite_file_fails() {
  gate empty shell
  [ "$RC" -ne 0 ] && out_has '^FAIL shell$' && out_has 'no tests/ci/\*\.test\.sh found'
}
check "gate.sh fails when there is no suite file" no_suite_file_fails

finish
