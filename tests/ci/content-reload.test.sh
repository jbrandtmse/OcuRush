#!/usr/bin/env bash
# ci/content-reload.sh, on a scratch copy of the script and its two sourced files, a docker shim that logs every call and answers the
# container's tar and iris session, and no container.
# Arguments: no argument, three arguments, a container name that is not letters, digits, underscore, dot and dash (a leading dash, a space, a slash,
# a semicolon), a season name with a capital, a slash or no season.json in the content folder, a season folder that holds a season.json but whose
# name breaks the season pattern (an underscore, a double quote), and an OCR_CONTENT_RELOAD_TIMEOUT that is not a positive
# number each exit 2 with a usage line and call docker never. A container that is not running exits 1 after the one call that asks.
# A run stages art-ids.json, weather/ and the season in /tmp/ocurush-reload/content of the named container with tar (a season of the folder
# that OCR_CONTENT_DIR names too), names the container on every docker call, and sends the session only the fixed lines and the season id;
# a report that passes with STATUS=1 exits 0, prints the session's Reload:, Season:, Snapshot: and Game: lines and the report (result line, JSON),
# and prints no other line of the session (a line the shim marks secret never reaches the output); a refused report prints each fault
# as a line and exits 1, saying that the reload did not succeed, also with STATUS=1; a passing report with STATUS=0, a failed play-through
# (which says that the play-through did not pass, and not that the reload did not succeed) and a session with no REPORT= line (the line says that
# the instance gave no answer and names namespace SC) each exit 1; a session that runs past OCR_CONTENT_RELOAD_TIMEOUT (a shim whose session sleeps
# 30 seconds, with a limit of 2) exits 1 with the line "passed its time limit" within 15 seconds. The caller's OCR_CONTENT_DIR and
# OCR_CONTENT_RELOAD_TIMEOUT are not used.
# Needs: bash, jq, tar.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
unset OCR_CONTENT_DIR OCR_CONTENT_RELOAD_TIMEOUT

for tool in jq tar; do
  command -v "$tool" >/dev/null || {
    echo "content-reload.test: $tool is required" >&2
    exit 1
  }
done

WORK=$(mktemp -d) || exit 1
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

TREE="$WORK/tree"
mkdir -p "$TREE/ci" "$TREE/content/fx/scenes" "$TREE/content/weather" "$WORK/other/fy/scenes" "$WORK/other/weather"
cp "$REPO/ci/content-reload.sh" "$REPO/ci/bounded.sh" "$REPO/ci/playthrough-report.sh" "$TREE/ci/"
printf '{"id":"fx"}' >"$TREE/content/fx/season.json"
printf '{"a":1}' >"$TREE/content/fx/scenes/a.json"
printf '[]' >"$TREE/content/art-ids.json"
printf '[]' >"$TREE/content/weather/w.json"
printf '{"id":"fy"}' >"$WORK/other/fy/season.json"
printf '[]' >"$WORK/other/art-ids.json"
printf '[]' >"$WORK/other/weather/w.json"
mkdir -p "$TREE/content/f_x" "$TREE/content/f\"x"
printf '{"id":"f_x"}' >"$TREE/content/f_x/season.json"
printf '{"id":"fx"}' >"$TREE/content/f\"x/season.json"

# The docker shim: logs every call, and answers the calls the script makes. Its session prints a line that holds a fake secret, then the
# lines in SHIM_LINES, the report in SHIM_REPORT and STATUS=<SHIM_STATUS>.
SHIM="$WORK/shim"
mkdir -p "$SHIM"
cat >"$SHIM/docker" <<'SHIMEOF'
#!/usr/bin/env bash
echo "$*" >>"$SHIM_LOG"
case "$*" in
  "exec "*" true")
    [ -n "${SHIM_DOWN:-}" ] && exit 1
    exit 0
    ;;
  "exec "*" sh -c "*)
    exit 0
    ;;
  "exec -i "*" tar -x --warning=no-unknown-keyword -C /tmp/ocurush-reload/content")
    tar -tf - >>"$SHIM_TAR"
    ;;
  "exec -i "*" iris session IRIS -U SC")
    cat >>"$SHIM_STDIN"
    echo "SECRET-PASSWORD-LINE"
    [ -n "${SHIM_HANG:-}" ] && sleep 30
    [ -s "$SHIM_LINES" ] && cat "$SHIM_LINES"
    [ -f "$SHIM_REPORT" ] && { printf 'REPORT='; cat "$SHIM_REPORT"; echo; }
    [ -n "${SHIM_STATUS:-}" ] && echo "STATUS=$SHIM_STATUS"
    exit 0
    ;;
  *)
    echo "docker shim: unexpected call: $*" >&2
    exit 2
    ;;
