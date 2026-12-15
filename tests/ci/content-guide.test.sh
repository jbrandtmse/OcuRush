#!/usr/bin/env bash
# docs/content-guide.md against the code that enforces what it says (Story 5.1b). Each list the guide gives is compared as a set with the
# list in the code, and the test fails on a member that is on only one side:
#   - the closed vocabularies (event kinds, moods, conditions with their kinds and day bounds, slots of each kind, verbs with their kinds and
#     parameters, parameter ranges, the later verbs and later slots), read from the XData Vocabulary of src/OcuRush/Content/Vocabulary.cls;
#   - the art ids, read from content/art-ids.json;
#   - the fields of each object of the season and scene files (name, whether it is required, and its limit, which must be the code's exactly
#     and absent where the code gives none), read from the Property lines of the schema classes in src/OcuRush/Content (a JSON field name is
#     the property's %JSONFIELDNAME, and a property that is not in the JSON file is left out); every schema class (a %JSON.Adaptor class of
#     that folder) has a field table, except the recorded weather sample's classes, which NOTDOCUMENTED names;
#   - the text fields of each object that has narrative text and whether it may hold slots (the NARRATIVE and SLOTTED parameters);
#   - the numbers the guide gives, every time it gives them (an option count, an overnight line's limit, the id prefix's length, the weather
#     sample's hours and address), read from Loader.cls and Effect.cls;
#   - the example scene, which is jq-equal to content/fixture-3day/scenes/supplier-late-truck.json;
#   - the reload's usage line, its timeout default and its exit codes, read from ci/content-reload.sh, which is also run with no argument;
#   - what "Before you save" says the content gate covers: it names content/art-ids.json and the weather samples, it gives no sentence that the
#     season's hash covers its own folder only, and every number of slowest steps the guide gives is PlayThrough's SLOWEST.
# Each comparison is also tried on scratch copies that break it, on the code's side and on the guide's (a verb removed, an art id added, a slot
# renamed, a guide row deleted, a number or a limit changed), and must fail naming the list. No Docker and no instance.
# Needs: bash, awk, sed, jq.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO" || exit 1
export LC_ALL=C
TAB=$'\t'

GUIDE=docs/content-guide.md
VOCAB=src/OcuRush/Content/Vocabulary.cls
ART=content/art-ids.json
CONTENT=src/OcuRush/Content
LOADER=$CONTENT/Loader.cls
EFFECT=$CONTENT/Effect.cls
RELOAD=ci/content-reload.sh
EXAMPLE=content/fixture-3day/scenes/supplier-late-truck.json
PLAYTHROUGH=src/OcuRush/Engine/PlayThrough.cls
CUT=src/OcuRush/Test/RushWeekCut.cls
GENERATOR=src/OcuRush/Season/Generator.cls
ADVANCE=src/OcuRush/Engine/Advance.cls
CONTENT_GATE=ci/content-gate.sh
GATE=ci/gate.sh

# vocab_json <Vocabulary.cls>: the JSON of the class's XData Vocabulary.
vocab_json() {
  awk '/^XData Vocabulary/ { x = 1; next } x == 1 && /^\{$/ { x = 2; next } x == 2 { print; if ($0 == "}") exit }' "$1"
}

