#!/usr/bin/env bash
# The content gate (AD-7, AD-12): plays a season of the content folder through the real product
# pipeline on a running stack and keeps the passing report in the repository.
#
#   ci/content-gate.sh <stack> <season>
#
# <stack> is a running compose project of this repository named ocr-<story-key>-<purpose>, which
# the script neither starts nor removes, or "." for the compose project of the current folder (the
# amd64 workflow's, which runs the script from the repository root); "." is accepted only on a
# GitHub Actions runner (GITHUB_ACTIONS=true), whose stack is itself throwaway, so that a local run
# never plays on the stack a README install made. Any other name is refused with exit 2 before
# anything runs, the dev slots included. <season> is a folder of content/ with a season.json.
#
# In order, one line each:
#   1. the hash of content/<season> on the host (ci/season-hash.sh), the hash of its inputs (content/art-ids.json and the weather samples it
#      names, ci/season-hash.sh --inputs) and the hash of src/OcuRush without its Test folder;
#   2. POST /ocurush/api/seat, then POST /ocurush/api/game and POST /ocurush/api/day/advance over HTTP, each of which must
#      answer 200 (the seat's token is read with jq into a temporary header file that the next two requests send as
#      X-OcuRush-Seat, and it is printed nowhere). The seat's answer must also say that the gate holds the seat (seat.status
#      seated): when it only queued the gate, the script prints "3. the stack's seat is taken: queued at position <n>; free it
#      and run again" and stops before the game. On anything else the script prints the application errors of the day, the last
#      40 rows of the production's event log, the last 40 rows of the call log and the last 40
#      rows of the engine log (OcuRush.Engine.Log: refusals and route failures), read in an iris
#      session, and fails before the play-through (the first advance once answered a 500 that was
#      not reproduced). Each of the four captures is built in a session variable and written only
#      when OcuRush.Product.Gateway.SecretIn finds the service password in none of it; otherwise
#      one line says it was withheld, and why (U-36);
#   3. OcuRush.Engine.PlayThrough.Run in an iris session in namespace SC, whose report is printed:
#      each fault, the summary (the literal fields and each timing with its slowest steps, as
#      ci/playthrough-report.sh prints it), then the report as JSON;
#   4. the report's hash must equal the host hash, else the stack was built from other content, its
#      inputsHash must equal the host's inputs hash, else the stack was built from other art ids or
#      weather samples, and its engineHash must equal the host's hash of src/OcuRush without its Test folder
#      (ci/season-hash.sh src/OcuRush Test), else the stack was built from other source (all are
#      checked before the result, so a stale stack says so whether or not its play passed; a failed
#      report with no inputsHash or engineHash, as an early failure of the play-through writes, is only a failure);
#   5. on a pass, /opt/ocurush/content/<season>/playthrough.json is copied from the container to
#      content/<season>/playthrough.json.
# However the script ends (pass, fail or the time limit), once a seat token was received it sends DELETE /ocurush/api/seat with
# that token, once, so that the gate keeps neither the seat nor a place in the queue: the stack's seat is free for the next player and
# for a reload (which refuses while a player holds the seat). On a pass the line "5. the seat was given up" follows; when the answer is not 200
# the line "the seat could not be given up (HTTP <code>)" is printed and the exit status stays what the run made it.
# A report that passes but lists a later effect (its "later" list) that no game applied is refused after the hash checks, with one line "4. the later effect of the option <id> was applied in no game; nothing
# was copied" for each such option (ci/playthrough-report.sh, unapplied_later), and the script exits 1; nothing is copied. On INT or TERM the script ends every process it started, sends the seat's DELETE once
# (when a token was received), removes its temporary files and exits 130 or 143; nothing is copied.
# The run is bounded by OCR_CONTENT_GATE_TIMEOUT seconds (default 420: the play-through's 300 s
# search bound plus the seat, the game and the advance). Exit 0 only on a pass;
# 1 for any failure; 2 for a refused argument.
# Needs: docker with the compose plugin, curl, jq, and ci/season-hash.sh's tools.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=ci/bounded.sh
. "$REPO/ci/bounded.sh"
# shellcheck source=ci/playthrough-report.sh
. "$REPO/ci/playthrough-report.sh"
NAME_RE='^ocr-[a-z0-9][a-z0-9-]*-[a-z0-9][a-z0-9-]*$'
SEASON_RE='^[a-z][a-z0-9-]*$'
TIMEOUT=${OCR_CONTENT_GATE_TIMEOUT:-420}
REMOTE=/opt/ocurush/content

