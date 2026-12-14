#!/usr/bin/env bash
# docs/api.md against the next-lot route (Story 3.2, QA). Every status, code and message the document lists for
# GET /lots/next/<itemId> is the one the code gives: the words are read from the class parameters of
# src/OcuRush/Api/Game.cls, Engine/Lots.cls, Engine/State.cls and Engine/Turn.cls, the status of each code from Game.RefusalStatus, and the
# same words from the exact bodies that src/OcuRush/Test/NextLot.cls asserts over real HTTP (so the document, the code and
# the answered text are one text). The limits (21 days, 0 to 365, 2000-01-01 to 2099-12-31, 1 to 50 characters) and the
# document's example (the season's day-0 date, a daysLeft that follows from its own dates, the keys the text lists) are
# checked too, and the example is the exact answer NextLot.cls asserts. The `result` bullet of the state names, without `today`, exactly the
# figure slots that src/OcuRush/Test/BoardScene.cls asserts the result holds (Story 4.0b). No Docker and no instance.
# The seat (Story 4.2): the 423 and 503 rows carry Turn's words and RefusalStatus's statuses, the document's routes table lists both seat routes, and
# the numbers of "The seat" (20, 3 minutes, 30 minutes, 2 minutes) are Config's defaults. Story 4.2b: the 30 seconds of the page's heartbeat and the
# 5 seconds of the queued page's read, in "The seat", are the constants HEARTBEAT and SLOW of web/js/main.js, and each is also tried on a
# scratch copy that breaks it. Story 5.0: the 30 seconds a failed handover waits, in "The seat", are Seat's parameter RETRYSECONDS, tried the same way.
# Needs: bash, awk, sed, jq.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO" || exit 1

DOC=docs/api.md
GAME=src/OcuRush/Api/Game.cls
LOTS=src/OcuRush/Engine/Lots.cls
STATE=src/OcuRush/Engine/State.cls
TURN=src/OcuRush/Engine/Turn.cls
TEST=src/OcuRush/Test/NextLot.cls
BOARD=src/OcuRush/Test/BoardScene.cls

# param <file> <NAME>: the text of the class parameter, with the ObjectScript doubled quotes undone.
param() {
  sed -n -E "s/^Parameter $2 = \"(.*)\";\$/\1/p" "$1" | sed 's/""/"/g'
}

# numparam <file> <NAME>: the number of a numeric class parameter.
numparam() {
  sed -n -E "s/^Parameter $2 = ([0-9]+);\$/\1/p" "$1"
}

# row <status> <code> <route-mention>: the line of the errors table whose first cell is the status, whose second is the code
# and whose "When" cell holds <route-mention> (any row when it is empty). One line, or nothing.
row() {
  awk -F' [|] ' -v st="| \`$1\`" -v code="\`$2\`" -v when="$3" '
    index($0, "| `") == 1 {
      s = $1; c = $2
      if (s == st && c == code && index($3, when) > 0) print $0
    }' "$DOC"
}

# message_of <row>: the last cell of an errors-table row, without its trailing bar.
message_of() { sed -E 's/^.* \| (.*) \|$/\1/' <<<"$1"; }

# status_of <code>: the status Game.RefusalStatus gives the code.
status_of() {
  local line
  line=$(grep -F 'ClassMethod RefusalStatus' -A3 "$GAME" | grep -F 'Return $Case')
  sed -n -E "s/.*\"$1\": \.\.#HTTP([0-9]{3}).*/\1/p" <<<"$line" | head -1
}

# default_status: the status of every code Game.RefusalStatus does not list.
default_status() {
  grep -F 'ClassMethod RefusalStatus' -A3 "$GAME" | sed -n -E 's/.*: \.\.#HTTP([0-9]{3})CONFLICT\).*/\1/p' | head -1
}

# method_body <file> <name>: the lines of the class method <name>, from its signature to its closing brace.
method_body() {
  awk -v m="ClassMethod $2(" 'index($0, m) == 1 { on = 1 } on { print } on && /^}$/ { exit }' "$1"
}

# test_body <PARAM>: the code and the message of the error body that the parameter <PARAM> of NextLot.cls holds, as code|message.
test_body() {
  param "$TEST" "$1" | jq -r '[.error.code, .error.message] | join("|")'
}

