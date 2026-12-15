#!/usr/bin/env bash
# docs/handoff/platform-facts.md, two sections.
# "Public tracker facts (Story 4.0b)": there once, before the section of leads not yet verified, and holds six facts, one for each of tracker issues 49, 39, 46, 48, 41 and 59, in that
# order. Every fact says where it comes from: "(tracker)" for what the project takes from the tracker, "Measured" for what it measured on its own instance. Every class of this repository the
# section names in backticks has its source file, and CustomCubes, which the issue-39 fact names, holds the issue-KPI test. The section holds no absolute home-directory path.
# "The advance's call on a slower CPU (measured, Story 11.1b)": there once, after the section of Story 9.0 and before the tracker facts; it names OCR_STACK_CPUS and a cpu.max reading for each
# of its two caps; its step table has a Side column of OcuRush, product or unattributed only, a row for LastCubeEventId and a row for LockRows, and its two step-mean columns add up to the
# mean call that the "OcuRush's own share:" line of the cap states, with the OcuRush rows adding up to the share; there is one such line for each cap; its Result bullet starts "Cut:" or
# "No cut:"; every class it names in backticks has its source file; it holds no absolute home-directory path and no IPv4 address. Its figures agree with its tables: the share lines'
# product and unattributed seconds, the probed mean call of the run the table shows, the comparison table's six runs, the Reading's growth ratios and percentages, a No-cut Result's seconds
# and largest OcuRush step, the REST bullet's split and the take-up to ready; no row's mean is over its maximum; the host's architecture, CPU count and model are named; and the Reading,
# the candidates and the Result label what was not measured (inference). Copies of the document without the share lines, or with one figure changed, are found and named.
# No Docker and no instance.
# Needs: bash, awk, grep, sed, mktemp.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO" || exit 1

DOC=docs/handoff/platform-facts.md
HEADING='## Public tracker facts (Story 4.0b)'
NEXT='## Leads not yet verified on our own instance'

# section [heading] [file]: the lines of a section of the document, past its heading and up to the next "## " heading (the tracker facts of the real document by default).
section() { awk -v h="${1:-$HEADING}" 'f && /^## /{exit} $0==h{f=1;next} f' "${2:-$DOC}"; }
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
  local all bad
  all=$(facts)
  bad=$(grep -c -v -E '\(tracker\)|[Mm]easured' <<<"$all")
  [ "$bad" -eq 0 ] && grep -q -F '(tracker)' <<<"$all"
}
check "every fact says whether it is from the tracker or measured" every_fact_has_its_source

# classes [heading]: the classes of this repository the section names in backticks, one a line.
classes() { section "${1:-$HEADING}" | grep -o -E '`OcuRush\.[A-Za-z0-9.]+`' | tr -d '`' | sort -u; }
# have_sources [heading]: every class the section names has its source file, and it names at least 2.
have_sources() {
  local c n=0
  for c in $(classes "${1:-$HEADING}"); do
    [ -f "src/$(printf '%s' "$c" | tr . /).cls" ] || { echo "no source file for $c"; return 1; }
    n=$((n + 1))
  done
  [ "$n" -ge 2 ] || { echo "the section names fewer than 2 classes"; return 1; }
}
names_what_exists() {
  local names
  have_sources || return 1
  names=$(classes)
  grep -q -x -F 'OcuRush.Test.CustomCubes' <<<"$names" && grep -q -E '^Method TestEveryIssueKpiNamesACubeWithAListing\(' src/OcuRush/Test/CustomCubes.cls
}
check "every class the section names has its source file, and CustomCubes holds the issue-KPI test" names_what_exists

no_local_path() { ! section | grep -q -E '/(Users|home)/[A-Za-z0-9._-]+/'; }
check "the section holds no absolute home-directory path" no_local_path

