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
#   install  ci/install-test.sh: the README's install command on a throwaway stack; then ci/ipm-test.sh: the README's IPM command on another (it downloads IPM, so it needs the network)
#   content  every content/<season>/ folder that has a season.json has a playthrough.json
#            whose result is pass, whose hash is the folder's current hash, whose inputsHash is the
#            hash of the art ids and the weather samples the season names (ci/season-hash.sh --inputs)
#            and whose engineHash is the hash of src/OcuRush without its Test folder (all by
#            ci/season-hash.sh), and none of whose timings has a max past its limit; a season that
#            fails prints a line naming it and the cause for each failure, and one that holds prints its literal
#            fields and each timing with its slowest steps (print_summary of ci/playthrough-report.sh);
#            no stack; ci/content-gate.sh makes the report
#   paths    ci/local-paths.sh: no tracked file holds an absolute home-directory path; no stack
#   contract ci/e2e.sh contract: the state's shape checked from outside the container, on its own throwaway stack
#   browser  ci/e2e.sh browser: the page played by keyboard and by touch in Chromium, on its own throwaway stack; then the dashboard's spec
#            (tests/e2e/dashboard.spec.js) on a second one, installed with the local profile, the only one with a dashboard link and a viewer
#   demo     ci/demo-test.sh: the demo profile on a throwaway stack with the demo host's override and the nginx sample in front of it: a restart starts a new game, health, the proxy's paths and limits, the
#            idle rule, the call-log cap and the sealed image
#
# A story that adds a gating suite appends it to SUITES and defines suite_<name>.
# Needs: bash, git, jq, curl and docker with the compose plugin; for contract and browser also
# Node 26 or newer and the one-time host setup, ci/e2e-setup.sh (it needs the network; the gate never runs it).

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=ci/playthrough-report.sh
. "$REPO/ci/playthrough-report.sh"
SUITES="shell unit install content paths contract browser demo"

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

suite_install() { bash "$REPO/ci/install-test.sh" && bash "$REPO/ci/ipm-test.sh"; }

suite_demo() { bash "$REPO/ci/demo-test.sh"; }

# content: a line for each season whose report is missing, failed, stale, past a timing limit or holding a later effect that no game applied; the suite fails on any.
suite_content() {
  local dir season report want have result rc=0 srcrc engine wantengine over unapplied name
  engine=$(bash "$REPO/ci/season-hash.sh" "$REPO/src/OcuRush" Test) || engine=
  for dir in "$REPO"/content/*/; do
    [ -f "${dir}season.json" ] || continue
    season=$(basename "$dir")
    report="${dir}playthrough.json"
    if [ ! -f "$report" ]; then
      echo "content: $season: no playthrough.json; run ci/content-gate.sh <stack> $season"
      rc=1
      continue
    fi
    result=$(jq -r '.result // "none"' "$report" 2>/dev/null) || result=unreadable
    if [ "$result" != pass ]; then
      echo "content: $season: the report's result is $result, not pass"
      rc=1
      continue
    fi
    srcrc=0
    want=$(jq -r '.hash // ""' "$report")
    have=$(bash "$REPO/ci/season-hash.sh" "${dir%/}") || have=
    if [ -z "$have" ]; then
      echo "content: $season: the folder could not be hashed (ci/season-hash.sh failed)"
      srcrc=1
    elif [ "$have" != "$want" ]; then
      echo "content: $season: hash $have differs from its report's $want"
      srcrc=1
    fi
    want=$(jq -r '.inputsHash // ""' "$report")
    have=$(bash "$REPO/ci/season-hash.sh" --inputs "${dir%/}") || have=
    if [ -z "$have" ]; then
      echo "content: $season: the season's inputs could not be hashed (ci/season-hash.sh failed)"
      srcrc=1
    elif [ "$have" != "$want" ]; then
      echo "content: $season: the report's inputs hash $want is not the inputs' $have; run ci/content-gate.sh <stack> $season"
      srcrc=1
    fi
    wantengine=$(jq -r '.engineHash // ""' "$report")
    if [ -z "$engine" ]; then
      echo "content: $season: the engine source could not be hashed (ci/season-hash.sh failed)"
      srcrc=1
    elif [ "$wantengine" != "$engine" ]; then
      echo "content: $season: the report's engine hash $wantengine is not the source's $engine; run ci/content-gate.sh <stack> $season"
      srcrc=1
    fi
    over=$(jq -r '(.timings // {}) | to_entries[] | select((.value | type) == "object") | select(((.value.max | type) == "number") and ((.value.limit | type) == "number") and (.value.max > .value.limit)) | "\(.key) \(.value.max) \(.value.limit)"' "$report")
    if [ -n "$over" ]; then
      while read -r name max limit; do
        echo "content: $season: the report's timing $name reached $max s, past its limit of $limit s"
      done <<<"$over"
      srcrc=1
    fi
    unapplied=$(jq -r '(.later // [])[]? | select(.applied == 0) | .option' "$report")
    if [ -n "$unapplied" ]; then
      while read -r name; do
        echo "content: $season: the later effect of the option $name was applied in no game"
      done <<<"$unapplied"
      srcrc=1
    fi
    if [ "$srcrc" -eq 0 ]; then
      print_summary "$(jq -c . "$report")" "content: $season"
    else
      rc=1
    fi
  done
  return "$rc"
}

suite_paths() { bash "$REPO/ci/local-paths.sh"; }

suite_contract() { bash "$REPO/ci/e2e.sh" contract; }

suite_browser() {
  local rc=0
  bash "$REPO/ci/e2e.sh" browser || rc=1
  OCR_E2E_STACK='' OCR_STACK_PROFILE=local bash "$REPO/ci/e2e.sh" browser e2e/dashboard.spec.js || rc=1
  return "$rc"
}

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
