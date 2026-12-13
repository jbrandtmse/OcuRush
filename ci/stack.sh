#!/usr/bin/env bash
# Start and remove throwaway OcuRush stacks: docker compose projects named
# ocr-<story-key>-<purpose>, run from the repository's own docker-compose.yml.
#
#   ci/stack.sh up <story-key> <purpose>   start ocr-<story-key>-<purpose>, wait until
#                                          healthy, print project= and web= lines
#   ci/stack.sh down <name>                remove that project's containers, network,
#                                          volumes and locally built images
#   ci/stack.sh names                      print the ocr-* projects that exist
#
# Each name part matches [a-z0-9][a-z0-9-]*. At most two ocr-* projects exist at
# once. The web port is bound to 127.0.0.1 on a port Docker picks.
# OCR_STACK_READY_TIMEOUT: seconds to wait for a healthy instance (default 300).
# OCR_STACK_BUILD_TIMEOUT: seconds the image build may take (default 900).
# OCR_STACK_PROFILE: install profile, local, demo or test (default test), passed to the
# build as OCURUSH_PROFILE. The demo profile also applies docker-compose.demo.yml.
# OCR_STACK_CPUS: a positive number (for example 0.75, 1.5 or 2); after the healthy up,
# the stack's iris container is capped at that many CPUs with docker update, and a line
# cpus=<value> cpu.max=<quota> <period> is printed before project= and web=. A failed
# update, or a quota that cannot be read, removes the stack. Unset, the stack is not capped.
# Needs: docker with the compose plugin.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=ci/bounded.sh
. "$REPO/ci/bounded.sh"
COMPOSE_FILE="$REPO/docker-compose.yml"
PROJECT_LABEL=com.docker.compose.project
MAX_STACKS=2
PART_RE='^[a-z0-9][a-z0-9-]*$'
NAME_RE='^ocr-[a-z0-9][a-z0-9-]*-[a-z0-9][a-z0-9-]*$'
PROFILES="local demo test"

usage() {
  echo "usage: ci/stack.sh up <story-key> <purpose> | ci/stack.sh down <name> | ci/stack.sh names" >&2
  echo "  names are ocr-<story-key>-<purpose>; each part matches [a-z0-9][a-z0-9-]*" >&2
}

compose() {
  local name=$1 files=(-f "$COMPOSE_FILE")
  shift
  # The demo profile runs with the demo host's override (docker-compose.demo.yml), as the host does.
  [ "${OCR_STACK_PROFILE:-test}" = demo ] && files+=(-f "$REPO/docker-compose.demo.yml")
  OCURUSH_WEB_PORT= OCURUSH_PROFILE=${OCR_STACK_PROFILE:-test} docker compose "${files[@]}" -p "$name" "$@"
}

# Names of the ocr-* compose projects that have a container in any state.
ocr_projects() {
  docker ps -a --filter "label=$PROJECT_LABEL" --format "{{.Label \"$PROJECT_LABEL\"}}" \
    | { grep '^ocr-' || true; } | sort -u
}

# True when the project still owns a container, network or volume.
project_exists() {
  local name=$1 found
  found=$(docker ps -a -q --filter "label=$PROJECT_LABEL=$name"
    docker network ls -q --filter "label=$PROJECT_LABEL=$name"
    docker volume ls -q --filter "label=$PROJECT_LABEL=$name")
  [ -n "$found" ]
}

# The image Compose builds for the project's iris service.
built_image() { echo "$1-iris"; }

# True when the project's built image exists.
image_exists() {
  docker image inspect "$(built_image "$1")" >/dev/null 2>&1
}

# Removes the project's built image when it is there; the pinned base image stays.
remove_built_image() {
  local name=$1
  image_exists "$name" || return 0
  docker image rm "$(built_image "$name")" >/dev/null
}

down_project() {
  local name=$1 rc=0
  if ! project_exists "$name" && ! image_exists "$name"; then
    echo "nothing to remove: no project $name"
    return 0
  fi
  if project_exists "$name"; then
    compose "$name" down -v --remove-orphans --rmi local || rc=1
  fi
  remove_built_image "$name" || rc=1
  return "$rc"
}

