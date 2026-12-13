# Sourced by ci/content-gate.sh and ci/content-reload.sh, which print a play-through report with print_report, and by ci/gate.sh, which prints a passing
# season's summary with print_summary.
#
#   print_report <session-output-file>
#
# Reads the last REPORT= line of the iris session's output in the file (the play-through's report as one line of JSON) and prints, with the
# prefix in PRINT_REPORT_PREFIX (default "report"): one line "<prefix>:    result <result>, games <n>, fingerprint <f>", one line
# "<prefix>: fault: <text>" for each fault of the report, the summary (print_summary) and the report as indented JSON, each line after "  | ". Sets REPORT_JSON to the
# report and REPORT_RESULT to its result (pass, fail or refused), and returns 0. Returns 1, printing nothing and leaving both empty, when the
# file holds no REPORT= line or its text is not JSON.
#
#   print_summary <report-json> <prefix>
#
# Prints what a report says about its text and its timings, one line each, every line starting "<prefix>: ": "literal: <file> <path>" for each
# entry of the report's literal list, or "literal: none" for an empty one; for each of the report's timings that has a limit,
# "timing <name>: max <max> s, target <target> s, limit <limit> s" (or "timing <name>: no samples, target <target> s, limit <limit> s" when it has no max), and,
# for each entry of that timing's slowest list, "  slowest <seconds> s: game <game>, day <day>[, scene <scene>, option <option>]" (a reset: "slowest <seconds> s: after game <game>").
# A report with no literal list prints no literal line, one with no timings prints no timing line, and a timing with no slowest list no slowest line.
#
#   unapplied_later <report-json-file>
#
# Prints, one a line, the id of each option of the report's later list (the later effects of the season's options) that no game applied (applied 0). Prints nothing for a report
# with no later list or with every effect applied.
# Needs: grep, cut, jq, sed.

print_report() {
  local file=$1 prefix=${PRINT_REPORT_PREFIX:-report} faults
  REPORT_JSON=
  REPORT_RESULT=
  local report
  report=$(grep '^REPORT=' "$file" | tail -1 | cut -c8-)
  if [ -z "$report" ] || ! printf '%s' "$report" | jq -e . >/dev/null 2>&1; then
    return 1
  fi
  REPORT_JSON=$report
  REPORT_RESULT=$(printf '%s' "$report" | jq -r '.result')
  faults=$(printf '%s' "$report" | jq -r '.faults[]?')
  echo "$prefix:    result $REPORT_RESULT, games $(printf '%s' "$report" | jq -r '.games // 0'), fingerprint $(printf '%s' "$report" | jq -r '.fingerprint // "n/a"')"
  [ -z "$faults" ] || printf '%s\n' "$faults" | sed "s/^/$prefix: fault: /"
  print_summary "$report" "$prefix"
  printf '%s' "$report" | jq . | sed 's/^/  | /'
  return 0
}

print_summary() {
  local report=$1 prefix=$2
  printf '%s' "$report" | jq -r '
    ((.literal // null) | if type == "array" then (if length == 0 then "literal: none" else .[] | "literal: \(.file) \(.path)" end) else empty end),
    ((.timings // null) | if type == "object" then
      (to_entries[] | select((.value | type) == "object" and (.value.limit != null)) | . as $t | .value as $v |
        (if $v.max == "" or $v.max == null then "timing \($t.key): no samples, target \($v.target) s, limit \($v.limit) s"
         else "timing \($t.key): max \($v.max) s, target \($v.target) s, limit \($v.limit) s" end),
        (($v.slowest // []) | if type == "array" then .[] |
          (if .day == null then "  slowest \(.seconds) s: after game \(.game)"
           else "  slowest \(.seconds) s: game \(.game), day \(.day)" + (if .scene != null then ", scene \(.scene), option \(.option)" else "" end) end)
         else empty end))
      else empty end)' | sed "s/^/$prefix: /"
}

unapplied_later() {
  jq -r '(.later // [])[]? | select(.applied == 0) | .option' "$1"
}
