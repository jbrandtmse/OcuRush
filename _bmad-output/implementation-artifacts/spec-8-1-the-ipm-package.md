---
title: 'Story 8.1: The IPM package'
type: 'feature'
created: '2026-12-12'
status: 'done'
baseline_revision: '1c1733347c4c6b961380b326eb5c8ae9a27fc318'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/docs/handoff/platform-facts.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-8-context.md'
warnings: [oversized, multiple-goals]
deferred: []
---

<intent-contract>

## Intent

**Problem:** A judge who uses IPM cannot install OcuRush: there is no `module.xml`. A package that calls the installer as it stands would also put `OcuRush.Test` on a judge's instance. It would create `ocurushviewer` with the README's password on a web port that may face the network. It would run inside IPM's transaction. And it would fail the whole install when the warm-up game misses a scene, which happens on a loaded host or on the season's last day (DW-224, DW-237).

**Approach:** Add a root `module.xml` for IPM 0.10.11. It holds one resource, the installer class. It file-copies the source folders except `Test/`, plus `content/` and `web/`, into the instance's own folder, sets `NoTransaction`, and calls the same `Installer.Run` with `package` = 1. `Run` gains preflight checks (DW-45) and a report of classes that have no file. The viewer is skipped on a package install (DW-231), and a failed viewer read is reported (DW-243). The warm-up gets the last-day fix, a re-advance count on its line, and one replay of a missed scene (DW-224, DW-237). A committed `ci/ipm-test.sh` runs the README's IPM command verbatim on a throwaway base-image stack.

## Boundaries & Constraints

**Always:**
- One installer (AD-15). Docker, IPM and the test stacks call `OcuRush.Install.Installer.Run`.
- `Run(root, profile, package As %Boolean = 0)` stays idempotent. The two-argument call is unchanged for Docker and the test stacks.
- Profiles stay `local`, `demo` and `test` (AD-18). A package install uses `local`.
- The IPM path runs `Run` at `$TLevel` 0.
- `BI/Late` compiles only in `StepLateCubes`.
- Test-only is defined once: `Installer` `Parameter TESTONLY = "Test"`, a folder under `src/OcuRush/` that holds package `OcuRush.Test`. The probe app `/ocurush-test-probe` is made only by classes in that folder. Story 8.2 reuses this definition for the images (DW-46).
- No shipped account is changed (AD-13), and secrets are never printed.
- Throwaway stacks are named `ocr-8-1-*`, at most two at once, removed by whoever starts them. The dev slot `c50-rush-a` / `ocurush-slot-a` / `SC` is used only for loading and compiling.
- Gating play-throughs run in recorded weather (AD-19).

