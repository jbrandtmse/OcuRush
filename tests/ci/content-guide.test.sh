#!/usr/bin/env bash
# docs/content-guide.md against the code that enforces what it says (Story 5.1b). Each list the guide gives is compared as a set with the
# list in the code, and the test fails on a member that is on only one side:
#   - the closed vocabularies (event kinds, moods, conditions with their kinds and day bounds, slots of each kind, verbs with their kinds and
#     parameters, parameter ranges, the later verbs and later slots), read from the XData Vocabulary of src/OcuRush/Content/Vocabulary.cls;
#   - the art ids, read from content/art-ids.json;
#   - the fields of each object of the season, scene and weather sample files (name, whether it is required, and its limit, which must be the code's exactly
#     and absent where the code gives none), read from the Property lines of the schema classes in src/OcuRush/Content (a JSON field name is
#     the property's %JSONFIELDNAME, and a property that is not in the JSON file is left out); every schema class (a %JSON.Adaptor class of
#     that folder) has a field table, the recorded weather sample's four classes included, and the last column of each table, its JSON type, is the type
#     of the property (a string, an integer, a boolean, an object, a list of objects or a list of strings), also read from the Property lines;
#   - the text fields of each object that has narrative text and whether it may hold slots (the NARRATIVE and SLOTTED parameters);
#   - the numbers the guide gives, every time it gives them (an option count, an overnight line's limit, the id prefix's length, the weather
#     sample's hours and address), read from Loader.cls and Effect.cls;
#   - the example scene, the example season and the example sample, which are jq-equal to content/fixture-3day/scenes/supplier-late-truck.json, to
#     content/gingerbread-week/season.json and to content/weather/nws-2026-12-07.json with its first period only;
#   - the loader's type faults, the label of every slot (the XData Texts of Composer.cls), the weather sample's hours, unit and fault sentences, the rule
#     texts that say which scene an event becomes (Composer.cls, Lots.cls), the play-through's fault sentences, its timing table and the queue wait of a
#     three-scene day against docs/handoff/platform-facts.md, the no-range exemption of the three-kind rule, the slipsPerDayMin row and the damp crossing
#     day of Gingerbread Week, the throwaway stack's commands against ci/stack.sh and ci/content-gate.sh, and the ways to load a season against the README
#     and Installer.cls;
#   - the paragraph on the JSON type column and the sentence on the example season's types, the samples that days and seasons share, the event detectors'
#     own words (Expiry.cls, LateTrucks.cls, Humidity.cls), the check numbers the guide cites, the doc comments, signature and calls of ReloadSeason and
#     ActivateSeason, the namespace the reload runs in, and the ports of docker-compose.yml (each on 127.0.0.1);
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
SEASONGW=content/gingerbread-week/season.json
SAMPLE=content/weather/nws-2026-12-07.json
WEATHERDIR=content/weather
COMPOSER=src/OcuRush/Engine/Composer.cls
LOTS=src/OcuRush/Engine/Lots.cls
WEATHERCLS=src/OcuRush/Engine/Weather.cls
INSTALLER=src/OcuRush/Install/Installer.cls
GWTEST=src/OcuRush/Test/GingerbreadWeek.cls
STACKSH=ci/stack.sh
COMPOSEFILE=docker-compose.yml
FACTS=docs/handoff/platform-facts.md
README=README.md
REPOTEST=tests/ci/repo.test.sh

