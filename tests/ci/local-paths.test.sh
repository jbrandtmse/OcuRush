#!/usr/bin/env bash
# ci/local-paths.sh and the gate's paths suite (Story 4.0b), run on copies of the scripts in scratch git trees, from a directory outside
# them. Every row of the script's table holds: a macOS and a Linux home-directory path is reported as <file>:<line> with the count and
# exit 1, whatever grep.column the git configuration sets; a clean tree exits 0; pattern text, the container's own account, lower-case URL paths, a segment with no closing slash, a
# Windows path, "~/" and "$HOME/", "/private/tmp/" and binary files exit 0; an untracked file is ignored, an edit of a tracked file is
# reported in the default mode and not in <rev> mode, and a committed path is reported in <rev> mode and not once the file is edited
# clean; an unknown <rev>, a directory that is no git repository and a directory inside another repository exit 2. The output never
# holds the name segment of a fixture. The consumer, ci/gate.sh paths, prints FAIL paths and the hit on a tree with a path and PASS
# paths on a clean one. Fixture paths are built at run time, so that this file holds none.
# Needs: bash, git. No Docker.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

SCRATCH=$(mktemp -d) || exit 1
cleanup() { rm -rf "$SCRATCH"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir -p "$SCRATCH/elsewhere"

# The fixture's name segment: it must never appear in an output.
NAME=sample.name
# path_of <Users|home> [segment]: a path built at run time.
path_of() { printf '/%s/%s/work' "$1" "${2:-$NAME}"; }

# make_tree <tree> [git|nogit]: a scratch tree holding copies of the two scripts and of the report printer gate.sh sources, a git repository unless nogit.
make_tree() {
  mkdir -p "$SCRATCH/$1/ci"
  cp "$REPO/ci/local-paths.sh" "$REPO/ci/gate.sh" "$REPO/ci/playthrough-report.sh" "$SCRATCH/$1/ci/"
  [ "${2:-git}" = nogit ] || git -C "$SCRATCH/$1" init -q
}
# put <tree> <file> <line>...: writes the file, one argument a line, and tracks it.
put() {
  local tree=$1 file=$2
  shift 2
  printf '%s\n' "$@" >"$SCRATCH/$tree/$file"
  git -C "$SCRATCH/$tree" add -- "$file"
}
# snapshot <tree>: a commit of what is tracked, made with plumbing; prints its id.
snapshot() {
  local tree
  tree=$(git -C "$SCRATCH/$1" write-tree) || return 1
  GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid \
    git -C "$SCRATCH/$1" commit-tree "$tree" -m scratch
}
# run_paths <tree> [args...]: ci/local-paths.sh of that tree, from outside it; output in $OUT, status in $RC.
run_paths() {
  local tree=$1
  shift
  OUT=$(cd "$SCRATCH/elsewhere" && bash "$SCRATCH/$tree/ci/local-paths.sh" "$@" 2>&1)
  RC=$?
}
no_name() { ! grep -q -F -- "$NAME" <<<"$OUT"; }
clean_message() { out_has '^local-paths: no absolute home-directory path in tracked files$'; }

# A real macOS path: its file and line, the count, exit 1, never the name.
make_tree mac
put mac notes.txt "a clean line" "run it from $(path_of Users) now" "another clean line"
put mac other.txt "no path here"
mac_path_reported() {
  run_paths mac
  [ "$RC" -eq 1 ] && out_has '^local-paths: notes\.txt:2$' && ! out_has 'other\.txt' \
    && out_has '^local-paths: 1 absolute home-directory path\(s\) in tracked files$' && no_name
}
check "a macOS home-directory path is reported as <file>:<line> with the count, exit 1, and its name is not printed" mac_path_reported
# The format is the script's, not the git configuration's: grep.column set to true would add the column to each hit.
mac_path_with_column_config() {
  OUT=$(cd "$SCRATCH/elsewhere" && GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=grep.column GIT_CONFIG_VALUE_0=true \
    bash "$SCRATCH/mac/ci/local-paths.sh" 2>&1)
  RC=$?
  [ "$RC" -eq 1 ] && out_has '^local-paths: notes\.txt:2$' && no_name
}
check "with grep.column set in the git configuration a hit is still reported as <file>:<line>" mac_path_with_column_config

# A real Linux path.
make_tree linux
put linux a.txt "x"
put linux sub-dir.md "one" "two" "see $(path_of home) for it"
linux_path_reported() {
  run_paths linux
  [ "$RC" -eq 1 ] && out_has '^local-paths: sub-dir\.md:3$' \
    && out_has '^local-paths: 1 absolute home-directory path\(s\) in tracked files$' && no_name
}
check "a Linux home-directory path is reported as <file>:<line>, exit 1, and its name is not printed" linux_path_reported

# Each hit is reported; a name with every allowed character, dots and hyphens and digits among them, counts.
make_tree several
put several one.txt "$(path_of Users a.b-c_9)" "clean"
put several two.txt "x $(path_of home B_2) y"
several_reported() {
  run_paths several
  [ "$RC" -eq 1 ] && out_has '^local-paths: one\.txt:1$' && out_has '^local-paths: two\.txt:1$' \
    && out_has '^local-paths: 2 absolute home-directory path\(s\) in tracked files$'
}
check "every hit is reported and counted, a segment of letters, digits, dot, underscore and hyphen included" several_reported

# A clean tree.
make_tree clean
put clean readme.md "nothing here" "a path /srv/data/x and /opt/ocurush/src"
clean_tree_passes() {
  run_paths clean
  [ "$RC" -eq 0 ] && clean_message
}
check "a tree with no home-directory path exits 0 and says so" clean_tree_passes

# Pattern text is no path: the bare words, in backticks, with a placeholder, and with no closing slash after the segment.
make_tree pattern
put pattern a.md "bare /Users/ and /home/ words" '`/Users/` in code' '/Users/<name>/ with a placeholder' '/Users/_paths;... in a list' '/Users/' '/home/'
pattern_text_passes() {
  run_paths pattern
  [ "$RC" -eq 0 ] && clean_message
}
check "bare /Users/ and /home/, the same in backticks, /Users/<name>/ and /Users/_paths;... are not paths" pattern_text_passes

# The container's own service account is let through, exactly that one segment.
make_tree account
put account a.md "the image runs as $(path_of home irisowner) in the container"
account_passes() {
  run_paths account
  [ "$RC" -eq 0 ] && clean_message
}
check "/home/irisowner/ is let through" account_passes
make_tree account2
put account2 a.md "$(path_of home irisowner2)" "$(path_of home irisowner) and $(path_of Users irisowner)"
account_is_one_segment() {
  run_paths account2
  [ "$RC" -eq 1 ] && out_has '^local-paths: a\.md:1$' && out_has '^local-paths: a\.md:2$' \
    && out_has '^local-paths: 2 absolute home-directory path\(s\) in tracked files$'
}
check "only the segment irisowner under the home form is let through: irisowner2 and the same segment under the Users form are reported" account_is_one_segment

# The other let-through forms.
make_tree through
put through a.md '/users/x/ is a URL path' 'ends at /Users/name' 'C:\Users\someone\file' '~/work' '$HOME/work' '/private/tmp/x/y' 'a /Users/name' 'USERS and /HOME/x/'
printf 'bin\000 %s\n' "$(path_of Users)" >"$SCRATCH/through/blob.bin"
git -C "$SCRATCH/through" add -- blob.bin
let_through_forms_pass() {
  run_paths through
  [ "$RC" -eq 0 ] && clean_message
}
check "lower-case URL paths, a segment with no closing slash, a Windows path, ~/, \$HOME/, /private/tmp/ and a binary file are let through" let_through_forms_pass

# "~/" and "$HOME/" stand for a home directory without naming a person, so a segment and a closing slash after them is still no path.
# (The row above has no closing slash after its segment, so a pattern widened to "~" or "$HOME" would pass it.)
make_tree homevars
put homevars a.md '~/work/x/y' '$HOME/work/x/y' '${HOME}/work/x/y' 'cd ~/work/x/ && ls' 'in $HOME/work/x/ too'
home_variables_with_a_segment_pass() {
  run_paths homevars
  [ "$RC" -eq 0 ] && clean_message
}
check "~/ and \$HOME/ followed by a segment and a closing slash are let through" home_variables_with_a_segment_pass

# Untracked and uncommitted files.
make_tree state
put state a.md "clean"
snapshot_clean=$(snapshot state)
printf '%s\n' "$(path_of Users)" >"$SCRATCH/state/untracked.md"
untracked_is_ignored() {
  run_paths state
  [ "$RC" -eq 0 ] && clean_message
}
check "an untracked file with a path is ignored" untracked_is_ignored
printf '%s\n' "clean" "edited $(path_of home)" >"$SCRATCH/state/a.md"
edit_is_reported_by_default() {
  run_paths state
  [ "$RC" -eq 1 ] && out_has '^local-paths: a\.md:2$' && no_name
}
check "a tracked file edited in the working tree to add a path is reported in the default mode" edit_is_reported_by_default
rev_ignores_the_edit() {
  run_paths state "$snapshot_clean"
  [ "$RC" -eq 0 ] && clean_message
}
check "with <rev> the edit is not read: only that commit's tree is" rev_ignores_the_edit
put state a.md "committed $(path_of Users)"
snapshot_path=$(snapshot state)
printf '%s\n' "clean again" >"$SCRATCH/state/a.md"
rev_reads_the_commit() {
  run_paths state "$snapshot_path"
  [ "$RC" -eq 1 ] && out_has '^local-paths: a\.md:1$' && no_name && ! out_has "$snapshot_path"
}
check "with <rev> a path in that commit is reported as <file>:<line>, whatever the working tree holds" rev_reads_the_commit
default_reads_the_tree() {
  run_paths state
  [ "$RC" -eq 0 ] && clean_message
}
check "the default mode reads the working tree, which no longer holds the path" default_reads_the_tree

# Bad input.
unknown_rev_is_exit_two() {
  run_paths state nosuchrev
  [ "$RC" -eq 2 ] && out_has '^local-paths: git grep failed \(exit [0-9]+\)$'
}
check "an unknown <rev> exits 2 with git grep failed and its exit status" unknown_rev_is_exit_two
make_tree nogit nogit
no_repository_is_exit_two() {
  run_paths nogit
  [ "$RC" -eq 2 ] && out_has '^local-paths: git grep failed \(exit [0-9]+\)$'
}
check "a directory that is no git repository exits 2 with git grep failed" no_repository_is_exit_two
git -C "$SCRATCH/elsewhere" init -q
make_tree nested nogit
mv "$SCRATCH/nested" "$SCRATCH/elsewhere/nested"
nested_is_exit_two() {
  OUT=$(cd "$SCRATCH/elsewhere" && bash "$SCRATCH/elsewhere/nested/ci/local-paths.sh" 2>&1)
  RC=$?
  [ "$RC" -eq 2 ] && out_has '^local-paths: git grep failed \(exit [0-9]+\)$'
}
check "a directory that sits inside another repository, with none of its own, exits 2" nested_is_exit_two
too_many_arguments() {
  run_paths clean a b
  [ "$RC" -eq 2 ]
}
check "two arguments exit 2" too_many_arguments
empty_or_dash_rev() {
  run_paths clean ""
  [ "$RC" -eq 2 ] && out_has '^local-paths: <rev> is empty or starts with a dash$' || return 1
  run_paths clean -x
  [ "$RC" -eq 2 ] && out_has '^local-paths: <rev> is empty or starts with a dash$'
}
check "an empty <rev> or one that starts with a dash exits 2 and never reads the working tree" empty_or_dash_rev

# The consumer: ci/gate.sh paths.
gate_fails_on_a_path() {
  OUT=$(cd "$SCRATCH/elsewhere" && bash "$SCRATCH/mac/ci/gate.sh" paths 2>&1)
  RC=$?
  [ "$RC" -ne 0 ] && out_has '^local-paths: notes\.txt:2$' && out_has '^FAIL paths$' && ! out_has '^PASS paths$' \
    && out_has '^gate: 0 passed, 1 failed$' && no_name
}
check "gate.sh paths prints FAIL paths and the hit on a tree with a home-directory path" gate_fails_on_a_path
gate_passes_a_clean_tree() {
  OUT=$(cd "$SCRATCH/elsewhere" && bash "$SCRATCH/clean/ci/gate.sh" paths 2>&1)
  RC=$?
  [ "$RC" -eq 0 ] && out_has '^PASS paths$' && ! out_has '^FAIL paths$' && out_has '^gate: 1 passed, 0 failed$'
}
check "gate.sh paths prints PASS paths on a clean tree" gate_passes_a_clean_tree
gate_lists_paths() {
  OUT=$(cd "$SCRATCH/elsewhere" && bash "$SCRATCH/clean/ci/gate.sh" nosuch 2>&1)
  RC=$?
  [ "$RC" -ne 0 ] && out_has '^suites: shell unit install content paths contract browser demo$'
}
check "gate.sh nosuch lists the suites shell, unit, install, content, paths, contract, browser and demo" gate_lists_paths

finish
