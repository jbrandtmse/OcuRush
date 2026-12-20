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
# The pin is every FROM line of the Dockerfile (the source stage and the image); the service has no image: key (Compose would tag
# the built image with the upstream pin).
image_is_pinned() {
  [ "$(sed -n 's/^FROM \([^ ]*\).*/\1/p' Dockerfile | sort -u)" = "$IMAGE_PIN" ]
}
check "every FROM line of the Dockerfile names the pinned image" image_is_pinned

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

# The gate's suites: shell, unit, install, content, paths, contract, browser and demo (an unknown name lists them, runs nothing).
gate_lists_eight_suites() {
  local out
  out=$(bash ci/gate.sh nosuch 2>&1)
  [ "$(printf '%s\n' "$out" | grep -c '^suites: shell unit install content paths contract browser demo$')" -eq 1 ]
}
check "ci/gate.sh lists the suites shell, unit, install, content, paths, contract, browser and demo" gate_lists_eight_suites

# Each new suite runs its own script (the content suite checks the committed reports and runs no stack).
gate_suites_run_their_scripts() {
  grep -q '^suite_unit() { bash "\$REPO/ci/unit-test.sh"; }$' ci/gate.sh &&
    grep -q '^suite_install() { bash "\$REPO/ci/install-test.sh" && bash "\$REPO/ci/ipm-test.sh"; }$' ci/gate.sh &&
    grep -q '^suite_content() {$' ci/gate.sh &&
    grep -q '^suite_paths() { bash "\$REPO/ci/local-paths.sh"; }$' ci/gate.sh &&
    grep -q '^suite_contract() { bash "\$REPO/ci/e2e.sh" contract; }$' ci/gate.sh &&
    grep -q '^suite_browser() {$' ci/gate.sh &&
    grep -q '^suite_demo() { bash "\$REPO/ci/demo-test.sh"; }$' ci/gate.sh
}
check "ci/gate.sh's unit suite runs ci/unit-test.sh, its install suite ci/install-test.sh and then ci/ipm-test.sh, it has a content suite, its paths suite runs ci/local-paths.sh, its contract and browser suites run ci/e2e.sh and its demo suite runs ci/demo-test.sh" gate_suites_run_their_scripts

# The browser suite runs every spec on a stack of the default profile and then the dashboard's on one of the local profile, and fails when either does: the real
# function, with a stub in place of ci/e2e.sh that logs its call and ends with the status the case gives for that call.
browser_suite_runs_the_dashboard_on_a_local_stack() {
  local dir fails out rc
  dir=$(mktemp -d) || return 1
  mkdir -p "$dir/ci"
  printf '%s\n' 'echo "stack=${OCR_E2E_STACK-} profile=${OCR_STACK_PROFILE-} $*" >>"$CALLS"' '[ "$(wc -l <"$CALLS" | tr -d " ")" != "$FAILS" ]' >"$dir/ci/e2e.sh"
  sed -n '/^suite_browser() {$/,/^}$/p' ci/gate.sh >"$dir/suite.sh"
  for fails in 0 1 2; do
    : >"$dir/calls"
    out=0
    (unset OCR_STACK_PROFILE; REPO=$dir; export CALLS="$dir/calls" FAILS=$fails OCR_E2E_STACK=ocr-9-9-x; . "$dir/suite.sh"; suite_browser) || out=1
    rc=$([ "$fails" -eq 0 ] && echo 0 || echo 1)
    [ "$out" -eq "$rc" ] || { echo "with call $fails failing the suite ended with $out"; rm -r "$dir"; return 1; }
    [ "$(cat "$dir/calls")" = "$(printf '%s\n%s' 'stack=ocr-9-9-x profile= browser' 'stack= profile=local browser e2e/dashboard.spec.js')" ] || { echo "the suite ran: $(cat "$dir/calls")"; rm -r "$dir"; return 1; }
  done
  rm -r "$dir"
}
check "ci/gate.sh's browser suite runs every spec, then the dashboard's on a stack of the local profile, and fails when either does" browser_suite_runs_the_dashboard_on_a_local_stack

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
readme_dashboard_section() { awk '/^## / { inside = ($0 == "## The warehouse dashboard") } inside' README.md; }
readme_other_sections() { awk '/^## / { inside = ($0 == "## The warehouse dashboard") } !inside' README.md; }
readme_has_password() {
  local pw
  pw=$(viewer_password)
  [ -n "$pw" ] && readme_dashboard_section | grep -qF "password \`$pw\`" && ! readme_other_sections | grep -qF -e "$pw" -e ocurushviewer
}
readme_has_link() {
  local link
  link=$(dashboard_link)
  [ -n "$link" ] && readme_dashboard_section | grep -qF "$link"
}
check "README's dashboard section, and no other, gives the viewer's name and its password from VIEWERPASSWORD" readme_has_password
check "README's dashboard section gives the dashboard's link from BI/Dashboard.cls" readme_has_link

# The viewer's password is in the VIEWERPASSWORD parameter and the README (and in the story specs under _bmad-output) and in no other file of the repository, tracked or not yet
# tracked, so that no log, script, test or document of ours carries it (owner condition U-141). The check names files, never the password.
viewer_password_only_where_allowed() {
  local pw files
  pw=$(viewer_password)
  [ -n "$pw" ] || { echo "no VIEWERPASSWORD in src/OcuRush/Product/*.cls"; return 1; }
  files=$(git ls-files -co --exclude-standard | grep -v -e '^_bmad-output/' | while IFS= read -r f; do [ -f "$f" ] && grep -lF -- "$pw" "$f"; done)
  [ "$files" = "$(printf '%s\n%s' README.md src/OcuRush/Product/Viewer.cls)" ] || { echo "files holding the viewer's password: $files"; return 1; }
}
check "the viewer's password is only in README.md and in the VIEWERPASSWORD class" viewer_password_only_where_allowed

