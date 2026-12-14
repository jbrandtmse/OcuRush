#!/usr/bin/env bash
# Static checks of the page under web/ (Story 4.1): the page renders the server's text and keeps nothing.
#   - no innerHTML, outerHTML, insertAdjacentHTML, document.write, eval, Function( (with or without new) or a string
#     given to setTimeout or setInterval in any .js file under web/js and web/art (their folders included), and no
#     localStorage or cookie access anywhere, and sessionStorage only in web/js/api.js, only through the constant SEAT_KEY, which holds the
#     one key 'ocurush.seat' (Story 4.2: the seat token);
#   - fetch( appears only in web/js/api.js;
#   - no http:// or https:// anywhere in web/, but the one line "const SVG_NS = 'http://www.w3.org/2000/svg';" in web/js/art.js
#     (Story 4.4: the namespace name that createElementNS needs; it is a name, not a request), and one line that starts with
#     <svg xmlns="http://www.w3.org/2000/svg" in web/favicon.svg (a standalone SVG needs its namespace; no other URL on that line);
#   - only .js modules (and dot files) under web/js, and under web/art only .js modules, catalog.json and dot files;
#   - no non-ASCII byte in the .js modules of web/js and web/art (escape sequences instead) or in web/art/catalog.json;
#   - every value of the WORDS object in web/js/view.js is free of digits;
#   - index.html has no inline script, inline style or event-handler attribute, so the default-src 'self' policy of the page is in place;
#   - literal-color (Story 4.3): outside theme/tokens.css no file under web/ holds a hex color, a color function (rgb, hsl,
#     oklch and the others, in any case) or a CSS named color (as a word not joined to a hyphen, in a CSS declaration
#     value outside var(--name), a var() fallback included, in an SVG fill, stroke, stop-color, flood-color,
#     lighting-color or color attribute, or as a whole JS string); CSS comments are ignored; transparent and
#     currentColor pass;
#   - font: no @font-face, new FontFace or font-family attribute anywhere, no font-family or font declaration outside
#     tokens.css but var(--font-*) or inherit (each declaration on its own, names in any case), no font file;
#   - motion-outside-module: animation, transition and @keyframes (in any case) only in theme/motion.css, every rule
#     there under :root[data-motion="on"] (keyframes aside), and requestAnimationFrame (any prefix), .animate(,
#     data-motion and dataset.motion only in js/motion.js;
#   - literal-duration: no <number>ms or <number>s in a CSS file but theme/tokens.css;
#   - literal-type and literal-easing: in a CSS file but theme/tokens.css, font-size, font-weight, line-height and
#     letter-spacing take var(--*), inherit or normal, and no timing function (ease, linear, cubic-bezier() and the
#     others) appears outside var().
#   - ASSETS.md lists the drawn art: the frame, the snow, the stylesheets and (Story 4.4) the pictures of web/art, each with
#     its source and license.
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

# The CSS Color 4 named colors; transparent and currentColor are not palette colors and are allowed.
NAMED_COLORS='aliceblue|antiquewhite|aqua|aquamarine|azure|beige|bisque|black|blanchedalmond|blue|blueviolet|brown|burlywood|cadetblue|chartreuse|chocolate|coral|cornflowerblue|cornsilk|crimson|cyan|darkblue|darkcyan|darkgoldenrod|darkgray|darkgreen|darkgrey|darkkhaki|darkmagenta|darkolivegreen|darkorange|darkorchid|darkred|darksalmon|darkseagreen|darkslateblue|darkslategray|darkslategrey|darkturquoise|darkviolet|deeppink|deepskyblue|dimgray|dimgrey|dodgerblue|firebrick|floralwhite|forestgreen|fuchsia|gainsboro|ghostwhite|gold|goldenrod|gray|green|greenyellow|grey|honeydew|hotpink|indianred|indigo|ivory|khaki|lavender|lavenderblush|lawngreen|lemonchiffon|lightblue|lightcoral|lightcyan|lightgoldenrodyellow|lightgray|lightgreen|lightgrey|lightpink|lightsalmon|lightseagreen|lightskyblue|lightslategray|lightslategrey|lightsteelblue|lightyellow|lime|limegreen|linen|magenta|maroon|mediumaquamarine|mediumblue|mediumorchid|mediumpurple|mediumseagreen|mediumslateblue|mediumspringgreen|mediumturquoise|mediumvioletred|midnightblue|mintcream|mistyrose|moccasin|navajowhite|navy|oldlace|olive|olivedrab|orange|orangered|orchid|palegoldenrod|palegreen|paleturquoise|palevioletred|papayawhip|peachpuff|peru|pink|plum|powderblue|purple|rebeccapurple|red|rosybrown|royalblue|saddlebrown|salmon|sandybrown|seagreen|seashell|sienna|silver|skyblue|slateblue|slategray|slategrey|snow|springgreen|steelblue|tan|teal|thistle|tomato|turquoise|violet|wheat|white|whitesmoke|yellow|yellowgreen'
HEX_COLOR='#([0-9A-Fa-f]{8}|[0-9A-Fa-f]{6}|[0-9A-Fa-f]{4}|[0-9A-Fa-f]{3})([^0-9A-Za-z_-]|$)'
COLOR_CALL='\b(rgb|rgba|hsl|hsla|hwb|lab|lch|oklab|oklch|color)\('

