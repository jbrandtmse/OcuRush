#!/usr/bin/env bash
# The IPM install test (AD-15): installs the IPM package on a throwaway stack of the contest image as shipped, with the README's own IPM command,
# as project ocr-<OCR_STORY_KEY|gate>-ipm (from ci/ipm-compose.yml: no OcuRush code is in the image). IPM is test-time only: this script
# downloads IPM 0.10.11 from its GitHub release, checks the file's SHA-256 against the pin below, loads it in %SYS and maps it globally
# (IPM does not load in SC; the package installs in SC). The files git would track (git ls-files -co --exclude-standard) are copied into the
# container. With the README's load form (any block other than exactly zpm "install ocurush") they go to /home/irisowner/OcuRush, the folder a
# clone makes in the image's own user's home, and no repository is registered, so a README that names another folder fails step 1. With the
# release-day form, zpm "install ocurush", they go to a folder that is made a filesystem repository of IPM in USER and in SC. In order:
#   1. the README's ipm-commands lines, verbatim, in USER: the install stops before any step, in words that say to run it in the namespace SC,
#      and no /ocurush web application exists;
#   1b. the same lines in SC with UnknownUser holding %All (its roles are put back): the install stops before any step, in words that say so;
#   2. the same lines in SC: "Activate SUCCESS", no "ERROR!", the step lines, the Classes: line, "Viewer: none (package install", the closing line
#      that asks for an administrator account of the instance, and no viewer password in the output; the install's time is printed (first install);
#   3. the package: no OcuRush.Test class, no /ocurush-test-probe web application, no test-only folder (the installer's TESTONLY) under the installed root, the BI.Late
#      classes compiled (by the installer's cube step), no ocurushviewer user or role and the read of its state OK, the stored package flag and web port,
#      and GET /ocurush/api/health answering 200 with the release's version;
#      and the viewer's grants are absent: no user (any user of the instance) holds the role OcuRushViewerRole, no role has it among its granted roles,
#      no web application lists it in its matching roles, and neither ocurushviewer nor OcuRushViewerRole holds an SQL privilege in SC (each read is printed,
#      with a positive control: the product's engine role does hold privileges, so the privilege read can see them);
#   4. the instance's state is written down (the OcuRush classes, web applications, users, roles, config keys and values, OcuRush production items,
#      kit and season counts), the same command runs again (the second install's time is printed), the season reads already loaded and the snapshot
#      already taken, its Game: line names a run higher than the first install's (a new game), and the state is written down again and equal, the first
#      difference named;
#   4b. a viewer an earlier Docker install made (made here) is removed by the same command, with its role, its role grants and its SQL privileges;
#   4c. an administrator account of the instance opens the package install's dashboard (U-153): a %All user made in %SYS on this stack, with a random
#      password that lives in a shell variable only and is never printed, logged or written to a file, reads the dashboard's link with one cookie jar and
#      gets 200 titled "Dashboard Viewer"; the same link with no credentials does not give that page; the user signs out and is removed;
#   5. OcuRush.Engine.PlayThrough.Run("rush-week") in recorded weather passes;
#   6. OcuRush.Install.Installer.ReloadSeason("fixture-3day") in recorded weather passes.
# Prints elapsed=<seconds of the first install> and the second install's seconds. The stack and its volumes are removed on exit, also on failure,
# and the test fails when something of the project is left. Fails on any miss, or when the first install passes its limit.
# OCR_IPM_LIMIT: the first install's limit in seconds (default 360, twice AD-17's 3 minutes).
# OCR_STORY_KEY: the story key of the stack's name (default gate).
# Needs: docker with the compose plugin, git, curl, tar, a SHA-256 tool (shasum or sha256sum), pgrep, and the network, once, for IPM.

set -uo pipefail

REPO=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=ci/bounded.sh
. "$REPO/ci/bounded.sh"
STACK="$REPO/ci/stack.sh"
COMPOSE_FILE="$REPO/ci/ipm-compose.yml"
KEY=${OCR_STORY_KEY:-gate}
NAME=ocr-$KEY-ipm
LIMIT=${OCR_IPM_LIMIT:-360}
IPM_URL=https://github.com/intersystems/ipm/releases/download/v0.10.11/zpm-0.10.11.xml
IPM_SHA256=9dcb6a893183e70ad4d128921ef356adece9994c0773bef595de541e7e9599a4
REPO_IN_CONTAINER=/home/irisowner/repo
CLONE_IN_CONTAINER=/home/irisowner/OcuRush
SCRATCH=
CID=

cleanup() {
  local rc=$? left label="label=com.docker.compose.project=$NAME"
  trap - EXIT INT TERM
  docker compose -f "$COMPOSE_FILE" -p "$NAME" down -v --remove-orphans >&2 || rc=1
  left=$(docker ps -a -q --filter "$label"
    docker network ls -q --filter "$label"
    docker volume ls -q --filter "$label")
  if [ -n "$left" ]; then
    echo "ipm-test: $NAME left a container, network or volume behind" >&2
    rc=1
  fi
  [ -n "$SCRATCH" ] && rm -rf "$SCRATCH"
  exit "$rc"
}

