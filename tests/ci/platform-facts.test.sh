#!/usr/bin/env bash
# docs/handoff/platform-facts.md, two sections (QA).
# "Public tracker facts (Story 4.0b)": there once, before the section of leads not yet verified, and holds six facts, one for each of tracker issues 49, 39, 46, 48, 41 and 59, in that
# order. Every fact says where it comes from: "(tracker)" for what the project takes from the tracker, "Measured" for what it measured on its own instance. Every class of this repository the
# section names in backticks has its source file, and CustomCubes, which the issue-39 fact names, holds the issue-KPI test. The section holds no absolute home-directory path.
# "The advance's call on a slower CPU (measured, Story 11.1b)": there once, after the section of Story 9.0 and before the tracker facts; it names OCR_STACK_CPUS and a cpu.max reading for each
# of its two caps; its step table has a Side column of OcuRush, product or unattributed only, a row for LastCubeEventId and a row for LockRows, and its two step-mean columns add up to the
# mean call that the "OcuRush's own share:" line of the cap states, with the OcuRush rows adding up to the share; there is one such line for each cap; its Result bullet starts "Cut:" or
# "No cut:"; every class it names in backticks has its source file; it holds no absolute home-directory path and no IPv4 address. A copy of the document without the share lines is found.
# No Docker and no instance.
# Needs: bash, awk, grep, sed.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO" || exit 1

DOC=docs/handoff/platform-facts.md
HEADING='## Public tracker facts (Story 4.0b)'
NEXT='## Leads not yet verified on our own instance'

# section: the lines of the section, past its heading and up to the next "## " heading.
section() { awk -v h="$HEADING" 'f && /^## /{exit} $0==h{f=1;next} f' "$DOC"; }
# facts: the bullets of the section, one a line.
facts() { section | grep -E '^- \*\*'; }

one_section() { [ "$(grep -c -x -F -- "$HEADING" "$DOC")" -eq 1 ]; }
check "the document has the section 'Public tracker facts (Story 4.0b)' once" one_section

before_leads() {
  local at leads
  at=$(grep -n -x -F -- "$HEADING" "$DOC" | head -1 | cut -d: -f1)
  leads=$(grep -n -x -F -- "$NEXT" "$DOC" | head -1 | cut -d: -f1)
  [ -n "$at" ] && [ -n "$leads" ] && [ "$at" -lt "$leads" ]
}
check "the section comes before the leads not yet verified" before_leads

six_facts() { [ "$(facts | wc -l | tr -d ' ')" -eq 6 ]; }
check "the section holds six facts" six_facts

issues_in_order() { [ "$(facts | sed -n -E 's/.*\(tracker issue ([0-9]+)\)\.?\*\*.*/\1/p' | paste -s -d, -)" = "49,39,46,48,41,59" ]; }
check "the facts name tracker issues 49, 39, 46, 48, 41 and 59, in that order, each in the bold lead of its bullet" issues_in_order

every_fact_has_its_source() {
  local bad
  bad=$(facts | grep -c -v -E '\(tracker\)|[Mm]easured')
  [ "$bad" -eq 0 ] && facts | grep -q -F '(tracker)'
}
check "every fact says whether it is from the tracker or measured" every_fact_has_its_source

# classes: the classes of this repository the section names in backticks, one a line.
classes() { section | grep -o -E '`OcuRush\.[A-Za-z0-9.]+`' | tr -d '`' | sort -u; }
names_what_exists() {
  local c n=0
  for c in $(classes); do
    [ -f "src/$(printf '%s' "$c" | tr . /).cls" ] || { echo "no source file for $c"; return 1; }
    n=$((n + 1))
  done
  [ "$n" -ge 2 ] && classes | grep -q -x -F 'OcuRush.Test.CustomCubes' \
    && grep -q -E '^Method TestEveryIssueKpiNamesACubeWithAListing\(' src/OcuRush/Test/CustomCubes.cls
}
check "every class the section names has its source file, and CustomCubes holds the issue-KPI test" names_what_exists

no_local_path() { ! section | grep -q -E '/(Users|home)/[A-Za-z0-9._-]+/'; }
check "the section holds no absolute home-directory path" no_local_path