# The section of Story 11.1b, read from the document <file> (the real one by default).
SLOW='## The advance'"'"'s call on a slower CPU (measured, Story 11.1b)'
NINE='## The reset over an aged engine log (measured, Story 9.0)'
slow_section() { section "$SLOW" "${1:-$DOC}"; }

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
  local rows bad sides steps
  rows=$(step_rows "$1")
  [ -n "$rows" ] || { echo "the section has no step table with a Step and a Side column"; return 1; }
  sides=$(cell 2 <<<"$rows")
  steps=$(cell 1 <<<"$rows")
  bad=$(grep -c -v -x -E 'OcuRush|product|unattributed' <<<"$sides")
  [ "$bad" -eq 0 ] || { echo "$bad row(s) of the step table have a Side that is not OcuRush, product or unattributed"; return 1; }
  grep -q -x 'unattributed' <<<"$sides" || { echo "the step table has no unattributed row"; return 1; }
  grep -q -F 'LastCubeEventId' <<<"$steps" || { echo "the step table has no row for LastCubeEventId"; return 1; }
  grep -q -F 'LockRows' <<<"$steps" || { echo "the step table has no row for LockRows"; return 1; }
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

result_bullet() { local text; text=$(slow_section "$1"); grep -q -E '^- \*\*Result\.\*\* (Cut|No cut):' <<<"$text"; }
check "the Result bullet starts Cut: or No cut:" result_bullet "$DOC"

check "every class the section of Story 11.1b names has its source file" have_sources "$SLOW"

slow_public() {
  local text
  text=$(slow_section "$DOC")
  ! grep -q -E '/(Users|home)/[A-Za-z0-9._-]+/' <<<"$text" || { echo "the section holds a home-directory path"; return 1; }
  ! grep -q -E '(^|[^0-9.])[0-9]{1,3}(\.[0-9]{1,3}){3}([^0-9.]|\.([^0-9]|$)|$)' <<<"$text" || { echo "the section holds an IPv4 address"; return 1; }
}
check "the section of Story 11.1b holds no home-directory path and no IPv4 address" slow_public

# The numbers of the section against each other. Cell numbers are those of adds_up: 3 and 4 are the 2-CPU mean and max, 5 and 6 the 0.5-CPU mean and max.
# colsum <file> <cell> <side>: the sum of a column over the rows of one Side. rowsum <file> <cell> <text>: the sum over the rows whose Step holds the text.
colsum() { step_rows "$1" | awk -F'|' -v c="$2" -v want="$3" '{s = $3; gsub(/ /, "", s)} s == want {t += $(c + 1)} END {printf "%.4f", t}'; }
rowsum() { step_rows "$1" | awk -F'|' -v c="$2" -v pat="$3" 'index($2, pat) {t += $(c + 1)} END {printf "%.4f", t}'; }
# near <a> <b> <tolerance>: |a - b| is under the tolerance.
near() { awk -v a="$1" -v b="$2" -v t="$3" 'BEGIN {d = a - b; exit !(d < t && d > -t)}'; }
# bullet <file> <lead>: the bullet of the section that starts with the bold lead, with its indented lines.
bullet() { slow_section "$1" | awk -v lead="- **$2" 'index($0, lead) == 1 {f = 1; print; next} f && /^  / {print; next} f {exit}'; }

# The share line of a cap also states the product's calls and the unattributed row; they are the table's rows of those Sides.
product_share() {
  local file=$1 col=$2 cap=$3 line prod un
  line=$(slow_section "$file" | grep -F "OcuRush's own share:" | grep -F "$cap" | head -1)
  prod=$(sed -n -E 's/.*The product.s calls took ([0-9.]+) s and the `unattributed` row ([0-9.]+) s.*/\1/p' <<<"$line")
  un=$(sed -n -E 's/.*The product.s calls took ([0-9.]+) s and the `unattributed` row ([0-9.]+) s.*/\2/p' <<<"$line")
  [ -n "$prod" ] && [ -n "$un" ] || { echo "the share line $cap does not state the product's calls and the unattributed row"; return 1; }
  near "$(colsum "$file" "$col" product)" "$prod" 0.0008 || { echo "the product rows $cap add up to $(colsum "$file" "$col" product) s, not to the $prod s the share line states"; return 1; }
  near "$(colsum "$file" "$col" unattributed)" "$un" 0.0006 || { echo "the unattributed row $cap is $(colsum "$file" "$col" unattributed) s, not the $un s the share line states"; return 1; }
}
check "the share lines' product and unattributed seconds at 2 CPUs are the table's" product_share "$DOC" 3 'at 2 CPUs'
check "the share lines' product and unattributed seconds at 0.5 CPU are the table's" product_share "$DOC" 5 'at 0.5 CPU'

