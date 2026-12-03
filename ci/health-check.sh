#!/usr/bin/env bash
# The health check: GET <base>/ocurush/api/health with no credentials and a 30 s cap.
# Passes only on 200 with JSON .status == "ok" and .version equal to Parameter VERSION in
# src/OcuRush/Engine/Config.cls (read from this script's own repository). Extra keys are fine.
# Usage: ci/health-check.sh [base-url]
# With no argument the base is http://127.0.0.1:<port>, the port read from
# `docker compose port iris 52773` in the current folder (COMPOSE_PROJECT_NAME is honored).
# On success prints one line, "health: <url> 200 <body>", and exits 0.
# Otherwise writes "health-check: <what failed>" to stderr and exits 1.
# Used by the amd64 workflow (.github/workflows/amd64-install.yml) and ci/install-test.sh.
# Needs: curl, jq, and docker compose when no argument is given.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)

fail() {
  echo "health-check: $*" >&2
  exit 1
}

command -v curl >/dev/null || fail "curl is required"
command -v jq >/dev/null || fail "jq is required"

WANT=$(sed -n 's/^Parameter VERSION = "\([^"]*\)";.*/\1/p' "$REPO/src/OcuRush/Engine/Config.cls" | head -1)
[ -n "$WANT" ] || fail "cannot read Parameter VERSION from src/OcuRush/Engine/Config.cls"

if [ $# -ge 1 ]; then
  BASE=${1%/}
else
  PORT=$(docker compose port iris 52773 2>/dev/null | head -1 | sed 's/.*://')
  [[ $PORT =~ ^[0-9]+$ ]] || fail "cannot read the web port of the compose service iris in $(pwd)"
  BASE=http://127.0.0.1:$PORT
fi
URL=$BASE/ocurush/api/health

BODYFILE=$(mktemp) || fail "cannot make a temporary file"
trap 'rm -f "$BODYFILE"' EXIT

CODE=$(curl -s --noproxy '*' --max-time 30 -o "$BODYFILE" -w '%{http_code}' "$URL") || fail "no answer from $URL"
BODY=$(cat "$BODYFILE")
[ "$CODE" = 200 ] || fail "GET $URL answered $CODE; expected 200 (body: $BODY)"
STATUS=$(printf '%s' "$BODY" | jq -r '.status' 2>/dev/null) || fail "GET $URL answered 200 with a body that is not a JSON object: $BODY"
[ "$STATUS" = ok ] || fail "GET $URL answered status '$STATUS'; expected 'ok' (body: $BODY)"
VERSION=$(printf '%s' "$BODY" | jq -r '.version' 2>/dev/null)
[ "$VERSION" = "$WANT" ] || fail "GET $URL answered version '$VERSION'; expected '$WANT' (body: $BODY)"
echo "health: $URL 200 $BODY"