# css_clean <file>: the CSS with every /* ... */ comment removed, the line numbers kept.
css_clean() {
  awk '{ line = $0; out = ""
    while (length(line)) {
      if (c) { i = index(line, "*/"); if (i) { line = substr(line, i + 2); c = 0 } else line = "" }
      else { i = index(line, "/*"); if (i) { out = out substr(line, 1, i - 1); line = substr(line, i + 2); c = 1 } else { out = out line; line = "" } }
    }
    print out }' "$1"
}

# css_values <file>: one line per declaration of a CSS file, the value only, with every var(--name) taken out (the
# value of a var() fallback stays, so a color there is found).
css_values() {
  css_clean "$1" | awk '{ text = text " " $0 }
    END {
      gsub(/\{/, "{\n", text); gsub(/\}/, "\n}\n", text); gsub(/;/, ";\n", text)
      n = split(text, lines, "\n")
      for (i = 1; i <= n; i++) {
        l = lines[i]; sub(/^[ \t]+/, "", l); sub(/[ \t;]+$/, "", l)
        if (l == "" || l ~ /\{$/ || l == "}") continue
        sub(/^[^:]*:/, "", l)
        while (gsub(/var\(--[A-Za-z0-9_-]+[ \t]*\)/, "", l)) ;
        print l
      }
    }'
}

# css_unguarded_rules <file>: the selectors of motion.css that are not under :root[data-motion="on"] (keyframes blocks excepted).
css_unguarded_rules() {
  css_clean "$1" | awk '{ text = text "\n" $0 }
    END {
      depth = 0; kf = 0; buf = ""
      for (i = 1; i <= length(text); i++) {
        ch = substr(text, i, 1)
        if (ch == "{") {
          sel = buf; gsub(/^[ \t\n]+|[ \t\n]+$/, "", sel); buf = ""
          if (depth == 0) {
            if (tolower(sel) ~ /^@(-webkit-)?keyframes/) kf = 1
            else {
              n = split(sel, parts, ",")
              for (j = 1; j <= n; j++) {
                p = parts[j]; gsub(/^[ \t\n]+/, "", p)
                if (p == "") continue
                if (index(p, ":root[data-motion=\"on\"]") != 1) print "selector " p
              }
            }
          }
          depth++
        } else if (ch == "}") { depth--; if (depth < 0) depth = 0; buf = ""; if (depth == 0) kf = 0 }
        else if (ch == ";") buf = ""
        else buf = buf ch
      }
    }'
}

# scan_theme <web-root>: the rules about colors, fonts, motion and durations (Story 4.3).
scan_theme() {
  local root=$1 f rel
  while IFS= read -r f; do
    rel=${f#"$root"/}
    if [ "$rel" != theme/tokens.css ]; then
      case $rel in
        *.css)
          css_clean "$f" | grep -nE "$HEX_COLOR" | sed "s|^|literal-color $rel:|"
          css_clean "$f" | grep -niE "$COLOR_CALL" | sed "s|^|literal-color $rel:|"
          css_values "$f" | grep -iE "(^|[^A-Za-z0-9_-])($NAMED_COLORS)([^A-Za-z0-9_-]|$)" | sed "s|^|literal-color $rel: |"
          css_clean "$f" | grep -noiE 'font-family[[:space:]]*:[^;}]*' \
            | grep -viE ':[[:space:]]*(var\(--font-[a-z-]+\)|inherit)[[:space:]]*$' | sed "s|^|font $rel:|"
          css_clean "$f" | grep -noiE '(^|[;{[:space:]])font[[:space:]]*:[^;}]*' \
            | grep -viE 'font[[:space:]]*:[[:space:]]*(var\(--font-[a-z-]+\)|inherit)[[:space:]]*$' | sed "s|^|font $rel:|"
          css_clean "$f" | grep -niE '(^|[^A-Za-z0-9_.-])-?([0-9]+\.?[0-9]*|\.[0-9]+)(ms|s)([^A-Za-z0-9_-]|$)' | sed "s|^|literal-duration $rel:|"
          css_clean "$f" | grep -noiE '(^|[;{[:space:]])(font-size|font-weight|line-height|letter-spacing)[[:space:]]*:[^;}]*' \
            | grep -viE ':[[:space:]]*(var\(--[a-z0-9-]+\)|inherit|normal)[[:space:]]*$' | sed "s|^|literal-type $rel:|"
          css_values "$f" | grep -iE '(^|[^A-Za-z0-9_-])(ease|ease-in|ease-out|ease-in-out|linear|step-start|step-end)([^A-Za-z0-9_-]|$)|cubic-bezier\(|steps\(' \
            | sed "s|^|literal-easing $rel: |"
          ;;
        *)
          grep -nE "$HEX_COLOR" "$f" | sed "s|^|literal-color $rel:|"
          grep -niE "$COLOR_CALL" "$f" | sed "s|^|literal-color $rel:|"
          ;;
      esac
      case $rel in
        *.js) grep -niE "[\"'\`]($NAMED_COLORS)[\"'\`]" "$f" | sed "s|^|literal-color $rel:|" ;;
        *.html | *.svg)
          grep -noiE "(^|[[:space:]])(fill|stroke|stop-color|flood-color|lighting-color|color)=[\"'][^\"']*[\"']" "$f" \
            | grep -iE "[\"'[:space:](]($NAMED_COLORS)[\"'[:space:])]" | sed "s|^|literal-color $rel:|"
          ;;
      esac
    fi
    case $rel in
      *.css) css_clean "$f" | grep -niE '@font-face' | sed "s|^|font $rel:|" ;;
      *) grep -niE '@font-face|new[[:space:]]+FontFace|font-family=' "$f" | sed "s|^|font $rel:|" ;;
    esac
    case $rel in
      theme/motion.css)
        css_unguarded_rules "$f" | sed "s|^|motion-outside-module $rel: |"
        ;;
      *.css)
        css_clean "$f" | grep -niE 'animation|transition|@keyframes' | sed "s|^|motion-outside-module $rel:|"
        ;;
      js/motion.js) ;;
      *.js)
        grep -niE 'requestAnimationFrame|\.animate\(|data-motion|dataset\.motion' "$f" | sed "s|^|motion-outside-module $rel:|"
        ;;
    esac
  done < <(find "$root" -type f ! -name '.*' | sort)
  find "$root" -type f \( -iname '*.woff' -o -iname '*.woff2' -o -iname '*.ttf' -o -iname '*.otf' -o -iname '*.eot' \) | sed 's|^|font |'
}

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
  done < <(find "$root/js" "$root/art" -type f -name '*.js' 2>/dev/null | sort)
  if [ -f "$root/art/catalog.json" ]; then
    LC_ALL=C grep -n "$(printf '[^\t -~]')" "$root/art/catalog.json" | sed 's|^|non-ascii catalog.json:|'
  fi
  grep -rnE 'https?://' "$root" | awk -v allowed="$root/js/art.js" -v line="const SVG_NS = 'http://www.w3.org/2000/svg';" -v icon="$root/favicon.svg" -v tag='<svg xmlns="http://www.w3.org/2000/svg"' '{
    i = index($0, ":"); rest = substr($0, i + 1); j = index(rest, ":"); text = substr(rest, j + 1)
    if (substr($0, 1, i - 1) == allowed && text == line && !seen++) next
    if (substr($0, 1, i - 1) == icon && index(text, tag) == 1 && substr(text, length(tag) + 1) ~ /^([[:space:]][^:]*)?\/?>?$/ && substr(text, length(tag) + 1) !~ /https?/ && !seen2++) next
    print "external-url " $0 }'
  find "$root/js" -type f ! -name '.*' ! -name '*.js' 2>/dev/null | sed 's|^|non-js-module |'
  find "$root/art" -type f ! -name '.*' ! -name '*.js' ! -name 'catalog.json' 2>/dev/null | sed 's|^|non-art-file |'
  if [ -f "$root/js/view.js" ]; then
    awk '/^export const WORDS/ { on = 1; next } on && /^}\);/ { exit } on { print }' "$root/js/view.js" \
      | sed -E "s/^ *[A-Za-z]+: *//" | grep -n '[0-9]' | sed 's|^|digit-in-words |'
  fi
  if [ -f "$root/index.html" ]; then
    grep -nE '<style|[[:space:]]style=|[[:space:]]on[a-z]+=' "$root/index.html" | sed 's|^|inline-style-or-handler index.html:|'
    grep -nE '<script([^>]*)>' "$root/index.html" | grep -v 'src=' | sed 's|^|inline-script index.html:|'
  fi
  scan_theme "$root"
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