# A row's maximum is its own slowest advance, so it is never under the row's mean.
max_over_mean() {
  local bad
  bad=$(step_rows "$1" | awk -F'|' '$4 + 0 > $5 + 0 || $6 + 0 > $7 + 0 {gsub(/^ +| +$/, "", $2); print $2}')
  [ -z "$bad" ] || { echo "a row's mean is over its maximum: $bad"; return 1; }
}
check "no row of the step table has a mean over its maximum" max_over_mean "$DOC"

# The comparison of the probed runs with the unprobed gate runs: six rows, three slowest calls each, and the probed mean of the run that is the table is the share line's call.
overhead_rows() {
  local file=$1 label text
  text=$(slow_section "$file")
  for label in '2 CPUs, unprobed gate' '2 CPUs, probed run 1' '2 CPUs, probed run 2 (the table)' '0.5 CPU, unprobed gate' '0.5 CPU, probed run 1' '0.5 CPU, probed run 2 (the table)'; do
    grep -F "| $label |" <<<"$text" | grep -q -E '\| [0-9.]+, [0-9.]+, [0-9.]+ \|' || { echo "the comparison table has no row '$label' with the call of three advances"; return 1; }
  done
}
check "the comparison of probed and unprobed runs has a row for each cap and run" overhead_rows "$DOC"

probed_mean() {
  local file=$1 cap=$2 label=$3 mean call
  mean=$(slow_section "$file" | grep -F "| $label, probed run 2 (the table) |" | awk -F'|' '{gsub(/ /, "", $(NF - 1)); print $(NF - 1)}')
  call=$(share_lines "$file" | grep -F "$cap" | sed -n -E "s/.*OcuRush's own share: [0-9.]+ s of a ([0-9.]+) s call.*/\1/p" | head -1)
  { [ -n "$mean" ] && [ -n "$call" ]; } || { echo "no probed mean or no share line $cap"; return 1; }
  near "$mean" "$call" 0.0006 || { echo "the probed mean call $cap is $mean s in the comparison table and $call s in the share line"; return 1; }
}
check "the probed mean of the run that is the table is the share line's call at 2 CPUs" probed_mean "$DOC" 'at 2 CPUs' '2 CPUs'
check "the probed mean of the run that is the table is the share line's call at 0.5 CPU" probed_mean "$DOC" 'at 0.5 CPU' '0.5 CPU'