**Never:**
- Never raise any limit, poll period, scene time or pool, including `Run Issue Analysis` (tracker issue 59).
- Never commit IPM or any file of it. IPM is fetched at test time only, pinned by URL and SHA-256.
- Never publish to a registry.
- Never compile the product's production class.
- Never change the Docker install's command, its `local` behavior or its viewer.
- Don't take DW-46 or anything else of 8.2.
- Never put the viewer password into the package path's output or files.
- Never amend the spine (the lead does that; see Design Notes).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|---|---|---|---|
| IPM install | Fresh base-image stack with IPM 0.10.11, `zpm "install ocurush"` in `SC` | `Run(${mgrdir}ocurush/, local, 1)` at `$TLevel` 0. Prints the step lines, `Viewer: none (package install) ...`, the package closing line and `Activate SUCCESS`. Health is 200. Rush Week and fixture-3day play-throughs pass | none expected |
| Package contents | The installed instance | 0 classes `OcuRush.Test.*`, no `/ocurush-test-probe`, no `src/OcuRush/Test` under the root. `BI.Late` classes are compiled after the Installer, by `StepLateCubes` (DW-115) | `tests/ci/package.test.sh` and `ci/ipm-test.sh` fail if Test gets back in |
| Second run | The same command again | The OcuRush class list, web apps, users, config keys and values, `OcuRush ` items and kit counts are equal. `Season` reads already loaded and `Snapshot` already taken | A difference fails `ci/ipm-test.sh` and names it |
| Wrong namespace | The IPM command in `USER` | `Run` stops before any step: "...run it in the namespace SC..." | zpm shows `ERROR!`; no `/ocurush` app exists |
| In a transaction | `Run` with `$TLevel` > 0 | Stops before any step, naming the transaction | status error |
| UnknownUser holds `%All` | `Roles` contains `%All` | Stops before any step: "...UnknownUser holds %All..." (DW-45). Nothing is changed | status error |
| Web port | `Config.Startup` WebServerPort | Stored as config `webPort`. The gateway calls `127.0.0.1:<webPort>`. Port 0 or web server off stops the install | status error |
| Orphan classes | Classes `OcuRush.*`, not generated, with no file under `src/OcuRush/` | `Classes: N without a file under src/OcuRush/: A, B...` (at most 10 names, then "and N more"), else `Classes: every OcuRush class has its file`. Report only | never deletes |
| Package viewer | `package` = 1 | No viewer. One left by an earlier install is removed. Closing line: sign in with an account of this instance that may open `/csp/sc` (DW-231) | |
| Failed viewer read | Any read in `ViewerState` fails | `ViewerState(.status)` returns the error. The no-viewer checks assert the status is OK (DW-243) | |
| Last-day miss | Day = last day, a scene still `raising`, the re-advance is refused `season-over` | `PlayThrough.Ready` treats it like `day-in-play` and keeps polling. The day opens and the game passes (DW-224, U-140) | Scene time still fails a scene that never raises |
| Warm-up count | The warm-up passes | `Warm: one game of <s> played in <t> s (re-advances <n>); new game, run <r>, at the starting fingerprint` | |
| Warm-up miss | The first game faults on a scene failed with `Advance.NOISSUETEXT` | One more game. If it passes, the line ends `; played again after: <first fault>`. If it fails, the step fails naming both faults (DW-237) | Any other fault fails at once, as today |

</intent-contract>

## Code Map

- `src/OcuRush/Install/Installer.cls` -- `Run` :35, `Check` :67, `ClassFiles`/`Walk`/`LoadClasses` :84-139 (leave their signatures alone; `Test.Installer` and `Boundary.TestEverySourceClassIsScanned` pin them), `StepConfig` :143, `StepViewer` :317, `StepWarm` :366-396, `ClosingLines` :57, `STEPS` :19.
- `src/OcuRush/Engine/Config.cls` -- `Store` :111, `Put`/`Get`, and `VERSION` "0.1.0" :19, which must equal the module Version. Add `webPort`/`WebPort()` and `package`/`Package()`.
- `src/OcuRush/Product/Gateway.cls` -- `PORT` :30 becomes the default only. `Rest` :115 and the error texts :143,148 use `Config.WebPort()`. Also `Test/ApiCase.cls:77` and `Test/ServiceUser.cls:371`.
- `src/OcuRush/Product/Security.cls` -- `APPNAMESPACE` "SC" :8 (the preflight compares with the same literal; the Installer cannot call this class before `LoadClasses`). `RolePrivileges` :262 swallows an Execute error; give it an optional Output status.
- `src/OcuRush/Product/Viewer.cls` -- `ViewerState` :135-170, whose Catch only restores the namespace (DW-243). `DeleteViewer` and `EnsureViewer`.
- `src/OcuRush/Engine/PlayThrough.cls` -- `Ready` :523-544. Its only accepted refusal is `day-in-play` (:536). `Raising` :547. `Game` :425. The probe is written only on success (:542).
- `src/OcuRush/Engine/Advance.cls` -- `Refusal` :613-644 checks `season-over` (:625) before `day-in-play`. `Advance` reruns phase 2 before `Refusal` (:96-112). `NOISSUETEXT` :54 and `Words`.
- `src/OcuRush/Test/PlayThroughGameDouble.cls` -- a `PlayThrough` subclass with modes. Add `not-raised-once` and `not-raised`.
- `src/OcuRush/Test/Advance.cls:383-405` -- `TestThePlayThroughAdvancesAgainWhileASceneIsRaising`, the sibling for the last-day test. `:665-697` advances past days with `AdvanceDouble`.
- `src/OcuRush/Test/WarmUp.cls` -- `LINE` :14 and the `StepWarm` call :25.
- `src/OcuRush/Test/Viewer.cls` -- `:23,51,63` assert the all-false defaults.
- `src/OcuRush/Test/Installer.cls` -- the Run, ClassFiles, StepConfig and profile pins.
- `ci/install-test.sh` -- Docker `local` checks. Its helpers are inline. `ViewerState` :482 and UnknownUser `1|0|` :440. It calls three `OcuRush.Test` classes, so Test stays compiled on Docker installs.
- `ci/readme-block.sh` -- one `install-commands` block. `tests/ci/workflow.test.sh` pins it.
- `ci/gate.sh` -- `suite_install` :53. `tests/ci/repo.test.sh:80-116` pins the suite lines.
- `ci/content-gate.sh` -- already hashes `src/OcuRush` without `Test`. Its stack must be one of this repo's compose projects, so the IPM test plays through in a session.
- `docs/handoff/platform-facts.md` -- the "Public tracker facts" section stays at six facts.
- `README.md` -- `## Install` :3 with the `install-commands` block :9-13, and `## The warehouse dashboard` :35.

