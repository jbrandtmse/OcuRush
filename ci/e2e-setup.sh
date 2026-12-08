#!/usr/bin/env bash
# The one-time host setup of the browser tests. It needs the network, so no test run,
# gate run or CI job calls it:
#   - checks that Node is 26 or newer;
#   - installs the pinned packages of tests/package-lock.json into tests/node_modules
#     (npm ci, no install scripts);
#   - downloads the Chromium headless shell that the pinned Playwright names into the
#     host's Playwright cache.
# ci/e2e.sh refuses to run until this has been done.
# Needs: bash, node 26 or newer, npm, and the network.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)

node_major() { node -v 2>/dev/null | sed -n 's/^v\([0-9][0-9]*\)\..*/\1/p'; }

major=$(node_major)
if [ -z "$major" ] || [ "$major" -lt 26 ]; then
  echo "e2e-setup: Node 26 or newer is needed (found '$(node -v 2>/dev/null)')" >&2
  exit 1
fi

cd "$REPO" || exit 1
npm ci --prefix tests --ignore-scripts --no-audit --no-fund || exit 1
node tests/node_modules/@playwright/test/cli.js install --only-shell chromium || exit 1
echo "e2e-setup: done"
