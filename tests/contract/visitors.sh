#!/usr/bin/env bash
# Ten visitors on one stack, from ten source addresses (127.0.0.2 to 127.0.0.11), for at least <seconds> seconds, while the license units are
# sampled once a second (Story 4.2, AD-10). Run inside the stack's container (tests/contract/stack.js, stackShell, bash -s), where the web
# server answers on 127.0.0.1:52773. Visitor 1 takes the seat and plays day 1: the advance, option A of every ready scene, a read every
# 250 ms until the phase is outcome, then a read every second. Visitors 2 to 10 join, read the state every 5 seconds with their tokens and each
# tries one advance, which must be answered 423. One iris session samples $SYSTEM.License.LUConsumed() every second and reads LUMaxConsumed() and
# KeyLicenseUnits() at the end; it holds one unit itself, which the samples include. Nothing but counts is printed, and a token is held in a
# variable and a header only, never printed:
#   visitors: seated=<n> queued=<n> refused=<n> outcome=<0|1> reads=<n>
#   sampler: samples=<n> max=<n> peak=<n> keyunits=<n>
# Needs: bash, curl, sed, awk, mktemp and the iris command of the container.

set -u
BASE=${1:-http://127.0.0.1:52773}
TOTAL=${2:-60}
API=$BASE/ocurush/api
WORK=$(mktemp -d)
DEADLINE=$((SECONDS + TOTAL))

# call <n> <method> <path> <token> [json]: the request of visitor <n>, sent from 127.0.0.<n+1>; prints the HTTP status, the body goes to $WORK/body.<n>.
call() {
  local n=$1 method=$2 path=$3 tok=$4 data=${5:-}
  local args=(-s -o "$WORK/body.$n" -w '%{http_code}' --max-time 30 --interface "127.0.0.$((n + 1))" -X "$method")
  [ -n "$tok" ] && args+=(-H "X-OcuRush-Seat: $tok")
  [ -n "$data" ] && args+=(-H 'Content-Type: application/json' -d "$data")
  curl "${args[@]}" "$API$path" || true
}

# The status and the token of the answer to a join, from $WORK/body.<n>.
seat_status() { sed -n 's/.*"seat":{"status":"\([a-z]*\)".*/\1/p' "$WORK/body.$1"; }
seat_token() { sed -n 's/.*"token":"\([A-Za-z0-9_-]*\)".*/\1/p' "$WORK/body.$1"; }
phase_of() { sed -n 's/.*"game":{[^}]*"phase":"\([A-Za-z]*\)".*/\1/p' "$WORK/body.$1"; }

# ready_options <n>: one line "<scene id> <option A id>" for each ready scene of the state in $WORK/body.<n>.
ready_options() {
  sed 's/{"id":"OCR-/\
{"id":"OCR-/g' "$WORK/body.$1" | sed -n -E '/^\{"id":"OCR-/{
    /"kind":"[a-z]*","status":"ready"/!d
    s/^\{"id":"([^"]+)".*"id":"([^"]+)","letter":"A".*$/\1 \2/p
  }'
}

# sample: one iris session that resets the instance's recorded peak (so that the peak is of this run alone), reads the license units every second until the
# deadline and then the peak and the key's units.
sample() {
  {
    echo 'Set tPrevious = $SYSTEM.License.LUMaxConsumedReset()'
    while [ "$SECONDS" -lt "$DEADLINE" ]; do
      echo 'Write "LU ",$SYSTEM.License.LUConsumed(),!'
      sleep 1
    done
    echo 'Write "PEAK ",$SYSTEM.License.LUMaxConsumed(),! Write "KEY ",$SYSTEM.License.KeyLicenseUnits(),!'
    echo 'Halt'
  } | iris session IRIS -U SC 2>/dev/null | awk '
    /LU [0-9]+$/ { n++; v = $NF + 0; if (v > max) max = v }
    /PEAK [0-9]+$/ { peak = $NF + 0 }
    /KEY [0-9]+$/ { key = $NF + 0 }
    END { printf "sampler: samples=%d max=%d peak=%d keyunits=%d\n", n, max, peak, key }'
}

# player <n> <token>: visitor 1 plays day 1 and then keeps the seat with a read every second. Writes its counts to $WORK/result.<n>.
player() {
  local n=$1 tok=$2 reads=0 outcome=0 chosen=' ' code phase ready scene option
  code=$(call "$n" POST /day/advance "$tok")
  while [ "$SECONDS" -lt "$DEADLINE" ]; do
    code=$(call "$n" GET /state "$tok")
    reads=$((reads + 1))
    phase=$(phase_of "$n")
    if [ "$phase" = scenes ]; then
      ready=$(ready_options "$n")
      while read -r scene option; do
        [ -n "$scene" ] || continue
        case "$chosen" in *" $scene "*) continue ;; esac
        code=$(call "$n" POST "/scenes/$scene/choice" "$tok" "{\"option\":\"$option\"}")
        [ "$code" = 202 ] && chosen="$chosen$scene "
      done <<<"$ready"
    fi
    if [ "$phase" = outcome ] || [ "$phase" = seasonEnd ]; then outcome=1; fi
    if [ "$outcome" = 1 ]; then sleep 1; else sleep 0.25; fi
  done
  printf 'reads=%d outcome=%d\n' "$reads" "$outcome" >"$WORK/result.$n"
}

