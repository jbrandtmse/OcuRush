#!/usr/bin/env bash
# docs/season-dataset.md against the season it describes (Story 6.1): the kit commit is the one of src/OcuRush/Install/KitManifest.cls, the id prefix and the
# counts of the rows Rush Week adds (trucks, truck lines, orders, order lines, lots and firm orders) are those of content/rush-week/season.json, the day-0 exceptions the page
# names are the design's exceptions, and the late trucks the page names are the design's. Each comparison is also tried on a scratch copy that breaks it, and must fail naming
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

check "the page's kit commit is the manifest's" commit_agrees "$DOC" "$MANIFEST"
check "the page's id prefix is the season's, RW" prefix_agrees "$DOC" "$SEASON"
check "the page's counts of the rows Rush Week adds are the season's" counts_agree "$DOC" "$SEASON"
check "the page's three day-0 exceptions are the season's" exceptions_agree "$DOC" "$SEASON"
check "the page's late trucks by day are the season's" late_trucks_agree "$DOC" "$SEASON"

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
sed -E 's/^(\| Friday \| 2026-12-18 \| )`RW-SS-003`, /\1/' "$DOC" >"$SCRATCH/doc-late.md"
jq '.design.trucks += [.design.trucks[0]]' "$SEASON" >"$SCRATCH/season-trucks.json"
jq '.design.exceptions |= map(select(.figure != "units"))' "$SEASON" >"$SCRATCH/season-exceptions.json"
sed -E 's/"commit": "90f15b90705043aab2cd79092db925acc3604a62"/"commit": "0000000000000000000000000000000000000000"/' "$MANIFEST" >"$SCRATCH/manifest.cls"

fails_with() {
  local want=$1 out
  shift
  out=$("$@" 2>&1) && return 1
  grep -q -F -- "$want" <<<"$out"
}

check "a truck count the page changed is found" fails_with "the counts of the rows Rush Week adds" counts_agree "$SCRATCH/doc-trucks.md" "$SEASON"
check "a lot count the page changed is found" fails_with "the counts of the rows Rush Week adds" counts_agree "$SCRATCH/doc-lots.md" "$SEASON"
check "a total the page changed is found" fails_with "the total of the rows" counts_agree "$SCRATCH/doc-total.md" "$SEASON"
check "a truck added to the season is found" fails_with "the counts of the rows Rush Week adds" counts_agree "$DOC" "$SCRATCH/season-trucks.json"
check "a commit the page changed is found" fails_with "the kit commit" commit_agrees "$SCRATCH/doc-commit.md" "$MANIFEST"
check "a commit the manifest changed is found" fails_with "the kit commit" commit_agrees "$DOC" "$SCRATCH/manifest.cls"
check "a prefix the page changed is found" fails_with "the id prefix" prefix_agrees "$SCRATCH/doc-prefix.md" "$SEASON"
check "an exception row deleted from the page is found" fails_with "the day-0 exceptions" exceptions_agree "$SCRATCH/doc-exception.md" "$SEASON"
check "an exception removed from the season is found" fails_with "the day-0 exceptions" exceptions_agree "$DOC" "$SCRATCH/season-exceptions.json"
check "a late truck dropped from the page is found" fails_with "the late trucks" late_trucks_agree "$SCRATCH/doc-late.md" "$SEASON"

finish