# The section of Story 11.1b, read from the document <file> (the real one by default).
SLOW='## The advance'"'"'s call on a slower CPU (measured, Story 11.1b)'
NINE='## The reset over an aged engine log (measured, Story 9.0)'
slow_section() { awk -v h="$SLOW" 'f && /^## /{exit} $0==h{f=1;next} f' "${1:-$DOC}"; }

slow_once() { [ "$(grep -c -x -F -- "$SLOW" "$DOC")" -eq 1 ]; }
check "the document has the section 'The advance's call on a slower CPU (measured, Story 11.1b)' once" slow_once

slow_in_place() {
  local nine slow tracker
  nine=$(grep -n -x -F -- "$NINE" "$DOC" | head -1 | cut -d: -f1)
  slow=$(grep -n -x -F -- "$SLOW" "$DOC" | head -1 | cut -d: -f1)
  tracker=$(grep -n -x -F -- "$HEADING" "$DOC" | head -1 | cut -d: -f1)
  [ -n "$nine" ] && [ -n "$slow" ] && [ -n "$tracker" ] && [ "$nine" -lt "$slow" ] && [ "$slow" -lt "$tracker" ]
}
check "the section comes after Story 9.0's and before the tracker facts" slow_in_place

# cap_readings <file>: OCR_STACK_CPUS and the cpu.max reading of each cap, named in the section.
cap_readings() {
  local text
  text=$(slow_section "$1")
  grep -q -F 'OCR_STACK_CPUS' <<<"$text" || { echo "the section does not name OCR_STACK_CPUS"; return 1; }
  grep -q -F 'cpu.max=200000 100000' <<<"$text" || { echo "the section holds no cpu.max reading for 2 CPUs"; return 1; }
  grep -q -F 'read as `200000 100000`' <<<"$text" || { echo "the section does not say that cpu.max was read as 200000 100000 for the second run at 2 CPUs"; return 1; }
  grep -q -F 'read as `50000 100000`' <<<"$text" || { echo "the section does not say that cpu.max was read as 50000 100000 for 0.5 CPU"; return 1; }
}
check "the section names OCR_STACK_CPUS and a cpu.max reading for both caps" cap_readings "$DOC"

# step_rows <file>: the rows of the step table (header "| Step | Side |"), one a line, without the header and its rule.
step_rows() { slow_section "$1" | awk '/^\| Step \| Side \|/{f=1;next} f && /^\|---/{next} f && /^\|/{print;next} f{exit}'; }
# cell <n>: the nth cell of a table row on stdin, trimmed.
cell() { awk -F'|' -v n="$1" '{gsub(/^ +| +$/, "", $(n + 1)); print $(n + 1)}'; }

step_table() {
  local rows bad
  rows=$(step_rows "$1")
  [ -n "$rows" ] || { echo "the section has no step table with a Step and a Side column"; return 1; }
  bad=$(cell 2 <<<"$rows" | grep -c -v -x -E 'OcuRush|product|unattributed')
  [ "$bad" -eq 0 ] || { echo "$bad row(s) of the step table have a Side that is not OcuRush, product or unattributed"; return 1; }
  cell 2 <<<"$rows" | grep -q -x 'unattributed' || { echo "the step table has no unattributed row"; return 1; }
  cell 1 <<<"$rows" | grep -q -F 'LastCubeEventId' || { echo "the step table has no row for LastCubeEventId"; return 1; }
  cell 1 <<<"$rows" | grep -q -F 'LockRows' || { echo "the step table has no row for LockRows"; return 1; }
  bad=$( { cell 3 <<<"$rows"; cell 4 <<<"$rows"; cell 5 <<<"$rows"; cell 6 <<<"$rows"; } | grep -c -v -x -E '[0-9]+\.[0-9]{4}')
  [ "$bad" -eq 0 ] || { echo "$bad cell(s) of the step table's mean and max columns are not seconds with four decimals"; return 1; }
}
check "the step table has a Side column of OcuRush, product or unattributed, and rows for LastCubeEventId and LockRows" step_table "$DOC"

# share_lines <file>: the lines that state OcuRush's own share.
share_lines() { slow_section "$1" | grep -F "OcuRush's own share:"; }

