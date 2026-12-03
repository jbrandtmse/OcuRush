---
title: 'Story 1.3: The product gateway and the service user'
type: 'feature'
created: '2026-12-03'
status: 'draft'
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

- `src/OcuRush/Product/Gateway.cls` -- 1.2's letter-(c) methods (`LoadKit`, `KitTableCounts`, `BuildProductCubes`, `RetryOnLock`), and the private `CaptureStart`/`CaptureStop` (device capture to a temporary file). This story extends it; it calls no `OcuRush` class today.
- `src/OcuRush/Install/Installer.cls` -- `Parameter STEPS = "StepConfig,StepFetchKit,StepLoadKit"`; `Run` calls each `Step*(root, profile)` in order. `StepServiceUser` goes after `StepConfig`, which only stores config and is not an AD-15 step.
- `src/OcuRush/Test/ScratchCase.cls` -- abstract base (scratch folders). `src/OcuRush/Test/Kit.cls` `CallCaptured` (line ~86) runs a class method with the device on a file and returns the byte count. `KitDouble.cls` is the subclass-double sibling for `GatewayDouble`. `TestPartialStateInsideATransaction` (line ~312) is the rolled-back `SC_Data.Carrier` SQL that DW-26 is about.
- `ci/unit-test.sh` -- runs every `OcuRush.Test.*` class on `ocr-<key>-unit` and counts `^Method Test` declarations, so new classes are picked up with no change. `ci/install-test.sh` -- `$LOG` holds the build output (line ~93); `session()` (line ~120) runs ObjectScript in the stack; the `Install: done` check is at line ~109.
- `docs/handoff/platform-facts.md` line 14 -- "A fresh instance answers 401 to every REST call until the shipped accounts' forced password change is cleared". The measurement below shows this is not true for a new user.
- `irislib/Ens/Config/Credentials.cls` (has source) -- `SetCredential(name, user, password, overwrite)` and `GetValue(id, "Password")`. `irissys/Security/Users.cls` (deployed stub) -- `Create(...)` (positional: ChangePassword 8th, Enabled 9th, AccountNeverExpires 15th, PasswordNeverExpires 16th), `Exists`, `Get`, `Modify(name, .props)`.
- Measured while planning, on the slot (`%SYS`, `Security.Applications`, `Security.Roles`), reads only: `/api/SC/scbi/v1` (password auth) matches `SC_SC_API_Analytics`. `/api/SC/scdata/v1` matches `SC_SC_API_CRUD` to Dictionary_All, and `_RO`/Analytics to Select. `/api/SC/scmodel/v1` matches `SC_SC_API_Datamodel_Admin` to Dictionary_All, and `CRUD`/`RO`/`Analytics` to Select. `/api/SC/scsam/v1` matches Analytics. The three API roles each hold `%DB_SC`, `%DB_IRISTEMP`, `%Service_SQL` and their API resource. `SC_SC_Developer`, `SC_SC_Data_Architect` and `SC_SC_InterOp_Dev` grant `%EnsRole_Administrator`.
- Measured on a throwaway stack `ocr-1-3-probe` (fresh build, profile `test`, removed afterwards). A new user created by `Security.Users.Create` with those three roles, `ChangePassword` 0 and a 32-character random password, signed in from `Ens.Config.Credentials` (the stored password matched when read back), got `200` from `GET /api/SC/scmodel/v1/objects` (54 ms, JSON array, first `objectName` `BOM`) and from `GET /api/SC/scbi/v1/kpi/definitions`. A wrong password got `401`. Every shipped account kept `ChangePassword` and its `LastModifiedDateTime`. Error replies: `GET .../scdata/v1/issues/NOSUCH` gave `404 {"Status":"Error","Message":"No Issue with uid [NOSUCH] was found."}`; `GET .../scbi/v1/kpi/values/NoSuchKpi` gave `404 {"Status":"Error","Message":"KPI not defined (NoSuchKpi)."}`; a malformed POST gave `400 {"Status":"Error","Message":"Invalid JSON input"}`; `GET .../scmodel/v1/nosuchroute` gave `404` with an empty body.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Store/CallLog.cls` -- new `%Persistent` class: `Method`, `Path` (MAXLEN 2000), `Status` (`%Integer`), `Ms` (`%Numeric`, scale 1), `Run`, `Day`, `EventUid`, `At` (UTC time, ISO 8601 with `Z`), plus `ClassMethod Record(...) As %Status`. The compiler writes the storage block. This is the Store's call log (spine Structural Seed).
- `src/OcuRush/Product/Gateway.cls` -- parameters `SERVICEUSER = "ocurushsvc"`, `CREDENTIAL = "OcuRushService"`, `SERVICEROLES` (the three roles), `HOST = "127.0.0.1"`, `PORT = 52773`, `TIMEOUT = 30`. Add `EnsureServiceUser() As %Status`, letter (i): `New $NAMESPACE` to `%SYS`, then create the user or modify it to the stated state with a fresh password; switch back to the caller's namespace and `SetCredential(..., 1)`. Add a private credential read, lettered per question 1. Add `Rest(method, path, body As %DynamicAbstractObject = "", Output reply, context As %DynamicObject = "") As %Status`: path check, `%Net.HttpRequest`, JSON body when given, timing with `$ZHorolog` (a call timing, which AD-19 allows), the reply parsed with `%FromJSON` (empty body gives `""`), `CallLog.Record`, the non-2xx status. Add `ProductMessage(text) As %String`, which removes leading `ERROR #<n>: ` prefixes. Every new doc comment states its contract; no device output.
- `src/OcuRush/Install/Installer.cls` -- `STEPS = "StepConfig,StepServiceUser,StepFetchKit,StepLoadKit"`. `StepServiceUser` calls `Gateway.EnsureServiceUser()` and writes `Service user: ocurushsvc ready (roles <list>)`, or returns the gateway's status.
- `src/OcuRush/Test/ScratchCase.cls` and `src/OcuRush/Test/Kit.cls` -- move `CallCaptured` from `Test.Kit` into `ScratchCase` unchanged, so that `Test.Kit` and the new classes share it (Rule 2). Update `ScratchCase`'s doc comment.
- `src/OcuRush/Test/GatewayDouble.cls` -- `Extends OcuRush.Product.Gateway`, with only `Parameter PORT = 1`. No tests of its own.
- `src/OcuRush/Test/ServiceUser.cls` -- matrix rows 1 to 4 below the install level. A helper `LogHoldsPassword(path) As %Boolean` (not a `Test*` method) serves `ci/install-test.sh`.
- `src/OcuRush/Test/Gateway.cls` -- matrix rows "REST happy path" to "Device silence". Each test uses its own `eventUid` (`OCRTEST-<job>-<n>`) and deletes its `CallLog` rows in `OnAfterOneTest`. The rows with no context are found by ID above the maximum ID taken before the call.
- `src/OcuRush/Test/Boundary.cls` -- the letter test. It holds a detector over method source text (from `%Dictionary.MethodDefinition` `Implementation` and `Description`, with `..#NAME` resolved through `%Dictionary.CompiledParameter`), the fixture rows, and the real-tree check over every class in the namespace whose name starts `OcuRush.`.
- `src/OcuRush/Test/Kit.cls` `TestPartialStateInsideATransaction` -- DW-26. Kept as it is if the answer to question 3 is the recommended exemption (its writes are rolled back). Otherwise reworked: split `StepLoadKit` so that the partial branch takes the state and detail as arguments, test that branch with a fabricated `partial` state, and check that the counts are unchanged through `Gateway.KitTableCounts`.
- `ci/install-test.sh` -- after the build: require the `Service user: ocurushsvc ready` line in `$LOG`; copy `$LOG` into the container through `exec -T ... sh -c 'cat > /tmp/ocurush-build.log'`; fail if `##class(OcuRush.Test.ServiceUser).LogHoldsPassword("/tmp/ocurush-build.log")` reports `1`. Only `0` or `1` is printed.
- `docs/handoff/platform-facts.md` -- replace line 14 with the measured fact. A fresh image answers 401 to the shipped accounts until their forced password change is cleared. A new user with no forced change and the product API roles is answered at once (measured on a throwaway stack, Story 1.3). The unauthenticated `/ocurush` check stays with Story 1.4.
- `tests/ci/repo.test.sh` -- add a check, next to 1.2's spine check, that the spine's AD-1 block names `Ens.Config.Credentials` in its letters and states the `OcuRush.Test.*` rule decided for question 3 -- pins AC 5.
- `ARCHITECTURE-SPINE.md` (Rule 20) -- confirm that the lead's answers to questions 1 to 3 are in the spine (AD-1's letters and test scope, the Design Paradigm's arrows). If one is missing, write it in the spine's grammar. Then run `memlog.py append --type decision`, refresh `updated:`, and run `lint_spine.py`, which must report `"ok": true`.