# Story 8.3: the README's shape and its numbers, each checked on the README and on a copy that breaks it (the broken copy must fail and name the part).
CONFIG=src/OcuRush/Engine/Config.cls
VIEW=web/js/view.js
# section <file> <heading>: the lines of the README's section with that exact heading line, without it.
section() { awk -v h="$2" '/^## / { on = ($0 == h); next } on' "$1"; }
# param <name>: the value of the Config class's parameter.
param() { sed -n -E "s/^Parameter $1 = \"?([^\";]*)\"?;\$/\\1/p" "$CONFIG" | head -1; }

README_HEADINGS='## TL;DR
## Install
## Try a warehouse task
## The warehouse dashboard
## What is real here
## Rush Week: the entry'"'"'s own dataset
## Install with IPM
## The online demo
## Bonuses'
readme_headings() {
  local have
  have=$(grep -E '^## ' "$1")
  [ "$have" = "$README_HEADINGS" ] || { echo "README headings: the '##' headings are not the nine in order; they are: $(tr '\n' '|' <<<"$have")"; return 1; }
}

BONUS_TITLES='Build Your Own Dataset
Business Intelligence Visualization
Embedded Python
Docker Container Usage
IPM Package Deployment
Online Demo
Implement an InterSystems Community Idea
Find a Bug in Supply Chain Orchestrator
Complete the Survey
First Article on Developer Community
Second Article on Developer Community
Video'
CLAIMED_BONUSES='Build Your Own Dataset
Embedded Python
Docker Container Usage
IPM Package Deployment
Online Demo
Find a Bug in Supply Chain Orchestrator
Complete the Survey
First Article on Developer Community
Second Article on Developer Community'
# bonus_rows <README>: the table's data rows under "## Bonuses", one per line: title, proof and added, tab-separated and trimmed.
bonus_rows() {
  section "$1" '## Bonuses' | awk -F'|' '
    /^\|/ {
      n++
      if (n <= 2) next
      for (i = 2; i <= 4; i++) { gsub(/^ +| +$/, "", $i) }
      printf "%s\t%s\t%s\n", $2, $3, $4
    }'
}
readme_bonus_table() {
  local head titles rows row title proof added
  head=$(section "$1" '## Bonuses' | grep -E '^\|' | head -1)
  [ "$head" = '| Bonus Title | Proof | Added |' ] || { echo "bonus table: the header is not 'Bonus Title | Proof | Added' (it is: $head)"; return 1; }
  rows=$(bonus_rows "$1")
  titles=$(cut -f1 <<<"$rows")
  # Only completed bonuses are listed (owner, 2026-12-14): each row is one of the staff template's 12 titles, at most once, in the template's order.
  local expect
  expect=$(grep -x -F -f <(printf '%s\n' "$titles") <<<"$BONUS_TITLES")
  [ "$titles" = "$expect" ] || { echo "bonus table: the rows are not the staff template's titles, each once, in its order (they are: $(tr '\n' '|' <<<"$titles"))"; return 1; }
  # Split on each tab: read with IFS set to a tab would join two tabs and lose an empty Proof cell.
  while IFS= read -r row; do
    title=${row%%$'\t'*} row=${row#*$'\t'}
    proof=${row%%$'\t'*} added=${row#*$'\t'}
    case $added in
      '+') [ -n "$proof" ] || { echo "bonus table: the claimed row '$title' has no proof"; return 1; } ;;
      '') echo "bonus table: the row '$title' is listed and not claimed; list only completed bonuses"; return 1 ;;
      *) echo "bonus table: the row '$title' has '$added' in Added; it is '+' or empty"; return 1 ;;
    esac
  done <<<"$rows"
  while IFS= read -r title; do
    awk -F'\t' -v t="$title" '$1 == t && $3 == "+" { found = 1 } END { exit !found }' <<<"$rows" || { echo "bonus table: the row '$title' is not claimed"; return 1; }
  done <<<"$CLAIMED_BONUSES"
}