shares() {
  local lines
  lines=$(share_lines "$1")
  [ "$(grep -c . <<<"$lines")" -eq 2 ] || { echo "the section needs one \"OcuRush's own share:\" line for each cap, and has $(grep -c . <<<"$lines")"; return 1; }
  grep -q -F 'at 2 CPUs' <<<"$lines" && grep -q -F 'at 0.5 CPU' <<<"$lines" || { echo "the share lines must name the caps: at 2 CPUs and at 0.5 CPU"; return 1; }
  grep -q -E "OcuRush's own share: [0-9]+\.[0-9]+ s of a [0-9]+\.[0-9]+ s call" <<<"$lines" || { echo "a share line is not of the form: OcuRush's own share: <s> s of a <s> s call"; return 1; }
}
check "the section has one \"OcuRush's own share:\" line for each cap" shares "$DOC"

# adds_up <file> <cell> <line pattern>: the mean column <cell> of the step table adds up to the call of the share line (within 0.0006 s), and its OcuRush rows to the share.
adds_up() {
  local file=$1 col=$2 cap=$3 line share call sum own
  line=$(slow_section "$file" | grep -F "OcuRush's own share:" | grep -F "$cap" | head -1)
  share=$(sed -n -E "s/.*OcuRush's own share: ([0-9.]+) s of a ([0-9.]+) s call.*/\1/p" <<<"$line")
  call=$(sed -n -E "s/.*OcuRush's own share: ([0-9.]+) s of a ([0-9.]+) s call.*/\2/p" <<<"$line")
  [ -n "$share" ] && [ -n "$call" ] || { echo "no share line $cap"; return 1; }
  sum=$(step_rows "$file" | awk -F'|' -v c="$col" '{s += $(c + 1)} END {printf "%.4f", s}')
  own=$(step_rows "$file" | awk -F'|' -v c="$col" '{side = $3; gsub(/ /, "", side)} side == "OcuRush" {s += $(c + 1)} END {printf "%.4f", s}')
  awk -v a="$sum" -v b="$call" 'BEGIN {d = a - b; exit !(d < 0.0006 && d > -0.0006)}' || { echo "the step means $cap add up to $sum s, not to the call of $call s"; return 1; }
  awk -v a="$own" -v b="$share" 'BEGIN {d = a - b; exit !(d < 0.0006 && d > -0.0006)}' || { echo "the OcuRush rows $cap add up to $own s, not to the share of $share s"; return 1; }
}
check "the step means at 2 CPUs add up to the call, and the OcuRush rows to the share" adds_up "$DOC" 3 'at 2 CPUs'
check "the step means at 0.5 CPU add up to the call, and the OcuRush rows to the share" adds_up "$DOC" 5 'at 0.5 CPU'

result_bullet() { slow_section "$1" | grep -q -E '^- \*\*Result\.\*\* (Cut|No cut):'; }
check "the Result bullet starts Cut: or No cut:" result_bullet "$DOC"

slow_classes() { slow_section "$DOC" | grep -o -E '`OcuRush\.[A-Za-z0-9.]+`' | tr -d '`' | sort -u; }
slow_names_what_exists() {
  local c n=0
  for c in $(slow_classes); do
    [ -f "src/$(printf '%s' "$c" | tr . /).cls" ] || { echo "no source file for $c"; return 1; }
    n=$((n + 1))
  done
  [ "$n" -ge 2 ] || { echo "the section names fewer than 2 classes"; return 1; }
}
check "every class the section of Story 11.1b names has its source file" slow_names_what_exists

slow_public() {
  local text
  text=$(slow_section "$DOC")
  ! grep -q -E '/(Users|home)/[A-Za-z0-9._-]+/' <<<"$text" || { echo "the section holds a home-directory path"; return 1; }
  ! grep -q -E '(^|[^0-9.])[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}([^0-9.]|$)' <<<"$text" || { echo "the section holds an IPv4 address"; return 1; }
}
check "the section of Story 11.1b holds no home-directory path and no IPv4 address" slow_public

SCRATCH=$(mktemp -d) || exit 1
trap 'rm -rf "$SCRATCH"' EXIT
grep -v -F "OcuRush's own share:" "$DOC" >"$SCRATCH/doc-no-share.md"
check "a copy of the document without the share lines is found" fails_with "OcuRush's own share:" shares "$SCRATCH/doc-no-share.md"

finish