# vocab_json <class file> [XData name]: the JSON of the class's XData Vocabulary, or of the XData block named (Composer.cls has Texts).
vocab_json() {
  awk -v n="${2:-Vocabulary}" '$1 == "XData" && $2 == n { x = 1; next } x == 1 && /^\{$/ { x = 2; next } x == 2 { print; if ($0 == "}") exit }' "$1"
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

# section <guide> <heading line>: the lines under that exact heading line up to the next heading of the same level or a higher one, its own
# subsections included.
section() {
  awk -v h="$2" 'BEGIN { lvl = match(h, /[^#]/) - 1 } /^#/ { m = match($0, /[^#]/) - 1; if ($0 == h) { on = 1; next } if (on && m <= lvl) on = 0 } on { print }' "$1"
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
Effect|An effect
WeatherSample|A weather sample
WeatherProperties|The sample'\''s properties
WeatherPeriod|An hourly period
WeatherValue|A humidity value'

# class_fields <class file> [types]: one line for each field of the JSON file the class reads: its JSON name, yes or no for required, and the limit
# the class gives it ("at least n", "at most n", "n to m", "up to n characters", "up to n characters each", or nothing), separated by tabs. With "types"
# the line is the JSON name and the field's JSON type instead: string, integer, boolean, object, "array of objects", "array of strings" or "array of integers".
class_fields() {
  awk -v mode="${2:-fields}" '
    /^Property / {
      line = $0
      if (line ~ /%JSONINCLUDE = "NONE"/) next
      name = $2
      if (match(line, /%JSONFIELDNAME = "[^"]*"/)) {
        name = substr(line, RSTART, RLENGTH)
        sub(/^.*= "/, "", name)
        sub(/"$/, "", name)
      }
      ty = line
      sub(/^Property [A-Za-z0-9]+ As /, "", ty)
      isl = (ty ~ /^list Of /)
      if (isl) sub(/^list Of /, "", ty)
      sub(/[ (;\[].*$/, "", ty)
      if (ty == "%String") ty = isl ? "array of strings" : "string"
      else if (ty == "%Integer") ty = isl ? "array of integers" : "integer"
      else if (ty == "%Boolean") ty = "boolean"
      else if (ty ~ /^OcuRush\.Content\./) ty = isl ? "array of objects" : "object"
      else ty = "unknown " ty
      if (mode == "types") { print name "\t" ty; next }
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

# The schema classes the guide gives no field table on purpose: none, so every schema class has one.
NOTDOCUMENTED=''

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

# numbers_agree <guide> <Loader.cls> <Effect.cls>: the guide's own numbers are the code's, and every address its prose gives a sample's source ("starting `...`",
# "starts with `...`", outside the fenced examples, which hold the host anyway) is WEATHERHOST.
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
  have=$(awk '/^```/ { f = !f; next } !f' "$guide" | grep -o -E '(starting|starts with) `[^`]*`' | sed -E 's/^[^`]*`//; s/`$//' | sort -u)
  [ -n "$want" ] && [ "$want" = "$have" ] || { echo "numbers: the guide's weather source's address '$have' is not WEATHERHOST '$want'"; rc=1; }
  return "$rc"
}

# example_agrees <guide> <json file> [heading line] [name]: the first json block under the heading (default '### An example scene') is the file, as JSON, and the guide
# names the file by <name> (default the file's own path).
example_agrees() {
  local heading=${3:-### An example scene} named=${4:-$2} block
  block=$(awk -v h="$heading" '/^#/ { on = ($0 == h); fence = 0; next } on && /^```json$/ { fence = 1; next } on && /^```$/ { fence = 0; exit } on && fence { print }' "$1")
  [ -n "$block" ] || { echo "example: the guide has no json block under '${heading#\#\#\# }'"; return 1; }
  [ "$(jq -S . <<<"$block" 2>&1)" = "$(jq -S . "$2")" ] || { echo "example: the guide's ${heading#\#\#\# An } is not $named"; return 1; }
  grep -q -F -- "$named" "$1" || { echo "example: the guide does not name $named"; return 1; }
}

# sample_example_agrees <guide> <weather sample>: the guide's example sample is the sample with its first period only.
sample_example_agrees() { example_agrees "$1" <(jq '.properties.periods |= .[:1]' "$2") '### An example sample' "$2"; }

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

# types_agree <guide> <class> <heading>: the guide's table of the object gives each field the JSON type its property has, in its last column.
types_agree() {
  local want have
  want=$(class_fields "$CONTENT/$2.cls" types)
  have=$(table "$1" "### $3" | cut -f1,5)
  [ -n "$want" ] || { echo "JSON type of $2: no property was read from $CONTENT/$2.cls"; return 1; }
  same "JSON type of $2 (the guide's table '$3')" "$want" "$have"
}
all_types_agree() { every_object types_agree "$1"; }

# type_faults_agree <guide> <Loader.cls>: the guide quotes each fault the loader gives for a value of the wrong JSON type ("The value must be an integer." and the others, and "The value must not be null.").
type_faults_agree() {
  local piece rc=0 faults
  faults=$(grep -o -E '"The value must (be (an?|true) [^"]*|not be null\.)"' "$2" | tr -d '"' | sort -u)
  [ -n "$faults" ] || { echo "JSON type faults: no fault sentence was read from $2"; return 1; }
  while IFS= read -r piece; do
    grep -qF -- "\`$piece\`" "$1" || { echo "JSON type faults: the guide does not quote the loader's '$piece'"; rc=1; }
  done <<<"$faults"
  return "$rc"
}

# slot_labels_agree <guide> <Composer.cls>: the guide's table of what each slot shows is the labels of the XData Texts of the composer (the kind "all" is the row *), and the guide describes the later
# slot amount by the composer's own words for it.
slot_labels_agree() {
  local rc=0 want
  same "slot labels" \
    "$(vocab_json "$2" Texts | jq -r '.labels | to_entries[] | (if .key == "all" then "*" else .key end) as $k | .value | to_entries[] | "\($k)\t\(.key)\t\(.value)"')" \
    "$(table "$1" '### What each slot shows')" || rc=1
  want=$(sed -n -E 's/.*tBy\("amount"\).*"rule": "([^:"]*):.*/\1/p' "$2" | head -1)
  [ -n "$want" ] || { echo "slot labels: the composer's words for the later slot amount were not read from $2"; return 1; }
  grep -F -- '`amount`' "$1" | grep -q -F -- "$want" || { echo "slot labels: the guide does not say that the later slot amount shows $want"; rc=1; }
  return "$rc"
}

# weather_agrees <guide> <Weather.cls> <Loader.cls> <repo.test.sh>: 'A weather sample' gives the hours a recorded day reads (Weather's HOURS), says that the day's peak is the highest value, gives the unit and the
# loader's fault sentences for the formats, says that the loader refuses a field that is not in the tables (each of the four classes does), and says that ASSETS.md names the sample (the repo test fails otherwise).
weather_agrees() {
  local guide=$1 weather=$2 loader=$3 repotest=$4 rc=0 sec want have piece class
  sec=$(section "$guide" '## A weather sample')
  [ -n "$sec" ] || { echo "weather sample: the guide has no section 'A weather sample'"; return 1; }
  want=$(sed -n -E 's/^Parameter HOURS = ([0-9]+);$/\1/p' "$weather")
  have=$(grep -o -E 'first [0-9]+ periods' <<<"$sec" | sed -E 's/^first ([0-9]+) periods$/\1/' | sort -u)
  [ -n "$want" ] && [ "$want" = "$have" ] || { echo "weather hours: the guide's first periods '$have' are not Weather's HOURS '$want'"; rc=1; }
  grep -q -F -- 'The highest humidity of <var>hours</var>' "$weather" && grep -q -F -- 'takes the highest `value` of them as its peak' <<<"$sec" \
    || { echo "weather sample: the guide does not say that the day's peak is the highest value, or Weather.Peak no longer is"; rc=1; }
  want=$(sed -n -E 's/^Parameter WEATHERUNIT = "(.*)";$/\1/p' "$loader")
  grep -q -F -- '"The unit must be "' "$loader" && [ -n "$want" ] && grep -q -F -- "The unit must be $want." <<<"$sec" \
    || { echo "weather sample: the guide does not give the loader's unit fault 'The unit must be $want.'"; rc=1; }
  have=$(grep -o -E '"The (time|coordinates) must be [^"]*"' "$loader" | tr -d '"' | sort -u)
  [ -n "$have" ] || { echo "weather sample: no format fault was read from $loader"; return 1; }
  while IFS= read -r piece; do
    grep -qF -- "$piece" <<<"$sec" || { echo "weather sample: the guide does not give the loader's fault '$piece'"; rc=1; }
  done <<<"$have"
  for class in WeatherSample WeatherProperties WeatherPeriod WeatherValue; do
    grep -q -F -- 'Parameter %JSONIGNOREINVALIDFIELD = 0;' "$CONTENT/$class.cls" || { echo "weather sample: $class does not refuse a field that is not in its table"; rc=1; }
  done
  grep -q -F -- 'The loader refuses a field that is not in these tables' <<<"$sec" || { echo "weather sample: the guide does not say that the loader refuses a field that is not in the tables"; rc=1; }
  grep -q -F -- "\`$REPOTEST\` fails when a sample in \`content/weather/\` is not named there" <<<"$sec" || { echo "weather sample: the guide does not name $REPOTEST as the test that fails when a sample is not in ASSETS.md"; rc=1; }
  grep -q -F -- 'is named in `ASSETS.md`' <<<"$sec" && grep -q -F -- 'ASSETS.md does not name the weather sample' "$repotest" \
    || { echo "weather sample: the guide does not say that ASSETS.md names the sample, or $repotest no longer fails without it"; rc=1; }
  return "$rc"
}

# scene_agrees <guide> <Composer.cls> <Lots.cls>: 'Which scene an event becomes' quotes, word for word, the composer's rule texts good-stock (with {days} filled from Lots' MINDAYS), expiring-lot,
# largest-truck and damp-lot.
scene_agrees() {
  local sec days texts id text rc=0 n=0
  sec=$(section "$1" '## Which scene an event becomes')
  [ -n "$sec" ] || { echo "event to scene: the guide has no section 'Which scene an event becomes'"; return 1; }
  days=$(sed -n -E 's/^Parameter MINDAYS = ([0-9]+);$/\1/p' "$3")
  [ -n "$days" ] || { echo "event to scene: MINDAYS was not read from $3"; return 1; }
  texts=$(vocab_json "$2" Texts | jq -r --arg d "$days" '.rules[] | select(.id == "good-stock" or .id == "expiring-lot" or .id == "largest-truck" or .id == "damp-lot") | .id + "\t" + (.text | gsub("\\{days\\}"; $d))')
  while IFS=$'\t' read -r id text; do
    [ -n "$id" ] || continue
    n=$((n + 1))
    grep -q -F -- "\"$text\"" <<<"$sec" || { echo "event to scene: the guide does not quote the rule text $id: \"$text\""; rc=1; }
  done <<<"$texts"
  [ "$n" -eq 4 ] || { echo "event to scene: $n of the 4 rule texts were read from $2"; rc=1; }
  return "$rc"
}

# playthrough_faults_agree <guide> <PlayThrough.cls>: 'What fails a play-through' quotes the class's sentences for an option never taken, an unreachable scene, the two ways a search stops early, a scene
# that failed and a timing past its limit, and its table of timings has each target the class gives and the limit, that target times LIMITFACTOR.
playthrough_faults_agree() {
  local sec want limit factor pairs line name param target code rc=0
  sec=$(section "$1" '## What fails a play-through')
  [ -n "$sec" ] || { echo "play-through faults: the guide has no section 'What fails a play-through'"; return 1; }
  limit=$(sed -n -E 's/^Parameter SEARCHSECONDS = ([0-9]+);$/\1/p' "$2")
  want=$(literal_text "$2" 'was never taken' '<option>' '<scene>') || { echo "play-through faults: the sentence of an option never taken was not read from $2"; return 1; }
  grep -qF -- "$want" <<<"$sec" || { echo "play-through faults: the guide does not quote '$want'"; rc=1; }
  # The class adds the closing period only when the reason has none, so the sentence ends in one period.
  want=$(literal_text "$2" 'is unreachable: ' '<scene>' '<reason>' '' '') || { echo "play-through faults: the sentence of an unreachable scene was not read from $2"; return 1; }
  grep -qF -- "${want%.}" <<<"$sec" || { echo "play-through faults: the guide does not quote '${want%.}'"; rc=1; }
  want=$(literal_text <(sed -n -E 's/^.*= "failed" Return ("The scene ".*)$/\1/p' "$2") 'failed: ' '<scene>' '<kind>' '<day>') || { echo "play-through faults: the sentence of a scene that failed was not read from $2"; return 1; }
  grep -qF -- "$want" <<<"$sec" || { echo "play-through faults: the guide does not quote '$want'"; rc=1; }
  want=$(literal_text "$2" 'past its limit of' '<timing>' '<seconds>' '<limit>') || { echo "play-through faults: the sentence of a timing past its limit was not read from $2"; return 1; }
  grep -qF -- "$want" <<<"$sec" || { echo "play-through faults: the guide does not quote '$want'"; rc=1; }
  want=$(literal_text <(sed -n -E 's/^.*Return (" The search stopped after " _ games.*)$/\1/p' "$2") 'The search stopped' '<games>') || { echo "play-through faults: the games note was not read from $2"; return 1; }
  grep -qF -- "${want# }" <<<"$sec" || { echo "play-through faults: the guide does not quote '${want# }'"; rc=1; }
  want=$(literal_text <(sed -n -E 's/^.*Return (" The search stopped after " _ seconds.*)$/\1/p' "$2") 'The search stopped' '<seconds>' "$limit") || { echo "play-through faults: the seconds note was not read from $2"; return 1; }
  grep -qF -- "${want# }" <<<"$sec" || { echo "play-through faults: the guide does not quote '${want# }'"; rc=1; }
  factor=$(sed -n -E 's/^Parameter LIMITFACTOR = ([0-9]+);$/\1/p' "$2")
  { [ "$factor" = 2 ] && grep -q -F -- 'which is twice its target' <<<"$sec"; } || { echo "play-through faults: the limit is not twice the target (LIMITFACTOR '$factor') or the guide does not say so"; rc=1; }
  pairs=$(grep -o -E '"[A-Za-z]+": \(\.\.Timing\([A-Za-z]+, \.\.#[A-Z]+\)\)' "$2")
  code=""
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    name=${line#\"}
    name=${name%%\"*}
    param=${line##*..#}
    param=${param%%)*}
    target=$(sed -n -E "s/^Parameter $param = ([0-9.]+);\$/\1/p" "$2")
    code="$code$(printf '%s\t%s\t%s' "$name" "$target" "$(awk -v t="$target" -v f="$factor" 'BEGIN { print t * f }')")"$'\n'
  done <<<"$pairs"
  same "play-through faults (the timing table)" "${code%$'\n'}" "$(table "$1" '### The timings' | cut -f1,3,4)" || rc=1
  return "$rc"
}

# queue_wait_agrees <guide> <platform-facts.md>: the sentence of 'What fails a play-through' on a three-scene day's wait in the product's queue gives only figures that platform-facts.md has and says that the
# wait is no less than the least lower end of the ranges below it, and each range there is in the section of platform-facts.md that its bullet cites, a heading that exists.
queue_wait_agrees() {
  local sec para tok heading range lower least="" wait limit body n=0 line said advice rc=0
  sec=$(section "$1" '## What fails a play-through')
  para=$(grep -F -- "in the product's queue" <<<"$sec" | head -1)
  [ -n "$para" ] || { echo "queue wait: the guide has no sentence on the wait of a three-scene day in the product's queue"; return 1; }
  while IFS= read -r tok; do
    [ -n "$tok" ] || continue
    grep -qE -- "(^|[^0-9.])${tok//./\\.}" "$2" || { echo "queue wait: the figure '$tok' is not in $2"; rc=1; }
  done < <(grep -o -E '[0-9]+(\.[0-9]+)? s( |,|\.|:|$)' <<<"$para" | sed -E 's/[ ,.:]$//')
  while IFS= read -r line; do
    range=$(grep -o -E '[0-9]+(\.[0-9]+)? to [0-9]+(\.[0-9]+)? s' <<<"$line" | head -1)
    heading=$(grep -o -E '`## [^`]*`' <<<"$line" | head -1 | tr -d '`')
    [ -n "$range" ] && [ -n "$heading" ] || continue
    n=$((n + 1))
    grep -q -x -F -- "$heading" "$2" || { echo "queue wait: the heading '$heading' is not in $2"; rc=1; continue; }
    body=$(awk -v h="$heading" '$0 == h { on = 1; next } /^## / { on = 0 } on' "$2")
    grep -qF -- "$range" <<<"$body" || { echo "queue wait: the range '$range' is not in the section '$heading' of $2"; rc=1; }
    lower=${range%% to *}
    least=$(awk -v a="$least" -v b="$lower" 'BEGIN { print (a == "" || b + 0 < a + 0) ? b : a }')
  done < <(grep -E '^- ' <<<"$sec")
  [ "$n" -gt 0 ] || { echo "queue wait: the guide gives no measured range with the section that records it"; return 1; }
  wait=$(sed -n -E 's/.*waits ([0-9.]+) s or more.*/\1/p' <<<"$para")
  { [ -n "$wait" ] && awk -v w="$wait" -v l="$least" 'BEGIN { exit !(w + 0 <= l + 0) }'; } || { echo "queue wait: the guide's 'waits $wait s or more' is not at or under the least measured wait $least s"; rc=1; }
  has_all "queue wait (the guide)" "$para" 'The advance timing counts the whole advance' 'the product starts one analysis a second, and the analyses of a day were started 1.00 s apart' "in \`$FACTS\`" || rc=1
  has_all "queue wait (what $2 records)" "$(cat "$2")" 'the gate counts the whole advance' 'one issue analysis per second' 'dispatched exactly 1.00 s apart' || rc=1
  said=$(sed -n -E 's/.*a day with ([a-z]+) scenes waits.*/\1/p' <<<"$para")
  advice=$(sed -n -E 's/.*Keep a recorded day to ([a-z]+) scenes\..*/\1/p' <<<"$para")
  { [ -n "$said" ] && [ -n "$advice" ] && [ "$(wordnum "$advice")" -eq $(($(wordnum "$said") - 1)) ] 2>/dev/null; } || { echo "queue wait: the advice to keep a recorded day to '$advice' scenes is not one scene fewer than the '$said' scenes of the day that waits"; rc=1; }
  while IFS= read -r line; do
    heading=$(grep -o -E '`## [^`]*`' <<<"$line" | head -1 | tr -d '`')
    [ -n "$heading" ] || continue
    awk -v h="$heading" '$0 == h { on = 1; next } /^## / { on = 0 } on' "$2" | grep -q -E -- "$said-(scene|kind)" || { echo "queue wait: the section '$heading' does not record a $said-scene day"; rc=1; }
  done < <(grep -E '^- ' <<<"$sec")
  limit=$(table "$1" '### The timings' | awk -F'\t' '$1 == "advanceToReady" { print $4 }')
  grep -qF -- "half of the $limit s limit or more" <<<"$para" || { echo "queue wait: the guide's sentence does not say 'half of the $limit s limit or more', the limit of the advance timing"; rc=1; }
  awk -v w="$wait" -v l="$limit" 'BEGIN { exit !(l + 0 > 0 && w * 2 >= l + 0) }' || { echo "queue wait: a wait of $wait s or more is not half of the $limit s limit"; rc=1; }
  return "$rc"
}

# no_range_agrees <guide> <PlayThrough.cls>: the guide says that a season with no range is not held to the range's rules, and the first statement of SlipFault and of ThreeKindFault returns no fault when
# slipsPerDayMin or slipsPerDayMax is unset.
no_range_agrees() {
  local method first rc=0
  grep -q -F -- 'A season with no range, such as a small test season, is not held to it.' "$1" || { echo "no slip range: the guide does not say that a season with no range is not held to it"; rc=1; }
  for method in SlipFault ThreeKindFault; do
    first=$(awk -v m="$method" '$0 ~ "^ClassMethod " m "\\(" { f = 1; next } f && /^\{$/ { b = 1; next } f && b { print; exit }' "$2")
    [ "$first" = '    If (design.slipsPerDayMin = "") || (design.slipsPerDayMax = "") Return ""' ] \
      || { echo "no slip range: the first statement of $method is not the return of no fault for a design with no range ('$first')"; rc=1; }
  done
  return "$rc"
}

# slips_min_agrees <guide> <Loader.cls>: the slipsPerDayMin row says that a slip range with the humidity rule needs a humidity scene with only day conditions on every day, and the loader's tDesigned reads both
# ends of the range and the humidity rule.
slips_min_agrees() {
  local row line piece rc=0
  row=$(grep -F -- '| `slipsPerDayMin` |' "$1" | head -1)
  for piece in 'With the `humidity` rule, a slip range also needs a humidity scene with only day conditions on every day' '(check 10 of'; do
    grep -qF -- "$piece" <<<"$row" || { echo "slipsPerDayMin: its row does not say '$piece'"; rc=1; }
  done
  line=$(grep -F -- 'Set tDesigned = ' "$2" | head -1)
  [ -n "$line" ] || { echo "slipsPerDayMin: tDesigned was not read from $2"; return 1; }
  for piece in '%GetTypeOf("slipsPerDayMin")' '%GetTypeOf("slipsPerDayMax")' '..Obj(tRules, "humidity")'; do
    grep -qF -- "$piece" <<<"$line" || { echo "slipsPerDayMin: the loader's tDesigned does not read $piece"; rc=1; }
  done
  return "$rc"
}

# damp_crossing_agrees <guide> <season.json> <weather folder> <GingerbreadWeek.cls>: the guide asks for a dry sample only on a day with a crossing lot and a listed truck due, no longer on every crossing day, and
# gives the first day of Gingerbread Week as a legal damp crossing day: its sample's peak (the highest of the first 24 values) is at or above the humidity line, and the instance test pins that day's kinds as
# expiry and humidity and no slip.
damp_crossing_agrees() {
  local guide=$1 season=$2 label date sample peak line kinds rc=0
  grep -q -F -- 'is needed only on a day that has both a crossing lot and a listed truck due' "$guide" || { echo "damp crossing: the guide does not ask for a dry sample only on a day with a crossing lot and a listed truck due"; rc=1; }
  ! grep -q -F -- 'a day with a lot crossing the expiry line has a sample under the humidity threshold' "$guide" || { echo "damp crossing: the guide still asks for a dry sample on every day with a crossing lot"; rc=1; }
  label=$(jq -r '.days[0].label' "$season")
  date=$(jq -r '.days[0].date' "$season")
  sample=$(jq -r --arg d "$date" '.design.weather[] | select(.date == $d) | .sample' "$season")
  line=$(jq -r '.rules.humidity.threshold' "$season")
  peak=$(jq -r '[.properties.periods[:24][].relativeHumidity.value] | max' "$3/$sample.json")
  [ "$peak" -ge "$line" ] 2>/dev/null || { echo "damp crossing: day 1's peak '$peak' is not at or above the humidity line '$line'"; rc=1; }
  { grep -q -F -- "Gingerbread Week's $label (day 1) is a damp crossing day" "$guide" && grep -q -F -- "its sample peaks at $peak, at or above the line of $line" "$guide"; } \
    || { echo "damp crossing: the guide does not give Gingerbread Week's $label (day 1) as a damp crossing day with a peak of $peak at the line of $line"; rc=1; }
  { grep -q -F -- 'tWantKinds(1) = "expiry,humidity"' "$4" && grep -q -F -- 'tWantSlips(1) = ""' "$4"; } || { echo "damp crossing: the instance test does not pin day 1 as expiry and humidity with no slip"; rc=1; }
  kinds=$(sed -n -E 's/^.*tWantKinds\(1\) = "([a-z]+),([a-z]+)".*$/`\1` and `\2`/p' "$4" | head -1)
  [ -n "$kinds" ] || { echo "damp crossing: the kinds of day 1 were not read from $4"; return 1; }
  grep -q -F -- "a lot crosses the expiry line, and no listed truck slips, so $label raises $kinds and no more." "$guide" || { echo "damp crossing: the guide does not say that on $label a lot crosses the expiry line, no listed truck slips and $label raises $kinds and no more"; rc=1; }
  grep -q -F -- "On a day with a crossing lot and no slip, damp air is allowed:" "$guide" || { echo "damp crossing: the guide does not say that damp air is allowed on a day with a crossing lot and no slip"; rc=1; }
  grep -q -F -- "because that day's truck can slip and damp air would then raise all three kinds." "$guide" || { echo "damp crossing: the guide does not give the reason that a day with a crossing lot and a truck due needs a dry sample"; rc=1; }
  return "$rc"
}

# numword <n>: the number word of 1 to 9.
numword() { case $1 in 1) echo one ;; 2) echo two ;; 3) echo three ;; 4) echo four ;; 5) echo five ;; 6) echo six ;; 7) echo seven ;; 8) echo eight ;; 9) echo nine ;; *) echo "$1" ;; esac; }