# readme_teaser <README> <ASSETS.md> <view.js> <Config.cls>: the README's TL;DR holds the page's teaser words with the demo's address, ASSETS.md has a row with the same
# link and note, and the README never says Santa.
readme_teaser() {
  local readme=$1 assets=$2 view=$3 config=$4 link note url line plain
  link=$(sed -n -E "s/.*TEASER = Object.freeze\(\{ link: '([^']*)', note: '([^']*)' \}\);.*/\\1/p" "$view" | head -1)
  note=$(sed -n -E "s/.*TEASER = Object.freeze\(\{ link: '([^']*)', note: '([^']*)' \}\);.*/\\2/p" "$view" | head -1)
  url=$(sed -n -E 's/^Parameter DEMOTEASER = "([^"]*)";$/\1/p' "$config" | head -1)
  [ -n "$link" ] && [ -n "$note" ] && [ -n "$url" ] || { echo "teaser: the words or the address were not read from $view and $config"; return 1; }
  line="[$link]($url)$note"
  section "$readme" '## TL;DR' | grep -qxF -- "$line" || { echo "teaser: the README's TL;DR has no line equal to the page's teaser: $line"; return 1; }
  plain=${note#: }
  grep -F -- "$url" "$assets" | grep -qF -- "| $link |" && grep -F -- "$url" "$assets" | grep -qF -- "| $plain |" || { echo "teaser: ASSETS.md has no teaser row with the link $url, '$link' and the note '$plain'"; return 1; }
  ! grep -qi 'santa' "$readme" || { echo "teaser: the README says Santa"; return 1; }
}
no_video_file() {
  local found
  found=$({ git -c core.quotePath=false ls-files -co --exclude-standard; [ $# -eq 0 ] || printf '%s\n' "$@"; } | grep -i -E '\.(mp4|mov|webm|mkv|avi|m4v)$')
  [ -z "$found" ] || { echo "teaser: a video file is in the repository: $found"; return 1; }
}

# figure_is <label> <parameter> <divisor> <the README's number>: the README's figure is the parameter's value in minutes (or places).
figure_is() {
  local want have
  want=$(param "$2")
  [[ $want =~ ^[1-9][0-9]*$ ]] || { echo "figures: $2 reads '$want' in $CONFIG"; return 1; }
  have=$4
  [ "$have" = "$((want / $3))" ] || { echo "figures: the README's $1 is '$have'; $2 is $((want / $3))"; return 1; }
}
# word_number <word or digits>: the number a figure is written as ("one" to "ten" or digits).
word_number() {
  case $1 in
    one) echo 1 ;; two) echo 2 ;; three) echo 3 ;; four) echo 4 ;; five) echo 5 ;; six) echo 6 ;; seven) echo 7 ;; eight) echo 8 ;; nine) echo 9 ;; ten) echo 10 ;;
    *) echo "$1" ;;
  esac
}
readme_figures() {
  local readme=$1 dash demo a b c d rc=0
  dash=$(section "$readme" '## The warehouse dashboard')
  demo=$(section "$readme" '## The online demo')
  a=$(sed -n -E 's/.*within ([0-9]+) minutes, or within [0-9]+ minutes if someone else is waiting.*/\1/p' <<<"$dash" | head -1)
  b=$(sed -n -E 's/.*within [0-9]+ minutes, or within ([0-9]+) minutes if someone else is waiting.*/\1/p' <<<"$dash" | head -1)
  figure_is "idle minutes of a seat nobody waits for (dashboard section)" SEATIDLEALONE 60 "$a" || rc=1
  figure_is "idle minutes of a seat someone waits for (dashboard section)" SEATIDLEWAITING 60 "$b" || rc=1
  a=$(sed -n -E 's/.*up to ([0-9]+) more wait in a queue.*/\1/p' <<<"$demo" | head -1)
  b=$(sed -n -E 's/.*the seat passes on after ([0-9]+) minutes without activity.*/\1/p' <<<"$demo" | head -1)
  c=$(sed -n -E 's/.*or after ([0-9]+) minutes without a game action and a ([a-z0-9]+)-minute notice.*/\1/p' <<<"$demo" | head -1)
  d=$(sed -n -E 's/.*or after ([0-9]+) minutes without a game action and a ([a-z0-9]+)-minute notice.*/\2/p' <<<"$demo" | head -1)
  figure_is "queue size (demo section)" QUEUECAP 1 "$a" || rc=1
  figure_is "idle minutes of a seat someone waits for (demo section)" SEATIDLEWAITING 60 "$b" || rc=1
  figure_is "minutes without a game action (demo section)" SEATACTIONIDLE 60 "$c" || rc=1
  figure_is "notice minutes (demo section)" SEATNOTICE 60 "$(word_number "$d")" || rc=1
  return "$rc"
}

# readme_dashboard_words <README>: the dashboard section says R5: the new tab and the hidden game tab, the result kept after the seat ends, and how the
# supplier on-time figure is rounded (DW-242, U-150, U-51).
readme_dashboard_words() {
  local sec rc=0 piece
  sec=$(section "$1" '## The warehouse dashboard')
  while IFS= read -r piece; do
    grep -qF -- "$piece" <<<"$sec" || { echo "dashboard section: it does not say '$piece'"; rc=1; }
  done <<'PIECES'
The link opens the dashboard in a new tab, and the game tab sends nothing while it is hidden.
The game tab then still shows the season's result, and taking the seat again starts a new game.
The supplier on-time figure is the product's on-time KPI value as the product rounds it.
PIECES
  return "$rc"
}