ITEMTEXT=$(param "$GAME" ITEMTEXT)
ASOFTEXT=$(param "$GAME" ASOFTEXT)
MINDAYSTEXT=$(param "$GAME" MINDAYSTEXT)
NOLOTTEXT=$(param "$LOTS" NOLOTTEXT)
NOGAMETEXT=$(param "$STATE" NOGAMETEXT)
RESETTEXT=$(param "$TURN" RESETTEXT)
SERVERTEXT=$(param "$GAME" SERVERTEXT)
NOROUTETEXT=$(method_body "$GAME" NotFound | sed -n -E 's/.*Fail\(\.\.#HTTP404NOTFOUND, "not-found", "([^"]+)"\).*/\1/p')
NOMETHODTEXT=$(sed -n -E 's/.*"method-not-allowed": "([^"]+)".*/\1/p' "$GAME" | head -1)

check "the words of every refusal of the route were read from the code" \
  test -n "$ITEMTEXT" -a -n "$ASOFTEXT" -a -n "$MINDAYSTEXT" -a -n "$NOLOTTEXT" -a -n "$NOGAMETEXT" -a -n "$RESETTEXT" -a -n "$SERVERTEXT" -a -n "$NOROUTETEXT" -a -n "$NOMETHODTEXT"

# docs_error <status> <code> <when-mention> <words> [other]: the document lists a row with that status, code and words, and the status is
# the one Game.RefusalStatus gives the code (bad-request 400, not-found 404, the rest 409), unless the code is no refusal (<other>).
docs_error() {
  local status=$1 code=$2 when=$3 words=$4 refusal=${5:-refusal} r want
  r=$(row "$status" "$code" "$when")
  [ "$(wc -l <<<"$r" | tr -d ' ')" = 1 ] && [ -n "$r" ] || { echo "no single row of $status $code for $when"; return 1; }
  [ "$(message_of "$r")" = "$words" ] || { echo "the row of $status $code has other words than the code"; return 1; }
  [ "$refusal" = refusal ] || return 0
  want=$(status_of "$code")
  [ -n "$want" ] || want=$(default_status)
  [ "$want" = "$status" ] || { echo "RefusalStatus gives $code the status $want, not $status"; return 1; }
}

check "400 bad-request for the item id: the document, RefusalStatus and the words" \
  docs_error 400 bad-request "The item id of \`GET /lots/next/<itemId>\`" "$ITEMTEXT"
check "400 bad-request for asOf: the document, RefusalStatus and the words" \
  docs_error 400 bad-request '`asOf` is given' "$ASOFTEXT"
check "400 bad-request for minDays: the document, RefusalStatus and the words" \
  docs_error 400 bad-request '`minDays` is given' "$MINDAYSTEXT"
check "404 not-found for no good lot or an unstocked item: the document, RefusalStatus and the words" \
  docs_error 404 not-found "\`GET /lots/next/<itemId>\` finds no good lot" "$NOLOTTEXT"
check "409 no-game without asOf: the document, RefusalStatus and the words" \
  docs_error 409 no-game "\`GET /lots/next/<itemId>\` without \`asOf\`" "$NOGAMETEXT"
check "409 reset-in-progress names the route: the document, RefusalStatus and the words" \
  docs_error 409 reset-in-progress 'GET /lots/next/<itemId>' "$RESETTEXT"
check "the route 404 of the document names the lots route, with the words of the code" \
  docs_error 404 not-found 'other than `/health`, `/state` and `/lots/next/<itemId>`' "$NOROUTETEXT"
check "500 server-error of the document has the words of the code" \
  docs_error 500 server-error "Any other failure" "$SERVERTEXT" other
check "405 method-not-allowed of the document has the words of the code" \
  docs_error 405 method-not-allowed "" "$NOMETHODTEXT" other

# The exact bodies NextLot.cls asserts over HTTP carry the same code and words as the document and the code.
test_body_is() { [ "$(test_body "$1")" = "$2|$3" ]; }
check "NextLot.cls asserts the item id body (code and words as the code gives them)" test_body_is BADITEM bad-request "$ITEMTEXT"
check "NextLot.cls asserts the asOf body" test_body_is BADASOF bad-request "$ASOFTEXT"
check "NextLot.cls asserts the minDays body" test_body_is BADMINDAYS bad-request "$MINDAYSTEXT"
check "NextLot.cls asserts the no-lot body" test_body_is NOTFOUND not-found "$NOLOTTEXT"
check "NextLot.cls asserts the no-game body" test_body_is NOGAME no-game "$NOGAMETEXT"
check "NextLot.cls asserts the reset body" test_body_is RESETTING reset-in-progress "$RESETTEXT"

