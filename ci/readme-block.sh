#!/usr/bin/env bash
# Prints the README's marked block: the lines between <!-- <name> --> and <!-- /<name> -->,
# without the code fences. Each marker is a line of its own.
# Usage: ci/readme-block.sh [README [name]]   (defaults: README.md of this repository, install-commands)
# The README's blocks are install-commands (the Docker install), ipm-commands (the IPM install), task-2-commands (the curl line of the task-2 walk-through)
# and task-2-answer (the answer it gets).
# Exits 1, printing nothing, when the block is missing, empty or not closed, or when the
# README marks more than one block of that name, or the name is not made of lower-case letters, digits and hyphens.
# Used by ci/install-test.sh, ci/ipm-test.sh and tests/ci/workflow.test.sh, so each reads the one block.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
README=${1:-$REPO/README.md}
NAME=${2:-install-commands}

[[ $NAME =~ ^[a-z][a-z0-9-]*$ ]] || {
  echo "readme-block: the block name '$NAME' is not made of lower-case letters, digits and hyphens" >&2
  exit 1
}

[ -f "$README" ] || {
  echo "readme-block: cannot read $README" >&2
  exit 1
}

BLOCK=$(awk -v first="<!-- $NAME -->" -v last="<!-- /$NAME -->" '
  $0 == first { if (seen) exit 2; on = 1; seen = 1; next }
  $0 == last { if (!on) exit 2; on = 0; next }
  on && !/^```/ { print }
  END { if (on) exit 2 }
' "$README") || {
  echo "readme-block: $README has an unclosed, unopened or second <!-- $NAME --> block" >&2
  exit 1
}

if [ -z "$BLOCK" ]; then
  echo "readme-block: $README has no block between <!-- $NAME --> and <!-- /$NAME -->" >&2
  exit 1
fi
printf '%s\n' "$BLOCK"
