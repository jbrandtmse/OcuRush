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

BODYFILE=$(mktemp) || fail "cannot make a temporary file"
ERRFILE=$(mktemp) || fail "cannot make a temporary file"
trap 'rm -f "$BODYFILE" "$ERRFILE"' EXIT
# errtext: "; " and the first line the last command wrote to stderr, or nothing.
errtext() { [ -s "$ERRFILE" ] && printf '; %s' "$(head -1 "$ERRFILE")"; }

if [ $# -ge 1 ]; then
  BASE=${1%/}
else
  command -v docker >/dev/null || fail "docker is required when no base URL is given"
  PORT=$(docker compose port iris 52773 2>"$ERRFILE" | head -1 | sed 's/.*://')
  [[ $PORT =~ ^[0-9]+$ ]] || fail "cannot read the web port of the compose service iris in $(pwd) (docker compose port gave '$PORT'$(errtext))"
  BASE=http://127.0.0.1:$PORT
fi
URL=$BASE/ocurush/api/health

CODE=$(curl -sS --noproxy '*' --max-time 30 -o "$BODYFILE" -w '%{http_code}' "$URL" 2>"$ERRFILE") || fail "no answer from $URL (curl exit $?$(errtext))"
BODY=$(cat "$BODYFILE")
[ "$CODE" = 200 ] || fail "GET $URL answered $CODE; expected 200 (body: $BODY)"
# The checks run inside jq, so an empty or null body, or a value with a trailing newline, fails.
printf '%s' "$BODY" | jq -e 'type == "object"' >/dev/null 2>&1 || fail "GET $URL answered 200 with a body that is not a JSON object: $BODY"
printf '%s' "$BODY" | jq -e '.status == "ok"' >/dev/null || fail "GET $URL answered status '$(printf '%s' "$BODY" | jq -r '.status')'; expected 'ok' (body: $BODY)"
printf '%s' "$BODY" | jq -e --arg want "$WANT" '.version == $want' >/dev/null || fail "GET $URL answered version '$(printf '%s' "$BODY" | jq -r '.version')'; expected '$WANT' (body: $BODY)"
echo "health: $URL 200 $BODY"