rule_art_files() {
  make_tree artfile
  : >"$SCRATCH/artfile/art/late-truck-bay.svg"
  breaks artfile non-art-file || return 1
  rm -rf "$SCRATCH/artfile"
  make_tree artfile
  : >"$SCRATCH/artfile/art/extra.mjs"
  breaks artfile non-art-file || return 1
  # the catalog, a module and a dot file are the art folder's files
  ! grep -q '^non-art-file' <<<"$(scan "$REPO/web")"
}
check "the scan finds a file under web/art that is not a .js module, catalog.json or a dot file" rule_art_files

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

web_has_the_theme_files() {
  [ -f "$REPO/web/theme/tokens.css" ] && [ -f "$REPO/web/theme/frame.css" ] && [ -f "$REPO/web/theme/motion.css" ] && [ -f "$REPO/web/js/motion.js" ]
}
check "web/ holds the tokens, the frame and motion stylesheets and the motion module" web_has_the_theme_files

# breaks_with <rule> <file> <line>: a scratch tree with <line> added to <file> (a path under web/), and the scan names <rule> for it.
breaks_with() {
  local rule=$1 file=$2 line=$3 ok=0
  make_tree add
  printf '%s\n' "$line" >>"$SCRATCH/add/$file"
  breaks add "$rule" && ok=1
  rm -rf "$SCRATCH/add"
  [ "$ok" -eq 1 ] || { echo "not found in $file: $line"; return 1; }
}

