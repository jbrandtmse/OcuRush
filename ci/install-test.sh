#!/usr/bin/env bash
# The install test: runs the README's marked install block verbatim, in a scratch copy of
# the files git would track (git ls-files -co --exclude-standard), as project
# ocr-<OCR_STORY_KEY|gate>-install with OCURUSH_WEB_PORT empty and OCURUSH_PROFILE unset.
# The pinned base image is pulled first, so the clock starts after the pull (AD-17).
# Prints elapsed=<seconds>, whether the install step ran, the 17 row counts, the size each
# product cube over a kit table had after its latest build, the stored root and profile, and the result
# of running the installer a second time, the service-user step line and the product-object step lines
# (IRIS BI, the custom objects, the cubes over them, the production items, the web applications, the season), the latest build
# of each of OcuRush's own cubes (size 0), the three POSTs that made the custom objects (call log), whether the
# service user's password occurs in the Docker build log or in the second run's output (only 0 or 1 is printed, never the password), the HTTP
# answers of /ocurush and /ocurush/api read from the host with no credentials, UnknownUser as the image
# shipped it and the workflow role. The local profile installs Rush Week (Story 6.1): the build log must hold the season line, "Season: rush-week active; loaded 20
# generated rows (SC_Data.DemandPlan 2, SC_Data.ProductInventory 2, SC_Data.PurchaseOrder 4, SC_Data.PurchaseOrderLine 4, SC_Data.SupplyShipment 4,
# SC_Data.SupplyShipmentLine 4) in <n.n> s; dataset <12 hex>", with n at most 30 (AD-17), and Active.Report() must print "season rush-week RW <64 hex>" and
# the six lines "generated <table> <n>" of the season's rows, and no other. It must also
# hold, before that line, "Snapshot: taken for dataset <the same 12 hex> (SC_Data.ProductInventory 122 rows, SC_Data.SupplyShipment 114 rows)" and, after
# it, "Warm: one game of rush-week played in <n.n> s; new game, run 2, at the starting fingerprint" (the warm-up game of
# Story 3.5, five days long) and then "Game: new game, run 1, day 0 (2026-12-11) in <n.n> s"; a session then reads Clock.Today() as 2026-12-11 and
# the run as 1, the engine log empty, no call log row of a run above 1 or of a day above 0, an empty store (but the first game's
# own forecast row) and the starting fingerprint: nothing of the warm-up is left for the first player. A session then reads the KPI definition OcuRushExpiry through the product's documented call and prints
# "kpi=<issueKpi>|<cube>", which must be "kpi=1|OcuRushEventCube" (the season's activation made it), again after the second
# run. The second run must print "Season: rush-week active; dataset <the same 12 hex> already loaded", "Snapshot:
# dataset <the same 12 hex> already taken", "Warm: ... new game, run 3, at the starting fingerprint" and "Game: new game, run 2, day 0
# (2026-12-11) ...", and leave that report
# and the row counts unchanged. A third run follows the DW-51 block, in one session: a cube lock is held
# (SynchDouble), the season's twenty rows are deleted, ^OcuRush.Season and ^OcuRush.Snapshot are killed and ActivateSeason must
# fail after its row loaded, with the record kept and no snapshot; the installer's next Run must then succeed, resume
# ("Kit: already loaded; the product cubes are not built yet", "Kit: product cubes built", the Season "already
# loaded" line), take the snapshot again ("Snapshot: taken for dataset ...") and print "Warm: ... new game, run 4, ..." and start "Game: new game, run 3", and
# the row counts and Active.Report() must equal the first install's. Then runs the README's removal command and checks
# that the built image is gone. Fails on any miss, on a missing README marker, or when the
# install takes longer than its limit: the install is stopped when it passes the limit.
# OCR_INSTALL_LIMIT: the limit in seconds (default 360, twice AD-17's 3 minutes).
# The project and its built image are removed on exit, also on failure, and the test fails
# when a container, network, volume or built image of the project is left after that.
# Also runs ci/health-check.sh from the scratch copy with no argument, as the amd64 workflow's
# step 4 does (there compose names the project after the folder; here COMPOSE_PROJECT_NAME
# names it), and prints its health: line.
# Needs: docker with the compose plugin, git, jq, curl, tar, pgrep.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=ci/bounded.sh
. "$REPO/ci/bounded.sh"
STACK="$REPO/ci/stack.sh"
KEY=${OCR_STORY_KEY:-gate}
NAME=ocr-$KEY-install
LIMIT=${OCR_INSTALL_LIMIT:-360}
SCRATCH=

