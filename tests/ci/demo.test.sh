#!/usr/bin/env bash
# Static checks of the demo profile's files (Story 8.2), read as text. No Docker container and no instance (docker compose only prints its resolved configuration):
#   - docker-compose.demo.yml changes only the restart policy: the resolved configuration of the base file and of the base file with the override differ only in
#     services.iris.restart;
#   - deploy/nginx-ocurush.conf forwards only /ocurush/ (every location that has a proxy_pass starts /ocurush and the catch-all location / has none), limits
#     /ocurush/api/lots/next/ with limit_req, listens with ssl and sets one proxy_read_timeout of at least 120 s;
#   - the Dockerfile reads TESTONLY and PROFILES from Installer.cls, with the same sed as tests/ci/package.test.sh, and names no test folder itself, and its final stage
#     takes src only from the source stage (so no layer of the image holds the folder the source stage removes);
#   - ci/demo-test.sh calls no Ens or Security class and reads no password field itself, and every read of the service password goes only into a count of files;
#   - docs/handoff/demo-deploy.md names the proxy_read_timeout of the sample, the December 15 deadline of the amd64 check, the override's command and the health keys.
# Each check is also run on a copy that breaks it, and must fail there.
# Needs: bash, grep, sed, awk, jq and docker with the compose plugin.

set -uo pipefail
# shellcheck source=tests/ci/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO" || exit 1

WORK=$(mktemp -d) || exit 1
trap 'rm -rf "$WORK"' EXIT

OVERRIDE=docker-compose.demo.yml
CONF=deploy/nginx-ocurush.conf
NOTE=docs/handoff/demo-deploy.md

# resolved <extra compose files...>: the resolved configuration of the base file with the extra files, as sorted JSON.
resolved() {
  local args=(-f "$REPO/docker-compose.yml") f
  for f in "$@"; do args+=(-f "$f"); done
  OCURUSH_WEB_PORT=52773 docker compose --project-directory "$REPO" "${args[@]}" config --format json | jq -S .
}

override_changes_only_restart() {
  local base with
  base=$(resolved) || return 1
  with=$(resolved "$1") || return 1
  [ "$(jq -r '.services.iris.restart' <<<"$with")" = unless-stopped ] || { echo "the restart policy is not unless-stopped"; return 1; }
  [ "$(jq -S 'del(.services.iris.restart)' <<<"$with")" = "$(jq -S 'del(.services.iris.restart)' <<<"$base")" ] || { echo "the override changes more than the restart policy"; return 1; }
  [ "$(jq -r '.services | keys | join(",")' <<<"$with")" = iris ] || { echo "the override adds a service"; return 1; }
}
check "docker-compose.demo.yml changes only the restart policy of the iris service" override_changes_only_restart "$OVERRIDE"