# stack_agrees <guide> <stack.sh> <content-gate.sh> [compose file]: 'Before you save' gives the commands of a throwaway stack as the scripts' usage lines have them (the name, up, down and the gate), the profile and
# the CPU cap the script takes, at most the script's MAX_STACKS stacks, the loopback binding (every ports entry of the compose file, default docker-compose.yml, is on 127.0.0.1) and the gate's refusal
# of any other name.
stack_agrees() {
  local sec up down name part gate profile cpus want have rc=0 compose=${4:-$COMPOSEFILE}
  sec=$(section "$1" '## Before you save')
  up=$(sed -n -E 's/^  echo "usage: (ci\/stack\.sh up [^|]*[^ |]) \| .*$/\1/p' "$2" | head -1)
  down=$(sed -n -E 's/^  echo "usage: .* \| (ci\/stack\.sh down) <name> \| .*$/\1/p' "$2" | head -1)
  name=$(sed -n -E 's/^  echo "  names are (ocr-<story-key>-<purpose>);.*$/\1/p' "$2" | head -1)
  gate=$(sed -n -E 's/^  echo "usage: (ci\/content-gate\.sh) <stack> (<season>)" >&2$/\1 NAME \2/p' "$3" | head -1)
  { [ -n "$up" ] && [ -n "$down" ] && [ -n "$name" ] && [ -n "$gate" ]; } || { echo "gate's stack: the usage lines were not read from $2 and $3"; return 1; }
  profile=$(grep -o -E 'OCR_STACK_PROFILE=[a-z]+' <<<"$sec" | head -1 | sed -E 's/^.*=//')
  cpus=$(grep -o -E 'OCR_STACK_CPUS=[0-9.]+' <<<"$sec" | head -1 | sed -E 's/^.*=//')
  grep -qF -- "OCR_STACK_PROFILE=$profile OCR_STACK_CPUS=$cpus bash $up" <<<"$sec" || { echo "gate's stack: 'Before you save' does not give 'bash $up' with OCR_STACK_PROFILE and OCR_STACK_CPUS"; rc=1; }
  grep -qF -- "bash $down $name" <<<"$sec" || { echo "gate's stack: 'Before you save' does not give 'bash $down $name'"; rc=1; }
  grep -qF -- "bash ${gate/NAME/$name}" <<<"$sec" || { echo "gate's stack: 'Before you save' does not give 'bash ${gate/NAME/$name}'"; rc=1; }
  grep -qF -- "docker compose -p $name ps -q iris" <<<"$sec" || { echo "gate's stack: 'Before you save' does not reload with 'docker compose -p $name ps -q iris'"; rc=1; }
  part=$(sed -n -E 's/^  echo "  names are ocr-<story-key>-<purpose>; each part matches ([^ "]*)" >&2$/\1/p' "$2" | head -1)
  { [ -n "$part" ] && grep -qF -- "each matches \`$part\`" <<<"$sec"; } || { echo "gate's stack: 'Before you save' does not say that each name part matches \`$part\` (read from $2)"; rc=1; }
  grep -qF -- "with the \`$profile\` install profile and a cap of $cpus CPUs" <<<"$sec" || { echo "gate's stack: 'Before you save' does not say 'with the \`$profile\` install profile and a cap of $cpus CPUs', as its command gives them"; rc=1; }
  grep -qF -- "The stack is named \`$name\`" <<<"$sec" || { echo "gate's stack: 'Before you save' does not name the stack \`$name\`"; rc=1; }
  grep -q -E "^PROFILES=\"([a-z]+ )*$profile( [a-z]+)*\"\$" "$2" || { echo "gate's stack: '$profile' is not one of the profiles of $2"; rc=1; }
  { grep -q -F -- 'OCR_STACK_CPUS' "$2" && awk -v c="$cpus" 'BEGIN { exit !(c + 0 > 0) }'; } || { echo "gate's stack: the CPU cap '$cpus' is not a positive number $2 takes"; rc=1; }
  want="at most $(numword "$(sed -n -E 's/^MAX_STACKS=([0-9]+)$/\1/p' "$2")") such stacks"
  have=$(grep -o -i -E 'at most [a-z0-9]+ such stacks' <<<"$sec" | tr 'A-Z' 'a-z' | sort -u)
  [ "$want" = "$have" ] || { echo "gate's stack: the guide's '$have' is not '$want' (MAX_STACKS of $2)"; rc=1; }
  { awk '/^ *ports:/ { p = 1; next } p && /^ *- / { n++; if ($0 !~ /^ *- "?127\.0\.0\.1:/) bad = 1; next } p { p = 0 } END { exit !(n > 0 && !bad) }' "$compose" \
      && grep -q -F -- 'ports are bound to 127.0.0.1' <<<"$sec"; } || { echo "gate's stack: the guide does not say that the ports are bound to 127.0.0.1, or $compose publishes a port on another address"; rc=1; }
  { grep -q -F -- "NAME_RE='^ocr-" "$3" && grep -q -F -- 'the content gate refuses any other name' <<<"$sec"; } || { echo "gate's stack: the guide does not say that the content gate refuses a name that is not ocr-..., or the gate does not"; rc=1; }
  return "$rc"
}

# reload_paths_agree <guide> <README.md> <Installer.cls> <content-reload.sh>: 'Every way to load a season' has the README's reload line word for word, the same line for a throwaway stack, the argument names of
# ReloadSeason and of ActivateSeason as the signatures have them, and the SEASONS value; the script runs ReloadSeason in an iris session in the namespace the guide names, and the install step and the reload both go through ActivateSeason.
reload_paths_agree() {
  local sec line want sig method ns rc=0
  sec=$(section "$1" '### Every way to load a season')
  [ -n "$sec" ] || { echo "reload paths: the guide has no section 'Every way to load a season'"; return 1; }
  line=$(grep -E '^bash ci/content-reload\.sh ' "$2" | head -1)
  [ -n "$line" ] || { echo "reload paths: the reload line was not read from $2"; return 1; }
  grep -q -x -F -- "$line" <<<"$sec" || { echo "reload paths: the guide does not give the README's line '$line'"; rc=1; }
  want=${line/docker compose ps/docker compose -p ocr-<story-key>-<purpose> ps}
  want="${want% *} <seasonId>"
  grep -q -x -F -- "$want" <<<"$sec" || { echo "reload paths: the guide does not give the line for a throwaway stack '$want'"; rc=1; }
  for method in ReloadSeason ActivateSeason; do
    sig=$(sed -n -E "s/^ClassMethod $method\((.*)\) As %Status\$/\1/p" "$3" | awk -F', ' '{ for (i = 1; i <= NF; i++) { split($i, a, " "); n = (a[1] == "Output") ? a[2] : a[1]; out = out (i > 1 ? ", " : "") n } print out }')
    [ -n "$sig" ] || { echo "reload paths: the signature of $method was not read from $3"; rc=1; continue; }
    grep -qF -- "OcuRush.Install.Installer.$method($sig)" <<<"$sec" || { echo "reload paths: the guide does not give 'OcuRush.Install.Installer.$method($sig)'"; rc=1; }
  done
  want=$(sed -n -E 's/^Parameter SEASONS = "(.*)";$/\1/p' "$3")
  { [ -n "$want" ] && grep -qF -- "\`$want\`" <<<"$sec"; } || { echo "reload paths: the guide does not quote SEASONS '$want'"; rc=1; }
  ns=$(sed -n -E 's/^.*iris session IRIS -U ([A-Z%]+).*$/\1/p' "$4" | head -1)
  { grep -q -F -- 'ReloadSeason(' "$4" && [ -n "$ns" ] && grep -q -F -- "In an \`iris session\` in the namespace \`$ns\`, which is what the script runs" <<<"$sec"; } \
    || { echo "reload paths: the guide does not run ReloadSeason in the namespace that $4 runs it in ('${ns:-none}')"; rc=1; }
  { grep -q -F -- 'Set tSC = ..ActivateSeason(id, contentDir, 1)' "$3" && grep -q -F -- 'Set tSC = ..ActivateSeason(tSeason)' "$3"; } || { echo "reload paths: $3 no longer activates through ActivateSeason, with replace 1 in the reload and without it in the install step"; rc=1; }
  return "$rc"
}