cleanup() {
  local rc=$? left label="label=com.docker.compose.project=$NAME"
  trap - EXIT INT TERM
  bash "$STACK" down "$NAME" >&2 || rc=1
  left=$(docker ps -a -q --filter "$label"
    docker network ls -q --filter "$label"
    docker volume ls -q --filter "$label"
    docker image ls -q "$NAME-iris")
  if [ -n "$left" ]; then
    echo "install-test: $NAME left a container, network, volume or built image behind" >&2
    rc=1
  fi
  [ -n "$SCRATCH" ] && rm -rf "$SCRATCH"
  exit "$rc"
}

fail() {
  echo "install-test: $*" >&2
  exit 1
}

command -v jq >/dev/null || fail "jq is required"
[[ $LIMIT =~ ^[1-9][0-9]*$ ]] || fail "OCR_INSTALL_LIMIT must be a positive number of seconds"

# The README's block, read by the same reader the workflow test uses.
BLOCK=$(bash "$REPO/ci/readme-block.sh") || fail "README.md has no block between <!-- install-commands --> and <!-- /install-commands -->"

# Two-project cap, checked before anything is started.
count=$(bash "$STACK" names | grep -c . || true)
if [ "$count" -ge 2 ]; then
  echo "install-test: the limit is 2 ocr-* projects at once and $count exist:" >&2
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
(cd "$REPO" && git ls-files -co --exclude-standard | while IFS= read -r f; do
  [ -e "$f" ] && printf '%s\n' "$f"
done | tar -cf - -T -) | tar -xf - -C "$SCRATCH" || fail "cannot copy the repository files to the scratch folder"

PIN=$(sed -n 's/^FROM //p' "$REPO/Dockerfile")
[ -n "$PIN" ] || fail "the Dockerfile has no FROM line"
docker image inspect "$PIN" >/dev/null 2>&1 || docker pull -q "$PIN" >/dev/null || fail "cannot pull the base image $PIN"

# The README's block, run in the scratch copy as the judge runs it.
install_block() (
  cd "$SCRATCH" || exit 1
  unset OCURUSH_PROFILE
  export OCURUSH_WEB_PORT=
  export COMPOSE_PROJECT_NAME=$NAME
  export OCURUSH_INSTALL_STAMP="stamp-$(date +%s)-$$"
  bash -c "$BLOCK"
)

LOG="$SCRATCH.install.log"
start=$(date +%s)
run_bounded "$LIMIT" install_block >"$LOG" 2>&1
rc=$?
elapsed=$(($(date +%s) - start))
echo "elapsed=$elapsed"
if [ "$RUN_BOUNDED_EXPIRED" -eq 1 ]; then
  tail -20 "$LOG" >&2
  rm -f "$LOG"
  fail "the install passed its limit of $LIMIT s and was stopped"
fi
if [ "$rc" -ne 0 ]; then
  tail -40 "$LOG" >&2
  rm -f "$LOG"
  fail "the README's install command failed (exit $rc)"
fi
if grep -q 'Install: done' "$LOG"; then
  echo "install step ran: yes"
else
  tail -20 "$LOG" >&2
  rm -f "$LOG"
  fail "the build log has no 'Install: done' line; the install step did not run"
fi
for line in \
  'Service user: ocurushsvc ready' \
  'BI: IRIS BI enabled for /csp/sc' \
  'Objects: created RushEvent, RushLedger, HumidityReading' \
  'Cubes: compiled 3 classes; built OcuRushEventCube 0, OcuRushLedgerCube 0, OcuRushHumidityCube 0 facts' \
  'Production: added OcuRush Workflow; added OcuRush Scene; added OcuRush Entry; added OcuRush Choice; added OcuRush Weather; Queue Issue Analysis Adapter CallInterval 30 -> 1' \
  'Web: /ocurush and /ocurush/api ready (role OcuRushPlayer)'; do
  if ! grep -qF "$line" "$LOG"; then
    tail -30 "$LOG" >&2
    rm -f "$LOG"
    fail "the build log has no line '$line'"
  fi
done

# The season line of the build, with its seconds checked against AD-17's 30 s; sets HASH12 (the dataset's first
# 12 hex digits, which the second run must repeat).
season_line=$(tr -d '\r' <"$LOG" | grep -E 'Season: rush-week active; loaded 20 generated rows \(SC_Data\.DemandPlan 2, SC_Data\.ProductInventory 2, SC_Data\.PurchaseOrder 4, SC_Data\.PurchaseOrderLine 4, SC_Data\.SupplyShipment 4, SC_Data\.SupplyShipmentLine 4\) in [0-9]+\.[0-9] s; dataset [0-9a-f]{12}$' | head -1)
if [ -z "$season_line" ]; then
  tail -30 "$LOG" >&2
  rm -f "$LOG"
  fail "the build log has no line 'Season: rush-week active; loaded 20 generated rows (SC_Data.DemandPlan 2, SC_Data.ProductInventory 2, SC_Data.PurchaseOrder 4, SC_Data.PurchaseOrderLine 4, SC_Data.SupplyShipment 4, SC_Data.SupplyShipmentLine 4) in <n.n> s; dataset <12 hex>'"
