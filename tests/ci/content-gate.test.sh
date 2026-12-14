#!/usr/bin/env bash
# ci/season-hash.sh, the content suite of ci/gate.sh and ci/content-gate.sh, no container.
# season-hash.sh: the hash of a season folder is the same for the same files created in another
# order and on a second run, equals the hash OcuRush.Content.Loader.Hash gives for the same bytes
# (pinned in OcuRush.Test.ContentLoader), leaves out the top-level playthrough.json and every
# dot entry, counts a playthrough.json in a subfolder, changes when a byte or a file changes, and
# fails with a season-hash: line for a folder that does not exist; with a second argument it leaves
# out that top-level entry with everything under it (the engine source is hashed without its Test
# folder, the same bytes as OcuRush.Content.Loader.TreeHash), and it refuses an entry that is not
# one plain name. With --inputs it hashes art-ids.json and the weather samples a season names, relative to the season folder's
# parent: the value pinned in OcuRush.Test.ContentLoader's inputs test for the same files (and for the art ids alone, when the season names no sample), unchanged by a sample no season names,
# changed by a named sample or the art ids, and refused with a season-hash: line for a missing named file, a name that is not kebab-case
# and a folder with no season.json.
# gate.sh content, on copies of gate.sh in scratch trees: a season whose report passes with its
# current hash passes; a scene file edited after the report, a missing report, a report whose result
# is fail and an unreadable report each fail with a line that names the season; a folder with no
# season.json is skipped; a report whose engineHash is the source's (src/OcuRush without its Test
# folder) passes, and a report with another engineHash, with none, and a source file edited after the
# report each fail with the line "the report's engine hash <x> is not the source's <y>; run
# ci/content-gate.sh <stack> <season>", while an edit under Test passes; a report whose inputsHash is the inputs' (art-ids.json and the
# samples the season names) passes, and an edit of a named sample or of art-ids.json, a named sample that is missing or not kebab-case
# and a report with no inputsHash each fail with the inputs line or the "could not be hashed" line, while an edit of a sample no season
# names passes; a timing whose max is past its limit fails with a line naming the season, the timing, its seconds and its limit, a timing
# with no samples does not; a passing season prints its literal fields and each timing with its slowest steps.
# content-gate.sh, on copies of the scripts (and of ci/playthrough-report.sh, the report printer it shares with ci/content-reload.sh and ci/gate.sh) in a scratch tree, a docker shim that logs each call
# and a stub web server: no argument, a name that is not ocr-* (a dev slot's) and a season with no
# folder exit 2 and call docker never, and so do the dev slot's name and an upper-case ocr- look-alike
# with GITHUB_ACTIONS=true; a content folder with no art-ids.json exits 1 with the host's inputs line and calls docker never;
# a stub that answers 503 to POST /seat ends with exit 1 after the four captures and sends no game or advance;
# with the seat answered 200 the game and the advance carry its token in X-OcuRush-Seat and the output holds the token nowhere; a stub that answers 500 to POST /game ends with exit 1 after the four
# captures (application errors, event log, call log, engine log) and runs no play-through, each
# capture session calling OcuRush.Product.Gateway.SecretIn and writing its text only on 0, and a
# session that answers "withheld" is printed as it is; a session shim that runs the guard lines of
# each capture for a SecretIn answering 1, -1 and 0 shows that the four captures are withheld with
# the password line, withheld with the unread-credential line, and printed, and that no capture text
# reaches the output on 1 or -1 (DW-111); with both
# POSTs answering 200 and a report that passes with the host's hash and engine hash the report is copied and the
# exit is 0, and the output holds the host's inputs hash and the summary lines (literal fields, timings, slowest steps); a report with another inputs hash,
# whether its play passed or not, exits 1 with the inputs line and copies nothing; a report with another engine hash, whether its play passed, and a passing report with none each exit 1 and
# copy nothing; a report with another hash (a stack built from other content, whether its play passed
# or failed), a failed report and no report each exit 1 and copy nothing; the stack must be
# running; the compose project of the current folder (.) is refused with exit 2 outside a GitHub
# Actions runner (also with GITHUB_ACTIONS=1, which is not "true") and, on one, addressed without -f or -p;
# a play-through session that runs past OCR_CONTENT_GATE_TIMEOUT (a shim whose session sleeps 30 seconds,
# SHIM_HANG, with a limit of 2) ends with exit 1, the line "passed its time limit of 2 seconds", nothing
# copied and a return within 15 seconds; a limit that is not a positive number (abc) exits 2 with its
# line and calls docker and the stub server never; a passing report whose later list holds an effect applied in no game (applied 0) exits 1 with "4. the later effect of the option <id> was applied in no game;
# nothing was copied", copies nothing and sends one DELETE, while one whose effects were all applied is copied; a TERM during the play-through (SHIM_HANG) ends the script with exit 143 within 10 seconds,
# one DELETE with the seat's token, nothing copied and no process of the gate left running (the shim's sleep, the time watchdog and its sleep), and the case ends any it finds.
# Needs: bash, python3, jq, curl.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

for tool in python3 jq curl; do
  command -v "$tool" >/dev/null || {
    echo "content-gate.test: $tool is required" >&2
    exit 1
  }
done

