#!/usr/bin/env bash
# Static checks of the page under web/ (Story 4.1): the page renders the server's text and keeps nothing.
#   - no innerHTML, outerHTML, insertAdjacentHTML, document.write, eval, Function( (with or without new) or a string
#     given to setTimeout or setInterval in any .js file under web/js (its folders included), and no
#     localStorage or cookie access anywhere, and sessionStorage only in web/js/api.js, only through the constant SEAT_KEY, which holds the
#     one key 'ocurush.seat' (Story 4.2: the seat token);
#   - fetch( appears only in web/js/api.js;
#   - no http:// or https:// anywhere in web/;
#   - only .js modules (and dot files) under web/js;
#   - no non-ASCII byte in web/js (escape sequences instead);
#   - every value of the WORDS object in web/js/view.js is free of digits;
#   - index.html has no inline script, inline style or event-handler attribute, so a default-src 'self' policy fits later.
# Each rule is also tried on a scratch tree that breaks it, so a scan that finds nothing is not taken for a pass.
# Needs: bash, grep, sed, awk. No Docker, no Node.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

SCRATCH=$(mktemp -d) || exit 1
cleanup() { rm -rf "$SCRATCH"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# scan <web-root>: one line per violation, naming the rule and the file; nothing when the tree is clean.
scan() {
  local root=$1 f
  while IFS= read -r f; do
    grep -nE 'innerHTML|outerHTML|insertAdjacentHTML|document\.write|\beval\(|\bFunction\(|DOMParser|createContextualFragment|srcdoc|\bimport[[:space:]]*\(' "$f" | sed "s|^|forbidden-call $(basename "$f"):|"
    grep -nE "set(Timeout|Interval)\([[:space:]]*[\"'\`]" "$f" | sed "s|^|forbidden-call $(basename "$f"):|"
    grep -nE 'XMLHttpRequest|WebSocket|EventSource|sendBeacon|indexedDB' "$f" | sed "s|^|network-api $(basename "$f"):|"
    grep -nE '\.style\b|setAttribute\([^)]*style|cssText|insertRule|adoptedStyleSheets|createElement\([^)]*style' "$f" | sed "s|^|style-value $(basename "$f"):|"
    grep -nE 'localStorage|document\.cookie' "$f" | sed "s|^|storage $(basename "$f"):|"
    case ${f#"$root"/} in
      js/api.js)
        grep -nE 'sessionStorage' "$f" | grep -vE 'sessionStorage\.(getItem|setItem|removeItem)\(SEAT_KEY[,)]' | sed "s|^|storage $(basename "$f"):|"
        [ "$(grep -cE "^const SEAT_KEY = 'ocurush\.seat';$" "$f")" -eq 1 ] || echo "storage-key $(basename "$f"): SEAT_KEY is not defined once as 'ocurush.seat'"
        ;;
      *)
        grep -nE 'sessionStorage' "$f" | sed "s|^|storage $(basename "$f"):|"
        grep -nE '\bfetch\(' "$f" | sed "s|^|fetch-outside-api $(basename "$f"):|"
        ;;
    esac
    LC_ALL=C grep -n "$(printf '[^\t -~]')" "$f" | sed "s|^|non-ascii $(basename "$f"):|"
  done < <(find "$root/js" -type f -name '*.js' 2>/dev/null | sort)
  grep -rnE 'https?://' "$root" | sed 's|^|external-url |'
  find "$root/js" -type f ! -name '.*' ! -name '*.js' 2>/dev/null | sed 's|^|non-js-module |'
  if [ -f "$root/js/view.js" ]; then
    awk '/^export const WORDS/ { on = 1; next } on && /^}\);/ { exit } on { print }' "$root/js/view.js" \
      | sed -E "s/^ *[A-Za-z]+: *//" | grep -n '[0-9]' | sed 's|^|digit-in-words |'
  fi
  if [ -f "$root/index.html" ]; then
    grep -nE '<style|[[:space:]]style=|[[:space:]]on[a-z]+=' "$root/index.html" | sed 's|^|inline-style-or-handler index.html:|'
    grep -nE '<script([^>]*)>' "$root/index.html" | grep -v 'src=' | sed 's|^|inline-script index.html:|'
  fi
}

# make_tree <name>: a scratch copy of web/ that the rule checks below break one rule at a time.
make_tree() {
  mkdir -p "$SCRATCH/$1"
  cp -R "$REPO/web/." "$SCRATCH/$1/"
}

clean_tree_has_no_violation() {
  local out
  out=$(scan "$REPO/web")
  [ -z "$out" ] || { printf '%s\n' "$out"; return 1; }
}
check "web/ breaks none of the rules" clean_tree_has_no_violation

web_has_the_page_files() {
  [ -f "$REPO/web/index.html" ] && [ -f "$REPO/web/js/api.js" ] && [ -f "$REPO/web/js/view.js" ] && [ -f "$REPO/web/js/main.js" ] \
    && grep -q '^export const WORDS = Object.freeze({$' "$REPO/web/js/view.js" \
    && [ "$(awk '/^export const WORDS/ { on = 1; next } on && /^}\);/ { exit } on { n++ } END { print n + 0 }' "$REPO/web/js/view.js")" -gt 20 ]
}
check "web/ holds the page, its three modules and a WORDS object the digit rule reads" web_has_the_page_files

# breaks <name> <rule>: the scratch tree <name> has been broken, and the scan names <rule> for it.
breaks() {
  local found
  found=$(scan "$SCRATCH/$1")
  grep -q "^$2" <<<"$found"
}