fi
season_secs=${season_line##* in }
season_secs=${season_secs%% s;*}
HASH12=${season_line##*dataset }
if ! awk -v n="$season_secs" 'BEGIN { exit !(n <= 30) }'; then
  rm -f "$LOG"
  fail "the season activation took $season_secs s; AD-17's limit is 30 s"
fi
echo "season: activation $season_secs s, dataset $HASH12"

# The snapshot line comes before the season line and the game line after it.
tr -d '\r' <"$LOG" | grep -qE "Snapshot: taken for dataset $HASH12 \(SC_Data\.ProductInventory 122 rows, SC_Data\.SupplyShipment 114 rows\)$" || {
  tail -30 "$LOG" >&2
  rm -f "$LOG"
  fail "the build log has no line 'Snapshot: taken for dataset $HASH12 (SC_Data.ProductInventory 122 rows, SC_Data.SupplyShipment 114 rows)'"
}
game_line=$(tr -d '\r' <"$LOG" | grep -E 'Game: new game, run 1, day 0 \(2026-12-11\) in [0-9]+\.[0-9] s$' | head -1)
[ -n "$game_line" ] || {
  tail -30 "$LOG" >&2
  rm -f "$LOG"
  fail "the build log has no line 'Game: new game, run 1, day 0 (2026-12-11) in <n.n> s'"
}
warm_line=$(tr -d '\r' <"$LOG" | grep -E 'Warm: one game of [a-z0-9-]+ played in [0-9]+\.[0-9] s; new game, run 2, at the starting fingerprint$' | head -1)
[ -n "$warm_line" ] || {
  tail -30 "$LOG" >&2
  rm -f "$LOG"
  fail "the build log has no line 'Warm: one game of <season> played in <n.n> s; new game, run 2, at the starting fingerprint'"
}
snapshot_at=$(tr -d '\r' <"$LOG" | grep -n 'Snapshot: taken for dataset ' | head -1 | cut -d: -f1)
season_at=$(tr -d '\r' <"$LOG" | grep -n 'Season: rush-week active; loaded ' | head -1 | cut -d: -f1)
warm_at=$(tr -d '\r' <"$LOG" | grep -n 'Warm: one game of ' | head -1 | cut -d: -f1)
game_at=$(tr -d '\r' <"$LOG" | grep -n 'Game: new game, run 1, ' | head -1 | cut -d: -f1)
if ! [ "$snapshot_at" -lt "$season_at" ] || ! [ "$season_at" -lt "$warm_at" ] || ! [ "$warm_at" -lt "$game_at" ]; then
  rm -f "$LOG"
  fail "the build log does not hold the Snapshot, Season, Warm and Game lines in that order (lines $snapshot_at, $season_at, $warm_at, $game_at)"
fi
echo "warm: $warm_line"
echo "game: $game_line"

session() {
  docker compose -f "$REPO/docker-compose.yml" -p "$NAME" exec -T iris iris session IRIS -U SC
}

# Whether the service user's password occurs in a text the install printed: the text is copied into the
# container and searched there; prints 0 or 1, never the password.
holds_password() {
  local file=$1 text=$2 out
  printf '%s\n' "$text" | docker compose -f "$REPO/docker-compose.yml" -p "$NAME" exec -T iris sh -c "cat > $file" || return 1
  out=$(printf '%s\n' "Write \"holds=\",##class(OcuRush.Test.ServiceUser).LogHoldsPassword(\"$file\"),!" 'Halt' | session 2>&1 | sed -n 's/^holds=//p' | tr -d '\r')
  case $out in
    0 | 1) printf '%s\n' "$out" ;;
    *) return 1 ;;
  esac
}

holds=$(holds_password /tmp/ocurush-build.log "$(cat "$LOG")") || {
  rm -f "$LOG"
  fail "cannot check the build log for the service user's password"
}
if [ "$holds" != 0 ]; then
  rm -f "$LOG"
  fail "the Docker build log holds the service user's password"
fi
echo "build log holds the service user's password: 0"
rm -f "$LOG"
[ "$elapsed" -le "$LIMIT" ] || fail "the install took $elapsed s; the limit is $LIMIT s"

# <file> <table> <rows> from the manifest, one line per kit file.
expected=$(grep -E '^    \{"file"' "$REPO/src/OcuRush/Install/KitManifest.cls" \
  | sed 's/,$//' | jq -r '"\(.file) \(.table) \(.rows)"') || fail "cannot read the manifest"