WORK=$(mktemp -d) || exit 1
SERVER_PID=
cleanup() {
  [ -n "$SERVER_PID" ] && kill "$SERVER_PID" 2>/dev/null
  rm -rf "$WORK"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

HASH="$REPO/ci/season-hash.sh"

# --- season-hash.sh ---------------------------------------------------------------------
# put <folder> <relative path> <content>: a file with exactly that content (no newline added).
put() {
  mkdir -p "$(dirname "$1/$2")"
  printf '%s' "$3" >"$1/$2"
}
# fill <folder>: the eight files OcuRush.Test.ContentLoader's hash test writes, in the order given by $2 (fwd or rev).
fill() {
  local order=$2 i
  local -a rels=(season.json scenes/b.json scenes/a.json zeta.txt B.txt 10.json 9.json a.b)
  local -a texts=('{"id":"x"}' '{"b":1}' '{"a":1}' z upper ten nine dot)
  if [ "$order" = fwd ]; then
    for i in 0 1 2 3 4 5 6 7; do put "$1" "${rels[$i]}" "${texts[$i]}"; done
  else
    for i in 7 6 5 4 3 2 1 0; do put "$1" "${rels[$i]}" "${texts[$i]}"; done
  fi
}
fill "$WORK/h1" fwd
fill "$WORK/h2" rev
H1=$(bash "$HASH" "$WORK/h1")

hash_matches_the_loader() { [ "$H1" = d81f1cd05e4ed2c6f34f47094bb6decb5d00adf1f5f75cfca1e982c8251b2adc ]; }
check "season-hash.sh gives the hash that OcuRush.Content.Loader.Hash gives for the same eight files" hash_matches_the_loader
same_for_any_order() { [ "$(bash "$HASH" "$WORK/h2")" = "$H1" ] && [ "$(bash "$HASH" "$WORK/h1")" = "$H1" ]; }
check "the hash is the same for files created in another order and on a second run" same_for_any_order
leaves_out_report_and_dot_entries() {
  put "$WORK/h1" playthrough.json "a report"
  put "$WORK/h1" .DS_Store finder
  put "$WORK/h1" .hidden/f hidden
  put "$WORK/h1" scenes/.swap swap
  [ "$(bash "$HASH" "$WORK/h1")" = "$H1" ]
}
check "the top-level playthrough.json and every dot entry are left out" leaves_out_report_and_dot_entries
counts_a_nested_report() {
  put "$WORK/h1" scenes/playthrough.json nested
  local nested
  nested=$(bash "$HASH" "$WORK/h1")
  [ -n "$nested" ] && [ "$nested" != "$H1" ]
}
check "a playthrough.json in a subfolder is a season file" counts_a_nested_report
changes_on_a_byte() {
  put "$WORK/h2" scenes/a.json '{"a":2}'
  [ "$(bash "$HASH" "$WORK/h2")" != "$H1" ]
}
check "a changed byte changes the hash" changes_on_a_byte
changes_on_a_new_file() {
  put "$WORK/h2" scenes/a.json '{"a":1}'
  put "$WORK/h2" scenes/c.json c
  [ "$(bash "$HASH" "$WORK/h2")" != "$H1" ]
}
check "an added file changes the hash" changes_on_a_new_file
missing_folder_fails() {
  local out rc
  out=$(bash "$HASH" "$WORK/nope" 2>&1 >/dev/null)
  rc=$?
  [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep -q '^season-hash: ' && [ -z "$(bash "$HASH" "$WORK/nope" 2>/dev/null)" ]
}
check "a folder that does not exist fails with a season-hash: line and prints no hash" missing_folder_fails

# The engine source is hashed without its Test folder: the files and the hash are those of OcuRush.Test.ContentLoader's source-hash test.
# Each check builds its own tree (skip_tree <name>), so none depends on another or on the order they run in.
SKIPHASH=3130706d6561987bdbf374d36e2119cb03e4dfe44d12808b60703d7756580062
skip_tree() {
  put "$WORK/$1" a.txt alpha
  put "$WORK/$1" Sub/b.txt beta
  put "$WORK/$1" Test/t.txt test
}
skip_leaves_the_folder_out() {
  skip_tree skipleave
  [ "$(bash "$HASH" "$WORK/skipleave" Test)" = "$SKIPHASH" ] \
    && [ "$(bash "$HASH" "$WORK/skipleave")" != "$(bash "$HASH" "$WORK/skipleave" Test)" ]
}
check "season-hash.sh <dir> Test leaves the top-level Test folder out, and the default does not" skip_leaves_the_folder_out
skip_ignores_the_tests() {
  skip_tree skipignore
  put "$WORK/skipignore" Test/t.txt "another test"
  put "$WORK/skipignore" Test/u.txt more
  [ "$(bash "$HASH" "$WORK/skipignore" Test)" = "$SKIPHASH" ]
}
check "a changed or added file under the skipped folder leaves the hash as it is" skip_ignores_the_tests
skip_counts_the_rest() {
  skip_tree skipcount
  put "$WORK/skipcount" Sub/b.txt gamma
  [ "$(bash "$HASH" "$WORK/skipcount" Test)" != "$SKIPHASH" ]
}
check "a changed byte outside the skipped folder changes the hash" skip_counts_the_rest
skip_must_be_a_plain_name() {
  local rc out
  skip_tree skipplain
  bash "$HASH" "$WORK/skipplain" ../x >/dev/null 2>&1
  rc=$?
  out=$(bash "$HASH" "$WORK/skipplain" 'a/b' 2>&1)
  [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep -q '^season-hash: '
}
check "an entry to leave out that is not one plain name fails with a season-hash: line" skip_must_be_a_plain_name

# --inputs: art-ids.json and the weather samples the season names, relative to the season folder's parent; the files and the hash are those
# of OcuRush.Test.ContentLoader's inputs test.
INPUTSHASH=376fa98b531cab77efe9ab7dbb2c61f9d8f3d86a0e3f1eee3cdc643933199f7d
ARTONLYHASH=6e9f63b9c51a7537cc71e77afc6999df48e8a40d46764e3dd329f630f95aa390
SEASONNAMING='{"design":{"weather":[{"date":"2026-01-01","sample":"a"},{"date":"2026-01-02","sample":"b"},{"date":"2026-01-03","sample":"a"}]}}'
inputs_tree() {
  put "$WORK/$1/content" art-ids.json '["a","b"]'
  put "$WORK/$1/content" weather/a.json 'sample a'
  put "$WORK/$1/content" weather/b.json 'sample b'
  put "$WORK/$1/content" weather/c.json 'sample c'
  put "$WORK/$1/content/x" season.json "${2:-$SEASONNAMING}"
}
inputs_match_the_loader() {
  inputs_tree inone
  [ "$(bash "$HASH" --inputs "$WORK/inone/content/x")" = "$INPUTSHASH" ]
}
check "season-hash.sh --inputs gives the hash that OcuRush.Content.Loader.FilesHash gives for the art ids and the two named samples" inputs_match_the_loader
inputs_ignore_an_unnamed_sample() {
  inputs_tree intwo
  put "$WORK/intwo/content" weather/c.json 'another sample'
  put "$WORK/intwo/content" weather/d.json 'added'
  [ "$(bash "$HASH" --inputs "$WORK/intwo/content/x")" = "$INPUTSHASH" ]
}
check "season-hash.sh --inputs is not changed by a sample the season does not name, edited or added" inputs_ignore_an_unnamed_sample
inputs_follow_a_named_sample() {
  inputs_tree inthree
  put "$WORK/inthree/content" weather/b.json changed
  local got
  got=$(bash "$HASH" --inputs "$WORK/inthree/content/x")
  [ -n "$got" ] && [ "$got" != "$INPUTSHASH" ]
}
check "season-hash.sh --inputs changes with a named sample" inputs_follow_a_named_sample
inputs_follow_the_art_ids() {
  inputs_tree infour
  put "$WORK/infour/content" art-ids.json '["a"]'
  local got
  got=$(bash "$HASH" --inputs "$WORK/infour/content/x")
  [ -n "$got" ] && [ "$got" != "$INPUTSHASH" ]
}
check "season-hash.sh --inputs changes with the art ids" inputs_follow_the_art_ids
inputs_refuse() {
  local out rc
  out=$(bash "$HASH" --inputs "$1" 2>&1 >/dev/null)
  rc=$?
  [ "$rc" -eq 1 ] && printf '%s\n' "$out" | grep -q '^season-hash: ' && [ -z "$(bash "$HASH" --inputs "$1" 2>/dev/null)" ]
}
inputs_missing_file() {
  inputs_tree infive
  rm "$WORK/infive/content/weather/b.json"
  inputs_refuse "$WORK/infive/content/x"
}
check "season-hash.sh --inputs refuses a named sample whose file is missing with a season-hash: line and no hash" inputs_missing_file
inputs_missing_art_ids() {
  inputs_tree insix
  rm "$WORK/insix/content/art-ids.json"
  inputs_refuse "$WORK/insix/content/x"
}
check "season-hash.sh --inputs refuses a content folder with no art-ids.json" inputs_missing_art_ids
inputs_bad_name() {
  inputs_tree inseven '{"design":{"weather":[{"date":"2026-01-01","sample":"../art-ids"}]}}'
  local err
  err=$(bash "$HASH" --inputs "$WORK/inseven/content/x" 2>&1 >/dev/null)
  inputs_refuse "$WORK/inseven/content/x" && grep -q '^season-hash: a sample name .* is not lowercase kebab-case' <<<"$err"
}
check "season-hash.sh --inputs refuses a sample name that is not kebab-case, also one whose path names a file that exists (../art-ids)" inputs_bad_name
inputs_no_season_file() {
  inputs_tree ineight
  rm "$WORK/ineight/content/x/season.json"
  inputs_refuse "$WORK/ineight/content/x"
}
check "season-hash.sh --inputs refuses a folder with no season.json" inputs_no_season_file
inputs_no_weather() {
  inputs_tree innine '{"id":"x"}'
  [ "$(bash "$HASH" --inputs "$WORK/innine/content/x")" = "$ARTONLYHASH" ]
}
check "season-hash.sh --inputs hashes the art ids alone for a season that names no sample, the value OcuRush.Content.Loader.FilesHash gives" inputs_no_weather

# --- gate.sh content --------------------------------------------------------------------
# make_gate_tree <tree> [weather]: a scratch tree with copies of gate.sh, season-hash.sh and playthrough-report.sh, the art ids and a season fx; with a second
# argument the season names the samples a and b (b twice), and the content folder holds the samples a, b and c.
make_gate_tree() {
  mkdir -p "$WORK/$1/ci" "$WORK/$1/tests/ci"
  cp "$REPO/ci/gate.sh" "$REPO/ci/season-hash.sh" "$REPO/ci/playthrough-report.sh" "$WORK/$1/ci/"
  if [ -n "${2:-}" ]; then
    put "$WORK/$1/content/fx" season.json '{"id":"fx","design":{"weather":[{"date":"2026-01-01","sample":"a"},{"date":"2026-01-02","sample":"b"},{"date":"2026-01-03","sample":"b"}]}}'
    put "$WORK/$1/content" weather/a.json 'sample a'
    put "$WORK/$1/content" weather/b.json 'sample b'
    put "$WORK/$1/content" weather/c.json 'sample c'
  else
    put "$WORK/$1/content/fx" season.json '{"id":"fx"}'
  fi
  put "$WORK/$1/content" art-ids.json '["a","b"]'
  put "$WORK/$1/content/fx" scenes/a.json '{"a":1}'
  put "$WORK/$1/src/OcuRush" Engine/A.cls 'Class A {}'
  put "$WORK/$1/src/OcuRush" Test/T.cls 'Class T {}'
}
# report_json <result> <hash> <inputsHash> <engineHash>: a report with a literal field and the three timings, each with its slowest steps; an empty hash leaves the key out.
report_json() {
  jq -nc --arg r "$1" --arg h "$2" --arg i "$3" --arg e "$4" '
    {season: "fx", hash: $h, inputsHash: $i, engineHash: $e, result: $r, games: 3, faults: [], fingerprint: "starting",
     literal: [{file: "fx/season.json", path: "$"}],
     timings: {
       advanceToReady: {target: 2, limit: 4, max: 1.5, samples: 3, slowest: [{seconds: 1.5, game: 2, day: 3}, {seconds: 1.1, game: 1, day: 2}]},
       clickToApplied: {target: 0.5, limit: 1, max: 0.4, samples: 6, slowest: [{seconds: 0.4, game: 1, day: 1, scene: "late-truck", option: "wait"}]},
       reset: {target: 1, limit: 2, max: 0.3, samples: 2, slowest: [{seconds: 0.3, game: 2}]},
       elsewhere: {activation: "ci/install-test.sh", install: "ci/install-test.sh"}}}
    | with_entries(select(.value != ""))'
}
# report <tree> <result> [hash] [engineHash] [inputsHash]: the season's report; the hash defaults to the folder's current one, the engineHash
# to the source's current one (src/OcuRush without Test) and the inputsHash to the inputs' current one, and "none" leaves the engineHash or the inputsHash out.
report() {
  local h=${3:-$(bash "$WORK/$1/ci/season-hash.sh" "$WORK/$1/content/fx")}
  local e=${4:-$(bash "$WORK/$1/ci/season-hash.sh" "$WORK/$1/src/OcuRush" Test)}
  local i=${5:-$(bash "$WORK/$1/ci/season-hash.sh" --inputs "$WORK/$1/content/fx")}
  [ "$e" = none ] && e=
  [ "$i" = none ] && i=
  report_json "$2" "$h" "$i" "$e" >"$WORK/$1/content/fx/playthrough.json"
}
run_content() {
  OUT=$(cd "$WORK" && bash "$WORK/$1/ci/gate.sh" content 2>&1)
  RC=$?
}
make_gate_tree gpass
report gpass pass
content_suite_passes() { run_content gpass; [ "$RC" -eq 0 ] && out_has '^PASS content$'; }
check "gate.sh content passes a season whose report passes with the folder's hash" content_suite_passes

make_gate_tree gedit
report gedit pass
OLD=$(jq -r .hash "$WORK/gedit/content/fx/playthrough.json")
put "$WORK/gedit/content/fx" scenes/a.json '{"a":2}'
content_suite_hash_differs() {
  run_content gedit
  [ "$RC" -ne 0 ] && out_has "^content: fx: hash [0-9a-f]{64} differs from its report's $OLD\$" && out_has '^FAIL content$'
}
check "gate.sh content fails a season file edited after the report, naming the season and both hashes" content_suite_hash_differs

# Each of the two engine checks builds its own tree, with its report made before the edits.
content_suite_ignores_the_tests() {
  make_gate_tree gtests
  report gtests pass
  put "$WORK/gtests/src/OcuRush" Test/T.cls 'Class T { }'
  put "$WORK/gtests/src/OcuRush" Test/U.cls 'Class U {}'
  run_content gtests
  [ "$RC" -eq 0 ] && out_has '^PASS content$'
}
check "gate.sh content passes after a file under src/OcuRush/Test was changed and another added" content_suite_ignores_the_tests
content_suite_engine_differs() {
  make_gate_tree gengine
  report gengine pass
  local old
  old=$(jq -r .engineHash "$WORK/gengine/content/fx/playthrough.json")
  put "$WORK/gengine/src/OcuRush" Engine/A.cls 'Class A { }'
  run_content gengine
  [ "$RC" -ne 0 ] && out_has "^content: fx: the report.s engine hash $old is not the source.s [0-9a-f]{64}; run ci/content-gate.sh <stack> fx\$" && out_has '^FAIL content$' && ! out_has 'hash [0-9a-f]{64} differs'
}
check "gate.sh content fails a source file edited after the report, with the engine-hash line that names both hashes and the season" content_suite_engine_differs

make_gate_tree gnoengine
report gnoengine pass "" none
content_suite_no_engine_hash() {
  run_content gnoengine
  [ "$RC" -ne 0 ] && out_has "^content: fx: the report.s engine hash  is not the source.s [0-9a-f]{64}; run ci/content-gate.sh <stack> fx\$" && out_has '^FAIL content$'
}
check "gate.sh content fails a report with no engineHash with the same line" content_suite_no_engine_hash

make_gate_tree gnone
content_suite_no_report() { run_content gnone; [ "$RC" -ne 0 ] && out_has '^content: fx: no playthrough\.json' && out_has '^FAIL content$'; }
check "gate.sh content fails a season with no report, naming the season" content_suite_no_report

make_gate_tree gfail
report gfail fail
content_suite_failed_report() { run_content gfail; [ "$RC" -ne 0 ] && out_has '^content: fx: the report.s result is fail, not pass$'; }
check "gate.sh content fails a report whose result is fail, naming the season" content_suite_failed_report

make_gate_tree gbad
printf 'not json' >"$WORK/gbad/content/fx/playthrough.json"
content_suite_bad_report() { run_content gbad; [ "$RC" -ne 0 ] && out_has '^content: fx: the report.s result is unreadable'; }
check "gate.sh content fails an unreadable report, naming the season" content_suite_bad_report

make_gate_tree gskip
report gskip pass
mkdir -p "$WORK/gskip/content/weather"
printf '[]' >"$WORK/gskip/content/weather/sample.json"
content_suite_skips_other_folders() { run_content gskip; [ "$RC" -eq 0 ] && out_has '^PASS content$'; }
check "gate.sh content skips a content folder that holds no season.json" content_suite_skips_other_folders

content_suite_prints_the_summary() {
  make_gate_tree gsummary
  report gsummary pass
  run_content gsummary
  [ "$RC" -eq 0 ] && out_has '^content: fx: literal: fx/season\.json \$$' \
    && out_has '^content: fx: timing advanceToReady: max 1\.5 s, target 2 s, limit 4 s$' \
    && out_has '^content: fx:   slowest 1\.5 s: game 2, day 3$' && out_has '^content: fx:   slowest 1\.1 s: game 1, day 2$' \
    && out_has '^content: fx: timing clickToApplied: max 0\.4 s, target 0\.5 s, limit 1 s$' \
    && out_has '^content: fx:   slowest 0\.4 s: game 1, day 1, scene late-truck, option wait$' \
    && out_has '^content: fx: timing reset: max 0\.3 s, target 1 s, limit 2 s$' && out_has '^content: fx:   slowest 0\.3 s: after game 2$' \
    && ! out_has 'elsewhere'
}
check "gate.sh content prints a passing season's literal fields and each timing with its slowest steps" content_suite_prints_the_summary
content_suite_prints_no_summary_for_a_failure() {
  make_gate_tree gnosummary
  report gnosummary pass
  put "$WORK/gnosummary/content/fx" scenes/a.json '{"a":2}'
  run_content gnosummary
  [ "$RC" -ne 0 ] && ! out_has 'literal:' && ! out_has 'timing '
}
check "gate.sh content prints no summary for a season that fails" content_suite_prints_no_summary_for_a_failure

# The inputs: art-ids.json and the samples the season names; each check builds its own tree, with its report made before the edit.
content_suite_inputs_line() {
  out_has "^content: fx: the report.s inputs hash $1 is not the inputs. [0-9a-f]{64}; run ci/content-gate.sh <stack> fx\$" && out_has '^FAIL content$' && ! out_has 'hash [0-9a-f]{64} differs' && ! out_has 'engine hash'
}
content_suite_sample_edited() {
  make_gate_tree gsample weather
  report gsample pass
  local old
  old=$(jq -r .inputsHash "$WORK/gsample/content/fx/playthrough.json")
  put "$WORK/gsample/content" weather/b.json 'another sample'
  run_content gsample
  [ "$RC" -ne 0 ] && content_suite_inputs_line "$old"
}
check "gate.sh content fails a weather sample the season names edited after the report, with the inputs line that names the season and both hashes" content_suite_sample_edited
content_suite_art_ids_edited() {
  make_gate_tree gart
  report gart pass
  local old
  old=$(jq -r .inputsHash "$WORK/gart/content/fx/playthrough.json")
  put "$WORK/gart/content" art-ids.json '["a","b","c"]'
  run_content gart
  [ "$RC" -ne 0 ] && content_suite_inputs_line "$old"
}
check "gate.sh content fails art-ids.json edited after the report, with the same line" content_suite_art_ids_edited
content_suite_unnamed_sample() {
  make_gate_tree gunnamed weather
  report gunnamed pass
  put "$WORK/gunnamed/content" weather/c.json 'another sample'
  put "$WORK/gunnamed/content" weather/d.json 'a new sample'
  run_content gunnamed
  [ "$RC" -eq 0 ] && out_has '^PASS content$'
}
check "gate.sh content passes after a sample no season names was edited and another added" content_suite_unnamed_sample
content_suite_missing_sample() {
  make_gate_tree gmissing weather
  report gmissing pass
  rm "$WORK/gmissing/content/weather/a.json"
  run_content gmissing
  [ "$RC" -ne 0 ] && out_has '^content: fx: the season.s inputs could not be hashed \(ci/season-hash\.sh failed\)$' && out_has '^FAIL content$'
}
check "gate.sh content fails a named sample whose file is missing with the could-not-be-hashed line that names the season" content_suite_missing_sample
content_suite_bad_sample_name() {
  make_gate_tree gbadname weather
  report gbadname pass
  put "$WORK/gbadname/content/fx" season.json '{"id":"fx","design":{"weather":[{"date":"2026-01-01","sample":"Bad_Name"}]}}'
  put "$WORK/gbadname/content" weather/Bad_Name.json 'sample'
  run_content gbadname
  [ "$RC" -ne 0 ] && out_has '^content: fx: the season.s inputs could not be hashed \(ci/season-hash\.sh failed\)$'
}
check "gate.sh content fails a sample name that is not kebab-case with the same line" content_suite_bad_sample_name
content_suite_old_report() {
  make_gate_tree gold
  report gold pass "" "" none
  run_content gold
  [ "$RC" -ne 0 ] && content_suite_inputs_line ""
}
check "gate.sh content fails a passing report with no inputsHash with the inputs line, its first hash empty" content_suite_old_report

# AD-17: a committed timing past its limit.
content_suite_timing_over() {
  make_gate_tree gover
  report gover pass
  jq '.timings.clickToApplied.max = 1.2' "$WORK/gover/content/fx/playthrough.json" >"$WORK/gover.json" && cp "$WORK/gover.json" "$WORK/gover/content/fx/playthrough.json"
  run_content gover
  [ "$RC" -ne 0 ] && out_has "^content: fx: the report.s timing clickToApplied reached 1\.2 s, past its limit of 1 s\$" && out_has '^FAIL content$' \
    && ! out_has 'timing advanceToReady' && ! out_has 'hash'
}
check "gate.sh content fails a passing report whose clickToApplied max is 1.2 s against its limit of 1 s, naming the season, the timing, its seconds and its limit" content_suite_timing_over
content_suite_timing_at_the_limit() {
  make_gate_tree glimit
  report glimit pass
  jq '.timings.clickToApplied.max = 1' "$WORK/glimit/content/fx/playthrough.json" >"$WORK/glimit.json" && cp "$WORK/glimit.json" "$WORK/glimit/content/fx/playthrough.json"
  run_content glimit
  [ "$RC" -eq 0 ] && out_has '^PASS content$'
}
check "gate.sh content passes a timing whose max equals its limit" content_suite_timing_at_the_limit
content_suite_two_timings_over() {
  make_gate_tree gtwo
  report gtwo pass
  jq '.timings.clickToApplied.max = 1.2 | .timings.reset.max = 2.5' "$WORK/gtwo/content/fx/playthrough.json" >"$WORK/gtwo.json" && cp "$WORK/gtwo.json" "$WORK/gtwo/content/fx/playthrough.json"
  run_content gtwo
  [ "$RC" -ne 0 ] && out_has "^content: fx: the report.s timing clickToApplied reached 1\.2 s, past its limit of 1 s\$" \
    && out_has "^content: fx: the report.s timing reset reached 2\.5 s, past its limit of 2 s\$" && ! out_has 'timing advanceToReady' && out_has '^FAIL content$' \
    && ! out_has 'literal:'
}
check "gate.sh content names every timing past its limit, one line each, and prints no summary for that season" content_suite_two_timings_over
# DW-145: a later effect that no game applied.
content_suite_later_unapplied() {
  make_gate_tree glater
  report glater pass
  jq '.later = [{option: "o-a", verb: "write-off-lot", applied: 1}, {option: "o-b", verb: "dry-lot", applied: 0}]' "$WORK/glater/content/fx/playthrough.json" >"$WORK/glater.json" && cp "$WORK/glater.json" "$WORK/glater/content/fx/playthrough.json"
  run_content glater
  [ "$RC" -ne 0 ] && out_has '^content: fx: the later effect of the option o-b was applied in no game$' && ! out_has 'option o-a' && out_has '^FAIL content$'
}
check "gate.sh content fails a passing report whose later row was applied in no game, naming the season and the option" content_suite_later_unapplied
content_suite_later_applied() {
  make_gate_tree glapp
  report glapp pass
  jq '.later = [{option: "o-a", verb: "write-off-lot", applied: 1}]' "$WORK/glapp/content/fx/playthrough.json" >"$WORK/glapp.json" && cp "$WORK/glapp.json" "$WORK/glapp/content/fx/playthrough.json"
  run_content glapp
  [ "$RC" -eq 0 ] && out_has '^PASS content$'
}
check "gate.sh content passes a report whose later rows were each applied" content_suite_later_applied
content_suite_no_samples() {
  make_gate_tree gsamples
  report gsamples pass
  jq '.timings.reset.max = "" | .timings.reset.samples = 0 | .timings.reset.slowest = []' "$WORK/gsamples/content/fx/playthrough.json" >"$WORK/gsamples.json" && cp "$WORK/gsamples.json" "$WORK/gsamples/content/fx/playthrough.json"
  run_content gsamples
  [ "$RC" -eq 0 ] && out_has '^content: fx: timing reset: no samples, target 1 s, limit 2 s$' && out_has '^PASS content$' && ! out_has 'past its limit'
}
check "gate.sh content prints a timing with no samples as such and does not count it past its limit" content_suite_no_samples

# --- content-gate.sh --------------------------------------------------------------------
TREE="$WORK/cg"
mkdir -p "$TREE/ci"
cp "$REPO/ci/content-gate.sh" "$REPO/ci/bounded.sh" "$REPO/ci/playthrough-report.sh" "$REPO/ci/season-hash.sh" "$TREE/ci/"
put "$TREE/content" art-ids.json '["a","b"]'
put "$TREE/content/fx" season.json '{"id":"fx"}'
put "$TREE/content/fx" scenes/a.json '{"a":1}'
put "$TREE/src/OcuRush" Engine/A.cls 'Class A {}'
put "$TREE/src/OcuRush" Test/T.cls 'Class T {}'
HOSTHASH=$(bash "$HASH" "$TREE/content/fx")
HOSTENGINE=$(bash "$HASH" "$TREE/src/OcuRush" Test)
HOSTINPUTS=$(bash "$HASH" --inputs "$TREE/content/fx")

# The docker shim answers the compose calls the script makes and logs every call.
SHIM="$WORK/shim"
mkdir -p "$SHIM"
cat >"$SHIM/docker" <<'SHIMEOF'
#!/usr/bin/env bash
echo "$*" >>"$SHIM_LOG"
[ "${1:-}" = compose ] || exit 2
shift
if [ "${1:-}" = -f ]; then shift 2; fi
if [ "${1:-}" = -p ]; then shift 2; fi
case "$*" in
  "exec -T iris true")
    [ -n "${SHIM_DOWN:-}" ] && exit 1
    exit 0
    ;;
  "port iris 52773") echo "0.0.0.0:$SHIM_PORT" ;;
  "exec -T iris iris session IRIS -U SC")
    input=$(cat)
    printf '%s\n----\n' "$input" >>"$SHIM_STDIN"
    if printf '%s' "$input" | grep -q PlayThrough; then
      [ -n "${SHIM_HANG:-}" ] && sleep "${SHIM_HANG_SECONDS:-30}"
      [ -f "$SHIM_REPORT" ] && { printf 'SC>\nREPORT='; cat "$SHIM_REPORT"; echo; }
    elif [ -n "${SHIM_WITHHELD:-}" ]; then
      echo "withheld: the capture held the service password"
    else
      printf '%s\n' "$input" | python3 -I "$SHIM_SESSIONPY"
    fi
    ;;
  cp\ iris:*)
    set -- $*
    cp "$SHIM_COPYSRC" "$3"
    ;;
  *)
    echo "docker shim: unexpected call: $*" >&2
    exit 2
    ;;