**Acceptance Criteria:**
- Given a clean scratch tree, when the README's command builds the image, then the build log shows `Service user: ocurushsvc ready` and does not contain the password; on the stack, `ocurushsvc` has the stated flags and exactly the three roles; the credential holds its user name; and no shipped account changed.
- Given the built stack, when `Gateway.Rest("GET", "/api/SC/scmodel/v1/objects", , .r, ctx)` runs, then it returns the parsed array signed in as `ocurushsvc` from the credential, and one call-log row records the method, path, 200, the milliseconds and the context's run, day and event uid. This is the integration AC: consumer `Installer.StepServiceUser` (the build) and consumer `Gateway.Rest` on a real instance.
- Given a non-2xx reply, when `Rest` returns, then its status holds the product's message once, with no `ERROR #`, and names the method, path and HTTP status.
- Given the compiled `OcuRush.*` classes, when `OcuRush.Test.Boundary` runs, then it passes on the real tree. It fails, naming class and method, when a mutation removes a gateway method's letter or adds an in-process `SC.*`, `Ens*` or `Security.*` call outside `OcuRush.Product.*` and outside any exemption the spine grants.
- Given the spine after this story, when `lint_spine.py` runs, then it reports `"ok": true`, and AD-1 states how tests and the credential read stand.