[ "$(printf '%s\n' "$expected" | grep -c .)" -eq 17 ] || fail "the manifest does not list 17 files"

report() {
  printf '%s\n' 'Do ##class(OcuRush.Install.Kit).Report()' 'Halt' | session 2>&1 | grep -E '^[A-Za-z]+\.csv SC_Data\.[A-Za-z]+ [0-9]+$'
}

# The active season's record: its id, prefix and dataset hash, and the rows it added to each table.
active_report() {
  printf '%s\n' 'Do ##class(OcuRush.Season.Active).Report()' 'Halt' | session 2>&1 | tr -d '\r' | grep -E '^(season|generated) '
}

counts=$(report)
printf '%s\n' "$counts"
if [ "$counts" != "$expected" ]; then
  diff <(printf '%s\n' "$expected") <(printf '%s\n' "$counts") >&2
  fail "the row counts differ from the manifest (expected on the left)"
fi
echo "counts: 17 tables match the manifest"

active=$(active_report)
printf '%s\n' "$active"
[ "$(printf '%s\n' "$active" | grep -c .)" -eq 7 ] || fail "Active.Report() did not print exactly seven lines"
printf '%s\n' "$active" | sed -n 1p | grep -qE "^season rush-week RW $HASH12[0-9a-f]{52}$" || fail "Active.Report() did not print 'season rush-week RW <64 hex>' for the dataset $HASH12"
want_generated='generated SC_Data.ProductInventory 2
generated SC_Data.PurchaseOrder 4
generated SC_Data.PurchaseOrderLine 4
generated SC_Data.SupplyShipment 4
generated SC_Data.SupplyShipmentLine 4
generated SC_Data.DemandPlan 2'
[ "$(printf '%s\n' "$active" | sed -n '2,$p')" = "$want_generated" ] || fail "Active.Report() did not print the six generated lines of Rush Week's rows (20 rows in all)"
echo "season: rush-week RW, 20 generated rows in six tables"

# The game clock and the run after the build: the day-zero date and run 1.
game=$(printf '%s\n' 'Write "today=",##class(OcuRush.Engine.Clock).Today(),!' 'Write "run=",##class(OcuRush.Engine.Reset).Run(),!' 'Halt' | session 2>&1 | tr -d '\r' | grep -E '^(today|run)=')
[ "$game" = "$(printf 'today=2026-12-11\nrun=1')" ] || fail "the game clock and run read '$(printf '%s' "$game" | tr '\n' ' ')'; expected today=2026-12-11 and run=1"
echo "game: Clock.Today() 2026-12-11, run 1"

# Nothing of the warm-up game is left for the first player: the engine log holds no row, the call log no row of a run above 1 or a
# day above 0, the store only the first game's own forecast row (run 1), and the fingerprint is the starting one (a store count
# that cannot be read fails). The install's new game clears the store and every call log row that carries a run whatever the
# warm-up left, so this checks the start the first player gets; the warm-up's own clean-up (the run set back, its call log rows
# that carry no run and its engine log rows removed) is pinned by OcuRush.Test.WarmUp and OcuRush.Test.Reset.
left=$(printf '%s\n' \
  'Set a=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM OcuRush_Engine.Log") Do a.%Next()' \
  'Set b=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Run > 1 OR Day > 0") Do b.%Next()' \
  'Set c=0 For t="Scene","Decision","IssueCache","Consequence","Board","BoardFailure" { Set r=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM OcuRush_Store."_t) If r.%SQLCODE<0 { Set c="sql"_r.%SQLCODE Quit } Do r.%Next() Set c=c+r.%GetData(1) }' \
  'Set w=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM OcuRush_Store.WeatherCall WHERE Run <> 1") Do w.%Next()' \
  'Do ##class(OcuRush.Engine.Snapshot).Fingerprint(.f)' \
  'Write "left=",a.%GetData(1),"|",b.%GetData(1),"|",c,"|",w.%GetData(1),"|",(f.%ToJSON()=##class(OcuRush.Engine.Snapshot).Starting().%ToJSON()),!' \
  'Halt' | session 2>&1 | tr -d '\r' | grep '^left=')
[ "$left" = "left=0|0|0|0|1" ] || fail "the warm-up left something for the first player: the engine log rows, the call log rows, the store rows, the forecast rows of another run and the starting-fingerprint flag read '${left#left=}'; expected 0|0|0|0|1"
echo "warm-up: nothing of it is left (engine log 0 rows, call log 0 rows above run 1 or day 0, store 0 rows, starting fingerprint)"

