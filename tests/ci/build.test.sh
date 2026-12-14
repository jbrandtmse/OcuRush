#!/usr/bin/env bash
# Build checks that need scratch trees (the repository itself is never modified):
#  - the build context: a scratch tree with the repository's .dockerignore, a CSV, a
#    web/dist file, a .DS_Store and files outside the allow-list is copied into an image
#    (COPY . /ctx, from the pinned base image) and listed; the junk and the files outside
#    src/, content/, web/, tests/contract/ and the Dockerfile are absent, and the installer
#    class and the state shape file are there;
#  - the hash-mismatch build: a scratch copy of the repository whose manifest holds a
#    wrong hash for locations.csv fails to build, and the output names that file;
#  - a class that does not compile: a scratch copy with one broken class under
#    src/OcuRush/ fails to build, and the output says the classes did not compile;
#  - the install test's time limit: a scratch copy of ci/ whose README block outlasts
#    OCR_INSTALL_LIMIT=3 is stopped and the install test fails, saying so.
# Needs: docker with the compose plugin, git, tar, pgrep. Starts only the image
# ocr-1-2-ctxprobe:local and the projects ocr-1-2-buildtest-badhash and
# ocr-1-2-buildtest-broken (the time-limit case starts none); removes them on exit.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO" || exit 1
STACK="$REPO/ci/stack.sh"
PROBE_IMAGE=ocr-1-2-ctxprobe:local
BAD_PROJECT=ocr-1-2-buildtest-badhash
BROKEN_PROJECT=ocr-1-2-buildtest-broken
PIN=$(sed -n 's/^FROM \([^ ]*\).*/\1/p' Dockerfile | head -1)
WORK=$(mktemp -d) || exit 1

