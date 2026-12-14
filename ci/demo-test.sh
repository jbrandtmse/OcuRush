#!/usr/bin/env bash
# The demo-profile suite (AD-18, AD-12): builds the demo profile as project ocr-<OCR_STORY_KEY|gate>-demo (ci/stack.sh with OCR_STACK_PROFILE=demo, which also applies
# docker-compose.demo.yml) and checks, in order:
#   1. the images (DW-46): a build with the profile test keeps the test folder in its source stage, one with local does not, and a build with the profile prod fails
#      with the installer's words before any iris session; the demo image holds no src/OcuRush/Test folder, no OcuRush.Test class and no /ocurush-test-probe;
#   2. the sealed image (DW-40): the password the running container's service user signs in with occurs in no file of a fresh container of the image whose instance
#      was never started, searched as root (only a count is printed; the password, read through OcuRush.Product.ServiceUser.StoredPassword, goes through a pipe and is never
#      shown or written to a file, and a read that gives no password fails the check); the service password is otherwise compared by its digest only;
#   3. the instance: the demo's journal days (1), the stored profile and teaser link, the container's reserved port 53274 (DW-193), the health keys, ci/health-check.sh;
#   4. a restart (AC1), twice: a player seated on day 2 and a visitor queued; after `docker restart`, and then after a stop and start of the production, the health says
#      ready with the seat free and nobody queued, the old token reads none, the service password's digest changed and the gateway signs in, the next visitor is seated at
#      day 0 of a higher run at the starting fingerprint;
#   5. the weather (AC2): live mode with an address that cannot be reached names its fallback code in the day's reading while health still says live, and a forecast
#      claimed long ago with no outcome gives the code forecast-expired and a new fetch;
#   6. the engine log (AC3): a log at its cap with a marker, old rows and a production restart: the old rows and the marker are gone, health says logFull false;
#   7. the idle rule (AC11) with the config lowered: the holder is given the notice, the waiter is seated after the pass, and the config is put back; and a stored
#      queueIdleSeconds out of range (DW-274): two GET /state on the direct port answer 200 and leave exactly one config-default-used row in the engine log, which
#      shows the row and its marker are written under the API's own roles;
#   8. the teaser (AC12) in the queue view;
#   9. the public read cap and the player (AC9): a flood of GET /lots/next past a cap of 50 writes at most 50 call-log rows and one call-log-full row, and a click during
#      the flood is applied within 1 s;
#  10. the proxy sample (AC5, AC9, AC10): nginx 1.28.0 in the container's network namespace with deploy/nginx-ocurush.conf and a self-signed certificate made here:
#      TLS answers, /ocurush/ passes, /ocurush and / answer 301, the paths the product serves answer 404, lots/next answers 429 past the limit and each address has its own,
#      the same for DELETE /ocurush/api/seat (in any letter case) and for POST /ocurush/api/seat from one address, GET /ocurush/api/state is limited per address by the
#      API zone (DW-276: a flood from 127.0.0.4 gets its burst answered 200 and then 429 and no other code, also with the api segment in capitals; a seated player on
#      127.0.0.5 chooses an option and reads the state every 250 ms through the proxy during that flood, which is shown refusing 127.0.0.4 before the click and still
#      running after the last read, and every answer is 200 and the decision is applied within 1 s; 10 reads from an address whose
#      /seat and lots budgets are spent give no 429, so a request is counted in one zone), and the page, its script, its icon and a missing file under
#      /ocurush/ carry the Content-Security-Policy header default-src 'self'.
# The production is stopped and started through OcuRush.Product.Production.RestartProduction; the script calls no Ens or Security class itself.
# Prints elapsed=<seconds>. The stack, the proxy and the images made here are removed on exit, also on failure. Fails on any miss.
# OCR_STORY_KEY: the story key of the stack's name (default gate). OCR_DEMO_LIMIT: seconds the whole run may take (default 1800).
# Needs: docker with the compose plugin, curl, jq, openssl, perl, bash.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
STACK="$REPO/ci/stack.sh"
KEY=${OCR_STORY_KEY:-gate}
NAME=ocr-$KEY-demo
PROXY=$NAME-proxy
FRESH=$NAME-fresh
NGINX=nginx:1.28.0-alpine@sha256:30f1c0d78e0ad60901648be663a710bdadf19e4c10ac6782c235200619158284
SRC_TEST=ocr-$KEY-demo-src-test
SRC_LOCAL=ocr-$KEY-demo-src-local
BAD=ocr-$KEY-demo-bad
LIMIT=${OCR_DEMO_LIMIT:-1800}
CID=
PORT=
SCRATCH=
START=$(date +%s)

cleanup() {
  local rc=$? left label="label=com.docker.compose.project=$NAME"
  trap - EXIT INT TERM
  docker rm -f "$PROXY" "$FRESH" >/dev/null 2>&1
  docker image rm "$SRC_TEST" "$SRC_LOCAL" "$BAD" >/dev/null 2>&1
  bash "$STACK" down "$NAME" >&2 || rc=1
  left=$(docker ps -a -q --filter "$label"
    docker ps -a -q --filter "name=$PROXY"
    docker ps -a -q --filter "name=$FRESH"
    docker network ls -q --filter "$label"
    docker volume ls -q --filter "$label"
    docker image ls -q "$NAME-iris")
  if [ -n "$left" ]; then
    echo "demo-test: $NAME left a container, network, volume or image behind" >&2
    rc=1
  fi
  [ -n "$SCRATCH" ] && rm -rf "$SCRATCH"
  exit "$rc"
}

fail() {
  echo "demo-test: $*" >&2
  exit 1
}

ok() { echo "ok: $*"; }

command -v jq >/dev/null || fail "jq is required"
command -v curl >/dev/null || fail "curl is required"
command -v openssl >/dev/null || fail "openssl is required"
command -v perl >/dev/null || fail "perl is required"

count=$(bash "$STACK" names | grep -c . || true)
if [ "$count" -ge 2 ]; then
  echo "demo-test: the limit is 2 ocr-* projects at once and $count exist:" >&2
  bash "$STACK" names >&2
  exit 1
fi
if bash "$STACK" names | grep -qx "$NAME"; then
  fail "project $NAME exists; remove it first (ci/stack.sh down $NAME)"