# The KPI definition the season's activation made, read through the gateway as the service user: it raises issues
# (issueKpi true) and is over the event cube.
check_kpi() {
  local kpi
  kpi=$(printf '%s\n' \
    'Set sc=##class(OcuRush.Product.Gateway).Rest("GET","/api/SC/scbi/v1/kpi/definitions/OcuRushExpiry",,.r)' \
    'Write "kpi=",$Select(sc:r.%Get("issueKpi")_"|"_r.deepseeKpiSpec.cube,1:"error"),!' \
    'Halt' | session 2>&1 | tr -d '\r' | grep '^kpi=')
  [ "$kpi" = "kpi=1|OcuRushEventCube" ] || fail "the KPI definition OcuRushExpiry reads '$kpi' $1; expected kpi=1|OcuRushEventCube"
  echo "$kpi ($1)"
}
check_kpi "after the install"

# Each product cube built over a kit table was rebuilt by the install: its latest build in
# IRIS BI's cube event log left it at one fact per row of that table: the kit's rows and the rows the active season generated into it. The cubes' fact counts
# alone would not show the rebuild, since the product's minute task also syncs them.
CUBES="ProductInventory SalesOrder SalesOrderLine SalesShipment SupplyShipment"
want=$(for c in $CUBES; do
  extra=$(printf '%s\n' "$want_generated" | awk -v t="SC_Data.$c" '$2 == t { print $3 }')
  printf '%s\n' "$expected" | awk -v t="SC_Data.$c" -v c="$c" -v x="${extra:-0}" '$2 == t { print "cube-built " c "Cube=" ($3 + x) }'
done)
built=$(for c in $CUBES; do
  printf '%s\n' \
    "Set rs=##class(%SQL.Statement).%ExecDirect(,\"SELECT TOP 1 CubeSize FROM %DeepSee_CubeManager.CubeEvent WHERE CubeKey=? AND CubeEvent=? ORDER BY ID DESC\",\$ZConvert(\"${c}Cube\",\"U\"),\"build\")" \
    "Write \"cube-built ${c}Cube=\",\$Select(rs.%Next():rs.CubeSize,1:\"none\"),!"
done | { cat; echo 'Halt'; } | session 2>&1 | grep '^cube-built ')
printf '%s\n' "$built"
if [ "$built" != "$want" ]; then
  diff <(printf '%s\n' "$want") <(printf '%s\n' "$built") >&2
  fail "the product cubes' latest builds differ from their tables (expected on the left)"
fi

# OcuRush's own cubes, compiled after the custom objects existed, were built by the install: each latest
# build is a finished build of 0 facts, since no record has been written.
OWN_CUBES="OcuRushEventCube OcuRushLedgerCube OcuRushHumidityCube"
want_own=$(for c in $OWN_CUBES; do printf 'own-cube-built %s=0\n' "$c"; done)
built_own=$(for c in $OWN_CUBES; do
  printf '%s\n' \
    "Set rs=##class(%SQL.Statement).%ExecDirect(,\"SELECT TOP 1 CubeSize FROM %DeepSee_CubeManager.CubeEvent WHERE CubeKey=? AND CubeEvent=? ORDER BY ID DESC\",\$ZConvert(\"$c\",\"U\"),\"build\")" \
    "Write \"own-cube-built $c=\",\$Select(rs.%Next():rs.CubeSize,1:\"none\"),!"
done | { cat; echo 'Halt'; } | session 2>&1 | grep '^own-cube-built ')
printf '%s\n' "$built_own"
if [ "$built_own" != "$want_own" ]; then
  diff <(printf '%s\n' "$want_own") <(printf '%s\n' "$built_own") >&2
  fail "OcuRush's own cubes' latest builds are not 0 facts each (expected on the left)"
fi

# The three custom objects were made by POST /objects through the gateway as the service user (call log rows);
# no other POST to the data model API (an attribute add) was sent.
object_posts() {
  printf '%s\n' \
    'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Method=? AND Path %STARTSWITH ? AND Status=200","POST","/api/SC/scmodel/v1/")' \
    'Do rs.%Next()' \
    'Write "object-posts=",rs.%GetData(1),!' \
    'Halt' | session 2>&1 | sed -n 's/^object-posts=//p' | tr -d '\r'
}
[ "$(object_posts)" = 3 ] || fail "the call log does not hold exactly 3 answered POSTs to /api/SC/scmodel/v1/ (the three objects)"
echo "custom objects: 3 answered POSTs to the data model API in the call log"

config=$(printf '%s\n' 'Write "config=",##class(OcuRush.Engine.Config).Root(),"|",##class(OcuRush.Engine.Config).Profile(),!' 'Halt' | session 2>&1 | grep '^config=')
[ "$config" = "config=/opt/ocurush/|local" ] || fail "the config holds '$config'; expected config=/opt/ocurush/|local"
echo "$config"