fail() {
  echo "ipm-test: $*" >&2
  exit 1
}

TESTONLY=$(sed -n 's/^Parameter TESTONLY = "\([^"]*\)";.*/\1/p' "$REPO/src/OcuRush/Install/Installer.cls")
[ -n "$TESTONLY" ] || fail "cannot read TESTONLY from Installer.cls"
command -v git >/dev/null || fail "git is required"
command -v curl >/dev/null || fail "curl is required"
[[ $LIMIT =~ ^[1-9][0-9]*$ ]] || fail "OCR_IPM_LIMIT must be a positive number of seconds"
if command -v sha256sum >/dev/null; then
  sha256() { sha256sum "$1" | cut -d' ' -f1; }
else
  sha256() { shasum -a 256 "$1" | cut -d' ' -f1; }
fi

# The README's block, read by the same reader the workflow test uses.
BLOCK=$(bash "$REPO/ci/readme-block.sh" "$REPO/README.md" ipm-commands) || fail "README.md has no block between <!-- ipm-commands --> and <!-- /ipm-commands -->"
VIEWER_PASSWORD=$(sed -n '/^## The warehouse dashboard$/,$p' "$REPO/README.md" | sed -n 's/^.*password `\([^`]*\)`.*$/\1/p' | head -1)
[ -n "$VIEWER_PASSWORD" ] || fail "README.md gives no password in backticks for the dashboard's viewer"
DASHBOARD_LINK=$(sed -n 's/^Parameter LINK = "\(.*\)";$/\1/p' "$REPO/src/OcuRush/BI/Dashboard.cls")
[ -n "$DASHBOARD_LINK" ] || fail "src/OcuRush/BI/Dashboard.cls has no LINK parameter"

# Two-project cap, checked before anything is started.
count=$(bash "$STACK" names | grep -c . || true)
if [ "$count" -ge 2 ]; then
  echo "ipm-test: the limit is 2 ocr-* projects at once and $count exist:" >&2
  bash "$STACK" names >&2
  exit 1
fi
if bash "$STACK" names | grep -qx "$NAME"; then
  fail "project $NAME exists; remove it first (ci/stack.sh down $NAME)"
fi

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

SCRATCH=$(mktemp -d) || fail "cannot make a scratch folder"

# IPM, fetched at test time, pinned by URL and SHA-256. Nothing of it is kept in the repository.
curl -fsSL --max-time 300 -o "$SCRATCH/zpm.xml" "$IPM_URL" || fail "cannot download IPM from $IPM_URL"
GOT=$(sha256 "$SCRATCH/zpm.xml")
[ "$GOT" = "$IPM_SHA256" ] || fail "the downloaded IPM has SHA-256 $GOT; expected $IPM_SHA256"
echo "ipm: 0.10.11, SHA-256 $GOT"

PIN=$(sed -n 's/^FROM \([^ ]*\).*/\1/p' "$REPO/Dockerfile" | head -1)
[ -n "$PIN" ] || fail "the Dockerfile has no FROM line"
docker image inspect "$PIN" >/dev/null 2>&1 || docker pull -q "$PIN" >/dev/null || fail "cannot pull the base image $PIN"

compose() { docker compose -f "$COMPOSE_FILE" -p "$NAME" "$@"; }
compose up -d --wait --wait-timeout 300 >"$SCRATCH/up.log" 2>&1 || { tail -20 "$SCRATCH/up.log" >&2; fail "the stack $NAME did not become healthy"; }
CID=$(compose ps -q iris)
[ -n "$CID" ] || fail "no iris container in $NAME"
PORT=$(compose port iris 52773 | head -1 | sed 's/.*://')
[[ $PORT =~ ^[0-9]+$ ]] || fail "cannot read the web port of $NAME"
BASE=http://127.0.0.1:$PORT

# session <namespace>: reads iris session commands from stdin as the instance's own user.
session() { docker exec -i -u irisowner "$CID" iris session IRIS -U "$1"; }

# IPM loads in %SYS, where its own registration works, and is mapped to every namespace.
docker cp "$SCRATCH/zpm.xml" "$CID:/tmp/zpm.xml" >/dev/null || fail "cannot copy IPM into the container"
load=$(printf '%s\n' 'Set sc=$System.OBJ.Load("/tmp/zpm.xml","ck") Write !,"ipm-load=",sc,!' 'zpm "enable -map -globally"' 'Halt' | session %SYS 2>&1)
printf '%s\n' "$load" | grep -q '^ipm-load=1' || { printf '%s\n' "$load" | tail -20 >&2; fail "IPM did not load in %SYS"; }
version=$(printf '%s\n' 'zpm "version"' 'Halt' | session SC 2>&1)
printf '%s\n' "$version" | grep -q '0\.10\.11' || { printf '%s\n' "$version" | tail -10 >&2; fail "zpm in SC does not read version 0.10.11"; }
echo "ipm: loaded in %SYS, mapped globally; zpm in SC reads 0.10.11"

