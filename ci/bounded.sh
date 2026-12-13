# Sourced by the ci/ scripts: runs a command with a time limit, without GNU timeout.
#
#   run_bounded <seconds> <command...>   runs the command (a shell function works too) and
#                                        returns its exit status. When it passes <seconds>,
#                                        the command and every process it started are sent
#                                        TERM, then KILL 5 seconds later; the status is then
#                                        124 and RUN_BOUNDED_EXPIRED is 1 (otherwise 0).
#                                        While it runs, RUN_BOUNDED_MARKER names the temporary
#                                        file it makes, so that a caller that is stopped by a
#                                        signal can remove it.
# Needs: bash, pgrep, mktemp.

# Prints process $1 and all its descendants, children first.
tree_pids() {
  local child
  for child in $(pgrep -P "$1" 2>/dev/null); do
    tree_pids "$child"
  done
  echo "$1"
}

RUN_BOUNDED_EXPIRED=0
RUN_BOUNDED_MARKER=
run_bounded() {
  local limit=$1 pid watch_pid rc marker
  shift
  RUN_BOUNDED_EXPIRED=0
  marker=$(mktemp) || return 1
  RUN_BOUNDED_MARKER=$marker
  "$@" &
  pid=$!
  # The watchdog saves the process list before the TERM pass, so the KILL pass still
  # reaches a child whose parent the TERM pass ended.
  (
    exec >/dev/null 2>&1
    sleep "$limit" || exit 0
    echo expired >"$marker"
    pids=$(tree_pids "$pid")
    # shellcheck disable=SC2086
    kill -TERM $pids
    sleep 5
    # shellcheck disable=SC2086
    kill -KILL $pids
  ) &
  watch_pid=$!
  wait "$pid"
  rc=$?
  if [ -s "$marker" ]; then
    wait "$watch_pid" 2>/dev/null
    RUN_BOUNDED_EXPIRED=1
    rc=124
  else
    pkill -P "$watch_pid" 2>/dev/null
    kill "$watch_pid" 2>/dev/null
    wait "$watch_pid" 2>/dev/null
  fi
  rm -f "$marker"
  RUN_BOUNDED_MARKER=
  return "$rc"
}