esac
SHIMEOF
chmod +x "$SHIM/docker"
export SHIM_LOG="$WORK/shim.log" SHIM_TAR="$WORK/shim.tar" SHIM_STDIN="$WORK/shim.stdin" SHIM_REPORT="$WORK/report.json" SHIM_LINES="$WORK/lines.txt"
: >"$SHIM_LINES"

# reload <args...>: runs the scratch copy of the script with the shim first on PATH.
reload() {
  : >"$SHIM_LOG"
  : >"$SHIM_TAR"
  : >"$SHIM_STDIN"
  OUT=$(cd "$WORK" && PATH="$SHIM:$PATH" bash "$TREE/ci/content-reload.sh" "$@" 2>&1)
  RC=$?
}
logged_calls() { grep -c . "$SHIM_LOG"; }

refuses() {
  reload "$@"
  [ "$RC" -eq 2 ] && [ "$(logged_calls)" -eq 0 ] && out_has '^usage: ci/content-reload.sh <container> <seasonId>'
}
check "content-reload.sh refuses no argument with exit 2, a usage line and no docker call" refuses
check "content-reload.sh refuses three arguments with exit 2 and no docker call" refuses c1 fx extra
check "content-reload.sh refuses a container name that starts with a dash" refuses -c1 fx
check "content-reload.sh refuses a container name with a space" refuses 'c 1' fx
check "content-reload.sh refuses a container name with a slash" refuses c/1 fx
check "content-reload.sh refuses a container name with a semicolon" refuses 'c1;ls' fx
check "content-reload.sh refuses a season with a capital" refuses c1 Fx
check "content-reload.sh refuses a season with a slash" refuses c1 ../fx
check "content-reload.sh refuses a season with no season.json" refuses c1 nosuch
check "content-reload.sh refuses a season folder with a season.json whose name has an underscore" refuses c1 f_x
check "content-reload.sh refuses a season folder with a season.json whose name has a double quote" refuses c1 'f"x'
bad_timeout_is_refused() {
  OCR_CONTENT_RELOAD_TIMEOUT=abc reload c1 fx
  [ "$RC" -eq 2 ] && [ "$(logged_calls)" -eq 0 ] && out_has 'OCR_CONTENT_RELOAD_TIMEOUT must be a positive number of seconds' \
    && out_has '^usage: ci/content-reload.sh <container> <seasonId>'
}
check "content-reload.sh refuses a timeout that is not a positive number with exit 2, a usage line and no docker call" bad_timeout_is_refused
zero_timeout_is_refused() {
  OCR_CONTENT_RELOAD_TIMEOUT=0 reload c1 fx
  [ "$RC" -eq 2 ] && [ "$(logged_calls)" -eq 0 ] && out_has '^usage: ci/content-reload.sh <container> <seasonId>'
}
check "content-reload.sh refuses a timeout of 0 with exit 2 and no docker call" zero_timeout_is_refused

stopped_container() {
  SHIM_DOWN=1 reload c1 fx
  [ "$RC" -eq 1 ] && [ "$(logged_calls)" -eq 1 ] && out_has 'the container c1 is not running' && out_has 'FAIL fx'
}
check "content-reload.sh exits 1 for a container that is not running, after the one call that asks" stopped_container