# Where a status the document gives is the status the route answers: a bad input is the 400 of bad-request, a refusal of the engine
# goes through RefusalStatus, and the route sends a 500 for any other failure.
check "NextLot answers a refused input with 400 bad-request and the parameter's words" \
  grep -q -F 'Return ..Fail(..#HTTP400BADREQUEST, "bad-request", tText)' <(method_body "$GAME" NextLot)
check "NextLot answers a failure with 500 server-error and the parameter's words" \
  grep -q -F 'Return ..Fail(..#HTTP500INTERNALSERVERERROR, "server-error", ..#SERVERTEXT)' <(method_body "$GAME" NextLot)

# The limits the text states are the code's.
limits_agree() {
  [ "$(numparam "$LOTS" MINDAYS)" = 21 ] || { echo "Lots.MINDAYS is not 21"; return 1; }
  [ "$(numparam "$GAME" MINDAYSMOST)" = 365 ] || { echo "MINDAYSMOST is not 365"; return 1; }
  [ "$(param "$GAME" ASOFFIRST)" = 2000-01-01 ] || { echo "ASOFFIRST is not 2000-01-01"; return 1; }
  [ "$(param "$GAME" ASOFLAST)" = 2099-12-31 ] || { echo "ASOFLAST is not 2099-12-31"; return 1; }
  grep -q -F 'It is 21 when left out.' "$DOC" || { echo "the document does not say 21"; return 1; }
  grep -q -F '`minDays` is a whole number of days from 0 to 365.' "$DOC" || { echo "the document does not say 0 to 365"; return 1; }
  grep -q -F '`asOf` is a date written `YYYY-MM-DD`, from 2000-01-01 to 2099-12-31.' "$DOC" || { echo "the document does not say the asOf range"; return 1; }
  grep -q -F '1 to 50 letters, digits, dots, hyphens or underscores' "$DOC" || { echo "the document does not say the item id"; return 1; }
  grep -q -F '1.50(1AN,1"-",1"_",1".")' "$GAME" || { echo "the item id pattern is not 1 to 50 of letters, digits, - _ ."; return 1; }
}
check "the document's limits (21 days, 0 to 365, 2000-01-01 to 2099-12-31, 1 to 50 characters) are the code's" limits_agree

# The routes table lists the route, with its answer; the paragraph that follows lists 404 and 405 examples for it.
check "the routes table lists GET /lots/next/<itemId> with its answer" \
  grep -q -F '| `GET /lots/next/<itemId>` |' "$DOC"
check "the routes table's answer is 200 with itemId, asOf, minDays and lot" \
  grep -q -F '| `200` `{"itemId", "asOf", "minDays", "lot"}` |' "$DOC"
check "the document says the route is never answered busy" \
  grep -q -F '`GET /lots/next/<itemId>` does not wait its turn and is never answered `busy`.' "$DOC"

