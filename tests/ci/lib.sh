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

# fails_with <text> <command...>: true when the command fails and its output holds the text, so that a check on a broken copy
# passes only when the copy is found and the right part is named.
fails_with() {
  local want=$1 out
  shift
  out=$("$@" 2>&1) && return 1
  grep -q -F -- "$want" <<<"$out"
}

# day_phrase <label>...: the labels as the documents write a run of days: "A", "A and B" or "A to C".
day_phrase() {
  case $# in
    1) echo "$1" ;;
    2) echo "$1 and $2" ;;
    *) echo "$1 to ${!#}" ;;
  esac
}

# dry_damp_days <season.json>: the days of the season's design.weather, in its order, as the documents name them: the dry days' day_phrase, a tab, the
# damp days' day_phrase. A day is damp when its recorded sample (content/weather/<sample>.json) peaks at or above the season's humidity line.
# Prints nothing and returns 1 when no day is dry or none is damp. Needs jq.
dry_damp_days() {
  local line date sample label peak
  local -a damp=() dry=()
  line=$(jq -r '.rules.humidity.threshold' "$1")
  while IFS=$'\t' read -r date sample label; do
    peak=$(jq -r '[.properties.periods[].relativeHumidity.value] | max' "$REPO/content/weather/$sample.json")
    if [ "$peak" -ge "$line" ]; then damp+=("$label"); else dry+=("$label"); fi
  done < <(jq -r '. as $s | .design.weather[] | . as $w | [$w.date, $w.sample, ($s.days[] | select(.date == $w.date) | .label)] | @tsv' "$1")
  [ "${#damp[@]}" -gt 0 ] && [ "${#dry[@]}" -gt 0 ] || return 1
  printf '%s\t%s\n' "$(day_phrase "${dry[@]}")" "$(day_phrase "${damp[@]}")"
}

# finish: print the totals and exit non-zero if anything failed or nothing ran.
finish() {
  echo "$PASSED passed, $FAILED failed"
  [ "$FAILED" -eq 0 ] && [ "$PASSED" -gt 0 ]
  exit $?
}

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