# The Reading's ratios, shares and the Result's percentages come from the share lines.
reading_figures() {
  local file=$1 reading call2 call05 own2 own05 prod2 prod05 g a b pct2 pct05 want
  reading=$(bullet "$file" 'Reading.**')
  [ -n "$reading" ] || { echo "the section has no Reading bullet"; return 1; }
  call2=$(share_lines "$file" | grep -F 'at 2 CPUs' | sed -n -E "s/.*share: [0-9.]+ s of a ([0-9.]+) s call.*/\1/p")
  call05=$(share_lines "$file" | grep -F 'at 0.5 CPU' | sed -n -E "s/.*share: [0-9.]+ s of a ([0-9.]+) s call.*/\1/p")
  own2=$(share_lines "$file" | grep -F 'at 2 CPUs' | sed -n -E "s/.*share: ([0-9.]+) s of a.*/\1/p")
  own05=$(share_lines "$file" | grep -F 'at 0.5 CPU' | sed -n -E "s/.*share: ([0-9.]+) s of a.*/\1/p")
  prod2=$(slow_section "$file" | grep -F 'OcuRush'"'"'s own share at 2 CPUs' | sed -n -E 's/.*The product.s calls took ([0-9.]+) s.*/\1/p')
  prod05=$(slow_section "$file" | grep -F 'OcuRush'"'"'s own share at 0.5 CPU' | sed -n -E 's/.*The product.s calls took ([0-9.]+) s.*/\1/p')
  { [ -n "$call2" ] && [ -n "$call05" ] && [ -n "$own2" ] && [ -n "$own05" ] && [ -n "$prod2" ] && [ -n "$prod05" ]; } || { echo "the share lines do not give the figures to check the Reading against"; return 1; }
  # ratio <label> <from> <to> <tolerance>: "<label> <g> times (<a> to <b> s)" in the Reading.
  ratio() {
    local m
    m=$(sed -n -E "s/.*$1 ([0-9.]+) times \(([0-9.]+) to ([0-9.]+) s\).*/\1 \2 \3/p" <<<"$reading" | head -1)
    [ -n "$m" ] || { echo "the Reading does not state '$1 <n> times (<s> to <s> s)'"; return 1; }
    read -r g a b <<<"$m"
    near "$a" "$2" 0.0006 && near "$b" "$3" 0.0006 || { echo "the Reading gives '$1' as $a to $b s, not the share lines' $2 to $3 s"; return 1; }
    near "$g" "$(awk -v a="$2" -v b="$3" 'BEGIN {printf "%.4f", b / a}')" "$4" || { echo "the Reading says '$1 $g times', and $3 / $2 is $(awk -v a="$2" -v b="$3" 'BEGIN {printf "%.3f", b / a}')"; return 1; }
  }
  ratio 'the mean call grew' "$call2" "$call05" 0.006 || return 1
  ratio "OcuRush's rows" "$own2" "$own05" 0.06 || return 1
  ratio "the product's rows" "$prod2" "$prod05" 0.06 || return 1
  want=$(awk -v a="$own2" -v b="$call2" -v c="$own05" -v d="$call05" 'BEGIN {printf "%d and %d", 100 * a / b + 0.5, 100 * c / d + 0.5}')
  pct2=$(sed -n -E "s/.*share was ([0-9]+ and [0-9]+) percent.*/\1/p" <<<"$reading" | head -1)
  [ "$pct2" = "$want" ] || { echo "the Reading says OcuRush's share was '$pct2' percent, and the share lines make '$want'"; return 1; }
  pct05=$(bullet "$file" 'Result.**' | sed -n -E "s/.*rows are ([0-9]+ and [0-9]+) percent.*/\1/p" | head -1)
  [ "$pct05" = "$want" ] || { echo "the Result says OcuRush's rows are '$pct05' percent, and the share lines make '$want'"; return 1; }
}
check "the Reading's growth ratios and the percentages are those of the share lines" reading_figures "$DOC"

# The Reading, the candidates and the Result each carry an (inference) label, and in them a sentence that says something was not measured, not checked or may be so says (inference.
inference_labels() {
  local file=$1 lead text bad
  for lead in 'Reading.**' 'Candidates, not cut.**' 'Result.**'; do
    text=$(bullet "$file" "$lead")
    [ -n "$text" ] || { echo "the section has no '$lead' bullet"; return 1; }
    grep -q -F '(inference' <<<"$text" || { echo "the '$lead' bullet has no (inference) label"; return 1; }
    bad=$(sed 's/\. /.\
/g' <<<"$text" | grep -E 'not measured|not checked|did not measure|may be ' | grep -v -F '(inference')
    [ -z "$bad" ] || { echo "a sentence of the '$lead' bullet says something is unmeasured and carries no (inference) label: $bad"; return 1; }
  done
}
check "the Reading, the candidates and the Result label what was not measured (inference)" inference_labels "$DOC"

# The machine bullet says the host the way Story 9.0's section does: architecture, CPU count and model.
host_named() {
  local text
  text=$(bullet "$1" 'The machine')
  grep -q -E 'architecture=[A-Za-z0-9_]+' <<<"$text" || { echo "the machine bullet does not give architecture="; return 1; }
  grep -q -E 'cpus=[0-9]+`? \([A-Za-z]' <<<"$text" || { echo "the machine bullet does not give cpus= with the CPU model"; return 1; }
}
check "the section names the host's architecture, CPU count and CPU model" host_named "$DOC"