# table <guide> <heading line>: the data rows of the first table under that exact heading line, one per line, cells separated by a tab,
# with the backticks removed and the spaces around each cell and around each comma inside a cell removed.
table() {
  awk -v h="$2" '
    /^#/ { on = ($0 == h); n = 0; next }
    on && /^\|/ {
      n++
      if (n <= 2) next
      line = $0
      sub(/^\| */, "", line)
      sub(/ *\|$/, "", line)
      gsub(/`/, "", line)
      m = split(line, c, / *\| */)
      out = c[1]
      for (i = 2; i <= m; i++) out = out "\t" c[i]
      gsub(/ *, */, ",", out)
      print out
    }' "$1"
}

# sortlist: the comma-separated list on standard input, its members sorted, joined by commas again.
sortlist() { tr ',' '\n' | sort | paste -sd, -; }

# sortcol <n>: the tab-separated lines on standard input with the comma-separated list of column <n> sorted.
sortcol() {
  local n=$1 a b c d
  while IFS=$'\t' read -r a b c d; do
    case $n in
      2) b=$(sortlist <<<"$b") ;;
      3) c=$(sortlist <<<"$c") ;;
    esac
    printf '%s\t%s\t%s\t%s\n' "$a" "$b" "$c" "$d" | sed -E "s/${TAB}+\$//"
  done
}

# same <label> <code list> <guide list>: both lists are one line per member, compared as sorted sets; names the members that are on one side only.
same() {
  local label=$1 want have only_code only_guide
  want=$(sort <<<"$2")
  have=$(sort <<<"$3")
  [ -n "$want" ] || { echo "$label: nothing was read from the code"; return 1; }
  [ -n "$have" ] || { echo "$label: nothing was read from the guide"; return 1; }
  [ "$want" = "$have" ] && return 0
  only_code=$(comm -23 <(printf '%s\n' "$want") <(printf '%s\n' "$have") | tr '\t\n' '| ')
  only_guide=$(comm -13 <(printf '%s\n' "$want") <(printf '%s\n' "$have") | tr '\t\n' '| ')
  echo "$label: the guide and the code differ; only in the code: ${only_code:-none}; only in the guide: ${only_guide:-none}"
  return 1
}

# The vocabularies. Each takes <guide> <Vocabulary.cls> <art-ids.json>.
kinds_agree() { same "event kinds" "$(vocab_json "$2" | jq -r '.kinds[]')" "$(table "$1" '### Event kinds' | cut -f1)"; }
moods_agree() { same "moods" "$(vocab_json "$2" | jq -r '.moods[]')" "$(table "$1" '### Moods' | cut -f1)"; }
conditions_agree() {
  same "conditions, their event kinds, day bounds and what they take" \
    "$(vocab_json "$2" | jq -r '.conditions | to_entries[] | "\(.key)\t\(.value.kinds | map(if . == "*" then "every kind" else . end) | join(","))\t\(.value.day // "none")\t\(.value.takes // "value")"' | sortcol 2)" \
    "$(table "$1" '### Conditions' | sortcol 2)"
}
slots_agree() {
  same "slots of each event kind" \
    "$(vocab_json "$2" | jq -r '.slots | to_entries[] | "\(.key)\t\(.value | join(","))"' | sortcol 2)" \
    "$(table "$1" '### Slots' | sortcol 2)"
}
verbs_agree() {
  same "verbs, their event kinds and parameters" \
    "$(vocab_json "$2" | jq -r '.verbs | to_entries[] | "\(.key)\t\(.value.kinds | join(","))\t\(.value.params | to_entries | map("\(.key):\(.value)") | join(","))"' | sortcol 2 | sortcol 3)" \
    "$(table "$1" '### Verbs' | cut -f1-3 | sed -E 's/ \(([a-z]+)\)/:\1/g' | sortcol 2 | sortcol 3)"
}
ranges_agree() {
  same "parameter ranges" \
    "$(vocab_json "$2" | jq -r '.paramTypes | to_entries[] | "\(.key)\t\(.value.min)\t\(.value.max)"')" \
    "$(table "$1" '### Parameter ranges')"
}
later_verbs_agree() { same "later verbs" "$(vocab_json "$2" | jq -r '.later.verbs[]')" "$(table "$1" '### Later verbs' | cut -f1)"; }
later_slots_agree() { same "later slots" "$(vocab_json "$2" | jq -r '.later.slots[]')" "$(table "$1" '### Later slots' | cut -f1)"; }
figures_agree() { same "day-0 figures" "$(vocab_json "$2" | jq -r '.figures[]')" "$(table "$1" '### Day-0 figures' | cut -f1)"; }
# ids_agree <guide> <Generator.cls>: the id patterns the guide gives, <idPrefix>-<kind>-<nnn>, are the kinds the generator writes (the "-KIND-" strings of its Python), each of them.
ids_agree() {
  same "ids the generator writes" \
    "$(grep -o -E '"-[A-Z]+-"' "$2" | tr -d '"' | sort -u)" \
    "$(grep -o -E '<idPrefix>-[A-Z]+-<nnn>' "$1" | sed -E 's/^<idPrefix>//; s/<nnn>$//' | sort -u)"
}
art_agree() { same "art ids" "$(jq -r '.[]' "$3")" "$(table "$1" '### Art ids' | cut -f1)"; }

# The fields of the objects of the season and scene files: <schema class>|<the guide's heading>.
OBJECTS='Season|The season object
Day|A day
Design|The design
Forecast|A forecast
Truck|A designed truck
Lot|A designed lot
DayZeroException|A day-0 exception
LateTruck|A late truck
WeatherDay|A weather day
Rules|The rules
Slip|The slip rule
Humidity|The humidity rule
Score|The score rule
Scene|The scene
Trigger|The trigger
Condition|A condition
Option|An option
Effect|An effect'

# class_fields <class file>: one line for each field of the JSON file the class reads: its JSON name, yes or no for required, and the limit
# the class gives it ("at least n", "at most n", "n to m", "up to n characters", "up to n characters each", or nothing), separated by tabs.
class_fields() {
  awk '
    /^Property / {
      line = $0
      if (line ~ /%JSONINCLUDE = "NONE"/) next
      name = $2
      if (match(line, /%JSONFIELDNAME = "[^"]*"/)) {
        name = substr(line, RSTART, RLENGTH)
        sub(/^.*= "/, "", name)
        sub(/"$/, "", name)
      }
      req = (line ~ /\[ Required \]/) ? "yes" : "no"
      mn = ""; mx = ""; ml = ""
      if (match(line, /MINVAL = [0-9]+/)) { mn = substr(line, RSTART, RLENGTH); gsub(/[^0-9]/, "", mn) }
      if (match(line, /MAXVAL = [0-9]+/)) { mx = substr(line, RSTART, RLENGTH); gsub(/[^0-9]/, "", mx) }
      if (match(line, /MAXLEN = [0-9]+/)) { ml = substr(line, RSTART, RLENGTH); gsub(/[^0-9]/, "", ml) }
      lim = ""
      if (mn != "" && mx != "") lim = mn " to " mx
      else if (mn != "") lim = "at least " mn
      else if (mx != "") lim = "at most " mx
      else if (ml != "") lim = "up to " ml " characters" ((line ~ / As list Of /) ? " each" : "")
      print name "\t" req "\t" lim
    }' "$1"
}

# fields_agree <guide> <class> <heading>: the guide's table of the object has the class's fields and each one's required flag, and the first
# limit phrase of each field's Limit cell ("at least n", "at most n", "n to m", "up to n characters", with " each" for a list) is the class's
# limit exactly, or there is none where the class gives none.
fields_agree() {
  local guide=$1 class=$2 head=$3 want have rc=0 name limit cell given
  want=$(class_fields "$CONTENT/$class.cls")
  have=$(table "$guide" "### $head")
  [ -n "$want" ] || { echo "fields of $class: no property was read from $CONTENT/$class.cls"; return 1; }
  same "fields of $class (the guide's table '$head')" "$(cut -f1,2 <<<"$want")" "$(cut -f1,3 <<<"$have" | sed -E 's/\tno,but needed by every condition that takes (a value|an option)$/\tno/')" || rc=1
  while IFS=$'\t' read -r name _ limit; do
    cell=$(awk -F'\t' -v n="$name" '$1 == n { print $4 }' <<<"$have")
    given=$(grep -o -E '(at least|at most) [0-9]+|[0-9]+ to [0-9]+|up to [0-9]+ characters( each)?' <<<"$cell" | head -1)
    [ "$given" = "$limit" ] || { echo "fields of $class: the guide's limit of '$name' is '${given:-none}', not the code's '${limit:-none}'"; rc=1; }
  done <<<"$want"
  return "$rc"
}

# The schema classes the guide gives no field table on purpose: the recorded weather sample's objects (a sample is recorded, not written).
NOTDOCUMENTED='WeatherPeriod WeatherProperties WeatherSample WeatherValue'

# objects_listed <content dir>: every schema class of the folder (a class that extends %JSON.Adaptor) has a field table in OBJECTS or is
# named in NOTDOCUMENTED.
objects_listed() {
  local dir=$1 f class missing=""
  for f in "$dir"/*.cls; do
    grep -q -E '^Class .*%JSON\.Adaptor' "$f" || continue
    class=$(basename "$f" .cls)
    case " $NOTDOCUMENTED " in *" $class "*) continue ;; esac
    cut -d'|' -f1 <<<"$OBJECTS" | grep -q -x -F -- "$class" || missing="$missing $class"
  done
  [ -z "$missing" ] || { echo "schema classes: the guide has no field table for$missing"; return 1; }
}

# narrative_agree <guide>: the text-field table has one row for each schema class with narrative text: its fields and whether it takes slots.
narrative_agree() {
  local want="" f class names slotted
  for f in "$CONTENT"/*.cls; do
    class=$(basename "$f" .cls)
    names=$(sed -n -E 's/^Parameter NARRATIVE = "(.*)";$/\1/p' "$f")
    [ -n "$names" ] || continue
    slotted=$(sed -n -E 's/^Parameter SLOTTED = ([01]);$/\1/p' "$f")
    want="$want$(printf '%s\t%s\t%s' "$class" "$(sortlist <<<"$names")" "$([ "$slotted" = 1 ] && echo yes || echo no)")"$'\n'
  done
  same "text fields of each object" "${want%$'\n'}" "$(table "$1" '## Numbers in text: the digit rule and `literal`' | sortcol 2)"
}

# numbers_agree <guide> <Loader.cls> <Effect.cls>: the guide's own numbers are the code's.
numbers_agree() {
  local guide=$1 loader=$2 effect=$3 rc=0 want have
  want=$(sed -n -E 's/^Parameter OVERNIGHTMAX = ([0-9]+);$/\1/p' "$effect")
  have=$({ sed -n -E 's/.*overnight line is at most ([0-9]+) characters.*/\1/p' "$guide"; sed -n -E 's/.*the loader holds it to ([0-9]+).*/\1/p' "$guide"; } | sort -u)
  [ -n "$want" ] && [ "$want" = "$have" ] || { echo "numbers: the guide's overnight limit '$have' is not OVERNIGHTMAX '$want'"; rc=1; }
  want=$(sed -n -E 's/.*\(tCount < ([0-9]+)\) \|\| \(tCount > ([0-9]+)\).*/\1 or \2/p' "$loader" | head -1)
  have=$(grep -o -E '[0-9]+ or [0-9]+ options' "$guide" | sed -E 's/ options$//' | sort -u)
  [ -n "$want" ] && [ "$want" = "$have" ] || { echo "numbers: the guide's option count '$have' is not the loader's '$want'"; rc=1; }
  want=$(sed -n -E 's/.*\$Match\(tPrefix, "\[A-Z\]\{([0-9]+),([0-9]+)\}"\).*/\1 to \2/p' "$loader" | head -1)
  have=$(sed -n -E 's/.*prefix[^.]* is ([0-9]+ to [0-9]+) capital letters.*/\1/p' "$guide" | sort -u)
  [ -n "$want" ] && [ "$want" = "$have" ] || { echo "numbers: the guide's id prefix length '$have' is not the loader's '$want'"; rc=1; }
  want=$(sed -n -E 's/^Parameter SAMPLEHOURS = ([0-9]+);$/\1/p' "$loader")
  have=$(sed -n -E 's/.*at least ([0-9]+) hourly periods.*/\1/p' "$guide" | sort -u)
  [ -n "$want" ] && [ "$want" = "$have" ] || { echo "numbers: the guide's weather hours '$have' are not SAMPLEHOURS '$want'"; rc=1; }
  want=$(sed -n -E 's/^Parameter WEATHERHOST = "(.*)";$/\1/p' "$loader")
  grep -q -F -- "$want" "$guide" && [ -n "$want" ] || { echo "numbers: the guide does not give the weather source's address '$want'"; rc=1; }
  return "$rc"
}

# example_agrees <guide> <scene file>: the first json block under 'An example scene' is the scene file, as JSON.
example_agrees() {
  local block
  block=$(awk '/^#/ { on = ($0 == "### An example scene"); fence = 0; next } on && /^```json$/ { fence = 1; next } on && /^```$/ { fence = 0; exit } on && fence { print }' "$1")
  [ -n "$block" ] || { echo "example: the guide has no json block under 'An example scene'"; return 1; }
  [ "$(jq -S . <<<"$block" 2>&1)" = "$(jq -S . "$2")" ] || { echo "example: the guide's example scene is not $2"; return 1; }
  grep -q -F -- "$2" "$1" || { echo "example: the guide does not name $2"; return 1; }
}

# gate_agrees <guide> <PlayThrough.cls>: "Before you save" says that content/art-ids.json and a weather sample also make a report stale, the guide has no sentence that the
# season's hash covers its own folder only, and every "<number> slowest steps" in the guide (a number word up to ten, or digits) is the class's SLOWEST.
gate_agrees() {
  local guide=$1 class=$2 rc=0 section want have
  section=$(awk '/^#/ { on = ($0 == "## Before you save"); next } on { print }' "$guide")
  [ -n "$section" ] || { echo "gate: the guide has no section 'Before you save'"; return 1; }
  grep -q -F -- 'content/art-ids.json' <<<"$section" || { echo "gate: 'Before you save' does not name content/art-ids.json"; rc=1; }
  grep -q -i -F -- 'weather sample' <<<"$section" || { echo "gate: 'Before you save' does not name the weather samples"; rc=1; }
  ! grep -q -F -- 'covers its own folder only' "$guide" || { echo "gate: the guide still says the season's hash covers its own folder only"; rc=1; }
  want=$(sed -n -E 's/^Parameter SLOWEST = ([0-9]+);$/\1/p' "$class")
  have=$(grep -o -i -E '\b(one|two|three|four|five|six|seven|eight|nine|ten|[0-9]+) slowest steps' "$guide" | sed -E 's/ slowest steps$//' | tr 'A-Z' 'a-z' \
    | sed -E 's/^one$/1/; s/^two$/2/; s/^three$/3/; s/^four$/4/; s/^five$/5/; s/^six$/6/; s/^seven$/7/; s/^eight$/8/; s/^nine$/9/; s/^ten$/10/' | sort -u)
  [ -n "$want" ] && [ "$want" = "$have" ] || { echo "gate: the guide's count of slowest steps '$have' is not SLOWEST '$want'"; rc=1; }
  return "$rc"
}

# three_kind_agrees <guide> <PlayThrough.cls>: the sentence of the three-kind fault in "Before you save" is the class's, from "raised" on, and the guide says that a design with a slip range keeps one
# of the three kinds away from every day.
three_kind_agrees() {
  local guide=$1 class=$2 rc=0 section want
  section=$(awk '/^#/ { on = ($0 == "## Before you save"); next } on { print }' "$guide")
  want=$(sed -n -E 's/.*_ date _ "\) raised ([^"]*)".*/\1/p' "$class" | head -1)
  [ -n "$want" ] || { echo "three kinds: the fault sentence was not read from $class"; return 1; }
  grep -q -F -- "raised $want" <<<"$section" || { echo "three kinds: 'Before you save' does not give the fault sentence '$want'"; rc=1; }
  grep -q -F -- 'a day that raises all three fails the play-through' "$guide" || { echo "three kinds: the guide does not say that a day with all three kinds fails the play-through"; rc=1; }
  return "$rc"
}

# later_agrees <guide> <Loader.cls>: the guide gives the loader's fault for a later effect that falls due after the season's last day, piece by piece (the loader's
# string literals after the path, which the guide writes around its <d>, <n> and <last>).
later_agrees() {
  local guide=$1 class=$2 line piece rc=0
  line=$(grep -F -- 'this later effect would fall due' "$class" | head -1)
  [ -n "$line" ] || { echo "later effect: the fault sentence was not read from $class"; return 1; }
  while IFS= read -r piece; do
    piece=${piece#\"}
    piece=${piece%\"}
    case $piece in
      '$'*|']'*|"On day ") ;;
      *) grep -q -F -- "$piece" "$guide" || { echo "later effect: the guide does not give '$piece' of the loader's fault sentence"; rc=1; } ;;
    esac
  done < <(grep -o '"[^"]*"' <<<"$line")
  return "$rc"
}

# statements_agree <guide> <RushWeekCut.cls>: the guide says that the first scene of a kind that matches wins in the order of the scene list, so a gated scene goes before its kind's
# catch-all; that the first playthrough.json of a new season needs the season active before the gate; and, under "Cutting days", every scene that RushWeekCut removes and the rule
# removed with them.
statements_agree() {
  local guide=$1 class=$2 rc=0 section removed id
  grep -q -F -- 'in the order of `scenes`, whose conditions all hold' "$guide" && grep -q -F -- 'List a gated or narrower scene before its kind' "$guide" \
    || { echo "statements: the guide does not say that the first matching scene of a kind wins in the order of scenes"; rc=1; }
  grep -q -F -- 'a scene listed after the catch-all of its days never occurs' "$guide" || { echo "statements: the guide does not say that a scene listed after the catch-all never occurs"; rc=1; }
  grep -q -F -- 'The first `playthrough.json` of a new season' "$guide" && grep -q -F -- 'Make the new season the active one first' "$guide" \
    || { echo "statements: the guide does not say that a new season is made active before its first content gate"; rc=1; }
  section=$(awk '/^#/ { on = ($0 == "## Cutting days"); next } on { print }' "$guide")
  [ -n "$section" ] || { echo "statements: the guide has no section 'Cutting days'"; return 1; }
  grep -q -F -- 'rules.humidity' <<<"$section" || { echo "statements: 'Cutting days' does not name rules.humidity"; rc=1; }
  removed=$(sed -n -E 's/^Parameter REMOVED = "([^"]*)";$/\1/p' "$class" | tr ',' ' ')
  [ -n "$removed" ] || { echo "statements: the removed scenes were not read from $class"; return 1; }
  for id in $removed; do
    grep -q -F -- "\`$id\`" <<<"$section" || { echo "statements: 'Cutting days' does not name the scene $id that the cut removes"; rc=1; }
  done
  return "$rc"
}

# reload_agrees <guide> <script>: the usage line, the timeout default and the exit codes.
reload_agrees() {
  local guide=$1 script=$2 usage want have rc=0
  usage=$(sed -n -E 's/^  echo "usage: (ci\/content-reload\.sh [^"]*)" >&2$/\1/p' "$script" | head -1)
  [ -n "$usage" ] && grep -q -x -F -- "$usage" "$guide" || { echo "reload: the guide has no line equal to the script's usage line '$usage'"; rc=1; }
  want=$(sed -n -E 's/^TIMEOUT=\$\{OCR_CONTENT_RELOAD_TIMEOUT:-([0-9]+)\}$/\1/p' "$script")
  have=$(sed -n -E 's/.*OCR_CONTENT_RELOAD_TIMEOUT.*\(default ([0-9]+)\).*/\1/p' "$guide" | sort -u)
  [ -n "$want" ] && [ "$want" = "$have" ] || { echo "reload: the guide's timeout default '$have' is not the script's '$want'"; rc=1; }
  grep -q -F -- 'OCR_CONTENT_DIR' "$script" && grep -q -F -- 'OCR_CONTENT_DIR' "$guide" || { echo "reload: OCR_CONTENT_DIR is not in both the guide and the script"; rc=1; }
  want=$(grep -o -E '^ *exit [0-9]+' "$script" | sed -E 's/^ *exit //' | sort -u | paste -sd, -)
  have=$(table "$guide" '## Reloading a season' | cut -f1 | sort -u | paste -sd, -)
  [ -n "$want" ] && [ "$want" = "$have" ] || { echo "reload: the guide's exit codes '$have' are not the script's '$want'"; rc=1; }
  return "$rc"
}

# measured_given <guide>: the guide gives the fixture's reload seconds as a number.
measured_given() { grep -q -E 'took [0-9]+(\.[0-9]+)? seconds' "$1" || { echo "reload: the guide gives no measured number of seconds"; return 1; }; }

# usage_refusal <script> <guide>: the script with no argument exits 2 and prints the line the guide shows.
usage_refusal() {
  local out rc usage
  out=$(bash "$1" 2>&1)
  rc=$?
  usage=$(sed -n -E 's/^  echo "usage: (ci\/content-reload\.sh [^"]*)" >&2$/\1/p' "$1" | head -1)
  [ "$rc" -eq 2 ] || { echo "reload: no argument exited $rc, not 2"; return 1; }
  grep -q -F -- "usage: $usage" <<<"$out" && grep -q -x -F -- "$usage" "$2" || { echo "reload: the refusal's usage line is not the guide's"; return 1; }
}

every_object() {
  local fn=$1 guide=$2 class head rc=0 out
  while IFS='|' read -r class head; do
    out=$("$fn" "$guide" "$class" "$head") || { rc=1; printf '%s\n' "$out"; }
  done <<<"$OBJECTS"
  return "$rc"
}
all_fields_agree() { every_object fields_agree "$1"; }

# literal_text <file> <fragment> <name>...: the string literals of the first line of the file that holds the fragment, joined with the names between them (one name fewer than literals), or
# nothing and status 1 when the line is not found or its literals do not match the names.
literal_text() {
  local file=$1 fragment=$2 line lits out i=0 lit names
  shift 2
  names=("$@")
  line=$(grep -F -- "$fragment" "$file" | head -1)
  [ -n "$line" ] || return 1
  lits=$(grep -o '"[^"]*"' <<<"$line")
  out=
  while IFS= read -r lit; do
    lit=${lit#\"}
    lit=${lit%\"}
    if [ "$i" -gt 0 ]; then
      [ "$i" -le "${#names[@]}" ] || return 1
      out=$out${names[$((i - 1))]}
    fi
    out=$out$lit
    i=$((i + 1))
  done <<<"$lits"
  [ "$i" -eq $((${#names[@]} + 1)) ] || return 1
  printf '%s' "$out"
}

# reraised_agrees <guide> <PlayThrough.cls>: "Before you save" quotes the fault of a day whose scenes needed another advance (the class's text, with <d>, <g> and <n> for its values), as the class writes it.
reraised_agrees() {
  local section want
  section=$(awk '/^#/ { on = ($0 == "## Before you save"); next } on { print }' "$1")
  want=$(literal_text "$2" 'more advance(s) before every scene was ready' '<d>' '<g>' '<n>') || { echo "re-advance fault: its sentence was not read from $2"; return 1; }
  grep -qF -- "$want" <<<"$section" || { echo "re-advance fault: 'Before you save' does not quote '$want'"; return 1; }
}

# later_gate_agrees <guide> <content-gate.sh> <gate.sh>: "Before you save" gives the line of the content gate and the line of ci/gate.sh content for a later effect that no game applied, as the scripts print them.
later_gate_agrees() {
  local section line rc=0
  section=$(awk '/^#/ { on = ($0 == "## Before you save"); next } on { print }' "$1")
  line=$(sed -n -E 's/^.*say "(4\. the later effect of the option )\$option([^"]*)".*$/\1<id>\2/p' "$2" | head -1)
  [ -n "$line" ] || { echo "later-effect gate line: the line of $2 was not read"; return 1; }
  grep -qF -- "$line" <<<"$section" || { echo "later-effect gate line: 'Before you save' does not give '$line'"; rc=1; }
  line=$(sed -n -E 's/^.*echo "(content: )\$season(: the later effect of the option )\$name([^"]*)".*$/\1<season>\2<id>\3/p' "$3" | head -1)
  [ -n "$line" ] || { echo "later-effect gate line: the line of $3 was not read"; return 1; }
  grep -qF -- "$line" <<<"$section" || { echo "later-effect gate line: 'Before you save' does not give '$line'"; rc=1; }
  return "$rc"
}

# check_ten_agrees <guide> <Advance.cls> <Loader.cls>: check 10 is a per-day check that says so, no longer says no event can match no scene, quotes the fault of an event that matches no scene, and quotes the loader's fault
# for a designed week with a damp-air rule and a day with no humidity scene (the loader's text, with <d> for the day).
check_ten_agrees() {
  local line want rc=0 damp
  line=$(grep -E '^10\. On each day' "$1" | head -1)
  [ -n "$line" ] || { echo "check 10: the guide has no check 10"; return 1; }
  ! grep -qF -- 'so that no event can match no scene' "$1" || { echo "check 10: the guide still says that no event can match no scene"; rc=1; }
  grep -qF -- 'each kind that has a scene on that day' <<<"$line" || { echo "check 10: it does not say that a kind is checked on a day that has a scene of it"; rc=1; }
  want=$(literal_text "$2" 'matches no scene of the season' '<uid>' '<id>') || { echo "check 10: the fault of an event that matches no scene was not read from $2"; return 1; }
  grep -qF -- "$want" <<<"$line" || { echo "check 10: it does not quote '$want'"; rc=1; }
  damp=$(grep -F -- 'has no humidity scene whose' "$3" | head -1 | sed -n -E 's/^.*"Day " _ tNoDamp _ " ([^"]*)"\).*$/Day <d> \1/p')
  [ -n "$damp" ] || { echo "check 10: the loader's fault for a day with no humidity scene was not read from $3"; return 1; }
  grep -qF -- "$damp" <<<"$line" || { echo "check 10: it does not quote '$damp'"; rc=1; }
  return "$rc"
}

# reload_phrases_agree <guide>: the guide says what a play-through checks in recorded weather only, the one reload-then-play path, what takes the slow reload and what a passing reload leaves.
reload_phrases_agree() {
  local piece rc=0
  while IFS= read -r piece; do
    grep -qF -- "$piece" "$1" || { echo "reload phrases: the guide does not say '$piece'"; rc=1; }
  done <<PIECES
The play-through checks this in recorded weather only. In live weather a damp day can raise all three kinds, and nothing faults it.
A change to the \`design\` object or to \`dayZero\` makes the game generate the season's rows again and load them, which is the slower path. A reload of another season, or a stack whose snapshot or product cubes are not current, takes it too.
A reload changes the active season but not the stack's installed \`content/\` folder, and the content gate plays that folder. Build the stack from the folder you are about to save, reload it with \`ci/content-reload.sh\` if it is not yet active, then run \`ci/content-gate.sh\`.
A reload that passes leaves a new game at day 0, ready to play.
PIECES
  return "$rc"
}

check "the guide's event kinds are the vocabulary's" kinds_agree "$GUIDE" "$VOCAB" "$ART"
check "the guide's moods are the vocabulary's" moods_agree "$GUIDE" "$VOCAB" "$ART"
check "the guide's conditions, their event kinds, day bounds and what they take are the vocabulary's" conditions_agree "$GUIDE" "$VOCAB" "$ART"
check "the guide's slots of each event kind are the vocabulary's" slots_agree "$GUIDE" "$VOCAB" "$ART"
check "the guide's verbs, their event kinds and parameters are the vocabulary's" verbs_agree "$GUIDE" "$VOCAB" "$ART"
check "the guide's parameter ranges are the vocabulary's" ranges_agree "$GUIDE" "$VOCAB" "$ART"
check "the guide's later verbs are the vocabulary's" later_verbs_agree "$GUIDE" "$VOCAB" "$ART"
check "the guide's later slots are the vocabulary's" later_slots_agree "$GUIDE" "$VOCAB" "$ART"
check "the guide's art ids are content/art-ids.json" art_agree "$GUIDE" "$VOCAB" "$ART"
check "the guide's day-0 figures are the vocabulary's" figures_agree "$GUIDE" "$VOCAB" "$ART"
check "the guide's id patterns (-DP-, -SS-, -PO-, -LOT-) are the ones the generator writes" ids_agree "$GUIDE" "$GENERATOR"
check "the guide's field tables hold the fields, the required flags and the limits of the schema classes" all_fields_agree "$GUIDE"
check "every schema class of the season and scene files has a field table in the guide, but the weather sample's" objects_listed "$CONTENT"
check "the guide's text fields and slot rule are the schema classes' NARRATIVE and SLOTTED" narrative_agree "$GUIDE"
check "the guide's option count, overnight limit, id prefix length and weather numbers are the loader's" numbers_agree "$GUIDE" "$LOADER" "$EFFECT"
check "the guide's example scene is the fixture's supplier-late-truck.json" example_agrees "$GUIDE" "$EXAMPLE"
check "the guide's usage line, timeout default and exit codes are ci/content-reload.sh's" reload_agrees "$GUIDE" "$RELOAD"
check "the guide's \"Before you save\" names the art ids and the weather samples, and its count of slowest steps is PlayThrough's SLOWEST" gate_agrees "$GUIDE" "$PLAYTHROUGH"
check "the guide gives the play-through's three-kind fault sentence and the rule of a designed week" three_kind_agrees "$GUIDE" "$PLAYTHROUGH"
check "the guide gives the loader's fault for a later effect that falls due after the season" later_agrees "$GUIDE" "$LOADER"
check "the guide gives the first-match rule, the first report of a new season and the three-day cut" statements_agree "$GUIDE" "$CUT"
check "the guide gives the fixture's measured reload seconds" measured_given "$GUIDE"
check "the guide quotes the play-through's re-advance fault as the class writes it" reraised_agrees "$GUIDE" "$PLAYTHROUGH"
check "the guide gives the later-effect line of the content gate and of ci/gate.sh content as the scripts print them" later_gate_agrees "$GUIDE" "$CONTENT_GATE" "$GATE"
check "the guide's check 10 is a per-day check and quotes the fault of an event that matches no scene and the loader's fault for a designed week's day with no humidity scene" check_ten_agrees "$GUIDE" "$ADVANCE" "$LOADER"
check "the guide says what the play-through checks in recorded weather only, the one reload-then-play path, what takes the slow reload and what a passing reload leaves" reload_phrases_agree "$GUIDE"
check "ci/content-reload.sh with no argument exits 2 with the usage line the guide shows" usage_refusal "$RELOAD" "$GUIDE"

# Scratch copies that break one comparison each; the check must fail and name the list.
SCRATCH=$(mktemp -d) || exit 1
trap 'rm -rf "$SCRATCH"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

sed -E '/^    "expedite-truck": /d' "$VOCAB" >"$SCRATCH/vocab-verb-removed.cls"
sed -E 's/"nextLot"/"nextBin"/' "$VOCAB" >"$SCRATCH/vocab-slot-renamed.cls"
sed -E 's/"calm", "tense", "urgent"/"calm", "tense", "urgent", "joyful"/' "$VOCAB" >"$SCRATCH/vocab-mood-added.cls"
sed -E 's/"verbs": \["write-off-lot", "dry-lot"\]/"verbs": ["write-off-lot"]/' "$VOCAB" >"$SCRATCH/vocab-later-verb-removed.cls"
jq '. + ["new-art-id"]' "$ART" >"$SCRATCH/art-added.json"
sed -E '/^\| `cancel-truck` \| `supplier`/d' "$GUIDE" >"$SCRATCH/guide-verb-row-deleted.md"
sed -E 's/^\| `units-at-least` \| `expiry` \| none \| value \|$/| `units-at-least` | `supplier` | none | value |/' "$GUIDE" >"$SCRATCH/guide-condition-kind.md"
sed -E 's/^\| `option-chosen` \| every kind \| none \| option \|$/| `option-chosen` | every kind | none | value |/' "$GUIDE" >"$SCRATCH/guide-condition-takes.md"
sed -E 's/"option-chosen": \{"kinds": \["\*"\], "takes": "option"\}/"option-chosen": {"kinds": ["*"]}/' "$VOCAB" >"$SCRATCH/vocab-takes-removed.cls"
sed -E 's/^\| `percent` \| 1 \| 100 \|$/| `percent` | 1 | 99 |/' "$GUIDE" >"$SCRATCH/guide-range.md"
sed -E '/^\| `maxScenesPerDay` \|/d' "$GUIDE" >"$SCRATCH/guide-field-row-deleted.md"
sed -E 's/\| no, but needed by every condition that takes a value \|/| no, but needed by some conditions |/' "$GUIDE" >"$SCRATCH/guide-required-qualifier.md"
sed -E 's/^\| `threshold` \| The peak humidity, in whole percent, at or above which a day is damp\. \| yes \| 77 to 100 \|$/| `threshold` | The peak humidity, in whole percent, at or above which a day is damp. | yes | 78 to 100 |/' "$GUIDE" >"$SCRATCH/guide-limit.md"
sed -E 's/^\| Scene \| `situation`, `stakes`, `recommendation` \| yes \|$/| Scene | `situation`, `stakes` | yes |/' "$GUIDE" >"$SCRATCH/guide-text-field.md"
sed -E 's/overnight line is at most 512 characters/overnight line is at most 500 characters/' "$GUIDE" >"$SCRATCH/guide-overnight.md"
sed -E 's/"mood": "tense"/"mood": "calm"/' "$GUIDE" >"$SCRATCH/guide-example.md"
sed -E 's/\(default 420\)/(default 200)/' "$GUIDE" >"$SCRATCH/guide-timeout.md"
sed -E '/^\| `calm` \|$/d' "$GUIDE" >"$SCRATCH/guide-mood-row-deleted.md"
sed -E 's/"figures": \["units", /"figures": [/' "$VOCAB" >"$SCRATCH/vocab-figure-removed.cls"
sed -E '/^\| `nextLots` \|$/d' "$GUIDE" >"$SCRATCH/guide-figure-deleted.md"
sed -E 's/<idPrefix>-LOT-<nnn>/<idPrefix>-BIN-<nnn>/g' "$GUIDE" >"$SCRATCH/guide-id-renamed.md"
sed -E 's/"-LOT-"/"-LT-"/g' "$GENERATOR" >"$SCRATCH/generator-id-renamed.cls"
awk '/^#/ { skip = ($0 == "### Event kinds") } skip && /^\|/ { next } { print }' "$GUIDE" >"$SCRATCH/guide-kinds-table-removed.md"

check "a verb removed from the vocabulary is found" fails_with "verbs, their event kinds and parameters" verbs_agree "$GUIDE" "$SCRATCH/vocab-verb-removed.cls" "$ART"
check "a slot renamed in the vocabulary is found" fails_with "slots of each event kind" slots_agree "$GUIDE" "$SCRATCH/vocab-slot-renamed.cls" "$ART"
check "a mood added to the vocabulary is found" fails_with "moods" moods_agree "$GUIDE" "$SCRATCH/vocab-mood-added.cls" "$ART"
check "a later verb removed from the vocabulary is found" fails_with "later verbs" later_verbs_agree "$GUIDE" "$SCRATCH/vocab-later-verb-removed.cls" "$ART"
check "an art id added to the JSON is found" fails_with "art ids" art_agree "$GUIDE" "$VOCAB" "$SCRATCH/art-added.json"
check "a verb row deleted from the guide is found" fails_with "verbs, their event kinds and parameters" verbs_agree "$SCRATCH/guide-verb-row-deleted.md" "$VOCAB" "$ART"
check "a day-0 figure removed from the vocabulary is found" fails_with "day-0 figures" figures_agree "$GUIDE" "$SCRATCH/vocab-figure-removed.cls" "$ART"
check "a day-0 figure row deleted from the guide is found" fails_with "day-0 figures" figures_agree "$SCRATCH/guide-figure-deleted.md" "$VOCAB" "$ART"
check "an id pattern the guide renamed is found" fails_with "ids the generator writes" ids_agree "$SCRATCH/guide-id-renamed.md" "$GENERATOR"
check "an id kind the generator renamed is found" fails_with "ids the generator writes" ids_agree "$GUIDE" "$SCRATCH/generator-id-renamed.cls"
check "a mood row deleted from the guide is found" fails_with "moods" moods_agree "$SCRATCH/guide-mood-row-deleted.md" "$VOCAB" "$ART"
check "a condition whose event kind the guide changed is found" fails_with "conditions, their event kinds, day bounds and what they take" conditions_agree "$SCRATCH/guide-condition-kind.md" "$VOCAB" "$ART"
check "a condition whose \"Takes\" the guide changed is found" fails_with "conditions, their event kinds, day bounds and what they take" conditions_agree "$SCRATCH/guide-condition-takes.md" "$VOCAB" "$ART"
check "a condition whose \"takes\" the vocabulary lost is found" fails_with "conditions, their event kinds, day bounds and what they take" conditions_agree "$GUIDE" "$SCRATCH/vocab-takes-removed.cls" "$ART"
check "a parameter range the guide changed is found" fails_with "parameter ranges" ranges_agree "$SCRATCH/guide-range.md" "$VOCAB" "$ART"
check "a field row deleted from the guide is found" fails_with "fields of Rules" all_fields_agree "$SCRATCH/guide-field-row-deleted.md"
check "a required qualifier the guide changed is found" fails_with "fields of Condition" all_fields_agree "$SCRATCH/guide-required-qualifier.md"
check "a limit the guide changed is found" fails_with "limit of 'threshold'" all_fields_agree "$SCRATCH/guide-limit.md"
check "a text field row the guide changed is found" fails_with "text fields of each object" narrative_agree "$SCRATCH/guide-text-field.md"
check "an overnight limit the guide changed is found" fails_with "overnight limit" numbers_agree "$SCRATCH/guide-overnight.md" "$LOADER" "$EFFECT"
check "an example scene the guide changed is found" fails_with "example scene" example_agrees "$SCRATCH/guide-example.md" "$EXAMPLE"
check "a timeout default the guide changed is found" fails_with "timeout default" reload_agrees "$SCRATCH/guide-timeout.md" "$RELOAD"
check "a guide with no table under a heading is found" fails_with "nothing was read from the guide" kinds_agree "$SCRATCH/guide-kinds-table-removed.md" "$VOCAB" "$ART"

# One more scratch copy for each list or number the copies above leave out, on the code side and on the guide's side.
sed -E 's/"kinds": \["supplier", "expiry", "humidity"\]/"kinds": ["supplier", "expiry"]/' "$VOCAB" >"$SCRATCH/vocab-kind-removed.cls"
sed -E 's/"day-at-least": \{"kinds": \["\*"\], "day": "from"\}/"day-at-least": {"kinds": ["*"], "day": "to"}/' "$VOCAB" >"$SCRATCH/vocab-day-bound.cls"
sed -E 's/"max": 100/"max": 99/' "$VOCAB" >"$SCRATCH/vocab-range.cls"
sed -E 's/, "amount"\]/]/' "$VOCAB" >"$SCRATCH/vocab-later-slot-removed.cls"
sed -E 's/^\| `humidity` \|$/| `humid` |/' "$GUIDE" >"$SCRATCH/guide-kind-renamed.md"
sed -E 's/, `nextDaysLeft`//' "$GUIDE" >"$SCRATCH/guide-slot-dropped.md"
sed -E '/^\| `amount` \|$/d' "$GUIDE" >"$SCRATCH/guide-later-slot-deleted.md"
sed -E '/^\| `gift-basket` \|$/d' "$GUIDE" >"$SCRATCH/guide-art-deleted.md"
sed -E 's/\(tCount > 3\)/(tCount > 4)/' "$LOADER" >"$SCRATCH/loader-options.cls"
sed -E 's/\[A-Z\]\{2,4\}/[A-Z]{2,5}/' "$LOADER" >"$SCRATCH/loader-prefix.cls"
sed -E 's/^Parameter OVERNIGHTMAX = 512;/Parameter OVERNIGHTMAX = 500;/' "$EFFECT" >"$SCRATCH/effect-overnight.cls"
sed -E 's/usage: ci\/content-reload\.sh <container> <seasonId>/usage: ci\/content-reload.sh <container> <season>/' "$RELOAD" >"$SCRATCH/reload-usage.sh"
awk '/^ *exit 1$/ && !d { sub(/exit 1/, "exit 3"); d = 1 } { print }' "$RELOAD" >"$SCRATCH/reload-exit.sh"
mkdir "$SCRATCH/schema-property" "$SCRATCH/schema-narrative" "$SCRATCH/schema-required"
cp "$CONTENT"/*.cls "$SCRATCH/schema-property/"
cp "$CONTENT"/*.cls "$SCRATCH/schema-narrative/"
cp "$CONTENT"/*.cls "$SCRATCH/schema-required/"
awk '/^Property / && !d { print "Property bogusfield As %String;"; d = 1 } { print }' "$CONTENT/Rules.cls" >"$SCRATCH/schema-property/Rules.cls"
sed -E 's/^Parameter NARRATIVE = "situation,stakes,recommendation";/Parameter NARRATIVE = "situation,stakes";/' "$CONTENT/Scene.cls" >"$SCRATCH/schema-narrative/Scene.cls"
sed -E 's/^(Property maxScenesPerDay .*) \[ Required \];/\1;/' "$CONTENT/Rules.cls" >"$SCRATCH/schema-required/Rules.cls"
# schema_fields <dir> <guide>: the fields of the rules object, read from the schema classes in <dir>; schema_text <dir> <guide>: the text fields.
schema_fields() { local CONTENT=$1; fields_agree "$2" Rules "The rules"; }
schema_text() { local CONTENT=$1; narrative_agree "$2"; }

check "an event kind removed from the vocabulary is found" fails_with "event kinds" kinds_agree "$GUIDE" "$SCRATCH/vocab-kind-removed.cls" "$ART"
check "a day bound the vocabulary changed is found" fails_with "conditions, their event kinds, day bounds and what they take" conditions_agree "$GUIDE" "$SCRATCH/vocab-day-bound.cls" "$ART"
check "a parameter range the vocabulary changed is found" fails_with "parameter ranges" ranges_agree "$GUIDE" "$SCRATCH/vocab-range.cls" "$ART"
check "a later slot removed from the vocabulary is found" fails_with "later slots" later_slots_agree "$GUIDE" "$SCRATCH/vocab-later-slot-removed.cls" "$ART"
check "an event kind the guide renamed is found" fails_with "event kinds" kinds_agree "$SCRATCH/guide-kind-renamed.md" "$VOCAB" "$ART"
check "a slot dropped from the guide is found" fails_with "slots of each event kind" slots_agree "$SCRATCH/guide-slot-dropped.md" "$VOCAB" "$ART"
check "a later slot row deleted from the guide is found" fails_with "later slots" later_slots_agree "$SCRATCH/guide-later-slot-deleted.md" "$VOCAB" "$ART"
check "an art id row deleted from the guide is found" fails_with "art ids" art_agree "$SCRATCH/guide-art-deleted.md" "$VOCAB" "$ART"
check "a property added to a schema class is found" fails_with "fields of Rules" schema_fields "$SCRATCH/schema-property" "$GUIDE"
check "a required flag changed in a schema class is found" fails_with "fields of Rules" schema_fields "$SCRATCH/schema-required" "$GUIDE"
check "a narrative field removed from a schema class is found" fails_with "text fields of each object" schema_text "$SCRATCH/schema-narrative" "$GUIDE"
check "an option count the loader changed is found" fails_with "option count" numbers_agree "$GUIDE" "$SCRATCH/loader-options.cls" "$EFFECT"
check "an id prefix length the loader changed is found" fails_with "id prefix length" numbers_agree "$GUIDE" "$SCRATCH/loader-prefix.cls" "$EFFECT"
check "an overnight limit the code changed is found" fails_with "overnight limit" numbers_agree "$GUIDE" "$LOADER" "$SCRATCH/effect-overnight.cls"
check "a usage line the script changed is found" fails_with "usage line" reload_agrees "$GUIDE" "$SCRATCH/reload-usage.sh"
check "an exit code the script changed is found" fails_with "exit codes" reload_agrees "$GUIDE" "$SCRATCH/reload-exit.sh"

# The limits both ways, the list of schema classes, a number the guide gives twice, and the numbers and names the copies above leave out.
sed -E 's/^(\| `maxScenesPerDay` \|.*\| )at least 1 \|$/\1at least 10 |/' "$GUIDE" >"$SCRATCH/guide-limit-widened.md"
sed -E 's/^(\| `after` \|.*\| no \| )\|$/\1at least 1 |/' "$GUIDE" >"$SCRATCH/guide-limit-added.md"
sed -E 's/^6\. Each scene has 2 or 3 options\.$/6. Each scene has 2 or 4 options./' "$GUIDE" >"$SCRATCH/guide-options-twice.md"
sed -E 's/the loader holds it to 512/the loader holds it to 500/' "$GUIDE" >"$SCRATCH/guide-overnight-cell.md"
sed -E 's#https://api\.weather\.gov/#https://api.example.gov/#g' "$GUIDE" >"$SCRATCH/guide-host.md"
sed -E 's/OCR_CONTENT_DIR/OCR_CONTENT_FOLDER/g' "$GUIDE" >"$SCRATCH/guide-content-dir.md"
sed -E '/^\| `dry-lot` \|$/d' "$GUIDE" >"$SCRATCH/guide-later-verb-deleted.md"
sed -E 's/^Parameter SAMPLEHOURS = [0-9]+;/Parameter SAMPLEHOURS = 999;/' "$LOADER" >"$SCRATCH/loader-hours.cls"
sed -E 's/^TIMEOUT=\$\{OCR_CONTENT_RELOAD_TIMEOUT:-420\}$/TIMEOUT=${OCR_CONTENT_RELOAD_TIMEOUT:-200}/' "$RELOAD" >"$SCRATCH/reload-timeout.sh"
mkdir "$SCRATCH/schema-limit" "$SCRATCH/schema-class"
cp "$CONTENT"/*.cls "$SCRATCH/schema-limit/"
cp "$CONTENT"/*.cls "$SCRATCH/schema-class/"
sed -E 's/^Property days As %Integer\(MINVAL = 1\)/Property days As %Integer/' "$CONTENT/Forecast.cls" >"$SCRATCH/schema-limit/Forecast.cls"
printf '%s\n' 'Class OcuRush.Content.Bonus Extends (%RegisteredObject, %JSON.Adaptor)' '{' '' 'Property points As %Integer [ Required ];' '' '}' >"$SCRATCH/schema-class/Bonus.cls"
# schema_forecast <dir> <guide>: the fields of a forecast, read from the schema classes in <dir>.
schema_forecast() { local CONTENT=$1; fields_agree "$2" Forecast "A forecast"; }

check "a limit the guide widened is found" fails_with "limit of 'maxScenesPerDay'" all_fields_agree "$SCRATCH/guide-limit-widened.md"
check "a limit the guide gives a field the code does not limit is found" fails_with "limit of 'after'" all_fields_agree "$SCRATCH/guide-limit-added.md"
check "a limit a schema class dropped is found" fails_with "limit of 'days'" schema_forecast "$SCRATCH/schema-limit" "$GUIDE"
check "a schema class with no field table is found" fails_with "no field table for Bonus" objects_listed "$SCRATCH/schema-class"
check "an option count the guide changed where it gives it a second time is found" fails_with "option count" numbers_agree "$SCRATCH/guide-options-twice.md" "$LOADER" "$EFFECT"
check "an overnight limit the guide changed in the effect table is found" fails_with "overnight limit" numbers_agree "$SCRATCH/guide-overnight-cell.md" "$LOADER" "$EFFECT"
check "weather hours the loader changed are found" fails_with "weather hours" numbers_agree "$GUIDE" "$SCRATCH/loader-hours.cls" "$EFFECT"
check "a weather address the guide changed is found" fails_with "weather source's address" numbers_agree "$SCRATCH/guide-host.md" "$LOADER" "$EFFECT"
check "a content folder setting the guide renamed is found" fails_with "OCR_CONTENT_DIR" reload_agrees "$SCRATCH/guide-content-dir.md" "$RELOAD"
check "a later verb row deleted from the guide is found" fails_with "later verbs" later_verbs_agree "$SCRATCH/guide-later-verb-deleted.md" "$VOCAB" "$ART"
check "a timeout default the script changed is found" fails_with "timeout default" reload_agrees "$GUIDE" "$SCRATCH/reload-timeout.sh"

# The gate's coverage: the sentence the guide used to carry, a count of slowest steps the guide changed, and one the class changed.
sed -E 's/^or to a weather sample the season names also makes its report stale/covers its own folder only, not content\/weather\/ or content\/art-ids.json. Or a weather sample the season names makes its report stale/' "$GUIDE" >"$SCRATCH/guide-old-sentence.md"
sed -E 's/its three slowest steps of each timing/its two slowest steps of each timing/' "$GUIDE" >"$SCRATCH/guide-slowest-count.md"
sed -E 's/with its three slowest steps\./with its four slowest steps./' "$GUIDE" >"$SCRATCH/guide-slowest-count-reload.md"
sed -E 's/A change to `content\/art-ids.json`/A change to the art id list/' "$GUIDE" >"$SCRATCH/guide-no-art-ids.md"
sed -E 's/^Parameter SLOWEST = 3;/Parameter SLOWEST = 5;/' "$PLAYTHROUGH" >"$SCRATCH/playthrough-slowest.cls"
check "a guide that says the hash covers its own folder only is found" fails_with "own folder only" gate_agrees "$SCRATCH/guide-old-sentence.md" "$PLAYTHROUGH"
check "a count of slowest steps the guide changed in 'Before you save' is found" fails_with "count of slowest steps" gate_agrees "$SCRATCH/guide-slowest-count.md" "$PLAYTHROUGH"
check "a count of slowest steps the guide changed in the reload's text is found" fails_with "count of slowest steps" gate_agrees "$SCRATCH/guide-slowest-count-reload.md" "$PLAYTHROUGH"
check "a guide that no longer names content/art-ids.json is found" fails_with "content/art-ids.json" gate_agrees "$SCRATCH/guide-no-art-ids.md" "$PLAYTHROUGH"
check "a SLOWEST the class changed is found" fails_with "count of slowest steps" gate_agrees "$GUIDE" "$SCRATCH/playthrough-slowest.cls"

# The later-effect fault and the three statements: a sentence the loader changed, a sentence the guide lost, and a scene the cut removes that the guide does not name.
sed -E 's/, so it would never be applied\./, so it never applies./' "$LOADER" >"$SCRATCH/loader-later-sentence.cls"
sed -E 's/after the season.s last day, day <last>/after the end, day <last>/' "$GUIDE" >"$SCRATCH/guide-later-sentence.md"
sed -E 's/List a gated or narrower scene before its kind/List scenes in any order, even before a kind/' "$GUIDE" >"$SCRATCH/guide-first-match.md"
sed -E 's/^The first `playthrough.json` of a new season/The first report of a new season/' "$GUIDE" >"$SCRATCH/guide-first-report.md"
sed -E 's/`humidity-friday-dried`/`humidity-friday-wet`/' "$GUIDE" >"$SCRATCH/guide-cut-scene.md"
sed -E 's/^Parameter REMOVED = "([^"]*)";$/Parameter REMOVED = "\1,supplier-wednesday";/' "$CUT" >"$SCRATCH/cut-removed.cls"
check "a loader fault sentence for a later effect that the guide does not give is found" fails_with "never applies" later_agrees "$GUIDE" "$SCRATCH/loader-later-sentence.cls"
check "a fault sentence the guide changed is found" fails_with "season's last day" later_agrees "$SCRATCH/guide-later-sentence.md" "$LOADER"
check "a first-match rule the guide lost is found" fails_with "first matching scene" statements_agree "$SCRATCH/guide-first-match.md" "$CUT"
check "a first report the guide no longer explains is found" fails_with "first content gate" statements_agree "$SCRATCH/guide-first-report.md" "$CUT"
check "a scene of the cut that the guide does not name is found" fails_with "humidity-friday-dried" statements_agree "$SCRATCH/guide-cut-scene.md" "$CUT"
check "a scene the cut removes that the guide does not know is found" fails_with "supplier-wednesday" statements_agree "$GUIDE" "$SCRATCH/cut-removed.cls"

# The faults and phrases of the guide: a quote that lost a word, a gate line that changed, the old sentence of check 10, and a phrase that is gone, each on a copy; and the code's side of each.
sed -E 's/needed <n> more advance\(s\)/needed <n> advance(s)/' "$GUIDE" >"$SCRATCH/guide-reraised.md"
sed -E 's/was applied in no game; nothing was copied/was never applied; nothing was copied/' "$GUIDE" >"$SCRATCH/guide-later-gate.md"
sed -E 's/content: <season>: the later effect/content: the later effect/' "$GUIDE" >"$SCRATCH/guide-later-gate-sh.md"
sed -E 's/^(10\. On each day, each kind that has a scene) on that day/\1/; s/ The loader does not check a kind that has no scene on a day:.*$/, so that no event can match no scene./' "$GUIDE" >"$SCRATCH/guide-check-ten.md"
sed -E 's/, so the day was not advanced\./, so the day did not advance./' "$ADVANCE" >"$SCRATCH/advance-text.cls"
sed -E 's/ There is one exception, for a designed week:.*$//' "$GUIDE" >"$SCRATCH/guide-check-ten-damp.md"
sed -E 's/needs one on every day, because live weather/needs one on each day, because live weather/' "$LOADER" >"$SCRATCH/loader-damp-text.cls"
sed -E 's/so a player would have seen the scene fail\./so a player would have seen it fail./' "$PLAYTHROUGH" >"$SCRATCH/playthrough-reraised.cls"
sed -E 's/say "4\. the later effect of the option \$option was applied in no game; nothing was copied"/say "4. the later effect of the option $option never applied; nothing was copied"/' "$CONTENT_GATE" >"$SCRATCH/content-gate-line.sh"
sed -E 's/The play-through checks this in recorded weather only\.//' "$GUIDE" >"$SCRATCH/guide-recorded-only.md"
sed -E 's/design` object or to `dayZero`/design` object/' "$GUIDE" >"$SCRATCH/guide-dayzero.md"
sed -E "s/A reload changes the active season but not the stack's installed/A reload changes the stack's installed/" "$GUIDE" >"$SCRATCH/guide-reload-path.md"
sed -E 's/^- A reload that passes leaves a new game at day 0, ready to play\.$/- A reload that passes leaves the game as it was./' "$GUIDE" >"$SCRATCH/guide-reload-leaves.md"
check "a re-advance fault quote that lost a word is found" fails_with "re-advance fault" reraised_agrees "$SCRATCH/guide-reraised.md" "$PLAYTHROUGH"
check "a re-advance fault the class changed is found" fails_with "'Before you save' does not quote" reraised_agrees "$GUIDE" "$SCRATCH/playthrough-reraised.cls"
check "a later-effect line of the content gate that the guide changed is found" fails_with "later-effect gate line" later_gate_agrees "$SCRATCH/guide-later-gate.md" "$CONTENT_GATE" "$GATE"
check "a later-effect line of ci/gate.sh that the guide changed is found" fails_with "later-effect gate line" later_gate_agrees "$SCRATCH/guide-later-gate-sh.md" "$CONTENT_GATE" "$GATE"
check "a later-effect line the content gate changed is found" fails_with "later-effect gate line" later_gate_agrees "$GUIDE" "$SCRATCH/content-gate-line.sh" "$GATE"
check "a check 10 that says again that no event can match no scene is found" fails_with "check 10" check_ten_agrees "$SCRATCH/guide-check-ten.md" "$ADVANCE" "$LOADER"
check "a fault of an event with no scene that the code changed is found" fails_with "check 10" check_ten_agrees "$GUIDE" "$SCRATCH/advance-text.cls" "$LOADER"
check "a check 10 without the sentence for a designed week's damp-air coverage is found" fails_with "check 10" check_ten_agrees "$SCRATCH/guide-check-ten-damp.md" "$ADVANCE" "$LOADER"
check "a damp-air coverage fault the loader changed is found" fails_with "check 10" check_ten_agrees "$GUIDE" "$ADVANCE" "$SCRATCH/loader-damp-text.cls"
check "a guide that lost the recorded-weather-only sentence is found" fails_with "recorded weather only" reload_phrases_agree "$SCRATCH/guide-recorded-only.md"
check "a guide that lost the dayZero reload is found" fails_with "dayZero" reload_phrases_agree "$SCRATCH/guide-dayzero.md"
check "a guide that lost the reload-then-play path is found" fails_with "installed" reload_phrases_agree "$SCRATCH/guide-reload-path.md"
check "a guide that lost what a passing reload leaves is found" fails_with "a new game at day 0" reload_phrases_agree "$SCRATCH/guide-reload-leaves.md"

finish