# passes_with <file> <line>: a scratch tree with <line> added to <file>, and the scan finds nothing.
passes_with() {
  local file=$1 line=$2 out
  make_tree add
  printf '%s\n' "$line" >>"$SCRATCH/add/$file"
  out=$(scan "$SCRATCH/add")
  rm -rf "$SCRATCH/add"
  [ -z "$out" ] || { echo "found for $file: $line"; printf '%s\n' "$out"; return 1; }
}

rule_literal_color() {
  local line
  for line in '#seat { color: #fff; }' '#seat { color: #FFD27A; }' '#seat { color: #fffc; }' '#seat { color: #FFD27Acc; }' \
    '#seat { color: rgb(1, 2, 3); }' '#seat { color: rgba(1, 2, 3, 0.5); }' '#seat { color: hsl(10 20% 30%); }' '#seat { color: oklch(0.5 0.1 20); }' \
    '#seat { color: white; }' '#seat { background: RED; }' '#seat { border: 1px solid snow; }' '#seat { color: color(display-p3 1 0 0); }' \
    '#seat { color: RGB(1, 2, 3); }' '#seat { color: var(--color-missing, red); }'; do
    breaks_with literal-color theme/frame.css "$line" || return 1
  done
  breaks_with literal-color theme/motion.css ':root[data-motion="on"] #seat { color: red; }' || return 1
  breaks_with literal-color index.html '<svg><feDiffuseLighting lighting-color="red"/></svg>' || return 1
  breaks_with literal-color index.html '<svg><circle fill="red" r="1"/></svg>' || return 1
  breaks_with literal-color index.html '<svg><circle fill="#fff" r="1"/></svg>' || return 1
  breaks_with literal-color index.html '<svg><path stroke="Tomato" d="M0 0"/></svg>' || return 1
  breaks_with literal-color index.html '<svg><stop stop-color="rgb(1,2,3)"/></svg>' || return 1
  breaks_with literal-color js/main.js "const c = 'red';" || return 1
  breaks_with literal-color js/main.js 'ctx.fillStyle = "#fff";' || return 1
  breaks_with literal-color js/motion.js 'ctx.fillStyle = `white`;' || return 1
  # the tokens file is the one place for colors, and a color in a CSS comment is not a color
  passes_with theme/tokens.css ':root { --color-extra: #ABCDEF; --color-more: rgb(1, 2, 3); }' || return 1
  passes_with theme/frame.css '/* a comment may say red, #fff and rgb(1, 2, 3) */' || return 1
  passes_with theme/frame.css '#seat { color: var(--color-red); background: transparent; border-color: currentColor; fill: var(--color-snow); }' || return 1
  passes_with theme/frame.css '#seat {
  color: var(--color-red-text);
}' || return 1
  passes_with index.html '<svg><circle fill="none" stroke="currentColor" r="1" filter="url(#soft-blur)"/></svg>' || return 1
  passes_with js/main.js "const sel = '#snow'; const key = 'color-scheme';" || return 1
  # a name joined to a hyphen is not a color
  passes_with theme/motion.css ':root[data-motion="on"] #seat { animation-name: snow-drift; }' || return 1
  passes_with theme/frame.css '#seat { grid-area: red-zone; }' || return 1
}
check "the scan finds a literal color (hex, a color function, a named color) outside the tokens file, and lets var(), transparent, currentColor, id selectors and comments pass" rule_literal_color