# A No-cut Result states the largest OcuRush step and the discarded work with the table's seconds, and the largest is the largest.
result_numbers() {
  local file=$1 r m big05 big2 disc05 other
  r=$(bullet "$file" 'Result.**')
  grep -q -F '**Result.** No cut:' <<<"$r" || return 0
  m=$(sed -n -E 's/.*largest OcuRush step is the three cube builds of phase 2.s `SyncCubes`, ([0-9.]+) s at 0\.5 CPU \(([0-9.]+) s at 2 CPUs\).*/\1 \2/p' <<<"$r" | head -1)
  [ -n "$m" ] || { echo "the Result does not state the three cube builds' seconds, as '<s> s at 0.5 CPU (<s> s at 2 CPUs)'"; return 1; }
  read -r big05 big2 <<<"$m"
  near "$big05" "$(rowsum "$file" 5 'BuildOwnCubes')" 0.0006 || { echo "the Result says the cube builds took $big05 s at 0.5 CPU, and the rows add up to $(rowsum "$file" 5 'BuildOwnCubes') s"; return 1; }
  near "$big2" "$(rowsum "$file" 3 'BuildOwnCubes')" 0.0006 || { echo "the Result says the cube builds took $big2 s at 2 CPUs, and the rows add up to $(rowsum "$file" 3 'BuildOwnCubes') s"; return 1; }
  disc05=$(sed -n -E 's/.*LastCubeEventId. and .LockRows., costs ([0-9.]+) s at 0\.5 CPU.*/\1/p' <<<"$r" | head -1)
  [ -n "$disc05" ] || { echo "the Result does not state what the discarded LastCubeEventId and LockRows cost at 0.5 CPU"; return 1; }
  near "$disc05" "$(awk -v a="$(rowsum "$file" 5 'LastCubeEventId')" -v b="$(rowsum "$file" 5 'LockRows')" 'BEGIN {printf "%.4f", a + b}')" 0.0006 || { echo "the Result says the discarded work costs $disc05 s at 0.5 CPU, and its rows add up to $(awk -v a="$(rowsum "$file" 5 'LastCubeEventId')" -v b="$(rowsum "$file" 5 'LockRows')" 'BEGIN {printf "%.4f", a + b}') s"; return 1; }
  awk -v d="$disc05" 'BEGIN {exit !(d < 0.02)}' || { echo "the Result says No cut, and the discarded work is $disc05 s, not under the 0.02 s a cut needs"; return 1; }
  other=$(step_rows "$file" | awk -F'|' -v big="$big05" '{side = $3; gsub(/ /, "", side)} side == "OcuRush" && $2 !~ /BuildOwnCubes/ && $6 + 0 > big + 0 {gsub(/^ +| +$/, "", $2); print $2}')
  [ -z "$other" ] || { echo "the Result names the cube builds as the largest OcuRush step, and a row is larger at 0.5 CPU: $other"; return 1; }
}
check "the No-cut Result's seconds are the table's, and its largest step is the largest" result_numbers "$DOC"