# locations <conf>: one line for each location block, "<modifier or _> <path> <proxy_pass or ->".
locations() {
  awk '
    /^[ \t]*location[ \t]/ { mod = ""; path = ""; n = split($0, w, /[ \t]+/); for (i = 1; i <= n; i++) if (w[i] == "location") { j = i + 1; if (w[j] ~ /^(=|\^~|~|~\*)$/) { mod = w[j]; j++ } path = w[j] } proxy = "-"; inblock = 1; next }
    inblock && /proxy_pass/ { proxy = $2; sub(/;$/, "", proxy) }
    inblock && /^[ \t]*}/ { print (mod == "" ? "_" : mod) " " path " " proxy; inblock = 0 }
  ' "$1"
}
forwards_only_ocurush() {
  local mod path proxy any=0
  while read -r mod path proxy; do
    if [ "$proxy" != - ]; then
      any=1
      case ${path#^} in /ocurush/*) ;; *) echo "location $path forwards to $proxy"; return 1 ;; esac
    fi
    if [ "$path" = / ] && [ "$mod" = _ ] && [ "$proxy" != - ]; then echo "the catch-all location forwards"; return 1; fi
  done < <(locations "$1")
  [ "$any" -eq 1 ] || { echo "no location forwards anything"; return 1; }
  locations "$1" | grep -q '^_ / -$' || { echo "there is no catch-all location / that forwards nothing"; return 1; }
  locations "$1" | grep -q '^= /ocurush -$' || { echo "there is no exact location /ocurush that redirects"; return 1; }
}
check "the proxy sample forwards only /ocurush/ and has a catch-all that forwards nothing" forwards_only_ocurush "$CONF"

has_limit_req() { grep -q '^ *limit_req_zone \$binary_remote_addr zone=ocurush_lots:[0-9]*m rate=5r/s;' "$1" && grep -q '^ *limit_req zone=ocurush_lots burst=10 nodelay;' "$1" && grep -q '^ *limit_req_status 429;' "$1"; }
check "the proxy sample limits /ocurush/api/lots/next/ to 5 r/s with a burst of 10 and answers 429" has_limit_req "$CONF"

# limit_in_any_case <conf>: the location that has the limit is a case-insensitive regular expression for the lots path, and no ^~ location keeps it from being tried.
limit_in_any_case() {
  locations "$1" | grep -q '^~\* \^/ocurush/api/lots/next/ http' || { echo "the lots location is not a case-insensitive regular expression"; return 1; }
  ! locations "$1" | grep -q '^\^~ /ocurush/' || { echo "a ^~ location keeps the regular expression from being tried"; return 1; }
  awk '/^[ \t]*location[ \t]+~\*[ \t]+\^\/ocurush\/api\/lots\/next\//{b=1} b&&/limit_req zone=ocurush_lots/{ok=1} b&&/^[ \t]*}/{b=0} END{exit ok?0:1}' "$1" || { echo "the case-insensitive location has no limit_req"; return 1; }
}
check "the proxy sample limits the lots path whatever the case of the api segment" limit_in_any_case "$CONF"

has_ssl() { grep -q '^ *listen 443 ssl;' "$1" && grep -q '^ *ssl_certificate  *\/etc\/nginx\/tls\/fullchain.pem;' "$1" && grep -q '^ *ssl_certificate_key  *\/etc\/nginx\/tls\/privkey.pem;' "$1"; }
check "the proxy sample listens on 443 with TLS and the certificate paths of the handoff note" has_ssl "$CONF"

# timeouts <conf>: the distinct values of proxy_read_timeout, in seconds, one per line.
timeouts() { sed -n 's/^ *proxy_read_timeout  *\([0-9][0-9]*\)s;.*/\1/p' "$1" | sort -u; }
has_timeout() {
  local t
  t=$(timeouts "$1")
  [ "$(printf '%s\n' "$t" | grep -c .)" -eq 1 ] && [ "$t" -ge 120 ]
}
check "the proxy sample sets one proxy_read_timeout, of at least 120 s" has_timeout "$CONF"

reads_the_parameters() {
  grep -qF 'sed -n '"'"'s/^Parameter TESTONLY = "\([^"]*\)";.*/\1/p'"'"' ' "$1" && grep -qF 'sed -n '"'"'s/^Parameter PROFILES = "\([^"]*\)";.*/\1/p'"'"' ' "$1" &&
    ! grep -qE 'OcuRush/Test|/Test([^A-Za-z]|$)' "$1"
}
check "the Dockerfile reads TESTONLY and PROFILES from Installer.cls and names no test folder" reads_the_parameters Dockerfile

# final_stage_takes_src_from_source <Dockerfile>: the lines after the last FROM copy src only from the source stage.
final_stage_takes_src_from_source() {
  awk '/^FROM /{ buf = ""; next } { buf = buf $0 "\n" } END { printf "%s", buf }' "$1" >"$WORK/final-stage" || return 1
  grep -qE '^COPY --from=source .*/opt/ocurush/src /opt/ocurush/src$' "$WORK/final-stage" || { echo "the final stage does not copy src from the source stage"; return 1; }
  ! grep -E '^(COPY|ADD) ' "$WORK/final-stage" | grep -v -- '--from=source' | grep -qE '[[:space:]]src(/|[[:space:]]|$)' || { echo "the final stage copies src from the build context"; return 1; }
}
check "the Dockerfile's final stage takes src only from the source stage" final_stage_takes_src_from_source Dockerfile

# counts_the_secret_only <script>: no Ens or Security class and no password field is read in the script itself, and every command that reads the service password
# (continuation lines joined) pipes it into a count of the files that hold it.
counts_the_secret_only() {
  ! grep -qE '##class\((Ens|Security)\.' "$1" || { echo "the script calls an Ens or Security class itself"; return 1; }
  ! grep -qE '\.Password([^A-Za-z]|$)' "$1" || { echo "the script reads a password field itself"; return 1; }
  awk '{ if (sub(/\\$/, "")) { buf = buf $0; next } print buf $0; buf = "" }' "$1" | grep -F 'StoredPassword()' >"$WORK/secret-reads"
  [ -s "$WORK/secret-reads" ] || { echo "the script reads no service password"; return 1; }
  ! grep -vE 'grep -rlaF -f - .*\| *wc -l' "$WORK/secret-reads" | grep -q . || { echo "a read of the service password goes elsewhere than a count of files"; return 1; }
}
check "ci/demo-test.sh reads the service password only into a count of files and calls no Ens or Security class" counts_the_secret_only ci/demo-test.sh

seals_the_image() { grep -q 'Installer).Run(.*,0,1)' "$1"; }
check "the Dockerfile calls the installer with the image flag, which seals the service user" seals_the_image Dockerfile

note_agrees() {
  local t
  t=$(timeouts "$1")
  [ -n "$t" ] || return 1
  grep -q "proxy_read_timeout ${t}s" "$2" || { echo "the note does not name proxy_read_timeout ${t}s"; return 1; }
  grep -q 'December 15' "$2" && grep -qi 'amd64' "$2" || { echo "the note does not name the December 15 amd64 check"; return 1; }
  grep -q 'docker compose -f docker-compose.yml -f docker-compose.demo.yml up -d --build --wait' "$2" || { echo "the note does not give the override's command"; return 1; }
  grep -q 'OCURUSH_PROFILE=demo' "$2" || { echo "the note does not name OCURUSH_PROFILE=demo"; return 1; }
  grep -q '`ready`' "$2" && grep -q '`logFull`' "$2" || { echo "the note does not name the health keys ready and logFull"; return 1; }
}
check "the handoff note names the sample's proxy_read_timeout, the December 15 amd64 check, the override's command and the health keys" note_agrees "$CONF" "$NOTE"

# --- The same checks on copies that break one thing each --------------------------------------------------------------------------------------------------
breaks() {
  local fn=$1
  shift
  ! "$fn" "$@" >/dev/null 2>&1
}
printf 'services:\n  iris:\n    restart: unless-stopped\n    ports:\n      - "0.0.0.0:52773:52773"\n' >"$WORK/override-ports.yml"
printf 'services:\n  iris:\n    restart: always\n' >"$WORK/override-always.yml"
check "an override that changes the ports fails the override check" breaks override_changes_only_restart "$WORK/override-ports.yml"
check "an override with another restart policy fails the override check" breaks override_changes_only_restart "$WORK/override-always.yml"

awk '/^    location \/ {$/ { print; print "        proxy_pass http://127.0.0.1:52773;"; next } { print }' "$CONF" >"$WORK/forward-all.conf"
awk '/^    location = \/ocurush {$/ { print "    location /csp/ {"; print "        proxy_pass http://127.0.0.1:52773;"; print "    }"; print "" } { print }' "$CONF" >"$WORK/forward-csp.conf"
grep -v 'limit_req ' "$CONF" >"$WORK/no-limit.conf"
sed 's/listen 443 ssl;/listen 443;/' "$CONF" >"$WORK/no-ssl.conf"
sed 's/proxy_read_timeout 120s;/proxy_read_timeout 60s;/' "$CONF" >"$WORK/short-timeout.conf"
check "a proxy that forwards every path fails the forwarding check" breaks forwards_only_ocurush "$WORK/forward-all.conf"
check "a proxy that forwards /csp/ fails the forwarding check" breaks forwards_only_ocurush "$WORK/forward-csp.conf"
sed 's/location ~\* \^\/ocurush\/api\/lots\/next\//location ^~ \/ocurush\/api\/lots\/next\//' "$CONF" >"$WORK/case-sensitive.conf"
check "a proxy whose lots location is case-sensitive fails the case check" breaks limit_in_any_case "$WORK/case-sensitive.conf"
check "a proxy without limit_req fails the limit check" breaks has_limit_req "$WORK/no-limit.conf"
check "a proxy without ssl fails the TLS check" breaks has_ssl "$WORK/no-ssl.conf"
check "a proxy with a 60 s timeout fails the timeout check" breaks has_timeout "$WORK/short-timeout.conf"

sed 's|OcuRush/\${TESTONLY}|OcuRush/Test|' Dockerfile >"$WORK/Dockerfile.literal"
grep -v 'Parameter PROFILES' Dockerfile >"$WORK/Dockerfile.noprofiles"
sed 's/,0,1)/,0,0)/' Dockerfile >"$WORK/Dockerfile.noimage"
check "a Dockerfile that names the test folder fails the Dockerfile check" breaks reads_the_parameters "$WORK/Dockerfile.literal"
check "a Dockerfile that calls the installer without the image flag fails the seal check" breaks seals_the_image "$WORK/Dockerfile.noimage"
check "a Dockerfile that does not read PROFILES fails the Dockerfile check" breaks reads_the_parameters "$WORK/Dockerfile.noprofiles"
sed 's|^COPY --from=source --chown=irisowner:irisowner /opt/ocurush/src /opt/ocurush/src$|COPY --chown=irisowner:irisowner src /opt/ocurush/src|' Dockerfile >"$WORK/Dockerfile.context-src"
check "a Dockerfile whose final stage copies src from the build context fails the stage check" breaks final_stage_takes_src_from_source "$WORK/Dockerfile.context-src"

{ cat ci/demo-test.sh; printf '%s\n' "sx 'Write \"r:\",##class(OcuRush.Product.ServiceUser).StoredPassword(),!'"; } >"$WORK/demo-prints.sh"
{ cat ci/demo-test.sh; printf '%s\n' "sx 'Set sc=##class(Ens.Director).StopProduction(30)'"; } >"$WORK/demo-ens.sh"
{ cat ci/demo-test.sh; printf '%s\n' "sx 'Write ##class(Ens.Config.Credentials).%OpenId(\"x\").Password,!'"; } >"$WORK/demo-field.sh"
check "a demo suite that prints the service password fails the secret check" breaks counts_the_secret_only "$WORK/demo-prints.sh"
check "a demo suite that calls Ens.Director itself fails the secret check" breaks counts_the_secret_only "$WORK/demo-ens.sh"
check "a demo suite that reads a password field fails the secret check" breaks counts_the_secret_only "$WORK/demo-field.sh"

sed 's/proxy_read_timeout [0-9]*s/proxy_read_timeout 90s/' "$NOTE" >"$WORK/note-timeout.md"
grep -v 'December 15' "$NOTE" >"$WORK/note-no-date.md"
check "a note whose timeout is not the sample's fails the note check" breaks note_agrees "$CONF" "$WORK/note-timeout.md"
check "a note without the December 15 action item fails the note check" breaks note_agrees "$CONF" "$WORK/note-no-date.md"

finish
