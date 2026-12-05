#!/usr/bin/env bash
# The SHA-256 of a season folder (AD-7), as the play-through's report records it: the hash of
# the text made of one line "<sha256 of the file's bytes>  <path>" and a line feed for every
# regular file under the folder, except the folder's top-level playthrough.json and any path
# with a segment that starts with a dot. Paths are relative to the folder, written with "/",
# and sorted in byte order, so the text is what sha256sum prints for them.
# Usage: ci/season-hash.sh <season-folder>
# Prints the 64 lowercase hex digits and exits 0. For a folder that does not exist it writes
# "season-hash: <what failed>" to stderr and exits 1.
# OcuRush.Content.Loader.Hash gives the same value inside the container, and ci/content-gate.sh
# compares the two on every run.
# Needs: bash, find, sort, sed, awk and sha256sum (or shasum -a 256).

set -uo pipefail

fail() {
  echo "season-hash: $*" >&2
  exit 1
}

[ $# -eq 1 ] || fail "usage: ci/season-hash.sh <season-folder>"
DIR=$1
[ -d "$DIR" ] || fail "there is no season folder '$DIR'"

if command -v sha256sum >/dev/null 2>&1; then
  sha() { sha256sum "$@" | awk '{print $1}'; }
elif command -v shasum >/dev/null 2>&1; then
  sha() { shasum -a 256 "$@" | awk '{print $1}'; }
else
  fail "sha256sum or shasum is required"
fi

cd "$DIR" || fail "cannot enter '$DIR'"
PATHS=$(LC_ALL=C find . -type f ! -path './playthrough.json' ! -path '*/.*' | sed 's|^\./||' | LC_ALL=C sort) || fail "cannot list '$DIR'"
{
  if [ -n "$PATHS" ]; then
    while IFS= read -r p; do
      printf '%s  %s\n' "$(sha "$p")" "$p"
    done <<<"$PATHS"
  fi
} | sha