# A report that passes, with the session's installer lines.
printf '{"season":"fx","hash":"h","engineHash":"e","result":"pass","games":3,"faults":[],"fingerprint":"starting"}' >"$SHIM_REPORT"
{
  echo 'Reload: fx: scenes and rules loaded; dataset 0123456789ab unchanged'
  echo 'Game: new game, run 7, day 0 (2026-12-15) in 0.4 s'
  echo 'Warm: a line the script does not print'
} >"$SHIM_LINES"
SHIM_STATUS=1 reload c1 fx
PASS_OUT=$OUT
PASS_RC=$RC
passes() { [ "$PASS_RC" -eq 0 ] && grep -q '^content-reload: PASS fx$' <<<"$PASS_OUT"; }
check "content-reload.sh exits 0 for a session whose report passes with STATUS=1, and says PASS" passes
prints_the_lines() {
  grep -q '^Reload: fx: scenes and rules loaded; dataset 0123456789ab unchanged$' <<<"$PASS_OUT" \
    && grep -q '^Game: new game, run 7, day 0 (2026-12-15) in 0.4 s$' <<<"$PASS_OUT" \
    && grep -q '^content-reload:    result pass, games 3, fingerprint starting$' <<<"$PASS_OUT" \
    && grep -qF '  |   "result": "pass",' <<<"$PASS_OUT"
}
check "content-reload.sh prints the session's Reload: and Game: lines, the result line and the report as JSON" prints_the_lines
prints_only_those_lines() { ! grep -q 'Warm:' <<<"$PASS_OUT" && ! grep -q 'SECRET-PASSWORD' <<<"$PASS_OUT"; }
check "content-reload.sh prints no other line of the session and no line the shim marks secret" prints_only_those_lines
prints_no_summary_without_the_fields() { ! grep -q '^content-reload: literal:' <<<"$PASS_OUT" && ! grep -q '^content-reload: timing ' <<<"$PASS_OUT"; }
check "content-reload.sh prints no literal or timing line for a report that holds neither" prints_no_summary_without_the_fields
names_the_container_everywhere() { [ -s "$SHIM_LOG" ] && [ -z "$(grep -v '^exec \(-i \)\{0,1\}c1 ' "$SHIM_LOG")" ]; }
check "content-reload.sh names the container on every docker call" names_the_container_everywhere
stages_the_content() {
  grep -q '^art-ids.json$' "$SHIM_TAR" && grep -q '^weather/$' "$SHIM_TAR" && grep -q '^weather/w.json$' "$SHIM_TAR" \
    && grep -q '^fx/season.json$' "$SHIM_TAR" && grep -q '^fx/scenes/a.json$' "$SHIM_TAR" \
    && grep -q '^exec c1 sh -c rm -rf /tmp/ocurush-reload && mkdir -p /tmp/ocurush-reload/content$' "$SHIM_LOG"
}
check "content-reload.sh stages art-ids.json, weather/ and the season in /tmp/ocurush-reload/content of the container" stages_the_content
sends_fixed_lines() {
  [ "$(wc -l <"$SHIM_STDIN" | tr -d ' ')" -eq 4 ] \
    && grep -qF 'Write ! Set sc=##class(OcuRush.Install.Installer).ReloadSeason("fx","/tmp/ocurush-reload/content/",.r)' "$SHIM_STDIN" \
    && grep -qF 'Write !,"REPORT=",r.%ToJSON(),!' "$SHIM_STDIN" \
    && grep -qF 'Write "STATUS=",$System.Status.IsOK(sc),!' "$SHIM_STDIN" \
    && grep -q '^Halt$' "$SHIM_STDIN"
}
check "content-reload.sh sends the session four fixed lines and the season id" sends_fixed_lines
other_folder() {
  SHIM_STATUS=1 OCR_CONTENT_DIR="$WORK/other" reload c1 fy
  grep -q '^fy/season.json$' "$SHIM_TAR" && grep -qF 'ReloadSeason("fy"' "$SHIM_STDIN"
}
check "content-reload.sh stages a season of the folder that OCR_CONTENT_DIR names" other_folder

# A session whose STATUS is not 1.
status_zero() {
  SHIM_STATUS=0 reload c1 fx
  [ "$RC" -eq 1 ] && out_has 'the reload of fx did not succeed' && out_has 'FAIL fx'
}
check "content-reload.sh exits 1 for a passing report with STATUS=0" status_zero