# The repository files, as a clean clone holds them, are copied into the container: to the clone folder of the README's load form, or, for the release-day
# form, to a folder that is made a filesystem repository of IPM.
copy_tracked() {
  docker exec -u irisowner "$CID" mkdir -p "$1" || fail "cannot make the folder $1 in the container"
  (cd "$REPO" && git ls-files -co --exclude-standard | while IFS= read -r f; do
    [ -e "$f" ] && printf '%s\n' "$f"
  done | COPYFILE_DISABLE=1 tar -cf - -T -) | docker exec -i -u irisowner "$CID" tar -xf - --warning=no-unknown-keyword -C "$1" || fail "cannot copy the repository files into the container"
}
if [ "$BLOCK" = 'zpm "install ocurush"' ]; then
  copy_tracked "$REPO_IN_CONTAINER/ocurush"
  for ns in USER SC; do
    repo=$(printf '%s\n' "zpm \"repo -fs -name ocurush-clone -path $REPO_IN_CONTAINER/ -depth 1\"" 'Halt' | session "$ns" 2>&1)
    printf '%s\n' "$repo" | grep -q 'ocurush-clone' || { printf '%s\n' "$repo" | tail -10 >&2; fail "the filesystem repository could not be added in $ns"; }
  done
  echo "repository: the tracked files are at $REPO_IN_CONTAINER/ocurush, a repository of IPM in USER and SC (the release form of the README's command)"
else
  copy_tracked "$CLONE_IN_CONTAINER"
  echo "clone: the tracked files are at $CLONE_IN_CONTAINER and no repository is registered (the load form of the README's command)"
fi

# install <namespace> <output file>: the README's lines, verbatim, in the namespace; returns after the session ends.
install() {
  { printf '%s\n' "$BLOCK"; printf '%s\n' 'Halt'; } | session "$1" >"$2" 2>&1
}

# 1. The wrong namespace: stops before any step.
install USER "$SCRATCH/install-user.log"
tr -d '\r' <"$SCRATCH/install-user.log" | grep -q 'ERROR!' || { tail -20 "$SCRATCH/install-user.log" >&2; fail "the install in USER did not end in ERROR!"; }
tr -d '\r' <"$SCRATCH/install-user.log" | grep -q 'run it in the namespace SC' || { tail -20 "$SCRATCH/install-user.log" >&2; fail "the install in USER did not say to run it in the namespace SC"; }
if tr -d '\r' <"$SCRATCH/install-user.log" | grep -q '^Install: profile'; then
  fail "the install in USER ran a step"
fi
apps=$(printf '%s\n' 'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM Security.Applications WHERE Name %STARTSWITH ?","/ocurush") Do rs.%Next() Write "apps=",rs.%GetData(1),!' 'Halt' | session %SYS 2>&1 | tr -d '\r' | sed -n 's/^apps=//p')
[ "$apps" = 0 ] || fail "the install in USER left $apps /ocurush web application(s)"
echo "wrong namespace: the install in USER stopped before any step, in words that say to run it in the namespace SC; no /ocurush web application"

# 1b. UnknownUser holding %All: stops before any step. The roles are put back before anything is checked.
unknown_roles() {
  printf '%s\n' 'Set p("Roles")="'"$1"'" Set sc=##class(Security.Users).Modify("UnknownUser",.p) Write "roles-set=",sc,!' 'Halt' | session %SYS 2>&1 | tr -d '\r' | sed -n 's/^roles-set=//p'
}
UNKNOWN_ROLES=$(printf '%s\n' 'Do ##class(Security.Users).Get("UnknownUser",.p) Write "roles=",p("Roles"),!' 'Halt' | session %SYS 2>&1 | tr -d '\r' | sed -n 's/^roles=//p')
[ "$(unknown_roles '%All')" = 1 ] || fail "cannot give UnknownUser the role %All"
install SC "$SCRATCH/install-all.log"
[ "$(unknown_roles "$UNKNOWN_ROLES")" = 1 ] || fail "cannot put UnknownUser's roles back"
tr -d '\r' <"$SCRATCH/install-all.log" | grep -q 'ERROR!' || { tail -20 "$SCRATCH/install-all.log" >&2; fail "the install with UnknownUser holding %All did not end in ERROR!"; }
if tr -d '\r' <"$SCRATCH/install-all.log" | grep -q 'it is running inside a transaction'; then
  fail "the install ran inside a transaction (module.xml must set NoTransaction); the %All check was not reached"
