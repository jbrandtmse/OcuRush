#!/usr/bin/env bash
# Static repository checks, no container: every published port of
# docker-compose.yml is bound to 127.0.0.1 (with and without OCURUSH_WEB_PORT),
# the compose file has no container_name and no bind mount, *.csv is ignored
# outside tests/**/fixtures/, no CSV is tracked outside fixtures (the BMAD tooling
# folders _bmad/ and .claude/ excepted), and every Structural Seed folder exists
# and is tracked. With OCURUSH_WEB_PORT empty no fixed host port is published.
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
image_is_pinned() {
  [ "$(compose_json unset | jq -r '.services.iris.image')" = "$IMAGE_PIN" ]
}
check "compose runs the pinned image" image_is_pinned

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