# waiter <n> <token>: a queued visitor reads every 5 seconds and tries one advance. Writes its counts to $WORK/result.<n>.
waiter() {
  local n=$1 tok=$2 reads=0 refused=0 queued=0 code
  code=$(call "$n" POST /day/advance "$tok")
  [ "$code" = 423 ] && refused=1
  while [ "$SECONDS" -lt "$DEADLINE" ]; do
    code=$(call "$n" GET /state "$tok")
    reads=$((reads + 1))
    [ "$(seat_status "$n")" = queued ] && queued=1 || queued=0
    sleep 5
  done
  printf 'reads=%d refused=%d queued=%d\n' "$reads" "$refused" "$queued" >"$WORK/result.$n"
}

sample >"$WORK/sampler" &
SAMPLER=$!

code=$(call 1 POST /seat "")
tok1=$(seat_token 1)
if [ "$code" != 200 ] || [ "$(seat_status 1)" != seated ] || [ -z "$tok1" ]; then
  echo "visitors: the first join was not answered with the seat (status $code)"
  wait "$SAMPLER"
  exit 1
fi
player 1 "$tok1" &
PIDS=($!)
for n in 2 3 4 5 6 7 8 9 10; do
  code=$(call "$n" POST /seat "")
  tok=$(seat_token "$n")
  if [ "$code" != 200 ] || [ "$(seat_status "$n")" != queued ] || [ -z "$tok" ]; then
    echo "visitors: the join of visitor $n was not answered with a place (status $code)"
    continue
  fi
  waiter "$n" "$tok" &
  PIDS+=($!)
done
wait "${PIDS[@]}" "$SAMPLER"

seated=0 queued=0 refused=0 outcome=0 reads=0
for f in "$WORK"/result.*; do
  [ -f "$f" ] || continue
  line=$(cat "$f")
  r=$(sed -n 's/.*reads=\([0-9]*\).*/\1/p' <<<"$line")
  reads=$((reads + ${r:-0}))
  case "$line" in
    *outcome=*) seated=$((seated + 1)); o=$(sed -n 's/.*outcome=\([0-9]\).*/\1/p' <<<"$line"); outcome=${o:-0} ;;
    *) q=$(sed -n 's/.*queued=\([0-9]\).*/\1/p' <<<"$line"); f2=$(sed -n 's/.*refused=\([0-9]\).*/\1/p' <<<"$line")
       queued=$((queued + ${q:-0})); refused=$((refused + ${f2:-0})) ;;
  esac
done
printf 'visitors: seated=%d queued=%d refused=%d outcome=%d reads=%d\n' "$seated" "$queued" "$refused" "$outcome" "$reads"
cat "$WORK/sampler"