fi
tr -d '\r' <"$SCRATCH/install-all.log" | grep -q 'UnknownUser holds %All' || { tail -20 "$SCRATCH/install-all.log" >&2; fail "the install with UnknownUser holding %All did not say so"; }
if tr -d '\r' <"$SCRATCH/install-all.log" | grep -q '^Install: profile'; then
  fail "the install with UnknownUser holding %All ran a step"
fi
apps=$(printf '%s\n' 'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM Security.Applications WHERE Name %STARTSWITH ?","/ocurush") Do rs.%Next() Write "apps=",rs.%GetData(1),!' 'Halt' | session %SYS 2>&1 | tr -d '\r' | sed -n 's/^apps=//p')
[ "$apps" = 0 ] || fail "the install with UnknownUser holding %All left $apps /ocurush web application(s)"
echo "UnknownUser holding %All: the install stopped before any step, in words that say so; no /ocurush web application; the roles are back"

# 2. The install in SC, timed.
timed_install() {
  local out=$1 limit=$2 start rc
  start=$(date +%s)
  run_bounded "$limit" install SC "$out"
  rc=$?
  SECONDS_TAKEN=$(($(date +%s) - start))
  return "$rc"
}

timed_install "$SCRATCH/install-1.log" "$LIMIT"
rc=$?
FIRST=$SECONDS_TAKEN
echo "elapsed=$FIRST"
if [ "$RUN_BOUNDED_EXPIRED" -eq 1 ]; then
  tail -20 "$SCRATCH/install-1.log" >&2
  fail "the install passed its limit of $LIMIT s and was stopped"
fi
[ "$rc" -eq 0 ] || fail "the install command ended with exit $rc"

# check_install <log> <which>: the install's lines.
check_install() {
  local log=$1 which=$2 text
  text=$(tr -d '\r' <"$log")
  if printf '%s\n' "$text" | grep -q 'ERROR!'; then
    printf '%s\n' "$text" | tail -30 >&2
    fail "the $which install printed ERROR!"
  fi
  for line in 'Activate SUCCESS' 'Install: done' 'Classes: every OcuRush class has its file' 'Viewer: none (package install; sign in to the dashboard with an administrator account of the instance)' \
    'Dashboard: open '"$DASHBOARD_LINK"' on this instance'"'"'s web port and sign in with an administrator account of the instance.'; do
    printf '%s\n' "$text" | grep -qF "$line" || { printf '%s\n' "$text" | tail -30 >&2; fail "the $which install printed no line '$line'"; }
  done
  if printf '%s\n' "$text" | grep -qF "$VIEWER_PASSWORD"; then
    fail "the $which install's output holds the viewer's password"
  fi
  if printf '%s\n' "$text" | grep -q 'Viewer: ocurushviewer'; then
    fail "the $which install made a viewer"
  fi
  printf '%s\n' "$text" | grep -E '^(Warm|Season|Snapshot|Cubes|Game):' | sed 's/^/  /'
}
check_install "$SCRATCH/install-1.log" first
echo "install: SUCCESS in SC with no ERROR!, the Classes: line, no viewer and no password in the output"