fi

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
SCRATCH=$(mktemp -d) || fail "cannot make a scratch folder"

now() { perl -MTime::HiRes=time -e 'printf "%.3f\n", time'; }
elapsed_since() { perl -e 'printf "%.3f\n", $ARGV[1] - $ARGV[0]' "$1" "$(now)"; }
within() { perl -e 'exit !($ARGV[0] <= $ARGV[1])' "$1" "$2"; }

# --- 1. The images -------------------------------------------------------------------------------------------------------------------------------------------
PIN=$(sed -n 's/^FROM \([^ ]*\).*/\1/p' "$REPO/Dockerfile" | head -1)
docker image inspect "$PIN" >/dev/null 2>&1 || docker pull -q "$PIN" >/dev/null || fail "cannot pull the base image $PIN"
docker image inspect "$NGINX" >/dev/null 2>&1 || docker pull -q "$NGINX" >/dev/null || fail "cannot pull $NGINX"

docker build -q --target source --build-arg PROFILE=test -t "$SRC_TEST" "$REPO" >/dev/null || fail "the source stage of the test profile did not build"
docker build -q --target source --build-arg PROFILE=local -t "$SRC_LOCAL" "$REPO" >/dev/null || fail "the source stage of the local profile did not build"
TESTONLY=$(sed -n 's/^Parameter TESTONLY = "\([^"]*\)";.*/\1/p' "$REPO/src/OcuRush/Install/Installer.cls")
[ -n "$TESTONLY" ] || fail "cannot read TESTONLY from Installer.cls"
docker run --rm --entrypoint test "$SRC_TEST" -d "/opt/ocurush/src/OcuRush/$TESTONLY" || fail "the test profile's source stage lacks the test folder"
if docker run --rm --entrypoint test "$SRC_LOCAL" -d "/opt/ocurush/src/OcuRush/$TESTONLY"; then
  fail "the local profile's source stage holds the test folder"
fi
ok "the source stage keeps the test folder for the profile test and removes it for local"
bad_out=$(docker build --build-arg PROFILE=prod -t "$BAD" "$REPO" 2>&1) && fail "a build with PROFILE=prod passed"
printf '%s\n' "$bad_out" | grep -qF "OcuRush install: PROFILE must be local, demo or test, not 'prod'." || fail "a build with PROFILE=prod did not print the installer's words"
printf '%s\n' "$bad_out" | grep -qE '^(#[0-9]+ [0-9.]+ )?(OcuRush install, profile|Install: profile)' && fail "a build with PROFILE=prod got as far as an iris session"
ok "a build with PROFILE=prod fails before iris session with: OcuRush install: PROFILE must be local, demo or test, not 'prod'."

