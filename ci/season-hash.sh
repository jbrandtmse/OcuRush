#!/usr/bin/env bash
# The SHA-256 of a folder (AD-7), as the play-through's report records it: the hash of
# the text made of one line "<sha256 of the file's bytes>  <path>" and a line feed for every
# regular file under the folder, except the folder's top-level entry named by the second
# argument (default playthrough.json; a folder is left out with everything under it) and any
# path with a segment that starts with a dot. Paths are relative to the folder, written with
# "/", and sorted in byte order, so the text is what sha256sum prints for them.
# Usage: ci/season-hash.sh <folder> [<top-level entry to leave out>]
#   a season folder:   ci/season-hash.sh content/<season>        (the report is left out)
#   the engine source: ci/season-hash.sh src/OcuRush Test        (the tests are left out)
# Prints the 64 lowercase hex digits and exits 0. For a folder that does not exist, a wrong
# number of arguments or an entry to leave out that is not one plain name, it writes
# "season-hash: <what failed>" to stderr and exits 1.
# OcuRush.Content.Loader.Hash (a season) and .TreeHash (the source, as the report's engineHash)
# give the same values inside the container, and ci/content-gate.sh compares them on every run.
# Needs: bash, find, sort, sed, awk and sha256sum (or shasum -a 256).

set -uo pipefail

fail() {
  echo "season-hash: $*" >&2
  exit 1
}

{ [ $# -eq 1 ] || [ $# -eq 2 ]; } || fail "usage: ci/season-hash.sh <folder> [<top-level entry to leave out>]"
DIR=$1
SKIP=${2:-playthrough.json}
[[ $SKIP =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || fail "the entry to leave out must be one plain name, not '$SKIP'"
[ -d "$DIR" ] || fail "there is no folder '$DIR'"

if command -v sha256sum >/dev/null 2>&1; then
  sha() { sha256sum "$@" | awk '{print $1}'; }
elif command -v shasum >/dev/null 2>&1; then
  sha() { shasum -a 256 "$@" | awk '{print $1}'; }
else
  fail "sha256sum or shasum is required"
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