# number_word <n>: a whole number from 1 to 10 as the README writes it.
number_word() {
  case $1 in
    1) echo one ;; 2) echo two ;; 3) echo three ;; 4) echo four ;; 5) echo five ;; 6) echo six ;; 7) echo seven ;; 8) echo eight ;; 9) echo nine ;; 10) echo ten ;;
    *) echo "$1" ;;
  esac
}
# readme_rushweek <README> <season.json>: the Rush Week section's figures are the season's own: the number of game days, the first and the last day, the day 0 date, the prefix, the
# counts of the rows the generator adds, and which days are damp (the recorded sample the design gives a day peaks at or above the season's humidity line) and which are not.
readme_rushweek() {
  local readme=$1 season=$2 sec n first last year zero prefix trucks lots forecasts total days rc=0
  sec=$(section "$readme" "## Rush Week: the entry's own dataset")
  need() { grep -qF -- "$2" <<<"$sec" || { echo "Rush Week: the README does not say '$2' ($1 is that in $season)"; rc=1; }; }
  n=$(jq -r '.days | length' "$season")
  first=$(jq -r '.days[0] | (.date | strptime("%Y-%m-%d") | mktime | strftime("%A, %B ")) + (.date[8:] | tonumber | tostring)' "$season")
  last=$(jq -r '.days[-1] | (.date | strptime("%Y-%m-%d") | mktime | strftime("%A, %B ")) + (.date[8:] | tonumber | tostring)' "$season")
  year=$(jq -r '.days[-1].date[0:4]' "$season")
  zero=$(jq -r '.dayZero | (strptime("%Y-%m-%d") | mktime | strftime("%A, %B ")) + (.[8:] | tonumber | tostring)' "$season")
  prefix=$(jq -r '.design.idPrefix' "$season")
  trucks=$(jq -r '.design.trucks | length' "$season")
  lots=$(jq -r '.design.lots | length' "$season")
  forecasts=$(jq -r '.design.forecasts | length' "$season")
  total=$((trucks * 4 + lots + forecasts))
  need "the number of days" "It is $(number_word "$n") game days, $first to $last, $year, played from the contest's supplied data as of $zero."
  need "the id prefix" "all with the prefix \`$prefix\`"
  need "the rows added" "adds $total rows to six of the supplied files"
  need "the rows added" "$(number_word "$trucks") trucks with their lines and purchase orders, $(number_word "$lots") lots and $(number_word "$forecasts") firm orders"
  days=$(dry_damp_days "$season") || { echo "Rush Week: the season has no damp day, or only damp days; the README's sentence on the kinds of scene does not apply"; return 1; }
  need "the dry days" "${days%%$'\t'*} raise a late truck and an expiring lot"
  need "the damp days" "${days#*$'\t'} a late truck and damp air"
  return "$rc"
}

# readme_second_season <README> <season.json>: the Rush Week section's subsection for a second season says, in the season's own figures, its title, its number of game days, the first and the last
# day and the day 0 date, the prefix, the rows the generator adds and in how many files, the size of a firm order, which days are damp and which dry, that live weather can bring damp air on any
# day, and the line that chooses it (the reload command carrying the season's id) and how to go back. Built from section, number_word and dry_damp_days.
readme_second_season() {
  local readme=$1 season=$2 sec sub title id n first last year zero prefix trucks lots forecasts total files days rc=0 truck_word qty
  sec=$(section "$readme" "## Rush Week: the entry's own dataset")
  title=$(jq -r '.title' "$season")
  id=$(jq -r '.id' "$season")
  sub=$(awk -v h="### $title, a second season" '/^### / { on = ($0 == h); next } /^## / { on = 0 } on' <<<"$sec")
  [ -n "$sub" ] || { echo "second season: the Rush Week section has no '### $title, a second season' subsection"; return 1; }
  need() { grep -qF -- "$2" <<<"$sub" || { echo "second season: the README does not say '$2' ($1 is that in $season)"; rc=1; }; }
  n=$(jq -r '.days | length' "$season")
  first=$(jq -r '.days[0] | (.date | strptime("%Y-%m-%d") | mktime | strftime("%A, %B ")) + (.date[8:] | tonumber | tostring)' "$season")
  last=$(jq -r '.days[-1] | (.date | strptime("%Y-%m-%d") | mktime | strftime("%A, %B ")) + (.date[8:] | tonumber | tostring)' "$season")
  year=$(jq -r '.days[-1].date[0:4]' "$season")
  zero=$(jq -r '.dayZero | (strptime("%Y-%m-%d") | mktime | strftime("%A, %B ")) + (.[8:] | tonumber | tostring)' "$season")
  prefix=$(jq -r '.design.idPrefix' "$season")
  trucks=$(jq -r '(.design.trucks // []) | length' "$season")
  lots=$(jq -r '(.design.lots // []) | length' "$season")
  forecasts=$(jq -r '(.design.forecasts // []) | length' "$season")
  total=$((trucks * 4 + lots + forecasts))
  files=$(( (forecasts > 0 ? 1 : 0) + (trucks > 0 ? 4 : 0) + (lots > 0 ? 1 : 0) ))
  truck_word=trucks; [ "$trucks" -eq 1 ] && truck_word=truck
  need "the number of days" "$title has $(number_word "$n") game days, $first to $last, $year, from the same supplied data as of $zero."
  need "the id prefix" "with the prefix \`$prefix\`"
  need "the rows added" "adds $(number_word "$total") rows to $(number_word "$files") of the supplied files"
  need "the trucks added" "$(number_word "$trucks") $truck_word"
  [ "$lots" -gt 0 ] || need "the lots added (none)" "It adds no lot"
  if [ "$forecasts" -gt 0 ]; then
    qty=$(jq -r '.design.forecasts[0].quantity' "$season" | awk '{ n = $0; s = ""; while (length(n) > 3) { s = "," substr(n, length(n) - 2) s; n = substr(n, 1, length(n) - 3) } print n s }')
    need "the size of a firm order" "are $qty gingerbread house kit baskets each"
  fi
  days=$(dry_damp_days "$season") || { echo "second season: the season has no damp day, or only damp days; the README's sentence on the weather does not apply"; return 1; }
  need "the damp and dry days" "damp on ${days#*$'\t'} and dry on ${days%%$'\t'*}"
  need "the live-weather caveat" "In live weather a damp forecast can bring damp air on any day."
  need "the line that chooses it" "bash ci/content-reload.sh \"\$(docker compose ps -q iris)\" $id"
  need "the way back" "with \`rush-week\` in place of \`$id\` to go back"
  return "$rc"
}