## Tasks & Acceptance

**Execution:**
- `module.xml` (new, root) -- an IPM module: `Name` ocurush, `Version` 0.1.0, `Packaging` module, `SourcesRoot` src. `Defaults`: `NoTransaction` 1. One `Resource` `OcuRush.Install.Installer.CLS`. One `FileCopy` for each folder of `src/OcuRush/` except `TESTONLY` (`Api BI Content Engine Install Product Production Season Store`) to `${mgrdir}ocurush/src/OcuRush/<F>/`, plus `content/` and `web/` to `${mgrdir}ocurush/`. One `Invoke` Run, Phase Activate, When After, args `${mgrdir}ocurush/`, `local`, `1` -- this is Design Notes M3's measured draft 2 plus the flag.
- `src/OcuRush/Install/Installer.cls`:
  - Add `TESTONLY`.
  - `Run` gains `package`. `Preflight` runs after `Check` and before `LoadClasses`, so on a wrong namespace nothing is loaded there. It uses no other OcuRush class: on a fresh instance none is compiled yet. It reads `$NAMESPACE` and `$TLevel`, then UnknownUser's `Roles` and `Config.Startup`'s WebServer and WebServerPort in `%SYS` through the Installer's own private `SystemFacts` (`New $NAMESPACE`, restored in every Catch), and passes them to a pure `PreflightWords(namespace, tlevel, unknownRoles, webServer, webPort)`, which returns "" or the refusal. The namespace clause is decided before any `%SYS` read. `Check` is unchanged.
  - `StepConfig` stores `webPort` (from `SystemFacts`) and `package`.
  - After `LoadClasses`, print the `Classes:` line through `OrphanClasses(root, .names)`. It lists non-generated (`GeneratedBy` empty) `OcuRush.*` classes in `%Dictionary.ClassDefinition` that are not in `ClassFiles` late 0 or 1 and are not the Installer.
  - `StepViewer`: with `package` 1, make no viewer, remove any viewer, and print `Viewer: none (package install; sign in to the dashboard with an account of this instance)`.
  - `ClosingLines`: the package form prints only the dashboard line, with "an account of this instance that may open /csp/sc".
  - `StepWarm` gains `playThrough As %String = "OcuRush.Engine.PlayThrough"`. It sums `record.days[*].probe.reraised` into the line and replays once on a `NOISSUETEXT` fault.
  - Doc comments state the contract, not the history.