# The product's REST seconds and the other product rows add up to the product's rows.
rest_split() {
  local file=$1 b rest2 rest05 pair synch2 synch05 writes2 writes05
  b=$(bullet "$file" "The product's REST requests")
  [ -n "$b" ] || { echo "the section has no bullet on the product's REST requests"; return 1; }
  rest2=$(sed -n -E 's/.*: ([0-9.]+) s at 2 CPUs and ([0-9.]+) s at 0\.5 CPU.*/\1/p' <<<"$b" | head -1)
  rest05=$(sed -n -E 's/.*: ([0-9.]+) s at 2 CPUs and ([0-9.]+) s at 0\.5 CPU.*/\2/p' <<<"$b" | head -1)
  pair=$(grep -o -E '\([0-9.]+ and [0-9.]+ s\)' <<<"$b")
  synch2=$(sed -n 1p <<<"$pair" | sed -n -E 's/\(([0-9.]+) and ([0-9.]+) s\)/\1/p')
  synch05=$(sed -n 1p <<<"$pair" | sed -n -E 's/\(([0-9.]+) and ([0-9.]+) s\)/\2/p')
  writes2=$(sed -n 2p <<<"$pair" | sed -n -E 's/\(([0-9.]+) and ([0-9.]+) s\)/\1/p')
  writes05=$(sed -n 2p <<<"$pair" | sed -n -E 's/\(([0-9.]+) and ([0-9.]+) s\)/\2/p')
  { [ -n "$rest2" ] && [ -n "$rest05" ] && [ -n "$synch2" ] && [ -n "$synch05" ] && [ -n "$writes2" ] && [ -n "$writes05" ]; } || { echo "the REST bullet does not give the REST, cube synchronization and world write seconds at both caps"; return 1; }
  near "$synch2" "$(rowsum "$file" 3 "the product's cube synchronization")" 0.0006 && near "$synch05" "$(rowsum "$file" 5 "the product's cube synchronization")" 0.0006 \
    || { echo "the REST bullet's cube synchronization seconds are not the table's"; return 1; }
  near "$writes2" "$(rowsum "$file" 3 'the world writes')" 0.0006 && near "$writes05" "$(rowsum "$file" 5 'the world writes')" 0.0006 \
    || { echo "the REST bullet's world write seconds are not the table's"; return 1; }
  near "$(awk -v a="$rest2" -v b="$synch2" -v c="$writes2" 'BEGIN {print a + b + c}')" "$(colsum "$file" 3 product)" 0.0016 \
    || { echo "the REST, cube synchronization and world write seconds at 2 CPUs do not add up to the product rows ($(colsum "$file" 3 product) s)"; return 1; }
  near "$(awk -v a="$rest05" -v b="$synch05" -v c="$writes05" 'BEGIN {print a + b + c}')" "$(colsum "$file" 5 product)" 0.0016 \
    || { echo "the REST, cube synchronization and world write seconds at 0.5 CPU do not add up to the product rows ($(colsum "$file" 5 product) s)"; return 1; }
}
check "the product's REST, cube synchronization and world write seconds add up to the product rows" rest_split "$DOC"

# The take-up to ready of the slowest unprobed advance at 2 CPUs: advance less call less queue is the first take-up the section lists.
take_up() {
  local file=$1 b adv call queue first row
  b=$(bullet "$file" 'The time after the call')
  [ -n "$b" ] || { echo "the section has no 'The time after the call' bullet"; return 1; }
  grep -q -F 'queue' <<<"$b" || { echo "the 'time after the call' bullet does not give the queue"; return 1; }
  adv=$(sed -n -E 's/.*slowest advance was ([0-9.]+) s in the unprobed gate run \(`call` ([0-9.]+) s, `queue` ([0-9.]+) s\).*/\1/p' <<<"$b" | head -1)
  call=$(sed -n -E 's/.*slowest advance was ([0-9.]+) s in the unprobed gate run \(`call` ([0-9.]+) s, `queue` ([0-9.]+) s\).*/\2/p' <<<"$b" | head -1)
  queue=$(sed -n -E 's/.*slowest advance was ([0-9.]+) s in the unprobed gate run \(`call` ([0-9.]+) s, `queue` ([0-9.]+) s\).*/\3/p' <<<"$b" | head -1)
  first=$(sed -n -E 's/.*at 2 CPUs ([0-9.]+), [0-9.]+ and [0-9.]+ s \(unprobed gate\).*/\1/p' <<<"$b" | head -1)
  { [ -n "$adv" ] && [ -n "$call" ] && [ -n "$queue" ] && [ -n "$first" ]; } || { echo "the bullet does not give the slowest unprobed advance at 2 CPUs with its call and queue, and the first take-up"; return 1; }
  near "$(awk -v a="$adv" -v c="$call" -v q="$queue" 'BEGIN {printf "%.4f", a - c - q}')" "$first" 0.0015 || { echo "advance $adv s less call $call s less queue $queue s is not the take-up $first s"; return 1; }
  row=$(slow_section "$file" | grep -F '| 2 CPUs, unprobed gate |' | awk -F'|' '{gsub(/ /, "", $4); print $4}')
  near "$adv" "$row" 0.0006 || { echo "the bullet's slowest advance ($adv s) is not the comparison table's advance maximum at 2 CPUs ($row s)"; return 1; }
}
check "the take-up to ready is the advance less its call and queue" take_up "$DOC"