usage() {
  echo "usage: ci/content-gate.sh <stack> <season>" >&2
  echo "  <stack> is a running ocr-<story-key>-<purpose> compose project, or . for the project of the current folder on a GitHub Actions runner" >&2
}

if [ $# -ne 2 ]; then
  usage
  exit 2
fi
STACK=$1
SEASON=$2
if [ "$STACK" != . ] && ! [[ $STACK =~ $NAME_RE ]]; then
  echo "content-gate: refusing '$STACK': only an ocr-<story-key>-<purpose> project, or . for the project of the current folder, is a target" >&2
  usage
  exit 2
fi
if [ "$STACK" = . ] && [ "${GITHUB_ACTIONS:-}" != true ]; then
  echo "content-gate: refusing '.': the project of the current folder is a target only on a GitHub Actions runner; name an ocr-<story-key>-<purpose> stack" >&2
  usage
  exit 2
fi
if ! [[ $SEASON =~ $SEASON_RE ]] || [ ! -f "$REPO/content/$SEASON/season.json" ]; then
  echo "content-gate: there is no season '$SEASON': content/$SEASON/season.json is missing" >&2
  usage
  exit 2
fi
if ! [[ $TIMEOUT =~ ^[1-9][0-9]*$ ]]; then
  echo "content-gate: OCR_CONTENT_GATE_TIMEOUT must be a positive number of seconds" >&2
  exit 2
fi

# dc <compose args...>: docker compose against the named project, or the current folder's.
dc() {
  if [ "$STACK" = . ]; then
    docker compose "$@"
  else
    docker compose -f "$REPO/docker-compose.yml" -p "$STACK" "$@"
  fi
}

# session: runs the commands on stdin in an iris session in SC; prints its output.
session() { dc exec -T iris iris session IRIS -U SC 2>&1; }

say() { echo "content-gate: $*"; }

# capture_session <line>...: runs the lines in an iris session; they build the text of one capture in the variable t. The text is
# written only when OcuRush.Product.Gateway.SecretIn finds the service password in none of it (0); on 1 and on -1 (the credential could
# not be read, so nothing was searched) one line says it was withheld and why (U-36).
capture_session() {
  printf '%s\n' "$@" \
    'Set ok=##class(OcuRush.Product.Gateway).SecretIn(t)' \
    'If ok=0 Write t' \
    'If ok=1 Write "withheld: the capture held the service password",!' \
    'If ok=-1 Write "withheld: the service credential could not be read, so the capture was not checked",!' \
    'Halt' | session | sed 's/^/  | /'
}

# capture: what the server says about a request that did not answer 200.
capture() {
  say "the application errors of the day:"
  capture_session \
    'Set d=+$Horolog,n=$Order(^ERRORS(d,""),-1),c=0,t=""' \
    'If n="" Set t="none"_$Char(10)' \
    'For  Quit:(n="")!(c>=20)  Set t=t_"error "_d_","_n_" at "_$Get(^ERRORS(d,n,"*STACK",0,"V","$H"))_" "_$Get(^ERRORS(d,n,"*STACK",0,"V","$ZE"))_$Char(10),n=$Order(^ERRORS(d,n),-1),c=c+1'
  say "the last 40 rows of the production's event log:"
  capture_session \
    'Set t="",rs=##class(%SQL.Statement).%ExecDirect(,"SELECT TOP 40 TimeLogged, Type, ConfigName, Text FROM Ens_Util.Log ORDER BY ID DESC")' \
    'If rs.%SQLCODE<0 Set t="SQLCODE "_rs.%SQLCODE_" "_rs.%Message_$Char(10)' \
    'While rs.%Next() { Set t=t_rs.%GetData(1)_" type "_rs.%GetData(2)_" "_rs.%GetData(3)_" "_rs.%GetData(4)_$Char(10) }'
  say "the last 40 rows of the call log:"
  capture_session \
    'Set t="",rs=##class(%SQL.Statement).%ExecDirect(,"SELECT TOP 40 ID, Method, Path, Status, Ms, Run, Day, EventUid FROM OcuRush_Store.CallLog ORDER BY ID DESC")' \
    'If rs.%SQLCODE<0 Set t="SQLCODE "_rs.%SQLCODE_" "_rs.%Message_$Char(10)' \
    'While rs.%Next() { Set t=t_rs.%GetData(1)_" "_rs.%GetData(2)_" "_rs.%GetData(3)_" status "_rs.%GetData(4)_" "_rs.%GetData(5)_" ms run "_rs.%GetData(6)_" day "_rs.%GetData(7)_" "_rs.%GetData(8)_$Char(10) }'
  say "the last 40 rows of the engine log:"
  capture_session \
    'Set t="",rs=##class(%SQL.Statement).%ExecDirect(,"SELECT TOP 40 ID, LoggedAt, Kind, Code, Source, Run, Day, Subject, Text FROM OcuRush_Engine.Log ORDER BY ID DESC")' \
    'If rs.%SQLCODE<0 Set t="SQLCODE "_rs.%SQLCODE_" "_rs.%Message_$Char(10)' \
    'While rs.%Next() { Set t=t_rs.%GetData(1)_" "_rs.%GetData(2)_" "_rs.%GetData(3)_" "_rs.%GetData(4)_" "_rs.%GetData(5)_" run "_rs.%GetData(6)_" day "_rs.%GetData(7)_" "_rs.%GetData(8)_" "_rs.%GetData(9)_$Char(10) }'
}

# post <path>: POST to the stack's web port, with the seat header once join_seat has taken the seat; CODE is the HTTP
# status (000 when no answer came).
post() {
  : >"$BODYFILE"
  : >"$ERRFILE"
  CODE=$(curl -sS --noproxy '*' --max-time 120 -X POST -d '' -H "@$HDRFILE" -o "$BODYFILE" -w '%{http_code}' "$BASE$1" 2>"$ERRFILE") || CODE=000
}

# join_seat: POST /seat and keep the token only in the header file the later posts and the release read. The token is printed nowhere,
# and the body that holds it is emptied at once. Fails the gate, after the captures, unless the answer is 200 with a token; fails it
# at once, with the place given up by the release, when the answer says the gate is queued and not seated.
join_seat() {
  local status position
  post /ocurush/api/seat
  if [ "$CODE" = 200 ] && jq -e '.token | type == "string"' "$BODYFILE" >/dev/null 2>&1; then
    jq -r '"X-OcuRush-Seat: " + .token' "$BODYFILE" >"$HDRFILE"
    status=$(jq -r '.seat.status // ""' "$BODYFILE")
    position=$(jq -r '.seat.position // ""' "$BODYFILE")
    : >"$BODYFILE"
    if [ "$status" != seated ]; then
      say "3. the stack's seat is taken: ${status:-no seat status}${position:+ at position $position}; free it and run again"
      return 1
    fi
    say "POST /ocurush/api/seat answered 200 with a seat"
    return 0
  fi
  say "POST /ocurush/api/seat answered $CODE, not 200 with a seat token"
  capture
  return 1
}

# must_answer_200 <path>: fails the gate, after the captures, unless the POST answers 200.
must_answer_200() {
  post "$1"
  if [ "$CODE" = 200 ]; then
    say "POST $1 answered 200"
    return 0
  fi
  say "POST $1 answered $CODE, not 200: $(head -c 300 "$BODYFILE") $(head -1 "$ERRFILE")"
  capture
  return 1
}

main() {
  local hosthash hostinputs hostengine addr port report result hash inputshash enginehash unapplied option
  command -v docker >/dev/null || { echo "content-gate: docker is required" >&2; return 1; }
  command -v curl >/dev/null || { echo "content-gate: curl is required" >&2; return 1; }
  command -v jq >/dev/null || { echo "content-gate: jq is required" >&2; return 1; }

  hosthash=$(bash "$REPO/ci/season-hash.sh" "$REPO/content/$SEASON") || { echo "content-gate: the host hash of content/$SEASON failed" >&2; return 1; }
  say "1. the hash of content/$SEASON is $hosthash"
  hostinputs=$(bash "$REPO/ci/season-hash.sh" --inputs "$REPO/content/$SEASON") || { echo "content-gate: the host hash of the inputs of content/$SEASON failed" >&2; return 1; }
  say "   the hash of its inputs (content/art-ids.json and the weather samples it names) is $hostinputs"
  hostengine=$(bash "$REPO/ci/season-hash.sh" "$REPO/src/OcuRush" Test) || { echo "content-gate: the host hash of src/OcuRush failed" >&2; return 1; }
  say "   the hash of src/OcuRush without Test is $hostengine"

  if ! dc exec -T iris true >/dev/null 2>&1; then
    echo "content-gate: the stack $STACK is not running (no running service iris)" >&2
    return 1
  fi
  addr=$(dc port iris 52773 2>"$ERRFILE" | head -1)
  port=${addr##*:}
  if ! [[ $port =~ ^[0-9]+$ ]]; then
    echo "content-gate: cannot read the web port of the service iris in $STACK (docker compose port gave '$addr'; $(head -1 "$ERRFILE"))" >&2
    return 1
  fi
  BASE=http://127.0.0.1:$port
  printf '%s' "$BASE" >"$BASEFILE"
  join_seat || return 1
  must_answer_200 /ocurush/api/game || return 1
  must_answer_200 /ocurush/api/day/advance || return 1
  say "2. the seat, the first game and the first advance answered 200"

  say "3. playing $SEASON through the engine"
  printf '%s\n' \
    "Set sc=##class(OcuRush.Engine.PlayThrough).Run(\"$SEASON\",.r)" \
    'Write "REPORT=",r.%ToJSON(),!' \
    'Halt' | session >"$OUTFILE"
  PRINT_REPORT_PREFIX=content-gate
  if ! print_report "$OUTFILE"; then
    echo "content-gate: the play-through gave no report; the session said:" >&2
    sed 's/^/  | /' "$OUTFILE" >&2
    return 1
  fi
  report=$REPORT_JSON
  result=$REPORT_RESULT
  hash=$(printf '%s' "$report" | jq -r '.hash // ""')
  if { [ -n "$hash" ] || [ "$result" = pass ]; } && [ "$hash" != "$hosthash" ]; then
    say "4. the report's hash $hash is not the host's $hosthash: the stack was built from other content; rebuild it"
    return 1
  fi
  inputshash=$(printf '%s' "$report" | jq -r '.inputsHash // ""')
  if { [ -n "$inputshash" ] || [ "$result" = pass ]; } && [ "$inputshash" != "$hostinputs" ]; then
    say "4. the report's inputs hash $inputshash is not the host's $hostinputs: the stack was built from other content; rebuild it"
    return 1
  fi
  enginehash=$(printf '%s' "$report" | jq -r '.engineHash // ""')
  if { [ -n "$enginehash" ] || [ "$result" = pass ]; } && [ "$enginehash" != "$hostengine" ]; then
    say "4. the report's engine hash $enginehash is not the host's $hostengine: the stack was built from other source; rebuild it"
    return 1
  fi
  if [ "$result" != pass ]; then
    say "the play-through did not pass ($result); nothing was copied"
    return 1
  fi
  say "4. the report's hash, inputs hash and engine hash are the host's"
  unapplied=$(unapplied_later <(printf '%s' "$report"))
  if [ -n "$unapplied" ]; then
    while read -r option; do
      say "4. the later effect of the option $option was applied in no game; nothing was copied"
    done <<<"$unapplied"
    return 1
  fi

  if ! dc cp "iris:$REMOTE/$SEASON/playthrough.json" "$REPO/content/$SEASON/playthrough.json" >/dev/null 2>"$ERRFILE"; then
    echo "content-gate: the report could not be copied from the stack: $(head -1 "$ERRFILE")" >&2
    return 1
  fi
  say "5. content/$SEASON/playthrough.json written (result pass, hash $hash)"
  return 0
}

# release_seat: gives up the seat, or the place in the queue, that main took, once; the token is in the header file and the address in the
# base file, both of which main fills (it runs in the background, so the release runs here, after it, whatever ended it). Does nothing when no token was received. Prints
# "5. the seat was given up" when <ok> is 1 and the answer is 200; prints "the seat could not be given up (HTTP <code>)" when it is not.
release_seat() {
  local ok=$1 code
  [ "$SEAT_RELEASED" -eq 0 ] || return 0
  [ -s "$HDRFILE" ] && [ -s "$BASEFILE" ] || return 0
  SEAT_RELEASED=1
  code=$(curl -sS --noproxy '*' --max-time 30 -X DELETE -H "@$HDRFILE" -o /dev/null -w '%{http_code}' "$(cat "$BASEFILE")/ocurush/api/seat" 2>/dev/null) || code=000
  if [ "$code" = 200 ]; then
    [ "$ok" -eq 1 ] && say "5. the seat was given up"
  else
    say "the seat could not be given up (HTTP $code)" >&2
  fi
  return 0
}

# stop_children: ends every process this script started (main, the time watchdog and what they run), TERM first and KILL for any that stays after 2 seconds.
stop_children() {
  local pids p tries=0 left
  pids=$(tree_pids "$$" 2>/dev/null | grep -v -x "$$")
  [ -n "$pids" ] || return 0
  # shellcheck disable=SC2086
  kill -TERM $pids 2>/dev/null
  while [ "$tries" -lt 20 ]; do
    left=
    for p in $pids; do
      kill -0 "$p" 2>/dev/null && left="$left $p"
    done
    [ -n "$left" ] || return 0
    sleep 0.1
    tries=$((tries + 1))
  done
  # shellcheck disable=SC2086
  kill -KILL $left 2>/dev/null
  return 0
}

cleanup_files() {
  rm -f "$HDRFILE" "$BASEFILE" "$BODYFILE" "$ERRFILE" "$OUTFILE"
  [ -z "$RUN_BOUNDED_MARKER" ] || rm -f "$RUN_BOUNDED_MARKER"
}

# on_signal <status>: INT or TERM. Ends the children, gives the seat up once (release_seat), removes the temporary files and exits with <status> (130 or 143).
on_signal() {
  local status=$1
  trap '' INT TERM
  stop_children
  release_seat 0
  cleanup_files
  trap - EXIT
  echo "content-gate: stopped by a signal; nothing was copied" >&2
  exit "$status"
}

SEAT_RELEASED=0
HDRFILE=$(mktemp) || exit 1
BASEFILE=$(mktemp) || exit 1
BODYFILE=$(mktemp) || exit 1
ERRFILE=$(mktemp) || exit 1
OUTFILE=$(mktemp) || exit 1
: >"$HDRFILE"
trap 'on_signal 130' INT
trap 'on_signal 143' TERM
trap cleanup_files EXIT
run_bounded "$TIMEOUT" main
rc=$?
if [ "$RUN_BOUNDED_EXPIRED" -eq 1 ]; then
  release_seat 0
  cleanup_files
  echo "content-gate: the gate passed its time limit of $TIMEOUT seconds" >&2
  exit 1
fi
if [ "$rc" -eq 0 ]; then
  release_seat 1
  cleanup_files
  echo "content-gate: PASS $SEASON"
  exit 0
fi
release_seat 0
cleanup_files
echo "content-gate: FAIL $SEASON" >&2
exit 1