# A passing report with an empty literal list and a timing with its slowest steps; the check writes its own report.
prints_the_summary() {
  printf '{"season":"fx","hash":"h","engineHash":"e","result":"pass","games":3,"faults":[],"fingerprint":"starting","literal":[],"timings":{"reset":{"target":1,"limit":2,"max":0.4,"samples":2,"slowest":[{"seconds":0.4,"game":2},{"seconds":0.3,"game":1}]}}}' >"$SHIM_REPORT"
  SHIM_STATUS=1 reload c1 fx
  [ "$RC" -eq 0 ] && grep -q '^content-reload: literal: none$' <<<"$OUT" \
    && grep -q '^content-reload: timing reset: max 0\.4 s, target 1 s, limit 2 s$' <<<"$OUT" \
    && grep -q '^content-reload:   slowest 0\.4 s: after game 2$' <<<"$OUT" \
    && grep -q '^content-reload:   slowest 0\.3 s: after game 1$' <<<"$OUT"
}
check "content-reload.sh prints an empty literal list as none and each timing with its slowest steps" prints_the_summary

# A refused report.
printf '{"season":"fx","result":"refused","faults":["The season fx was not accepted and nothing was changed: fx/scenes/a.json $.recommendation: a digit","a second fault"]}' >"$SHIM_REPORT"
echo 'Reload: fault fx/scenes/a.json $.recommendation: a digit' >"$SHIM_LINES"
refused() {
  SHIM_STATUS=0 reload c1 fx
  [ "$RC" -eq 1 ] \
    && grep -qF 'Reload: fault fx/scenes/a.json $.recommendation: a digit' <<<"$OUT" \
    && grep -qF 'content-reload: fault: The season fx was not accepted and nothing was changed: fx/scenes/a.json $.recommendation: a digit' <<<"$OUT" \
    && grep -q '^content-reload: fault: a second fault$' <<<"$OUT" \
    && grep -q '^content-reload:    result refused, games 0, fingerprint n/a$' <<<"$OUT" \
    && out_has 'FAIL fx'
}
check "content-reload.sh prints each fault of a refused report and exits 1" refused
refused_even_with_status_one() {
  SHIM_STATUS=1 reload c1 fx
  [ "$RC" -eq 1 ] && out_has 'the reload of fx did not succeed' && ! out_has 'did not pass'
}
check "content-reload.sh exits 1 for a refused report, whatever STATUS says, saying that the reload did not succeed" refused_even_with_status_one

# A failed play-through.
printf '{"season":"fx","result":"fail","games":2,"faults":["a play fault"],"fingerprint":"starting"}' >"$SHIM_REPORT"
: >"$SHIM_LINES"
failed_play() {
  SHIM_STATUS=0 reload c1 fx
  [ "$RC" -eq 1 ] && out_has '^content-reload: fault: a play fault$' && out_has 'result fail, games 2' \
    && out_has 'the play-through of fx did not pass \(fail\)' && ! out_has 'the reload of fx did not succeed'
}
check "content-reload.sh exits 1 for a play-through that failed, with its fault printed and the play-through, not the reload, named" failed_play

# No answer.
rm -f "$SHIM_REPORT"
no_answer() {
  reload c1 fx
  [ "$RC" -eq 1 ] && out_has 'the instance gave no answer; OcuRush may not be installed in namespace SC' && ! out_has 'SECRET-PASSWORD'
}
check "content-reload.sh exits 1 with the no-answer line, and no session text, when the session gives no REPORT= line" no_answer

# A session that runs past the limit.
printf '{"season":"fx","result":"pass","games":3,"faults":[]}' >"$SHIM_REPORT"
times_out() {
  local start end
  start=$(date +%s)
  SHIM_HANG=1 SHIM_STATUS=1 OCR_CONTENT_RELOAD_TIMEOUT=2 reload c1 fx
  end=$(date +%s)
  [ "$RC" -eq 1 ] && out_has 'passed its time limit of 2 seconds' && [ $((end - start)) -lt 15 ]
}
check "content-reload.sh ends a session that runs past its time limit with exit 1, the line and a return within 15 seconds" times_out

finish