esac
SHIMEOF
chmod +x "$SHIM/docker"

# The session shim: what the iris session does with the lines of a capture, as far as the guard goes. The lines that build the text t
# are not run (the capture text is the words "a capture"); the line that asks OcuRush.Product.Gateway.SecretIn about t gets the answer
# in SHIM_SECRETIN (0 when unset), and every "If ok=<n> Write ..." or "If ok'=<n> Write ..." line, and a bare "Write t", is run as
# the script wrote it. So the shim prints what the real session would print for a SecretIn that answers 0, 1 or -1, and the guard of
# the script, not the shim, decides which text reaches the output. A line it cannot run is reported, so a changed guard cannot pass.
SESSIONPY="$SHIM/session.py"
cat >"$SESSIONPY" <<'PYEOF'
import os, re, sys

answer = int(os.environ.get("SHIM_SECRETIN", "0"))
ok = None
out = []

def write(arg):
    if arg == "t":
        out.append("a capture\n")
        return True
    m = re.fullmatch(r'"(.*)"(,!)?', arg)
    if m:
        out.append(m.group(1) + ("\n" if m.group(2) else ""))
        return True
    return False

for line in sys.stdin.read().splitlines():
    if re.fullmatch(r"Set ok=##class\(OcuRush\.Product\.Gateway\)\.SecretIn\(t\)", line):
        ok = answer
    elif line.startswith("If ok"):
        m = re.fullmatch(r"If ok(\x27?=)(-?\d+) Write (.*)", line)
        if not m:
            out.append("session shim: unsupported line: " + line + "\n")
            continue
        holds = ok is not None and ((ok == int(m.group(2))) == (m.group(1) == "="))
        if holds and not write(m.group(3)):
            out.append("session shim: unsupported write: " + line + "\n")
    elif line.startswith("Write "):
        if not write(line[6:]):
            out.append("session shim: unsupported write: " + line + "\n")
