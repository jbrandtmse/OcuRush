#!/usr/bin/env bash
# The install test: runs the README's marked install block verbatim, in a scratch copy of
# the files git would track (git ls-files -co --exclude-standard), as project
# ocr-<OCR_STORY_KEY|gate>-install with OCURUSH_WEB_PORT empty and OCURUSH_PROFILE unset.
# Prints elapsed=<seconds>, whether the install step ran, the 17 row counts, and the
# result of running the installer a second time. Fails on any miss, on a missing README
# marker, or when the install takes longer than 360 seconds (twice AD-17's 3 minutes).
# The project and its built image are removed on exit, also on failure.
# Needs: docker with the compose plugin, git, jq, tar.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
STACK="$REPO/ci/stack.sh"
KEY=${OCR_STORY_KEY:-gate}
NAME=ocr-$KEY-install
LIMIT=360
SCRATCH=

cleanup() {
  local rc=$?
  trap - EXIT INT TERM
  bash "$STACK" down "$NAME" >&2 || rc=1
  [ -n "$SCRATCH" ] && rm -rf "$SCRATCH"
  exit "$rc"
}

fail() {
  echo "install-test: $*" >&2
  exit 1
}

command -v jq >/dev/null || fail "jq is required"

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

LOG="$SCRATCH.install.log"
start=$(date +%s)
(
  cd "$SCRATCH" || exit 1
  unset OCURUSH_PROFILE
  export OCURUSH_WEB_PORT=
  export COMPOSE_PROJECT_NAME=$NAME
  export OCURUSH_INSTALL_STAMP="stamp-$(date +%s)-$$"
  bash -c "$BLOCK"
) >"$LOG" 2>&1
rc=$?
elapsed=$(($(date +%s) - start))
echo "elapsed=$elapsed"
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

# The product's ProductInventory cube holds one fact per row of its source table.
want=$(printf '%s\n' "$expected" | awk '$2 == "SC_Data.ProductInventory" { print $3 }')
facts=$(printf '%s\n' \
  'Set fc=##class(%DeepSee.Utils).%GetCubeFactClass("ProductInventoryCube")' \
  'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM "_$Replace($Piece(fc,".",1,*-1),".","_")_"."_$Piece(fc,".",*))' \
  'Do rs.%Next() Write "cube-facts=",rs.%GetData(1),!' \
  'Halt' | session 2>&1 | grep '^cube-facts=')
[ "$facts" = "cube-facts=$want" ] || fail "the ProductInventory cube holds '$facts'; expected cube-facts=$want"
echo "$facts"

config=$(printf '%s\n' 'Write "config=",##class(OcuRush.Engine.Config).Root(),"|",##class(OcuRush.Engine.Config).Profile(),!' 'Halt' | session 2>&1 | grep '^config=')
[ "$config" = "config=/opt/ocurush/|local" ] || fail "the config holds '$config'; expected config=/opt/ocurush/|local"
echo "$config"

second=$(printf '%s\n' \
  'Set sc=##class(OcuRush.Install.Installer).Run("/opt/ocurush/","local")' \
  'Write "second-run=",$Select(sc:"ok",1:$System.Status.GetOneStatusText(sc)),!' \
  'Halt' | session 2>&1)
printf '%s\n' "$second" | grep -E '^(Kit|Install):'
printf '%s\n' "$second" | grep -qx 'second-run=ok' || fail "the second run did not succeed: $(printf '%s\n' "$second" | grep '^second-run=')"
printf '%s\n' "$second" | grep -q 'already loaded' || fail "the second run did not say the kit is already loaded"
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
