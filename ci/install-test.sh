#!/usr/bin/env bash
# The install test: runs the README's marked install block verbatim, in a scratch copy of
# the files git would track (git ls-files -co --exclude-standard), as project
# ocr-<OCR_STORY_KEY|gate>-install with OCURUSH_WEB_PORT empty and OCURUSH_PROFILE unset.
# The pinned base image is pulled first, so the clock starts after the pull (AD-17).
# Prints elapsed=<seconds>, whether the install step ran, the 17 row counts, the size each
# product cube over a kit table had after its latest build, the stored root and profile, and the result
# of running the installer a second time; then runs the README's removal command and checks
# that the built image is gone. Fails on any miss, on a missing README marker, or when the
# install takes longer than its limit: the install is stopped when it passes the limit.
# OCR_INSTALL_LIMIT: the limit in seconds (default 360, twice AD-17's 3 minutes).
# The project and its built image are removed on exit, also on failure, and the test fails
# when a container, network, volume or built image of the project is left after that.
# Needs: docker with the compose plugin, git, jq, tar, pgrep.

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

# The README's block: the lines between the markers, without the code fences.
BLOCK=$(awk '
  /<!-- install-commands -->/ { on = 1; next }
  /<!-- \/install-commands -->/ { on = 0; next }
  on && !/^```/ { print }
' "$REPO/README.md")
[ -n "$BLOCK" ] || fail "README.md has no block between <!-- install-commands --> and <!-- /install-commands -->"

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
rm -f "$LOG"
[ "$elapsed" -le "$LIMIT" ] || fail "the install took $elapsed s; the limit is $LIMIT s"

session() {
  docker compose -f "$REPO/docker-compose.yml" -p "$NAME" exec -T iris iris session IRIS -U SC
}

# <file> <table> <rows> from the manifest, one line per kit file.
expected=$(grep -E '^    \{"file"' "$REPO/src/OcuRush/Install/KitManifest.cls" \
  | sed 's/,$//' | jq -r '"\(.file) \(.table) \(.rows)"') || fail "cannot read the manifest"
[ "$(printf '%s\n' "$expected" | grep -c .)" -eq 17 ] || fail "the manifest does not list 17 files"

report() {
  printf '%s\n' 'Do ##class(OcuRush.Install.Kit).Report()' 'Halt' | session 2>&1 | grep -E '^[A-Za-z]+\.csv SC_Data\.[A-Za-z]+ [0-9]+$'
}

counts=$(report)
printf '%s\n' "$counts"
if [ "$counts" != "$expected" ]; then
  diff <(printf '%s\n' "$expected") <(printf '%s\n' "$counts") >&2
  fail "the row counts differ from the manifest (expected on the left)"
fi
echo "counts: 17 tables match the manifest"

# Each product cube built over a kit table was rebuilt by the install: its latest build in
# IRIS BI's cube event log left it at one fact per row of that table. The cubes' fact counts
# alone would not show the rebuild, since the product's minute task also syncs them.
CUBES="ProductInventory SalesOrder SalesOrderLine SalesShipment SupplyShipment"
want=$(for c in $CUBES; do
  printf '%s\n' "$expected" | awk -v t="SC_Data.$c" -v c="$c" '$2 == t { print "cube-built " c "Cube=" $3 }'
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

config=$(printf '%s\n' 'Write "config=",##class(OcuRush.Engine.Config).Root(),"|",##class(OcuRush.Engine.Config).Profile(),!' 'Halt' | session 2>&1 | grep '^config=')
[ "$config" = "config=/opt/ocurush/|local" ] || fail "the config holds '$config'; expected config=/opt/ocurush/|local"
echo "$config"

second=$(printf '%s\n' \
  'Set sc=##class(OcuRush.Install.Installer).Run("/opt/ocurush/","local")' \
  'Write "second-run=",$Select(sc:"ok",1:$System.Status.GetOneStatusText(sc)),!' \
  'Halt' | session 2>&1)
printf '%s\n' "$second" | grep -E '^(Kit|Install):'
printf '%s\n' "$second" | grep -qx 'second-run=ok' || fail "the second run did not succeed: $(printf '%s\n' "$second" | grep '^second-run=')"
printf '%s\n' "$second" | grep -q 'already loaded; nothing to do' || fail "the second run did not say the kit is already loaded with nothing to do"
printf '%s\n' "$second" | grep -q 'fetched 0 files' || fail "the second run fetched files again"
[ "$(report)" = "$counts" ] || fail "the row counts changed after the second run"
echo "second run: ok, counts unchanged"

# The README's removal command takes the built image away (checked before the cleanup's own removal).
REMOVE='docker compose down --rmi local'
grep -qxF "$REMOVE" "$REPO/README.md" || fail "README.md does not show the command: $REMOVE"
(cd "$SCRATCH" && COMPOSE_PROJECT_NAME=$NAME bash -c "$REMOVE") >/dev/null 2>&1 || fail "the README's removal command failed"
if docker image inspect "$NAME-iris" >/dev/null 2>&1; then
  fail "the README's removal command left the image $NAME-iris"
fi
echo "removal command: image gone"
echo "install-test: ok, elapsed=$elapsed"