# viewer_grants <label>: what the Docker local install's viewer step makes, read back (AD-13, U-151): the user ocurushviewer, the role OcuRushViewerRole, the
# role among any user's roles, among any role's granted roles and in any web application's matching roles, and SQL privileges in SC held by the user or by the
# role. The package install leaves none. Prints what it read and fails on the first difference from "none".
viewer_grants() {
  local label=$1 reads want_grants got_grants control n
  reads=$(printf '%s\n' \
    'Set $NAMESPACE="%SYS" Set (u,h,k)=0,hl="" Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT Name, Roles FROM Security.Users") While rs.%Next() { Set u=u+1,r=rs.%GetData(2),r=$Select($ListValid(r):$ListToString(r,","),1:r) If r["%All" { Set k=k+1 } If r["OcuRushViewerRole" { Set h=h+1,hl=hl_" "_rs.%GetData(1) } } Write "users-read=",u,!,"control-users-holding-all=",k,!,"viewer-role-holders=",h,hl,!' \
    'Set (u,h,k)=0,hl="" Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT Name, GrantedRoles FROM Security.Roles") While rs.%Next() { Set u=u+1,r=rs.%GetData(2),r=$Select($ListValid(r):$ListToString(r,","),1:r) If $Length(r) { Set k=k+1 } If r["OcuRushViewerRole" { Set h=h+1,hl=hl_" "_rs.%GetData(1) } } Write "roles-read=",u,!,"control-roles-with-granted-roles=",k,!,"viewer-role-granted-to-roles=",h,hl,!' \
    'Set (u,h,k)=0,hl="" Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT Name, MatchRoles FROM Security.Applications") While rs.%Next() { Set u=u+1,r=rs.%GetData(2),r=$Select($ListValid(r):$ListToString(r,","),1:r) If r["OcuRushPlayer" { Set k=k+1 } If r["OcuRushViewerRole" { Set h=h+1,hl=hl_" "_rs.%GetData(1) } } Write "apps-read=",u,!,"control-apps-matching-the-player-role=",k,!,"viewer-role-in-app-match-roles=",h,hl,!' \
    'Set $NAMESPACE="SC" For g="ocurushviewer","OcuRushViewerRole" { Set rs=##class(%ResultSet).%New("%SQL.Manager.CatalogPriv:RolePrivileges") Set e=rs.Execute(g) Set c=0,cl="" While rs.Next() { Set c=c+1,cl=cl_" "_rs.GetData(1)_" "_rs.GetData(2)_" "_rs.GetData(3) } Write "sql-read-status-",g,"=",e,!,"viewer-sql-privileges-",g,"=",c,cl,! }' \
    'Set rs=##class(%ResultSet).%New("%SQL.Manager.CatalogPriv:RolePrivileges") Set e=rs.Execute(##class(OcuRush.Product.Security).#ENGINEROLE) Set c=0 While rs.Next() { Set c=c+1 } Write "control-sql-read-status=",e,!,"control-sql-privileges=",c,!' \
    'Halt' | session SC 2>&1 | tr -d '\r' | grep -E '^(users-read|roles-read|apps-read|control-[a-z-]*|viewer-[A-Za-z-]*|sql-read-status-[A-Za-z]*)=')
  want_grants='viewer-role-holders=0
viewer-role-granted-to-roles=0
viewer-role-in-app-match-roles=0
sql-read-status-ocurushviewer=1
viewer-sql-privileges-ocurushviewer=0
sql-read-status-OcuRushViewerRole=1
viewer-sql-privileges-OcuRushViewerRole=0
control-sql-read-status=1'
  got_grants=$(printf '%s\n' "$reads" | grep -E '^(viewer-|sql-read-status-|control-sql-read-status=)')
  if [ "$got_grants" != "$want_grants" ]; then
    printf '%s\n' "$reads" >&2
    diff <(printf '%s\n' "$want_grants") <(printf '%s\n' "$got_grants") >&2
    fail "the $label install left a viewer grant behind, or a read of one failed (expected on the left)"
  fi
  for n in users-read roles-read apps-read control-users-holding-all control-roles-with-granted-roles control-apps-matching-the-player-role control-sql-privileges; do
    control=$(printf '%s\n' "$reads" | sed -n "s/^$n=//p")
    [[ $control =~ ^[0-9]+$ ]] && [ "$control" -gt 0 ] || { printf '%s\n' "$reads" >&2; fail "the viewer-grant read of $n saw nothing ($control); the check would pass on an empty read"; }
  done
  val() { printf '%s\n' "$reads" | sed -n "s/^$1=//p"; }
  echo "viewer grants ($label): none. Read $(val users-read) users ($(val control-users-holding-all) hold %All), $(val roles-read) roles ($(val control-roles-with-granted-roles) grant roles), $(val apps-read) web applications ($(val control-apps-matching-the-player-role) match the player role) and the SQL privileges of ocurushviewer, OcuRushViewerRole and the engine role ($(val control-sql-privileges)); holders of OcuRushViewerRole $(val viewer-role-holders), roles granting it $(val viewer-role-granted-to-roles), applications matching it $(val viewer-role-in-app-match-roles), SQL privileges of ocurushviewer $(val viewer-sql-privileges-ocurushviewer) and of OcuRushViewerRole $(val viewer-sql-privileges-OcuRushViewerRole)"
}

# 3. The package.
viewer_grants first
facts=$(printf '%s\n' \
  'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM %Dictionary.ClassDefinition WHERE Name %STARTSWITH ?","OcuRush.Test.") Do rs.%Next() Write "test-classes=",rs.%GetData(1),!' \
  'Write "test-folder=",##class(%File).DirectoryExists(##class(OcuRush.Engine.Config).Root()_"src/OcuRush/'"$TESTONLY"'"),!' \
  'Write "late-classes=",##class(%Dictionary.CompiledClass).%ExistsId("OcuRush.BI.Late.EventCube")+##class(%Dictionary.CompiledClass).%ExistsId("OcuRush.BI.Late.HumidityCube")+##class(%Dictionary.CompiledClass).%ExistsId("OcuRush.BI.Late.LedgerCube")+##class(%Dictionary.CompiledClass).%ExistsId("OcuRush.BI.Late.StockCube"),!' \
  'Set v=##class(OcuRush.Product.Viewer).ViewerState(.vsc) Write "viewer=",vsc,"|",v.userExists,"|",v.roleExists,!' \
  'Write "config=",##class(OcuRush.Engine.Config).Package(),"|",##class(OcuRush.Engine.Config).WebPort(),"|",##class(OcuRush.Engine.Config).Profile(),"|",##class(OcuRush.Engine.Config).Root(),!' \
  'Set $NAMESPACE="%SYS" Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM Security.Applications WHERE Name = ?","/ocurush-test-probe") Do rs.%Next() Write "probe-apps=",rs.%GetData(1),!' \
  'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM Security.Users WHERE Name = ?","ocurushviewer") Do rs.%Next() Write "viewer-users=",rs.%GetData(1),!' \
  'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) FROM Security.Roles WHERE Name = ?","OcuRushViewerRole") Do rs.%Next() Write "viewer-roles=",rs.%GetData(1),!' \
  'Halt' | session SC 2>&1 | tr -d '\r' | grep -E '^(test-classes|test-folder|late-classes|viewer|config|probe-apps|viewer-users|viewer-roles)=')