# --- the demo stack --------------------------------------------------------------------------------------------------------------------------------------------
OCR_STACK_PROFILE=demo bash "$STACK" up "$KEY" demo >"$SCRATCH/up.log" 2>&1 || { tail -20 "$SCRATCH/up.log" >&2; fail "the demo stack did not come up"; }
CID=$(docker ps -q --filter "label=com.docker.compose.project=$NAME" --filter "label=com.docker.compose.service=iris")
[ -n "$CID" ] || fail "no iris container in $NAME"
IMAGE=$NAME-iris
read_port() { PORT=$(docker port "$CID" 52773/tcp | head -1 | sed 's/.*://'); [[ $PORT =~ ^[0-9]+$ ]] || fail "cannot read the web port of $NAME"; BASE=http://127.0.0.1:$PORT/ocurush/api; }
read_port
session() { docker exec -i -u irisowner "$CID" iris session IRIS -U SC; }
# sx <ObjectScript lines...>: runs them in SC and prints the lines they write that start with "r:" (the prefix removed).
sx() { { printf '%s\n' "$@"; echo 'Halt'; } | session 2>&1 | tr -d '\r' | sed -n 's/^r://p'; }
sx_sys() { { printf '%s\n' "$@"; echo 'Halt'; } | docker exec -i -u irisowner "$CID" iris session IRIS -U %SYS 2>&1 | tr -d '\r' | sed -n 's/^r://p'; }
api() { curl -s --max-time 120 "$@"; }
health() { api "$BASE/health"; }

wait_ready() { # wait_ready <seconds>: polls health until ready is true
  local i body
  for i in $(seq 1 "$1"); do
    body=$(curl -s --max-time 5 "$BASE/health" 2>/dev/null) && [ "$(printf '%s' "$body" | jq -r '.ready' 2>/dev/null)" = true ] && return 0
    sleep 1
  done
  return 1
}
wait_ready 120 || fail "health did not say ready on the fresh stack"

# The image holds no test code.
reads=$(sx 'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM %Dictionary.ClassDefinition WHERE Name %STARTSWITH ?","OcuRush.Test.") Do rs.%Next() Write "r:test-classes=",rs.%GetData(1),!' \
  'Write "r:test-folder=",##class(%File).DirectoryExists(##class(OcuRush.Engine.Config).Root()_"src/OcuRush/'"$TESTONLY"'"),!' \
  'Set $NAMESPACE="%SYS" Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM Security.Applications WHERE Name = ?","/ocurush-test-probe") Do rs.%Next() Write "r:probe-apps=",rs.%GetData(1),!')
[ "$reads" = "$(printf 'test-classes=0\ntest-folder=0\nprobe-apps=0')" ] || fail "the demo image holds test code: $(printf '%s' "$reads" | tr '\n' ' ')"
if docker exec "$CID" sh -c 'find /opt/ocurush /usr/irissys/mgr/ocurush -path "*/OcuRush/'"$TESTONLY"'*" -o -name "*test-probe*" 2>/dev/null | grep -q .'; then
  fail "a test folder or a test-probe file is in the demo image"
fi
ok "the demo image holds no test folder, no OcuRush.Test class and no /ocurush-test-probe"

# --- 2. The sealed image ---------------------------------------------------------------------------------------------------------------------------------------
docker run -d --name "$FRESH" --entrypoint sleep "$IMAGE" 3600 >/dev/null || fail "cannot start a fresh container of the demo image"
hits=$(printf '%s\n' 'Write "r:",##class(OcuRush.Product.ServiceUser).StoredPassword(),!' 'Halt' \
  | docker exec -i -u irisowner "$CID" iris session IRIS -U SC 2>/dev/null | tr -d '\r' | sed -n 's/^r://p' \
  | docker exec -i -u 0 "$FRESH" sh -c 'p=$(cat); if [ -z "$p" ]; then echo no-password-read; else printf "%s\n" "$p" | grep -rlaF -f - /usr/irissys/mgr /opt/ocurush /home/irisowner 2>/dev/null | wc -l; fi' | tr -d ' ')
[ "$hits" = 0 ] || fail "$hits file(s) of the demo image hold the running container's service password (expected 0)"
control=$(printf '%s\n' 'Write "r:",##class(OcuRush.Product.ServiceUser).StoredPassword(),!' 'Halt' \
  | docker exec -i -u irisowner "$CID" iris session IRIS -U SC 2>/dev/null | tr -d '\r' | sed -n 's/^r://p' \
  | docker exec -i -u irisowner "$CID" sh -c 'grep -rlaF -f - /usr/irissys/mgr 2>/dev/null | wc -l' | tr -d ' ')
[ "${control:-0}" -ge 1 ] || fail "control: the search finds the running password in no file of the running container's manager folder, so it cannot show the image holds none"
docker rm -f "$FRESH" >/dev/null 2>&1
ok "the sealed image: the running password occurs in 0 files of a fresh container of the image (control: in $control file(s) of the running one's manager folder)"

# --- 3. The instance -------------------------------------------------------------------------------------------------------------------------------------------
days=$(sx_sys 'Do ##class(Config.Journal).Get(.p) Write "r:",p("DaysBeforePurge"),!')
[ "$days" = 1 ] || fail "Config.Journal DaysBeforePurge reads '$days'; expected 1 for the demo"
ok "Config.Journal DaysBeforePurge is 1"
cfg=$(sx 'Write "r:",##class(OcuRush.Engine.Config).Profile(),"|",##class(OcuRush.Engine.Config).TeaserLink(),"|",##class(OcuRush.Engine.Config).DashboardLink(),"|",##class(OcuRush.Engine.Config).LogKeptDays(),"|",##class(OcuRush.Engine.Config).PublicCallCap(),!')
[ "$cfg" = 'demo|https://www.youtube.com/watch?v=Ejkxns9Mv6c||3|1000' ] || fail "the demo's config reads '$cfg'"
ok "the demo's config: profile demo, the teaser link, no dashboard link, log kept 3 days, public call cap 1000"
ports=$(docker exec "$CID" cat /proc/sys/net/ipv4/ip_local_reserved_ports | tr -d '\r')
[ "$ports" = 53274 ] || fail "ip_local_reserved_ports reads '$ports'; expected 53274 (DW-193)"
ok "the container reserves port 53274 (DW-193)"
restart_policy=$(docker inspect -f '{{.HostConfig.RestartPolicy.Name}}' "$CID")
[ "$restart_policy" = unless-stopped ] || fail "the restart policy reads '$restart_policy'; expected unless-stopped"
ok "the container's restart policy is unless-stopped (the override)"
body=$(health)
printf '%s' "$body" | jq -e '(keys_unsorted == ["status","version","ready","weatherMode","seat","queue","logFull"]) and .status == "ok" and .ready == true and .seat == "free" and .queue == 0 and .logFull == false and (.weatherMode == "live" or .weatherMode == "recorded")' >/dev/null || fail "GET /health answered '$body'"
bash "$REPO/ci/health-check.sh" "http://127.0.0.1:$PORT" >/dev/null || fail "ci/health-check.sh failed"
ok "GET /health: $body; ci/health-check.sh passes"

# --- helpers for the game ----------------------------------------------------------------------------------------------------------------------------------------
join() { api -X POST "$BASE/seat"; }
state() { api -H "X-OcuRush-Seat: $1" "$BASE/state"; }
# play_day <token>: advances one day, chooses the first option of every ready scene and waits until every scene is applied (phase outcome).
play_day() {
  local t=$1 i s phase ids id opt code
  code=$(api -o "$SCRATCH/adv.json" -w '%{http_code}' -X POST -H "X-OcuRush-Seat: $t" "$BASE/day/advance")
  [ "$code" = 200 ] || fail "POST /day/advance answered $code: $(cat "$SCRATCH/adv.json")"
  for i in $(seq 1 120); do
    s=$(state "$t")
    phase=$(printf '%s' "$s" | jq -r '.game.phase')
    [ "$phase" = scenes ] && break
    [ "$phase" = outcome ] && return 0
    sleep 0.5
  done
  [ "$phase" = scenes ] || fail "the day did not reach its scenes (phase $phase)"
  ids=$(printf '%s' "$s" | jq -r '.scenes[] | select(.status == "ready") | "\(.id) \(.options[0].id)"')
  while read -r id opt; do
    [ -n "$id" ] || continue
    code=$(api -o /dev/null -w '%{http_code}' -X POST -H "X-OcuRush-Seat: $t" -H "Content-Type: application/json" -d "{\"option\":\"$opt\"}" "$BASE/scenes/$id/choice")
    [ "$code" = 202 ] || fail "the choice $opt of $id was answered $code"
  done <<<"$ids"
  for i in $(seq 1 240); do
    phase=$(state "$t" | jq -r '.game.phase')
    [ "$phase" = outcome ] && return 0
    sleep 0.5
  done
  fail "the day did not reach its outcome (phase $phase)"
}
digest() { sx 'Write "r:",##class(OcuRush.Product.ServiceUser).ServiceUserState().passwordDigest,!'; }
run_number() { sx 'Write "r:",##class(OcuRush.Engine.Reset).Run(),!'; }
at_start() { sx 'Do ##class(OcuRush.Engine.Snapshot).Fingerprint(.f) Write "r:",(f.%ToJSON()=##class(OcuRush.Engine.Snapshot).Starting().%ToJSON()),!'; }
gateway_ok() { sx 'Set sc=##class(OcuRush.Product.Gateway).Rest("GET","/api/SC/scmodel/v1/objects",,.r) Write "r:",$Select(sc:"ok",1:"error"),!'; }

# restart_case <label> <container|production>: seats a player on day 2 with a visitor queued, restarts, and checks what a restart does.
restart_case() {
  local label=$1 how=$2 a b before_run before_digest after_digest body c
  sx 'Do ##class(OcuRush.Engine.Seat).Clear()' >/dev/null
  a=$(join | jq -r '.token')
  [ -n "$a" ] && [ "$a" != null ] || fail "$label: the first visitor got no token"
  play_day "$a"
  play_day "$a"
  [ "$(state "$a" | jq -r '.game.day')" = 2 ] || fail "$label: the game is not at day 2"
  b=$(join | jq -r '.token')
  [ "$(state "$b" | jq -r '"\(.seat.status) \(.seat.position)"')" = "queued 1" ] || fail "$label: the second visitor is not queued first"
  body=$(health)
  [ "$(printf '%s' "$body" | jq -r '"\(.seat) \(.queue)"')" = "taken 1" ] || fail "$label: health before the restart says '$body'; expected the seat taken and one place waiting"
  before_run=$(run_number)
  before_digest=$(digest)
  if [ "$how" = container ]; then
    docker restart "$CID" >/dev/null || fail "$label: docker restart failed"
    for c in $(seq 1 120); do
      [ "$(docker inspect -f '{{.State.Health.Status}}' "$CID" 2>/dev/null)" = healthy ] && break
      sleep 2
    done
    [ "$(docker inspect -f '{{.State.Health.Status}}' "$CID")" = healthy ] || fail "$label: the container did not become healthy again"
    read_port
  else
    [ "$(sx 'Set sc=##class(OcuRush.Product.Production).RestartProduction() Write "r:",+sc,!')" = 1 ] || fail "$label: the production did not stop and start again"
  fi
  wait_ready 120 || fail "$label: health did not say ready after the restart"
  body=$(health)
  [ "$(printf '%s' "$body" | jq -r '"\(.ready) \(.seat) \(.queue)"')" = "true free 0" ] || fail "$label: health after the restart says '$body'"
  [ "$(state "$a" | jq -r '.seat.status')" = none ] || fail "$label: the old token's seat is not none"
  after_digest=$(digest)
  [ -n "$after_digest" ] && [ "$after_digest" != "$before_digest" ] || fail "$label: the service password's digest did not change"
  [ "$(gateway_ok)" = ok ] || fail "$label: the gateway does not sign in"
  c=$(join | jq -r '.token')
  [ "$(state "$c" | jq -r '"\(.seat.status) \(.game.day) \(.game.phase)"')" = "seated 0 dayStart" ] || fail "$label: the next visitor is not seated at day 0"
  [ "$(run_number)" -gt "$before_run" ] || fail "$label: the run number did not go up (was $before_run)"
  [ "$(at_start)" = 1 ] || fail "$label: the world is not at the starting fingerprint"
  ok "$label: after the restart health is ready with the seat free and nobody queued, the old token reads none, the password digest changed, the gateway signs in, and the next visitor is seated at day 0 of run $(run_number) at the starting fingerprint"
}
restart_case "docker restart" container
restart_case "production stop and start" production

# --- 5. The weather -------------------------------------------------------------------------------------------------------------------------------------------
point=$(sx 'Write "r:",##class(OcuRush.Engine.Config).WeatherPoint(),!')
sx 'Do ##class(OcuRush.Engine.Config).SetWeather("live","http://127.0.0.1:9/forecast/hourly","'"${point:-40.2641,-76.7954}"'")' >/dev/null
sx 'Do ##class(OcuRush.Engine.Seat).Clear()' >/dev/null
t=$(join | jq -r '.token')
api -o /dev/null -X POST -H "X-OcuRush-Seat: $t" "$BASE/game"
for i in $(seq 1 40); do
  n=$(sx 'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM OcuRush_Store.WeatherCall WHERE Kind = ? AND Outcome = ?","forecast","failed") Do rs.%Next() Write "r:",rs.%GetData(1),!')
  [ "$n" -ge 1 ] && break
  sleep 0.5
done
[ "$n" -ge 1 ] || fail "the forecast fetch of the new game did not end as failed"
play_day "$t"
fb=$(state "$t" | jq -r '.weather | "\(.mode)|\(.fallback)"')
case $fb in *"|null" | *"|") fail "the day's reading names no fallback code ($fb)" ;; esac
[ "$(health | jq -r '.weatherMode')" = live ] || fail "health says the weather mode is not live after a fallback"
ok "live weather with an address that cannot be reached: the day's reading names its fallback ($fb) and health still says live"
# A forecast claimed long ago with no outcome: the next day's reading is forecast-expired and a new fetch is armed.
sx 'Set rs=##class(%SQL.Statement).%ExecDirect(,"UPDATE OcuRush_Store.WeatherCall SET Outcome = NULL, Sent = 1, Series = NULL, ArmedAt = ? WHERE Kind = ?","2000-01-01T00:00:00.000Z","forecast")' >/dev/null
play_day "$t"
fb=$(state "$t" | jq -r '.weather | "\(.mode)|\(.fallback)"')
case $fb in *"|forecast-expired") ;; *) fail "the day after a stuck forecast claim reads '$fb'; expected the code forecast-expired" ;; esac
armed=$(sx 'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM OcuRush_Store.WeatherCall WHERE Kind = ? AND ArmedAt > ?","forecast","2000-01-02T00:00:00.000Z") Do rs.%Next() Write "r:",rs.%GetData(1),!')
[ "$armed" -ge 1 ] || fail "no forecast fetch was armed after the stuck claim (rows armed after 2000: $armed)"
ok "a forecast claimed long ago with no outcome: the next reading is forecast-expired and a new fetch is armed"
sx 'Do ##class(OcuRush.Engine.Config).SetWeather("recorded")' >/dev/null

