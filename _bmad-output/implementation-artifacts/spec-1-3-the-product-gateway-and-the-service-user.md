---
title: 'Story 1.3: The product gateway and the service user'
type: 'feature'
created: '2026-12-03'
status: 'ready-for-dev'
baseline_revision: '149af9d7d71752aba6aecfb2b497e59e9dbc8397'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/.claude/rules/iris-mcp-objectscript-pre-write.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** OcuRush has no way to call the product's documented REST API. There is no service user, no stored credential, no call log, and no test that keeps product calls inside `OcuRush.Product.*`. Every later story (custom objects in 1.4, KPIs, issues and workflow in Epics 2 and 3) needs that one route.

**Approach:** Add an install step at AD-15's first position that creates or refreshes `ocurushsvc`, with a fresh random password, no forced password change and exactly the three product API roles. The step stores the password only as the interoperability credential `OcuRushService`. Extend `OcuRush.Product.Gateway` with `Rest(method, path, body, .reply, context)`, which calls `/api/SC/...` over loopback signed in from that credential, parses the reply, writes one `OcuRush.Store.CallLog` row per call, and turns a non-2xx reply into a plain error status. Add the boundary unit test that enforces AD-1's lettered exceptions.

## Boundaries & Constraints

**Always:**
- The password is made in-process (`$System.Encryption.GenCryptRand`). It goes straight into `Security.Users` and `Ens.Config.Credentials`, and it is never written to the device, a file, a global of ours, the call log or a status text. No check prints it: checks report only whether it was found.
- Each run of the step leaves the same state: the user exists, is enabled, has `ChangePassword` 0, and holds exactly the roles in the gateway's role list; the credential's user name is `ocurushsvc` and its password matches the user's. The step rotates the password each time, so a second run still signs in.
- No shipped account (`Admin`, `CSPSystem`, `IAM`, `SuperUser`, `UnknownUser`, `_Ensemble`, `_PUBLIC`, `_SYSTEM`, `irisowner`) is created, modified or signed in as (AD-13).
- `Rest` accepts only paths that start `/api/SC/`, calls `127.0.0.1` on the in-container web port 52773, writes nothing to the current device, and records one call-log row for every request it sends. A transport failure is recorded with status 0.
- An error status built from a product reply holds the product's `Message` once, with any leading `ERROR #<n>: ` removed, and names the method, the path and the HTTP status. `$System.Status.GetOneStatusText` of it contains no `ERROR #`.
- Every gateway method that calls `SC.*`, `Ens*` or `Security.*` in-process names its AD-1 letter as `(x)` in its doc comment. `EnsureServiceUser` is (i). The credential read is lettered as the lead's answer to blocking question 1 decides.
- Stacks and gating tests run only on throwaway `ocr-1-3-*` projects bound to 127.0.0.1 (AD-12). The dev slot `ocurush-slot-a`, namespace `SC` (`%SYS` for security reads), is used only for compiling and trying.

**Never:**
- No change to a shipped account, to the product's web applications, or to their roles or match roles. No `%All` and no `%EnsRole_*` role for `ocurushsvc`.
- No password in the README, `.env`, compose files, build arguments or the image layers' files.
- Not in this story: `OcuRushPlayer`, the web applications, the unauthenticated-app check, custom objects (1.4); call-log retention or purge (reset, Epic 2); `Engine.Clock` and the run number (Epic 2). The gateway takes run and day from its caller and depends on no Engine class.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Install creates the user | Built image (profile `test`) | `ocurushsvc` enabled, `ChangePassword` 0, `PasswordNeverExpires` 1, roles exactly `SC_SC_API_Analytics,SC_SC_API_CRUD,SC_SC_API_Datamodel_Admin`; credential `OcuRushService` with user `ocurushsvc`; build log has `Service user: ocurushsvc ready` and no password | install stops with a plain message naming what failed |
| Second run | `StepServiceUser` again on the built stack | succeeds; same state; `Rest` GET still 200 | none |
| Shipped accounts untouched | Each shipped user's `Security.Users.Get` properties (without login-time and invalid-login fields), before and after the step | identical | test fails naming the account and the property |
| Secret never shown | The step's captured device output; the Docker build log (`ci/install-test.sh`); every `^OcuRush.*` node; every `CallLog` row | none contains the credential's password; the checks print only `found`/`not found` | test fails without printing it |
| REST happy path | `Rest("GET","/api/SC/scmodel/v1/objects",,.r,{"run":7,"day":2,"eventUid":"<test uid>"})` | OK; `r` is a `%DynamicArray` with an entry whose `objectName` is `BOM`; exactly one new `CallLog` row: `GET`, the path, 200, ms > 0, run 7, day 2, the uid | none |
| No context | same call without context | row with empty run, day and eventUid | none |
| Product error reply | GET `/api/SC/scdata/v1/issues/<uid that does not exist>` | error status naming `GET`, the path and `404` and holding the product's `No Issue with uid` message once, with no `ERROR #`; row status 404 | returned to the caller |
| Prefixed product message | `Message` = `ERROR #5001: Bad thing` (unit, on the message helper) | text holds `Bad thing` once and no `ERROR #` | as stated |
| Empty-body error | GET `/api/SC/scmodel/v1/nosuchroute` | error status in plain words naming `404` and the path | returned |
| Transport failure | `OcuRush.Test.GatewayDouble` (parameter `PORT` = 1) | error status naming `127.0.0.1:1` and the reason; row status 0 | returned |
| Path refused | `Rest("GET","/csp/sys/x")` | error status; no request sent; no row | returned |
| Device silence | `Rest` with the device pointed at a file | the file stays empty | test fails |
| Letter test, detector | Source text fixtures: `##class(SC.Core.X).Y()`, `##class(Ens.Director).Z()`, `##class(Security.Users).Get(...)`, `$ClassMethod(..#P, ...)` with `P = "SC.Core.Util.DataLoader"`, `&sql(... SC_Data.Carrier ...)`, `%ExecDirect(, "SELECT ... FROM SC_Data.X")`, Python `iris.cls("Ens.Director")` | each flagged | none |
| Letter test, not calls | `counts("SC_Data.Carrier") = 3`, a `//` or `///` comment naming `SC.`, `##class(%SQL.Statement)`, `##class(OcuRush.Install.Kit)` | none flagged | none |
| Letter test, rules | A Product method with a flagged call and no `(a)`–`(i)` in its description; a non-Product, non-exempt class with a flagged call | each reported by class and method; a lettered Product method passes | none |
| Letter test, real tree (DW-26) | Every `OcuRush.*` class compiled on the stack | no finding; `OcuRush.Test.*` treated as the lead's answer to blocking question 3 decides | test fails listing each finding |