# The HTTP surface, read from the host with no credentials: health, the not-found error, the
# placeholder page and the refused paths.
session_sys() {
  docker compose -f "$REPO/docker-compose.yml" -p "$NAME" exec -T iris iris session IRIS -U %SYS
}

version=$(printf '%s\n' 'Write "version=",##class(OcuRush.Engine.Config).Version(),!' 'Halt' | session 2>&1 | sed -n 's/^version=//p' | tr -d '\r')
[ -n "$version" ] || fail "cannot read the version from OcuRush.Engine.Config"

PORT=$(docker compose -f "$REPO/docker-compose.yml" -p "$NAME" port iris 52773 | head -1 | sed 's/.*://')
[[ $PORT =~ ^[0-9]+$ ]] || fail "cannot read the web port of $NAME"
BASE=http://127.0.0.1:$PORT

# fetch <path>: sets CODE, CTYPE, COOKIES (count of Set-Cookie headers) and BODY.
fetch() {
  CODE=$(curl -s --max-time 30 --path-as-is -D "$SCRATCH/.http-headers" -o "$SCRATCH/.http-body" -w '%{http_code}' "$BASE$1") || fail "no answer from $BASE$1"
  CTYPE=$(grep -i '^content-type:' "$SCRATCH/.http-headers" | head -1 | tr -d '\r' | sed 's/^[^:]*: *//')
  COOKIES=$(grep -ic '^set-cookie:' "$SCRATCH/.http-headers")
  BODY=$(cat "$SCRATCH/.http-body")
}

fetch /ocurush/api/health
[ "$CODE" = 200 ] || fail "GET /ocurush/api/health answered $CODE; expected 200 with no credentials"
case $CTYPE in application/json*) ;; *) fail "GET /ocurush/api/health answered the content type '$CTYPE'";; esac
[ "$COOKIES" -eq 0 ] || fail "GET /ocurush/api/health set a cookie"
[ "$BODY" = "{\"status\":\"ok\",\"version\":\"$version\"}" ] || fail "GET /ocurush/api/health answered '$BODY'"
echo "http: /ocurush/api/health 200 $BODY, no cookie"

# The workflow's step 4 on this stack: no argument; COMPOSE_PROJECT_NAME names the project.
health_line=$(cd "$SCRATCH" && COMPOSE_PROJECT_NAME=$NAME bash ci/health-check.sh) || fail "ci/health-check.sh failed on $NAME"
echo "$health_line"

fetch /ocurush/api/nosuch
[ "$CODE" = 404 ] || fail "GET /ocurush/api/nosuch answered $CODE; expected 404"
[ "$(printf '%s' "$BODY" | jq -r '.error.code')" = not-found ] || fail "GET /ocurush/api/nosuch answered '$BODY'"
echo "http: /ocurush/api/nosuch 404 not-found"

CODE=$(curl -s --max-time 30 -X POST -d '' -o "$SCRATCH/.http-body" -w '%{http_code}' "$BASE/ocurush/api/health") || fail "no answer from POST $BASE/ocurush/api/health"
[ "$CODE" = 405 ] || fail "POST /ocurush/api/health answered $CODE; expected 405"
[ "$(jq -r '.error.code' "$SCRATCH/.http-body")" = method-not-allowed ] || fail "POST /ocurush/api/health answered '$(cat "$SCRATCH/.http-body")'"
echo "http: POST /ocurush/api/health 405 method-not-allowed"

for path in /ocurush/ /ocurush/index.html; do
  fetch "$path"
  [ "$CODE" = 200 ] || fail "GET $path answered $CODE; expected 200 with no credentials"
  case $CTYPE in text/html*) ;; *) fail "GET $path answered the content type '$CTYPE'";; esac
  [ "$COOKIES" -eq 0 ] || fail "GET $path set a cookie"
  printf '%s' "$BODY" | grep -q '<h1><span>Ocu</span><span>Rush</span></h1>' || fail "GET $path did not answer the page"
  echo "http: $path 200 $CTYPE"
done

for path in /ocurush/missing.js /ocurush/../x; do
  fetch "$path"
  [ "$CODE" = 404 ] || fail "GET $path answered $CODE; expected 404"
  echo "http: $path 404"
done

unknown=$(printf '%s\n' \
  'Set sc=##class(Security.Users).Get("UnknownUser",.p)' \
  'Write "unknown-user=",p("Enabled"),"|",p("ChangePassword"),"|",p("Roles"),!' \
  'Halt' | session_sys 2>&1 | sed -n 's/^unknown-user=//p' | tr -d '\r')
[ "$unknown" = "1|0|" ] || fail "UnknownUser reads '$unknown'; expected 1|0| (Enabled, ChangePassword, no roles)"
echo "UnknownUser: Enabled 1, ChangePassword 0, no roles"