cmd_names() {
  if [ $# -ne 0 ]; then usage; return 2; fi
  if ! docker info >/dev/null 2>&1; then
    echo "stack.sh: cannot reach the Docker daemon" >&2
    return 1
  fi
  ocr_projects
}

# Runs the image build for the project, ending it (and every process it started) when it
# passes <seconds>; see ci/bounded.sh.
build_bounded() {
  local name=$1 limit=$2 rc
  run_bounded "$limit" compose "$name" build
  rc=$?
  if [ "$RUN_BOUNDED_EXPIRED" -eq 1 ]; then
    echo "stack.sh: the build of $name passed its time limit of $limit seconds" >&2
    return 1
  fi
  return "$rc"
}

cmd_down() {
  if [ $# -ne 1 ]; then usage; return 2; fi
  local name=$1
  if ! [[ $name =~ $NAME_RE ]]; then
    echo "stack.sh: refusing '$name': only projects named ocr-<story-key>-<purpose> are handled" >&2
    return 2
  fi
  if ! docker info >/dev/null 2>&1; then
    echo "stack.sh: cannot reach the Docker daemon" >&2
    return 1
  fi
  down_project "$name"
}

STARTED=
cleanup() {
  local rc=$?
  trap - EXIT INT TERM
  if [ -n "$STARTED" ]; then
    echo "stack.sh: up failed; removing $STARTED" >&2
    down_project "$STARTED" >&2 || true
  fi
  exit "$rc"
}

cmd_up() {
  if [ $# -ne 2 ]; then usage; return 2; fi
  local key=$1 purpose=$2
  if ! [[ $key =~ $PART_RE ]] || ! [[ $purpose =~ $PART_RE ]]; then
    echo "stack.sh: bad name part; each part matches [a-z0-9][a-z0-9-]*" >&2
    usage
    return 2
  fi
  local name="ocr-$key-$purpose" timeout=${OCR_STACK_READY_TIMEOUT:-300}
  local build_timeout=${OCR_STACK_BUILD_TIMEOUT:-900} profile=${OCR_STACK_PROFILE:-test}
  if ! [[ $timeout =~ ^[1-9][0-9]*$ ]]; then
    echo "stack.sh: OCR_STACK_READY_TIMEOUT must be a positive number of seconds" >&2
    return 2
  fi
  if ! [[ $build_timeout =~ ^[1-9][0-9]*$ ]]; then
    echo "stack.sh: OCR_STACK_BUILD_TIMEOUT must be a positive number of seconds" >&2
    return 2
  fi
  case " $PROFILES " in
    *" $profile "*) ;;
    *)
      echo "stack.sh: OCR_STACK_PROFILE '$profile' is not one of: local, demo, test" >&2
      return 2
      ;;
  esac
  local cpus=${OCR_STACK_CPUS:-}
  if [ -n "$cpus" ] && ! [[ $cpus =~ ^([0-9]+(\.[0-9]+)?)$ && $cpus =~ [1-9] ]]; then
    echo "stack.sh: OCR_STACK_CPUS must be a positive number of CPUs, such as 0.75 or 2" >&2
    return 2
  fi
  if ! docker info >/dev/null 2>&1; then
    echo "stack.sh: cannot reach the Docker daemon" >&2
    return 1
  fi
  if project_exists "$name"; then
    echo "stack.sh: project $name exists; left untouched (run: ci/stack.sh down $name)" >&2
    return 1
  fi
  local count
  count=$(ocr_projects | wc -l | tr -d ' ')
  if [ "$count" -ge "$MAX_STACKS" ]; then
    echo "stack.sh: limit is $MAX_STACKS ocr-* projects at once and $count exist:" >&2
    ocr_projects >&2
    return 1
  fi

  STARTED=$name
  trap cleanup EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  build_bounded "$name" "$build_timeout" || return 1
  compose "$name" up -d --no-build --wait --wait-timeout "$timeout" || return 1
  local addr port
  addr=$(compose "$name" port iris 52773) || return 1
  port=${addr##*:}
  if ! [[ $port =~ ^[0-9]+$ ]]; then
    echo "stack.sh: no published web port for $name" >&2
    return 1
  fi
  if [ -n "$cpus" ]; then
    local cid quota
    cid=$(compose "$name" ps -q iris) && [ -n "$cid" ] || { echo "stack.sh: no iris container to cap in $name" >&2; return 1; }
    docker update --cpus "$cpus" "$cid" >/dev/null || { echo "stack.sh: docker refused OCR_STACK_CPUS=$cpus" >&2; return 1; }
    quota=$(docker exec "$cid" cat /sys/fs/cgroup/cpu.max) || { echo "stack.sh: cannot read the CPU quota of $name" >&2; return 1; }
    echo "cpus=$cpus cpu.max=$quota"
  fi
  STARTED=
  echo "project=$name"
  echo "web=127.0.0.1:$port"
}

verb=${1:-}
[ $# -gt 0 ] && shift
case $verb in
  up) cmd_up "$@" ;;
  down) cmd_down "$@" ;;
  names) cmd_names "$@" ;;
  *) usage; exit 2 ;;
esac
