#!/usr/bin/env bash
# docs/handoff/platform-facts.md, the section "Public tracker facts (Story 4.0b)" (QA). The section is there once, before the section of leads
# not yet verified, and holds six facts, one for each of tracker issues 49, 39, 46, 48, 41 and 59, in that order. Every fact says where it comes from:
# "(tracker)" for what the project takes from the tracker, "Measured" for what it measured on its own instance. Every class of this repository the
# section names in backticks has its source file, and CustomCubes, which the issue-39 fact names, holds the issue-KPI test. The section holds no
# absolute home-directory path.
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

finish