rule_forbidden_calls() {
  local call
  for call in 'el.innerHTML = x;' 'el.outerHTML = x;' 'el.insertAdjacentHTML("beforeend", x);' 'document.write(x);' 'eval(x);' 'new Function(x);' \
    'Function(x)();' 'setTimeout("go()", 9);' "setInterval('go()', 9);" 'new DOMParser().parseFromString(x, "text/html");' \
    'range.createContextualFragment(x);' 'frame.srcdoc = x;'; do
    make_tree call
    printf '%s\n' "$call" >>"$SCRATCH/call/js/main.js"
    breaks call forbidden-call || { echo "not found: $call"; return 1; }
    rm -rf "$SCRATCH/call"
  done
}
check "the scan finds each forbidden call" rule_forbidden_calls

rule_scans_the_folders_of_js() {
  make_tree deep
  mkdir -p "$SCRATCH/deep/js/lib"
  printf '%s\n' 'el.innerHTML = x;' 'fetch("/ocurush/api/state");' >"$SCRATCH/deep/js/lib/api.js"
  breaks deep forbidden-call && breaks deep fetch-outside-api
}
check "the scan reads the .js files in the folders of web/js, and only web/js/api.js may fetch" rule_scans_the_folders_of_js

rule_storage() {
  local use
  for use in 'localStorage.getItem("a");' 'sessionStorage.setItem("a", "b");' 'document.cookie = "a=b";'; do
    make_tree store
    printf '%s\n' "$use" >>"$SCRATCH/store/js/main.js"
    breaks store storage || { echo "not found: $use"; return 1; }
    rm -rf "$SCRATCH/store"
  done
  for use in 'localStorage.getItem("a");' 'document.cookie = "a=b";' 'sessionStorage.setItem("other", "b");' 'sessionStorage.clear();' 'window.sessionStorage.length;'; do
    make_tree store
    printf '%s\n' "$use" >>"$SCRATCH/store/js/api.js"
    breaks store storage || { echo "not found in api.js: $use"; return 1; }
    rm -rf "$SCRATCH/store"
  done
  make_tree store
  sed -i.bak "s/^const SEAT_KEY = 'ocurush.seat';\$/const SEAT_KEY = 'other';/" "$SCRATCH/store/js/api.js"
  breaks store storage-key || { echo "a changed key is not found"; return 1; }
  rm -rf "$SCRATCH/store"
  make_tree store
  printf '%s\n' "const SEAT_KEY = 'ocurush.seat';" >>"$SCRATCH/store/js/api.js"
  breaks store storage-key || { echo "a second key definition is not found"; return 1; }
  rm -rf "$SCRATCH/store"
  ! grep -q '^storage' <<<"$(scan "$REPO/web")"
}
check "the scan finds localStorage and cookies everywhere, sessionStorage outside api.js and any key but ocurush.seat, and lets api.js keep the seat token" rule_storage

rule_other_network_and_style() {
  local use
  for use in 'new XMLHttpRequest();' 'new WebSocket("x");' 'new EventSource("x");' 'navigator.sendBeacon("x");' 'indexedDB.open("a");'; do
    make_tree net
    printf '%s\n' "$use" >>"$SCRATCH/net/js/main.js"
    breaks net network-api || { echo "not found: $use"; return 1; }
    rm -rf "$SCRATCH/net"
  done
  for use in 'el.style.color = "x";' 'el.setAttribute("style", "x");' 'sheet.insertRule("a{}");' 'import("x");' \
    'el.cssText = "x";' 'document.adoptedStyleSheets = [x];' 'document.createElement("style");'; do
    make_tree sty
    printf '%s\n' "$use" >>"$SCRATCH/sty/js/main.js"
    breaks sty style-value || breaks sty forbidden-call || { echo "not found: $use"; return 1; }
    rm -rf "$SCRATCH/sty"
  done
}
check "the scan finds other network APIs, style values set from script and a dynamic import" rule_other_network_and_style

rule_fetch_only_in_api() {
  make_tree fetch
  printf '%s\n' 'fetch("/ocurush/api/state");' >>"$SCRATCH/fetch/js/main.js"
  breaks fetch fetch-outside-api || return 1
  # api.js itself may call it
  ! grep -q '^fetch-outside-api' <<<"$(scan "$REPO/web")"
}
check "fetch( is found outside api.js and allowed inside it" rule_fetch_only_in_api

rule_external_url() {
  make_tree url
  printf '%s\n' '<link rel="stylesheet" href="https://example.invalid/a.css">' >>"$SCRATCH/url/index.html"
  breaks url external-url
}
check "the scan finds an external URL" rule_external_url

rule_only_js_modules() {
  make_tree mod
  : >"$SCRATCH/mod/js/extra.mjs"
  breaks mod non-js-module
}
check "the scan finds a module that is not .js" rule_only_js_modules

rule_ascii_only() {
  make_tree ascii
  printf '%s\n' "var a = '$(printf '\303\251')';" >>"$SCRATCH/ascii/js/view.js"
  breaks ascii non-ascii
}
check "the scan finds a non-ASCII byte in web/js" rule_ascii_only

rule_words_have_no_digit() {
  make_tree words
  sed -i.bak "s/^  loading: 'Loading the game.',/  loading: 'Loading the game 2.',/" "$SCRATCH/words/js/view.js"
  breaks words digit-in-words
}
check "the scan finds a digit in a WORDS value" rule_words_have_no_digit

rule_no_inline_code() {
  local line
  for line in '<script>var a = 1;</script>' '<style>h1 {}</style>' '<p style="x">a</p>' '<button onclick="go()">a</button>'; do
    make_tree inline
    printf '%s\n' "$line" >>"$SCRATCH/inline/index.html"
    breaks inline inline- || { echo "not found: $line"; return 1; }
    rm -rf "$SCRATCH/inline"
  done
}
check "the scan finds inline script, inline style and event-handler attributes" rule_no_inline_code

finish