# OcuRush Workflow creates its role when the production starts; allow 30 s.
role=0
for _ in $(seq 1 30); do
  role=$(printf '%s\n' 'Write "role=",##class(OcuRush.Test.Production).WorkflowRoleInstalled("OcuRush Workflow"),!' 'Halt' | session 2>&1 | sed -n 's/^role=//p' | tr -d '\r')
  [ "$role" = 1 ] && break
  sleep 1
done
[ "$role" = 1 ] || fail "the workflow role 'OcuRush Workflow' does not exist 30 s after the install"
echo "workflow role: OcuRush Workflow exists"

second=$(printf '%s\n' \
  'Set sc=##class(OcuRush.Install.Installer).Run("/opt/ocurush/","local")' \
  'Write "second-run=",$Select(sc:"ok",1:$System.Status.GetOneStatusText(sc)),!' \
  'Halt' | session 2>&1)
printf '%s\n' "$second" | grep -E '^(Kit|Install|Service user|BI|Objects|Cubes|Production|Web|Season|Snapshot|Game):'
printf '%s\n' "$second" | grep -qx 'second-run=ok' || fail "the second run did not succeed: $(printf '%s\n' "$second" | grep '^second-run=')"
printf '%s\n' "$second" | grep -q 'already loaded; nothing to do' || fail "the second run did not say the kit is already loaded with nothing to do"
printf '%s\n' "$second" | tr -d '\r' | grep -qx "Season: rush-week active; dataset $HASH12 already loaded" || fail "the second run did not report 'Season: rush-week active; dataset $HASH12 already loaded'"
printf '%s\n' "$second" | tr -d '\r' | grep -qx "Snapshot: dataset $HASH12 already taken" || fail "the second run did not report 'Snapshot: dataset $HASH12 already taken'"
printf '%s\n' "$second" | tr -d '\r' | grep -qE '^Warm: one game of [a-z0-9-]+ played in [0-9]+\.[0-9] s; new game, run 3, at the starting fingerprint$' || fail "the second run did not report 'Warm: one game of <season> played in <n.n> s; new game, run 3, at the starting fingerprint'"
printf '%s\n' "$second" | tr -d '\r' | grep -qE '^Game: new game, run 2, day 0 \(2026-12-11\) in [0-9]+\.[0-9] s$' || fail "the second run did not report 'Game: new game, run 2, day 0 (2026-12-11) in <n.n> s'"
printf '%s\n' "$second" | grep -q 'fetched 0 files' || fail "the second run fetched files again"
printf '%s\n' "$second" | grep -q '^Service user: ocurushsvc ready' || fail "the second run did not report 'Service user: ocurushsvc ready'"
holds=$(holds_password /tmp/ocurush-second.log "$second") || fail "cannot check the second run's output for the service user's password"
[ "$holds" = 0 ] || fail "the second run's output holds the service user's password"
echo "second run output holds the service user's password: 0"
for step in BI Objects Production Web; do
  printf '%s\n' "$second" | grep -q "^$step: unchanged" || fail "the second run did not report '$step: unchanged'"
done
printf '%s\n' "$second" | grep -q '^Objects: unchanged (RushEvent, RushLedger, HumidityReading)' || fail "the second run did not name the three objects as unchanged"
printf '%s\n' "$second" | grep -q '^Cubes: compiled 3 classes; built OcuRushEventCube 0, OcuRushLedgerCube 0, OcuRushHumidityCube 0 facts' || fail "the second run did not rebuild the three cubes at 0 facts"
[ "$(object_posts)" = 3 ] || fail "the second run sent another POST to /api/SC/scmodel/v1/"
[ "$(report)" = "$counts" ] || fail "the row counts changed after the second run"
[ "$(active_report)" = "$active" ] || fail "Active.Report() changed after the second run"
echo "second run: ok, counts unchanged"
check_kpi "after the second run"