rule_font() {
  breaks_with font theme/frame.css '@font-face { src: local(x); }' || return 1
  breaks_with font theme/tokens.css '@font-face { src: local(x); }' || return 1
  breaks_with font theme/frame.css '#seat { font-family: Arial, sans-serif; }' || return 1
  breaks_with font theme/frame.css '#seat { font-family: var(--other); }' || return 1
  breaks_with font theme/frame.css '#seat { font: 14px Georgia, serif; }' || return 1
  breaks_with font theme/frame.css '@FONT-FACE { src: local(x); }' || return 1
  breaks_with font theme/frame.css '#seat { FONT-FAMILY: Arial; }' || return 1
  breaks_with font theme/frame.css '#seat { font-family: var(--font-sans); } #status { font-family: Arial; }' || return 1
  breaks_with font theme/frame.css '#seat { font: inherit; } #status { font: 14px Georgia; }' || return 1
  breaks_with font js/main.js "document.fonts.add(new FontFace('x', 'local(x)'));" || return 1
  breaks_with font index.html '<svg><text font-family="Arial">x</text></svg>' || return 1
  passes_with theme/frame.css '#seat { font: inherit; } #status { font: var(--font-sans); }' || return 1
  make_tree face
  : >"$SCRATCH/face/theme/x.woff2"
  breaks face font || return 1
  rm -rf "$SCRATCH/face"
  make_tree face
  : >"$SCRATCH/face/theme/x.ttf"
  breaks face font || return 1
  passes_with theme/frame.css '#seat { font-family: var(--font-sans); } #status { font-family: inherit; }' || return 1
  passes_with theme/tokens.css ':root { --font-extra: "Some Face", serif; }' || return 1
}
check "the scan finds a font face, a font-family that is not a font token, and a font file" rule_font