# --- 6. The engine log -----------------------------------------------------------------------------------------------------------------------------------------
sx 'Kill ^OcuRush.Engine.LogD,^OcuRush.Engine.LogI' \
  'Set st=##class(%SQL.Statement).%New() Set sc=st.%Prepare("INSERT INTO OcuRush_Engine.Log (LoggedAt, Kind, Code, Source, Run, Day, Subject, Text) VALUES (?, ?, ?, ?, 0, 0, ?, ?)")' \
  'For i=1:1:##class(OcuRush.Engine.Log).#ROWMAX { Set r=st.%Execute("2000-01-01T00:00:00.000Z","refusal","filler","demo-test","","a row that fills the log") Quit:r.%SQLCODE<0 }' \
  'Do ##class(OcuRush.Engine.Log).Failure("demo-test","after-the-cap","The first entry kept out.")' >/dev/null
[ "$(health | jq -r '.logFull')" = true ] || fail "health does not say logFull true with the log at its cap"
sx 'Do ##class(OcuRush.Engine.Seat).Clear()' >/dev/null
[ "$(sx 'Set sc=##class(OcuRush.Product.Production).RestartProduction() Write "r:",+sc,!')" = 1 ] || fail "the production did not stop and start again for the log's purge"
wait_ready 120 || fail "health did not say ready after the restart that purges the log"
[ "$(health | jq -r '.logFull')" = false ] || fail "health still says logFull true after the start duty purged the log"
rows=$(sx 'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*), SUM(CASE WHEN Code = ? THEN 1 ELSE 0 END) FROM OcuRush_Engine.Log","restart") Do rs.%Next() Write "r:",rs.%GetData(1),"|",rs.%GetData(2),!')
[ "$rows" = "1|1" ] || fail "the engine log holds '$rows' (rows|restart rows) after the purge; expected 1|1"
ok "a log at its cap with old rows and a marker: the start duty purged the old rows and the marker, health says logFull false and the restart row was written"