# DW-51: an activation that stops after its rows loaded keeps its record and takes no snapshot; the installer's next
# run resumes it. One session: hold a cube's lock, delete the season's twenty rows (the lines of a truck or an order before the truck or the order),
# kill the record and the snapshot, activate (it must fail on the lock), let go.
rush_rows='"supplyshipmentlines/RW-SS-001-10","supplyshipmentlines/RW-SS-002-10","supplyshipmentlines/RW-SS-003-10","supplyshipmentlines/RW-SS-004-10","supplyshipments/RW-SS-001","supplyshipments/RW-SS-002","supplyshipments/RW-SS-003","supplyshipments/RW-SS-004","purchaseorderlines/RW-PO-001-10","purchaseorderlines/RW-PO-002-10","purchaseorderlines/RW-PO-003-10","purchaseorderlines/RW-PO-004-10","purchaseorders/RW-PO-001","purchaseorders/RW-PO-002","purchaseorders/RW-PO-003","purchaseorders/RW-PO-004","productinventories/RW-LOT-001","productinventories/RW-LOT-002","demandplans/RW-DP-001","demandplans/RW-DP-002"'
stopped=$(printf '%s\n' \
  'Set sc=##class(OcuRush.Test.SynchDouble).Start("SalesShipmentCube",0,120)' \
  'Write "hold=",$Select(sc:"ok",1:"no"),!' \
  'Set ok=1 For p='"$rush_rows"' Set sc=##class(OcuRush.Product.Gateway).Rest("DELETE","/api/SC/scdata/v1/"_p) If $System.Status.IsError(sc) Set ok=0' \
  'Write "delete=",$Select(ok:"ok",1:"no"),!' \
  'Kill ^OcuRush.Season,^OcuRush.Snapshot' \
  'Set sc=##class(OcuRush.Install.Installer).ActivateSeason("rush-week")' \
  'Write "activate=",$Select(sc:"ok",1:"failed"),!' \
  'Set sc=##class(OcuRush.Test.SynchDouble).Stop("SalesShipmentCube")' \
  'Write "stop=",$Select(sc:"ok",1:"no"),!' \
  'Write "record=",##class(OcuRush.Season.Active).Id(),"|snapshot=[",##class(OcuRush.Engine.Snapshot).Dataset(),"]",!' \
  'Halt' | session 2>&1 | tr -d '\r' | grep -E '^(hold|delete|activate|stop|record)=')
printf '%s\n' "$stopped"
[ "$stopped" = "$(printf 'hold=ok\ndelete=ok\nactivate=failed\nstop=ok\nrecord=rush-week|snapshot=[]')" ] || fail "the stopped activation did not leave the record kept and no snapshot"
third=$(printf '%s\n' \
  'Set sc=##class(OcuRush.Install.Installer).Run("/opt/ocurush/","local")' \
  'Write "third-run=",$Select(sc:"ok",1:$System.Status.GetOneStatusText(sc)),!' \
  'Halt' | session 2>&1 | tr -d '\r')
printf '%s\n' "$third" | grep -E '^(Kit|Install|Season|Snapshot|Game):'
printf '%s\n' "$third" | grep -qx 'third-run=ok' || fail "the run after the stopped activation did not succeed: $(printf '%s\n' "$third" | grep '^third-run=')"
printf '%s\n' "$third" | grep -qx 'Kit: already loaded; the product cubes are not built yet' || fail "the run after the stopped activation did not say 'Kit: already loaded; the product cubes are not built yet'"
printf '%s\n' "$third" | grep -qx 'Kit: product cubes built' || fail "the run after the stopped activation did not build the product cubes"
printf '%s\n' "$third" | grep -qx "Season: rush-week active; dataset $HASH12 already loaded" || fail "the run after the stopped activation did not report the season as already loaded"
printf '%s\n' "$third" | grep -qE "^Snapshot: taken for dataset $HASH12 \(SC_Data\.ProductInventory 122 rows, SC_Data\.SupplyShipment 114 rows\)$" || fail "the run after the stopped activation did not take the snapshot"
printf '%s\n' "$third" | tr -d '\r' | grep -qE '^Warm: one game of [a-z0-9-]+ played in [0-9]+\.[0-9] s; new game, run 4, at the starting fingerprint$' || fail "the run after the stopped activation did not report 'Warm: ... new game, run 4, at the starting fingerprint'"
printf '%s\n' "$third" | grep -qE '^Game: new game, run 3, day 0 \(2026-12-11\) in [0-9]+\.[0-9] s$' || fail "the run after the stopped activation did not start 'Game: new game, run 3'"
[ "$(report)" = "$counts" ] || fail "the row counts changed after the stopped activation and its resume"
[ "$(active_report)" = "$active" ] || fail "Active.Report() changed after the stopped activation and its resume"
echo "stopped activation: resumed, run 3, counts and Active.Report() unchanged"

# The README's removal command takes the built image away (checked before the cleanup's own removal).
REMOVE='docker compose down --rmi local'
grep -qxF "$REMOVE" "$REPO/README.md" || fail "README.md does not show the command: $REMOVE"
(cd "$SCRATCH" && COMPOSE_PROJECT_NAME=$NAME bash -c "$REMOVE") >/dev/null 2>&1 || fail "the README's removal command failed"
if docker image inspect "$NAME-iris" >/dev/null 2>&1; then
  fail "the README's removal command left the image $NAME-iris"
fi
echo "removal command: image gone"
echo "install-test: ok, elapsed=$elapsed"