sys.stdout.write("".join(out))
PYEOF

# The stub web server: the status of each POST is the number in <dir>/seat.status, <dir>/game.status and <dir>/advance.status. POST /seat
# answers a fixed test token, as seated, or as queued at position 2 while <dir>/seat.queued exists; game and advance log a line SEATHEADER
# when the request carries the token. DELETE /seat logs a line DELETE and its path, and a line SEATHEADER when it carries the token, and answers
# the status in <dir>/delete.status.
SERVE="$WORK/serve"
mkdir -p "$SERVE"
SEATTOKEN=Tt0123456789abcdefghijklmnopqrstuvwxyz_-ABC
printf '200' >"$SERVE/seat.status"
printf '200' >"$SERVE/game.status"
printf '200' >"$SERVE/advance.status"
printf '200' >"$SERVE/delete.status"
PORTFILE="$WORK/port"
python3 -I -c '
import http.server, os, sys
root = sys.argv[1]
token = sys.argv[3]
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        name = "advance" if self.path.endswith("/day/advance") else "game" if self.path.endswith("/game") else "seat" if self.path.endswith("/seat") else None
        code = int(open(os.path.join(root, name + ".status")).read()) if name else 404
        with open(os.path.join(root, "requests.log"), "a") as log:
            log.write("POST " + self.path + "\n")
            if name in ("advance", "game") and self.headers.get("X-OcuRush-Seat") == token:
                log.write("SEATHEADER " + self.path + "\n")
        seat = "{\"status\":\"queued\",\"position\":2}" if os.path.exists(os.path.join(root, "seat.queued")) else "{\"status\":\"seated\",\"position\":null}"
        body = ("{\"token\":\"" + token + "\",\"seat\":" + seat + "}").encode() if name == "seat" and code == 200 else b"{\"stub\":true}"
        self.send_response(code)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)
    def do_DELETE(self):
        code = int(open(os.path.join(root, "delete.status")).read())
        with open(os.path.join(root, "requests.log"), "a") as log:
            log.write("DELETE " + self.path + "\n")
            if self.headers.get("X-OcuRush-Seat") == token:
                log.write("SEATHEADER " + self.path + "\n")
        body = b"{\"seat\":{\"status\":\"none\",\"position\":null}}"
        self.send_response(code)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)
    def log_message(self, *args):
        pass
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H)
open(sys.argv[2], "w").write(str(server.server_address[1]))
server.serve_forever()
' "$SERVE" "$PORTFILE" "$SEATTOKEN" >/dev/null 2>&1 &
SERVER_PID=$!
disown "$SERVER_PID"
for _ in $(seq 1 50); do
  [ -s "$PORTFILE" ] && break
  sleep 0.1
