#!/usr/bin/env bash
# Checks of the IPM package's files (Story 8.1): module.xml, ci/ipm-compose.yml and ci/ipm-test.sh, read as text. No Docker and no instance.
#   - module.xml's Version is Config.VERSION, its Defaults hold NoTransaction 1, and it holds exactly one Resource;
#   - its FileCopy source folders are the folders of src/OcuRush/ without the folder the Installer's TESTONLY names, plus content/ and web/, each copied
#     to the same place under ${mgrdir}ocurush/;
#   - nothing in it names Test or the test probe application;
#   - its Invoke calls OcuRush.Install.Installer.Run in the Activate phase, after it, with the arguments ${mgrdir}ocurush/, local and 1;
#   - ci/ipm-compose.yml's image is the Dockerfile's FROM line;
#   - ci/ipm-test.sh pins the IPM release URL and its SHA-256;
#   - ci/ipm-test.sh and ci/install-test.sh each read TESTONLY from Installer.cls with the same sed as the Dockerfile and ci/demo-test.sh, and name no test folder
#     themselves (DW-277).
# Each check of the module is also run on a copy that breaks it, and must fail there: a module that copies Test/, one that misses a source folder, one without
# NoTransaction, one with a second Resource, one with other Invoke arguments. A copy of each script with the literal test folder put back fails its check.
# Needs: bash, awk, grep, sed, sort, diff, paste, mktemp and git.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO" || exit 1

MODULE=module.xml
WORK=$(mktemp -d) || exit 1
trap 'rm -rf "$WORK"' EXIT

TESTONLY=$(sed -n 's/^Parameter TESTONLY = "\([^"]*\)";.*/\1/p' src/OcuRush/Install/Installer.cls)
VERSION=$(sed -n 's/^Parameter VERSION = "\([^"]*\)";.*/\1/p' src/OcuRush/Engine/Config.cls)

# The source folders of the package: the folders of src/OcuRush/ but the test-only one, then content/ and web/, one per line, sorted.
want_folders() {
  { for d in src/OcuRush/*/; do
      d=${d%/}
      [ "${d##*/}" = "$TESTONLY" ] || echo "src/OcuRush/${d##*/}/"
    done
    echo content/
    echo web/
  } | sort
}

# have_folders <module>: the Name of each FileCopy, one per line, sorted.
have_folders() { sed -n 's/^ *<FileCopy Name="\([^"]*\)".*/\1/p' "$1" | sort; }

has_testonly_parameter() { [ -n "$TESTONLY" ] && [ -d "src/OcuRush/$TESTONLY" ]; }
check "the Installer's TESTONLY names a folder of src/OcuRush/" has_testonly_parameter

has_version() { [ -n "$VERSION" ] && [ "$(sed -n 's/^ *<Version>\(.*\)<\/Version>$/\1/p' "$1")" = "$VERSION" ]; }
has_no_transaction() { grep -q '^ *<Parameter Name="NoTransaction">1</Parameter>$' "$1" && sed -n '/<Defaults>/,/<\/Defaults>/p' "$1" | grep -q 'NoTransaction'; }
has_one_resource() { [ "$(grep -c '<Resource ' "$1")" -eq 1 ] && grep -q '^ *<Resource Name="OcuRush.Install.Installer.CLS"/>$' "$1"; }
copies_the_folders() {
  local want have
  want=$(want_folders)
  have=$(have_folders "$1")
  [ "$want" = "$have" ] || { diff <(printf '%s\n' "$want") <(printf '%s\n' "$have"); return 1; }
  # Each folder goes to the same place under the installed root.
  [ "$(grep -c '<FileCopy ' "$1")" -eq "$(printf '%s\n' "$want" | grep -c .)" ] || return 1
  ! grep '<FileCopy ' "$1" | grep -v -E 'Name="([^"]*)" Target="\$\{mgrdir\}ocurush/\1"/>$'
}
names_no_test() { ! grep -E 'Test|test-probe' "$1"; }
invokes_run() {
  local block
  block=$(sed -n '/<Invoke /,/<\/Invoke>/p' "$1")
  [ "$(printf '%s\n' "$block" | grep -c '<Invoke ')" -eq 1 ] &&
    printf '%s\n' "$block" | grep -q '<Invoke Class="OcuRush.Install.Installer" Method="Run" Phase="Activate" When="After">' &&
    [ "$(printf '%s\n' "$block" | sed -n 's/^ *<Arg>\(.*\)<\/Arg>$/\1/p' | paste -s -d'|' -)" = '${mgrdir}ocurush/|local|1' ]
}
declare -a CHECKS=(has_version has_no_transaction has_one_resource copies_the_folders names_no_test invokes_run)
DESCRIPTIONS=(
  "module.xml's Version is Config.VERSION"
  "module.xml's Defaults hold NoTransaction 1"
  "module.xml holds exactly one Resource, the Installer"
  "module.xml copies the source folders of src/OcuRush/ without the test-only folder, content/ and web/, each to the same place under the installed root"
  "module.xml names no Test and no test probe"
  "module.xml's Invoke runs OcuRush.Install.Installer.Run after the Activate phase with the arguments \${mgrdir}ocurush/, local and 1"
)
for i in "${!CHECKS[@]}"; do
  check "${DESCRIPTIONS[$i]}" "${CHECKS[$i]}" "$MODULE"
