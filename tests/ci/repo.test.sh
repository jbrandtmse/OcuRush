#!/usr/bin/env bash
# Static repository checks, no container: every published port of
# docker-compose.yml is bound to 127.0.0.1 (with and without OCURUSH_WEB_PORT),
# the compose file has no container_name and no bind mount, *.csv is ignored
# outside tests/**/fixtures/, no CSV is tracked outside fixtures (the BMAD tooling
# folders _bmad/ and .claude/ excepted), and every Structural Seed folder exists
# and is tracked. With OCURUSH_WEB_PORT empty no fixed host port is published.
# The Dockerfile's FROM line is the pinned image and the compose service builds (no image: key).
# The README shows the port override after sudo, never before it (DW-27).
# Needs: docker with the compose plugin, git, jq.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO" || exit 1

compose_json() {
  # compose_json <set|unset|empty|value>: resolved config as JSON.
  case $1 in
    unset) env -u OCURUSH_WEB_PORT docker compose -f docker-compose.yml config --format json ;;
    empty) OCURUSH_WEB_PORT= docker compose -f docker-compose.yml config --format json ;;
    *) OCURUSH_WEB_PORT=$1 docker compose -f docker-compose.yml config --format json ;;
  esac
}

# At least one port is published, and every one has host_ip 127.0.0.1.
ports_on_loopback() {
  compose_json "$1" | jq -e '
    [.services[].ports // [] | .[]] as $p
    | ($p | length) > 0 and ($p | all(.host_ip == "127.0.0.1"))'
}
check "compose ports on 127.0.0.1, OCURUSH_WEB_PORT unset" ports_on_loopback unset
check "compose ports on 127.0.0.1, OCURUSH_WEB_PORT empty" ports_on_loopback empty
check "compose ports on 127.0.0.1, OCURUSH_WEB_PORT=8080" ports_on_loopback 8080

# An empty OCURUSH_WEB_PORT leaves the host port to Docker (what ci/stack.sh uses).
no_fixed_port_when_empty() {
  compose_json empty | jq -e '
    [.services[].ports // [] | .[] | .published] as $p
    | ($p | length) > 0 and ($p | all(. == null))'
}
check "compose publishes no fixed host port when OCURUSH_WEB_PORT is empty" no_fixed_port_when_empty

no_container_name() {
  compose_json unset | jq -e '[.services[] | has("container_name")] | any | not'
}
check "compose sets no container_name" no_container_name

no_bind_mount() {
  compose_json unset | jq -e '[.services[].volumes // [] | .[] | select(.type == "bind")] | length == 0'
}
check "compose has no bind mount" no_bind_mount

IMAGE_PIN=containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3
# The pin is the Dockerfile's FROM line; the service has no image: key (Compose would tag
# the built image with the upstream pin).
image_is_pinned() {
  [ "$(sed -n 's/^FROM //p' Dockerfile)" = "$IMAGE_PIN" ]
}
check "the Dockerfile builds on the pinned image" image_is_pinned

service_builds_without_image_key() {
  compose_json unset | jq -e '.services.iris | has("build") and (has("image") | not)'
}
check "compose builds the iris service and sets no image: beside build:" service_builds_without_image_key

# Neither the caller's environment nor a .env file may supply the value under test.
profile_arg_defaults_to_local() {
  env -u OCURUSH_PROFILE docker compose --env-file /dev/null -f docker-compose.yml config --format json \
    | jq -e '.services.iris.build.args.PROFILE == "local"'
}
check "the PROFILE build argument defaults to local" profile_arg_defaults_to_local

profile_arg_follows_environment() {
  [ "$(OCURUSH_PROFILE=demo docker compose -f docker-compose.yml config --format json | jq -r '.services.iris.build.args.PROFILE')" = demo ]
}
check "the PROFILE build argument follows OCURUSH_PROFILE" profile_arg_follows_environment

# The gate's suites: shell, unit, install, content, paths, contract and browser (an unknown name lists them, runs nothing).
gate_lists_seven_suites() {
  local out
  out=$(bash ci/gate.sh nosuch 2>&1)
  [ "$(printf '%s\n' "$out" | grep -c '^suites: shell unit install content paths contract browser$')" -eq 1 ]
}
check "ci/gate.sh lists the suites shell, unit, install, content, paths, contract and browser" gate_lists_seven_suites

# Each new suite runs its own script (the content suite checks the committed reports and runs no stack).
gate_suites_run_their_scripts() {
  grep -q '^suite_unit() { bash "\$REPO/ci/unit-test.sh"; }$' ci/gate.sh &&
    grep -q '^suite_install() { bash "\$REPO/ci/install-test.sh"; }$' ci/gate.sh &&
    grep -q '^suite_content() {$' ci/gate.sh &&
    grep -q '^suite_paths() { bash "\$REPO/ci/local-paths.sh"; }$' ci/gate.sh &&
    grep -q '^suite_contract() { bash "\$REPO/ci/e2e.sh" contract; }$' ci/gate.sh &&
    grep -q '^suite_browser() { bash "\$REPO/ci/e2e.sh" browser; }$' ci/gate.sh
}
check "ci/gate.sh's unit suite runs ci/unit-test.sh, its install suite ci/install-test.sh, it has a content suite, its paths suite runs ci/local-paths.sh and its contract and browser suites run ci/e2e.sh" gate_suites_run_their_scripts

# The spine's resolved Deferred item says how classes are loaded before Run.
SPINE=_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md
spine_says_how_classes_load() {
  grep -q 'first act is to load and compile every class under `root/src/OcuRush/`' "$SPINE"
}
check "the spine's one-command item says Run loads and compiles the classes first" spine_says_how_classes_load

# The spine's two install-epic questions are answered: the unauthenticated application and the
# persistence of the Ens.Config changes.
spine_unauthenticated_question_resolved() {
  grep -q '^- \*\*Unauthenticated `/ocurush` on a fresh image[^*]*(resolved):\*\*' "$SPINE" &&
    ! grep -q 'the owner decides if it fails' "$SPINE"
}
check "the spine has no open question about the unauthenticated /ocurush" spine_unauthenticated_question_resolved

spine_persistence_resolved() {
  grep -q '^- \*\*How persistent the `Ens.Config` changes are across a production restart (resolved):\*\*' "$SPINE"
}
check "the spine's Ens.Config persistence item says resolved" spine_persistence_resolved

healthcheck_needs_instance_and_web() {
  compose_json unset | jq -e '.services.iris.healthcheck.test | map(tostring) | join(" ") | contains("qlist") and contains("curl")'
}
check "compose healthcheck needs the instance running and its web server answering" healthcheck_needs_instance_and_web

service_is_iris() {
  compose_json unset | jq -e '.services | has("iris")'
}
check "compose service is named iris" service_is_iris

for p in content/x.csv kit/BOM.csv; do
  check "git ignores $p" git check-ignore -q "$p"
done
# git check-ignore exits 1 for "not ignored" and 128 for an error.
not_ignored() {
  git check-ignore -q "$1"
  [ $? -eq 1 ]
}
for p in tests/fixtures/x.csv tests/unit/fixtures/a/b.csv; do
  check "git does not ignore $p" not_ignored "$p"
done

# The BMAD tooling folders (_bmad/, .claude/) track their own configuration CSVs.
no_tracked_csv() {
  local tracked stray
  tracked=$(git ls-files '*.csv') || return 1
  stray=$(printf '%s\n' "$tracked" | grep -v -E '^$|^(_bmad|\.claude)/|^tests/(.*/)?fixtures/')
  [ -z "$stray" ]
}
check "no tracked CSV outside tests fixtures and the BMAD tooling folders" no_tracked_csv

# DW-27: sudo drops a variable set before it, so the README shows the override after sudo.
readme_sudo_form() {
  grep -qxF 'sudo OCURUSH_WEB_PORT=52774 docker compose up -d --build --wait' README.md
}
readme_no_var_before_sudo() {
  ! grep -qE 'OCURUSH_WEB_PORT=[0-9]* +sudo' README.md
}
check "README shows the port override after sudo" readme_sudo_form
check "README never puts the port variable before sudo" readme_no_var_before_sudo

# Story 7.1: the README's dashboard section holds the viewer's exact password (the VIEWERPASSWORD parameter of the Product classes) and the dashboard's link
# (the LINK parameter of the dashboard class), under its own heading.
viewer_password() { sed -n -E 's/^Parameter VIEWERPASSWORD = "([^"]*)";$/\1/p' src/OcuRush/Product/*.cls | head -1; }
dashboard_link() { sed -n -E 's/^Parameter LINK = "([^"]*)";$/\1/p' src/OcuRush/BI/Dashboard.cls | head -1; }
readme_dashboard_section() { sed -n '/^## The warehouse dashboard$/,$p' README.md; }
readme_has_password() {
  local pw
  pw=$(viewer_password)
  [ -n "$pw" ] && readme_dashboard_section | grep -qF "password \`$pw\`"
}
readme_has_link() {
  local link
  link=$(dashboard_link)
  [ -n "$link" ] && readme_dashboard_section | grep -qF "$link"
}
check "README's dashboard section gives the viewer's password from VIEWERPASSWORD" readme_has_password
check "README's dashboard section gives the dashboard's link from BI/Dashboard.cls" readme_has_link

SEED_DIRS="
src/OcuRush/Content src/OcuRush/Season src/OcuRush/Engine src/OcuRush/Store
src/OcuRush/Product src/OcuRush/Production src/OcuRush/Api src/OcuRush/BI
src/OcuRush/BI/Late src/OcuRush/Install src/OcuRush/Test
content/fixture-3day content/rush-week content/weather
web/js web/theme web/art tests/contract tests/e2e .github/workflows ci docs"
# A clean clone has an empty folder only through a tracked file in it.
seed_tracked() {
  [ -d "$1" ] && [ -n "$(git ls-files -- "$1")" ]
}
for d in $SEED_DIRS; do
  check "seed folder $d exists and is tracked" seed_tracked "$d"
done

finish