# wordnum <word>: the number of a number word of one to nine (the word itself when it is not one).
wordnum() { case $1 in one) echo 1 ;; two) echo 2 ;; three) echo 3 ;; four) echo 4 ;; five) echo 5 ;; six) echo 6 ;; seven) echo 7 ;; eight) echo 8 ;; nine) echo 9 ;; *) echo "$1" ;; esac; }

# has_all <label> <text> <fragment>...: fails, naming the label and each fragment, unless the text holds every fragment word for word.
has_all() {
  local label=$1 text=$2 piece rc=0
  shift 2
  for piece in "$@"; do
    grep -qF -- "$piece" <<<"$text" || { echo "$label: '$piece' is not there"; rc=1; }
  done
  return "$rc"
}

# types_named_agree <guide> <Loader.cls>: the paragraph that explains the last column names each JSON type the field tables give and no other, every field table has that column (its header says JSON type), and the
# loader refuses a value that is not a JSON number or has a fraction part where a table says integer.
types_named_agree() {
  local guide=$1 loader=$2 para named used class head hdr rc=0
  para=$(grep -F -- 'The last column of each field table in this guide, `JSON type`' "$guide" | head -1)
  [ -n "$para" ] || { echo "JSON type column: the guide has no paragraph that explains the last column, JSON type"; return 1; }
  named=$(sed -E 's/^.* must have: //; s/\. A value of another type.*$//; s/\([^)]*\)//g' <<<"$para" | grep -o -E '`[a-z ]+`' | tr -d '`')
  used=""
  while IFS='|' read -r class head; do
    used="$used$(table "$guide" "### $head" | cut -f5)"$'\n'
    hdr=$(awk -v h="### $head" '/^#/ { on = ($0 == h); n = 0; next } on && /^\|/ { n++; if (n == 1) { print; exit } }' "$guide")
    [[ $hdr == *'| JSON type |' ]] || { echo "JSON type column: the table '$head' does not end in a column headed JSON type"; rc=1; }
  done <<<"$OBJECTS"
  same "JSON type column: the types the guide names and the types its tables give" "$named" "$(sort -u <<<"${used%$'\n'}")" || rc=1
  has_all "JSON type column" "$para" '`integer` (a JSON number with no fraction part, so `"5"` and `1.5` are refused)' || rc=1
  grep -q -F -- "(type '= \"number\") || '..IsInteger(value)" "$loader" || { echo "JSON type column: the loader no longer refuses what is not a JSON number or has a fraction part, where it wants an integer"; rc=1; }
  return "$rc"
}

# example_types_agree <guide> <season.json>: the sentence after the example season, "`seed` is an integer, `dayZero` a string, ...", gives each named field the JSON type it has in the example, and the introduction says what
# the season's design gives (a slip range, and a sample for each day).
example_types_agree() {
  local guide=$1 season=$2 pair key said real want rc=0 n=0
  grep -q -F -- 'Every value has the JSON type its table gives:' "$guide" || { echo "example types: the guide has no sentence that gives the JSON type of a value of the example season"; return 1; }
  while IFS= read -r pair; do
    [ -n "$pair" ] || continue
    n=$((n + 1))
    key=$(sed -E 's/^`([A-Za-z]+)`.*$/\1/' <<<"$pair")
    said=$(sed -E 's/^`[A-Za-z]+` (is )?an? //' <<<"$pair")
    real=$(jq -r --arg k "$key" '[(., .design) | select(has($k)) | .[$k] | if type == "number" then (if . == floor then "integer" else "number" end) elif type == "array" then (if length > 0 and all(.[]; type == "string") then "array of strings" elif length > 0 and all(.[]; type == "object") then "array of objects" else "array" end) else type end] | unique | join(",")' "$season")
    [ "$said" = "$real" ] || { echo "example types: the guide says '$key' is $said, and it is ${real:-not in the example} in $season"; rc=1; }
  done < <(grep -F -- 'Every value has the JSON type its table gives:' "$guide" | head -1 | grep -o -E '`[A-Za-z]+` (is )?an? (integer|string|boolean|object|array of objects|array of strings)')
  want=$(grep -F -- 'Every value has the JSON type its table gives:' "$guide" | head -1 | sed -E 's/^.*gives: //' | grep -o -E '`[A-Za-z]+`' | wc -l | tr -d ' ')
  { [ "$n" -gt 0 ] && [ "$n" -eq "$want" ]; } || { echo "example types: $n of the $want fields the guide's sentence names were read with one of the JSON types"; rc=1; }
  grep -q -F -- 'its design gives a slip range and the recorded weather of each day' "$guide" || { echo "example types: the guide does not say that the example's design gives a slip range and the recorded weather of each day"; rc=1; }
  jq -e '(.design | has("slipsPerDayMin") and has("slipsPerDayMax")) and ((.design.weather | length) == (.days | length))' "$season" >/dev/null || { echo "example types: the example's design gives no slip range, or no sample for each day"; rc=1; }
  return "$rc"
}