done
PORT=$(cat "$PORTFILE" 2>/dev/null)
[[ $PORT =~ ^[0-9]+$ ]] || {
  echo "content-gate.test: the stub server did not start" >&2
  exit 1
}
export SHIM_SESSIONPY="$SESSIONPY" SHIM_LOG="$WORK/shim.log" SHIM_STDIN="$WORK/shim.stdin" SHIM_PORT=$PORT SHIM_REPORT="$WORK/report.json" SHIM_COPYSRC="$WORK/copy-source.json"

# gate <args...>: runs the scratch copy of content-gate.sh with the shim first on PATH.
gate() {
  : >"$SHIM_LOG"
  : >"$SHIM_STDIN"
  : >"$SERVE/requests.log"
  OUT=$(cd "$WORK" && PATH="$SHIM:$PATH" bash "$TREE/ci/content-gate.sh" "$@" 2>&1)
  RC=$?
}
logged_calls() { grep -c . "$SHIM_LOG"; }

refuses() {
  gate "$@"
  [ "$RC" -eq 2 ] && [ "$(logged_calls)" -eq 0 ] && [ ! -s "$SERVE/requests.log" ]
}
check "content-gate.sh refuses no argument with exit 2 and calls nothing" refuses
check "content-gate.sh refuses a name that is not ocr-* (a dev slot's) with exit 2 and calls nothing" refuses c50-rush-a fx
check "content-gate.sh refuses a name that has only one ocr- part with exit 2 and calls nothing" refuses ocr-only fx
check "content-gate.sh refuses a season with no folder with exit 2 and calls nothing" refuses ocr-9-x nosuch
check "content-gate.sh refuses a season name with a slash with exit 2 and calls nothing" refuses ocr-9-x ../fx
check "content-gate.sh refuses three arguments with exit 2 and calls nothing" refuses ocr-9-x fx extra
refuses_dot_off_ci() { GITHUB_ACTIONS= refuses . fx && out_has "refusing '\.'"; }
check "content-gate.sh refuses . outside a GitHub Actions runner with exit 2 and calls nothing" refuses_dot_off_ci
refuses_a_slot_on_ci() { GITHUB_ACTIONS=true refuses c50-rush-a fx && out_has "refusing 'c50-rush-a'"; }
check "content-gate.sh refuses a dev slot's name on a GitHub Actions runner with exit 2 and calls nothing" refuses_a_slot_on_ci
refuses_a_lookalike_on_ci() { GITHUB_ACTIONS=true refuses OCR-3-0-x fx && out_has "refusing 'OCR-3-0-x'"; }
check "content-gate.sh refuses an upper-case ocr- look-alike on a GitHub Actions runner with exit 2 and calls nothing" refuses_a_lookalike_on_ci
refuses_dot_for_any_other_value() { GITHUB_ACTIONS=1 refuses . fx && out_has "refusing '\.'"; }
check "content-gate.sh refuses . when GITHUB_ACTIONS is 1, not true, with exit 2 and calls nothing" refuses_dot_for_any_other_value
# The host's inputs cannot be hashed: the art id list is moved aside for the run and put back before the assertions.
host_inputs_unhashable() {
  mv "$TREE/content/art-ids.json" "$WORK/art-ids.aside"
  gate ocr-9-x fx
  mv "$WORK/art-ids.aside" "$TREE/content/art-ids.json"
  [ "$RC" -eq 1 ] && out_has '^content-gate: the host hash of the inputs of content/fx failed$' && [ "$(logged_calls)" -eq 0 ] && [ ! -s "$SERVE/requests.log" ]
}
check "content-gate.sh exits 1 with the inputs line and calls nothing when the host's inputs cannot be hashed (no art-ids.json)" host_inputs_unhashable

# A report that passes with the host's hash.
report_json pass "$HOSTHASH" "$HOSTINPUTS" "$HOSTENGINE" >"$WORK/pass.json"
cp "$WORK/pass.json" "$SHIM_COPYSRC"
cp "$WORK/pass.json" "$SHIM_REPORT"

stops_after_the_captures() {
  printf '500' >"$SERVE/game.status"
  gate ocr-9-x fx
  printf '200' >"$SERVE/game.status"
  [ "$RC" -eq 1 ] && out_has 'POST /ocurush/api/game answered 500' \
    && out_has '^content-gate: the application errors of the day:$' && out_has "^content-gate: the last 40 rows of the production's event log:\$" \
    && out_has '^content-gate: the last 40 rows of the call log:$' && out_has '^content-gate: the last 40 rows of the engine log:$' \
    && [ "$(printf '%s\n' "$OUT" | grep -c '^  | a capture$')" -eq 4 ] \
    && grep -q 'ERRORS' "$SHIM_STDIN" && grep -q 'Ens_Util.Log' "$SHIM_STDIN" && grep -q 'OcuRush_Store.CallLog' "$SHIM_STDIN" && grep -q 'OcuRush_Engine.Log' "$SHIM_STDIN" \
    && [ "$(grep -c '^----$' "$SHIM_STDIN")" -eq 4 ] && ! grep -q PlayThrough "$SHIM_STDIN" \
    && [ "$(grep -c '^POST' "$SERVE/requests.log")" -eq 2 ] && [ ! -e "$TREE/content/fx/playthrough.json" ]
}
check "a first POST /game that answers 500 ends with exit 1 after the four captures and runs no play-through" stops_after_the_captures

