#!/usr/bin/env bash
# The SHA-256 of a folder (AD-7), as the play-through's report records it: the hash of
# the text made of one line "<sha256 of the file's bytes>  <path>" and a line feed for every
# regular file under the folder, except the folder's top-level entry named by the second
# argument (default playthrough.json; a folder is left out with everything under it) and any
# path with a segment that starts with a dot. Paths are relative to the folder, written with
# "/", and sorted in byte order, so the text is what sha256sum prints for them.
# Usage: ci/season-hash.sh <folder> [<top-level entry to leave out>]
#        ci/season-hash.sh --inputs <season folder>
#   a season folder:   ci/season-hash.sh content/<season>        (the report is left out)
#   the engine source: ci/season-hash.sh src/OcuRush Test        (the tests are left out)
#   a season's inputs: ci/season-hash.sh --inputs content/<season>  (art-ids.json and the weather samples it names)
# Prints the 64 lowercase hex digits and exits 0. For a folder that does not exist, a wrong
# number of arguments or an entry to leave out that is not one plain name, it writes
# "season-hash: <what failed>" to stderr and exits 1.
# --inputs hashes the files outside a season folder that the season is played with (DW-188): the art id list art-ids.json of the folder's parent and, for each
# distinct sample that season.json's design.weather names, weather/<name>.json of the parent, as the manifest of the same format with paths relative to the parent
# (OcuRush.Content.Loader.Inputs and .FilesHash give the same value inside the container). It refuses, with a "season-hash:" line and exit 1, a folder with no
# season.json, a sample name that is not lowercase kebab-case, a named file or the art id list that is missing, and a host with no jq.
# OcuRush.Content.Loader.Hash (a season) and .TreeHash (the source, as the report's engineHash)
# give the same values inside the container, and ci/content-gate.sh compares them on every run.
# Needs: bash, find, sort, sed, awk and sha256sum (or shasum -a 256); for --inputs also jq.

set -uo pipefail

fail() {
  echo "season-hash: $*" >&2
  exit 1
}

USAGE="usage: ci/season-hash.sh <folder> [<top-level entry to leave out>] | ci/season-hash.sh --inputs <season folder>"
INPUTS=0
if [ "${1:-}" = "--inputs" ]; then
  INPUTS=1
  shift
  [ $# -eq 1 ] || fail "$USAGE"
  DIR=$1
  SKIP=
  [ -d "$DIR" ] || fail "there is no folder '$DIR'"
else
  { [ $# -eq 1 ] || [ $# -eq 2 ]; } || fail "$USAGE"
  DIR=$1
  SKIP=${2:-playthrough.json}
  [[ $SKIP =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || fail "the entry to leave out must be one plain name, not '$SKIP'"
  [ -d "$DIR" ] || fail "there is no folder '$DIR'"
fi

if command -v sha256sum >/dev/null 2>&1; then
  sha() { sha256sum "$@" | awk '{print $1}'; }
elif command -v shasum >/dev/null 2>&1; then
  sha() { shasum -a 256 "$@" | awk '{print $1}'; }
else
  fail "sha256sum or shasum is required"
fi

if [ "$INPUTS" -eq 1 ]; then
  command -v jq >/dev/null 2>&1 || fail "jq is required for --inputs"
  [ -f "$DIR/season.json" ] || fail "there is no season file '$DIR/season.json'"
  NAMES=$(jq -r '(.design.weather // [])[]? | .sample | tojson' "$DIR/season.json") || fail "cannot read '$DIR/season.json'"
  ROOT=$(CDPATH= cd -- "$DIR/.." && pwd) || fail "cannot enter the folder of '$DIR'"
  PATHS=art-ids.json
  while IFS= read -r n; do
    [ -n "$n" ] || continue
    [[ $n =~ ^\"[a-z][a-z0-9]*(-[a-z0-9]+)*\"$ ]] || fail "a sample name in '$DIR/season.json' is not lowercase kebab-case: $n"
    PATHS="$PATHS"$'\n'"weather/${n//\"/}.json"
  done <<<"$NAMES"
  PATHS=$(printf '%s\n' "$PATHS" | LC_ALL=C sort -u)
  cd "$ROOT" || fail "cannot enter '$ROOT'"
  while IFS= read -r p; do
    [ -f "$p" ] || fail "the input file '$p' is missing"
  done <<<"$PATHS"
  {
    while IFS= read -r p; do
      printf '%s  %s\n' "$(sha "$p")" "$p"
    done <<<"$PATHS"
  } | sha
  exit 0
fi

cd "$DIR" || fail "cannot enter '$DIR'"
PATHS=$(LC_ALL=C find . -type f ! -path "./$SKIP" ! -path "./$SKIP/*" ! -path '*/.*' | sed 's|^\./||' | LC_ALL=C sort) || fail "cannot list '$DIR'"
{
  if [ -n "$PATHS" ]; then
    while IFS= read -r p; do
      printf '%s  %s\n' "$(sha "$p")" "$p"
    done <<<"$PATHS"
  fi
} | sha