# The example answer: the season's day-0 date, minDays 21, a daysLeft that follows from its dates, and the keys the text lists.
example() { awk '/^## / { sec = ($0 == "## The next good lot") } sec && /^```json$/ { on = 1; next } on && /^```$/ { exit } on' "$DOC"; }
example_agrees() {
  local ex zero asof exp left days
  ex=$(example)
  jq -e . >/dev/null <<<"$ex" || { echo "the example is not JSON"; return 1; }
  zero=$(jq -r .dayZero content/fixture-3day/season.json)
  asof=$(jq -r .asOf <<<"$ex")
  [ "$asof" = "$zero" ] || { echo "the example's asOf is not the day-0 date of fixture-3day"; return 1; }
  [ "$(jq -r .minDays <<<"$ex")" = 21 ] || { echo "the example's minDays is not 21"; return 1; }
  [ "$(jq -c '[keys[]] | sort' <<<"$ex")" = '["asOf","itemId","lot","minDays"]' ] || { echo "the example's keys differ from the text"; return 1; }
  [ "$(jq -c '.lot | [keys[]] | sort' <<<"$ex")" = '["daysLeft","expirationDate","productId","quantity","siteLocationId","uid"]' ] || { echo "the example lot's keys differ from the text"; return 1; }
  [ "$(jq -r .itemId <<<"$ex")" = "$(jq -r .lot.productId <<<"$ex")" ] || { echo "the example's item is not its lot's product"; return 1; }
  [ "$(jq -r '.lot.quantity | type' <<<"$ex")" = number ] || { echo "the example's quantity is not a number"; return 1; }
  exp=$(jq -r '.lot.expirationDate' <<<"$ex")
  [[ "$exp" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]] || { echo "the example's expiry is not ISO 8601 UTC with Z"; return 1; }
  # Whole days between two ISO dates, computed on epoch days in UTC (awk, no date(1) differences between BSD and GNU).
  days=$(awk -v a="$asof" -v b="${exp:0:10}" '
    function jd(s,   y, m, d) { y = substr(s, 1, 4) + 0; m = substr(s, 6, 2) + 0; d = substr(s, 9, 2) + 0
      if (m <= 2) { y--; m += 12 }
      return int(365.25 * (y + 4716)) + int(30.6001 * (m + 1)) + d }
    BEGIN { print jd(b) - jd(a) }')
  left=$(jq -r '.lot.daysLeft' <<<"$ex")
  [ "$left" = "$days" ] || { echo "the example's daysLeft is $left, its dates give $days"; return 1; }
  [ "$left" -gt 21 ] || { echo "the example's lot is not more than 21 days away"; return 1; }
}
check "the example answer is the day-0 date, 21 days, its keys, an ISO expiry and a daysLeft that follows" example_agrees

# The example is the exact answer that NextLot.cls asserts over HTTP at day 0 (its EXAMPLE parameter).
example_is_tested() {
  local doc want
  doc=$(example | jq -cS . 2>/dev/null)
  want=$(param "$TEST" EXAMPLE | jq -cS . 2>/dev/null)
  [ -n "$want" ] || { echo "NextLot.cls has no EXAMPLE parameter"; return 1; }
  [ "$doc" = "$want" ] || { echo "the example of the document is not the answer NextLot.cls asserts"; return 1; }
}
check "the example answer is the one NextLot.cls asserts over HTTP" example_is_tested

# The state's `result` bullet: its figure names, `today` aside, are the slots the board scene test asserts the result holds, and it says so without `today`.
result_bullet() { grep -F -- '- `result` is `null` until' "$DOC"; }
# bullet_slots: the names in backticks that follow "`figures` are" in the bullet, past its "without `today`" phrase (a `today` listed after it stays), one per line, sorted.
bullet_slots() { result_bullet | sed -n -E 's/.*`figures` are (.*)/\1/p' | sed -E 's/without `today`//' | grep -o -E '`[A-Za-z]+`' | tr -d '`' | sort; }
# asserted_slots: the slots BoardScene.cls asserts, one per line, sorted.
asserted_slots() { sed -n -E 's/.*AssertEquals\(tSlots, "([^"]+)", "the result.s figures are in order".*/\1/p' "$BOARD" | tr ',' '\n' | sort; }
result_slots_agree() {
  local doc test
  doc=$(bullet_slots)
  test=$(asserted_slots)
  [ -n "$doc" ] && [ -n "$test" ] || { echo "no slot was read from the bullet or from $BOARD"; return 1; }
  [ "$doc" = "$test" ] || { echo "the bullet's figure names differ from the slots $BOARD asserts"; return 1; }
}
check "the result bullet says its figures are the board's without today" \
  grep -q -F -- "\`figures\` are the board's figures without \`today\`:" <(result_bullet)
check "the asserted slots of the result hold no today" \
  test -n "$(asserted_slots)" -a -z "$(asserted_slots | grep -x today)"
check "the result bullet's figure names, today aside, are the slots BoardScene.cls asserts" result_slots_agree

# The seat (Story 4.2): the two error rows carry the words of Turn's parameters, and RefusalStatus gives their statuses.
CONFIG=src/OcuRush/Engine/Config.cls
NOTSEATEDTEXT=$(param "$TURN" NOTSEATEDTEXT)
QUEUEFULLTEXT=$(param "$TURN" QUEUEFULLTEXT)
check "the words of the two seat refusals were read from Turn" test -n "$NOTSEATEDTEXT" -a -n "$QUEUEFULLTEXT"
check "423 not-seated: the document, RefusalStatus and Turn's words" \
  docs_error 423 not-seated "without the seat's token" "$NOTSEATEDTEXT"
check "503 queue-full: the document, RefusalStatus, Turn's words and Config.QUEUECAP" \
  docs_error 503 queue-full "while $(numparam "$CONFIG" QUEUECAP) visitors wait" "$QUEUEFULLTEXT"
# route_answer <route> <answer>: the routes table's row of <route> holds <answer>.
route_answer() { grep -F -- "| \`$1\` |" "$DOC" | grep -q -F -- "$2"; }
check "the routes table's POST /seat row answers the token with the seat" \
  route_answer 'POST /seat' '`200` `{"token", "seat"}`'
check "the routes table's DELETE /seat row answers the seat" \
  route_answer 'DELETE /seat' '`200` `{"seat"}`'

# seat_section: the lines of the document's section "The seat"; numbers_agree reads its four numbers.
seat_section() { awk '/^## The seat$/ { on = 1; next } /^## / { on = 0 } on' "${1:-$DOC}"; }
numbers_agree() {
  local sec cap wait alone queue action notice passes
  sec=$(seat_section)
  [ -n "$sec" ] || { echo "the document has no section The seat"; return 1; }
  cap=$(sed -n -E 's/.*The queue holds at most ([0-9]+) visitors.*/\1/p' <<<"$sec")
  wait=$(sed -n -E 's/.*after ([0-9]+) minutes with no activity while someone waits.*/\1/p' <<<"$sec")
  alone=$(sed -n -E 's/.*otherwise after ([0-9]+) minutes with no activity.*/\1/p' <<<"$sec")
  queue=$(sed -n -E 's/.*A place in the queue ends after ([0-9]+) minutes with no request.*/\1/p' <<<"$sec")
  [ -n "$cap" ] && [ -n "$wait" ] && [ -n "$alone" ] && [ -n "$queue" ] || { echo "a number of The seat was not read: $cap/$wait/$alone/$queue"; return 1; }
  [ "$cap" = "$(numparam "$CONFIG" QUEUECAP)" ] || { echo "the queue cap is not Config.QUEUECAP"; return 1; }
  [ $((wait * 60)) = "$(numparam "$CONFIG" SEATIDLEWAITING)" ] || { echo "the waiting limit is not Config.SEATIDLEWAITING"; return 1; }
  [ $((alone * 60)) = "$(numparam "$CONFIG" SEATIDLEALONE)" ] || { echo "the alone limit is not Config.SEATIDLEALONE"; return 1; }
  [ $((queue * 60)) = "$(numparam "$CONFIG" QUEUEIDLE)" ] || { echo "the place's limit is not Config.QUEUEIDLE"; return 1; }
  action=$(sed -n -E 's/.*makes no game action for ([0-9]+) minutes is given a notice.*/\1/p' <<<"$sec")
  notice=$(sed -n -E 's/.*seat passes to the first visitor in the queue ([0-9]+) seconds later.*/\1/p' <<<"$sec")
  passes=$(sed -n -E 's/.*`\{"passesIn": ([0-9]+)\}`.*/\1/p' <<<"$sec")
  [ -n "$action" ] && [ -n "$notice" ] && [ -n "$passes" ] || { echo "a number of the idle rule was not read: $action/$notice/$passes"; return 1; }
  [ $((action * 60)) = "$(numparam "$CONFIG" SEATACTIONIDLE)" ] || { echo "the idle rule's 5 minutes are not Config.SEATACTIONIDLE"; return 1; }
  [ "$notice" = "$(numparam "$CONFIG" SEATNOTICE)" ] && [ "$passes" = "$notice" ] || { echo "the idle rule's 60 seconds are not Config.SEATNOTICE"; return 1; }
}
check "the document's 20, 3 minutes, 30 minutes and 2 minutes, and the idle rule's 5 minutes and 60 seconds, are Config's defaults" numbers_agree

# jsconst <file> <NAME>: the number of the top-level `const NAME = <n>;` of a page module.
jsconst() { sed -n -E "s/^const $2 = ([0-9]+);\$/\1/p" "$1"; }
# page_numbers_agree <doc> <main.js>: the seconds "The seat" gives for the page's heartbeat and for the queued page's read, in milliseconds,
# are HEARTBEAT and SLOW.
page_numbers_agree() {
  local sec beat poll
  sec=$(seat_section "$1")
  beat=$(sed -n -E 's/.*when ([0-9]+) seconds have passed since its last request.*/\1/p' <<<"$sec")
  poll=$(sed -n -E 's/.*waiting in the queue reads the state every ([0-9]+) seconds.*/\1/p' <<<"$sec")
  [ -n "$beat" ] && [ -n "$poll" ] || { echo "a number of the page's reads was not read from The seat: $beat/$poll"; return 1; }
  [ $((beat * 1000)) = "$(jsconst "$2" HEARTBEAT)" ] || { echo "the document's heartbeat is not HEARTBEAT"; return 1; }
  [ $((poll * 1000)) = "$(jsconst "$2" SLOW)" ] || { echo "the document's queued read is not SLOW"; return 1; }
}
# fails_with <text> <command...>: true when the command fails and its output holds <text>.
fails_with() {
  local want=$1 out
  shift
  out=$("$@" 2>&1) && return 1
  grep -q -F "$want" <<<"$out"
}
SCRATCH=$(mktemp -d) || exit 1
trap 'rm -rf "$SCRATCH"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
MAIN=web/js/main.js
sed -E 's/^const HEARTBEAT = [0-9]+;/const HEARTBEAT = 25000;/' "$MAIN" >"$SCRATCH/main-heartbeat.js"
sed -E 's/^const SLOW = [0-9]+;/const SLOW = 4000;/' "$MAIN" >"$SCRATCH/main-slow.js"
sed -E 's/when 30 seconds have passed since its last request/when 40 seconds have passed since its last request/' "$DOC" >"$SCRATCH/doc-heartbeat.md"
sed -E 's/waiting in the queue reads the state every 5 seconds/waiting in the queue reads the state every 6 seconds/' "$DOC" >"$SCRATCH/doc-slow.md"
sed -E 's/when 30 seconds have passed since its last request//' "$DOC" >"$SCRATCH/doc-missing.md"
check "the document's 30 seconds are HEARTBEAT and its 5 seconds are SLOW" page_numbers_agree "$DOC" "$MAIN"
check "a HEARTBEAT that is not the document's 30 seconds is found" fails_with "is not HEARTBEAT" page_numbers_agree "$DOC" "$SCRATCH/main-heartbeat.js"
check "a SLOW that is not the document's 5 seconds is found" fails_with "is not SLOW" page_numbers_agree "$DOC" "$SCRATCH/main-slow.js"
check "a document whose heartbeat is not HEARTBEAT is found" fails_with "is not HEARTBEAT" page_numbers_agree "$SCRATCH/doc-heartbeat.md" "$MAIN"
check "a document whose queued read is not SLOW is found" fails_with "is not SLOW" page_numbers_agree "$SCRATCH/doc-slow.md" "$MAIN"
check "a document that names no heartbeat is found" fails_with "was not read from The seat" page_numbers_agree "$SCRATCH/doc-missing.md" "$MAIN"

# retry_agrees <doc> <Seat.cls>: the seconds "The seat" gives for the wait before a failed handover is tried again are RETRYSECONDS.
SEAT=src/OcuRush/Engine/Seat.cls
retry_agrees() {
  local retry
  retry=$(sed -n -E 's/.*the handover is not tried again for ([0-9]+) seconds.*/\1/p' <<<"$(seat_section "$1")")
  [ -n "$retry" ] || { echo "the retry wait was not read from The seat"; return 1; }
  [ "$retry" = "$(numparam "$2" RETRYSECONDS)" ] || { echo "the document's retry wait is not RETRYSECONDS"; return 1; }
}
sed -E 's/^Parameter RETRYSECONDS = [0-9]+;/Parameter RETRYSECONDS = 20;/' "$SEAT" >"$SCRATCH/seat-retry.cls"
sed -E 's/the handover is not tried again for 30 seconds/the handover is not tried again for 40 seconds/' "$DOC" >"$SCRATCH/doc-retry.md"
sed -E 's/the handover is not tried again for 30 seconds//' "$DOC" >"$SCRATCH/doc-noretry.md"
check "the document's 30 seconds of a failed handover are RETRYSECONDS" retry_agrees "$DOC" "$SEAT"
check "a RETRYSECONDS that is not the document's 30 seconds is found" fails_with "is not RETRYSECONDS" retry_agrees "$DOC" "$SCRATCH/seat-retry.cls"
check "a document whose retry wait is not RETRYSECONDS is found" fails_with "is not RETRYSECONDS" retry_agrees "$SCRATCH/doc-retry.md" "$SEAT"
check "a document that names no retry wait is found" fails_with "was not read from The seat" retry_agrees "$SCRATCH/doc-noretry.md" "$SEAT"
check "the phase table lists queue, and the document no longer says it is not answered" \
  grep -q -F '| `queue` |' "$DOC"
check "the document does not say the queue phase is unanswered" \
  test -z "$(grep -F 'The phase `queue` is not answered yet.' "$DOC")"

finish