# Every capture session builds its text, asks SecretIn about it and writes it only on 0.
every_capture_is_guarded() {
  awk '
    /^----$/ { if (!guard) bad++; guard = 0; blocks++; next }
    /SecretIn\(/ { if ($0 ~ /OcuRush\.Product\.Gateway\)\.SecretIn\(t\)/) guard = 1 }
    /Write/ { if (!guard || $0 !~ /^If ok=(0 Write t|1 Write "withheld: the capture held the service password",!|-1 Write "withheld: the service credential could not be read, so the capture was not checked",!)$/) bad++ }
    END { exit (bad > 0 || blocks != 4) }' "$SHIM_STDIN"
}
guarded_captures() {
  printf '500' >"$SERVE/game.status"
  gate ocr-9-x fx
  printf '200' >"$SERVE/game.status"
  [ "$RC" -eq 1 ] && every_capture_is_guarded
}
check "each of the four capture sessions calls SecretIn on its text and writes it only when that answers 0" guarded_captures

withheld_is_printed_as_is() {
  printf '500' >"$SERVE/game.status"
  SHIM_WITHHELD=1 gate ocr-9-x fx
  printf '200' >"$SERVE/game.status"
  [ "$RC" -eq 1 ] && [ "$(printf '%s\n' "$OUT" | grep -c '^  | withheld: the capture held the service password$')" -eq 4 ] && ! out_has 'a capture'
}
check "a capture session that answers withheld is printed as it is, four times, and the gate still exits 1" withheld_is_printed_as_is

# DW-111: the guard of each capture session, run by the session shim for a SecretIn that answers 1 and -1 (and 0 as the control).
secretin_answers() {
  printf '500' >"$SERVE/game.status"
  SHIM_SECRETIN=$1 gate ocr-9-x fx
  printf '200' >"$SERVE/game.status"
}
withheld_for_the_password() {
  secretin_answers 1
  [ "$RC" -eq 1 ] && [ "$(printf '%s\n' "$OUT" | grep -c '^  | withheld: the capture held the service password$')" -eq 4 ] \
    && [ "$(printf '%s\n' "$OUT" | grep -c 'withheld')" -eq 4 ] && ! out_has 'a capture' && ! out_has 'could not be read' && ! out_has 'session shim'
}
check "a SecretIn that answers 1 withholds each of the four captures with the password line and prints no capture text" withheld_for_the_password
withheld_for_an_unread_credential() {
  secretin_answers -1
  [ "$RC" -eq 1 ] && [ "$(printf '%s\n' "$OUT" | grep -c '^  | withheld: the service credential could not be read, so the capture was not checked$')" -eq 4 ] \
    && [ "$(printf '%s\n' "$OUT" | grep -c 'withheld')" -eq 4 ] && ! out_has 'a capture' && ! out_has 'held the service password' && ! out_has 'session shim'
}
check "a SecretIn that answers -1 withholds each of the four captures with the unread-credential line and prints no capture text" withheld_for_an_unread_credential
printed_when_nothing_is_found() {
  secretin_answers 0
  [ "$RC" -eq 1 ] && [ "$(printf '%s\n' "$OUT" | grep -c '^  | a capture$')" -eq 4 ] && ! out_has 'withheld' && ! out_has 'session shim'
}
check "a SecretIn that answers 0 prints each of the four captures and no withheld line" printed_when_nothing_is_found

stops_on_a_bad_advance() {
  printf '503' >"$SERVE/advance.status"
  gate ocr-9-x fx
  printf '200' >"$SERVE/advance.status"
  [ "$RC" -eq 1 ] && out_has 'POST /ocurush/api/day/advance answered 503' \
    && [ "$(grep -c '^----$' "$SHIM_STDIN")" -eq 4 ] && ! grep -q PlayThrough "$SHIM_STDIN" \
    && [ "$(grep -c '^POST' "$SERVE/requests.log")" -eq 3 ]
}
check "a first POST /day/advance that answers 503 ends with exit 1 after the four captures and runs no play-through" stops_on_a_bad_advance

stops_on_a_refused_seat() {
  printf '503' >"$SERVE/seat.status"
  gate ocr-9-x fx
  printf '200' >"$SERVE/seat.status"
  [ "$RC" -eq 1 ] && out_has 'POST /ocurush/api/seat answered 503, not 200 with a seat token' \
    && [ "$(grep -c '^----$' "$SHIM_STDIN")" -eq 4 ] && ! grep -q PlayThrough "$SHIM_STDIN" \
    && [ "$(grep -c '^POST' "$SERVE/requests.log")" -eq 1 ] && ! grep -q '^SEATHEADER' "$SERVE/requests.log" && ! grep -q '^DELETE' "$SERVE/requests.log"
}
check "a POST /seat that answers 503 ends with exit 1 after the four captures, sends no game, advance or delete (no seat was received) and runs no play-through" stops_on_a_refused_seat

passes_and_copies() {
  cp "$WORK/pass.json" "$SHIM_REPORT"
  rm -f "$TREE/content/fx/playthrough.json"
  gate ocr-9-x fx
  [ "$RC" -eq 0 ] && out_has '^content-gate: PASS fx$' && grep -q 'Run("fx"' "$SHIM_STDIN" \
    && [ "$(jq -r .result "$TREE/content/fx/playthrough.json")" = pass ] \
    && [ "$(jq -r .hash "$TREE/content/fx/playthrough.json")" = "$HOSTHASH" ] \
    && [ "$(jq -r .engineHash "$TREE/content/fx/playthrough.json")" = "$HOSTENGINE" ] \
    && [ "$(jq -r .inputsHash "$TREE/content/fx/playthrough.json")" = "$HOSTINPUTS" ] \
    && out_has "^content-gate: .*the hash of its inputs .* is $HOSTINPUTS\$" \
    && out_has '^content-gate: 4\. the report.s hash, inputs hash and engine hash are the host.s$' \
    && out_has '^content-gate: literal: fx/season\.json \$$' && out_has '^content-gate: timing advanceToReady: max 1\.5 s, target 2 s, limit 4 s$' \
    && out_has '^content-gate:   slowest 1\.5 s: game 2, day 3$' && out_has '^content-gate:   slowest 0\.3 s: after game 2$' \
    && [ "$(grep -c '^POST' "$SERVE/requests.log")" -eq 3 ] \
    && [ "$(grep -c '^SEATHEADER' "$SERVE/requests.log")" -eq 3 ] && ! printf '%s' "$OUT" | grep -q -F -- "$SEATTOKEN" \
    && [ "$(grep -c '^DELETE /ocurush/api/seat$' "$SERVE/requests.log")" -eq 1 ] && [ "$(tail -n 2 "$SERVE/requests.log" | head -1)" = "DELETE /ocurush/api/seat" ] \
    && out_has '^content-gate: 5\. the seat was given up$' && ! out_has 'could not be given up' \
    && grep -q -F -- "-p ocr-9-x" "$SHIM_LOG" && grep -q -F -- "cp iris:/opt/ocurush/content/fx/playthrough.json" "$SHIM_LOG"
}
check "a 200 for the seat, the game and the advance, with the seat header on the last two and on the seat's release after them, the token printed nowhere, and a passing report with the host's hash, inputs hash and engine hash end with exit 0, the host's inputs hash and the summary printed, the report copied and the seat given up once" passes_and_copies

prints_each_fault() {
  rm -f "$TREE/content/fx/playthrough.json"
  printf '{"season":"fx","hash":"%s","result":"fail","games":1,"faults":["the option a was never taken","the scene b is unreachable"],"fingerprint":"starting"}' "$HOSTHASH" >"$SHIM_REPORT"
  gate ocr-9-x fx
  rm -f "$SHIM_REPORT"
  [ "$RC" -eq 1 ] && out_has '^content-gate: fault: the option a was never taken$' && out_has '^content-gate: fault: the scene b is unreachable$' \
    && out_has '^content-gate: FAIL fx$' && [ ! -e "$TREE/content/fx/playthrough.json" ]
}
check "a failed report prints each fault, exits 1 and copies nothing" prints_each_fault

stale_stack_fails() {
  rm -f "$TREE/content/fx/playthrough.json"
  printf '{"season":"fx","hash":"%064d","result":"pass","games":3,"faults":[],"fingerprint":"starting"}' 7 >"$SHIM_REPORT"
  gate ocr-9-x fx
  [ "$RC" -eq 1 ] && out_has 'the stack was built from other content; rebuild it' && [ ! -e "$TREE/content/fx/playthrough.json" ] \
    && ! grep -q 'cp iris:' "$SHIM_LOG"
}
check "a report with another hash fails with 'the stack was built from other content; rebuild it' and copies nothing" stale_stack_fails