rule_motion_outside_module() {
  breaks_with motion-outside-module theme/frame.css '#seat { animation: x var(--motion-twinkle); }' || return 1
  breaks_with motion-outside-module theme/frame.css '#seat { transition: opacity var(--motion-choice); }' || return 1
  breaks_with motion-outside-module theme/frame.css '@keyframes x { from { opacity: 0; } to { opacity: 1; } }' || return 1
  breaks_with motion-outside-module theme/tokens.css '#seat { animation-name: x; }' || return 1
  breaks_with motion-outside-module theme/motion.css '#seat { opacity: 0; }' || return 1
  breaks_with motion-outside-module theme/motion.css ':root[data-motion="on"] #seat { opacity: 0; }
#status { opacity: 0; }' || return 1
  breaks_with motion-outside-module theme/motion.css ':root[data-motion="on"] #seat, #status { opacity: 0; }' || return 1
  breaks_with motion-outside-module theme/motion.css '@media (min-width: 1px) { #seat { opacity: 0; } }' || return 1
  breaks_with motion-outside-module js/main.js 'requestAnimationFrame(go);' || return 1
  breaks_with motion-outside-module js/main.js 'el.animate([], 9);' || return 1
  breaks_with motion-outside-module js/view.js "document.documentElement.setAttribute('data-motion', 'on');" || return 1
  breaks_with motion-outside-module js/main.js "document.documentElement.dataset.motion = 'on';" || return 1
  breaks_with motion-outside-module js/main.js 'webkitRequestAnimationFrame(go);' || return 1
  breaks_with motion-outside-module theme/frame.css '#seat { TRANSITION: opacity var(--motion-choice); }' || return 1
  breaks_with motion-outside-module theme/motion.css '} #seat { opacity: 0; }' || return 1
  passes_with theme/motion.css ':root[data-motion="on"] #seat { opacity: var(--twinkle-low); }
@keyframes extra { from { opacity: 0; } to { opacity: 1; } }' || return 1
  passes_with theme/frame.css '/* animation and transition are said in a comment only */' || return 1
}
check "the scan finds motion outside theme/motion.css, a motion.css rule outside :root[data-motion=\"on\"], and a frame request or data-motion outside js/motion.js" rule_motion_outside_module

rule_literal_duration() {
  breaks_with literal-duration theme/frame.css '#seat { width: 300ms; }' || return 1
  breaks_with literal-duration theme/frame.css '#seat { width: 0.5s; }' || return 1
  breaks_with literal-duration theme/frame.css '#seat { width: .5s; }' || return 1
  breaks_with literal-duration theme/motion.css ':root[data-motion="on"] #seat { animation-delay: -2s; }' || return 1
  breaks_with literal-duration theme/frame.css '#seat { width: 300MS; }' || return 1
  breaks_with literal-duration theme/motion.css ':root[data-motion="on"] #seat { animation-duration: 2s; }' || return 1
  passes_with theme/tokens.css ':root { --motion-extra: 5s; --motion-more: 90ms; }' || return 1
  passes_with theme/frame.css '#seat { width: var(--size-content); margin: 0 1px 0 0; z-index: 2; order: 3; }' || return 1
}
check "the scan finds a time (ms or s) in a CSS file but the tokens file" rule_literal_duration

rule_literal_type_and_easing() {
  breaks_with literal-type theme/frame.css '#seat { line-height: 1; }' || return 1
  breaks_with literal-type theme/frame.css '#seat { color: var(--color-snow); font-size: 14px; }' || return 1
  breaks_with literal-type theme/frame.css '#seat { FONT-WEIGHT: 700; }' || return 1
  breaks_with literal-easing theme/motion.css ':root[data-motion="on"] #seat { animation: x var(--motion-twinkle) ease-in-out infinite; }' || return 1
  breaks_with literal-easing theme/motion.css ':root[data-motion="on"] #seat { transition: opacity var(--motion-choice) cubic-bezier(0, 0, 1, 1); }' || return 1
  passes_with theme/frame.css '#seat { line-height: var(--leading-text); letter-spacing: normal; font-weight: var(--weight-label); font-size: inherit; }' || return 1
  passes_with theme/motion.css ':root[data-motion="on"] #seat { transition: transform var(--motion-choice) var(--motion-ease); }' || return 1
  passes_with theme/tokens.css ':root { --motion-extra: ease-in; --leading-extra: 1.2; }' || return 1
}
check "the scan finds a literal font size, weight, line height or letter spacing and a literal timing function in a CSS file but the tokens file" rule_literal_type_and_easing