# --- 7. The idle rule ------------------------------------------------------------------------------------------------------------------------------------------
sx 'Do ##class(OcuRush.Engine.Config).Put("seatActionIdleSeconds",4)' 'Do ##class(OcuRush.Engine.Config).Put("seatNoticeSeconds",3)' >/dev/null
a=$(join | jq -r '.token')
b=$(join | jq -r '.token')
sleep 5
n=$(state "$a" | jq -r '.seat.idleNotice.passesIn')
[ "$n" = 3 ] || { sx 'Do ##class(OcuRush.Engine.Config).Put("seatActionIdleSeconds",300)' 'Do ##class(OcuRush.Engine.Config).Put("seatNoticeSeconds",60)' >/dev/null; fail "the holder's read after the idle time carries passesIn '$n'; expected 3"; }
sleep 1
[ "$(state "$a" | jq -r '.seat.idleNotice.passesIn')" -le 2 ] || fail "the notice did not count down in a second"
sleep 4
r=$(state "$b" | jq -r '"\(.seat.status) \(.game.day)"')
sx 'Do ##class(OcuRush.Engine.Config).Put("seatActionIdleSeconds",300)' 'Do ##class(OcuRush.Engine.Config).Put("seatNoticeSeconds",60)' >/dev/null
[ "$r" = "seated 0" ] || fail "the waiter reads '$r' after the pass; expected seated 0"
[ "$(state "$a" | jq -r '.seat.status')" = none ] || fail "the holder still has the seat after the pass"
ok "the idle rule (4 s and 3 s here): the holder was given the notice with 3 seconds and the waiter was seated at day 0 after the pass; the config is put back"
# DW-274 through real requests: a stored value out of range is read as its default and logged once, however many requests read it.
sx 'Do ##class(OcuRush.Engine.Config).Put("queueIdleSeconds","x")' >/dev/null
c1=$(api -o "$SCRATCH/cfg1.json" -w '%{http_code}' "$BASE/state")
c2=$(api -o "$SCRATCH/cfg2.json" -w '%{http_code}' "$BASE/state")
fb=$(sx 'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*), SUM(CASE WHEN Subject = ? THEN 1 ELSE 0 END) FROM OcuRush_Engine.Log WHERE Code = ?","queueIdleSeconds","config-default-used") Do rs.%Next() Write "r:",rs.%GetData(1),"|",rs.%GetData(2),!')
sx 'Do ##class(OcuRush.Engine.Config).Put("queueIdleSeconds",120)' >/dev/null
[ "$c1 $c2" = "200 200" ] || fail "two GET /state with queueIdleSeconds stored as x answered '$c1 $c2'; expected 200 200"
if grep -q 'config-default-used' "$SCRATCH/cfg1.json" "$SCRATCH/cfg2.json"; then fail "a GET /state reply carries the config fallback row"; fi
[ "$fb" = "1|1" ] || fail "the engine log holds '$fb' (config-default-used rows|rows for queueIdleSeconds) after two reads of a bad queueIdleSeconds; expected 1|1"
ok "a stored queueIdleSeconds of x, read by two GET /state: both answer 200 and the engine log holds one config-default-used row for queueIdleSeconds, which neither reply carries; 120 is put back"

# --- 8. The teaser ---------------------------------------------------------------------------------------------------------------------------------------------
c=$(join | jq -r '.token')
tz=$(state "$c" | jq -r '"\(.seat.status)|\(.teaser)"')
[ "$tz" = 'queued|https://www.youtube.com/watch?v=Ejkxns9Mv6c' ] || fail "the queue view reads '$tz'; expected queued and the teaser link"
ok "the queue view carries the teaser link"

# --- 9. The public read cap and the player ---------------------------------------------------------------------------------------------------------------------
sx 'Do ##class(OcuRush.Engine.Seat).Clear()' 'Do ##class(OcuRush.Engine.Config).Put("publicCallCap",50)' >/dev/null
a=$(join | jq -r '.token')
api -o /dev/null -X POST -H "X-OcuRush-Seat: $a" "$BASE/day/advance"
for i in $(seq 1 120); do
  s=$(state "$a")
  [ "$(printf '%s' "$s" | jq -r '.game.phase')" = scenes ] && break
  sleep 0.5
