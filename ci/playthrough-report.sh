# Sourced by ci/content-gate.sh and ci/content-reload.sh: prints a play-through report the way both scripts show it.
#
#   print_report <session-output-file>
#
# Reads the last REPORT= line of the iris session's output in the file (the play-through's report as one line of JSON) and prints, with the
# prefix in PRINT_REPORT_PREFIX (default "report"): one line "<prefix>:    result <result>, games <n>, fingerprint <f>", one line
# "<prefix>: fault: <text>" for each fault of the report, and the report as indented JSON, each line after "  | ". Sets REPORT_JSON to the
# report and REPORT_RESULT to its result (pass, fail or refused), and returns 0. Returns 1, printing nothing and leaving both empty, when the
# file holds no REPORT= line or its text is not JSON. Needs: grep, cut, jq, sed.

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
  printf '%s' "$report" | jq . | sed 's/^/  | /'
  return 0
}