done

# The same checks on copies that break one thing each: the check named must fail on its copy.
breaks() {
  local fn=$1 copy=$2
  ! "$fn" "$copy" >/dev/null 2>&1
}
first_folder=$(have_folders "$MODULE" | grep '^src/OcuRush/' | head -1)
awk -v t="$TESTONLY" '/<FileCopy Name="content\/"/ { print "      <FileCopy Name=\"src/OcuRush/" t "/\" Target=\"${mgrdir}ocurush/src/OcuRush/" t "/\"/>" } { print }' "$MODULE" >"$WORK/test-folder.xml"
grep -v -F "Name=\"$first_folder\"" "$MODULE" >"$WORK/missing-folder.xml"
grep -v 'NoTransaction' "$MODULE" >"$WORK/no-transaction.xml"
awk '{ print } /<Resource Name="OcuRush.Install.Installer.CLS"\/>/ { print "      <Resource Name=\"OcuRush.Engine.Config.CLS\"/>" }' "$MODULE" >"$WORK/two-resources.xml"
sed 's|<Arg>local</Arg>|<Arg>demo</Arg>|' "$MODULE" >"$WORK/other-args.xml"
sed 's|<Arg>1</Arg>|<Arg>0</Arg>|' "$MODULE" >"$WORK/no-package.xml"
sed 's|<Version>[^<]*</Version>|<Version>9.9.9</Version>|' "$MODULE" >"$WORK/other-version.xml"
check "a module that copies the test-only folder fails the folder check" breaks copies_the_folders "$WORK/test-folder.xml"
check "a module that copies the test-only folder fails the no-Test check" breaks names_no_test "$WORK/test-folder.xml"
check "a module that misses a source folder fails the folder check" breaks copies_the_folders "$WORK/missing-folder.xml"
check "a module without NoTransaction fails the transaction check" breaks has_no_transaction "$WORK/no-transaction.xml"
check "a module with a second Resource fails the Resource check" breaks has_one_resource "$WORK/two-resources.xml"
check "a module that calls Run with another profile fails the Invoke check" breaks invokes_run "$WORK/other-args.xml"
check "a module that calls Run without the package flag fails the Invoke check" breaks invokes_run "$WORK/no-package.xml"
check "a module of another version fails the version check" breaks has_version "$WORK/other-version.xml"

compose_image_is_the_pin() {
  local pin image
  pin=$(sed -n 's/^FROM \([^ ]*\).*/\1/p' Dockerfile | head -1)
  image=$(sed -n 's/^ *image: *//p' ci/ipm-compose.yml)
  [ -n "$pin" ] && [ "$pin" = "$image" ]
}
check "ci/ipm-compose.yml's image is the Dockerfile's FROM line" compose_image_is_the_pin

compose_binds_to_localhost() {
  grep -q '^ *- "127.0.0.1::52773"$' ci/ipm-compose.yml && [ "$(grep -c '^ *- "' ci/ipm-compose.yml)" -eq 1 ]
}
check "ci/ipm-compose.yml publishes only the web port, on 127.0.0.1" compose_binds_to_localhost

script_pins_ipm() {
  grep -q '^IPM_URL=https://github.com/intersystems/ipm/releases/download/v0.10.11/zpm-0.10.11.xml$' ci/ipm-test.sh &&
    grep -q '^IPM_SHA256=9dcb6a893183e70ad4d128921ef356adece9994c0773bef595de541e7e9599a4$' ci/ipm-test.sh
}
check "ci/ipm-test.sh pins the IPM 0.10.11 release URL and its SHA-256" script_pins_ipm

# reads_testonly <script>: the script reads the one parameter, TESTONLY, with the sed of the Dockerfile, and names no test folder (OcuRush/Test, or /Test not followed by a letter).
reads_testonly() {
  grep -qF 'sed -n '"'"'s/^Parameter TESTONLY = "\([^"]*\)";.*/\1/p'"'"' ' "$1" && ! grep -qE 'OcuRush/Test|/Test([^A-Za-z]|$)' "$1"
}
check "ci/ipm-test.sh reads TESTONLY from Installer.cls and names no test folder" reads_testonly ci/ipm-test.sh
check "ci/install-test.sh reads TESTONLY from Installer.cls and names no test folder" reads_testonly ci/install-test.sh
sed 's|OcuRush/\$TESTONLY|OcuRush/Test|; s|OcuRush/'"'"'"\$TESTONLY"'"'"'|OcuRush/Test|' ci/ipm-test.sh >"$WORK/ipm-literal.sh"
sed 's|OcuRush/'"'"'"\$TESTONLY"'"'"'|OcuRush/Test|; s|OcuRush/\$TESTONLY|OcuRush/Test|g' ci/install-test.sh >"$WORK/install-literal.sh"
check "ci/ipm-test.sh with the literal test folder put back fails the folder check" breaks reads_testonly "$WORK/ipm-literal.sh"
check "ci/install-test.sh with the literal test folder put back fails the folder check" breaks reads_testonly "$WORK/install-literal.sh"

no_ipm_file_in_the_repository() {
  ! git ls-files -co --exclude-standard | grep -i -E '(^|/)zpm[^/]*\.xml$'
}
check "no IPM file is in the repository" no_ipm_file_in_the_repository

finish