# weather_use_agrees <guide> <season.json> <content dir> <Weather.cls>: the guide says that the sample keeps the shape of the service's answer, which Weather reads for a live and for a recorded forecast, that a day's
# peak makes it damp at or above the line, and that several days, and several seasons, may name one sample, as the example and the committed seasons do.
weather_use_agrees() {
  local guide=$1 season=$2 dir=$3 weather=$4 sec rc=0
  sec=$(section "$guide" '## A weather sample')
  has_all "weather sample use" "$sec" \
    'It keeps the shape of the service'"'"'s answer (`properties.periods`), so the game reads a live forecast and a recorded one the same way.' \
    'A season names its samples in `design.weather`, and several days, and several seasons, may name one.' \
    'The day is damp when that peak is at or above the humidity rule'"'"'s `threshold`.' || rc=1
  grep -q -F -- 'json.loads(text)["properties"]["periods"]' "$weather" || { echo "weather sample use: Weather no longer reads properties.periods"; rc=1; }
  jq -e '[.design.weather[].sample] | length != (unique | length)' "$season" >/dev/null || { echo "weather sample use: no sample of the example season is named by two days"; rc=1; }
  jq -s -e '. as $all | ([$all[] | .design.weather[]?.sample] | unique | length) as $u | ([$all[] | [.design.weather[]?.sample] | unique[]] | length) > $u' "$dir"/*/season.json >/dev/null || { echo "weather sample use: no sample is named by two seasons in $dir"; rc=1; }
  return "$rc"
}

# event_detectors_agree <guide> <Expiry.cls> <LateTrucks.cls> <Humidity.cls> <Vocabulary.cls>: the three bullets of 'Which scene an event becomes' and the sentences on one event of each kind and its lead, each against the detector's own words.
event_detectors_agree() {
  local sec want rc=0
  sec=$(section "$1" '## Which scene an event becomes')
  [ -n "$sec" ] || { echo "event detectors: the guide has no section 'Which scene an event becomes'"; return 1; }
  has_all "event detectors (the guide)" "$sec" \
    'a truck of `lateTrucks` that slips on the day it is due' \
    'a lot that stops being good stock on the day, one that was good stock the day before and is not on the day' \
    'a day whose peak humidity is at or above the humidity rule'"'"'s `threshold`' \
    'A day has at most one event of each kind.' \
    'When several trucks slip, or several lots stop being good stock, they are one event, and its scene is about the lead one.' || rc=1
  want=$(vocab_json "$5" | jq -r '.kinds | length')
  { [ -n "$want" ] && [ "$want" -gt 0 ]; } 2>/dev/null || { echo "event detectors: no event kind was read from $5"; return 1; }
  grep -q -F -- "Each game day the game looks for $(numword "$want") kinds of event, one for each kind of scene" <<<"$sec" || { echo "event detectors: the guide does not say that each game day it looks for $(numword "$want") kinds of event, one for each kind of scene, as the vocabulary has them"; rc=1; }
  has_all "event detectors (the expiry detector $2)" "$(cat "$2")" 'counts it good on <var>previous</var> and not good on <var>date</var>' 'top-level facts are those of the lead lot' || rc=1
  has_all "event detectors (the late-truck detector $3)" "$(cat "$3")" ') into one event' 'top-level facts are those of the lead truck' || rc=1
  has_all "event detectors (the humidity detector $4)" "$(cat "$4")" 'A reading is <b>damp</b> when its peak is at or above the season' 'If +reading.peakHumidity < rule.threshold Return ""' || rc=1
  return "$rc"
}

# check_refs_agree <guide>: the two checks that 'Which scene an event becomes' cites by number are the numbered items of 'What the loader checks' that say so.
check_refs_agree() {
  local sec nine ten rc=0
  sec=$(section "$1" '## Which scene an event becomes')
  nine=$(grep -o -E '^[0-9]+\. No day can produce more scenes than' "$1" | head -1 | cut -d. -f1)
  ten=$(grep -o -E '^[0-9]+\. On each day' "$1" | head -1 | cut -d. -f1)
  { [ -n "$sec" ] && [ -n "$nine" ] && [ -n "$ten" ]; } || { echo "check references: the section, or the checks on the scene count and on a day's scenes, were not found in the guide"; return 1; }
  grep -qF -- "more than \`maxScenesPerDay\` (check $nine of \"What the loader checks\")" <<<"$sec" || { echo "check references: the section does not cite check $nine, the check of the scene count, for maxScenesPerDay"; rc=1; }
  has_all "check references" "$sec" 'The game then takes the first scene of the event'"'"'s kind whose conditions hold (see "The trigger").' || rc=1
  grep -q -x -F -- '### The trigger' "$1" || { echo "check references: the guide has no section 'The trigger' for the section to cite"; rc=1; }
  grep -qF -- "stops its advance (check $ten)" <<<"$sec" || { echo "check references: the section does not cite check $ten, the check of a day's scenes, for an event that matches no scene"; rc=1; }
  return "$rc"
}

# load_docs_agree <guide> <Installer.cls>: what 'Every way to load a season' says that the two methods do (ActivateSeason is the one way, replace 0 and 1, the reload's keep branch, ReloadSeason's steps, what
# an empty contentDir means and that report is an output argument) against the methods' own doc comments, signature and calls.
load_docs_agree() {
  local sec rc=0 n
  sec=$(section "$1" '### Every way to load a season')
  [ -n "$sec" ] || { echo "load docs: the guide has no section 'Every way to load a season'"; return 1; }
  has_all "load docs (the guide)" "$sec" \
    '`ActivateSeason` is the one path that makes a season active. The install step always runs it, and a reload runs it unless the reload keeps the game'"'"'s dataset.' \
    'It holds the turn, loads the season, starts a new game and plays the season through.' \
    '`report` is the play-through'"'"'s report, which the call fills in.' \
    'With `replace` 0 it stops where the rows of another season are present, and with 1 it removes them first.' \
    '`ReloadSeason` runs it with `replace` 1 when the reload cannot keep the game'"'"'s dataset.' \
    '(empty: the `content/` folder the instance was installed with)' \
    '`report` is an output argument: pass it as `.report`.' || rc=1
  has_all "load docs (the installer $2)" "$(cat "$2")" \
    '(empty: <b>content/</b> under the installed root)' \
    'contentDir As %String = "", Output report As %DynamicObject) As %Status' \
    'Makes the season <var>id</var> the active season, the one way to do it (AD-4)' \
    'With <var>replace</var> 0: with another season active and its rows present, stop' \
    'With <var>replace</var> 1 the three stops become the removal of the rows' \
    'and plays it through (' \
    'holding the turn from the first step to the last' \
    'Then it starts a new game (<method>StepNewGame</method>' \
    'otherwise it activates the season in replace mode' \
    '<var>report</var> is the play-through'"'"'s report' || rc=1
  n=$(grep -c -F -- '..ActivateSeason(' "$2")
  [ "$n" -eq 2 ] || { echo "load docs: $2 calls ActivateSeason $n times, not twice (the install step and the reload)"; rc=1; }
  awk '/^ *Set tSC = \.\.ActivateSeason\(id, contentDir, 1\)$/ { found = 1; ok = (prev ~ /^ *\} Else \{$/) } { prev = $0 } END { exit !(found && ok) }' "$2" || { echo "load docs: the reload no longer calls ActivateSeason only in the branch that does not keep the dataset"; rc=1; }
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
check "every schema class of the season and scene files has a field table in the guide" objects_listed "$CONTENT"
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
check "the guide's field tables give each field the JSON type its property has" all_types_agree "$GUIDE"
check "the guide quotes the loader's faults for a value of the wrong JSON type" type_faults_agree "$GUIDE" "$LOADER"
check "the guide's example season is gingerbread-week's season.json" example_agrees "$GUIDE" "$SEASONGW" '### An example season'
check "the guide's example sample is nws-2026-12-07.json with its first period only" sample_example_agrees "$GUIDE" "$SAMPLE"
check "the guide's label of each slot is the composer's, and its words for the later slot amount are the composer's" slot_labels_agree "$GUIDE" "$COMPOSER"
check "the guide's weather sample section gives Weather's hours, the unit, the loader's format faults, the unrefused fields and the ASSETS.md rule" weather_agrees "$GUIDE" "$WEATHERCLS" "$LOADER" "$REPOTEST"
check "the guide quotes the composer's rule texts that say which scene an event becomes" scene_agrees "$GUIDE" "$COMPOSER" "$LOTS"
check "the guide quotes the play-through's fault sentences and gives its timings' targets and limits" playthrough_faults_agree "$GUIDE" "$PLAYTHROUGH"
check "the guide's queue wait of a three-scene day is measured in the sections of platform-facts.md that it cites" queue_wait_agrees "$GUIDE" "$FACTS"
check "the guide says that a season with no slip range is not held to the range's rules, as the play-through's first statements have it" no_range_agrees "$GUIDE" "$PLAYTHROUGH"
check "the guide's slipsPerDayMin row gives the humidity scene a slip range needs, as the loader's tDesigned reads it" slips_min_agrees "$GUIDE" "$LOADER"
check "the guide gives Gingerbread Week's first day as a legal damp crossing day and asks for a dry sample only where a truck can slip" damp_crossing_agrees "$GUIDE" "$SEASONGW" "$WEATHERDIR" "$GWTEST"
check "the guide's throwaway stack commands, name, count, profile and loopback binding are ci/stack.sh's and ci/content-gate.sh's" stack_agrees "$GUIDE" "$STACKSH" "$CONTENT_GATE"
check "the guide's ways to load a season are the README's line, the script's, ReloadSeason's and ActivateSeason's arguments and the SEASONS value" reload_paths_agree "$GUIDE" "$README" "$INSTALLER" "$RELOAD"
check "the guide's JSON type column is explained with the types its tables give, and the loader refuses a non-integer where a table says integer" types_named_agree "$GUIDE" "$LOADER"
check "the guide's sentence on the example season's JSON types, and what its design gives, are the example's" example_types_agree "$GUIDE" "$SEASONGW"
check "the guide's use of a weather sample (its shape, the damp line, the samples that days and seasons share) is the code's and the content's" weather_use_agrees "$GUIDE" "$SEASONGW" content "$WEATHERCLS"
check "the guide's three event detectors, its one event of each kind and its lead one are the detectors' own words" event_detectors_agree "$GUIDE" src/OcuRush/Engine/Expiry.cls src/OcuRush/Engine/LateTrucks.cls src/OcuRush/Engine/Humidity.cls "$VOCAB"
check "the checks that 'Which scene an event becomes' cites by number are those of 'What the loader checks'" check_refs_agree "$GUIDE"
check "the guide's account of ReloadSeason and ActivateSeason is their doc comments' and calls'" load_docs_agree "$GUIDE" "$INSTALLER"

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
sed -E 's/^\| `threshold` \| The peak humidity, in whole percent, at or above which a day is damp\. \| yes \| 77 to 100 \| integer \|$/| `threshold` | The peak humidity, in whole percent, at or above which a day is damp. | yes | 78 to 100 | integer |/' "$GUIDE" >"$SCRATCH/guide-limit.md"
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
sed -E 's/^(\| `maxScenesPerDay` \|.*\| )at least 1 \| integer \|$/\1at least 10 | integer |/' "$GUIDE" >"$SCRATCH/guide-limit-widened.md"
sed -E 's/^(\| `after` \|.*\| no \| )\| integer \|$/\1at least 1 | integer |/' "$GUIDE" >"$SCRATCH/guide-limit-added.md"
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

# The new parts of the guide, each broken on a copy of the guide and on a copy of the code or the script it is read from; each must fail and name its part.
sed -E 's/^(\| `seed` \|.*\| )integer \|$/\1string |/' "$GUIDE" >"$SCRATCH/guide-type-cell.md"
sed -E 's/^(\| `scenes` \|.*\| )array of strings \|$/\1array of objects |/' "$GUIDE" >"$SCRATCH/guide-type-list.md"
sed -E 's/`The value must be a JSON array\.`/the array fault/' "$GUIDE" >"$SCRATCH/guide-type-fault.md"
sed -E 's/"The value must be an integer\."/"The value must be a whole number."/' "$LOADER" >"$SCRATCH/loader-type-fault.cls"
sed -E 's/ A null gives `The value must not be null\.`//' "$GUIDE" >"$SCRATCH/guide-null-fault.md"
mkdir "$SCRATCH/schema-type" "$SCRATCH/schema-weather-limit"
cp "$CONTENT"/*.cls "$SCRATCH/schema-type/"
cp "$CONTENT"/*.cls "$SCRATCH/schema-weather-limit/"
sed -E 's/^Property days As %Integer\(MINVAL = 1\)/Property days As %String(MINVAL = 1)/' "$CONTENT/Forecast.cls" >"$SCRATCH/schema-type/Forecast.cls"
sed -E 's/^Property unitCode As %String\(MAXLEN = 32\)/Property unitCode As %String(MAXLEN = 31)/' "$CONTENT/WeatherValue.cls" >"$SCRATCH/schema-weather-limit/WeatherValue.cls"
sed -E '/^\| `number` \|/d' "$GUIDE" >"$SCRATCH/guide-weather-row-deleted.md"
sed -E 's/"seed": 1217/"seed": 1218/' "$GUIDE" >"$SCRATCH/guide-example-season.md"
sed -E 's#`content/gingerbread-week/season\.json`#`content/season.json`#' "$GUIDE" >"$SCRATCH/guide-example-season-name.md"
sed -E 's/"value": 93\}\}/"value": 94}}/' "$GUIDE" >"$SCRATCH/guide-example-sample.md"
# schema_types <dir> <guide>: the JSON types of a forecast's fields, read from the schema classes in <dir>; schema_weather_fields <dir> <guide>: the fields of a humidity value.
schema_types() { local CONTENT=$1; types_agree "$2" Forecast "A forecast"; }
schema_weather_fields() { local CONTENT=$1; fields_agree "$2" WeatherValue "A humidity value"; }

check "a JSON type the guide changed is found" fails_with "JSON type of Design" all_types_agree "$SCRATCH/guide-type-cell.md"
check "a JSON type of a list the guide changed is found" fails_with "JSON type of Season" all_types_agree "$SCRATCH/guide-type-list.md"
check "a property type the schema class changed is found" fails_with "JSON type of Forecast" schema_types "$SCRATCH/schema-type" "$GUIDE"
check "a type fault the guide stopped quoting is found" fails_with "JSON type faults" type_faults_agree "$SCRATCH/guide-type-fault.md" "$LOADER"
check "a type fault the loader changed is found" fails_with "JSON type faults" type_faults_agree "$GUIDE" "$SCRATCH/loader-type-fault.cls"
check "the null fault the guide stopped quoting is found" fails_with "JSON type faults" type_faults_agree "$SCRATCH/guide-null-fault.md" "$LOADER"
check "a weather field row deleted from the guide is found" fails_with "fields of WeatherPeriod" all_fields_agree "$SCRATCH/guide-weather-row-deleted.md"
check "a limit a weather class changed is found" fails_with "limit of 'unitCode'" schema_weather_fields "$SCRATCH/schema-weather-limit" "$GUIDE"
check "a value the guide changed in its example season is found" fails_with "example season" example_agrees "$SCRATCH/guide-example-season.md" "$SEASONGW" '### An example season'
check "an example season the guide does not name is found" fails_with "does not name content/gingerbread-week/season.json" example_agrees "$SCRATCH/guide-example-season-name.md" "$SEASONGW" '### An example season'
check "a value the guide changed in its example sample is found" fails_with "example sample" sample_example_agrees "$SCRATCH/guide-example-sample.md" "$SAMPLE"

# The slot labels and the later slot.
sed -E 's/^(\| `supplier` \| `due` \| )Was due \|$/\1Due \|/' "$GUIDE" >"$SCRATCH/guide-slot-label.md"
sed -E 's/shows what the later effect cost/shows its cost/' "$GUIDE" >"$SCRATCH/guide-amount.md"
sed -E 's/"due": "Was due"/"due": "Due on"/' "$COMPOSER" >"$SCRATCH/composer-label.cls"
sed -E 's/what the later effect cost:/what the effect cost:/' "$COMPOSER" >"$SCRATCH/composer-amount.cls"
check "a slot label the guide changed is found" fails_with "slot labels" slot_labels_agree "$SCRATCH/guide-slot-label.md" "$COMPOSER"
check "a slot label the composer renamed is found" fails_with "slot labels" slot_labels_agree "$GUIDE" "$SCRATCH/composer-label.cls"
check "a later slot the guide describes in other words is found" fails_with "later slot amount" slot_labels_agree "$SCRATCH/guide-amount.md" "$COMPOSER"
check "a later slot the composer describes in other words is found" fails_with "later slot amount" slot_labels_agree "$GUIDE" "$SCRATCH/composer-amount.cls"

# The weather sample's hours, unit, formats, unrefused fields and listing.
mkdir "$SCRATCH/schema-weather-refuse"
cp "$CONTENT"/*.cls "$SCRATCH/schema-weather-refuse/"
sed -E 's/^Parameter HOURS = 24;/Parameter HOURS = 48;/' "$WEATHERCLS" >"$SCRATCH/weather-hours.cls"
sed -E 's/first 24 periods/first 12 periods/' "$GUIDE" >"$SCRATCH/guide-weather-hours.md"
sed -E 's/^Parameter WEATHERUNIT = "wmoUnit:percent";/Parameter WEATHERUNIT = "wmoUnit:fraction";/' "$LOADER" >"$SCRATCH/loader-unit.cls"
sed -E 's/"The time must be written YYYY-MM-DDTHH:MM:SSZ\."/"The time must be a UTC time."/' "$LOADER" >"$SCRATCH/loader-time.cls"
sed -E 's/is named in `ASSETS\.md`/is listed somewhere/' "$GUIDE" >"$SCRATCH/guide-assets.md"
sed -E 's/ASSETS\.md does not name the weather sample/ASSETS.md misses a sample/' "$REPOTEST" >"$SCRATCH/repotest-assets.sh"
sed -E 's/^Parameter %JSONIGNOREINVALIDFIELD = 0;$//' "$CONTENT/WeatherPeriod.cls" >"$SCRATCH/schema-weather-refuse/WeatherPeriod.cls"
sed -E 's/takes the highest `value` of them as its peak/takes the first `value` as its peak/' "$GUIDE" >"$SCRATCH/guide-weather-peak.md"
# schema_weather <dir> <guide>: the weather section, read against the schema classes in <dir>.
schema_weather() { local CONTENT=$1; weather_agrees "$2" "$WEATHERCLS" "$LOADER" "$REPOTEST"; }
check "weather hours the code changed are found" fails_with "weather hours" weather_agrees "$GUIDE" "$SCRATCH/weather-hours.cls" "$LOADER" "$REPOTEST"
check "weather hours the guide changed in its weather section are found" fails_with "weather hours" weather_agrees "$SCRATCH/guide-weather-hours.md" "$WEATHERCLS" "$LOADER" "$REPOTEST"
check "a weather unit the loader changed is found" fails_with "unit fault" weather_agrees "$GUIDE" "$WEATHERCLS" "$SCRATCH/loader-unit.cls" "$REPOTEST"
check "a time fault the loader changed is found" fails_with "weather sample: the guide does not give the loader's fault" weather_agrees "$GUIDE" "$WEATHERCLS" "$SCRATCH/loader-time.cls" "$REPOTEST"
check "a guide that no longer says ASSETS.md names the sample is found" fails_with "ASSETS.md" weather_agrees "$SCRATCH/guide-assets.md" "$WEATHERCLS" "$LOADER" "$REPOTEST"
check "a repo test that no longer fails without the listing is found" fails_with "ASSETS.md" weather_agrees "$GUIDE" "$WEATHERCLS" "$LOADER" "$SCRATCH/repotest-assets.sh"
check "a weather class that no longer refuses unknown fields is found" fails_with "WeatherPeriod does not refuse" schema_weather "$SCRATCH/schema-weather-refuse" "$GUIDE"
check "a peak the guide takes in other words is found" fails_with "the highest value" weather_agrees "$SCRATCH/guide-weather-peak.md" "$WEATHERCLS" "$LOADER" "$REPOTEST"

# Which scene an event becomes.
sed -E 's/the largest lot that stopped being good stock/the biggest lot that stopped being good stock/' "$COMPOSER" >"$SCRATCH/composer-rule.cls"
sed -E 's/The scene is about the late truck with the most units\./The scene is about the late truck./' "$GUIDE" >"$SCRATCH/guide-rule.md"
sed -E 's/^Parameter MINDAYS = 21;/Parameter MINDAYS = 14;/' "$LOTS" >"$SCRATCH/lots-mindays.cls"
sed -E 's/A lot is good stock while it expires more than 21 days after the game date\./A lot is good stock while it expires after the game date./' "$GUIDE" >"$SCRATCH/guide-good-stock.md"
check "a rule text the composer changed is found" fails_with "event to scene" scene_agrees "$GUIDE" "$SCRATCH/composer-rule.cls" "$LOTS"
check "a rule text the guide stopped quoting is found" fails_with "largest-truck" scene_agrees "$SCRATCH/guide-rule.md" "$COMPOSER" "$LOTS"
check "good-stock days the code changed are found" fails_with "good-stock" scene_agrees "$GUIDE" "$COMPOSER" "$SCRATCH/lots-mindays.cls"
check "a good-stock text the guide changed is found" fails_with "good-stock" scene_agrees "$SCRATCH/guide-good-stock.md" "$COMPOSER" "$LOTS"

# What fails a play-through.
sed -E 's/ was never taken\."/ was not taken."/' "$PLAYTHROUGH" >"$SCRATCH/playthrough-never.cls"
sed -E 's/\) failed: "/) did not work: "/' "$PLAYTHROUGH" >"$SCRATCH/playthrough-failed.cls"
sed -E 's/ games, its limit, before every path was tried\./ games, its limit./' "$PLAYTHROUGH" >"$SCRATCH/playthrough-stop.cls"
sed -E 's/^Parameter ADVANCETARGET = 2;/Parameter ADVANCETARGET = 3;/' "$PLAYTHROUGH" >"$SCRATCH/playthrough-target.cls"
sed -E 's/^(\| `reset` \|.*\| 1 \| )2 \|$/\13 |/' "$GUIDE" >"$SCRATCH/guide-limit-reset.md"
sed -E 's/`The scene <scene> is unreachable: <reason>\.`/`The scene is unreachable.`/' "$GUIDE" >"$SCRATCH/guide-unreachable.md"
sed -E 's/its limit of 300 s,/its limit of 200 s,/' "$GUIDE" >"$SCRATCH/guide-search-limit.md"
check "a fault sentence the play-through changed is found" fails_with "play-through faults" playthrough_faults_agree "$GUIDE" "$SCRATCH/playthrough-never.cls"
check "the sentence of a failed scene the play-through changed is found" fails_with "play-through faults" playthrough_faults_agree "$GUIDE" "$SCRATCH/playthrough-failed.cls"
check "a note of a search that stopped early that the play-through changed is found" fails_with "play-through faults" playthrough_faults_agree "$GUIDE" "$SCRATCH/playthrough-stop.cls"
check "a timing target the play-through changed is found" fails_with "play-through faults (the timing table)" playthrough_faults_agree "$GUIDE" "$SCRATCH/playthrough-target.cls"
check "a timing limit the guide changed is found" fails_with "play-through faults (the timing table)" playthrough_faults_agree "$SCRATCH/guide-limit-reset.md" "$PLAYTHROUGH"
check "a fault sentence the guide stopped quoting is found" fails_with "is unreachable" playthrough_faults_agree "$SCRATCH/guide-unreachable.md" "$PLAYTHROUGH"
check "a search limit the guide changed in its note is found" fails_with "play-through faults" playthrough_faults_agree "$SCRATCH/guide-search-limit.md" "$PLAYTHROUGH"

# The queue wait.
sed -E 's/2\.05 to 3\.01 s/2.5 to 3.01 s/' "$GUIDE" >"$SCRATCH/guide-queue-range.md"
sed -E 's/Timings on slower CPUs \(measured, Story 8\.2b\)/Timings on faster CPUs (measured, Story 8.2b)/' "$GUIDE" >"$SCRATCH/guide-queue-heading.md"
sed -E 's/waits 2 s or more/waits 3 s or more/' "$GUIDE" >"$SCRATCH/guide-queue-floor.md"
sed -E 's/started 1\.00 s apart/started 1.07 s apart/' "$GUIDE" >"$SCRATCH/guide-queue-figure.md"
sed -E 's/half of the 4 s limit or more/half of the 5 s limit or more/' "$GUIDE" >"$SCRATCH/guide-queue-limit.md"
sed -E 's/(waits )2( s or more)/\11\2/' "$GUIDE" >"$SCRATCH/guide-queue-half.md"
sed -E 's/2\.404 to 3\.013 s/2.404 to 3.0 s/' "$FACTS" >"$SCRATCH/facts-queue-range.md"
check "a queue wait range the guide changed is found" fails_with "queue wait" queue_wait_agrees "$SCRATCH/guide-queue-range.md" "$FACTS"
check "a cited section heading the guide changed is found" fails_with "queue wait" queue_wait_agrees "$SCRATCH/guide-queue-heading.md" "$FACTS"
check "a floor above the least measured wait is found" fails_with "queue wait" queue_wait_agrees "$SCRATCH/guide-queue-floor.md" "$FACTS"
check "a figure that platform-facts.md does not have is found" fails_with "queue wait" queue_wait_agrees "$SCRATCH/guide-queue-figure.md" "$FACTS"
check "a limit that is not the advance timing's is found" fails_with "queue wait" queue_wait_agrees "$SCRATCH/guide-queue-limit.md" "$FACTS"
check "a wait under half of the limit is found" fails_with "queue wait" queue_wait_agrees "$SCRATCH/guide-queue-half.md" "$FACTS"
check "a measured range that platform-facts.md changed is found" fails_with "queue wait" queue_wait_agrees "$GUIDE" "$SCRATCH/facts-queue-range.md"

# The no-range exemption, the slipsPerDayMin row and the damp crossing day.
sed -E 's/ A season with no range, such as a small test season, is not held to it\.//' "$GUIDE" >"$SCRATCH/guide-no-range.md"
awk '/^ClassMethod ThreeKindFault/ { f = 1 } f && /slipsPerDayMin = ""/ && !d { d = 1; next } { print }' "$PLAYTHROUGH" >"$SCRATCH/playthrough-no-range.cls"
sed -E 's/ With the `humidity` rule, a slip range also needs a humidity scene with only day conditions on every day \(check 10 of "What the loader checks"\)\.//' "$GUIDE" >"$SCRATCH/guide-slips-min.md"
sed -E 's/ && \$IsObject\(\.\.Obj\(tRules, "humidity"\)\)//' "$LOADER" >"$SCRATCH/loader-designed.cls"
sed -E "s/Gingerbread Week's Monday \(day 1\)/Gingerbread Week's Tuesday (day 1)/" "$GUIDE" >"$SCRATCH/guide-damp-tuesday.md"
{ cat "$GUIDE"; echo "Set the weather and the lots' expiry dates so that a day with a lot crossing the expiry line has a sample under the humidity threshold."; } >"$SCRATCH/guide-damp-old.md"
sed -E 's/is needed only on a day that has both a crossing lot and a listed truck due/is needed on every day/' "$GUIDE" >"$SCRATCH/guide-damp-every.md"
sed -E 's/tWantKinds\(1\) = "expiry,humidity"/tWantKinds(1) = "expiry,supplier"/' "$GWTEST" >"$SCRATCH/gingerbread-kinds.cls"
jq '.rules.humidity.threshold = 94' "$SEASONGW" >"$SCRATCH/season-line.json"
check "a guide that lost the no-range sentence is found" fails_with "no slip range" no_range_agrees "$SCRATCH/guide-no-range.md" "$PLAYTHROUGH"
check "a play-through that no longer returns no fault for a design with no range is found" fails_with "no slip range" no_range_agrees "$GUIDE" "$SCRATCH/playthrough-no-range.cls"
check "a slipsPerDayMin row without the humidity scene it needs is found" fails_with "slipsPerDayMin" slips_min_agrees "$SCRATCH/guide-slips-min.md" "$LOADER"
check "a loader whose tDesigned no longer reads the humidity rule is found" fails_with "slipsPerDayMin" slips_min_agrees "$GUIDE" "$SCRATCH/loader-designed.cls"
check "a damp crossing day the guide moved to Tuesday is found" fails_with "damp crossing" damp_crossing_agrees "$SCRATCH/guide-damp-tuesday.md" "$SEASONGW" "$WEATHERDIR" "$GWTEST"
check "a guide that keeps the old sentence on every crossing day is found" fails_with "damp crossing" damp_crossing_agrees "$SCRATCH/guide-damp-old.md" "$SEASONGW" "$WEATHERDIR" "$GWTEST"
check "a guide that asks for a dry sample on every day is found" fails_with "damp crossing" damp_crossing_agrees "$SCRATCH/guide-damp-every.md" "$SEASONGW" "$WEATHERDIR" "$GWTEST"
check "an instance test that no longer pins day 1 as expiry and humidity is found" fails_with "damp crossing" damp_crossing_agrees "$GUIDE" "$SEASONGW" "$WEATHERDIR" "$SCRATCH/gingerbread-kinds.cls"
check "a humidity line above day 1's peak is found" fails_with "damp crossing" damp_crossing_agrees "$GUIDE" "$SCRATCH/season-line.json" "$WEATHERDIR" "$GWTEST"

# The gate's stack.
sed -E 's/ci\/stack\.sh up <story-key> <purpose>/ci\/stack.sh up <key> <purpose>/' "$STACKSH" >"$SCRATCH/stack-usage.sh"
sed -E 's/^MAX_STACKS=2$/MAX_STACKS=3/' "$STACKSH" >"$SCRATCH/stack-max.sh"
sed -E 's/^PROFILES="local demo test"$/PROFILES="demo test"/' "$STACKSH" >"$SCRATCH/stack-profiles.sh"
sed -E "s/^NAME_RE='\^ocr-/NAME_RE='^dev-/" "$CONTENT_GATE" >"$SCRATCH/content-gate-name.sh"
sed -E 's/At most two such stacks/At most three such stacks/' "$GUIDE" >"$SCRATCH/guide-stacks.md"
sed -E 's/each part matches \[a-z0-9\]\[a-z0-9-\]\*/each part matches [a-z]*/' "$STACKSH" >"$SCRATCH/stack-part.sh"
sed -E 's/each matches `\[a-z0-9\]\[a-z0-9-\]\*`/each matches `[a-z]*`/' "$GUIDE" >"$SCRATCH/guide-part.md"
sed -E 's/OCR_STACK_PROFILE=local/OCR_STACK_PROFILE=prod/' "$GUIDE" >"$SCRATCH/guide-profile.md"
sed -E 's/bash ci\/stack\.sh down ocr-<story-key>-<purpose>/bash ci\/stack.sh down <name>/' "$GUIDE" >"$SCRATCH/guide-down.md"
sed -E 's/the stack.s ports are bound to 127\.0\.0\.1/the stack is open to the network/' "$GUIDE" >"$SCRATCH/guide-loopback.md"
check "a stack usage line the script changed is found" fails_with "gate's stack" stack_agrees "$GUIDE" "$SCRATCH/stack-usage.sh" "$CONTENT_GATE"
check "a stack count the script changed is found" fails_with "gate's stack" stack_agrees "$GUIDE" "$SCRATCH/stack-max.sh" "$CONTENT_GATE"
check "a stack count the guide changed is found" fails_with "gate's stack" stack_agrees "$SCRATCH/guide-stacks.md" "$STACKSH" "$CONTENT_GATE"
check "a name pattern the script changed is found" fails_with "gate's stack" stack_agrees "$GUIDE" "$SCRATCH/stack-part.sh" "$CONTENT_GATE"
check "a name pattern the guide changed is found" fails_with "gate's stack" stack_agrees "$SCRATCH/guide-part.md" "$STACKSH" "$CONTENT_GATE"
check "an install profile the script does not have is found" fails_with "gate's stack" stack_agrees "$SCRATCH/guide-profile.md" "$STACKSH" "$CONTENT_GATE"
check "a profile the script dropped is found" fails_with "gate's stack" stack_agrees "$GUIDE" "$SCRATCH/stack-profiles.sh" "$CONTENT_GATE"
check "a down command that no longer names the stack is found" fails_with "gate's stack" stack_agrees "$SCRATCH/guide-down.md" "$STACKSH" "$CONTENT_GATE"
check "a loopback sentence the guide changed is found" fails_with "gate's stack" stack_agrees "$SCRATCH/guide-loopback.md" "$STACKSH" "$CONTENT_GATE"
check "a name rule the content gate changed is found" fails_with "gate's stack" stack_agrees "$GUIDE" "$STACKSH" "$SCRATCH/content-gate-name.sh"

# The ways to load a season.
sed -E 's/ gingerbread-week$/ rush-week/' "$README" >"$SCRATCH/readme-reload.md"
sed -E 's/^(bash ci\/content-reload\.sh "\$\(docker compose ps -q iris\)") gingerbread-week$/\1 rush-week/' "$GUIDE" >"$SCRATCH/guide-readme-line.md"
sed -E 's/ocr-<story-key>-<purpose> ps -q iris\)" <seasonId>/ocr-<story-key>-<purpose> ps -q iris)" gingerbread-week/' "$GUIDE" >"$SCRATCH/guide-throwaway-line.md"
sed -E 's/^(ClassMethod ReloadSeason\(id As %String, )contentDir/\1dir/' "$INSTALLER" >"$SCRATCH/installer-reload.cls"
sed -E 's/^(ClassMethod ActivateSeason\(id As %String, contentDir As %String = "", )replace/\1force/' "$INSTALLER" >"$SCRATCH/installer-activate.cls"
sed -E 's/^Parameter SEASONS = "local:rush-week,/Parameter SEASONS = "local:rush-days,/' "$INSTALLER" >"$SCRATCH/installer-seasons.cls"
sed -E 's/Set tSC = \.\.ActivateSeason\(id, contentDir, 1\)/Set tSC = ..Activate(id, contentDir, 1)/' "$INSTALLER" >"$SCRATCH/installer-path.cls"
check "a reload line the README changed is found" fails_with "reload paths" reload_paths_agree "$GUIDE" "$SCRATCH/readme-reload.md" "$INSTALLER" "$RELOAD"
check "a reload line the guide changed to another season is found" fails_with "reload paths" reload_paths_agree "$SCRATCH/guide-readme-line.md" "$README" "$INSTALLER" "$RELOAD"
check "a reload line for a throwaway stack the guide changed is found" fails_with "reload paths" reload_paths_agree "$SCRATCH/guide-throwaway-line.md" "$README" "$INSTALLER" "$RELOAD"
check "an argument of ReloadSeason that the class renamed is found" fails_with "reload paths" reload_paths_agree "$GUIDE" "$README" "$SCRATCH/installer-reload.cls" "$RELOAD"
check "an argument of ActivateSeason that the class renamed is found" fails_with "reload paths" reload_paths_agree "$GUIDE" "$README" "$SCRATCH/installer-activate.cls" "$RELOAD"
check "a SEASONS value the class changed is found" fails_with "reload paths" reload_paths_agree "$GUIDE" "$README" "$SCRATCH/installer-seasons.cls" "$RELOAD"
check "an activation path the reload no longer uses is found" fails_with "reload paths" reload_paths_agree "$GUIDE" "$README" "$SCRATCH/installer-path.cls" "$RELOAD"

# What the test of the guide's first version left unpinned (QA): the JSON type column's own words, the sentence on the example's types, how a weather sample is used, the detectors' words, the cited check numbers,
# what the two load methods do, the stack's prose and the advice on a recorded day. Each is broken on a copy of the guide and on a copy of what it is read from.
sed -E 's/`array of objects` or `array of strings`\. A value/`array of objects`. A value/' "$GUIDE" >"$SCRATCH/guide-types-named.md"
sed -E 's/\(a JSON number with no fraction part, so `"5"` and `1\.5` are refused\)/(a JSON number)/' "$GUIDE" >"$SCRATCH/guide-integer-def.md"
sed -E 's/^(\| Field \| Holds \| Required \| Limit \|) JSON type \|$/\1 Type |/' "$GUIDE" >"$SCRATCH/guide-type-header.md"
sed -E "s/\(type '= \"number\"\) \|\| '\.\.IsInteger\(value\)/(type '= \"number\")/" "$LOADER" >"$SCRATCH/loader-integer.cls"
sed -E 's/`dayZero` a string/`dayZero` an integer/' "$GUIDE" >"$SCRATCH/guide-example-types.md"
sed -E 's/"seed": 1217/"seed": "1217"/' "$SEASONGW" >"$SCRATCH/season-seed-string.json"
sed -E 's/its design gives a slip range and the recorded weather of each day/its design gives a slip range/' "$GUIDE" >"$SCRATCH/guide-example-design.md"
jq 'del(.design.slipsPerDayMax)' "$SEASONGW" >"$SCRATCH/season-no-range.json"
sed -E 's/, so the game reads a live forecast and a recorded one the same way//' "$GUIDE" >"$SCRATCH/guide-sample-shape.md"
sed -E 's/, and several days, and several seasons, may name one/, and each day names its own/' "$GUIDE" >"$SCRATCH/guide-sample-shared.md"
sed -E 's/The day is damp when that peak is at or above the humidity rule/The day is damp when that peak is above the humidity rule/' "$GUIDE" >"$SCRATCH/guide-sample-damp.md"
sed -E 's/json\.loads\(text\)\["properties"\]\["periods"\]/json.loads(text)["periods"]/' "$WEATHERCLS" >"$SCRATCH/weather-shape.cls"
jq '.design.weather |= [.[] | .sample = ("only-" + .date)]' "$SEASONGW" >"$SCRATCH/season-own-samples.json"
mkdir "$SCRATCH/content-one-season"
mkdir "$SCRATCH/content-one-season/gingerbread-week"
cp "$SEASONGW" "$SCRATCH/content-one-season/gingerbread-week/season.json"
sed -E 's/a day whose peak humidity is at or above the humidity rule/a day whose peak humidity is above the humidity rule/' "$GUIDE" >"$SCRATCH/guide-detector-damp.md"
sed -E 's/^A day has at most one event of each kind\. //; s/ A day has at most one event of each kind\.//' "$GUIDE" >"$SCRATCH/guide-one-event.md"
sed -E 's/a lot that stops being good stock on the day, one that was good stock the day before and is not on the day/a lot that expires on the day/' "$GUIDE" >"$SCRATCH/guide-detector-expiry.md"
sed -E 's/If \+reading\.peakHumidity < rule\.threshold Return ""/If +reading.peakHumidity <= rule.threshold Return ""/' src/OcuRush/Engine/Humidity.cls >"$SCRATCH/humidity-detect.cls"
sed -E 's/counts it good on <var>previous<\/var> and not good on <var>date<\/var>/counts it good on <var>date<\/var>/' src/OcuRush/Engine/Expiry.cls >"$SCRATCH/expiry-detect.cls"
sed -E 's/\) into one event/) into events/' src/OcuRush/Engine/LateTrucks.cls >"$SCRATCH/latetrucks-detect.cls"
sed -E 's/\(check 9 of "What the loader checks"\)/(check 8 of "What the loader checks")/' "$GUIDE" >"$SCRATCH/guide-check-nine.md"
sed -E 's/stops its advance \(check 10\)/stops its advance (check 11)/' "$GUIDE" >"$SCRATCH/guide-check-ten-ref.md"
sed -E 's/With `replace` 0 it stops where the rows of another season are present, and with 1 it removes them first\./With `replace` 0 it removes the rows of another season first./' "$GUIDE" >"$SCRATCH/guide-replace.md"
sed -E 's/It holds the turn, loads the season, starts a new game and plays the season through\./It loads the season./' "$GUIDE" >"$SCRATCH/guide-reload-steps.md"
sed -E 's/ The install step always runs it, and a reload runs it unless the reload keeps the game.s dataset\.//' "$GUIDE" >"$SCRATCH/guide-activate-one.md"
sed -E 's/the one way to do it \(AD-4\)/a way to do it (AD-4)/' "$INSTALLER" >"$SCRATCH/installer-one-way.cls"
sed -E 's/With <var>replace<\/var> 0: with another season active and its rows present, stop/With <var>replace<\/var> 0: with another season active, remove its rows/' "$INSTALLER" >"$SCRATCH/installer-replace.cls"
awk '{ print } /OcuRush\.Season\.Active\)\.Keep\(tSeason, tDataset/ { print "            Set tSC = ..ActivateSeason(id, contentDir, 0)" }' "$INSTALLER" >"$SCRATCH/installer-keep-activates.cls"
sed -E 's/a cap of 2 CPUs/a cap of 4 CPUs/' "$GUIDE" >"$SCRATCH/guide-cpus.md"
sed -E 's/with the `local` install profile/with the `demo` install profile/' "$GUIDE" >"$SCRATCH/guide-install-profile.md"
sed -E 's/Keep a recorded day to two scenes\./Keep a recorded day to three scenes./' "$GUIDE" >"$SCRATCH/guide-advice.md"
sed -E 's/a day with three scenes waits/a day with four scenes waits/' "$GUIDE" >"$SCRATCH/guide-four-scenes.md"
check "a list of JSON types that names fewer than the tables give is found" fails_with "JSON type column" types_named_agree "$SCRATCH/guide-types-named.md" "$LOADER"
check "a definition of integer that lost its refusals is found" fails_with "JSON type column" types_named_agree "$SCRATCH/guide-integer-def.md" "$LOADER"
check "a field table whose last column is not headed JSON type is found" fails_with "does not end in a column headed JSON type" types_named_agree "$SCRATCH/guide-type-header.md" "$LOADER"
check "a loader that takes a fraction for an integer is found" fails_with "JSON type column" types_named_agree "$GUIDE" "$SCRATCH/loader-integer.cls"
check "a type the guide gives a value of the example season wrongly is found" fails_with "example types" example_types_agree "$SCRATCH/guide-example-types.md" "$SEASONGW"
check "a value of the example season that has another JSON type is found" fails_with "example types" example_types_agree "$GUIDE" "$SCRATCH/season-seed-string.json"
check "an example season described with a design it does not have is found" fails_with "example types" example_types_agree "$GUIDE" "$SCRATCH/season-no-range.json"
check "an example season introduction that lost what its design gives is found" fails_with "example types" example_types_agree "$SCRATCH/guide-example-design.md" "$SEASONGW"
check "a sample shape sentence the guide lost is found" fails_with "weather sample use" weather_use_agrees "$SCRATCH/guide-sample-shape.md" "$SEASONGW" content "$WEATHERCLS"
check "a sharing sentence the guide changed is found" fails_with "weather sample use" weather_use_agrees "$SCRATCH/guide-sample-shared.md" "$SEASONGW" content "$WEATHERCLS"
check "a damp-day sentence the guide changed in the weather section is found" fails_with "weather sample use" weather_use_agrees "$SCRATCH/guide-sample-damp.md" "$SEASONGW" content "$WEATHERCLS"
check "a weather class that no longer reads properties.periods is found" fails_with "weather sample use" weather_use_agrees "$GUIDE" "$SEASONGW" content "$SCRATCH/weather-shape.cls"
check "an example season whose days all name their own sample is found" fails_with "named by two days" weather_use_agrees "$GUIDE" "$SCRATCH/season-own-samples.json" content "$WEATHERCLS"
check "a content folder where no sample is named by two seasons is found" fails_with "named by two seasons" weather_use_agrees "$GUIDE" "$SEASONGW" "$SCRATCH/content-one-season" "$WEATHERCLS"
check "a humidity bullet the guide changed to above the line is found" fails_with "event detectors (the guide)" event_detectors_agree "$SCRATCH/guide-detector-damp.md" src/OcuRush/Engine/Expiry.cls src/OcuRush/Engine/LateTrucks.cls src/OcuRush/Engine/Humidity.cls "$VOCAB"
check "a guide that lost the one event of each kind is found" fails_with "event detectors (the guide)" event_detectors_agree "$SCRATCH/guide-one-event.md" src/OcuRush/Engine/Expiry.cls src/OcuRush/Engine/LateTrucks.cls src/OcuRush/Engine/Humidity.cls "$VOCAB"
check "an expiry bullet the guide changed is found" fails_with "event detectors (the guide)" event_detectors_agree "$SCRATCH/guide-detector-expiry.md" src/OcuRush/Engine/Expiry.cls src/OcuRush/Engine/LateTrucks.cls src/OcuRush/Engine/Humidity.cls "$VOCAB"
check "a humidity detector that no longer counts a peak at the line as damp is found" fails_with "event detectors (the humidity detector" event_detectors_agree "$GUIDE" src/OcuRush/Engine/Expiry.cls src/OcuRush/Engine/LateTrucks.cls "$SCRATCH/humidity-detect.cls" "$VOCAB"
check "an expiry detector whose words for crossing the line changed is found" fails_with "event detectors (the expiry detector" event_detectors_agree "$GUIDE" "$SCRATCH/expiry-detect.cls" src/OcuRush/Engine/LateTrucks.cls src/OcuRush/Engine/Humidity.cls "$VOCAB"
check "a late-truck detector that no longer makes one event is found" fails_with "event detectors (the late-truck detector" event_detectors_agree "$GUIDE" src/OcuRush/Engine/Expiry.cls "$SCRATCH/latetrucks-detect.cls" src/OcuRush/Engine/Humidity.cls "$VOCAB"
check "a check number the guide cites for the scene count and changed is found" fails_with "check references" check_refs_agree "$SCRATCH/guide-check-nine.md"
check "a check number the guide cites for an event with no scene and changed is found" fails_with "check references" check_refs_agree "$SCRATCH/guide-check-ten-ref.md"
check "a replace rule the guide changed is found" fails_with "load docs (the guide)" load_docs_agree "$SCRATCH/guide-replace.md" "$INSTALLER"
check "a ReloadSeason account the guide shortened is found" fails_with "load docs (the guide)" load_docs_agree "$SCRATCH/guide-reload-steps.md" "$INSTALLER"
check "a guide that lost which runs ActivateSeason is found" fails_with "load docs (the guide)" load_docs_agree "$SCRATCH/guide-activate-one.md" "$INSTALLER"
check "an ActivateSeason doc that is no longer the one way is found" fails_with "load docs (the installer" load_docs_agree "$GUIDE" "$SCRATCH/installer-one-way.cls"
check "an ActivateSeason doc whose replace 0 rule changed is found" fails_with "load docs (the installer" load_docs_agree "$GUIDE" "$SCRATCH/installer-replace.cls"
check "a reload whose keep branch activates the season is found" fails_with "load docs" load_docs_agree "$GUIDE" "$SCRATCH/installer-keep-activates.cls"
check "a CPU cap in the prose that is not the command's is found" fails_with "gate's stack" stack_agrees "$SCRATCH/guide-cpus.md" "$STACKSH" "$CONTENT_GATE"
check "an install profile in the prose that is not the command's is found" fails_with "gate's stack" stack_agrees "$SCRATCH/guide-install-profile.md" "$STACKSH" "$CONTENT_GATE"
check "advice on a recorded day that is not one scene fewer than the day that waits is found" fails_with "queue wait" queue_wait_agrees "$SCRATCH/guide-advice.md" "$FACTS"
check "a day that waits with a number of scenes no cited section records is found" fails_with "does not record a four-scene day" queue_wait_agrees "$SCRATCH/guide-four-scenes.md" "$FACTS"
sed -E 's/so Monday raises `expiry` and `humidity` and no more/so Monday raises `expiry` and `supplier` and no more/' "$GUIDE" >"$SCRATCH/guide-monday-kinds.md"
sed -E 's/On a day with a crossing lot and no slip, damp air is allowed:/On a day with a crossing lot, damp air is not allowed:/' "$GUIDE" >"$SCRATCH/guide-damp-allowed.md"
sed -E "s/because that day's truck can slip and damp air would then raise all three kinds\./because trucks slip./" "$GUIDE" >"$SCRATCH/guide-damp-reason.md"
sed -E 's/`tests\/ci\/repo\.test\.sh` fails when a sample/`tests\/ci\/assets.test.sh` fails when a sample/' "$GUIDE" >"$SCRATCH/guide-repo-test.md"
sed -E 's/looks for three kinds of event/looks for four kinds of event/' "$GUIDE" >"$SCRATCH/guide-three-kinds.md"
sed -E 's/The advance timing counts the whole advance/The advance timing counts the call/' "$GUIDE" >"$SCRATCH/guide-whole-advance.md"
sed -E 's/one issue analysis per second/one issue analysis every two seconds/' "$FACTS" >"$SCRATCH/facts-per-second.md"
sed -E 's/\(see "The trigger"\)/(see "The scene")/' "$GUIDE" >"$SCRATCH/guide-trigger-ref.md"
sed -E "s/<var>report<\/var> is the play-through's report/<var>report<\/var> is the load's result/" "$INSTALLER" >"$SCRATCH/installer-report.cls"
sed -E "s/\`report\` is the play-through's report, which the call fills in\./\`report\` is the load's result./" "$GUIDE" >"$SCRATCH/guide-report.md"
check "a Monday example whose kinds the guide changed is found" fails_with "damp crossing" damp_crossing_agrees "$SCRATCH/guide-monday-kinds.md" "$SEASONGW" "$WEATHERDIR" "$GWTEST"
check "a guide that says damp air is not allowed on a day with a crossing lot is found" fails_with "damp crossing" damp_crossing_agrees "$SCRATCH/guide-damp-allowed.md" "$SEASONGW" "$WEATHERDIR" "$GWTEST"
check "a guide that lost the reason for a dry sample is found" fails_with "damp crossing" damp_crossing_agrees "$SCRATCH/guide-damp-reason.md" "$SEASONGW" "$WEATHERDIR" "$GWTEST"
check "a guide that names another test for the sample listing is found" fails_with "does not name tests/ci/repo.test.sh" weather_agrees "$SCRATCH/guide-repo-test.md" "$WEATHERCLS" "$LOADER" "$REPOTEST"
check "a count of event kinds the guide changed is found" fails_with "kinds of event" event_detectors_agree "$SCRATCH/guide-three-kinds.md" src/OcuRush/Engine/Expiry.cls src/OcuRush/Engine/LateTrucks.cls src/OcuRush/Engine/Humidity.cls "$VOCAB"
check "a guide that says the advance timing counts the call is found" fails_with "queue wait (the guide)" queue_wait_agrees "$SCRATCH/guide-whole-advance.md" "$FACTS"
check "a platform fact that no longer says one analysis a second is found" fails_with "queue wait (what" queue_wait_agrees "$GUIDE" "$SCRATCH/facts-per-second.md"
check "a section the guide cites that has another name is found" fails_with "check references" check_refs_agree "$SCRATCH/guide-trigger-ref.md"
check "a ReloadSeason report the class describes in other words is found" fails_with "load docs (the installer" load_docs_agree "$GUIDE" "$SCRATCH/installer-report.cls"
check "a ReloadSeason report the guide describes in other words is found" fails_with "load docs (the guide)" load_docs_agree "$SCRATCH/guide-report.md" "$INSTALLER"

# The source address outside the examples, the kinds the detectors read, the loopback ports, the reload's else branch, every field of the sentence on the example's
# types, the reload's namespace, and what an empty contentDir and the report argument are. Each is broken on a copy of the guide and on a copy of what it is read from.
sed -E 's#an address starting `https://api\.weather\.gov/`#an address starting `https://api.example.gov/`#' "$GUIDE" >"$SCRATCH/guide-host-check12.md"
sed -E 's/"kinds": \["supplier", "expiry", "humidity"\]/"kinds": ["supplier", "expiry"]/' "$VOCAB" >"$SCRATCH/vocab-two-kinds.cls"
sed -E 's/"kinds": \[[^]]*\]/"kinds": []/' "$VOCAB" >"$SCRATCH/vocab-no-kinds.cls"
sed -E 's/"127\.0\.0\.1:/"0.0.0.0:/' "$COMPOSEFILE" >"$SCRATCH/compose-open.yml"
awk '/^ *Set tSC = \.\.ActivateSeason\(id, contentDir, 1\)$/ { print "        }" } { print }' "$INSTALLER" >"$SCRATCH/installer-not-else.cls"
sed -E 's/`rules` an object/`rules` a map/' "$GUIDE" >"$SCRATCH/guide-example-map.md"
sed -E 's/in the namespace `SC`, which is what the script runs/in the namespace `USER`, which is what the script runs/' "$GUIDE" >"$SCRATCH/guide-namespace.md"
sed -E 's/iris session IRIS -U SC/iris session IRIS -U USER/' "$RELOAD" >"$SCRATCH/reload-namespace.sh"
sed -E 's/ \(empty: the `content\/` folder the instance was installed with\)//' "$GUIDE" >"$SCRATCH/guide-empty-dir.md"
sed -E 's/ `report` is an output argument: pass it as `\.report`\.//' "$GUIDE" >"$SCRATCH/guide-report-ref.md"
sed -E 's/\(empty: <b>content\/<\/b> under the installed root\)/(empty: the current folder)/g' "$INSTALLER" >"$SCRATCH/installer-empty-dir.cls"
sed -E 's/, Output report As %DynamicObject\)/, report As %DynamicObject)/' "$INSTALLER" >"$SCRATCH/installer-report-out.cls"
check "a weather address the guide changed in check 12 alone is found" fails_with "weather source's address" numbers_agree "$SCRATCH/guide-host-check12.md" "$LOADER" "$EFFECT"
check "an event kind the vocabulary lost is found by the guide's count of kinds" fails_with "kinds of event" event_detectors_agree "$GUIDE" src/OcuRush/Engine/Expiry.cls src/OcuRush/Engine/LateTrucks.cls src/OcuRush/Engine/Humidity.cls "$SCRATCH/vocab-two-kinds.cls"
check "a vocabulary whose event kinds were not read is found" fails_with "no event kind was read" event_detectors_agree "$GUIDE" src/OcuRush/Engine/Expiry.cls src/OcuRush/Engine/LateTrucks.cls src/OcuRush/Engine/Humidity.cls "$SCRATCH/vocab-no-kinds.cls"
check "a port the compose file publishes beyond 127.0.0.1 is found" fails_with "publishes a port on another address" stack_agrees "$GUIDE" "$STACKSH" "$CONTENT_GATE" "$SCRATCH/compose-open.yml"
check "a replace-1 activation outside the reload's else branch is found" fails_with "only in the branch" load_docs_agree "$GUIDE" "$SCRATCH/installer-not-else.cls"
check "a field of the example's sentence given a word that is not a JSON type is found" fails_with "example types" example_types_agree "$SCRATCH/guide-example-map.md" "$SEASONGW"
check "a namespace the guide changed for the reload is found" fails_with "reload paths" reload_paths_agree "$SCRATCH/guide-namespace.md" "$README" "$INSTALLER" "$RELOAD"
check "a namespace the script changed for the reload is found" fails_with "reload paths" reload_paths_agree "$GUIDE" "$README" "$INSTALLER" "$SCRATCH/reload-namespace.sh"
check "a guide that lost what an empty contentDir means is found" fails_with "load docs (the guide)" load_docs_agree "$SCRATCH/guide-empty-dir.md" "$INSTALLER"
check "a guide that no longer says report is an output argument is found" fails_with "load docs (the guide)" load_docs_agree "$SCRATCH/guide-report-ref.md" "$INSTALLER"
check "an installer whose empty contentDir means another folder is found" fails_with "load docs (the installer" load_docs_agree "$GUIDE" "$SCRATCH/installer-empty-dir.cls"
check "a ReloadSeason whose report is not an output argument is found" fails_with "load docs (the installer" load_docs_agree "$GUIDE" "$SCRATCH/installer-report-out.cls"

finish