done
scene=$(printf '%s' "$s" | jq -r '[.scenes[] | select(.status == "ready")][0] | "\(.id) \(.options[0].id)"')
sid=${scene% *}
opt=${scene#* }
[ -n "$sid" ] && [ "$sid" != null ] || fail "no scene is ready to choose during the flood"
before_rows=$(sx 'Write "r:",##class(OcuRush.Store.CallLog).LastId(),!')
run=$(run_number)
curl -s --max-time 300 -o /dev/null "http://127.0.0.1:$PORT/ocurush/api/lots/next/PART010?x=[1-300]" &
FLOOD=$!
sleep 0.5
t0=$(now)
code=$(api -o /dev/null -w '%{http_code}' -X POST -H "X-OcuRush-Seat: $a" -H "Content-Type: application/json" -d "{\"option\":\"$opt\"}" "$BASE/scenes/$sid/choice")
applied=
for i in $(seq 1 200); do
  d=$(state "$a" | jq -r --arg id "$sid" '.scenes[] | select(.id == $id) | .decision.status')
  [ "$d" = applied ] && { applied=$(elapsed_since "$t0"); break; }
  sleep 0.05
done
wait "$FLOOD"
[ "$code" = 202 ] || fail "the click during the flood was answered $code"
[ -n "$applied" ] || fail "the click during the flood was not applied"
within "$applied" 1 || fail "the click during the flood took $applied s to be applied; AD-17's limit is 1 s"
public=$(sx 'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE ID > ? AND Run = ? AND Method = ? AND Status = 200 AND Path %STARTSWITH ? AND Day IS NULL AND (EventUid IS NULL OR EventUid = ?)",'"$before_rows"','"$run"',"GET","/api/SC/scdata/v1/productinventories","") Do rs.%Next() Write "r:",rs.%GetData(1),!')
marker=$(sx 'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM OcuRush_Engine.Log WHERE Code = ? AND Run = ?","call-log-full",'"$run"') Do rs.%Next() Write "r:",rs.%GetData(1),!')
[ "$public" -ge 1 ] && [ "$public" -le 50 ] || fail "the flood wrote $public public call-log rows; expected 1 to 50"
[ "$marker" = 1 ] || fail "the engine log holds $marker call-log-full rows for the run; expected 1"
ok "a flood of 300 public reads past a cap of 50: $public call-log rows, one call-log-full row, and the click during it was applied in $applied s"

# --- 10. The proxy -------------------------------------------------------------------------------------------------------------------------------------------------
mkdir -p "$SCRATCH/tls" || fail "cannot make the certificate folder"
openssl req -x509 -newkey rsa:2048 -nodes -keyout "$SCRATCH/tls/privkey.pem" -out "$SCRATCH/tls/fullchain.pem" -days 1 -subj "/CN=localhost" >/dev/null 2>&1 || fail "cannot make a self-signed certificate"
chmod 644 "$SCRATCH/tls/privkey.pem"
docker run -d --name "$PROXY" --network "container:$CID" -v "$REPO/deploy/nginx-ocurush.conf:/etc/nginx/conf.d/default.conf:ro" -v "$SCRATCH/tls:/etc/nginx/tls:ro" "$NGINX" >/dev/null || fail "cannot start the proxy"
for i in $(seq 1 30); do
  docker exec "$CID" curl -sk -o /dev/null https://127.0.0.1/ocurush/ 2>/dev/null && break
  sleep 1
done
via() { docker exec "$CID" curl -sk --path-as-is -o /dev/null -w '%{http_code}' --max-time 30 "https://127.0.0.1$1"; }
[ "$(via /ocurush/)" = 200 ] || fail "https://.../ocurush/ did not answer 200 through the proxy"
[ "$(via /ocurush/api/health)" = 200 ] || fail "https://.../ocurush/api/health did not answer 200 through the proxy"
loc=$(docker exec "$CID" curl -sk -o /dev/null -D - https://127.0.0.1/ocurush | tr -d '\r')
printf '%s\n' "$loc" | head -1 | grep -q ' 301' || fail "https://.../ocurush did not answer 301"
printf '%s\n' "$loc" | grep -qi '^location: .*/ocurush/$' || fail "the 301 of /ocurush does not point at /ocurush/"
for p in /csp/sc/ /csp/sys/UtilHome.csp /api/SC/scdata/v1/issues /ocurush/../csp/sys/UtilHome.csp /ocurush/%2e%2e/csp/sys/UtilHome.csp /ocurushx /ocurush-test-probe/; do
  [ "$(via "$p")" = 404 ] || fail "$p did not answer 404 through the proxy (got $(via "$p"))"
done
root=$(docker exec "$CID" curl -sk -o /dev/null -D - https://127.0.0.1/ | tr -d '\r')
printf '%s\n' "$root" | head -1 | grep -q ' 301' || fail "https://.../ did not answer 301"
printf '%s\n' "$root" | grep -qi '^location: .*/ocurush/$' || fail "the 301 of / does not point at /ocurush/"
[ "$(via /index.html)" = 404 ] || fail "/index.html did not answer 404 through the proxy (got $(via /index.html))"
ok "the proxy: TLS answers, /ocurush/ and its health pass, /ocurush is a 301, / is a 301 to /ocurush/, and /index.html, /csp/sc/, /csp/sys/UtilHome.csp, /api/SC/..., both '..' forms, /ocurushx and /ocurush-test-probe/ answer 404"
codes=$(docker exec "$CID" curl -sk -o /dev/null -w '%{http_code}\n' --max-time 60 'https://127.0.0.1/ocurush/api/lots/next/PART010?x=[1-60]')
ok200=$(printf '%s\n' "$codes" | grep -c '^200$')
n429=$(printf '%s\n' "$codes" | grep -c '^429$')
[ "$n429" -ge 1 ] && [ "$ok200" -ge 10 ] || fail "60 quick reads of lots/next through the proxy answered $ok200 x 200 and $n429 x 429; expected at least 10 and 1"
other=$(docker exec "$CID" curl -sk --interface 127.0.0.2 -o /dev/null -w '%{http_code}' --max-time 30 https://127.0.0.1/ocurush/api/lots/next/PART010 2>/dev/null)
[ "$other" = 200 ] || fail "another address (127.0.0.2) got $other from lots/next; expected 200 from its own allowance"
codes=$(docker exec "$CID" curl -sk -o /dev/null -w '%{http_code}\n' --max-time 60 'https://127.0.0.1/ocurush/API/lots/next/PART010?x=[1-60]')
n429upper=$(printf '%s\n' "$codes" | grep -c '^429$')
[ "$n429upper" -ge 1 ] || fail "60 quick reads of /ocurush/API/lots/next/ (the api segment in capitals) through the proxy answered no 429; the limit must hold in any case"
rows_after=$(sx 'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE ID > ? AND Run = ? AND Method = ? AND Status = 200 AND Path %STARTSWITH ? AND Day IS NULL AND (EventUid IS NULL OR EventUid = ?)",'"$before_rows"','"$run"',"GET","/api/SC/scdata/v1/productinventories","") Do rs.%Next() Write "r:",rs.%GetData(1),!')
[ "$rows_after" -le 50 ] || fail "the reads through the proxy raised the public call-log rows to $rows_after (cap 50)"
ok "lots/next through the proxy: $ok200 answers 200 and $n429 answers 429 in 60 quick reads (and the same limit with the api segment in capitals), another address has its own allowance, and the public call-log rows stay at most 50 ($rows_after)"
codes=$(docker exec "$CID" curl -sk -o /dev/null -X DELETE -w '%{http_code}\n' --max-time 60 'https://127.0.0.1/ocurush/api/seat?x=[1-20]')
n429seat=$(printf '%s\n' "$codes" | grep -c '^429$')
[ "$n429seat" -ge 1 ] || fail "20 quick DELETEs of /ocurush/api/seat through the proxy answered no 429"
codes=$(docker exec "$CID" curl -sk -o /dev/null -X DELETE -w '%{http_code}\n' --max-time 60 'https://127.0.0.1/ocurush/API/seat?x=[1-20]')
n429seatupper=$(printf '%s\n' "$codes" | grep -c '^429$')
[ "$n429seatupper" -ge 1 ] || fail "20 quick DELETEs of /ocurush/API/seat (the api segment in capitals) through the proxy answered no 429; the limit must hold in any case"
otherseat=$(docker exec "$CID" curl -sk --interface 127.0.0.2 -X DELETE -o /dev/null -w '%{http_code}' --max-time 30 https://127.0.0.1/ocurush/api/seat 2>/dev/null)
[ "$otherseat" = 200 ] || fail "another address (127.0.0.2) got $otherseat from DELETE /seat; expected 200 from its own allowance"
ok "/seat through the proxy: 20 quick DELETEs give $n429seat answers 429 (and $n429seatupper with the api segment in capitals) and another address has its own allowance"
# The API zone (DW-276): one address that floods GET /state is refused past its burst of 20; a player on another address has its choice applied within 1 s; a request is counted in one zone.
codes=$(docker exec "$CID" curl -sk --parallel --parallel-max 25 --interface 127.0.0.4 -o /dev/null -w '%{http_code}\n' --max-time 60 'https://127.0.0.1/ocurush/api/state?x=[1-100]')
n200state=$(printf '%s\n' "$codes" | grep -c '^200$')
n429state=$(printf '%s\n' "$codes" | grep -c '^429$')
[ "$n200state" -ge 20 ] && [ "$n429state" -ge 1 ] && [ $((n200state + n429state)) -eq 100 ] || fail "100 quick reads of /ocurush/api/state from one address answered $n200state x 200 and $n429state x 429; expected at least 20 (the burst) and 1, and no other code"
sleep 3
codes=$(docker exec "$CID" curl -sk --parallel --parallel-max 25 --interface 127.0.0.4 -o /dev/null -w '%{http_code}\n' --max-time 60 'https://127.0.0.1/ocurush/API/state?x=[1-100]')
n200stateupper=$(printf '%s\n' "$codes" | grep -c '^200$')
n429stateupper=$(printf '%s\n' "$codes" | grep -c '^429$')
[ "$n200stateupper" -ge 20 ] && [ "$n429stateupper" -ge 1 ] && [ $((n200stateupper + n429stateupper)) -eq 100 ] || fail "100 quick reads of /ocurush/API/state (the api segment in capitals) answered $n200stateupper x 200 and $n429stateupper x 429; expected at least 20 and 1, and no other code"
ok "/state through the proxy: 100 quick reads from one address give $n200state answers 200 and $n429state answers 429 (with the api segment in capitals: $n200stateupper and $n429stateupper)"
# A seated player on 127.0.0.5 chooses and reads every 250 ms (the page's pace) while 127.0.0.4 floods /state.
sx 'Do ##class(OcuRush.Engine.Seat).Clear()' >/dev/null
pb() { docker exec "$CID" curl -sk --interface 127.0.0.5 --max-time 60 "$@"; }
PX=https://127.0.0.1/ocurush/api
b=$(pb -X POST "$PX/seat" | jq -r '.token')
[ -n "$b" ] && [ "$b" != null ] || fail "the player on 127.0.0.5 got no token through the proxy"
pb -o /dev/null -X POST -H "X-OcuRush-Seat: $b" "$PX/day/advance"
for i in $(seq 1 120); do
  s=$(pb -H "X-OcuRush-Seat: $b" "$PX/state")
  [ "$(printf '%s' "$s" | jq -r '.game.phase')" = scenes ] && break
  sleep 0.5
done
[ "$(printf '%s' "$s" | jq -r '.game.phase')" = scenes ] || fail "the player on 127.0.0.5 never reached the scenes phase"
scene=$(printf '%s' "$s" | jq -r '[.scenes[] | select(.status == "ready")][0] | "\(.id) \(.options[0].id)"')
sid=${scene% *}
opt=${scene#* }
[ -n "$sid" ] && [ "$sid" != null ] || fail "no scene is ready for the player on 127.0.0.5 to choose during the flood"
probe() { docker exec "$CID" curl -sk --interface 127.0.0.4 -o /dev/null -w '%{http_code}' --max-time 10 https://127.0.0.1/ocurush/api/state; }
for i in $(seq 1 50); do
  fl=$(probe)
  [ "$fl" = 200 ] && break
  sleep 0.1
done
[ "$fl" = 200 ] || fail "127.0.0.4 was still refused before its flood began (last probe answered $fl)"
docker exec "$CID" sh -c 'end=$(( $(date +%s) + 8 )); while [ "$(date +%s)" -lt "$end" ]; do timeout 10 curl -sk --max-time 5 --interface 127.0.0.4 -o /dev/null -w "%{http_code}\n" "https://127.0.0.1/ocurush/api/state?x=[1-300]"; done' >"$SCRATCH/flood.out" 2>/dev/null &
FLOODB=$!
for i in $(seq 1 50); do
  fl=$(probe)
  [ "$fl" = 429 ] && break
  sleep 0.1
done
[ "$fl" = 429 ] || fail "the flood from 127.0.0.4 was not being refused before the player's click (last probe answered $fl)"
t0=$(now)
code=$(pb -o /dev/null -w '%{http_code}' -X POST -H "X-OcuRush-Seat: $b" -H "Content-Type: application/json" -d "{\"option\":\"$opt\"}" "$PX/scenes/$sid/choice")
applied=
reads=0
badreads=
for i in $(seq 1 40); do
  out=$(pb -w '\n%{http_code}' -H "X-OcuRush-Seat: $b" "$PX/state")
  rc=${out##*$'\n'}
  reads=$((reads + 1))
  [ "$rc" = 200 ] || badreads="$badreads $rc"
  d=$(printf '%s' "${out%$'\n'*}" | jq -r --arg id "$sid" '.scenes[]? | select(.id == $id) | .decision.status' 2>/dev/null)
  [ "$d" = applied ] && { applied=$(elapsed_since "$t0"); break; }
  sleep 0.25
done
floodlive=1
kill -0 "$FLOODB" 2>/dev/null || floodlive=0
wait "$FLOODB"
flood200=$(grep -c '^200$' "$SCRATCH/flood.out")
flood429=$(grep -c '^429$' "$SCRATCH/flood.out")
floodother=$(grep -cvE '^(200|429)$' "$SCRATCH/flood.out")
[ "$flood429" -ge 100 ] || fail "the flood from 127.0.0.4 got only $flood429 x 429 ($flood200 x 200) while the player chose; it did not keep the zone refusing"
[ "$floodother" -eq 0 ] || fail "the flood from 127.0.0.4 got $floodother answers that were neither 200 nor 429 ($flood200 x 200, $flood429 x 429)"
[ "$code" = 202 ] || fail "the click of the player on 127.0.0.5 during the flood was answered $code"
[ -z "$badreads" ] || fail "reads of the player on 127.0.0.5 during the flood answered$badreads; every read must answer 200"
[ -n "$applied" ] || fail "the click of the player on 127.0.0.5 during the flood was not applied after $reads reads"
within "$applied" 1 || fail "the click during the /state flood took $applied s to be applied; AD-17's limit is 1 s"
[ "$floodlive" = 1 ] || fail "the flood from 127.0.0.4 had ended before the player's last read ($reads reads)"
sx 'Do ##class(OcuRush.Engine.Seat).Clear()' >/dev/null
ok "a flood of /state from 127.0.0.4 ($flood200 x 200, $flood429 x 429, refusing before the click and running after the last read): the player on 127.0.0.5 chose (202), read the state every 250 ms ($reads reads, all 200) and the decision was applied in $applied s"
# One zone for each request: an address whose /seat and lots budgets are spent still has its whole /state burst.
codes=$(docker exec "$CID" curl -sk --interface 127.0.0.6 -o /dev/null -w '%{http_code}\n' --max-time 60 'https://127.0.0.1/ocurush/api/lots/next/PART010?x=[1-60]')
printf '%s\n' "$codes" | grep -q '^429$' || fail "the lots budget of 127.0.0.6 was not spent by 60 quick reads"
codes=$(docker exec "$CID" curl -sk --interface 127.0.0.6 -X DELETE -o /dev/null -w '%{http_code}\n' --max-time 60 'https://127.0.0.1/ocurush/api/seat?x=[1-20]')
printf '%s\n' "$codes" | grep -q '^429$' || fail "the seat budget of 127.0.0.6 was not spent by 20 quick DELETEs"
codes=$(docker exec "$CID" curl -sk --interface 127.0.0.6 -o /dev/null -w '%{http_code}\n' --max-time 60 'https://127.0.0.1/ocurush/api/state?x=[1-10]')
n429zone=$(printf '%s\n' "$codes" | grep -c '^429$')
n200zone=$(printf '%s\n' "$codes" | grep -c '^200$')
[ "$n429zone" -eq 0 ] && [ "$n200zone" -eq 10 ] || fail "10 quick reads of /state from an address whose /seat and lots budgets are spent answered $n200zone x 200 and $n429zone x 429; expected 10 and 0"
ok "one zone for each request: from an address whose /seat and lots budgets are spent, 10 quick reads of /state give $n200zone answers 200 and no 429"
sx 'Do ##class(OcuRush.Engine.Seat).Clear()' >/dev/null
codes=$(docker exec "$CID" curl -sk --interface 127.0.0.3 -X POST -o /dev/null -w '%{http_code}\n' --max-time 60 'https://127.0.0.1/ocurush/api/seat?x=[1-20]')
n429post=$(printf '%s\n' "$codes" | grep -c '^429$')
n200post=$(printf '%s\n' "$codes" | grep -c '^200$')
[ "$n429post" -ge 1 ] || fail "20 quick POSTs of /ocurush/api/seat through the proxy answered no 429"
[ "$((n429post + n200post))" -eq 20 ] && [ "$n200post" -ge 1 ] || fail "20 quick POSTs of /ocurush/api/seat answered $n200post x 200 and $n429post x 429; every answer must be one of the two, with at least one 200"
sx 'Do ##class(OcuRush.Engine.Seat).Clear()' >/dev/null
ok "POST /seat through the proxy: 20 quick POSTs with no body from one address give $n200post answers 200 (a join) and $n429post answers 429, and the seat and the queue are emptied after them"
for p in /ocurush/ /ocurush/js/main.js /ocurush/missing.js /ocurush/favicon.svg; do
  h=$(docker exec "$CID" curl -sk -o /dev/null -D - "https://127.0.0.1$p" | tr -d '\r' | grep -i '^content-security-policy:' | sed 's/^[^:]*: *//')
  [ "$h" = "default-src 'self'" ] || fail "$p through the proxy carries the policy '$h'"
done
ok "the page, its script, its icon and a missing file under /ocurush/ carry the Content-Security-Policy header through the proxy"
sx 'Do ##class(OcuRush.Engine.Config).Put("publicCallCap",1000)' 'Do ##class(OcuRush.Engine.Seat).Clear()' >/dev/null

elapsed=$(($(date +%s) - START))
echo "elapsed=$elapsed"
[ "$elapsed" -le "$LIMIT" ] || fail "the run took $elapsed s; the limit is $LIMIT s"
echo "demo-test: ok, elapsed=$elapsed"