rule_art_modules_are_scanned() {
  local row
  while IFS='|' read -r rule file line; do
    breaks_with "$rule" "$file" "$line" || return 1
  done <<'LINES'
forbidden-call|art/x.js|el.innerHTML = x;
forbidden-call|art/kit.js|el.outerHTML = x;
forbidden-call|art/x.js|eval(x);
fetch-outside-api|art/x.js|fetch("/ocurush/api/state");
style-value|art/x.js|el.style.color = "x";
storage|art/x.js|localStorage.getItem("a");
storage|art/x.js|sessionStorage.getItem("a");
network-api|art/x.js|new WebSocket("x");
literal-color|art/x.js|const c = 'red';
motion-outside-module|art/x.js|requestAnimationFrame(go);
LINES
  row="var a = '$(printf '\303\251')';"
  breaks_with non-ascii art/x.js "$row" || return 1
  breaks_with non-ascii js/art.js "$row" || return 1
  breaks_with non-ascii art/catalog.json "$row" || return 1
}
check "the scan reads the modules of web/art as it reads web/js: forbidden calls, fetch, style, storage, network APIs, colors, motion and non-ASCII (the catalog too)" rule_art_modules_are_scanned

rule_svg_namespace_allowance() {
  local ns="const SVG_NS = 'http://www.w3.org/2000/svg';"
  [ "$(grep -cxF "$ns" "$REPO/web/js/art.js")" -eq 1 ] || { echo "js/art.js does not hold the namespace line once"; return 1; }
  ! grep -q '^external-url' <<<"$(scan "$REPO/web")" || { echo "the allowed line is found"; return 1; }
  breaks_with external-url js/main.js "$ns" || return 1
  breaks_with external-url art/x.js "$ns" || return 1
  breaks_with external-url js/art.js "$ns" || return 1
  breaks_with external-url js/art.js "const OTHER = 'http://example.invalid/';" || return 1
  breaks_with external-url js/art.js "const SVG_NS = 'https://www.w3.org/2000/svg';" || return 1
  breaks_with external-url index.html '<svg xmlns="http://www.w3.org/2000/svg"></svg>' || return 1
  # the changed line must be found in js/art.js itself, with no other copy of a URL in the tree
  make_tree ns
  sed "s|2000/svg|2000/svg-other|" "$REPO/web/js/art.js" >"$SCRATCH/ns/js/art.js"
  scan "$SCRATCH/ns" | grep -qF "external-url $SCRATCH/ns/js/art.js:" || { echo "a changed namespace line is not found"; return 1; }
}
check "the scan lets the one SVG namespace line of js/art.js pass and finds that line elsewhere, a second copy of it and any other URL" rule_svg_namespace_allowance

rule_favicon_namespace_allowance() {
  local tag='<svg xmlns="http://www.w3.org/2000/svg"'
  [ "$(grep -c -F -- "$tag" "$REPO/web/favicon.svg")" -eq 1 ] || { echo "favicon.svg does not hold its namespace line once"; return 1; }
  ! grep -q '^external-url' <<<"$(scan "$REPO/web")" || { echo "the allowed line is found"; return 1; }
  breaks_with external-url favicon.svg "$tag></svg>" || return 1
  breaks_with external-url favicon.svg '<a href="http://example.invalid/"/>' || return 1
  breaks_with external-url js/main.js "$tag>" || return 1
  # a second URL on the allowed line itself is found, and so is a copy of the line in another file
  make_tree fav
  sed '1s|viewBox=|href="http://example.invalid/" viewBox=|' "$REPO/web/favicon.svg" >"$SCRATCH/fav/favicon.svg"
  scan "$SCRATCH/fav" | grep -qF "external-url $SCRATCH/fav/favicon.svg:" || { echo "a second URL on the namespace line is not found"; return 1; }
}
check "the scan lets the one namespace line of web/favicon.svg pass and finds a second copy of it, any other URL and a second URL on that line" rule_favicon_namespace_allowance

