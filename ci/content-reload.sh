#!/usr/bin/env bash
# The content reload (AD-6, AD-7): puts an edited season of the host's content folder into a running instance
# and plays it through, so that a content session sees its edit without a rebuild.
#
#   ci/content-reload.sh <container> <seasonId>
#
# <container> is the name or id of a running container that holds an OcuRush install in namespace SC; the script names it on every docker call
# and never starts, stops or removes anything. <seasonId> matches ^[a-z][a-z0-9-]*$ and has a season.json in the host's content folder
# ($OCR_CONTENT_DIR, default the repository's content/). Bad arguments, a season with no season.json and a bad
# OCR_CONTENT_RELOAD_TIMEOUT (seconds, default 420: the play-through's 300 s search bound plus the load) exit 2 with a usage line, before any docker call.
#
# In order:
#   1. the container must be running (docker exec <container> true), else exit 1;
#   2. the host's art-ids.json, weather/ and <seasonId>/ are copied with tar into /tmp/ocurush-reload/content in the container, as the
#      container's user (GNU tar there, told to ignore the extended headers of the host's tar), so that the instance can write the play-through's report next to them; the installed content/ is not touched;
#   3. one iris session in SC runs OcuRush.Install.Installer.ReloadSeason("<seasonId>", "/tmp/ocurush-reload/content/", .report): it holds the turn,
#      refuses while a player holds the seat, checks the staged copy, loads it, starts a new game and plays the season through;
#   4. the script prints the session's Reload:, Season:, Snapshot: and Game: lines, then the report as ci/playthrough-report.sh prints it
#      (result line, one "content-reload: fault: <text>" line for each fault, the literal fields, each timing with its slowest steps, the report as JSON). It prints nothing else of the session's output
#      and no credential.
# Exit 0 only when the reload succeeded (STATUS=1) and the play-through's result is pass; 1 for anything else, also when the session gives no
# REPORT= line (the instance gave no answer: OcuRush may not be installed in namespace SC) and when the run passes its time limit.
# The play-through's report is not copied to the host: writing content/<season>/playthrough.json is ci/content-gate.sh's job.
# Needs: bash, docker, tar, jq.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=ci/bounded.sh
. "$REPO/ci/bounded.sh"
# shellcheck source=ci/playthrough-report.sh
. "$REPO/ci/playthrough-report.sh"
CONTAINER_RE='^[A-Za-z0-9][A-Za-z0-9_.-]*$'
SEASON_RE='^[a-z][a-z0-9-]*$'
TIMEOUT=${OCR_CONTENT_RELOAD_TIMEOUT:-420}
CONTENT=${OCR_CONTENT_DIR:-$REPO/content}
STAGE=/tmp/ocurush-reload
PRINT_REPORT_PREFIX=content-reload

usage() {
  echo "usage: ci/content-reload.sh <container> <seasonId>" >&2
  echo "  <container> is a running container (name or id) with OcuRush installed in namespace SC; <seasonId> is a folder of the content folder with a season.json" >&2
}

if [ $# -ne 2 ]; then
  usage
  exit 2
fi
CONTAINER=$1
SEASON=$2
if ! [[ $CONTAINER =~ $CONTAINER_RE ]]; then
  echo "content-reload: refusing '$CONTAINER': a container is named by letters, digits, underscores, dots and dashes, starting with a letter or a digit" >&2
  usage
  exit 2
fi
if ! [[ $SEASON =~ $SEASON_RE ]] || [ ! -f "$CONTENT/$SEASON/season.json" ]; then
  echo "content-reload: there is no season '$SEASON': $CONTENT/$SEASON/season.json is missing" >&2
  usage
  exit 2
fi
if ! [[ $TIMEOUT =~ ^[1-9][0-9]*$ ]]; then
  echo "content-reload: OCR_CONTENT_RELOAD_TIMEOUT must be a positive number of seconds" >&2
  usage
  exit 2
fi

main() {
  local outfile status
  command -v docker >/dev/null || { echo "content-reload: docker is required" >&2; return 1; }
  command -v jq >/dev/null || { echo "content-reload: jq is required" >&2; return 1; }
  if ! docker exec "$CONTAINER" true >/dev/null 2>&1; then
    echo "content-reload: the container $CONTAINER is not running" >&2
    return 1
  fi
  outfile=$(mktemp) || return 1
  trap 'rm -f "$outfile"' RETURN

  if ! docker exec "$CONTAINER" sh -c "rm -rf $STAGE && mkdir -p $STAGE/content" >/dev/null 2>&1; then
    echo "content-reload: the staging folder $STAGE could not be made in $CONTAINER" >&2
    return 1
  fi
  if ! COPYFILE_DISABLE=1 tar -C "$CONTENT" -cf - art-ids.json weather "$SEASON" | docker exec -i "$CONTAINER" tar -x --warning=no-unknown-keyword -C "$STAGE/content"; then
    echo "content-reload: the content of $SEASON could not be copied into $CONTAINER" >&2
    return 1
  fi
  echo "content-reload: staged $SEASON in $CONTAINER; reloading it"

  printf '%s\n' \
    "Write ! Set sc=##class(OcuRush.Install.Installer).ReloadSeason(\"$SEASON\",\"$STAGE/content/\",.r)" \
    'Write !,"REPORT=",r.%ToJSON(),!' \
    'Write "STATUS=",$System.Status.IsOK(sc),!' \
    'Halt' | docker exec -i "$CONTAINER" iris session IRIS -U SC >"$outfile" 2>&1
  tr -d '\r' <"$outfile" | grep -E '^(Reload|Season|Snapshot|Game): '
  if ! print_report "$outfile"; then
    echo "content-reload: the instance gave no answer; OcuRush may not be installed in namespace SC of $CONTAINER" >&2
    return 1
  fi
  status=$(tr -d '\r' <"$outfile" | grep '^STATUS=' | tail -1 | cut -c8-)
  if [ "$REPORT_RESULT" = refused ]; then
    echo "content-reload: the reload of $SEASON did not succeed"
    return 1
  fi
  if [ "$REPORT_RESULT" != pass ]; then
    echo "content-reload: the play-through of $SEASON did not pass ($REPORT_RESULT)"
    return 1
  fi
  if [ "$status" != 1 ]; then
    echo "content-reload: the reload of $SEASON did not succeed"
    return 1
  fi
  return 0
}

run_bounded "$TIMEOUT" main
rc=$?
if [ "$RUN_BOUNDED_EXPIRED" -eq 1 ]; then
  echo "content-reload: the reload passed its time limit of $TIMEOUT seconds" >&2
  exit 1
fi
if [ "$rc" -eq 0 ]; then
  echo "content-reload: PASS $SEASON"
  exit 0
fi
echo "content-reload: FAIL $SEASON" >&2
exit 1