want_facts='test-classes=0
test-folder=0
late-classes=4
viewer=1|0|0
config=1|52773|local|/usr/irissys/mgr/ocurush/
probe-apps=0
viewer-users=0
viewer-roles=0'
if [ "$facts" != "$want_facts" ]; then
  diff <(printf '%s\n' "$want_facts") <(printf '%s\n' "$facts") >&2
  fail "the installed package differs from what a package install holds (expected on the left)"
fi
echo "package: no OcuRush.Test class, no test-only folder, no /ocurush-test-probe, the 4 BI.Late classes compiled, no viewer user or role (state read OK), package flag 1, web port 52773"
if docker exec -u irisowner "$CID" bash -c 'find /usr/irissys/mgr/ocurush -path "*/'"$TESTONLY"'" -o -name "*test-probe*" | grep -q .'; then
  fail "the test-only folder or a test-probe file is in the installed tree"
fi
health_line=$(bash "$REPO/ci/health-check.sh" "$BASE") || fail "ci/health-check.sh failed on $NAME"
echo "$health_line"

# 4. The second run changes no setting: the state written down after it equals the first one's; it starts a new game (a higher run in its Game: line), which the compared state does not hold.
state() {
  printf '%s\n' \
    'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT Name FROM %Dictionary.ClassDefinition WHERE Name %STARTSWITH ? ORDER BY Name","OcuRush.") While rs.%Next() { Write "class ",rs.%GetData(1),! }' \
    'Set k="" For { Set k=$Order(^OcuRush.Config(k),1,v) Quit:k=""  Write "config ",k,"=",v,! }' \
    'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT Name, ClassName, PoolSize, Enabled FROM Ens_Config.Item WHERE Name %STARTSWITH ? ORDER BY Name","OcuRush ") While rs.%Next() { Write "item ",rs.%GetData(1),"|",rs.%GetData(2),"|",rs.%GetData(3),"|",rs.%GetData(4),! }' \
    'Do ##class(OcuRush.Install.Kit).Report()' \
    'Do ##class(OcuRush.Season.Active).Report()' \
    'Set $NAMESPACE="%SYS"' \
    'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT Name, Enabled, DispatchClass, Resource, MatchRoles FROM Security.Applications WHERE UPPER(Name) LIKE ? ORDER BY Name","%OCURUSH%") While rs.%Next() { Write "app ",rs.%GetData(1),"|",rs.%GetData(2),"|",rs.%GetData(3),"|",rs.%GetData(4),"|",rs.%GetData(5),! }' \
    'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT Name, Enabled, Roles FROM Security.Users WHERE UPPER(Name) LIKE ? ORDER BY Name","%OCURUSH%") While rs.%Next() { Write "user ",rs.%GetData(1),"|",rs.%GetData(2),"|",rs.%GetData(3),! }' \
    'Set rs=##class(%SQL.Statement).%ExecDirect(,"SELECT Name, Resources, GrantedRoles FROM Security.Roles WHERE UPPER(Name) LIKE ? ORDER BY Name","%OCURUSH%") While rs.%Next() { Write "role ",rs.%GetData(1),"|",rs.%GetData(2),"|",rs.%GetData(3),! }' \
    'Halt' | session SC 2>&1 | tr -d '\r' | grep -E '^(class|config|item|app|user|role|generated|season) |^[A-Za-z]+\.csv SC_Data\.'
}
state >"$SCRATCH/state-1.txt"
[ "$(grep -c . "$SCRATCH/state-1.txt")" -gt 120 ] || { grep -c . "$SCRATCH/state-1.txt" >&2; sed -n '1,4p;$p' "$SCRATCH/state-1.txt" >&2; fail "the state read after the first install is too short to compare"; }
grep -q '^config ' "$SCRATCH/state-1.txt" && grep -q '^user ocurushsvc' "$SCRATCH/state-1.txt" && grep -q '^item OcuRush Scene|' "$SCRATCH/state-1.txt" || fail "the state read after the first install lacks the config, the service user or the production items"
grep -qE '^[A-Za-z]+\.csv SC_Data\.' "$SCRATCH/state-1.txt" || fail "the state read after the first install lacks the kit's row counts"

