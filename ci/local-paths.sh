#!/usr/bin/env bash
# Checks that no tracked file holds an absolute home-directory path of a person's machine: every committed file is public.
#
#   ci/local-paths.sh          reads the tracked files as they are in the working tree (a pre-commit run sees edits)
#   ci/local-paths.sh <rev>    reads only the tree of that commit (a pre-push run: pass the pushed sha)
#
# A path is a leading slash, "Users" or "home", a name segment and a closing slash. The segment is one or more of the
# characters A-Z a-z 0-9 . _ and -. The match is case-sensitive.
# Let through: the bare words (a lone "/Users/", "/Users/<name>/"); a lower-case "/users/" path, as in a URL; a segment with no closing slash;
# a Windows path; "~/" and "$HOME/"; "/private/tmp/"; binary files; untracked files; and the one segment "irisowner" under "/home/",
# the image's own service account inside the container.
#
# It prints only <file>:<line> of each hit, never the matched text, because a CI log is public: a hit's name segment is a person's
# name. Exit 0 when no file holds a path, 1 when one does, 2 when git cannot read the tree (an unknown <rev>, or the script's
# directory is not the top of a git repository) or when <rev> is empty or starts with a dash (never read as the working tree or an option).
# Needs: bash, git.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
cd "$REPO" || exit 2

if [ $# -gt 1 ]; then
  echo "usage: ci/local-paths.sh [<rev>]" >&2
  exit 2
fi
REV=${1:-}
if [ $# -eq 1 ] && { [ -z "$REV" ] || [ "${REV#-}" != "$REV" ]; }; then
  echo "local-paths: <rev> is empty or starts with a dash" >&2
  exit 2
fi

PATTERN='/(Users|home)/[A-Za-z0-9._-]+/'
# The one segment of a path under /home/ that is no person's: the container's service account.
ALLOWED='/home/irisowner/'

top=$(git rev-parse --show-toplevel 2>/dev/null)
rc=$?
if [ "$rc" -eq 0 ] && [ "$(CDPATH= cd -- "$top" && pwd -P)" != "$REPO" ]; then
  rc=128
fi
if [ "$rc" -ne 0 ]; then
  echo "local-paths: git grep failed (exit $rc)" >&2
  exit 2
fi

# Each hit is <file>:<line>:<match>, led by "<rev>:" when a revision is read, whatever the git configuration sets for color or
# columns. The text is read here and never printed.
if [ -n "$REV" ]; then
  hits=$(git grep --no-color --no-column -n -I -o -E -e "$PATTERN" "$REV" -- 2>/dev/null)
else
  hits=$(git grep --no-color --no-column -n -I -o -E -e "$PATTERN" -- 2>/dev/null)
fi
rc=$?
if [ "$rc" -gt 1 ]; then
  echo "local-paths: git grep failed (exit $rc)" >&2
  exit 2
fi

count=0
if [ -n "$hits" ]; then
  while IFS= read -r hit; do
    [ -n "$REV" ] && hit=${hit#"$REV:"}
    match=${hit##*:}
    [ "$match" = "$ALLOWED" ] && continue
    where=${hit%:*}
    echo "local-paths: $where"
    count=$((count + 1))
  done <<<"$hits"
fi

if [ "$count" -gt 0 ]; then
  echo "local-paths: $count absolute home-directory path(s) in tracked files"
  exit 1
fi
echo "local-paths: no absolute home-directory path in tracked files"