stale_failed_report_says_rebuild() {
  rm -f "$TREE/content/fx/playthrough.json"
  printf '{"season":"fx","hash":"%064d","result":"fail","games":1,"faults":["a fault"],"fingerprint":"starting"}' 7 >"$SHIM_REPORT"
  gate ocr-9-x fx
  [ "$RC" -eq 1 ] && out_has 'the stack was built from other content; rebuild it' && ! out_has 'did not pass' \
    && [ ! -e "$TREE/content/fx/playthrough.json" ]
}
check "a failed report with another hash also says the stack was built from other content" stale_failed_report_says_rebuild

stale_engine_fails() {
  rm -f "$TREE/content/fx/playthrough.json"
  report_json pass "$HOSTHASH" "$HOSTINPUTS" "$(printf '%064d' 7)" >"$SHIM_REPORT"
  gate ocr-9-x fx
  [ "$RC" -eq 1 ] && out_has "the stack was built from other source; rebuild it" && ! out_has 'PASS fx' && [ ! -e "$TREE/content/fx/playthrough.json" ] \
    && ! grep -q 'cp iris:' "$SHIM_LOG"
}
check "a report with another engineHash fails with 'the stack was built from other source; rebuild it' and copies nothing" stale_engine_fails

stale_engine_of_a_failed_report_fails() {
  rm -f "$TREE/content/fx/playthrough.json"
  printf '{"season":"fx","hash":"%s","engineHash":"%064d","result":"fail","games":1,"faults":["a fault"],"fingerprint":"starting"}' "$HOSTHASH" 7 >"$SHIM_REPORT"
  gate ocr-9-x fx
  [ "$RC" -eq 1 ] && out_has 'the stack was built from other source; rebuild it' && ! out_has 'did not pass' && [ ! -e "$TREE/content/fx/playthrough.json" ]
}
check "a failed report with another engineHash also says the stack was built from other source" stale_engine_of_a_failed_report_fails

missing_engine_hash_fails() {
  rm -f "$TREE/content/fx/playthrough.json"
  report_json pass "$HOSTHASH" "$HOSTINPUTS" "" >"$SHIM_REPORT"
  gate ocr-9-x fx
  [ "$RC" -eq 1 ] && out_has "the stack was built from other source; rebuild it" && [ ! -e "$TREE/content/fx/playthrough.json" ]
}
check "a passing report with no engineHash fails the same way and copies nothing" missing_engine_hash_fails

stale_inputs_fails() {
  rm -f "$TREE/content/fx/playthrough.json"
  report_json pass "$HOSTHASH" "$(printf '%064d' 7)" "$HOSTENGINE" >"$SHIM_REPORT"
  gate ocr-9-x fx
  [ "$RC" -eq 1 ] && out_has "^content-gate: 4\. the report.s inputs hash 0{63}7 is not the host.s $HOSTINPUTS: the stack was built from other content; rebuild it\$" \
    && ! out_has 'PASS fx' && [ ! -e "$TREE/content/fx/playthrough.json" ] && ! grep -q 'cp iris:' "$SHIM_LOG"
}
check "a passing report with another inputsHash fails with the inputs line and copies nothing" stale_inputs_fails

stale_inputs_of_a_failed_report_fails() {
  rm -f "$TREE/content/fx/playthrough.json"
  report_json fail "$HOSTHASH" "$(printf '%064d' 7)" "$HOSTENGINE" >"$SHIM_REPORT"
  gate ocr-9-x fx
  [ "$RC" -eq 1 ] && out_has "the report.s inputs hash 0{63}7 is not the host.s" && ! out_has 'did not pass' && [ ! -e "$TREE/content/fx/playthrough.json" ]
}
check "a failed report with another inputsHash also says the stack was built from other content" stale_inputs_of_a_failed_report_fails

missing_inputs_hash_fails() {
  rm -f "$TREE/content/fx/playthrough.json"
  report_json pass "$HOSTHASH" "" "$HOSTENGINE" >"$SHIM_REPORT"
  gate ocr-9-x fx
  [ "$RC" -eq 1 ] && out_has "the report.s inputs hash  is not the host.s $HOSTINPUTS" && [ ! -e "$TREE/content/fx/playthrough.json" ]
}
check "a passing report with no inputsHash fails the same way and copies nothing" missing_inputs_hash_fails

no_report_fails() {
  rm -f "$SHIM_REPORT" "$TREE/content/fx/playthrough.json"
  gate ocr-9-x fx
  [ "$RC" -eq 1 ] && out_has 'the play-through gave no report' && [ ! -e "$TREE/content/fx/playthrough.json" ]
}
check "a session that prints no report fails and copies nothing" no_report_fails

down_stack_fails() {
  SHIM_DOWN=1 gate ocr-9-x fx
  [ "$RC" -eq 1 ] && out_has 'is not running' && [ "$(grep -c '^POST' "$SERVE/requests.log")" -eq 0 ]
}
check "a stack that is not running fails before any request" down_stack_fails

current_folder_project() {
  cp "$WORK/pass.json" "$SHIM_REPORT"
  rm -f "$TREE/content/fx/playthrough.json"
  GITHUB_ACTIONS=true gate . fx
  [ "$RC" -eq 0 ] && ! grep -q -E -- '-f |-p ' "$SHIM_LOG" && grep -q -F -- "compose port iris 52773" "$SHIM_LOG" && [ -s "$TREE/content/fx/playthrough.json" ]
}
check "on a GitHub Actions runner the stack . addresses the compose project of the current folder, with no -f or -p" current_folder_project

hung_play_through_hits_the_time_limit() {
  cp "$WORK/pass.json" "$SHIM_REPORT"
  rm -f "$TREE/content/fx/playthrough.json"
  local started=$SECONDS
  SHIM_HANG=1 OCR_CONTENT_GATE_TIMEOUT=2 gate ocr-9-x fx
  local took=$((SECONDS - started))
  [ "$RC" -eq 1 ] && out_has 'passed its time limit of 2 seconds' && ! out_has 'PASS fx' && [ ! -e "$TREE/content/fx/playthrough.json" ] \
    && grep -q PlayThrough "$SHIM_STDIN" && [ "$took" -lt 15 ]
}
check "a play-through that runs past OCR_CONTENT_GATE_TIMEOUT ends with exit 1 and the time-limit line, copies nothing and returns within 15 seconds" hung_play_through_hits_the_time_limit

gives_the_seat_up_after_a_failed_play_through() {
  rm -f "$TREE/content/fx/playthrough.json"
  printf '{"season":"fx","hash":"%s","result":"fail","games":1,"faults":["a fault"],"fingerprint":"starting"}' "$HOSTHASH" >"$SHIM_REPORT"
  gate ocr-9-x fx
  rm -f "$SHIM_REPORT"
  [ "$RC" -eq 1 ] && [ "$(grep -c '^DELETE /ocurush/api/seat$' "$SERVE/requests.log")" -eq 1 ] && [ "$(grep -c '^SEATHEADER /ocurush/api/seat$' "$SERVE/requests.log")" -eq 1 ] \
    && [ "$(tail -n 1 "$SERVE/requests.log")" = "SEATHEADER /ocurush/api/seat" ] && ! out_has 'the seat was given up' && ! printf '%s' "$OUT" | grep -q -F -- "$SEATTOKEN"
}
check "a play-through that fails ends with exit 1 and the seat given up once, with the token's header and no printed token" gives_the_seat_up_after_a_failed_play_through

gives_the_seat_up_after_a_stale_report() {
  rm -f "$TREE/content/fx/playthrough.json"
  printf '{"season":"fx","hash":"%064d","result":"pass","games":3,"faults":[],"fingerprint":"starting"}' 7 >"$SHIM_REPORT"
  gate ocr-9-x fx
  [ "$RC" -eq 1 ] && [ "$(grep -c '^DELETE /ocurush/api/seat$' "$SERVE/requests.log")" -eq 1 ] && ! out_has 'the seat was given up'
}
check "a report of other content ends with exit 1 and the seat given up once" gives_the_seat_up_after_a_stale_report

gives_the_seat_up_after_the_time_limit() {
  cp "$WORK/pass.json" "$SHIM_REPORT"
  rm -f "$TREE/content/fx/playthrough.json"
  SHIM_HANG=1 OCR_CONTENT_GATE_TIMEOUT=2 gate ocr-9-x fx
  [ "$RC" -eq 1 ] && out_has 'passed its time limit of 2 seconds' && [ "$(grep -c '^DELETE /ocurush/api/seat$' "$SERVE/requests.log")" -eq 1 ] \
    && [ "$(grep -c '^SEATHEADER /ocurush/api/seat$' "$SERVE/requests.log")" -eq 1 ] && ! printf '%s' "$OUT" | grep -q -F -- "$SEATTOKEN"
}
check "a play-through that passes the time limit ends with exit 1 and the seat given up once" gives_the_seat_up_after_the_time_limit

