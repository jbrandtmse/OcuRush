#!/usr/bin/env bash
# Prints the README's marked install block: the lines between <!-- install-commands -->
# and <!-- /install-commands -->, without the code fences. Each marker is a line of its own.
# Usage: ci/readme-block.sh [README]   (default: README.md of this repository)
# Exits 1, printing nothing, when the block is missing, empty or not closed, or when the
# README marks more than one block.
# Used by ci/install-test.sh and tests/ci/workflow.test.sh, so both read the one block.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
README=${1:-$REPO/README.md}

[ -f "$README" ] || {
  echo "readme-block: cannot read $README" >&2
  exit 1
}

BLOCK=$(awk '
  /^<!-- install-commands -->$/ { if (seen) exit 2; on = 1; seen = 1; next }
  /^<!-- \/install-commands -->$/ { if (!on) exit 2; on = 0; next }
  on && !/^```/ { print }
  END { if (on) exit 2 }
' "$README") || {
  echo "readme-block: $README has an unclosed, unopened or second <!-- install-commands --> block" >&2
  exit 1
}

if [ -z "$BLOCK" ]; then
  echo "readme-block: $README has no block between <!-- install-commands --> and <!-- /install-commands -->" >&2
  exit 1
fi
printf '%s\n' "$BLOCK"
