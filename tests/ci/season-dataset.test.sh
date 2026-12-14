#!/usr/bin/env bash
# docs/season-dataset.md against the season it describes (Story 6.1): the kit commit is the one of src/OcuRush/Install/KitManifest.cls, the id prefix and the
# counts of the rows Rush Week adds (trucks, truck lines, orders, order lines, lots and firm orders) are those of content/rush-week/season.json, the day-0 exceptions the page
# names are the design's exceptions, the late trucks the page names are the design's, the lots' expiry dates are the design's, the page's damp-air column is the weather the design gives each day,
# and every scene limit the page gives is the rules' maxScenesPerDay. Each comparison is also tried on a scratch copy that breaks it, and must fail naming
# what differs. No Docker and no instance.
# Needs: bash, awk, sed, jq.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO" || exit 1
export LC_ALL=C

DOC=docs/season-dataset.md
SEASON=content/rush-week/season.json
MANIFEST=src/OcuRush/Install/KitManifest.cls

# table <doc> <heading line>: the data rows of the first table after that exact heading line, cells separated by a tab, backticks removed.
table() {
  awk -v h="$2" '
    /^#/ { on = ($0 == h); next }
    /^\| *-/ { next }
    on && /^\|/ {
      line = $0
      sub(/^\| */, "", line)
      sub(/ *\|$/, "", line)
      gsub(/`/, "", line)
      m = split(line, c, / *\| */)
      out = c[1]
      for (i = 2; i <= m; i++) out = out "\t" c[i]
      print out
    }' "$1"
}

# the same <label> <season side> <doc side>: equal, or the label and both sides.
same() {
  [ -n "$2" ] && [ "$2" = "$3" ] && return 0
  echo "$1: the page says '$3', the code says '$2'"
  return 1
}

commit_agrees() {
  local want have
  want=$(sed -n -E 's/^  "commit": "([0-9a-f]{40})",$/\1/p' "$2" | head -1)
  have=$(grep -o -E 'commit `[0-9a-f]{40}`' "$1" | sed -E 's/commit `//; s/`$//' | sort -u)
  same "the kit commit" "$want" "$have"
}

prefix_agrees() {
  local want have
  want=$(jq -r '.design.idPrefix' "$2")
  have=$(grep -o -E 'season.s prefix, `[A-Z]+`' "$1" | sed -E 's/.*`([A-Z]+)`$/\1/' | sort -u)
  same "the id prefix" "$want" "$have" || return 1
  [ "$want" = RW ] || { echo "the id prefix: Rush Week's prefix is $want, not RW"; return 1; }
}

# counts_agree <doc> <season>: each count of the table "What Rush Week adds" is the season's: one truck line, one order and one order line for each truck.
counts_agree() {
  local trucks lots forecasts want have
  trucks=$(jq -r '.design.trucks | length' "$2")
  lots=$(jq -r '.design.lots | length' "$2")
  forecasts=$(jq -r '.design.forecasts | length' "$2")
  want=$(printf 'trucks %s\ntruck lines %s\norders %s\norder lines %s\nlots %s\nfirm orders %s' "$trucks" "$trucks" "$trucks" "$trucks" "$lots" "$forecasts")
  have=$(table "$1" '## What Rush Week adds' | awk -F'\t' '
    $1 ~ /^Trucks/ { print "trucks " $2 }
    $1 ~ /^Truck lines/ { print "truck lines " $2 }
    $1 ~ /^Purchase orders,/ { print "orders " $2 }
    $1 ~ /^Purchase order lines/ { print "order lines " $2 }
    $1 ~ /^Lots/ { print "lots " $2 }
    $1 ~ /^Firm orders/ { print "firm orders " $2 }')
  same "the counts of the rows Rush Week adds" "$want" "$have" || return 1
  want=$((trucks * 4 + lots + forecasts))
  have=$(grep -o -E 'In all, [0-9]+ rows' "$1" | sed -E 's/In all, ([0-9]+) rows/\1/')
  same "the total of the rows" "$want" "$have"
}

exceptions_agree() {
  local want have
  want=$(jq -r '.design.exceptions[].figure' "$2" | sort | paste -sd, -)
  have=$(table "$1" '## The three day-0 exceptions' | cut -f1 | grep -v -x 'Figure' | sort | paste -sd, -)
  same "the day-0 exceptions" "$want" "$have" || return 1
  want=$(jq -r '.design.exceptions | length' "$2")
  have=$(grep -c -E '^## The (three|two|four|five|one) day-0 exceptions$' "$1")
  [ "$have" -eq 1 ] && [ "$want" -eq 3 ] || { echo "the day-0 exceptions: the heading says three and the design lists $want"; return 1; }
}

late_trucks_agree() {
  local want have
  want=$(jq -r '.design.lateTrucks[].shipment' "$2" | sort | paste -sd, -)
  have=$(table "$1" '## What Rush Week adds' | awk -F'\t' '$1 ~ /^(Monday|Tuesday|Wednesday|Thursday|Friday)$/ { print $3 }' | tr ',' '\n' | sed -E 's/^ +//; s/ +$//' | sort | paste -sd, -)
  same "the late trucks" "$want" "$have"
}

# lots_agree <doc> <season>: the expiry dates the page gives for the season's lots (the `YYYY-MM-DD` after "expire on") are the design's.
lots_agree() {
  local want have
  want=$(jq -r '.design.lots[].expires' "$2" | sort | paste -sd, -)
  have=$(grep -o -E 'expire on `[0-9]{4}-[0-9]{2}-[0-9]{2}`' "$1" | sed -E 's/expire on `//; s/`$//' | sort | paste -sd, -)
  same "the expiry dates of the lots" "$want" "$have"
}

# weather_agree <doc> <season>: for each day, the page's damp-air column is yes when the sample the design gives the day peaks at or above the humidity line, and no when it does not.
weather_agree() {
  local doc=$1 season=$2 rc=0 date sample peak line want have name
  line=$(jq -r '.rules.humidity.threshold' "$season")
  while IFS=$'\t' read -r date sample; do
    peak=$(jq -r '[.properties.periods[].relativeHumidity.value] | max' "content/weather/$sample.json")
    if [ "$peak" -ge "$line" ]; then want=yes; else want=no; fi
    name=$(jq -r --arg d "$date" '.days[] | select(.date == $d) | .label' "$season")
    have=$(table "$doc" '### What a game finds' | awk -F'\t' -v n="$name" '$1 == n { print $5 }')
    same "the damp air of $name ($date)" "$want" "$have" || rc=1
  done < <(jq -r '.design.weather[] | [.date, .sample] | @tsv' "$season")
  return "$rc"
}

# scene_limit_agrees <doc> <season>: every scene limit the page gives (the number after `maxScenesPerDay` is) is the season's; two different numbers on
# the page are both shown and fail.
scene_limit_agrees() {
  local want have
  want=$(jq -r '.rules.maxScenesPerDay' "$2")
  have=$(grep -o -E '`maxScenesPerDay` is [0-9]+' "$1" | grep -o -E '[0-9]+$' | sort -u | paste -s -d ' ' -)
  same "the scene limit" "$want" "$have"
}

# scene_limit_reason <doc>: the page says the season's scene limit only sizes the installer's jobs, changes nothing a player sees and is not a choice of the
# week's design (U-136, U-138), so a reader does not take the 6 for the design.
scene_limit_reason() {
  local line
  line=$(grep -F -- 'The 6 only sizes those jobs' "$1" | head -1)
  [ -n "$line" ] || { echo "the scene limit: the page does not say that the 6 only sizes the installer's jobs"; return 1; }
  grep -q -F -- 'changes nothing a player sees' <<<"$line" || { echo "the scene limit: the page does not say the 6 changes nothing a player sees"; return 1; }
  grep -q -F -- 'not a choice of the week' <<<"$line" || { echo "the scene limit: the page does not say the 6 is not a choice of the week's design"; return 1; }
}

check "the page's kit commit is the manifest's" commit_agrees "$DOC" "$MANIFEST"
check "the page's id prefix is the season's, RW" prefix_agrees "$DOC" "$SEASON"
check "the page's counts of the rows Rush Week adds are the season's" counts_agree "$DOC" "$SEASON"
check "the page's three day-0 exceptions are the season's" exceptions_agree "$DOC" "$SEASON"
check "the page's late trucks by day are the season's" late_trucks_agree "$DOC" "$SEASON"
check "the page's lot expiry dates are the season's" lots_agree "$DOC" "$SEASON"
check "the page's damp-air column is the season's weather" weather_agree "$DOC" "$SEASON"
check "the page's scene limit is the season's" scene_limit_agrees "$DOC" "$SEASON"

# recorded_only <doc>: the page says that the week keeps one of the three kinds of scene away from every day in the recorded weather the play-through uses, and that live weather can bring damp air on any day (DW-226).
recorded_only() {
  grep -qF -- 'In the recorded weather the play-through uses, every day keeps one of the three kinds of scene away' "$1" || { echo "recorded weather: the page does not say that the one-problem-off rule holds in the recorded weather the play-through uses"; return 1; }
  grep -qF -- 'In live weather a damp forecast can bring damp air on any day.' "$1" || { echo "recorded weather: the page does not say that a damp live forecast can bring damp air on any day"; return 1; }
}
# kinds_away_agree <doc> <season>: the page's sentence on the kinds of scene each day raises names the season's days: the days whose recorded sample stays under the humidity line raise a late truck and an expiring lot, the days whose sample peaks at or above it a late truck and damp air.
kinds_away_agree() {
  local days line
  days=$(dry_damp_days "$2") || { echo "kinds of scene: the season has no damp day, or only damp days"; return 1; }
  line="${days%%$'\t'*} raise a late truck and an expiring lot, ${days#*$'\t'} a late truck and damp air."
  grep -qF -- "$line" "$1" || { echo "kinds of scene: the page does not say '$line'"; return 1; }
}
check "the page's sentence on the kinds of scene names the season's dry and damp days" kinds_away_agree "$DOC" "$SEASON"
check "the page says the scene limit only sizes the installer's jobs and changes nothing a player sees" scene_limit_reason "$DOC"
check "the page says the one-problem-off rule holds in the recorded weather only" recorded_only "$DOC"

# Scratch copies that break one comparison each; the check must fail and name what differs.
SCRATCH=$(mktemp -d) || exit 1
trap 'rm -rf "$SCRATCH"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

sed -E 's/^(\| Trucks \(supply shipments, in transit at day 0\) \| )4 \|/\15 |/' "$DOC" >"$SCRATCH/doc-trucks.md"
sed -E 's/^(\| Lots in stock \| )2 \|/\13 |/' "$DOC" >"$SCRATCH/doc-lots.md"
sed -E 's/In all, 20 rows/In all, 21 rows/' "$DOC" >"$SCRATCH/doc-total.md"
sed -E 's/90f15b90705043aab2cd79092db925acc3604a62/90f15b90705043aab2cd79092db925acc3604a63/' "$DOC" >"$SCRATCH/doc-commit.md"
sed -E "s/season's prefix, \`RW\`/season's prefix, \`RX\`/" "$DOC" >"$SCRATCH/doc-prefix.md"
sed -E '/^\| `lots` \| 120 \|/d' "$DOC" >"$SCRATCH/doc-exception.md"
sed -E 's/`maxScenesPerDay` is 6/`maxScenesPerDay` is 3/' "$DOC" >"$SCRATCH/doc-limit.md"
sed -E 's/ and changes nothing a player sees//' "$DOC" >"$SCRATCH/doc-player.md"
sed -E "s/ It is not a choice of the week's design\.//" "$DOC" >"$SCRATCH/doc-design.md"
sed -E 's/^(\| Friday \| 2026-12-18 \| )`RW-SS-003`, /\1/' "$DOC" >"$SCRATCH/doc-late.md"
sed -E 's/expire on `2027-01-12`/expire on `2027-01-13`/' "$DOC" >"$SCRATCH/doc-expiry.md"
sed -E 's/^(\| Thursday \| 2 \| `PART004`, `PART008` \| none \| )yes \|/\1no |/' "$DOC" >"$SCRATCH/doc-damp.md"
jq '.design.trucks += [.design.trucks[0]]' "$SEASON" >"$SCRATCH/season-trucks.json"
jq '.design.exceptions |= map(select(.figure != "units"))' "$SEASON" >"$SCRATCH/season-exceptions.json"
sed -E 's/"commit": "90f15b90705043aab2cd79092db925acc3604a62"/"commit": "0000000000000000000000000000000000000000"/' "$MANIFEST" >"$SCRATCH/manifest.cls"

check "a truck count the page changed is found" fails_with "the counts of the rows Rush Week adds" counts_agree "$SCRATCH/doc-trucks.md" "$SEASON"
check "a lot count the page changed is found" fails_with "the counts of the rows Rush Week adds" counts_agree "$SCRATCH/doc-lots.md" "$SEASON"
check "a total the page changed is found" fails_with "the total of the rows" counts_agree "$SCRATCH/doc-total.md" "$SEASON"
check "a truck added to the season is found" fails_with "the counts of the rows Rush Week adds" counts_agree "$DOC" "$SCRATCH/season-trucks.json"
check "a commit the page changed is found" fails_with "the kit commit" commit_agrees "$SCRATCH/doc-commit.md" "$MANIFEST"
check "a commit the manifest changed is found" fails_with "the kit commit" commit_agrees "$DOC" "$SCRATCH/manifest.cls"
check "a prefix the page changed is found" fails_with "the id prefix" prefix_agrees "$SCRATCH/doc-prefix.md" "$SEASON"
check "an exception row deleted from the page is found" fails_with "the day-0 exceptions" exceptions_agree "$SCRATCH/doc-exception.md" "$SEASON"
check "an exception removed from the season is found" fails_with "the day-0 exceptions" exceptions_agree "$DOC" "$SCRATCH/season-exceptions.json"
check "a lot expiry date the page changed is found" fails_with "the expiry dates of the lots" lots_agree "$SCRATCH/doc-expiry.md" "$SEASON"
check "a damp-air entry the page changed is found" fails_with "the damp air of Thursday" weather_agree "$SCRATCH/doc-damp.md" "$SEASON"
check "a late truck dropped from the page is found" fails_with "the late trucks" late_trucks_agree "$SCRATCH/doc-late.md" "$SEASON"
check "a scene limit the page changed is found" fails_with "the scene limit" scene_limit_agrees "$SCRATCH/doc-limit.md" "$SEASON"
check "a note that the 6 changes nothing a player sees, lost from the page, is found" fails_with "changes nothing a player sees" scene_limit_reason "$SCRATCH/doc-player.md"
check "a note that the 6 is not the week's design, lost from the page, is found" fails_with "not a choice of the week" scene_limit_reason "$SCRATCH/doc-design.md"
sed -E 's/In live weather a damp forecast can bring damp air on any day\.//' "$DOC" >"$SCRATCH/doc-live.md"
sed -E 's/In the recorded weather the play-through uses, every day/Every day/' "$DOC" >"$SCRATCH/doc-recorded.md"
sed -E 's/Monday to Wednesday raise a late truck/Monday to Tuesday raise a late truck/' "$DOC" >"$SCRATCH/doc-dry-days.md"
sed -E 's/Thursday and Friday a late truck and damp air/Wednesday and Friday a late truck and damp air/' "$DOC" >"$SCRATCH/doc-damp-days.md"
jq '.design.weather |= map(if .date == "2026-12-16" then .sample = "nws-2026-12-07" else . end)' "$SEASON" >"$SCRATCH/season-damp-wednesday.json"
check "a page that names other dry days is found" fails_with "kinds of scene:" kinds_away_agree "$SCRATCH/doc-dry-days.md" "$SEASON"
check "a page that names other damp days is found" fails_with "kinds of scene:" kinds_away_agree "$SCRATCH/doc-damp-days.md" "$SEASON"
check "a season whose Wednesday is damp makes the page's sentence wrong" fails_with "kinds of scene:" kinds_away_agree "$DOC" "$SCRATCH/season-damp-wednesday.json"
check "a page that lost the live-weather sentence is found" fails_with "recorded weather:" recorded_only "$SCRATCH/doc-live.md"
check "a page that says the rule holds in every weather is found" fails_with "recorded weather:" recorded_only "$SCRATCH/doc-recorded.md"

finish