a_queued_gate_stops_before_the_game_and_gives_its_place_up() {
  : >"$SERVE/seat.queued"
  gate ocr-9-x fx
  rm -f "$SERVE/seat.queued"
  [ "$RC" -eq 1 ] && out_has "^content-gate: 3\. the stack's seat is taken: queued at position 2; free it and run again\$" \
    && [ "$(grep -c '^POST' "$SERVE/requests.log")" -eq 1 ] && grep -q '^POST /ocurush/api/seat$' "$SERVE/requests.log" && ! grep -q '/game' "$SERVE/requests.log" \
    && [ "$(grep -c '^DELETE /ocurush/api/seat$' "$SERVE/requests.log")" -eq 1 ] && [ "$(grep -c '^SEATHEADER /ocurush/api/seat$' "$SERVE/requests.log")" -eq 1 ] \
    && ! grep -q PlayThrough "$SHIM_STDIN" && [ ! -s "$SHIM_STDIN" ] && ! out_has 'the seat was given up' && ! printf '%s' "$OUT" | grep -q -F -- "$SEATTOKEN" \
    && [ ! -e "$TREE/content/fx/playthrough.json" ]
}
check "a POST /seat that answers 200 as queued ends with exit 1 and the queue line, sends no game or advance, runs no session and gives its place up once" a_queued_gate_stops_before_the_game_and_gives_its_place_up

a_failed_release_is_printed_and_changes_no_exit_code() {
  cp "$WORK/pass.json" "$SHIM_REPORT"
  rm -f "$TREE/content/fx/playthrough.json"
  printf '500' >"$SERVE/delete.status"
  gate ocr-9-x fx
  printf '200' >"$SERVE/delete.status"
  [ "$RC" -eq 0 ] && out_has '^content-gate: the seat could not be given up \(HTTP 500\)$' && out_has '^content-gate: PASS fx$' && ! out_has 'the seat was given up' \
    && [ "$(grep -c '^DELETE /ocurush/api/seat$' "$SERVE/requests.log")" -eq 1 ] && ! printf '%s' "$OUT" | grep -q -F -- "$SEATTOKEN"
}
check "a release that answers 500 is printed as 'the seat could not be given up (HTTP 500)', is sent once, and leaves the passing exit code" a_failed_release_is_printed_and_changes_no_exit_code

a_failed_release_leaves_a_failing_exit_code() {
  rm -f "$TREE/content/fx/playthrough.json"
  printf '{"season":"fx","hash":"%s","result":"fail","games":1,"faults":["a fault"],"fingerprint":"starting"}' "$HOSTHASH" >"$SHIM_REPORT"
  printf '500' >"$SERVE/delete.status"
  gate ocr-9-x fx
  printf '200' >"$SERVE/delete.status"
  rm -f "$SHIM_REPORT"
  [ "$RC" -eq 1 ] && out_has '^content-gate: the seat could not be given up \(HTTP 500\)$' && out_has '^content-gate: FAIL fx$'
}
check "a release that answers 500 after a failed play-through is printed and leaves exit 1" a_failed_release_leaves_a_failing_exit_code

an_unapplied_later_effect_is_refused_and_nothing_is_copied() {
  jq -c '.later = [{option: "o-a", verb: "keep", applied: 2}, {option: "o-b", verb: "dry", applied: 0}]' "$WORK/pass.json" >"$SHIM_REPORT"
  rm -f "$TREE/content/fx/playthrough.json"
  gate ocr-9-x fx
  cp "$WORK/pass.json" "$SHIM_REPORT"
  [ "$RC" -eq 1 ] && out_has '^content-gate: 4\. the later effect of the option o-b was applied in no game; nothing was copied$' && ! out_has 'option o-a' \
    && out_has '^content-gate: FAIL fx$' && ! out_has 'PASS fx' && [ ! -e "$TREE/content/fx/playthrough.json" ] && ! grep -q 'cp iris:' "$SHIM_LOG" \
    && [ "$(grep -c '^DELETE /ocurush/api/seat$' "$SERVE/requests.log")" -eq 1 ] && ! out_has 'the seat was given up' && ! printf '%s' "$OUT" | grep -q -F -- "$SEATTOKEN"
}
check "a passing report whose later list holds an effect applied in no game is refused with the option's line, exit 1, nothing copied and the seat given up once" an_unapplied_later_effect_is_refused_and_nothing_is_copied

a_report_whose_later_effects_were_all_applied_is_copied() {
  jq -c '.later = [{option: "o-a", verb: "keep", applied: 2}]' "$WORK/pass.json" >"$SHIM_REPORT"
  rm -f "$TREE/content/fx/playthrough.json"
  gate ocr-9-x fx
  cp "$WORK/pass.json" "$SHIM_REPORT"
  [ "$RC" -eq 0 ] && out_has '^content-gate: PASS fx$' && [ -s "$TREE/content/fx/playthrough.json" ] && ! out_has 'applied in no game'
}
check "a passing report whose later effects were each applied is copied" a_report_whose_later_effects_were_all_applied_is_copied

# TERM while the play-through runs: the script ends its children, sends one DELETE with the token, copies nothing, exits 143 within 10 seconds and leaves no process of its
# own behind: neither the shim's sleep nor the time watchdog of run_bounded, whose sleep is the gate's limit (a value used by no other case, 431). The test ends whatever
# process of the gate's tree is still running when it returns, whether it passed or failed. (A background job of a non-interactive shell ignores INT, so only TERM is sent.)
# gate_tree <pid>: the pid and its descendants.
gate_tree() {
  local child
  for child in $(pgrep -P "$1" 2>/dev/null); do
    gate_tree "$child"
  done
  echo "$1"
}
a_terminated_gate_gives_the_seat_up_once_and_leaves_nothing_running() {
  cp "$WORK/pass.json" "$SHIM_REPORT"
  rm -f "$TREE/content/fx/playthrough.json"
  : >"$SHIM_LOG"
  : >"$SHIM_STDIN"
  : >"$SERVE/requests.log"
  (cd "$WORK" && SHIM_HANG=1 SHIM_HANG_SECONDS=37 OCR_CONTENT_GATE_TIMEOUT=431 PATH="$SHIM:$PATH" exec bash "$TREE/ci/content-gate.sh" ocr-9-x fx >"$WORK/term.out" 2>&1) &
  local gpid=$! tries=0 started=$SECONDS rc tree left p ok=1
  while ! grep -q PlayThrough "$SHIM_STDIN" && [ "$tries" -lt 100 ]; do
    sleep 0.1
    tries=$((tries + 1))
  done
  tree=$(gate_tree "$gpid" | grep -v -x "$gpid")
  if grep -q PlayThrough "$SHIM_STDIN"; then
    kill -TERM "$gpid"
  else
    echo "the play-through never started"
    ok=0
    kill -KILL "$gpid" 2>/dev/null
  fi
  wait "$gpid"
  rc=$?
  local took=$((SECONDS - started))
  # what is left of the gate's tree a second after it ended (a process just ended may still be listed for a moment)
  tries=0
  while :; do
    left=
    for p in $tree; do
      kill -0 "$p" 2>/dev/null && left="$left $p"
    done
    [ -n "$left" ] && [ "$tries" -lt 10 ] || break
    sleep 0.1
    tries=$((tries + 1))
  done
  if [ -n "$left" ]; then
    echo "left running:$left"
    # shellcheck disable=SC2086
    kill -KILL $left 2>/dev/null
    ok=0
  fi
  [ "$ok" -eq 1 ] && [ "$rc" -eq 143 ] && [ "$took" -lt 10 ] && [ "$(grep -c '^DELETE /ocurush/api/seat$' "$SERVE/requests.log")" -eq 1 ] \
    && [ "$(grep -c '^SEATHEADER /ocurush/api/seat$' "$SERVE/requests.log")" -eq 1 ] && [ ! -e "$TREE/content/fx/playthrough.json" ] \
    && ! grep -q 'cp iris:' "$SHIM_LOG" && ! pgrep -f 'sleep 37' >/dev/null && ! pgrep -f 'sleep 431' >/dev/null && ! pgrep -f "$TREE/ci/content-gate.sh" >/dev/null \
    && ! grep -q -F -- "$SEATTOKEN" "$WORK/term.out" \
    || { echo "rc=$rc took=$took"; cat "$WORK/term.out"; return 1; }
}
check "a TERM during the play-through ends the gate with exit 143 within 10 seconds, one DELETE with the seat's token, nothing copied and no child left running" a_terminated_gate_gives_the_seat_up_once_and_leaves_nothing_running

bad_time_limit_is_refused() {
  OCR_CONTENT_GATE_TIMEOUT=abc gate ocr-9-x fx
  [ "$RC" -eq 2 ] && out_has 'OCR_CONTENT_GATE_TIMEOUT must be a positive number of seconds' && [ "$(logged_calls)" -eq 0 ] && [ ! -s "$SERVE/requests.log" ]
}
check "an OCR_CONTENT_GATE_TIMEOUT that is not a positive number exits 2 with its line and calls docker never" bad_time_limit_is_refused

finish
