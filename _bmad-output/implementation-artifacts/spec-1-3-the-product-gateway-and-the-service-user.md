---
title: 'Story 1.3: The product gateway and the service user'
type: 'feature'
created: '2026-12-03'
status: 'done'
baseline_revision: '68e399fa7f1bbdc876df0d47ad7777e1324e24f8'
baseline_commit: '68e399fa7f1bbdc876df0d47ad7777e1324e24f8'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/.claude/rules/iris-mcp-objectscript-pre-write.md'
warnings: [oversized]
deferred:
  - summary: >-
      `Gateway.Rest` called from an `OcuRushPlayer` request writes `OcuRush.Store.CallLog`, which needs write access that `PLAYERRESOURCES` (`%DB_SC:R`) does not give.
    evidence: |-
      Not measured: the credential read is measured under the player (AD-13), but no test runs `Rest` under that role. The spec's Consumed-by notes the same inference for Epic 2.4. Settle it by calling `Rest` through a probe application set up like `/ocurush/api`; if the log write fails, the story that adds the first player-path `Rest` call must widen `PLAYERRESOURCES` (an owner decision, AD-13) or move the log write behind the privileged routine application.
    location: >-
      src/OcuRush/Product/Gateway.cls (Rest, CallLog.Record)
    severity: medium (unverified)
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

### Review Findings