## Spec Change Log

- 2026-12-03: plan halted on three spine questions; Q2 and Q3 ruled unattended, Q1 stopped for the owner (U-2).
- 2026-12-03: owner answered U-2 (letter (i) widened, with the credential condition), kept U-3, and ruled test-support methods under (h)/(i) (U-7). Spine amended; status reset to draft for a re-plan.

## Review Triage Log

## Design Notes

**Governing decisions:** AD-1 (the gateway, documented REST first, lettered exceptions, the letter test); AD-13 (`ocurushsvc`, random password, no forced change, only the product API roles it needs, the interoperability credential, no shipped account changed); AD-15 (the service user and roles step comes first); AD-5 (call-log entries carry the run); AD-12 (throwaway stacks); AD-19 (`$ZHorolog` only for call timings and provenance times); AD-17 (install time). Conventions: Class names, Engine state, Output, API JSON (not used here: the gateway reads the product's `{"Status","Message"}`), Public text. Structural Seed: `Store/CallLog`, `Product/Gateway`.

**Blocking questions (veto-window: AD amendments; the spec is written for the recommended answers):**
1. AD-1 has no letter for the gateway's runtime read of `ocurushsvc`'s password from `Ens.Config.Credentials`. AD-1 ("as the service user of AD-13") and AD-13 ("stored as an interoperability credential") require that read, and the AC's letter test fails on any `Ens*` call without a letter. Letter (i) covers only "security setup at install (`Security.*` in `%SYS`)". *Recommended:* amend (i) to "security setup at install (`Security.*` in `%SYS`) and the service user's interoperability credential (`Ens.Config.Credentials`), stored at install and read by the gateway to sign in". *Alternative:* a new letter (j) with that text.
2. The spine puts the call log in Store (layer table, Structural Seed `Store/CallLog`) and says "Arrows are the only allowed dependencies", with no Product → Store arrow. The AC has the gateway write the call log. *Recommended:* add the arrow `Product -->|call log only| Store` to the Design Paradigm diagram, so the gateway writes only `OcuRush.Store.CallLog`. *Alternative:* move the call log to `OcuRush.Product.CallLog` and change the layer table and seed; reset (Engine → Product) would then clear it through the gateway.
3. DW-26: AD-1's first sentence ("Only `OcuRush.Product.*` calls the product, `Ens*` or `Security.*`") covers `OcuRush.Test.*`. This story's own checks need `Security.Users` (shipped accounts unchanged, the user's roles and flags) and `Ens.Config.Credentials` (the password-leak check), and 1.2's test deletes a carrier row inside a rolled-back transaction. *Recommended:* amend AD-1 so that test classes (`OcuRush.Test.*`) may read product, `Ens*` and `Security.*` state in-process to set up and check a test, and may change product rows only inside a transaction they roll back. The behavior under test is still reached through its real entry point, and the letter test exempts that package and no other. *Alternative (no amendment):* no exemption. Every such read becomes a test-only gateway method with a letter, and `TestPartialStateInsideATransaction` is reworked as the Kit task says.

**Roles and credential (veto-window, chosen within AD-13):**
- Roles: `SC_SC_API_Analytics` (scbi: KPI definitions, KPI issues, KPI values, workflow completion; scsam), `SC_SC_API_CRUD` (scdata: issues and custom-object records), and `SC_SC_API_Datamodel_Admin` (scmodel: creating custom objects in 1.4). These are the routes AD-1 lists, mapped through each application's match roles (measured above). Not granted: `%All`, any `%EnsRole_*`, and the `SC_SC_Developer`/`Data_Architect`/`InterOp_Dev` roles. 1.3 calls only scmodel GET; the Datamodel_Admin role is granted now so that the gateway's role list is decided once. Later stories that need another role amend this list here and in the spine.
- The password is 24 random bytes from `GenCryptRand`, Base64-encoded with `+/=` mapped to letters (32 characters). It is set as `ChangePassword` 0, `PasswordNeverExpires` 1, `AccountNeverExpires` 1, so an expiry policy cannot lock out an unattended demo. It is rotated on every install run and stored only as the credential `OcuRushService` (overwrite on). It is read only by the gateway's private credential method.

**Decided in-stage:**
- The gateway does not depend on Engine (AD paradigm). Run, day and event uid come from the optional `context` argument, and are empty until Epic 2's callers pass them.
- Base URL `http://127.0.0.1:52773` is a gateway parameter: the in-container port is fixed by the image, and the host port mapping does not affect loopback calls. Timeout 30 s (`completeissueworkflow` takes about 5 s).
- `CallLog` keeps every row in this story. AD-5's reset "clears the store", and Epic 2 owns that.
- The letter token is `(a)`…`(i)` (or `(j)` if question 1 is answered with a new letter) in the method's doc comment, as 1.2's methods already write it. `RetryOnLock`'s "(c) when `BuildProductCubes` calls it" passes.
- The detector also flags `iris.cls("SC.` / `"Ens` / `"Security.` in Python methods, because `Kit.cls` has Python methods and a future one could call the product.

**Ledger inbox (Rule 17):** DW-26 is addressed by blocking question 3, the matrix row "Letter test, real tree (DW-26)" and the `Test/Kit.cls` task. It is not declined.

**Integration ACs:** in this story, the Docker build calls `Installer.StepServiceUser` → `Gateway.EnsureServiceUser`, and `OcuRush.Test.Gateway` on the built stack signs in from the credential and gets `200` (AC 2). The first downstream consumer is Story 1.4.
**Consumed-by:** 1.4 (custom objects through `POST /api/SC/scmodel/v1/...` via `Rest`. Possibly at build time: whether the web server answers during `docker build` is not measured, (inference) 1.4 must check it. `OcuRushPlayer` needs read access to the credential (`%Ens_Credentials`, not measured) for API-driven calls). Epic 2: 2.2 (`ActivateSeason`), 2.3 (reset clears `CallLog`; run number into `context`), 2.4 (KPI issues), 2.6 (`completeissueworkflow`). Epic 3: KPIs. Epic 7: "what is real here" reads `CallLog` (AD-8).
**Consumes:** 1.2's `Gateway`, `Installer.STEPS`, `ScratchCase`, `ci/unit-test.sh`, `ci/install-test.sh`, `ci/stack.sh`.
**Extend, don't copy (Rule 2):** `Rest` goes in the existing `OcuRush.Product.Gateway`, and its device silence reuses `CaptureStart`/`CaptureStop` if `%Net.HttpRequest` prints anything. `GatewayDouble` follows `KitDouble`. `CallCaptured` moves to the shared base rather than being copied. The install-test check extends `ci/install-test.sh`'s `session()`.

**Owner decisions (2026-12-03, inbox U-2, U-3, U-7; written into the spine — AD-1, AD-13, Design Paradigm):**
- U-2 (Q1): AD-1 letter (i) now reads "security setup at install (`Security.*` in `%SYS`) and the service user's interoperability credential (`Ens.Config.Credentials`), stored at install and read by the gateway to sign in". Use letter (i) for the credential read; no new letter (j). **Owner's condition (AD-13):** `OcuRushPlayer` never holds `%Ens_Credentials` or any other credential-store access. If the gateway must read the credential while serving a player request (the unauthenticated `/ocurush/api` application, role `OcuRushPlayer`), it gains that access for that one read only: either a privileged routine application with `$SYSTEM.Security.AddRoles`, or the call goes through a production business operation using its Credentials setting. The build measures which works (on a throwaway stack, under the real `OcuRushPlayer` application) and records the measurement. If neither works, escalate with `## Clarification Needed` (owner-only: the owner decides before `OcuRushPlayer` is widened) — never widen the role.
- U-7 (Q3 / DW-26): letters (h) and (i) also cover gateway methods whose only use is to set up or check a test, called only from `OcuRush.Test.*` classes. Each such method names its letter as any other; the letter test checks that no non-test class calls it. Tests get no package exemption (the lead's Q3 ruling stands). Other test-time product reads or writes (for example 1.2's carrier-row partial state, which is (e)-shaped) go through a lettered gateway method or a test double.
- U-3 (Q2): kept. The Design Paradigm now has `Product -->|call log only| Store`; the gateway writes only `OcuRush.Store.CallLog`.
- Since this spec was written, Stories 1.4, 1.5 and 1.7 landed (custom objects, the health page, the amd64 workflow, cube lock checks, the `OcuRushPlayer` role with `%DB_SC:R`, and lettered test-support gateway methods such as `Drift*` and `HostJobs`). Re-plan against the current tree: extend what exists, and re-letter any test-support method under the wording above.

**Unattended rulings (lead, 2026-12-03, after the plan's intent-gap halt):**
- Q3 / DW-26 (decide, U7 step 1 comply): no exemption for test classes. `OcuRush.Test.*` reaches the product, `Ens*` and `Security.*` only through gateway methods that carry an AD-1 letter; the letter test covers every package. Story 1.2's `TestPartialStateInsideATransaction` is rewritten to make its partial state through lettered gateway methods or a test double, never by SQL on `SC_Data` from the test class. Rejected: an AD-1 exemption for `OcuRush.Test.*` (an AD amendment, not needed to meet the AC).
- Q2 (veto, inbox U-3): adopt the Design Paradigm arrow `Product -->|call log only| Store`; the spine edit (diagram + one sentence) is made when this story resumes, under Rule 20. Rejected: the caller writes the call log (the AC says the gateway records it), moving the table into `OcuRush.Product` (contradicts the Store row).
- Q1 (stopped, inbox U-2): the credential read needs an AD-1 amendment, which is a re-architecture under the doctrine (U7 (c): AD-1 is cited by done stories), so it waits for the owner. When answered: write the answer into AD-1 (Rule 20), apply Q2, set `status: draft`, re-plan from this spec.

## Verification

**Commands:**
- `OCR_STORY_KEY=1-3 bash ci/unit-test.sh` (loop, `timeout: 600000`) -- expected: every `OcuRush.Test.*` method passes, and the total equals the declared `Test*` count.
- `bash tests/ci/repo.test.sh` (loop) -- expected: exit 0.
- `OCR_STORY_KEY=1-3 bash ci/install-test.sh` (loop, `timeout: 600000`) -- expected: exit 0, the `Service user` line present, `LogHoldsPassword` 0, `elapsed=` at most 360.
- `OCR_STORY_KEY=1-3 bash ci/gate.sh shell` (once, `timeout: 600000`), then `OCR_STORY_KEY=1-3 bash ci/gate.sh unit` (once), then `OCR_STORY_KEY=1-3 bash ci/gate.sh install` (once) -- each prints `PASS <suite>`.
- `uv run --no-cache .claude/skills/bmad-architecture/scripts/lint_spine.py --workspace _bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03` (once) -- expected: `"ok": true`.
- Planned mutations (Rule 19; the implement stage records results as `mutation:` lines). AC 1: `SERVICEROLES` gains `SC_SC_Developer` → `OcuRush.Test.ServiceUser` roles check red; `StepServiceUser` writes the password → the install-test leak check red. AC 2: `Rest` skips `CallLog.Record` → `Test.Gateway` happy-path red. AC 3: `ProductMessage` returns its input → the prefixed-message test red. AC 4: remove `(c)` from `LoadKit`'s doc comment → `Test.Boundary` real-tree red. AC 5: the spine's AD-1 test sentence removed → lint stays ok, so AC 5 is pinned by a `repo.test.sh` grep for the AD-1 wording.

**Shared surfaces:** `Installer.STEPS`, and the install's progress lines that `ci/install-test.sh` greps; `ScratchCase` (gains `CallCaptured`; `Test.Kit` loses it); the `OcuRush.Test.*` declared-method count in `ci/unit-test.sh`; the instance's user list and credential list in every built image; the `OcuRush_Store.CallLog` table. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- After the stage, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-1-3-*`, and the pinned base image is present.

## Auto Run Result

Status: blocked
Blocking condition: intent gap — (1) AD-1 has no lettered exception for the gateway's runtime read of `ocurushsvc`'s password from `Ens.Config.Credentials`. AD-1 and AD-13 together require that read, and AC 3's letter test fails on it. Recommended amendment: widen letter (i) to "security setup at install (`Security.*` in `%SYS`) and the service user's interoperability credential (`Ens.Config.Credentials`), stored at install and read by the gateway to sign in". (2) The Design Paradigm allows no Product → Store dependency, yet the call log is in Store and the AC has the gateway write it. Recommended: add the arrow `Product -->|call log only| Store`. (3) DW-26: recommended AD-1 amendment letting `OcuRush.Test.*` read product, `Ens*` and `Security.*` state in-process and change product rows only inside a rolled-back transaction, with the letter test exempting that package alone; the alternative is no exemption, with test-only gateway methods. All three are AD/spine amendments (veto-window). The spec is fully planned for the recommended answers (see Design Notes); after the lead writes the answers into the spine, reset `status` to `draft` to re-plan.