cleanup() {
  docker image rm "$PROBE_IMAGE" >/dev/null 2>&1
  bash "$STACK" down "$BAD_PROJECT" >/dev/null 2>&1
  bash "$STACK" down "$BROKEN_PROJECT" >/dev/null 2>&1
  rm -rf "$WORK"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# copy_tracked <folder>: the files git would track, copied into <folder>.
copy_tracked() {
  git ls-files -co --exclude-standard | while IFS= read -r f; do
    [ -e "$f" ] && printf '%s\n' "$f"
  done | tar -cf - -T - | tar -xf - -C "$1"
}

# --- Build context ----------------------------------------------------------
CTX=$WORK/ctx
mkdir -p "$CTX/content" "$CTX/web/dist" "$CTX/src/OcuRush/Install" "$CTX/docs" "$CTX/tests/contract" "$CTX/tests/ci" || exit 1
cp "$REPO/.dockerignore" "$CTX/.dockerignore"
cp "$REPO/src/OcuRush/Install/Installer.cls" "$CTX/src/OcuRush/Install/Installer.cls"
cp "$REPO/tests/contract/state-shape.json" "$CTX/tests/contract/state-shape.json"
printf '#!/usr/bin/env bash\n' >"$CTX/tests/ci/x.sh"
printf 'a,b\n1,2\n' >"$CTX/content/x.csv"
printf 'x\n' >"$CTX/web/dist/a.js"
printf 'x\n' >"$CTX/src/OcuRush/.DS_Store"
mkdir -p "$CTX/src/.vscode" || exit 1
printf 'X=1\n' >"$CTX/web/.env"
printf 'X=1\n' >"$CTX/content/.env.local"
printf '{}\n' >"$CTX/src/.vscode/settings.json"
mkdir -p "$CTX/web/node_modules/m" "$CTX/src/__pycache__" "$CTX/web/.angular" "$CTX/web/src/generated" \
  "$CTX/web/test-results" "$CTX/web/playwright-report" "$CTX/web/dist-gallery" || exit 1
for f in web/node_modules/m/i.js src/__pycache__/m.pyc src/m.pyc web/.angular/c web/src/generated/g.ts \
  web/test-results/r web/playwright-report/p.html web/dist-gallery/g.js web/x.code-workspace src/.memlog.md; do
  printf 'x\n' >"$CTX/$f"
done
printf '# notes\n' >"$CTX/README.md"
printf '# notes\n' >"$CTX/docs/notes.md"
printf 'FROM %s\nCOPY . /ctx\n' "$PIN" >"$CTX/Dockerfile"
if docker build -q -t "$PROBE_IMAGE" "$CTX" >/dev/null 2>&1; then
  LISTING=$(docker run --rm --entrypoint find "$PROBE_IMAGE" /ctx -type f 2>&1)
else
  LISTING=build-failed
fi
listing_has() { grep -q -- "$1" <<<"$LISTING"; }
listing_lacks() { ! grep -q -- "$1" <<<"$LISTING"; }
check "the context has src/OcuRush/Install/Installer.cls" listing_has '^/ctx/src/OcuRush/Install/Installer.cls$'
check "the context has the Dockerfile" listing_has '^/ctx/Dockerfile$'
check "the context has tests/contract/state-shape.json" listing_has '^/ctx/tests/contract/state-shape.json$'
check "the context has no other file under tests/" listing_lacks '/ctx/tests/ci'
check "the context has no CSV" listing_lacks '\.csv$'
check "the context has no web/dist file" listing_lacks 'web/dist'
check "the context has no .DS_Store" listing_lacks '\.DS_Store'
check "the context has no .env file or editor settings" listing_lacks '/\.env\|\.vscode'
check "the context has none of the other ignored outputs" \
  listing_lacks 'node_modules\|__pycache__\|\.pyc$\|\.angular\|/generated/\|test-results\|playwright-report\|dist-gallery\|code-workspace\|memlog'
check "the context has no README or docs file" listing_lacks '/ctx/\(README\|docs\)'

# --- Hash mismatch -----------------------------------------------------------
BAD=$WORK/badhash
mkdir -p "$BAD" || exit 1
copy_tracked "$BAD"
MANIFEST=$BAD/src/OcuRush/Install/KitManifest.cls
sed -i.bak 's/"sha256": "d11d1ab7/"sha256": "0000000a/' "$MANIFEST"
cmp -s "$MANIFEST" "$MANIFEST.bak" && { echo "FAIL could not alter the manifest"; exit 1; }
bash "$STACK" down "$BAD_PROJECT" >/dev/null 2>&1
OUT=$(cd "$BAD" && OCURUSH_WEB_PORT= docker compose -p "$BAD_PROJECT" build 2>&1)
RC=$?
check "a manifest hash that differs from the fetched bytes fails the build (exit $RC)" test "$RC" -ne 0
check "the failure names locations.csv and says it does not match the manifest" out_has 'locations\.csv does not match the manifest|locations\.csv.*does not match'
no_image_left() { ! docker image inspect "$BAD_PROJECT-iris" >/dev/null 2>&1; }
check "no image of the failed build is left" no_image_left

# --- A class that does not compile -------------------------------------------
BROKEN=$WORK/broken
mkdir -p "$BROKEN" || exit 1
copy_tracked "$BROKEN"
printf '%s\n' 'Class OcuRush.Engine.Broken Extends %RegisteredObject' '{' '' 'ClassMethod X()' '{' \
  '    Set x =' '}' '' '}' >"$BROKEN/src/OcuRush/Engine/Broken.cls"
bash "$STACK" down "$BROKEN_PROJECT" >/dev/null 2>&1
OUT=$(cd "$BROKEN" && OCURUSH_WEB_PORT= docker compose -p "$BROKEN_PROJECT" build 2>&1)
RC=$?
check "a class that does not compile fails the build (exit $RC)" test "$RC" -ne 0
check "the failure says OcuRush's classes did not compile" out_has "classes under /opt/ocurush/src/OcuRush/ did not compile"

# --- The install test's time limit -------------------------------------------
SLOW=$WORK/slow
mkdir -p "$SLOW/ci" || exit 1
cp "$REPO"/ci/*.sh "$SLOW/ci/" && cp "$REPO/Dockerfile" "$SLOW/Dockerfile" || exit 1
mkdir -p "$SLOW/src/OcuRush/Install" && cp "$REPO/src/OcuRush/Install/Installer.cls" "$SLOW/src/OcuRush/Install/Installer.cls" || exit 1
printf '%s\n' '# x' '<!-- install-commands -->' '```' 'sleep 47' '```' '<!-- /install-commands -->' >"$SLOW/README.md"
git -C "$SLOW" init -q || exit 1
started=$(date +%s)
OUT=$(cd "$SLOW" && OCR_STORY_KEY=1-2-slowtest OCR_INSTALL_LIMIT=3 bash ci/install-test.sh 2>&1)
RC=$?
took=$(($(date +%s) - started))
check "an install that passes OCR_INSTALL_LIMIT fails the install test (exit $RC)" test "$RC" -ne 0
check "the install test says the install passed its limit and was stopped" out_has 'passed its limit of 3 s and was stopped'
check "the install test stops it within 20 s (took $took s)" test "$took" -lt 20
no_sleep_left() { ! pgrep -f '^sleep 47$' >/dev/null; }
check "the stopped install command is not left running" no_sleep_left

finish
