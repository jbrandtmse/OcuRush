#!/usr/bin/env bash
# Prints the README's marked install block: the lines between <!-- install-commands -->
# and <!-- /install-commands -->, without the code fences.
# Usage: ci/readme-block.sh [README]   (default: README.md of this repository)
# Exits 1, printing nothing, when the block is missing or empty.
# Used by ci/install-test.sh and tests/ci/workflow.test.sh, so both read the one block.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
README=${1:-$REPO/README.md}

[ -f "$README" ] || {
  echo "readme-block: cannot read $README" >&2
  exit 1
}

BLOCK=$(awk '
  /<!-- install-commands -->/ { on = 1; next }
  /<!-- \/install-commands -->/ { on = 0; next }
  on && !/^```/ { print }
' "$README")

if [ -z "$BLOCK" ]; then
  echo "readme-block: $README has no block between <!-- install-commands --> and <!-- /install-commands -->" >&2
  exit 1
fi
printf '%s\n' "$BLOCK"