timed_install "$SCRATCH/install-2.log" "$LIMIT"
rc=$?
SECOND=$SECONDS_TAKEN
echo "second install: $SECOND s"
[ "$RUN_BOUNDED_EXPIRED" -eq 0 ] && [ "$rc" -eq 0 ] || { tail -20 "$SCRATCH/install-2.log" >&2; fail "the second install did not end in time and cleanly"; }
check_install "$SCRATCH/install-2.log" second
HASH12=$(tr -d '\r' <"$SCRATCH/install-1.log" | sed -n 's/^Season: rush-week active; loaded .* dataset \([0-9a-f]\{12\}\)$/\1/p' | head -1)
[ -n "$HASH12" ] || { tail -30 "$SCRATCH/install-1.log" >&2; fail "the first install printed no Season line with its dataset"; }
tr -d '\r' <"$SCRATCH/install-2.log" | grep -qx "Season: rush-week active; dataset $HASH12 already loaded" || fail "the second install did not report 'Season: rush-week active; dataset $HASH12 already loaded'"
tr -d '\r' <"$SCRATCH/install-2.log" | grep -qx "Snapshot: dataset $HASH12 already taken" || fail "the second install did not report 'Snapshot: dataset $HASH12 already taken'"
run1=$(tr -d '\r' <"$SCRATCH/install-1.log" | sed -n 's/^Game: new game, run \([0-9][0-9]*\), day 0 .*/\1/p' | tail -1)
run2=$(tr -d '\r' <"$SCRATCH/install-2.log" | sed -n 's/^Game: new game, run \([0-9][0-9]*\), day 0 .*/\1/p' | tail -1)
[ -n "$run1" ] && [ -n "$run2" ] && [ "$run2" -gt "$run1" ] || fail "the second install started no new game: its Game: line gives run '$run2', after run '$run1' of the first install"
state >"$SCRATCH/state-2.txt"
if ! cmp -s "$SCRATCH/state-1.txt" "$SCRATCH/state-2.txt"; then
  diff "$SCRATCH/state-1.txt" "$SCRATCH/state-2.txt" | head -20 >&2
  fail "the state after the second install differs from the state after the first (first difference named above)"
fi
echo "second install: identical state ($(grep -c . "$SCRATCH/state-1.txt") lines: OcuRush classes, web applications, users, roles, config keys and values, production items, kit and season counts); the season is already loaded, the snapshot already taken, and a new game started (run $run1, then run $run2)"

viewer_grants second