</intent-contract>

## Code Map

- `src/OcuRush/Product/Gateway.cls` -- the one gateway; this story extends it. Parameters at the top (`APPNAMESPACE` "SC", `PLAYERROLE` "OcuRushPlayer", `PLAYERRESOURCES` "%DB_SC:R"). Lettered methods today: (c) `LoadKit`, `KitTableCounts`, `BuildProductCubes`, `RebuildAllCubes`, `RetryOnLock` (its caller's letter); (h) `EnsureProductionItems`, `ProductionItems`, `RestartProduction`, `ProductionStartedAt` (reads `^Ens.Configuration`), `WorkflowRoleExists`, `FindItem`, `SetItemSetting`, `DriftQueueAnalysisInterval`, `HostJobs`; (i) `EnableProductBI`, `EnsurePlayerRole`, `EnsureWebApplication`, `WebApplication`, `RoleResources`, `DriftWebApplication`, `DriftPlayerRole`, `DriftProductBI`, private `ModifyInSys` (Modify of an application or role in `%SYS`). `LastCubeEventId` and `LatestCubeBuild` read only `%DeepSee_CubeManager`, and `PlayerRoleDiffers` makes no product call. The `%SYS` switch pattern (save `$NAMESPACE`, `New $NAMESPACE`, restore in `Catch` and after) is in `EnsurePlayerRole` (~line 385). Private `CaptureStart`/`CaptureStop` (~605) send the device to a temporary file and discard it.
- Who calls the gateway's test-only methods today (grep): `RestartProduction`, `ProductionStartedAt`, `HostJobs`, `DriftQueueAnalysisInterval` and the method `ProductionItems` only from `Test/Production.cls`; `WebApplication`, `RoleResources` and the `Drift*` methods only from `Test/WebApps.cls`; `WorkflowRoleExists` from `Test/Production.cls` and a `ci/install-test.sh` session. Only the three `Drift*` (i) methods and `DriftQueueAnalysisInterval` say `<b>test support</b>` in their doc comments now.
- `src/OcuRush/Install/Installer.cls` -- `STEPS` (line 13) = `StepConfig,StepEnableBI,StepFetchKit,StepLoadKit,StepProduction,StepWebApps`. `StepEnableBI` (~124) is the model for a step: one gateway call, then one `Write` line or `StepError(step, object, cause)` (private, ~168). In `StepLoadKit` (~185), the `partial` branch at ~196 returns the stop that names the table.
- `src/OcuRush/Install/Kit.cls` -- `State(.detail)` (~180) counts through `Gateway.KitTableCounts` and classifies with `Classify` (~160).
- `src/OcuRush/Test/Kit.cls` -- `TestPartialStateInsideATransaction` (~299 to 323) runs `&sql` on `SC_Data.Carrier` inside a transaction that it rolls back. That test is DW-26. `TestClassify` (~266) already covers how a count set is classified as partial. `CallCaptured` (~86) wraps `ScratchCase.CallText`.
- `src/OcuRush/Test/ScratchCase.cls` -- abstract base: `NewDir`, and `CallText(class, method, .text, args...)`, which runs a class method with the device on a file and returns what it wrote. Reuse it for device-silence checks.
- `src/OcuRush/Test/GatewayDouble.cls` -- a `Gateway` subclass that overrides only `CUBETASK`. `Test/CubeBuild.cls` uses it through `RebuildAllCubes`/`RetryOnLock` and never through `Rest`.
- `src/OcuRush/Test/WebApps.cls` -- the shape for tests that read security state only through lettered gateway reads, and for the drift-and-repair tests. `TestStepsReportUnchanged` (~96) runs `StepEnableBI` and `StepWebApps`.
- `src/OcuRush/Api/Game.cls` -- the `%CSP.REST` pattern (`UseSession = 0`, JSON, `Fail`, `ReportHttpStatusCode`) that the test probe's dispatch class follows.
- `ci/install-test.sh` -- `$LOG` holds the build output, and the progress-line loop at ~110 to 121 ends in `rm -f "$LOG"`. `session()` and `session_sys()` run ObjectScript in the stack. The second run (~245 to 257) prints the lines matching `^(Kit|Install|BI|Production|Web):` and checks `unchanged`.
- `ci/unit-test.sh` -- counts `^Method Test` lines in `src/OcuRush/Test/*.cls`, so new test classes need no change here. A class with no `Method Test*` lines, such as a probe, adds nothing to the count.
- `docs/handoff/platform-facts.md` line 14 -- "A fresh instance answers 401 to every REST call until the shipped accounts' forced password change is cleared". This is wrong for a new user (measured, below).
- Reference (read only, cite by name): `irislib/Ens/Config/Credentials.cls` (has source): `SetCredential(name, user, password, overwrite)` and `GetValue(id, "Password")`. `irissys/Security/Users.cls` (stub): `Create` is positional, with ChangePassword 8th, Enabled 9th, AccountNeverExpires 15th and PasswordNeverExpires 16th; also `Exists`, `Get`, `Modify`. Its property list gives the fields for the fingerprint. `irissys/Security/Applications.cls` (stub): `Type` is a bitmap, and bit 2 (value 4) is a privileged routine application. `Routines` takes `Routine:dbname:Flag` entries, and `MatchRoles` of `:Role` always grants that role. `irislib/%SYSTEM/Security.cls` (stub): `AddRoles(ApplicationName, Hash)`.
- Measured in the first plan, on the slot (`%SYS` reads only): `/api/SC/scbi/v1` matches `SC_SC_API_Analytics`. `/api/SC/scdata/v1` matches `SC_SC_API_CRUD`, and `/api/SC/scmodel/v1` matches `SC_SC_API_Datamodel_Admin`. Each of the three API roles holds `%DB_SC`, `%DB_IRISTEMP`, `%Service_SQL` and its own API resource. `SC_SC_Developer`, `SC_SC_Data_Architect` and `SC_SC_InterOp_Dev` grant `%EnsRole_Administrator`.
- Measured in the first plan, on a throwaway stack `ocr-1-3-probe` that was removed afterwards: a new user made by `Security.Users.Create` with those three roles, `ChangePassword` 0 and a 32-character random password, signed in from `Ens.Config.Credentials`, got `200` from `GET /api/SC/scmodel/v1/objects` (54 ms, first `objectName` `BOM`) and from `GET /api/SC/scbi/v1/kpi/definitions`. A wrong password got `401`, and no shipped account changed. Error replies: `.../scdata/v1/issues/NOSUCH` gave `404 {"Status":"Error","Message":"No Issue with uid [NOSUCH] was found."}`, a malformed POST gave `400 {"Status":"Error","Message":"Invalid JSON input"}`, and `.../scmodel/v1/nosuchroute` gave `404` with an empty body.
- Measured in this re-plan, on the slot (HTTP read only): the web server passes an unknown path (`GET /nosuchapp/x`) to IRIS, which answers with a CSP-style 404. So a web application created at run time is reachable (inference for a throwaway stack built from the same image).

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Store/CallLog.cls` -- new `%Persistent` class with `Method`, `Path` (MAXLEN 2000), `Status` (`%Integer`, 0 for a transport failure), `Ms` (`%Numeric`, scale 1), `Run`, `Day`, `EventUid` and `At` (UTC, ISO 8601 with `Z`, a provenance time under AD-19), plus `ClassMethod Record(...) As %Status`. The compiler writes the storage block. This is the Structural Seed's `Store/CallLog`, and the gateway's only Store dependency.
- `src/OcuRush/Product/Gateway.cls` -- extend it:
  - Parameters: `SERVICEUSER` = "ocurushsvc", `CREDENTIAL` = "OcuRushService", `SERVICEROLES` = "SC_SC_API_Analytics,SC_SC_API_CRUD,SC_SC_API_Datamodel_Admin", `HOST` = "127.0.0.1", `PORT` = 52773, `TIMEOUT` = 30, `CREDENTIALROLE` = "OcuRushCredentialRead", `CREDENTIALAPP` = "OcuRushCredentialRead" (the privileged routine application).
  - `EnsureServiceUser() As %Status`, letter (i). In `%SYS`, make the user or set it to the stated state: enabled, `ChangePassword` 0, `PasswordNeverExpires` 1, `AccountNeverExpires` 1, roles exactly `SERVICEROLES`, and a fresh 32-character password from `GenCryptRand`. Make the role `CREDENTIALROLE` hold exactly `%DB_SCSECONDARY:R`, the read permission on the database that holds credential passwords (measured in implement pass 1; ruled, veto U-9) and no granted role. Make the privileged routine application `CREDENTIALAPP` (Type 4, `MatchRoles` `:` plus `CREDENTIALROLE`, `Routines` listing only the gateway's own compiled routine in the database that holds it; measure the entry's exact form on the slot). Then, back in the caller's namespace, call `SetCredential(CREDENTIAL, SERVICEUSER, password, 1)`. Reuse the `%SYS` pattern, and extend `ModifyInSys` with a `user` kind instead of writing a fourth copy of it.
  - `ServiceCredential(Output user, Output password) As %Status [ Private ]`, letter (i). This is the only place the credential is read. It does `New $ROLES`. When `$SYSTEM.Security.Check("%DB_SCSECONDARY","READ")` is false, it calls `$SYSTEM.Security.AddRoles(..#CREDENTIALAPP)`. Then it reads the credential. The added role ends when the method returns (AD-13's "that one read only").
  - `Rest(method, path, body As %DynamicAbstractObject = "", Output reply, context As %DynamicObject = "") As %Status`, as the intent states. It refuses a path that does not start with `/api/SC/` before it sends anything. It signs in from `ServiceCredential`, uses `%Net.HttpRequest` to `HOST:PORT` with `TIMEOUT`, sends a JSON body when one is given, times the call with `$ZHorolog`, and parses the reply with `%FromJSON` (an empty body gives `""`). It calls `CallLog.Record` once per request it sends. A non-2xx reply becomes an error status built with `ProductMessage`, and a transport failure becomes an error naming `HOST:PORT` and the reason, recorded with status 0. It captures the device with `CaptureStart`/`CaptureStop`.
  - `ProductMessage(text) As %String` removes leading `ERROR #<n>: ` prefixes and makes no product call.
  - New test-support methods, letter (i), each with `<b>test support</b>` in its doc comment:
    - `ServiceUserState() As %DynamicObject` returns `exists`, `enabled`, `changePassword`, `passwordNeverExpires`, `accountNeverExpires`, `roles`, `credentialExists` and `credentialUser`. It never returns the password.
    - `AccountFingerprint(name) As %String` returns every `Security.Users` property of the account except the password and secret fields (`Password`, `PasswordHash`, `Salt`, `LegacyPassword`, `HOTPKey*`, `TOTPLastValidPasswords`) and the login fields (`Login*`, `InvalidLogin*`). `LastModifiedDateTime` and `PasswordChangedDateTime` stay in, so a change is still seen.
    - `SecretIn(text) As %Boolean` is 1 when the credential's current password occurs in `text`.
    - `CredentialReadProbe() As %DynamicObject` runs `ServiceCredential` and returns `read` (a non-empty password came back), `rolesBefore`, `rolesAfter` and `canReadAfter` (`Check("%DB_SCSECONDARY","READ")` after the read). It never returns the password.
    - `DeleteTestApplication(name) As %Status` refuses every name that does not start `/ocurush-test-`.
  - Mark these existing methods as test support by adding `<b>test support</b>` to each doc comment, with the letter they already carry: `RestartProduction`, `ProductionStartedAt`, `WorkflowRoleExists`, `ProductionItems` and `HostJobs` (h); `WebApplication` and `RoleResources` (i).
  - Every doc comment states its contract. No method writes to the device or prints the password.
- `src/OcuRush/Install/Installer.cls`:
  - `STEPS` becomes `StepConfig,StepServiceUser,StepEnableBI,StepFetchKit,StepLoadKit,StepProduction,StepWebApps`.
  - `StepServiceUser` calls `Gateway.EnsureServiceUser()` and writes `Service user: ocurushsvc ready (roles <SERVICEROLES>)`, or returns `StepError("StepServiceUser", "the service user ocurushsvc", cause)`.
  - Split `StepLoadKit` into a thin step that reads `Kit.State(.detail)` and `LoadKitFrom(state, detail) As %Status`, which holds the branches unchanged. This is the seam for DW-26.
- `src/OcuRush/Test/GatewayDouble.cls` -- add `Parameter PORT = 1`, so `Rest` fails at the transport, and update the doc comment. Its cube-task use is unchanged.
- `src/OcuRush/Test/PlayerProbe.cls` -- new `%CSP.REST` class that follows `Api.Game` (`UseSession = 0`, JSON). It has one route, `GET /credential`, which answers `Gateway.CredentialReadProbe()` as JSON. It has no `Test*` methods.
- `src/OcuRush/Test/ServiceUser.cls` -- new class, extends `ScratchCase`:
  - Matrix rows "Install creates the user", "Second run" (call `StepServiceUser` twice, then a `Rest` GET returns 200) and "Shipped accounts untouched" (an `AccountFingerprint` of every shipped account before and after `StepServiceUser`).
  - Matrix row "Secret never shown": the step's `CallText` output, every `^OcuRush.*` node (subscripts and values, walked with `$Query`) and every `CallLog` row are each passed to `SecretIn`, and each must give 0. Only `found` or `not found` is printed.
  - `ClassMethod LogHoldsPassword(path) As %Boolean`, which reads the file and returns `Gateway.SecretIn`. It is not a `Test*` method; `ci/install-test.sh` calls it.
  - AD-13 measurement test: create `/ocurush-test-probe` with `Gateway.EnsureWebApplication(name, "OcuRush.Test.PlayerProbe", .c)`, so it is set up exactly like `/ocurush/api` (unauthenticated, `MatchRoles` `:OcuRushPlayer`). `GET http://127.0.0.1:52773/ocurush-test-probe/credential` with no credentials, then assert: `read` true; `rolesBefore` holds `OcuRushPlayer` and not `OcuRushCredentialRead`; `rolesAfter` equals `rolesBefore`; `canReadAfter` 0; `Gateway.RoleResources("OcuRushPlayer")` still equals `PLAYERRESOURCES`. `OnAfterOneTest` calls `DeleteTestApplication`.
- `src/OcuRush/Test/Gateway.cls` -- new class, extends `ScratchCase`. It covers matrix rows "REST happy path" to "Device silence" (`CallText` on `Rest`, with text ""). Each test uses its own `eventUid` (`OCRTEST-<job>-<n>`) and deletes its `CallLog` rows in `OnAfterOneTest`. Rows with no context are found by ID above the highest ID taken before the call. Transport failure goes through `OcuRush.Test.GatewayDouble`.
- `src/OcuRush/Test/Boundary.cls` -- new class, the letter test.
  - The detector reads each class's own methods (`%Dictionary.MethodDefinition` `Implementation`, so inherited methods are not counted twice) after it strips `//`, `;`, `#;` and `/* */` comments. It flags `##class(SC.`, `##class(Ens`, `##class(Security.`, `$ClassMethod`/`$Method` with a literal or `..#P` (resolved through `%Dictionary.CompiledParameter`) that names such a class, SQL on `SC_Data.` in `&sql(` or in a `%ExecDirect`/`%Prepare` string, `^Ens` and `^SC.` global references, and Python `iris.cls("SC.`, `"Ens` or `"Security.`. A `$ClassMethod` whose class is a variable is not flagged.
  - Letter rules: a flagged `OcuRush.Product.*` method needs `(a)` to `(i)` in its `Description`. A flagged method in any other class is a finding; no package is exempt. A Product method marked `<b>test support</b>` must carry `(h)` or `(i)`, and no method of a class outside `OcuRush.Test.*` may call it (`..Name(`, `.Name(` or `"Name"` in its implementation).
  - The fixtures for matrix rows "Letter test, detector", "not calls" and "rules" live in an XData block, so the real-tree scan does not flag the test's own source. The real-tree check scans every class whose name starts `OcuRush.` and lists each finding as class:method and reason.
- `src/OcuRush/Test/Kit.cls` -- DW-26. Rewrite `TestPartialStateInsideATransaction` as `TestPartialStateStopsTheLoadStep`. It calls `Installer.LoadKitFrom("partial", "SC_Data.Carrier holds 2 rows; the kit has 3")` on the loaded kit. It asserts the error names `SC_Data.Carrier`, and that `Gateway.KitTableCounts` gives the same counts before and after. It runs no SQL and no transaction. `TestClassify` keeps covering the classification.
- `ci/install-test.sh`:
  - Add `Service user: ocurushsvc ready` to the required build-log lines.
  - Before `rm -f "$LOG"`, pipe `$LOG` into the container (`exec -T iris sh -c 'cat > /tmp/ocurush-build.log'`) and fail if `##class(OcuRush.Test.ServiceUser).LogHoldsPassword("/tmp/ocurush-build.log")` prints `1`.
  - Add `Service user` to the second run's printed prefixes and require `Service user: ocurushsvc ready` there. After the second run (which rotates the password), check `$second` the same way through `/tmp/ocurush-second.log`.
  - Only `0` or `1` is ever printed.
- `docs/handoff/platform-facts.md` -- replace line 14: a fresh image answers 401 to the shipped accounts until their forced password change is cleared, and a new user with no forced change and the product API roles is answered at once (measured, Story 1.3). Add one bullet with the AD-13 measurement: which mechanism let the unauthenticated `OcuRushPlayer` application read the credential for one read, the resource the read needed, and the stack and date.
- `src/OcuRush/Test/Kit.cls`, `ServiceUser.cls`, `Gateway.cls` and `Boundary.cls` -- every test creates and removes what it asserts on. Rows written by `Rest` are deleted, the probe application is deleted, and the password is rotated only through `StepServiceUser`.

**Acceptance Criteria:**
- Given a clean scratch tree, when the README's command builds the image, then the build log shows `Service user: ocurushsvc ready` and does not contain the password, `ocurushsvc` has the stated flags and exactly the three roles, the credential `OcuRushService` holds its user name, and no shipped account changed. A second install run succeeds, its output does not contain the new password, and `Rest` still signs in.
- Integration AC: given the built stack, when `Gateway.Rest("GET", "/api/SC/scmodel/v1/objects", , .r, ctx)` runs, then it signs in as `ocurushsvc` from the credential, returns the parsed array, and writes exactly one call-log row with the method, the path, 200, the milliseconds and the context's run, day and event uid. The consumers are `Installer.StepServiceUser` (the Docker build) and `OcuRush.Test.Gateway` on a real instance.
- Given a non-2xx reply, when `Rest` returns, then its status holds the product's message once, with no `ERROR #`, and names the method, the path and the HTTP status.
- Given the compiled `OcuRush.*` classes, when `OcuRush.Test.Boundary` runs, then it passes on the real tree. It fails, naming the class and method, when (a mutation) a gateway method loses its letter; when an in-process `SC.*`, `Ens*` or `Security.*` call, `SC_Data` SQL or `^Ens` reference appears in any class outside `OcuRush.Product.*`, `OcuRush.Test.*` included; when a test-support method carries a letter other than (h) or (i); or when a class outside `OcuRush.Test.*` calls a test-support method.
- DW-26: given the tree after this story, when the real-tree check runs, then no `OcuRush.Test.*` class queries or changes `SC_Data` or calls the product, `Ens*` or `Security.*` except through gateway methods, and `TestPartialStateStopsTheLoadStep` passes.
- AD-13 credential condition: given a throwaway stack and a web application set up exactly like `/ocurush/api`, when an unauthenticated request runs the gateway's credential read, then the read succeeds. The process held `OcuRushPlayer` and not `OcuRushCredentialRead` before the read, and its roles after the read equal those before. It cannot read `%Ens_Credentials` afterwards, and `OcuRushPlayer` still holds exactly `PLAYERRESOURCES`. If no mechanism makes this pass, the implement stage stops with `## Clarification Needed` (owner-only) and widens no role.

## Spec Change Log

- 2026-12-03: plan halted on three spine questions; Q2 and Q3 ruled unattended, Q1 stopped for the owner (U-2).
- 2026-12-03: owner answered U-2 (letter (i) widened, with the credential condition), kept U-3, and ruled test-support methods under (h)/(i) (U-7). Spine amended; status reset to draft for a re-plan.
- 2026-12-03: re-planned on the owner's answers and the current tree (1.4, 1.5 and 1.7 done). The credential read is (i) with per-read elevation, measured under `OcuRushPlayer`. Test-support methods are marked and checked by the letter test, with no test-package exemption. DW-26 is reworked through an installer seam, not SQL. The custom objects are Story 1.6, not 1.4. `CallCaptured` is no longer moved, because `ScratchCase.CallText` already serves. The spine AC was dropped, because the spine already carries the answers.

- 2026-12-03: implement pass 1 halted (intent gap): credential passwords live in `scsecondary`, so the elevation role needs `%DB_SCSECONDARY:R`, not `%Ens_Credentials:R`. Ruled by the lead (veto U-9); reset to ready-for-dev.

## Review Triage Log

## Design Notes

**Governing decisions:** AD-1 (one gateway, documented REST first, the lettered exceptions, letter (i) for the credential read, test-support methods under (h)/(i), no test-package exemption, the letter test); AD-13 (`ocurushsvc`, the random password, no forced change, only the API roles, the credential, no shipped account changed, the credential condition on `OcuRushPlayer`); AD-15 (the service-user step comes first); AD-5 (call-log entries carry the run); AD-8 (the gateway logs every call with run, day and event uid); AD-12 (throwaway stacks); AD-17 (install time); AD-19 (`$ZHorolog` for call timings, `$ZTimeStamp` for the `At` provenance time); the Design Paradigm arrow `Product -->|call log only| Store`. Conventions: Class names, Output, Public text. Structural Seed: `Store/CallLog`, `Product/Gateway`.

**Questions 1 to 3, as settled (the intent block cites them):**
- Q1: the credential read is letter (i).
- Q2: the gateway writes `OcuRush.Store.CallLog`, and nothing else in Store.
- Q3: `OcuRush.Test.*` gets no exemption. The letter test scans every `OcuRush.*` class.

**Lead ruling after implement pass 1 (2026-12-03, unattended, veto window — inbox U-9):** the measurement above settles mechanism A: `OcuRushCredentialRead` holds exactly `%DB_SCSECONDARY:R` (and no `%Ens_Credentials`), granted only through the privileged routine application with `New $ROLES` for the one read, and `ServiceCredential` reads through `Ens.Config.Credentials` `%OpenId(id).Password` (never `GetValue`, which goes through SQL). This is the owner's U-2 condition option 1 as written ("it gains that access for that one read only"): `OcuRushPlayer` still holds no credential-store or `%DB_SCSECONDARY` access, and the measurement test must also assert that `OcuRushPlayer`'s resources are unchanged and that `%DB_SCSECONDARY` is not readable after the method returns. Wherever this spec still says `%Ens_Credentials` for the elevation role, the probe's `canReadAfter`, or the AD-13 AC, read `%DB_SCSECONDARY`; `%Ens_Credentials` remains a resource `OcuRushPlayer` must never hold. Record the measured fact in `docs/handoff/platform-facts.md`. No AD Rule changes. Rejected: mechanism B (needs Epic 2's production hosts); keeping the password outside the credential store (contradicts AD-13).

**Owner decisions (2026-12-03, inbox U-2, U-3, U-7; in the spine: AD-1, AD-13, Design Paradigm):**
- U-2 (Q1): letter (i) covers the service user's credential, stored at install and read by the gateway to sign in. Owner's condition (AD-13): `OcuRushPlayer` never holds `%Ens_Credentials` or any other credential-store access. A read while serving a player request gains that access for that one read only, through a privileged routine application with `$SYSTEM.Security.AddRoles` or a business operation's Credentials setting. The build measures which works, on a throwaway stack under the real `OcuRushPlayer` application, and records it. If neither works, it escalates (owner-only) and never widens the role.
- U-7 (Q3 / DW-26): letters (h) and (i) also cover gateway methods used only to set up or check a test, called only from `OcuRush.Test.*`. The letter test checks that no non-test class calls them. Other test-time product access goes through a lettered gateway method or a test double.
- U-3 (Q2): kept. The Design Paradigm has `Product -->|call log only| Store`.

**The credential read under the player (AD-13), as planned:**
- Mechanism A, the privileged routine application, is built and measured. The private `ServiceCredential` is the only reader. `New $ROLES` limits the added role to that call. The application lists only the gateway's routine, and its role holds only the credential-store read. A probe web application set up by the same `EnsureWebApplication` as `/ocurush/api` measures it on the unit stack.
- Why A and not B: B (a production operation with a Credentials setting) would route every player-path REST call through the production and needs Epic 2's `OcuRush Entry`. A keeps `Rest` one method.
- If A cannot be made to pass the AD-13 AC on the stack, the implement stage records what it measured and stops with `## Clarification Needed`, naming B and its cost. It does not build B in this story (smaller is better, and it is the owner's call). It never widens `OcuRushPlayer`.
- If the read needs more than read permission on the credential store's resource (for example a database resource), that is also a stop for the owner.

**AD-13 measurement, implement stage (2026-12-03, throwaway stack `ocr-1-3-dev`, removed afterwards; mechanism A cannot pass as planned):**
- The credential's password is not kept under the `%Ens_Credentials` resource. `Ens.Config.Credentials` opens its password through `%SYS.Ensemble.SecondaryGet`, which reads the global `^Ens.SecondaryData.Password(<id>)`. In `SC`, that global maps to its own database, `/durable/iris/mgr/sc/data/scsecondary/`, whose resource is `%DB_SCSECONDARY`. The class comment of `SecondaryGet` says the same: the user needs read access to that database. `%DB_SC` does not cover it.
- Measured under an unauthenticated probe application (dispatch class loaded only on the stack) with three role sets, each reading the same stored credential: (1) `OcuRushPlayer` only (`%DB_SC:R`): `$System.Security.Check("%Ens_Credentials","READ")` 0, `Ens.Config.Credentials` `%OpenId(id).Password` empty, a direct read of the global `<PROTECT>`. (2) `OcuRushPlayer` plus a role holding only `%Ens_Credentials:R` (the planned `OcuRushCredentialRead`): `Check` 1, but `%OpenId(id).Password` still empty and the direct read still `<PROTECT>`. (3) `OcuRushPlayer` plus a role holding only `%DB_SCSECONDARY:R`: `%OpenId(id).Password` returns the 11-character password and the direct read works.
- `Ens.Config.Credentials.GetValue(id, "Password")` returned its `<N/A ...>` text even in case (3): it reads through SQL on `Ens_Config.Credentials`, which the player roles do not allow. `%OpenId(id).Password` is the form that works with the database read.
- So the planned `OcuRushCredentialRead` role (`%Ens_Credentials:R`) gives the unauthenticated player no ability to read the password, and the read needs the database resource `%DB_SCSECONDARY:R`. That is the case the spec lists as an owner stop ("more than read permission on the credential store's resource, for example a database resource"). The implement stage built nothing past the measurement, granted no role on the dev slot or a stack beyond the probe's, and did not widen `OcuRushPlayer`.

**Reconciling the intent block with the current tree:** the intent's "Not in this story: `OcuRushPlayer`, the web applications, ... custom objects (1.4)" predates the 1.4 split. 1.4 delivered `OcuRushPlayer` and both applications, and the custom objects are now Story 1.6. This story changes neither the role, its resources nor either application. The probe application is a test fixture, removed after its test, on throwaway stacks only.

**Decided in-stage:**
- The test-support marker is the text `<b>test support</b>` in the doc comment, already used by the `Drift*` methods. The letter test keys on it.
- The probe application is named `/ocurush-test-probe` and deleted only through `DeleteTestApplication`, which refuses any other prefix. `PlayerProbe` lives in `OcuRush.Test` and calls only the test-support `CredentialReadProbe`.
- The elevation role and application are both named `OcuRushCredentialRead`, and `EnsureServiceUser` makes them. They are part of the owner's mechanism A. They add no access to `OcuRushPlayer` or `ocurushsvc`.
- DW-26 uses a seam (`Installer.LoadKitFrom(state, detail)`) with a made-up `partial` state, not an (e) write. (e) is the day's world writes and is tied to the reset registry (AD-5), which does not exist yet. Coverage holds: `TestClassify` pins the classification, and unchanged counts show that the partial branch loads nothing.
- `GatewayDouble` gains `PORT = 1` (the intent's transport row names it). Its cube tests never call `Rest`.
- The detector flags `^Ens` and `^SC.` global references (`ProductionStartedAt` reads `^Ens.Configuration` and is lettered), and `iris.cls(...)` in Python methods.
- The gateway does not depend on Engine. Run, day and event uid come from `context` and are empty until Epic 2's callers pass them. `CallLog` keeps every row; reset (Epic 2) clears it.
- Base URL `http://127.0.0.1:52773` (the in-container port is fixed by the image) and a 30 s timeout (`completeissueworkflow` takes about 5 s).

**Roles and password (within AD-13):** the roles are `SC_SC_API_Analytics` (scbi KPIs, workflow completion, scsam), `SC_SC_API_CRUD` (scdata: issues and custom-object records) and `SC_SC_API_Datamodel_Admin` (scmodel: 1.6's custom objects). Not granted: `%All`, any `%EnsRole_*`, the Developer/Data_Architect/InterOp_Dev roles. The password is 24 random bytes, Base64-encoded with `+/=` mapped to letters (32 characters). It is rotated on every install run and stored only as `OcuRushService` (overwrite on).

**Ledger inbox (Rule 17):** DW-26 is addressed by the `Test/Kit.cls` task, the DW-26 AC and the matrix row "Letter test, real tree (DW-26)". Not declined.

**Integration ACs:** in this story, the Docker build calls `Installer.StepServiceUser` → `Gateway.EnsureServiceUser`. `OcuRush.Test.Gateway` signs in from the credential and gets 200 on a real stack, and `PlayerProbe` exercises the read under `OcuRushPlayer`. The first downstream consumer is Story 1.6.

**Consumed-by:**
- 1.6: custom objects through `POST /api/SC/scmodel/v1/...` via `Rest` as `ocurushsvc`. Whether `Rest` answers during `docker build` is not measured (inference); 1.6 measures it.
- Epic 2: 2.2 (`ActivateSeason`); 2.3 (reset clears `CallLog`, and the run number goes into `context`); 2.4 (KPI issues: the first `Rest` call on a player request, relying on this story's measured elevation); 2.6 (`completeissueworkflow`).
- On a player request, `CallLog.Record` needs write access to the SC database, and `OcuRushPlayer` holds `%DB_SC:R` (inference: the write fails under the player until Epic 2 widens `PLAYERRESOURCES`, never with credential access).
- Epic 3: KPI definitions. Epic 7: "what is real here" reads `CallLog` (AD-8).

**Consumes:** 1.2's `Gateway`, `Installer`, `ScratchCase`, `ci/unit-test.sh`, `ci/install-test.sh`, `ci/stack.sh`; 1.4's `EnsureWebApplication`, `PLAYERROLE`/`PLAYERRESOURCES`, `RoleResources`, the `Api.Game` pattern; 1.7's test-support methods.

**Extend, don't copy (Rule 2):**
- `Rest`, `EnsureServiceUser` and the test-support reads go in the existing `Gateway`. `EnsureServiceUser` reuses the `%SYS` pattern and extends `ModifyInSys` with a `user` kind.
- `StepServiceUser` follows `StepEnableBI` and reuses `StepError`.
- `PlayerProbe` follows `Api.Game`. The probe application is made by `EnsureWebApplication`, not a copy.
- `GatewayDouble` is extended. Device-silence checks reuse `ScratchCase.CallText`. The install-test checks extend `ci/install-test.sh`'s `session()`.

## Verification

**Commands:**
- `bash ci/stack.sh up 1-3 dev` (loop, `timeout: 600000`) -- a stack of the current tree. After a code change, `bash ci/stack.sh down ocr-1-3-dev` (loop), then up again.
- One class per call (loop, `timeout: 600000`), for each of `OcuRush.Test.Gateway`, `OcuRush.Test.ServiceUser`, `OcuRush.Test.Boundary`, `OcuRush.Test.Kit`, `OcuRush.Test.WebApps`, `OcuRush.Test.Production` and `OcuRush.Test.CubeBuild`: `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-1-3-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)[A-Za-z0-9.]+ (passed|failed)$'` -- expected: every line `passed`.
- Hermeticity (once, on a fresh `ocr-1-3-dev`): run the four added or changed classes in order (Gateway, ServiceUser, Boundary, Kit), then rebuild the stack and run them in reverse, one class per call -- expected: every line `passed` both times.
- `bash ci/stack.sh down ocr-1-3-dev` (once) before the gate.
- `bash tests/ci/repo.test.sh` (loop) -- expected: exit 0.
- `OCR_STORY_KEY=1-3 bash ci/gate.sh shell`, then `OCR_STORY_KEY=1-3 bash ci/gate.sh unit`, then `OCR_STORY_KEY=1-3 bash ci/gate.sh install` (once, each its own call, `timeout: 600000`) -- expected: each prints `PASS <suite>`; for unit, the total equals the declared `Test*` count; for install, the `Service user` line is present, both leak checks print 0, and `elapsed=` is at most 360.
- Planned mutations (Rule 19; the implement stage records each result as a `mutation:` line):
  - AC 1: `SERVICEROLES` gains `SC_SC_Developer` → the `Test.ServiceUser` roles test goes red. `StepServiceUser` writes the password → the `Test.ServiceUser` secret test and the install-test leak check go red.
  - AC 2: `Rest` skips `CallLog.Record` → the `Test.Gateway` happy path goes red.
  - AC 3: `ProductMessage` returns its input → the prefixed-message test goes red.
  - AC 4: `(c)` removed from `LoadKit`'s doc comment → the `Test.Boundary` real-tree check goes red. `Installer.StepProduction` calls `Gateway.HostJobs` → red.
  - DW-26: the old `&sql` on `SC_Data.Carrier` put back into `Test.Kit` → the real-tree check goes red.
  - AD-13: `ServiceCredential` without `AddRoles` → the probe test goes red (`read` false). Without `New $ROLES` → the probe test goes red (`rolesAfter` holds `OcuRushCredentialRead`).

**Shared surfaces:** `Installer.STEPS` and the install progress lines that `ci/install-test.sh` greps; `GatewayDouble` (gains `PORT`; `Test.CubeBuild` uses it); `Test.Kit` (one test rewritten); the `OcuRush.Test.*` declared `Test*` count; the instance's users, roles, applications and credentials in every built image (new: `ocurushsvc`, `OcuRushCredentialRead` role and application, `OcuRushService`); the gateway's method list and doc comments, which `Test.Boundary` reads; the `OcuRush_Store.CallLog` table; the credential's password (rotated by each `StepServiceUser` run). Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- After the stage, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-1-3-*`, and the pinned base image is present.

## Auto Run Result

Status: blocked
Blocking condition: intent gap: AD-13 credential condition cannot pass with the planned role. The service credential's password is stored in the database `scsecondary` (resource `%DB_SCSECONDARY`), not under `%Ens_Credentials`, so `OcuRushCredentialRead` holding `%Ens_Credentials:R` gives the unauthenticated player no ability to read it (measured, see Design Notes "AD-13 measurement, implement stage"). The read needs `%DB_SCSECONDARY:R` (a new grant, owner-only), or mechanism B (a production operation with a Credentials setting; needs Epic 2's `OcuRush Entry`), or another way to keep the password out of the credential store. Nothing was implemented; `OcuRushPlayer` was not widened.

Owner decision needed (recommended amendment): option (a), grant `OcuRushCredentialRead` the single database resource `%DB_SCSECONDARY:R` (the credential database only), keep the privileged routine application plus `New $ROLES` elevation for the one read, and read through `%OpenId(id).Password` (`GetValue` goes through SQL and fails under the player roles). `OcuRushPlayer` still never holds it, so the AD-13 condition stands; AD-13's wording of the read permission and the spec's role description are amended to name `%DB_SCSECONDARY:R`.