# second_season_folder <season folder>: no file of a second season's folder marks an object literal, and each scene uses only the art ids late-truck-bay, short-dated-shelf and
# damp-dock-door, the ones Rush Week's scenes use (so ASSETS.md needs no row for it, Story 11.1c). The folder's report is ci/gate.sh content's to check.
second_season_folder() {
  local dir=$1 rc=0 f art
  for f in "$dir/season.json" "$dir"/scenes/*.json; do
    if jq -e '[.. | objects | select(.literal == true)] | length > 0' "$f" >/dev/null; then
      echo "second season: ${f#"$dir"/} marks an object literal"
      rc=1
    fi
    art=$(jq -r '.art // empty' "$f")
    case $art in
      ''|late-truck-bay|short-dated-shelf|damp-dock-door) ;;
      *) echo "second season: ${f#"$dir"/} uses the art id $art, which is not one of Rush Week's"; rc=1 ;;
    esac
  done
  return "$rc"
}

# readme_ipm_sentences <README>: the IPM section says how to verify the install, the open routes, the four stops and the administrator sign-in (DW-246, U-153).
readme_ipm_sentences() {
  local sec link rc=0 piece
  sec=$(section "$1" '## Install with IPM')
  link=$(dashboard_link)
  while IFS= read -r piece; do
    grep -qF -- "$piece" <<<"$sec" || { echo "IPM section: it does not say '$piece'"; rc=1; }
  done <<PIECES
The install has worked when IPM prints \`Activate SUCCESS\`
\`Install: done\`
\`/ocurush/api/health\`
without sign-in on the instance's own web port
anyone who can reach the web port can play the game and call its API
in four cases: in a namespace other than SC, inside a transaction, when UnknownUser holds %All, and when the instance's web server is off or has no port
A package install makes no viewer account
sign in with an administrator account of the instance
Install it on a fresh instance of the Supply Chain Orchestrator Community Edition image, \`containers.intersystems.com/intersystems/supplychainorchestrator-community:2026.1-1.7.3\`.
It does not install on plain InterSystems IRIS.
The install changes the instance: it adds a service user with its roles and a stored credential, web applications without sign-in, production items, KPIs, cubes, a dashboard in the BI library, and the kit's and the season's rows.
It also turns on IRIS BI for the product's web application, adds objects and attributes to the product's data model, and gives the game's engine a routine application and SQL privileges.
The kit load needs internet access.
If the kit tables already hold other rows, the install stops part way.
There is no uninstall: to remove OcuRush, remove the instance.
Running the command again starts a new game, puts the game's settings back to the install's values and gives the service user a new password.
$link
PIECES
  return "$rc"
}

# readme_ipm_rerun <README>: the IPM section no longer says that running the command again "changes nothing" (a rerun starts a new game, DW-265).
readme_ipm_rerun() {
  ! grep -qF 'changes nothing' <<<"$(section "$1" '## Install with IPM')" || { echo "IPM section: it still says that a rerun 'changes nothing'"; return 1; }
}

# signin_phrase_shared <README> <Installer.cls>: the README's IPM section and the package line of the installer's closing lines tell the reader to sign in with
# the same words (DW-265).
signin_phrase_shared() {
  local phrase='sign in with an administrator account of the instance' line
  grep -qF -- "$phrase" <<<"$(section "$1" '## Install with IPM')" || { echo "IPM section: it does not say '$phrase'"; return 1; }
  line=$(awk '/^ClassMethod ClosingLines\(/ { on = 1 } on && /Dashboard: open/ { print; exit }' "$2")
  grep -qF -- "$phrase" <<<"$line" || { echo "the installer's package closing line does not say '$phrase'"; return 1; }
}

# readme_ipm_form <README>: the IPM section's sentence on the clone folder goes with the block's form (D3, D9): the load form's section names the block's
# folder, and the release form's section no longer says to load from a clone.
readme_ipm_form() {
  local block sec folder
  block=$(bash ci/readme-block.sh "$1" ipm-commands) || { echo "IPM form: the README has no ipm-commands block"; return 1; }
  sec=$(section "$1" '## Install with IPM')
  case $block in
    'zpm "install ocurush"')
      ! grep -qF -- 'a clone of this repository' <<<"$sec" || { echo "IPM form: the block is the release form and the section still says to load from a clone"; return 1; } ;;
    'zpm "load '*'"')
      folder=${block#zpm \"load } folder=${folder%\"}
      grep -qF -- "from a clone of this repository in $folder." <<<"$sec" || { echo "IPM form: the section does not name the load form's folder $folder"; return 1; } ;;
    *) echo "IPM form: the block is neither form: $block"; return 1 ;;
  esac
}

# weather_listed <ASSETS.md>: every recorded weather sample of content/weather/ is named in ASSETS.md.
weather_listed() {
  local f rc=0
  for f in content/weather/*.json; do
    grep -qF -- "\`$f\`" "$1" || { echo "ASSETS.md does not name the weather sample $f"; rc=1; }
  done
  return "$rc"
}

README_SCRATCH=$(mktemp -d) || exit 1
trap 'rm -rf "$README_SCRATCH"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
# swap_rows <title> <title> <file>: the file with the two table rows that start with those titles exchanged.
swap_rows() {
  awk -v a="| $1 |" -v b="| $2 |" '
    { lines[NR] = $0; if (index($0, a) == 1) ia = NR; if (index($0, b) == 1) ib = NR }
    END {
      t = lines[ia]; lines[ia] = lines[ib]; lines[ib] = t
      for (i = 1; i <= NR; i++) print lines[i]
    }' "$3"
}

check "README has the nine '##' headings in order" readme_headings README.md
check "README's bonus table lists only completed bonuses: template titles in its order, each with a proof and +, every claimed one present" readme_bonus_table README.md
check "README's TL;DR holds the page's teaser line, ASSETS.md has its row, and the README never says Santa" readme_teaser README.md ASSETS.md "$VIEW" "$CONFIG"
check "no video file is tracked or about to be" no_video_file
check "README's idle minutes, queue size, action minutes and notice are Config's" readme_figures README.md
SEASON=content/rush-week/season.json
check "README's Rush Week section holds the season's days, dates, prefix, row counts and damp days (content/rush-week/season.json)" readme_rushweek README.md "$SEASON"
SECOND=content/gingerbread-week/season.json
check "README's Rush Week section has a subsection for the second season with its days, prefix, row counts, damp days and the line that chooses it (content/gingerbread-week/season.json)" readme_second_season README.md "$SECOND"
check "the second season's folder holds no literal text and only Rush Week's art ids (content/gingerbread-week)" second_season_folder "${SECOND%/season.json}"
check "README's IPM section holds the sentences on verifying, the open routes, the four stops and the administrator sign-in" readme_ipm_sentences README.md
check "README's IPM section no longer says that running the command again changes nothing" readme_ipm_rerun README.md
check "README's IPM section and the installer's package closing line share the sign-in phrase" signin_phrase_shared README.md src/OcuRush/Install/Installer.cls
check "README's dashboard section holds R5's sentences on the new tab, the kept result and the rounded on-time figure" readme_dashboard_words README.md
check "README's IPM sentence on the clone folder goes with the ipm-commands block's form" readme_ipm_form README.md
check "ASSETS.md names every recorded weather sample" weather_listed ASSETS.md

swap_rows 'Embedded Python' 'Docker Container Usage' README.md >"$README_SCRATCH/readme-swapped.md"
awk 'NR == FNR { if ($0 ~ /^\| .* \| \+ \|$/) last = FNR; next } { print } FNR == last { print "| Video | | |" }' README.md README.md >"$README_SCRATCH/readme-unclaimed-row.md"
awk '{ print } /^\| Find a Bug in Supply Chain Orchestrator \|/ { print "| Best Game Ever | a link | + |" }' README.md >"$README_SCRATCH/readme-other-title.md"
sed -E 's/^\| Bonus Title \| Proof \| Added \|$/| Bonus | Proof | Added |/' README.md >"$README_SCRATCH/readme-bonus-head.md"
sed -E 's/^## The online demo$/## Demo/' README.md >"$README_SCRATCH/readme-heading.md"
sed -E 's/made by the author with/made by the owner with/' README.md >"$README_SCRATCH/readme-owner.md"
sed -E 's/within 30 minutes/within 20 minutes/' README.md >"$README_SCRATCH/readme-30.md"
sed -E 's/within 3 minutes/within 4 minutes/' README.md >"$README_SCRATCH/readme-3.md"
sed -E 's/up to 20 more wait/up to 25 more wait/' README.md >"$README_SCRATCH/readme-queue.md"
sed -E 's/after 5 minutes without a game action/after 6 minutes without a game action/' README.md >"$README_SCRATCH/readme-action.md"
sed -E 's/a one-minute notice/a two-minute notice/' README.md >"$README_SCRATCH/readme-notice.md"
sed -E "s/without sign-in on the instance's own web port\\./with a sign-in./" README.md >"$README_SCRATCH/readme-open-routes.md"
sed -E 's/ The kit load needs internet access\.//' README.md >"$README_SCRATCH/readme-no-internet.md"
sed -E 's/ There is no uninstall: to remove OcuRush, remove the instance\.//' README.md >"$README_SCRATCH/readme-no-uninstall.md"
sed -E "s/Running the command again starts a new game, puts the game's settings back to the install's values and gives the service user a new password\\./Running the command again changes nothing./" README.md >"$README_SCRATCH/readme-rerun-old.md"
sed -E 's/sign in with an administrator account of the instance/sign in with an account of the instance/' README.md >"$README_SCRATCH/readme-signin.md"
sed -E 's/sign in with an administrator account of the instance\./sign in with an account of this instance that may open \/csp\/sc./' src/OcuRush/Install/Installer.cls >"$README_SCRATCH/Installer-signin.cls"
{ cat README.md; echo 'A Santa is in the game.'; } >"$README_SCRATCH/readme-santa.md"
sed -E 's/It is five game days/It is six game days/' README.md >"$README_SCRATCH/readme-rw-days.md"
sed -E 's/to Friday, December 18, 2026/to Friday, December 19, 2026/' README.md >"$README_SCRATCH/readme-rw-last.md"
sed -E 's/as of Friday, December 11/as of Thursday, December 10/' README.md >"$README_SCRATCH/readme-rw-zero.md"
sed -E 's/all with the prefix `RW`/all with the prefix `XX`/' README.md >"$README_SCRATCH/readme-rw-prefix.md"
sed -E 's/adds 20 rows/adds 21 rows/' README.md >"$README_SCRATCH/readme-rw-rows.md"
sed -E 's/four trucks with/five trucks with/' README.md >"$README_SCRATCH/readme-rw-trucks.md"
sed -E 's/Thursday and Friday a late truck and damp air/Wednesday and Friday a late truck and damp air/' README.md >"$README_SCRATCH/readme-rw-damp.md"
sed -E 's/gingerbread-week$/rush-week/' README.md >"$README_SCRATCH/readme-gw-other-id.md"
jq '.days |= .[0:3]' "$SECOND" >"$README_SCRATCH/season-gw-three-days.json"
jq '.design.forecasts |= map(.quantity = 1100)' "$SECOND" >"$README_SCRATCH/season-gw-quantity.json"
sed -E 's/damp on Monday and Thursday and dry on Tuesday and Wednesday/damp on Monday and Friday and dry on Tuesday and Wednesday/' README.md >"$README_SCRATCH/readme-gw-damp.md"
sed -E 's/adds six rows to five of the supplied files/adds seven rows to five of the supplied files/' README.md >"$README_SCRATCH/readme-gw-rows.md"
sed -E 's/to go back\./to stay./' README.md >"$README_SCRATCH/readme-gw-back.md"
sed -E 's/^### Gingerbread Week, a second season$/### Gingerbread Week/' README.md >"$README_SCRATCH/readme-gw-heading.md"
sed -E 's/kinds of scene\. In live weather a damp forecast can bring damp air on any day\./kinds of scene./' README.md >"$README_SCRATCH/readme-gw-live.md"
for v in literal art; do mkdir -p "$README_SCRATCH/gw-$v" && cp -R "${SECOND%/season.json}/." "$README_SCRATCH/gw-$v/"; done
jq '.literal = true' "$README_SCRATCH/gw-literal/scenes/expiry-monday.json" >"$README_SCRATCH/gw-literal/scenes/x.json" && mv "$README_SCRATCH/gw-literal/scenes/x.json" "$README_SCRATCH/gw-literal/scenes/expiry-monday.json"
jq '.art = "tinsel-bay"' "$README_SCRATCH/gw-art/scenes/expiry-monday.json" >"$README_SCRATCH/gw-art/scenes/x.json" && mv "$README_SCRATCH/gw-art/scenes/x.json" "$README_SCRATCH/gw-art/scenes/expiry-monday.json"
jq '.design.weather |= map(if .date == "2026-12-16" then .sample = "nws-2026-12-07" else . end)' "$SEASON" >"$README_SCRATCH/season-damp-wednesday.json"
jq '.days |= .[0:4]' "$SEASON" >"$README_SCRATCH/season-four-days.json"
grep -v -F -- 'nws-2026-12-08.json' ASSETS.md >"$README_SCRATCH/assets-weather.md"
grep -v -F -- 'Ejkxns9Mv6c' ASSETS.md >"$README_SCRATCH/assets-teaser.md"
sed -E 's/^(\| Online Demo \|) [^|]* (\| \+ \|)$/\1 \2/' README.md >"$README_SCRATCH/readme-demo-no-proof.md"
grep -v -E '^\| Find a Bug in Supply Chain Orchestrator \|' README.md >"$README_SCRATCH/readme-bug-unclaimed.md"
sed -E "s/ The game tab then still shows the season's result, and taking the seat again starts a new game\\.//" README.md >"$README_SCRATCH/readme-no-kept-result.md"
sed -E 's#^It installs OcuRush from the community package registry\.#It loads OcuRush from a clone of this repository in /home/irisowner/OcuRush.#' README.md >"$README_SCRATCH/readme-release-with-clone.md"
sed -E -e 's#^zpm "install ocurush"$#zpm "load /home/irisowner/OcuRush"#' -e 's#^It installs OcuRush from the community package registry\.#It loads OcuRush from a clone of this repository in /home/irisowner/repo.#' README.md >"$README_SCRATCH/readme-other-clone.md"
check "a claimed bonus row with no proof is found as such" fails_with "the claimed row 'Online Demo' has no proof" readme_bonus_table "$README_SCRATCH/readme-demo-no-proof.md"
check "a claimed bonus row taken out is found" fails_with "the row 'Find a Bug in Supply Chain Orchestrator' is not claimed" readme_bonus_table "$README_SCRATCH/readme-bug-unclaimed.md"
check "a dashboard section without the kept-result sentence is found" fails_with "The game tab then still shows the season's result" readme_dashboard_words "$README_SCRATCH/readme-no-kept-result.md"
check "a release-form block whose section still names the clone folder is found" fails_with "still says to load from a clone" readme_ipm_form "$README_SCRATCH/readme-release-with-clone.md"
check "a load-form block whose section names another folder is found" fails_with "does not name the load form's folder /home/irisowner/OcuRush" readme_ipm_form "$README_SCRATCH/readme-other-clone.md"
check "a video file of another container format in the listing is found" fails_with "a video file is in the repository" no_video_file "media/teaser.mkv"
check "a README with two bonus rows swapped is found" fails_with "bonus table: the rows are not the staff template's titles" readme_bonus_table "$README_SCRATCH/readme-swapped.md"
check "a README that lists a bonus it does not claim is found" fails_with "listed and not claimed" readme_bonus_table "$README_SCRATCH/readme-unclaimed-row.md"
check "a README with a bonus title outside the template is found" fails_with "bonus table: the rows are not the staff template's titles" readme_bonus_table "$README_SCRATCH/readme-other-title.md"
check "a README with another bonus table header is found" fails_with "the header" readme_bonus_table "$README_SCRATCH/readme-bonus-head.md"
check "a README with a renamed heading is found" fails_with "README headings" readme_headings "$README_SCRATCH/readme-heading.md"
check "a teaser note that says the owner is found" fails_with "teaser:" readme_teaser "$README_SCRATCH/readme-owner.md" ASSETS.md "$VIEW" "$CONFIG"
check "an ASSETS.md with no teaser row is found" fails_with "ASSETS.md has no teaser row" readme_teaser README.md "$README_SCRATCH/assets-teaser.md" "$VIEW" "$CONFIG"
check "a video file in the listing is found" fails_with "a video file is in the repository" no_video_file "media/trailer.mp4"
check "a README that says Santa is found" fails_with "says Santa" readme_teaser "$README_SCRATCH/readme-santa.md" ASSETS.md "$VIEW" "$CONFIG"
check "a README minute figure that is not SEATIDLEALONE is found" fails_with "SEATIDLEALONE" readme_figures "$README_SCRATCH/readme-30.md"
check "a README minute figure that is not SEATIDLEWAITING is found" fails_with "SEATIDLEWAITING" readme_figures "$README_SCRATCH/readme-3.md"
check "a README queue size that is not QUEUECAP is found" fails_with "QUEUECAP" readme_figures "$README_SCRATCH/readme-queue.md"
check "a README action minute figure that is not SEATACTIONIDLE is found" fails_with "SEATACTIONIDLE" readme_figures "$README_SCRATCH/readme-action.md"
check "a README notice that is not SEATNOTICE is found" fails_with "SEATNOTICE" readme_figures "$README_SCRATCH/readme-notice.md"
check "a README that says another number of game days is found" fails_with "It is five game days" readme_rushweek "$README_SCRATCH/readme-rw-days.md" "$SEASON"
check "a README that gives another last day is found" fails_with "December 18" readme_rushweek "$README_SCRATCH/readme-rw-last.md" "$SEASON"
check "a README that gives another day 0 is found" fails_with "as of Friday, December 11" readme_rushweek "$README_SCRATCH/readme-rw-zero.md" "$SEASON"
check "a README that gives another row prefix is found" fails_with "the prefix \`RW\`" readme_rushweek "$README_SCRATCH/readme-rw-prefix.md" "$SEASON"
check "a README that gives another total of rows is found" fails_with "adds 20 rows" readme_rushweek "$README_SCRATCH/readme-rw-rows.md" "$SEASON"
check "a README that gives another number of trucks is found" fails_with "four trucks with" readme_rushweek "$README_SCRATCH/readme-rw-trucks.md" "$SEASON"
check "a README that names other damp days is found" fails_with "Thursday and Friday a late truck and damp air" readme_rushweek "$README_SCRATCH/readme-rw-damp.md" "$SEASON"
check "a season whose Wednesday is damp makes the README's damp days wrong" fails_with "damp air" readme_rushweek README.md "$README_SCRATCH/season-damp-wednesday.json"
check "a season of four days makes the README's number of days wrong" fails_with "It is four game days" readme_rushweek README.md "$README_SCRATCH/season-four-days.json"
check "a README whose command names another season is found" fails_with "the line that chooses it" readme_second_season "$README_SCRATCH/readme-gw-other-id.md" "$SECOND"
check "a season of three days makes the README's second-season number of days wrong" fails_with "Gingerbread Week has three game days" readme_second_season README.md "$README_SCRATCH/season-gw-three-days.json"
check "a season whose firm orders are another size makes the README's second-season figure wrong" fails_with "the size of a firm order" readme_second_season README.md "$README_SCRATCH/season-gw-quantity.json"
check "a README that names other damp days for the second season is found" fails_with "the damp and dry days" readme_second_season "$README_SCRATCH/readme-gw-damp.md" "$SECOND"
check "a README that gives another number of rows for the second season is found" fails_with "the rows added" readme_second_season "$README_SCRATCH/readme-gw-rows.md" "$SECOND"
check "a README that does not say how to go back is found" fails_with "the way back" readme_second_season "$README_SCRATCH/readme-gw-back.md" "$SECOND"
check "a README without the second season's subsection is found" fails_with "has no '### Gingerbread Week, a second season' subsection" readme_second_season "$README_SCRATCH/readme-gw-heading.md" "$SECOND"
check "a README whose second-season passage drops the live-weather caveat is found" fails_with "the live-weather caveat" readme_second_season "$README_SCRATCH/readme-gw-live.md" "$SECOND"
check "a second-season scene marked literal is found" fails_with "marks an object literal" second_season_folder "$README_SCRATCH/gw-literal"
check "a second-season scene with another art id is found" fails_with "uses the art id tinsel-bay" second_season_folder "$README_SCRATCH/gw-art"
check "a README IPM section without the open-routes sentence is found" fails_with "without sign-in on the instance's own web port" readme_ipm_sentences "$README_SCRATCH/readme-open-routes.md"
check "a README IPM section without the kit's internet sentence is found" fails_with "The kit load needs internet access." readme_ipm_sentences "$README_SCRATCH/readme-no-internet.md"
check "a README IPM section without the no-uninstall sentence is found" fails_with "There is no uninstall" readme_ipm_sentences "$README_SCRATCH/readme-no-uninstall.md"
check "a README IPM section that says a rerun changes nothing lacks the rerun sentence" fails_with "starts a new game, puts the game's settings back" readme_ipm_sentences "$README_SCRATCH/readme-rerun-old.md"
check "a README IPM section that says a rerun changes nothing is found" fails_with "still says that a rerun 'changes nothing'" readme_ipm_rerun "$README_SCRATCH/readme-rerun-old.md"
check "a README whose sign-in words differ from the installer's are found" fails_with "does not say 'sign in with an administrator account of the instance'" signin_phrase_shared "$README_SCRATCH/readme-signin.md" src/OcuRush/Install/Installer.cls
check "an installer whose package closing line has other sign-in words is found" fails_with "the installer's package closing line does not say" signin_phrase_shared README.md "$README_SCRATCH/Installer-signin.cls"
check "an ASSETS.md that does not name a weather sample is found" fails_with "nws-2026-12-08.json" weather_listed "$README_SCRATCH/assets-weather.md"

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