Code review 2026-12-03 (first review of this story; layers blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor, plus the reviewer's own Rule 2 and AD checks). Each line: severity; fix-risk; footprint; source.

Outcome: 1 decision (resolved to an escalated defer), 19 patches applied and verified (mutation lines under `## Verification`, "Code review"), 1 defer, 17 rejected. The patches without a test of their own are `CredentialRoutine` naming the gateway, `CredentialResource` replacing the literal, the `ServiceCredential` doc line and `FollowRedirect = 0` (no product route answers 3xx); the Rule 2 refactor (`EnsureRoleInSys`, `EnsureApplicationInSys`, `RoleDiffers`) is covered by the existing drift-and-repair tests of `Test.WebApps` and `Test.ServiceUser`.

- [x] [Review][Decision] The built image holds the service password in the credential database — `StepServiceUser` runs in `docker build` (AD-15, install at build), and `Ens.Config.Credentials` keeps the password in `^Ens.SecondaryData.Password` in `scsecondary`, a file in the image layer; the intent's Never list says "no password in ... the image layers' files", and the earlier triage row dismissed it on a misquote. Resolved: defer as `escalated owner=burndown`, ledger DW-40 (MED; fix-risk high: rotating at container start changes the install-at-build model; owner chooses between reading "files" as authored files, as AD-13's "never written to a file" is read, and a container-start rotation). Source: acceptance-auditor.
- [x] [Review][Patch] HIGH (AD-1): the test-support method `WorkflowRoleExists` is called by `ci/install-test.sh`, not only by `OcuRush.Test.*` [ci/install-test.sh:264] — high; fix-risk low (route through an `OcuRush.Test.Production` class method, as `LogHoldsPassword` already is); in-story; acceptance-auditor.
- [x] [Review][Patch] Rule 2: `EnsureCredentialAccess` repeats `EnsurePlayerRole`'s role repair and `EnsureWebApplication`'s create-or-compare application repair with no stated reason [src/OcuRush/Product/Gateway.cls:665] — med; fix-risk med (shared security setup; each path has a drift-and-repair test); in-story; reviewer.
- [x] [Review][Patch] The refusal test cannot tell a refused call from a sent call whose row failed, and the 2000-character rule is never the reason (the fixture is spaces) [src/OcuRush/Test/Gateway.cls:150] — med; fix-risk low; in-story; verification-gap+blind-hunter.
- [x] [Review][Patch] `Rest`'s call-log failure branches (row fails after an OK answer; row fails after a failed call) have no test, so losing the error makes an unlogged call report success [src/OcuRush/Product/Gateway.cls:838] — med; fix-risk low (a `CALLLOG` parameter like `CUBETASK`, a double); in-story; verification-gap.
- [x] [Review][Patch] The leak scans of the OcuRush globals and the call log have no positive control (a walk that reads nothing says 0), and they are typed `%Boolean` while returning -1/0/1 [src/OcuRush/Test/ServiceUser.cls:144] — med; fix-risk low; in-story; verification-gap+blind-hunter.
- [x] [Review][Patch] The letter test's detector misses forms that reach the product: a class query run by name (`%ResultSet` `%New("Ens.Job:Enumerate")`, which the tree already uses, and `%PrepareClassQuery`), SQL text in `%ExecDirectNoPriv`, `.Prepare` and `$SYSTEM.SQL.Execute`, extended global references, and Python `iris.sql.exec` and `iris.gref` [src/OcuRush/Test/Boundary.cls:170] — med; fix-risk low; in-story; blind-hunter+edge-case-hunter.
- [x] [Review][Patch] The dot-segment guard lets `/api/SC/..?x` and `/api/SC/..%2fx` through [src/OcuRush/Product/Gateway.cls:859] — low; fix-risk low; in-story; acceptance-auditor+blind-hunter+edge-case-hunter.
- [x] [Review][Patch] `CredentialRoutine` names `$CLASSNAME()`, so `EnsureServiceUser` called through a subclass would list the subclass in the privileged application [src/OcuRush/Product/Gateway.cls:718] — low; fix-risk low; in-story; acceptance-auditor+edge-case-hunter.
- [x] [Review][Patch] `ServiceCredential`'s doc says it is the only place the credential is read; `ServiceUserState` opens the credential for its user name (the password is read only in `ServiceCredential`) [src/OcuRush/Product/Gateway.cls:748] — low; fix-risk low; in-story; acceptance-auditor+blind-hunter.
- [x] [Review][Patch] Nothing checks that `ServiceCredential` is the only method that calls `AddRoles`, which AD-13's "that one read only" relies on [src/OcuRush/Test/Boundary.cls] — low; fix-risk low; in-story; blind-hunter.
- [x] [Review][Patch] `ServiceCredential` and `CredentialReadProbe` check the literal `%DB_SCSECONDARY` while the role is built from `CREDENTIALRESOURCES` [src/OcuRush/Product/Gateway.cls:759] — low; fix-risk low; in-story; blind-hunter.
- [x] [Review][Patch] `Rest` on an unreadable credential (error, nothing sent, no row) is untested [src/OcuRush/Test/Gateway.cls] — low; fix-risk low; in-story; blind-hunter.
- [x] [Review][Patch] `DeleteTestApplication`'s refusal of other names is untested [src/OcuRush/Product/Gateway.cls:1086] — low; fix-risk low; in-story; verification-gap.
- [x] [Review][Patch] `AccountFingerprint` answers "absent" when an existing account cannot be read, which the shipped-account test accepts [src/OcuRush/Product/Gateway.cls:972] — low; fix-risk low; in-story; verification-gap+blind-hunter.
- [x] [Review][Patch] The two drift tests have no teardown, and the mutation line credits `TestTheCredentialRoleHoldsOnlyTheCredentialStoreRead` with a red that came from the drift test's leftovers [src/OcuRush/Test/ServiceUser.cls:29] — low; fix-risk low; in-story; verification-gap.
- [x] [Review][Patch] The `Create` branches of the service user, role and application have no observed mutation [src/OcuRush/Product/Gateway.cls:730] — low; fix-risk low (evidence only); in-story; verification-gap.
- [x] [Review][Patch] `FollowRedirect` keeps its GET default, so a 3xx answer would send a second, unlogged request elsewhere [src/OcuRush/Product/Gateway.cls:801] — low; fix-risk low; in-story; edge-case-hunter.
- [x] [Review][Patch] The letter test scans a method of a class whose `Language` is python as ObjectScript, since the method's own `Language` is empty [src/OcuRush/Test/Boundary.cls:320] — low; fix-risk low; in-story; edge-case-hunter.
- [x] [Review][Patch] The test-support caller check misses a call without parentheses (`Do ..RestartProduction`) [src/OcuRush/Test/Boundary.cls:249] — low; fix-risk low; in-story; edge-case-hunter.
- [x] [Review][Defer] `Rest` has never run inside a web request: besides the `CallLog` write, its device capture (`CaptureStart`/`CaptureStop`) under `%CSP.REST`'s redirected output is unmeasured [src/OcuRush/Product/Gateway.cls:1106] — deferred: maybe-false, medium if true; settled by a probe route that calls `Rest` under the player application (Story 2.4); occurrence appended to DW-39. Source: blind-hunter.

Rejected (verdict and reason):
- false — `Rest` sends a body as `text/html` because `EntityBody` is replaced after `ContentType` is set: measured on the slot, assigning a `%Stream.TmpCharacter` to `EntityBody` copies into the existing `%Library.GlobalBinaryStream`, the type stays `application/json; charset=UTF-8`, and a character above 255 is kept for the UTF-8 send.
- false — `DriftServiceUser` gives `ocurushsvc` a role carrying `%EnsRole_Administrator`: it runs only from `OcuRush.Test.ServiceUser` (the letter test enforces it) on throwaway stacks (AD-12), and the step repairs it in the same test; the Never list governs the installed state.
- false — the cycle log's self-reported slot protocol violation: not a defect of the change, and no gate evidence came from it.
- low — "no shipped account changed" after the clean build is checked only for `UnknownUser`: the step touches no account but `ocurushsvc`, and a pre-install baseline needs a second container (rejected before, unchanged).
- low — AD-8 "logs every call", but only `Rest` writes a row: this story's in-process calls run at install and in tests; the first play-time in-process exception (Epic 2) decides it.
- low — stale spec text (the AD-13 AC's `%Ens_Credentials`, `ErrorText` private, unit total 72, status): the fix edits the spec under review; the U-9 note and the review-patch notes already supersede it.
- low — the second-run leak check in `ci/install-test.sh` was never seen red: `TestThePasswordIsNeverShown` covers a leak on the existing-user path.
- low — `StepLoadKit`'s detail passthrough is untested: two lines; a partial state needs an `SC_Data` write (rejected before, unchanged).
- low — no negative test that an unlisted routine cannot gain the role: that is the platform's privileged-application contract; the fix adds a probe route.
- low — the 40-character carry in `LogHoldsPassword` depends on the 32-character password: the length is fixed in `EnsureServiceUser`; linking them adds a parameter.
- low — `ProductMessage` keeps `ERROR <Ens>...:` prefixes: the AC names `ERROR #`; such a prefix still appears once.
- low — `run` given as JSON true or "007", or an object `eventUid`: caller misuse by our own code; the fix adds branches.
- low — a `CallLog` row rolled back with a caller's transaction: no caller runs `Rest` in a transaction; it becomes real when one does.
- low — an existing `ocurushsvc` with a changed expiration, escalation roles or two-factor setting: only the installer makes the user; the fix adds branches.
- low — `Rest` racing the password rotation: the rotation runs only at install, with no concurrent `Rest`.
- low — `LogHoldsPassword` could loop on a file that opens but cannot be read: `ci/install-test.sh` writes the file it reads as the same user.
- low — the letter test does not read `InitialExpression`, `COSEXPRESSION` parameters or XData BPL/DTL: no OcuRush class has such code yet; the fix adds branches.

## Spec Change Log

- 2026-12-03: plan halted on three spine questions; Q2 and Q3 ruled unattended, Q1 stopped for the owner (U-2).
- 2026-12-03: owner answered U-2 (letter (i) widened, with the credential condition), kept U-3, and ruled test-support methods under (h)/(i) (U-7). Spine amended; status reset to draft for a re-plan.
- 2026-12-03: re-planned on the owner's answers and the current tree (1.4, 1.5 and 1.7 done). The credential read is (i) with per-read elevation, measured under `OcuRushPlayer`. Test-support methods are marked and checked by the letter test, with no test-package exemption. DW-26 is reworked through an installer seam, not SQL. The custom objects are Story 1.6, not 1.4. `CallCaptured` is no longer moved, because `ScratchCase.CallText` already serves. The spine AC was dropped, because the spine already carries the answers.

- 2026-12-03: implement pass 1 halted (intent gap): credential passwords live in `scsecondary`, so the elevation role needs `%DB_SCSECONDARY:R`, not `%Ens_Credentials:R`. Ruled by the lead (veto U-9); reset to ready-for-dev.

## Review Triage Log

### 2026-12-03 — Review pass
- verdicts: 51 findings — high 0, medium 18, low 27, false 6, maybe-false 0
- findings:
  - `[medium]` `[patch]` Blind: `LogHoldsPassword`/`SecretIn` return 0 when nothing was searched — `SecretIn` now gives -1 when the credential cannot be read and `LogHoldsPassword` gives -1 for a missing or empty file; `holds_password` in `ci/install-test.sh` already fails on anything but 0 or 1; `TestTheSearchCanFindAndCanRefuse` and `Gateway.SearchControl` are the control
  - `[low]` `[patch]` Blind: 500000-character blocks miss a password split across a boundary — `LogHoldsPassword` carries the last 40 characters into the next block
  - `[low]` `[reject]` Blind: password rotated before `SetCredential`, so a failure between them leaves the two stores apart — the step returns the error and the install stops; a re-run sets both again; no running game reaches that state; the fix (rollback) is more than a direct correction
  - `[false]` `[reject]` Blind: every run rotates the password — spec-stated (`Always`: the step rotates the password each time, and the second run signs in); `TestStepRunsTwiceAndTheUserStillSignsIn` now compares digests
  - `[medium]` `[patch]` Blind: `RESTPREFIX` guard bypassed by `..`, a tab, `#` or `%2e` — verified: `GET /api/SC/../../csp/sys/x` was sent. New private `Gateway.Refusal` rejects them; `TestRestRefusesPathsOutsideTheProductApi` covers each
  - `[medium]` `[patch]` Blind: a failed call-log write turns a completed call into an error — inputs the log cannot store (path over 2000, uid over 200, non-whole run or day) are refused before sending, so the write fails only on a storage fault; that residual stays loud (AD-8: no unlogged product call)
  - `[low]` `[reject]` Blind: `CallLog` has no index and no retention — no query reads it yet; retention is Epic 2 (reset), stated in the intent's Never list; `reopen_if` a story queries by run or event
  - `[low]` `[reject]` Blind: `ScratchCase` cleanup deletes every row above the mark — spec-stated (rows without context are found by ID above the highest ID taken before the call); runs only on throwaway stacks with no other writer
  - `[medium]` `[patch]` Blind: test helpers hide errors so the shipped-account check can pass vacuously — `TestNoShippedAccountChanges` asserts no fingerprint is `unreadable`, before and after
  - `[medium]` `[patch]` Blind: repair paths of `EnsureServiceUser` untested — new test-support `DriftServiceUser`, `DriftCredentialAccess`, `CredentialAccessState` and tests `TestStepRepairsADriftedServiceUser`, `TestStepRepairsDriftedCredentialAccess`
  - `[low]` `[patch]` Blind: detector blind spots (queries, triggers, compute code; SC_Core SQL; single-quote state; loose thresholds) — class queries, triggers and SQL compute code are scanned (`OtherMembers`); the rest is low, unlikely to meet in daily use, and the fix adds branches: rejected
  - `[low]` `[reject]` Blind: `StepLoadKit` to `LoadKitFrom` wiring has no test — the seam is the spec's; `TestClassify` pins the classification and `StepLoadKit` is two lines
  - `[medium]` `[patch]` Edge: path guard bypass (same root cause as Blind path finding) — see the Blind path row
  - `[medium]` `[patch]` Edge: request sent, log row fails validation, caller sees an error and may retry — see the Blind log-write row
  - `[low]` `[patch]` Edge: a failed call whose log write also fails is silent — the failure text of the log write is appended to the call's error
  - `[low]` `[patch]` Edge: a string body is dropped and a wrong object type throws outside the Try — `Refusal` refuses a body or context of the wrong type before sending; `TestRestRefusesPathsOutsideTheProductApi` covers both
  - `[medium]` `[defer]` Edge: `Rest` under the player's `%DB_SC:R` cannot write `CallLog` — the spec already carries this as an inference for Epic 2.4; no consumer in this story calls `Rest` from a player request; recorded in `deferred:` for the harvest (unverified)
  - `[low]` `[reject]` Edge: password and credential out of step after a failed `SetCredential` — same as the Blind ordering row
  - `[medium]` `[patch]` Edge: `SecretIn` returns 0 when it searched nothing — same as the first Blind row
  - `[medium]` `[patch]` Edge: `LogHoldsPassword` returns 0 for a missing file or unreadable credential — same as the first Blind row
  - `[low]` `[patch]` Edge: password straddling a block boundary — same as the Blind chunk row
  - `[low]` `[reject]` Edge: cleanup deletes rows made by other writers — same as the Blind `ScratchCase` row
  - `[low]` `[patch]` Edge: Boundary does not scan queries, triggers, compute code — same as the Blind detector row
  - `[low]` `[reject]` Edge: `;` or `//` inside a single-quoted SQL literal truncates the scan — a missed detection needs an SC_Data reference after such a literal on the same line; unlikely; the fix tracks quote state in two scanners
  - `[low]` `[reject]` Edge: test-support caller check is name based — it errs on the safe side (false findings, never a miss for the cited names); `reopen_if` a false finding appears
  - `[low]` `[reject]` Edge: no fallback when the product's error JSON has no `Message` — the empty-body case is the matrix row and yields plain words; no product route is known to answer another key
  - `[medium]` `[patch]` Gap: `ErrorText` prefix cleanup not pinned where the status is built — `ErrorText` is public (no product call) and `TestErrorTextHoldsAPrefixedMessageOnce` runs it on a prefixed reply
  - `[medium]` `[patch]` Gap: request body and non-GET methods untested — `TestRestSendsTheBodyAsJson` (a POST with a body gets the product's 404 message; with none, 415)
  - `[medium]` `[patch]` Gap: drift repair of the service user untested — see the Blind drift row
  - `[medium]` `[patch]` Gap: elevation role and application properties pinned only by what works — `CheckCredentialAccess` asserts resources, no granted role, type 4, enabled, no resource, `MatchRoles` and the one routine entry; repair is tested
  - `[medium]` `[patch]` Gap: DW-26 test cannot tell the partial branch from the unreadable branch — `TestPartialStateStopsTheLoadStep` asserts `partly loaded` and not `Cannot read`
  - `[medium]` `[patch]` Gap: the letter test scans only method bodies — same as the Blind detector row
  - `[medium]` `[patch]` Gap: shipped-account check can pass without reading anything — same as the Blind helpers row; a pre-install baseline in the install test is `low` and rejected: the image build is the only install, and the existing `UnknownUser` check covers the fresh image
  - `[medium]` `[patch]` Gap: leak checks return 0 on a read failure, with no positive control — same as the first Blind row
  - `[low]` `[patch]` Gap: pinning tests without a `mutation:` line — lines written for every added or changed pinning test (see `## Verification`)
  - `[low]` `[reject]` Gap: `OcuRush.Test.ServiceUser` has no guard for a missing install — it fails loudly through its first assertion; a guard adds nothing
  - `[low]` `[reject]` Gap: `ScratchCase` deletes foreign rows — same as the Blind `ScratchCase` row
  - `[low]` `[reject]` Gap: probe request has no readiness wait — measured green forward and in reverse on fresh stacks; the application exists once `EnsureWebApplication` returns
  - `[low]` `[patch]` Gap: no record of the reverse-order hermeticity run — recorded under `## Verification` after the final run
  - `[low]` `[patch]` Gap (other): block-boundary miss in `LogHoldsPassword` — same as the Blind chunk row
  - `[low]` `[reject]` Gap (other): `StripComments` and single-quoted SQL — same as the Edge quote row
  - `[low]` `[reject]` Intent: boundary scan reads the compiled dictionary, with fixtures for the mutations — spec-stated (every class compiled on the stack; fixtures in XData); the spec's mutation lines show the tree scan going red
  - `[low]` `[reject]` Intent: AD-13 is measured on a probe application and the credential read, not on `/ocurush/api` through `Rest` — spec-stated (a probe set up exactly like `/ocurush/api`); `Rest` under the player is the deferred Edge row
  - `[low]` `[reject]` Intent: shipped accounts compared across a second run, not across the first install — the Docker build is the first install and `ci/install-test.sh` checks `UnknownUser` on the fresh image; the step never signs in as a shipped account
  - `[false]` `[reject]` Intent: the password also sits in the `scsecondary` database in the image — AD-13 stores it as the interoperability credential; the intent's file list (README, `.env`, compose, build arguments) holds none
  - `[false]` `[reject]` Intent: test-support methods live in the production gateway class — owner ruling U-7 and AD-1; the letter test enforces who calls them
  - `[low]` `[reject]` Intent: port 52773 not asserted separately — the happy path signs in on it; the test double changes it and fails
  - `[false]` `[reject]` Intent: a new role and privileged application — ruled (veto U-9), `OcuRushCredentialRead` holding exactly `%DB_SCSECONDARY:R`
  - `[false]` `[reject]` Intent: install step sits after `StepConfig` — the spec's `STEPS` order; AD-15's first position among the product steps
  - `[low]` `[patch]` Intent: call-log failure paths differ (failed write after OK, after a failed call, refused call) — same as the Blind log-write and Edge failed-call rows; a refused call writes no row, as stated
  - `[false]` `[reject]` Intent: unit tests were not run by the auditor — the auditor reads only; not a defect of the change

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

**Decided in-stage (implement pass 2):**
- `OcuRushCredentialRead` (role and privileged routine application, type 4) is made by `EnsureServiceUser` through the private `EnsureCredentialAccess`. The application's `Routines` entry is `OcuRush.Product.Gateway:SC:1` (class name, the routine database of the application namespace, flag 1), measured to work with `AddRoles` from the gateway's private credential read. The role holds exactly the new parameter `CREDENTIALRESOURCES` (`%DB_SCSECONDARY:R`); no other resource or grant exists, and `OcuRushPlayer` is unchanged.
- `ErrorText` and `ReadReply` are private helpers of `Rest`. `Rest` also refuses a method outside GET, POST, PUT, PATCH and DELETE, and a path with a space or a line break, and a call log write that fails after an OK answer returns an error. A new parameter `RESTPREFIX` ("/api/SC/") holds the only path prefix.
- `ScratchCase` gained `MarkCallLog`, `CallLogRowsSince` and `RemoveCallLogRows`, and its `OnAfterOneTest` removes the call log rows made after the mark, so `Test.Gateway` and `Test.ServiceUser` share one cleanup.
- The `At` column is spelled `"At"` in SQL (a bare `At` is a reserved word there).
- `Test.Boundary` reads each class's own `%Dictionary` method definitions; the `StripComments` scan skips comment signs inside double-quoted strings. Its fixtures are the XData block `Fixtures`.
- The unit total is 72 `Test*` methods (gate `unit`).

**Decided in-stage (review patches):**
- `Rest` calls the private `Refusal` first and sends nothing, and writes no row, for: a method other than GET, POST, PUT, PATCH or DELETE; a path that does not start `/api/SC/`, is over 2000 characters or holds a space, control character, backslash, `#` or a dot segment (also `%2e`); a body that is not a dynamic object or array; a context that is not a dynamic object; a `run` or `day` that is not a whole number; an `eventUid` over 200 characters. A failed call whose log write also fails returns both reasons.
- `ErrorText` is public and makes no product call, so a test can pin the prefix cleanup where the status is built.
- `SecretIn` returns 1, 0 or -1 (nothing searched); `LogHoldsPassword` returns -1 for a missing or empty file. `ci/install-test.sh` prints only 0 or 1 and fails on anything else. `Gateway.SearchControl` is the positive control; `Gateway.Contains` is the one search both use.
- New test-support methods, letter (i): `DriftServiceUser`, `DriftCredentialAccess` and `CredentialAccessState`; `ServiceUserState` also returns `passwordDigest` (a SHA-256 hash, never the password) so a test can see rotation.
- `Test.Boundary` also scans class queries, triggers and SQL compute code (`OtherMembers`).
- Rejected as low or false (Review Triage Log): ordering of the password change and the credential store, rotation on every run, an index or retention for `CallLog`, wiring of `StepLoadKit`, quote state inside SQL literals, a fallback for a reply without `Message`.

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
- Mutations (Rule 19), each applied to a scratch copy loaded on the throwaway stack `ocr-1-3-dev`, observed red, and reloaded from the tree (the tree itself stayed byte-identical; the one mutation made in the tree, for the install test, was restored from a copy and `git status --short` and `git diff --stat` matched before and after):
  - AC 1: mutation: `SERVICEROLES` gains `SC_SC_Developer` -> `Test.ServiceUser` `TestInstallLeftTheServiceUser` and `TestStepRunsTwiceAndTheUserStillSignsIn` red (roles assertions). mutation: `EnsureServiceUser` writes the password to the device -> `Test.ServiceUser` `TestThePasswordIsNeverShown` red ("the password is not in the step's output: found"), and `ci/gate.sh install` fails with "the Docker build log holds the service user's password".
  - AC 2: mutation: `Rest` skips `CallLog.Record` -> `Test.Gateway` `TestRestHappyPath` (and the four other row-counting tests) red.
  - AC 3: mutation: `ProductMessage` loop disabled (returns its input) -> `Test.Gateway` `TestProductMessageRemovesTheErrorPrefix` red.
  - AC 4: mutation: `(c)` removed from `LoadKit`'s doc comment -> `Test.Boundary` `TestRealTreeHasNoFindings` red (names `OcuRush.Product.Gateway:LoadKit`). mutation: `Installer.StepProduction` calls `Gateway.HostJobs` -> `TestRealTreeHasNoFindings` red (names `StepProduction`). The other two reds in the AC (a flagged call outside Product, a test-support letter other than (h)/(i)) are pinned by the `rules` and `callers` fixtures in `Test.Boundary`.
  - DW-26: mutation: `&sql` on `SC_Data.Carrier` put back into `Test.Kit.TestPartialStateStopsTheLoadStep` -> `Test.Boundary` `TestRealTreeHasNoFindings` red (names `OcuRush.Test.Kit:TestPartialStateStopsTheLoadStep`).
  - AD-13: mutation: `ServiceCredential` without `AddRoles` -> `Test.ServiceUser` `TestUnauthenticatedRequestReadsTheCredentialForOneRead` red (read false: "its user name or password is empty"). mutation: `ServiceCredential` without `New $ROLES` -> the same test red (`rolesAfter` differs from `rolesBefore`, and `canReadAfter` is 1).
  - Review patches (applied to the tree file, deployed to `ocr-1-3-dev`, observed red, restored from a copy; `git status --short` and `git diff` byte-identical after each):
    - AC 1, stated flags and roles repaired on a drifted user: mutation: `EnsureUserInSys` drops `PasswordNeverExpires` -> `Test.ServiceUser` `TestStepRepairsADriftedServiceUser` red; drops `Roles` -> the same test red ("three product API roles"); drops `Password` -> the same test red (HTTP 401 after the repair). `ChangePassword` is cleared by the password change itself, so no mutation of that line goes red.
    - AC 1, rotation: pinned by the digest comparison in `TestStepRunsTwiceAndTheUserStillSignsIn`; its mutation (the password line dropped, above) leaves the user on the old password and the same test red.
    - AC 1, no shipped account changed: mutation: `AccountFingerprint` switches to a namespace that does not exist (every read "unreadable") -> `Test.ServiceUser` `TestNoShippedAccountChanges` red (Admin, CSPSystem, IAM, SuperUser could not be read).
    - AC 2, context reaches the row: mutation: `Rest` writes "" as the event uid -> `Test.Gateway` `TestRestHappyPath` and `TestRestTransportFailure` red.
    - AC 2, device silence: mutation: `Rest` writes `x` to the device before its capture starts -> `Test.Gateway` `TestRestEmptyBodyError` (and the other `Send` tests) red.
    - AC 2, request body: mutation: `Rest` never sets the body -> `Test.Gateway` `TestRestSendsTheBodyAsJson` red (HTTP 415).
    - AC 2, path guard: mutation: the `/../` test dropped from `Refusal` -> `Test.Gateway` `TestRestRefusesPathsOutsideTheProductApi` red (the path was sent, a row written).
    - AC 3, prefix cleanup where the status is built: mutation: `ErrorText` skips `ProductMessage` -> `Test.Gateway` `TestErrorTextHoldsAPrefixedMessageOnce` red.
    - AC 4, a flagged call outside Product: mutation: `MethodFindings` skips the outside-Product finding -> `Test.Boundary` `TestLetterRules` red. A test-support method with another letter: mutation: `MethodFindings` accepts (c) as a test-support letter -> `TestLetterRules` red. Class queries, triggers and compute code: mutation: `OtherMembers` skips queries -> `TestQueriesTriggersAndComputeCodeAreScanned` red.
    - DW-26: mutation: the `partly loaded` message of `Installer.LoadKitFrom` changed -> `Test.Kit` `TestPartialStateStopsTheLoadStep` red.
    - AD-13, the elevation role and application: mutation: the role repair no longer clears `GrantedRoles` -> `Test.ServiceUser` `TestStepRepairsDriftedCredentialAccess` red; no longer repairs the application -> the same test red ("it is enabled", "it lists the gateway"). `TestTheCredentialRoleHoldsOnlyTheCredentialStoreRead` goes red in the same run only from the drift test's leftovers (it reads the installed state), so it is not a pin of the repair (corrected in code review).
    - Leak-check controls: mutation: `LogHoldsPassword` returns 0 for an empty or missing file -> `Test.ServiceUser` `TestTheSearchCanFindAndCanRefuse` red; `Gateway.Contains` returns 0 -> the same test red.
  - QA (2026-12-03), the two leak-check gaps, closed by `Test.ServiceUser` through two test doubles (`Test.GatewayNoCredential` names a credential that does not exist; `Test.NeedleSearch` looks for a fixed word) and the optional `blockSize` and `searcher` arguments of `LogHoldsPassword`:
    - AC 1, a search that cannot run says -1, never 0: mutation: `Gateway.SecretIn` returns 0 instead of -1 when the credential cannot be read -> `Test.ServiceUser` `TestAnUnreadableCredentialIsNotAnAnswerOfNotFound` red (the double's `SecretIn` and `LogHoldsPassword` give 0).
    - AC 1, a password split by a block boundary is found: mutation: `LogHoldsPassword` sets its carry to "" -> `Test.ServiceUser` `TestAWordAcrossABlockBoundaryIsFound` red.
    - Run on throwaway `ocr-1-3-qa` (removed): `Test.ServiceUser` (11 of 11) and `Test.Boundary` (6 of 6) passed; each mutated file was restored from a copy and `git status --short` matched before and after; `ci/gate.sh unit` PASS afterwards (declared count includes the 2 new tests).
  - Code review (2026-12-03), on throwaway `ocr-1-3-cr` (removed). Each mutation was applied to a scratch copy loaded into the stack (`$System.OBJ.Load`, subclasses included) and the tree file loaded back; the tree's `git status --short`, `git diff` and untracked files were byte-identical before and after. The one tree mutation (for a fresh build) was restored from a copy and checked the same way:
    - AC 1, the service user as the first install makes it (`Create` branch): mutation: `Security.Users.Create` gets `ChangePassword` 1, on a fresh build (`ocr-1-3-crmut`, removed) -> `Test.ServiceUser` `TestInstallLeftTheServiceUser` red ("not forced to change its password").
    - AC 1, no shipped account changed: mutation: `AccountFingerprint` looks up `name_"x"` (every account "absent") -> `TestNoShippedAccountChanges` red ("is an account the image ships", nine accounts).
    - AC 1, secret never shown, the storage scans: mutation: `GlobalsHoldPassword` walks the prefix `^OcuRushX` -> `TestTheStorageScansFindAWordThatIsThere` red ("the scan of the globals of OcuRush finds it"; `TestThePasswordIsNeverShown` stayed green, which is the gap the control closes); mutation: `CallLogHoldsPassword` selects `WHERE 1 = 0` -> the same test red ("the scan of the call log finds it").
    - AC 2, refusals before sending: mutation: `Refusal` checks only `day` -> `Test.Gateway` `TestRestRefusesPathsOutsideTheProductApi` red (the call went out and its row failed); mutation: the 2000-character rule removed -> the same test red (the 2001-character path was sent); mutation: the `..` check put back to `/../` and a trailing `/..` -> the same test red (`/api/SC/..?x` and `/api/SC/..%2fcsp/sys/x` were sent; on this image both got 404).
    - AC 2, no unlogged success: mutation: `Rest` drops the error for a row that failed after an OK answer -> `TestRestWithoutItsCallLogRowIsAnError` red.
    - AC 2, an unreadable credential sends nothing: mutation: `Rest` ignores `ServiceCredential`'s error -> `TestRestWithoutACredentialSendsNothing` red (HTTP 401, a row written).
    - AC 4, the detector: mutation: the class-query pattern skipped -> `Test.Boundary` `TestDetectorFlagsEveryCallForm` red (the two class-query fixtures); mutation: the caller check back to `.Name(` only -> `TestTestSupportMethodsAreCalledOnlyByTests` red ("a call without parentheses"); mutation: `MethodLanguage` ignores the class's language -> `TestAMethodTakesItsClassLanguage` red.
    - AD-13, one read only: mutation: `SearchControl` gains an `AddRoles` call -> `Test.Boundary` `TestOnlyTheCredentialReadAddsARole` red.
    - The probe-application guard: mutation: `DeleteTestApplication`'s prefix check removed -> `Test.ServiceUser` `TestOnlyATestApplicationCanBeDeleted` red (`/ocurush/api` was deleted on the stack and made again by `StepWebApps`).
    - After the mutations, on the same stack: `Test.Gateway` (12), `Test.ServiceUser` (13), `Test.Boundary` (8), `Test.WebApps`, `Test.Production`, `Test.Kit` and `Test.CubeBuild` passed. `ci/gate.sh shell` PASS, `unit` PASS (86 of 86 declared), `install` PASS (`Service user` line, both leak checks 0, the workflow role read through `OcuRush.Test.Production.WorkflowRoleInstalled`, `elapsed=30`).
- Test files added or changed by QA (QA): `src/OcuRush/Test/ServiceUser.cls` (two tests, `WriteLog`, `LogHoldsPassword` arguments), `src/OcuRush/Test/GatewayNoCredential.cls` (QA), `src/OcuRush/Test/NeedleSearch.cls` (QA).

**Shared surfaces:** `Installer.STEPS` and the install progress lines that `ci/install-test.sh` greps; `GatewayDouble` (gains `PORT`; `Test.CubeBuild` uses it); `Test.Kit` (one test rewritten); the `OcuRush.Test.*` declared `Test*` count; the instance's users, roles, applications and credentials in every built image (new: `ocurushsvc`, `OcuRushCredentialRead` role and application, `OcuRushService`); the gateway's method list and doc comments, which `Test.Boundary` reads; the `OcuRush_Store.CallLog` table; the credential's password (rotated by each `StepServiceUser` run). Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- After the stage, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-1-3-*`, and the pinned base image is present.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** The product gateway and the service user. `Gateway.Rest` signs in as `ocurushsvc` from the credential `OcuRushService`, calls `/api/SC/...` on loopback, parses the answer, writes one `CallLog` row per request and turns a non-2xx answer or a transport failure into a plain error status. `Gateway.EnsureServiceUser` (installer step 2, `StepServiceUser`) makes the user (three API roles, no forced change), stores the password only as the credential and makes the elevation role `OcuRushCredentialRead` (exactly `%DB_SCSECONDARY:R`) with its privileged routine application. The private `ServiceCredential` adds that role with `AddRoles` under `New $ROLES` for the one read, through `%OpenId(id).Password`. `OcuRushPlayer` is unchanged. `Test.Boundary` is the letter test; DW-26 is closed through `Installer.LoadKitFrom`. The AD-13 owner condition passes on a throwaway stack (platform-facts has the measurement).

**Files changed.**
- `src/OcuRush/Product/Gateway.cls`: `Rest`, `Refusal`, `ErrorText`, `ProductMessage`, `EnsureServiceUser` and its helpers, `ServiceCredential`, the test-support reads and drifts, the `<b>test support</b>` markers.
- `src/OcuRush/Store/CallLog.cls`: the call log.
- `src/OcuRush/Install/Installer.cls`: `StepServiceUser`, `LoadKitFrom`.
- `src/OcuRush/Test/Gateway.cls`, `ServiceUser.cls`, `Boundary.cls`, `PlayerProbe.cls`: new tests and the probe's dispatch class.
- `src/OcuRush/Test/Kit.cls`, `GatewayDouble.cls`, `ScratchCase.cls`: DW-26 test, `PORT = 1`, call-log cleanup.
- `ci/install-test.sh`: the `Service user` line and the two leak checks (prints only 0 or 1).
- `docs/handoff/platform-facts.md`: line 14 and the two measured facts.

**Review.** 51 findings from four layers: 0 high, 18 medium, 27 low, 6 false. Patches applied: 27 rows, in 14 root causes (path guard bypass, log-write failure handling, unsearched leak checks, drift repair tests, elevation role and application pins, `ErrorText` pin, request body test, DW-26 wording, shipped-account vacuity, queries and triggers in the letter test, mutation lines, and smaller ones). Deferred: 1 (`Rest` under the player role writing `CallLog`, unverified medium). Rejected with reasons in the Review Triage Log: 23.

**Follow-up review recommended: true.** Nine medium entries were patched after the layers read the diff (a new `Refusal` guard, drift test-support methods, `SecretIn` returning -1). Each is pinned by a test with a recorded mutation, but no reviewer has read the patched code.

**Verification.** On throwaway `ocr-1-3-dev`: `Test.Gateway`, `ServiceUser`, `Boundary`, `Kit`, `WebApps`, `Production` and `CubeBuild` all passed (one class per call). Hermeticity: Gateway, ServiceUser, Boundary and Kit passed in that order on a fresh stack and in reverse order on a rebuilt one. `bash tests/ci/repo.test.sh` exit 0. `ci/gate.sh shell` PASS (33), `unit` PASS (78 of 78 declared), `install` PASS with `Service user: ocurushsvc ready`, both leak checks 0 and `elapsed=45`. No `ocr-1-3-*` project, container, volume or image remains. The dev slot was not used in this pass.

**Residual risks.**
- `Rest` under the player role: the call-log write is unmeasured (deferred above).
- The elevation application's `Routines` entry `OcuRush.Product.Gateway:SC:1` was measured on one image; it names the namespace's default routine database.