# 4b. A viewer that an earlier Docker install made is removed by the package command, with its role and every grant of it.
made=$(printf '%s\n' 'Set sc=##class(OcuRush.Product.Viewer).EnsureViewer() Write "viewer-made=",sc,!' 'Set v=##class(OcuRush.Product.Viewer).ViewerState(.vsc) Write "viewer-state=",vsc,"|",v.userExists,"|",v.roleExists,"|",v.privileges.%Size(),!' 'Halt' | session SC 2>&1 | tr -d '\r' | grep -E '^viewer-(made|state)=')
[ "$made" = "viewer-made=1
viewer-state=1|1|1|1" ] || { printf '%s\n' "$made" >&2; fail "an earlier install's viewer could not be made for the removal check (expected the user, the role and one privilege)"; }
timed_install "$SCRATCH/install-3.log" "$LIMIT"
rc=$?
[ "$RUN_BOUNDED_EXPIRED" -eq 0 ] && [ "$rc" -eq 0 ] || { tail -20 "$SCRATCH/install-3.log" >&2; fail "the install over an earlier viewer did not end in time and cleanly"; }
check_install "$SCRATCH/install-3.log" third
viewer_grants "third, over an earlier viewer"
facts=$(printf '%s\n' 'Set v=##class(OcuRush.Product.Viewer).ViewerState(.vsc) Write "viewer=",vsc,"|",v.userExists,"|",v.roleExists,"|",v.privileges.%Size(),!' 'Halt' | session SC 2>&1 | tr -d '\r' | grep -E '^viewer=')
[ "$facts" = "viewer=1|0|0|0" ] || { printf '%s\n' "$facts" >&2; fail "the install over an earlier viewer left it behind (state read $facts; expected viewer=1|0|0|0)"; }
echo "an earlier install's viewer: removed by the package command (user, role and privilege gone, state read OK)"

# 4c. An administrator account of the instance opens the dashboard of the package install (U-153), as the README says. The account is a %All
# user made in %SYS on this stack, with a random password held in ADMIN_PASSWORD only: it is sent to the instance on a session's input and to curl on its configuration input,
# never printed, logged or written to a file, and every output read here is cut down to one value first. One cookie jar, then a sign-out, so the license is spared.
ADMIN_USER=ocrcheck$$
ADMIN_PASSWORD=$(od -An -N24 -tx1 /dev/urandom | tr -d ' \n')
[ "${#ADMIN_PASSWORD}" -eq 48 ] || fail "cannot make a random password for the administrator check"
made=$(printf '%s\n' "Set sc=##class(Security.Users).Create(\"$ADMIN_USER\",\"%All\",\"$ADMIN_PASSWORD\") Write \"admin-created=\",sc,!" 'Halt' | session %SYS 2>&1 | tr -d '\r' | sed -n 's/^admin-created=//p')
[ "$made" = 1 ] || fail "cannot make the administrator account for the dashboard check (the account's creation read '$made')"
ADMIN_JAR=$SCRATCH/.admin-jar
admin_get() { printf 'user = "%s:%s"\n' "$ADMIN_USER" "$ADMIN_PASSWORD" | curl -s --max-time 60 -K - -c "$ADMIN_JAR" -b "$ADMIN_JAR" "$@"; }
admin_code=$(admin_get -o "$SCRATCH/.admin-body" -w '%{http_code}' "$BASE$DASHBOARD_LINK") || fail "no answer from $BASE$DASHBOARD_LINK to the administrator"
[ "$admin_code" = 200 ] || fail "the package install's dashboard answered $admin_code to an administrator account of the instance; expected 200"
grep -q '<title>Dashboard Viewer</title>' "$SCRATCH/.admin-body" || fail "the package install's dashboard page is not titled 'Dashboard Viewer' for an administrator account"
curl -s --max-time 60 -c "$ADMIN_JAR" -b "$ADMIN_JAR" -o /dev/null "$BASE$DASHBOARD_LINK&IRISLogout=end" || fail "the administrator's sign-out failed"
rm -f "$ADMIN_JAR"
curl -s --max-time 60 -o "$SCRATCH/.anonymous-body" "$BASE$DASHBOARD_LINK" || fail "no answer from $BASE$DASHBOARD_LINK to a request with no credentials"
if grep -q '<title>Dashboard Viewer</title>' "$SCRATCH/.anonymous-body"; then
  fail "the package install's dashboard opened with no credentials"
fi
gone=$(printf '%s\n' "Set sc=##class(Security.Users).Delete(\"$ADMIN_USER\") Write \"admin-deleted=\",sc,!" 'Halt' | session %SYS 2>&1 | tr -d '\r' | sed -n 's/^admin-deleted=//p')
[ "$gone" = 1 ] || fail "cannot remove the administrator account of the dashboard check"
unset ADMIN_PASSWORD
echo "administrator: an account of the instance with %All opens $DASHBOARD_LINK (200, 'Dashboard Viewer'), signs out, and the link without credentials does not open it; the account is removed"

# 5 and 6. The package's season and the fixture, played through in recorded weather.
play() {
  local label=$1 limit=$2 text=$3 out
  out=$(printf '%s\n' 'Do ##class(OcuRush.Engine.Weather).Recorded(1)' "$text" 'Halt' | session SC 2>&1 | tr -d '\r')
  printf '%s\n' "$out" | sed -n 's/^playthrough-result=//p' | head -1 >"$SCRATCH/play.txt"
  grep -q '^pass|' "$SCRATCH/play.txt" || { printf '%s\n' "$out" | tail -30 >&2; fail "the $label did not pass: $(cat "$SCRATCH/play.txt")"; }
  echo "$label: $(cat "$SCRATCH/play.txt")"
}
start=$(date +%s)
run_bounded 600 play "play-through of rush-week" 600 'Set sc=##class(OcuRush.Engine.PlayThrough).Run("rush-week",.rep) Write "playthrough-result=",$Select($IsObject($Get(rep)):rep.result,1:"none"),"|",$Select(sc:"ok",1:$System.Status.GetOneStatusText(sc)),"|games ",$Select($IsObject($Get(rep)):rep.games,1:""),!' || fail "the play-through of rush-week did not end in time and cleanly"
echo "rush-week play-through took $(($(date +%s) - start)) s"
start=$(date +%s)
run_bounded 600 play "reload and play-through of fixture-3day" 600 'Set sc=##class(OcuRush.Install.Installer).ReloadSeason("fixture-3day",,.rep) Write "playthrough-result=",$Select($IsObject($Get(rep)):rep.result,1:"none"),"|",$Select(sc:"ok",1:$System.Status.GetOneStatusText(sc)),"|games ",$Select($IsObject($Get(rep)):rep.games,1:""),!' || fail "the reload and play-through of fixture-3day did not end in time and cleanly"
echo "fixture-3day reload and play-through took $(($(date +%s) - start)) s"
health_line=$(bash "$REPO/ci/health-check.sh" "$BASE") || fail "ci/health-check.sh failed on $NAME after the play-throughs"
echo "$health_line"

echo "ipm-test: ok, elapsed=$FIRST second=$SECOND"
