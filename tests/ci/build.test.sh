#!/usr/bin/env bash
# Build checks that need scratch trees (the repository itself is never modified):
#  - the build context: a scratch tree with the repository's .dockerignore, a CSV, a
#    web/dist file, a .DS_Store and files outside the allow-list is copied into an image
#    (COPY . /ctx, from the pinned base image) and listed; the junk and the files outside
#    src/, content/, web/ and the Dockerfile are absent and the installer class is there;
#  - the hash-mismatch build: a scratch copy of the repository whose manifest holds a
#    wrong hash for locations.csv fails to build, and the output names that file.
# Needs: docker with the compose plugin, git, tar. Starts only the image
# ocr-1-2-ctxprobe:local and the project ocr-1-2-buildtest-badhash; removes both on exit.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO" || exit 1
STACK="$REPO/ci/stack.sh"
PROBE_IMAGE=ocr-1-2-ctxprobe:local
BAD_PROJECT=ocr-1-2-buildtest-badhash
PIN=$(sed -n 's/^FROM //p' Dockerfile)
WORK=$(mktemp -d) || exit 1

cleanup() {
  docker image rm "$PROBE_IMAGE" >/dev/null 2>&1
  bash "$STACK" down "$BAD_PROJECT" >/dev/null 2>&1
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
mkdir -p "$CTX/content" "$CTX/web/dist" "$CTX/src/OcuRush/Install" "$CTX/docs" || exit 1
cp "$REPO/.dockerignore" "$CTX/.dockerignore"
cp "$REPO/src/OcuRush/Install/Installer.cls" "$CTX/src/OcuRush/Install/Installer.cls"
printf 'a,b\n1,2\n' >"$CTX/content/x.csv"
printf 'x\n' >"$CTX/web/dist/a.js"
printf 'x\n' >"$CTX/src/OcuRush/.DS_Store"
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
check "the context has no CSV" listing_lacks '\.csv$'
check "the context has no web/dist file" listing_lacks 'web/dist'
check "the context has no .DS_Store" listing_lacks '\.DS_Store'
check "the context has no README or docs file" listing_lacks '/ctx/\(README\|docs\)'

# --- Hash mismatch -----------------------------------------------------------
BAD=$WORK/badhash
mkdir -p "$BAD" || exit 1
copy_tracked "$BAD"
MANIFEST=$BAD/src/OcuRush/Install/KitManifest.cls
sed -i.bak 's/"sha256": "d11d1ab7/"sha256": "0000000a/' "$MANIFEST"
cmp -s "$MANIFEST" "$MANIFEST.bak" && { echo "FAIL could not alter the manifest"; exit 1; }
OUT=$(cd "$BAD" && OCURUSH_WEB_PORT= docker compose -p "$BAD_PROJECT" build 2>&1)
RC=$?
check "a manifest hash that differs from the fetched bytes fails the build (exit $RC)" test "$RC" -ne 0
check "the failure names locations.csv and says it does not match the manifest" out_has 'locations\.csv does not match the manifest|locations\.csv.*does not match'
no_image_left() { ! docker image inspect "$BAD_PROJECT-iris" >/dev/null 2>&1; }
check "no image of the failed build is left" no_image_left

finish
