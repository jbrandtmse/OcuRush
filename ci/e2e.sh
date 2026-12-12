#!/usr/bin/env bash
# Runs the Playwright suites of tests/ against a throwaway OcuRush stack.
#
#   ci/e2e.sh contract [spec...]   the contract project: the shape checker, the fixtures and the
#                                  live replies, over HTTP, no browser
#   ci/e2e.sh browser [spec...]    the desktop and tablet projects: the page, in Chromium
#
# A spec is a Playwright file filter, for example e2e/phases.spec.js. The run uses the host's
# tests/node_modules and Chromium, which ci/e2e-setup.sh installs once; it installs and
# downloads nothing, and it fails before any docker call when they are missing (Node 26 or
# newer, @playwright/test 1.65.2, and for browser the Chromium headless shell). It waits for
# GET /ocurush/api/health to answer 200, then runs the suite with OCR_BASE_URL (the stack's web address) and OCR_E2E_PROJECT (the
# stack's compose project name, which tests/contract/stack.js runs commands in) set.
# The stack is ocr-<OCR_STORY_KEY|gate>-<suite>, started with ci/stack.sh and removed on exit,
# also on failure. The stack that OCR_E2E_STACK names (an ocr-* project that is already up) is
# used as given: it is never started and never removed.
#
# Environment:
#   OCR_STORY_KEY    the story key of the stack's name (default gate).
#   OCR_E2E_STACK    optional: the name of an ocr-* compose project that is already up.
#   OCR_STACK_PROFILE  the install profile of the stack it starts (ci/stack.sh; default test). e2e/dashboard.spec.js needs local
#                    and skips on any other stack.
#   OCR_E2E_TIMEOUT  seconds the Playwright run may take (default 600); see ci/bounded.sh.
# Exit status: 2 for an unknown suite, 1 for a refusal or a failed run, else the run's status.
# Needs: bash, curl, jq, node 26 or newer, and docker with the compose plugin.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
STACK="$REPO/ci/stack.sh"
# shellcheck source=ci/bounded.sh
. "$REPO/ci/bounded.sh"
PIN=1.65.2
KEY=${OCR_STORY_KEY:-gate}
EXTERNAL=${OCR_E2E_STACK:-}
LIMIT=${OCR_E2E_TIMEOUT:-600}
CLI="$REPO/tests/node_modules/@playwright/test/cli.js"

SUITE=${1:-}
case $SUITE in
  contract | browser) shift ;;
  *)
    echo "usage: ci/e2e.sh <contract|browser> [spec...]" >&2
    exit 2
    ;;
esac

SETUP="run ci/e2e-setup.sh once on the host"
if ! printf '%s\n' "$LIMIT" | grep -qE '^[1-9][0-9]*$'; then
  echo "e2e: OCR_E2E_TIMEOUT must be a positive number of seconds" >&2
  exit 1
fi
NAME=ocr-$KEY-$SUITE
if [ -n "$EXTERNAL" ]; then
  if ! printf '%s\n' "$EXTERNAL" | grep -qE '^ocr-[a-z0-9][a-z0-9-]*-[a-z0-9][a-z0-9-]*$'; then
    echo "e2e: OCR_E2E_STACK '$EXTERNAL' is not an ocr-<story-key>-<purpose> project name" >&2
    exit 1
  fi
  NAME=$EXTERNAL
fi

major=$(node -v 2>/dev/null | sed -n 's/^v\([0-9][0-9]*\)\..*/\1/p')
if [ -z "$major" ] || [ "$major" -lt 26 ]; then
  echo "e2e: Node 26 or newer is needed; $SETUP after installing it" >&2
  exit 1
fi
have=$(jq -r '.version // ""' "$REPO/tests/node_modules/@playwright/test/package.json" 2>/dev/null)
if [ -z "$have" ]; then
  echo "e2e: tests/node_modules/@playwright/test is missing; $SETUP" >&2
  exit 1
fi
if [ "$have" != "$PIN" ]; then
  echo "e2e: @playwright/test is $have, not $PIN; $SETUP" >&2
  exit 1
fi
if [ "$SUITE" = browser ]; then
  # The install location Playwright names for the headless shell holds INSTALLATION_COMPLETE once installed.
  where=$(node "$CLI" install --dry-run --only-shell chromium 2>/dev/null | sed -n 's/^ *Install location: *//p' | head -1)
  if [ -z "$where" ] || [ ! -e "$where/INSTALLATION_COMPLETE" ]; then
    echo "e2e: the Chromium headless shell is missing; $SETUP" >&2
    exit 1
  fi
fi

STARTED=0
cleanup() {
  local rc=$?
  trap - EXIT INT TERM
  if [ "$STARTED" -eq 1 ]; then
    bash "$STACK" down "$NAME" >&2 || rc=1
  fi
  exit "$rc"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if [ -z "$EXTERNAL" ]; then
  out=$(bash "$STACK" up "$KEY" "$SUITE") || { printf '%s\n' "$out" >&2; exit 1; }
  STARTED=1
  hostport=$(printf '%s\n' "$out" | sed -n 's/^web=//p' | head -1)
elif ! docker compose -f "$REPO/docker-compose.yml" -p "$NAME" exec -T iris true >/dev/null 2>&1; then
  echo "e2e: the stack $NAME is not running" >&2
  exit 1
else
  hostport=$(docker compose -f "$REPO/docker-compose.yml" -p "$NAME" port iris 52773 2>/dev/null | head -1)
fi
if ! printf '%s\n' "$hostport" | grep -qE '^127\.0\.0\.1:[0-9]+$'; then
  echo "e2e: no web address on 127.0.0.1 for $NAME" >&2
  exit 1
fi
BASE="http://$hostport"

ready=0
for _ in $(seq 1 60); do
  if [ "$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "$BASE/ocurush/api/health" 2>/dev/null)" = 200 ]; then
    ready=1
    break
  fi
  sleep 1
done
if [ "$ready" -ne 1 ]; then
  echo "e2e: GET $BASE/ocurush/api/health did not answer 200" >&2
  exit 1
fi

if [ "$SUITE" = contract ]; then
  projects=(--project=contract)
else
  projects=(--project=desktop --project=tablet)
fi
cd "$REPO" || exit 1
export OCR_BASE_URL=$BASE OCR_E2E_PROJECT=$NAME
run_bounded "$LIMIT" node "$CLI" test --config tests/playwright.config.js "${projects[@]}" "$@"
rc=$?
if [ "$RUN_BOUNDED_EXPIRED" -eq 1 ]; then
  echo "e2e: the $SUITE run passed its time limit of $LIMIT seconds" >&2
fi
exit "$rc"