# art_is_listed <assets-file>: its "Art drawn in this repository" section has a row for web/index.html (naming every data-part of
# #frame), for web/js/motion.js, for web/theme/*.css, for web/favicon.svg and for web/art/ (naming every drawing web/art/<id>.js but kit.js), each from
# "original, this repository" under MIT. Prints what is missing.
art_is_listed() {
  local section name part row file
  section=$(awk '/^## Art drawn in this repository/ { on = 1; next } /^## / { on = 0 } on' "$1")
  [ -n "$section" ] || { echo "no section: Art drawn in this repository"; return 1; }
  for name in 'web/index.html' 'web/js/motion.js' 'web/theme/*.css' 'web/favicon.svg' 'web/art/'; do
    row=$(grep -F "| \`$name" <<<"$section" | head -n 1)
    [ -n "$row" ] || { echo "no row for $name"; return 1; }
    grep -qF 'original, this repository' <<<"$row" && grep -qF 'MIT' <<<"$row" || { echo "row for $name lacks its source or license"; return 1; }
  done
  row=$(grep -F '| `web/index.html' <<<"$section" | head -n 1)
  for part in $(grep -o 'data-part="[a-z0-9-]*"' "$REPO/web/index.html" | sed 's/data-part="\(.*\)"/\1/' | sort -u); do
    grep -qiF "$part" <<<"$row" || { echo "the web/index.html row does not name the $part part"; return 1; }
  done
  [ -n "$(grep -o 'data-part="[a-z0-9-]*"' "$REPO/web/index.html")" ] || { echo "index.html has no data-part"; return 1; }
  row=$(grep -F '| `web/art/' <<<"$section" | head -n 1)
  [ -n "$(find "$REPO/web/art" -maxdepth 1 -name '*.js' ! -name kit.js)" ] || { echo "web/art has no drawing"; return 1; }
  # each drawing's id must stand as a whole word in the row, not inside a longer id or word
  while IFS= read -r file; do
    part=$(basename "$file" .js)
    grep -qE "(^|[^a-z0-9-])$part([^a-z0-9-]|$)" <<<"$row" || { echo "the web/art/ row does not name the $part drawing"; return 1; }
  done < <(find "$REPO/web/art" -maxdepth 1 -name '*.js' ! -name kit.js | sort)
}
check "ASSETS.md lists the drawn art: the frame, the snow, the stylesheets and the pictures, each with its source and license" art_is_listed "$REPO/ASSETS.md"

rule_art_listing() {
  local variant
  # each variant of ASSETS.md breaks one thing the listing promises; the listing check must name it
  for variant in 's/^## Art drawn in this repository/## Pictures/' '/^| `web\/js\/motion.js`/d' '/^| `web\/theme\/\*.css`/d' '/^| `web\/favicon.svg`/d' '/^| `web\/index.html`/d' \
    's/^\(| `web\/js\/motion.js`.*\)original, this repository/\1taken from elsewhere/' '/^| `web\/index.html`/s/ MIT[^|]*/ unknown/' '/^| `web\/index.html`/s/lit bay/lit window/' \
    '/^| `web\/art\/`/d' '/^| `web\/art\/`/s/ MIT[^|]*/ unknown/' '/^| `web\/art\/`/s/original, this repository/taken from elsewhere/' '/^| `web\/art\/`/s/short-dated-shelf//' \
    '/^| `web\/art\/`/s/packing-line/packing-lines/'; do
    sed -e "$variant" "$REPO/ASSETS.md" >"$SCRATCH/assets.md"
    ! art_is_listed "$SCRATCH/assets.md" >/dev/null || { echo "not found: $variant"; return 1; }
  done
}
check "the art listing check finds a missing section, a missing row, a source or license that is not stated, an unnamed part of the frame and a drawing not named as a whole word" rule_art_listing

finish