- `src/OcuRush/Engine/Config.cls` -- add `WebPort()` (default `Gateway.PORT`) and `Package()`.
- `src/OcuRush/Product/Gateway.cls` -- use `Config.WebPort()`. `Test/ApiCase.cls` and `Test/ServiceUser.cls` follow it.
- `src/OcuRush/Product/Security.cls` -- `RolePrivileges(role, Output status)`; the existing callers ignore the status as today.
- `src/OcuRush/Product/Viewer.cls` -- `ViewerState(Output status As %Status)`. The Catch sets the status, and the defaults are still returned.
- `src/OcuRush/Engine/PlayThrough.cls` -- in `Ready`, on the season's last day, accept the re-advance's `season-over` refusal like `day-in-play` (U-140; Design Notes D4). Keep `reraised` counting.
- `src/OcuRush/Test/Installer.cls` -- add `TestPreflightRefusesEachCase`: each clause of `PreflightWords` refuses, and a good set passes. Add `TestClassesWithNoFileAreReported`: a scratch class `OcuRush.Test.OrphanProbe` defined with no file is named, then deleted. Add `TestThePackageFlagAndWebPortAreStored`.
- `src/OcuRush/Test/Viewer.cls` -- assert the status at :23,51,63. Add `TestAFailedReadIsReported` through a new `OcuRush.Test.ViewerReadDouble` (overrides `APPNAMESPACE` with a namespace that does not exist). Add `TestAPackageInstallMakesNoViewer` (StepViewer and ClosingLines with config `package` 1, restored after).
- `src/OcuRush/Test/Gateway.cls` -- add `TestTheGatewayCallsTheStoredWebPort`: with a stored port that has no listener, the error names it; restore it after.
- `src/OcuRush/Test/Advance.cls` -- add `TestThePlayThroughAcceptsTheSeasonOverRefusalOnTheLastDay` on fixture-3day. Advance days 1 and 2 with `AdvanceDouble` (its scene time 0 fails the earlier days' scenes, as at :665-697). Turn on `RealAnalysis(1)` and `Fail(1)`, advance to day 3 so it stays `raising`, turn both off, then call the real `PlayThrough.Ready(3, ...)`. Expect no fault, every scene `ready`, `reraised` >= 1 and ready inside the scene time. Today it faults with the season-over words.
- `src/OcuRush/Test/WarmUp.cls` -- update `LINE`. Add `TestAMissedSceneIsPlayedOnceMore` and `TestASecondMissFailsTheStepWithBothFaults`, using the double's new modes.
- `ci/readme-block.sh` -- add an optional block name, default `install-commands`. Extend `tests/ci/workflow.test.sh`.
- `README.md` -- add `## Install with IPM` with an `ipm-commands` block holding `zpm "install ocurush"`, plus two lines of plain text (Design Notes P1). 8.3 owns the rest.
- `ci/ipm-compose.yml` (new) -- service `iris`, `image:` equal to the Dockerfile's `FROM`, `127.0.0.1::52773`, the same sysctls and healthcheck.
- `ci/ipm-test.sh` (new) -- `ocr-<key>-ipm`. Respect the two-stack cap. Fetch IPM (M1), check its SHA-256, load it in `%SYS` and run `zpm "enable -map -globally"`. Copy the tracked files (`git ls-files -co --exclude-standard`) to `/home/irisowner/repo/ocurush/`, then `zpm "repo -fs -name ocurush-clone -path /home/irisowner/repo/ -depth 1"` in each namespace the test installs in (`USER`, `SC`). Then, in order:
  1. Run the README's `ipm-commands` lines verbatim in `USER` and expect the namespace refusal.
  2. Run them in `SC` and check `Activate SUCCESS`, no `ERROR!` and no password.
  3. Check the matrix's package checks and health 200.
  4. Take a snapshot, run the command again, and compare.
  5. Play `PlayThrough.Run("rush-week")` with `Weather.Recorded(1)` and expect `result` pass.
  6. Run `Installer.ReloadSeason("fixture-3day")` recorded and expect pass.
  7. Print `elapsed=`. Remove the stack on every exit.
- `ci/gate.sh` -- `suite_install` also runs `ci/ipm-test.sh`. Update `tests/ci/repo.test.sh` only if it pins that body.
- `tests/ci/package.test.sh` (new). It checks:
  - module Version = `Config.VERSION`, `NoTransaction` 1, exactly one Resource;
  - the FileCopy source folders = the folders of `src/OcuRush/` minus `TESTONLY` (read from `Installer.cls`), plus `content/` and `web/`;
  - nothing names `Test` or `ocurush-test-probe`;
  - the Invoke args;
  - `ipm-compose.yml`'s image = the Dockerfile's `FROM`;
  - `ci/ipm-test.sh` pins the M1 URL and SHA-256.
- `content/rush-week/playthrough.json`, `content/fixture-3day/playthrough.json` -- regenerate on fresh stacks (the engine hash changes).
- `docs/handoff/platform-facts.md` -- add `## IPM (measured, Story 8.1)` with M1 to M6, outside the tracker section.

**Acceptance Criteria:**
- Given `module.xml` at the root (IPM 0.10.11, installed in `SC`), when `bash ci/ipm-test.sh` runs the README's IPM command on a fresh base-image stack with IPM, then `Run` executes at `$TLevel` 0. The `BI.Late` classes compile after the Installer. Health answers 200, and Rush Week's and fixture-3day's play-throughs pass in recorded weather.
- Given that install, when the command runs a second time, then the compared state is identical.
- Given the package (DW-115), when it is installed, then no `OcuRush.Test` class, no Test file and no `/ocurush-test-probe` exist. `tests/ci/package.test.sh` fails when `module.xml` copies `Test/` or misses a source folder.
- Given a package install (DW-231), when it finishes, then no `ocurushviewer` user or role exists, `ViewerState` read OK (DW-243), and no output names the viewer password. The Docker `local` install still makes the viewer (`ci/install-test.sh` rc 0).
- Given DW-45, when `Run` is called in another namespace, in a transaction, with UnknownUser holding `%All`, or with no web port, then it stops before any step with plain words. The Docker and IPM installs print the `Classes:` line, and the gateway calls the stored web port.
- Given a last-day miss (DW-224), when the re-advance is refused `season-over`, then `Ready` passes once the scene leaves `raising`, and the warm-up line prints the re-advance count.
- Given a warm-up whose first game misses a scene for the scene time (DW-237), when `StepWarm` runs, then it plays once more and passes, saying so. A second miss fails, naming both.
- Given the Docker path, when `ci/install-test.sh` runs, then it passes and its `elapsed=` stays within AD-17's 180 s budget.

## Spec Change Log

Implement pass 1 (details the spec left open; no acceptance criterion changed):
- Public text: the README's `## Install with IPM`, the `Viewer: none (package install; sign in to the dashboard with an account of this instance)` line and the closing line use the spec's words. The closing line reads `Dashboard: open <link> on this instance's web port and sign in with an account of this instance that may open /csp/sc.` The namespace refusal reads "...it installs into the namespace SC and this session is in the namespace <ns>, so run it in the namespace SC; nothing was changed."
- `Installer.SystemFacts` reads UnknownUser's roles with SQL on `Security.Users` in `%SYS`, not `Security.Users.Get`: `OcuRush.Test.Boundary` flags a `Security.*` class call in any class outside `OcuRush.Product`. `Config.Startup.Get` is not flagged.
- `StepConfig(root, profile, package = 0)` takes the flag as a third argument and `Run` passes it to that step only; the other steps keep `(root, profile)`. `Config.StoreInstance(webPort, package)` stores both keys.
- `Gateway.Rest` calls the stored web port, unless the class sets its own `PORT` (the two doubles that set `PORT` = 1 keep failing in transport). `Gateway` gains no member.
- `PlayThrough.Ready` accepts `season-over` from the re-advance whatever the day: the advance gives that refusal only on the season's last day.
- `StepWarm` sums `probe.reraised` of the game that passed. A replay plays a second real game; the first fault is printed whole after `; played again after: `. `PlayThroughGameDouble` gains the modes `not-raised-once` and `not-raised`.
- `ci/readme-block.sh [README [name]]` takes the block name as its second argument. `ci/ipm-test.sh` prints `elapsed=<first install seconds>` and `second=<second install seconds>`; `tests/ci/package.test.sh` runs each module check also on a copy that breaks it. `ci/gate.sh`'s install suite runs `ci/install-test.sh` and then `ci/ipm-test.sh`; `tests/ci/repo.test.sh` pins that line.
- A copy of the tracked files made on macOS holds `._` files that the class loader reads as classes; `ci/ipm-test.sh` makes its `tar` with `COPYFILE_DISABLE=1`. The loader itself is unchanged.
- Rule 19 note: with the transaction clause of `PreflightWords` made unreachable, `TestPreflightRefusesEachCase`'s `Run` inside a transaction runs the real install, which rotates the service user's password outside the rolled-back transaction; the mutation left its throwaway stack with a failing credential until the installer ran again. The test is red as required; a green tree never reaches that call.
- Review pass 1: `Installer.SystemFacts` read UnknownUser's roles as a `$ListBuild` list (a `SELECT` of `Security.Users.Roles` returns the logical value), so the `%All` clause never fired on a real instance; it now converts a list with `$ListToString(roles, ",")`. `ci/ipm-test.sh` gained step 1b (UnknownUser given `%All`, the install refused before any step, the roles put back), which pins it on the real surface. Test-only additions: `PlayThroughGameDouble` mode `other-fault` and `TestAnotherFaultIsNotPlayedAgain` (unit total 768 -> 769); `TestPreflightRefusesEachCase` rolls its transaction back on every path. `ci/ipm-test.sh`'s cleanup always runs `down` and the state check asserts the kit's row-count lines.
- Harness: a foreground call that passes 180 s is moved to the background whatever `timeout` says; long runs were waited on in short foreground loops, never detached.

## Review Triage Log

### 2026-12-12 — Review pass
- verdicts: 40 findings — high 0, medium 3, low 34, false 3, maybe-false 0; routes: patch 10, reject 30, defer 0
- findings:
  - Blind Hunter
    - `[low]` `[reject]` README's IPM section does not say how IPM is loaded or where `ocurush` comes from — the section's words are the spec's P1 (veto window) and registry publication is an owner action item (Design Notes (3)); 8.3 owns the README.
    - `[low]` `[reject]` the README command is never tested against a registry and `module.xml` has no Author, License or SystemRequirements — D7 fixes the test's filesystem repository; publishing is owner-only; metadata is not an AC and adding it is outside this story.
    - `[low]` `[reject]` no uninstall handling — not in the intent; a Docker install has none either; not met in everyday use of a judge's install.
    - `[low]` `[reject]` the README's dashboard section describes only the Docker viewer — the spec hands that text to 8.3 ("README consequence for 8.3").
    - `[low]` `[reject]` preflight refuses an instance with no private web server — the matrix row says port 0 or the web server off stops the install.
    - `[false]` `[reject]` the warm-up replay starts a second game with no reset — `PlayThrough.Game` begins with `Reset` (`Set tFault = ..Reset(record)`), so the second game starts clean.
    - `[low]` `[patch]` `TestPreflightRefusesEachCase` runs `Run` in a transaction with no guard — patched: the calls sit in Try/Catch and the transaction is rolled back on every path.
    - `[low]` `[reject]` `Gateway.Rest` decides "own PORT" by value, and the stored port is read once at install — the spec stores `webPort` at install and makes `PORT` the default only.
    - `[low]` `[reject]` `names_no_test` greps the bare word Test, and `module.xml` is not parsed — it works for the module as it is, and the mutation copies show it red; no named harm.
    - `[false]` `[reject]` the spec's `## Auto Run Result

Status: done
Blocking condition: none

**Summary.** Story 8.1 adds the IPM package: a root `module.xml` (one Resource, the installer; `NoTransaction`; a `FileCopy` for each source folder but `Test`, plus `content/` and `web/`; an `Invoke` of `Installer.Run(${mgrdir}ocurush/, local, 1)` in Activate/After). `Run` gains `package`, a `Preflight` (namespace, transaction, `%All` on UnknownUser, web server and port) that stops before any step, the `Classes:` report of classes with no file, the stored `webPort` (the gateway calls it) and `package` flag, a package install that makes no viewer, and a warm-up that counts re-advances and replays once after a missed scene. `ViewerState` reports a failed read. `PlayThrough.Ready` accepts the last day's `season-over` refusal. `ci/ipm-test.sh` runs the README's IPM command on a throwaway base-image stack.

**Files changed.**
- `module.xml`, `ci/ipm-compose.yml`, `ci/ipm-test.sh`, `tests/ci/package.test.sh` (new): the module, its stack, its test and its static checks.
- `src/OcuRush/Install/Installer.cls`: `TESTONLY`, `Run(package)`, `Preflight`, `PreflightWords`, `SystemFacts`, `OrphanClasses`, `ClassesLine`, `StepConfig`, `StepViewer`, `ClosingLines`, `StepWarm`, `Reraised`.
- `src/OcuRush/Engine/Config.cls`, `Product/Gateway.cls`, `Product/Security.cls`, `Product/Viewer.cls`, `Engine/PlayThrough.cls`: the web port and package flag, a status from the viewer and role reads, the last-day refusal.
- `src/OcuRush/Test/*` (Installer, Viewer, Gateway, Advance, WarmUp, PlayThroughGameDouble, ApiCase, ServiceUser, new ViewerReadDouble): nine planned tests plus `TestAnotherFaultIsNotPlayedAgain`.
- `README.md`, `ci/readme-block.sh`, `ci/gate.sh`, `ci/install-test.sh`, `tests/ci/workflow.test.sh`, `tests/ci/repo.test.sh`, `docs/handoff/platform-facts.md`, both `content/*/playthrough.json`.

**Review.** 40 findings, none high: 10 patched (3 of them medium, two root causes), 30 rejected with their reasons in the triage log, none deferred. The Verification Gap layer found that the `%All` clause could not fire: `SystemFacts` read UnknownUser's roles as a `$ListBuild` list, so `%All` never matched on a real instance. Patched in `SystemFacts`, and pinned on the real surface by a new step 1b of `ci/ipm-test.sh`. Follow-up review recommended: true (two medium root causes patched). The unverified risk: the stored web port is compared with the instance's own only on a stack whose port is 52773.

**Verification (final tree).**
- Unit: declared 769, passed 769 (759 before, 9 planned tests and one added in review), in seven batches on a fresh uncapped stack. Hermeticity: `Installer Viewer WarmUp Advance` forward 66 of 66, reversed 66 of 66, each on a fresh stack.
- `ci/ipm-test.sh` rc 0: first install 50 s, second 21 s, state identical (178 lines: classes, web apps, users, roles, config keys and values, production items, kit counts). The USER install and the `%All` install stop before any step. Rush Week passes in 81 s (5 games) and fixture-3day in 42 s (3 games), recorded weather; health 200.
- Package contents: 0 `OcuRush.Test` classes, no `src/OcuRush/Test` folder, no `/ocurush-test-probe`, the 4 `BI.Late` classes compiled, no viewer user or role (state read OK), package flag 1, web port 52773.
- `ci/install-test.sh`: `elapsed=73` on the base tree, `elapsed=71` on this one (same host); it prints `Classes: every OcuRush class has its file`.
- `Warm:` lines. Normal: `Warm: one game of rush-week played in 19.7 s (re-advances 0); new game, run 2, at the starting fingerprint`. Replay (`TestAMissedSceneIsPlayedOnceMore`): the same shape ending `; played again after: The scene double-1 (supplier, day 1) failed: <the NOISSUETEXT words>`. Two misses fail the step naming both (`TestASecondMissFailsTheStepWithBothFaults`); another fault is not replayed (`TestAnotherFaultIsNotPlayedAgain`).
- Gates: `fixture-3day` (test profile) advanceToReady max 2.036 s, clickToApplied max 0.255 s, reset max 0.346 s; `rush-week` (local, 2 CPUs) 2.083 s, 0.300 s, 0.486 s; both passed first time. `ci/gate.sh content`, `shell` and `paths` PASS. `tests/ci/package`, `workflow`, `repo` and `platform-facts` pass (7 of 7 facts).
- Mutations: recorded for AC1 to AC8 in `## Verification`; each was applied, seen red and reverted with the file's SHA-256 equal.
- Every `ocr-8-1-*` stack was removed; none is left.

**Residual risks and notes for the lead.**
- `ci/ipm-test.sh` is not in any workflow (brief). The hosted amd64 runner would need it as a separate step: network for the IPM download, `git`, `curl`, `tar`, `shasum` or `sha256sum`. amd64 is not measured.
- Public text (U-151, U-152): the spec's words are used; the lines the spec left open (the closing line, the namespace refusal) are recorded in the Spec Change Log.
- `SystemFacts` reads roles with SQL on `Security.Users` because `Boundary` flags `Security.*` class calls outside `OcuRush.Product`.
- The README's `zpm "install ocurush"` resolves only against a repository the judge points at the clone until the owner publishes the package (Design Notes (3), owner action).
- A stored web port other than 52773 is not pinned by a test (no stack here has another port).
- The engine hash changed (source under `src/OcuRush` outside `Test/`); both `content/*/playthrough.json` reports were regenerated by gate runs on the final tree.