SCRATCH=$(mktemp -d) || exit 1
trap 'rm -rf "$SCRATCH"' EXIT
grep -v -F "OcuRush's own share:" "$DOC" >"$SCRATCH/doc-no-share.md"
check "a copy of the document without the share lines is found" fails_with "OcuRush's own share:" shares "$SCRATCH/doc-no-share.md"

# Break cases: a copy of the document with one figure changed is found, and the check names it.
broke() { sed -e "$1" "$DOC" >"$SCRATCH/$2.md"; }
broke 's/The product.s calls took 0\.315 s/The product'"'"'s calls took 0.415 s/' product-share
check "a copy with another product total at 0.5 CPU is found" fails_with "the product rows at 0.5 CPU" product_share "$SCRATCH/product-share.md" 5 'at 0.5 CPU'
broke 's/^| phase 2 `SyncCubes`: `LockRows` | OcuRush | 0.0001 | 0.0001 | 0.0001 | 0.0001 |/| phase 2 `SyncCubes`: `LockRows` | OcuRush | 0.0001 | 0.0001 | 0.0002 | 0.0001 |/' max-mean
check "a copy with a row mean over its maximum is found" fails_with "mean is over its maximum" max_over_mean "$SCRATCH/max-mean.md"
broke 's/| 0\.5 CPU, probed run 2 (the table) |\(.*\)| 0\.6059 |/| 0.5 CPU, probed run 2 (the table) |\1| 0.7059 |/' probed
check "a copy with another probed mean is found" fails_with "the probed mean call at 0.5 CPU" probed_mean "$SCRATCH/probed.md" 'at 0.5 CPU' '0.5 CPU'
broke 's/OcuRush.s share was 49 and 48 percent/OcuRush'"'"'s share was 59 and 48 percent/' percent
check "a copy with another percentage is found" fails_with "share was '59 and 48' percent" reading_figures "$SCRATCH/percent.md"
broke 's/the mean call grew 2\.18 times/the mean call grew 3.18 times/' ratio
check "a copy with another growth ratio is found" fails_with "grew 3.18 times" reading_figures "$SCRATCH/ratio.md"
sed 's/ (inference)//g; s/(inference: [^)]*)//g' "$DOC" >"$SCRATCH/no-inference.md"
check "a copy without the (inference) labels is found" fails_with "(inference)" inference_labels "$SCRATCH/no-inference.md"
broke 's/the three cube builds of phase 2.s `SyncCubes`, 0\.195 s at 0\.5 CPU/the three cube builds of phase 2'"'"'s `SyncCubes`, 0.295 s at 0.5 CPU/' result
check "a copy whose Result states other cube seconds is found" fails_with "took 0.295 s at 0.5 CPU" result_numbers "$SCRATCH/result.md"
broke 's/(0\.025 and 0\.049 s)/(0.025 and 0.059 s)/' rest
check "a copy with another cube synchronization figure is found" fails_with "cube synchronization seconds are not the table's" rest_split "$SCRATCH/rest.md"
broke 's/slowest advance was 2\.107 s in the unprobed gate run/slowest advance was 2.307 s in the unprobed gate run/' takeup
check "a copy with another slowest advance is found" fails_with "is not the take-up" take_up "$SCRATCH/takeup.md"
grep -v -F 'architecture=' "$DOC" >"$SCRATCH/no-host.md"
check "a copy without the host line is found" fails_with "architecture=" host_named "$SCRATCH/no-host.md"

finish
