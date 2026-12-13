---
title: 'Story 8.1: The IPM package'
type: 'feature'
created: '2026-12-12'
status: 'done'
baseline_revision: '1c1733347c4c6b961380b326eb5c8ae9a27fc318'
baseline_commit: '1c1733347c4c6b961380b326eb5c8ae9a27fc318'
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

### Review Findings

Code review 2026-12-12 (first full review; layers: blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor, all on the session's model; plus the reviewer's own Rule 2 and runtime checks on throwaway stacks `ocr-8-1cr-ipm` and `ocr-8-1cr-u1`, both removed). 35 raw findings (32 from the layers, 3 the reviewer's), 10 entries after grouping: 0 high, 4 medium, 6 low; 8 patched, 2 ledgered; 21 raw findings rejected (appendix; the two false parts of blind-hunter's "stale records" row are listed there too).

- [x] [Review][Patch] (medium, Rule 2, reviewer) The last-day test repeated 14 of its sibling's 20 lines although the spec says it extends `TestThePlayThroughAdvancesAgainWhileASceneIsRaising`: both now call one helper, `RaisingDayIsWaitedFor(day)` [src/OcuRush/Test/Advance.cls:381] -- fix-risk low (test only; `Advance` 37/37, the AC6 mutation re-run red).
- [x] [Review][Patch] (medium, edge-case-hunter + blind-hunter) A replayed warm-up turned the Docker gate red: each game of `StepWarm` starts with a new game, so after a replay the `Warm:` line's run is one higher, while `ci/install-test.sh` required `run 2`/`3`/`4` with the optional `; played again after:` suffix (that combination cannot occur); `TestTheWarmUpPlaysAGameAndLeavesTheStart` required run + 2 and no suffix. Now each pattern takes `run N` without the suffix or `run N+1` with it, and the unit test one more run with the suffix [ci/install-test.sh:217,511,562; src/OcuRush/Test/WarmUp.cls:189] -- fix-risk low (patterns checked against the four line shapes; `WarmUp` 9/9).
- [x] [Review][Patch] (medium, verification-gap) The stored web port's source was not pinned: `TestThePackageFlagAndWebPortAreStored` took its expected port from the stack's own install through the same `StepConfig`, and every stack's port is 52773, `Gateway.PORT`, so a `StepConfig` that stored a fixed port passed. New `OcuRush.Test.InstallerFactsDouble` (its `SystemFacts` reports 41234); the test asserts `StepConfig` stores that port [src/OcuRush/Test/Installer.cls:356; src/OcuRush/Test/InstallerFactsDouble.cls] -- fix-risk low.
- [x] [Review][Patch] (low, reviewer, measured) "nothing was changed" was false on the IPM path: after the refusal in USER, `OcuRush.Install.Installer` is compiled in USER, `zpm "list"` there shows `ocurush 0.1.0`, and `mgr/ocurush/` holds `src` (9 folders), `content` and `web` (1,668 KB). The clause is removed from the four `PreflightWords` refusals; the first words already say the install stopped before any step [src/OcuRush/Install/Installer.cls:124-134] -- fix-risk low; public text, listed for the veto window.
- [x] [Review][Patch] (low, acceptance-auditor + verification-gap + edge-case-hunter) The replay took the `NOISSUETEXT` words anywhere in the fault, so a day that stayed at dayStart, whose fault quotes each scene's message (`PlayThrough.SceneStates`), was replayed too; the matrix says any other fault fails at once. The fault must now hold `") failed: "` and the words, as a scene's own fault does; the double's `other-fault` returns such a day fault, so `TestAnotherFaultIsNotPlayedAgain` pins it [src/OcuRush/Install/Installer.cls:510; src/OcuRush/Test/PlayThroughGameDouble.cls:47] -- fix-risk low.
- [x] [Review][Patch] (low, verification-gap) `TestPreflightRefusesEachCase` would run a real install inside its transaction if `Run` stopped calling `Preflight` (the password rotation outlives the rollback). `Run` is now given a scratch root whose one class file cannot load, and the test asserts that its refusal names the transaction [src/OcuRush/Test/Installer.cls:293-310] -- fix-risk low (mutation red, no step ran, `Gateway` 18/18 after on the same stack).
- [x] [Review][Patch] (low, blind-hunter) Records: `ci/install-test.sh`'s header names the `Classes:` check and the replayed `Warm:` form; `tests/ci/package.test.sh`'s `Needs:` line names the tools it uses [ci/install-test.sh:17-23; tests/ci/package.test.sh:12] -- fix-risk low.
- [x] [Review][Patch] (low, reviewer) Platform facts M3 said a `.tgz` made by `zpm "package"` re-runs the installer; the measured fact is that making it runs the Activate phase [docs/handoff/platform-facts.md:422] -- fix-risk low.
- [x] [Review][Defer] (medium, blind-hunter) A package install serves `/ocurush` and `/ocurush/api` without sign-in on the instance's own web port, which may face the network; AD-13 allows the routes, but neither the package's closing line nor the README's IPM section tells the judge [src/OcuRush/Install/Installer.cls:403-420; README.md:35] -- deferred: DW-246, routed to 8-3-the-readme (in-epic README; the words are a veto-window item).
- [x] [Review][Defer] (low, acceptance-auditor) The test-only folder is named in three places: `Installer.TESTONLY`, `PlayThrough.SOURCESKIP` (the engine hash) and `ci/content-gate.sh`'s host hash; the spec says it is defined once [src/OcuRush/Engine/PlayThrough.cls:99; ci/content-gate.sh:198] -- deferred: DW-247, wontfix-accepted (`Boundary` forbids Engine reading Install, and the shell hash is the content gate's authority).

**Rejected** (one line each):
- (low) `ViewerState` and `DeleteViewer` read a `Security.*.Exists` error as "does not exist" (acceptance-auditor): theoretical for their callers (the installer, the tests, `ci/ipm-test.sh`, all with full security rights); a fix branches on error codes. DW-243 residual.
- (false) The viewer password ships in the package's files (acceptance-auditor, blind-hunter): no account holds it on a package install (`viewer-users=0`, `viewer_grants`); the literal is the `local` Docker path's parameter in the one installer's source, which the spec's `FileCopy` of `Product/` ships. A two-argument `Run` on a package instance is called by nothing.
- (low) The timed first install follows step 1b's refused attempt in SC (acceptance-auditor, blind-hunter): a true first install into a fresh SC was measured in review: 54 s, `Activate SUCCESS`, the `Classes:`, `Viewer:` and closing lines right; reordering the script is no direct correction.
- (false) The spec says `done` while the tracker says `review` (acceptance-auditor, blind-hunter): the frontmatter is build-auto's machine state.
- (false) The Auto Run Result says 769 tests (blind-hunter): it reports the implement pass; the QA block records 770.
- (low) `ViewerState` never meets a failed `RolePrivileges` read in a test (verification-gap): decided in the implement review's triage; no bad outcome today. DW-243 residual.
- (false) `TestOnlyTheLocalProfileMakesTheViewer` relies on the package flag being 0 (verification-gap): it is the test stack's install state, and the one test that changes it puts it back on every path.
- (spec-bound) `ci/ipm-test.sh` copies untracked files too (verification-gap, edge-case-hunter): the spec names `git ls-files -co --exclude-standard`.
- (low) A disabled UnknownUser is not refused (edge-case-hunter): the contest image has it enabled (M2); a new clause is new public text.
- (low) An HTTPS-only private web server, or a CPF port not yet restarted, is not refused (edge-case-hunter): the install's own warm-up then fails loudly.
- (low) `OrphanClasses` ignores `%SQLCODE` (edge-case-hunter, blind-hunter): the installer's query of its own dictionary; a fix adds a branch and words.
- (low) Sessions outside the timed installs in `ci/ipm-test.sh` are unbounded (edge-case-hunter): a hang needs IPM to wait on input.
- (low) `ci/ipm-test.sh`'s `state()` writes `$List` role values raw (edge-case-hunter): both reads take the same form; no role name of the stack breaks a line.
- (low) `tests/ci/package.test.sh` reads the folders from the disk (edge-case-hunter): a leftover folder gives a false red only.
- (spec-bound) A replay's `Warm:` line counts only the game that passed (blind-hunter): the Spec Change Log decided it; the first fault is printed whole.
- (low) `Security.EngineAccessState` and `ServiceUser.CredentialAccessState` swallow read errors (blind-hunter): pre-existing test-support reads by privileged callers.
- (low) `no_ipm_file_in_the_repository` matches `zpm*.xml` only (blind-hunter): IPM is downloaded into a `mktemp` folder, never the tree.
- (not a finding, measured) A stale stored web port: the player gets 500 "The server could not answer.", the engine log row names "The product at 127.0.0.1:52999 did not answer GET ...", health stays 200, and the IPM command run again stores the instance's port.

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
    - `[false]` `[reject]` the spec's `## Auto Run Result` still reads ready-for-dev — the finalize step rewrites it; a fix is an edit of this build's spec.
    - `[false]` `[reject]` the `content/*/playthrough.json` files are missing from the diff — they were left out of the review diff on purpose; the content gate checks their hashes (`PASS content`).
  - Edge Case Hunter
    - `[low]` `[reject]` an install in USER leaves the Installer class and the copied files although the text says nothing was changed — the words describe what `Run` did; the matrix pins that no step runs and no web application exists.
    - `[low]` `[reject]` same root cause as the Blind Hunter's README and registry rows (the test installs through a pre-registered filesystem repository).
    - `[low]` `[reject]` same root cause as the Blind Hunter's uninstall row.
    - `[low]` `[reject]` a second game that throws leaves the first fault as the step's text — `Game` returns its faults as a status and never throws a runtime error past its own Catch; no path shown.
    - `[low]` `[reject]` `%All` reached through a granted role passes the preflight — the matrix row says "Roles contains `%All`".
    - `[low]` `[reject]` same root cause as the Blind Hunter's stored-port row.
    - `[low]` `[patch]` `ci/ipm-test.sh` skipped `down` when no container existed, leaving a network or volume — patched: the cleanup always runs `down -v`.
    - `[low]` `[reject]` an upper-case `.CLS` file would be reported as having none — no such file exists and the convention is `.cls`; the fix would change engine source and the reports for no reachable case.
    - `[low]` `[patch]` same root cause as the Blind Hunter's transaction row (no Try around TStart).
  - Verification Gap
    - `[medium]` `[patch]` `SystemFacts` is verified only on a default stack — confirmed, and worse: the new real-surface check found that the `%All` clause never fired (the roles came back as a `$ListBuild` list). Patched: `SystemFacts` converts the list; `ci/ipm-test.sh` step 1b gives UnknownUser `%All` and expects the refusal; mutation recorded. A stored port other than 52773 stays unpinned (see residual risks).
    - `[medium]` `[patch]` the replay is pinned against "never replays" only — patched: `PlayThroughGameDouble` mode `other-fault` and `TestAnotherFaultIsNotPlayedAgain`; mutation recorded.
    - `[low]` `[reject]` only the first read of `ViewerState` is covered by the failed-read test — the other reads would need an injectable failure; the status is set in the one Catch that all reads share.
    - `[low]` `[patch]` AC8 has no mutation line — recorded (the `Classes:` check of `ci/install-test.sh`).
    - `[low]` `[patch]` the AC5 mutation recorded is not the one the spec promised — recorded the promised one: the `Classes:` line dropped makes `install-test.sh` red (the unit test pins `OrphanClasses` and `ClassesLine`, not the `Write`).
    - `[low]` `[patch]` `TestPreflightRefusesEachCase` is not self-contained (no Try) — same patch as the Blind Hunter's transaction row; the live-instance preconditions (no `%All`, web server on) are the stack's own.
    - `[low]` `[reject]` tests restore a config key by writing the value they read — on an installed stack the keys exist; the default path is pinned by the `WebPort()` default.
    - `[low]` `[reject]` the last-day and orphan tests have no Try around their toggles — the calls return statuses; the orphan test pre-deletes its scratch class.
    - `[low]` `[reject]` no hosted CI step for `ci/ipm-test.sh` — the lead's brief says not to add it in this story.
    - `[low]` `[reject]` new scripts have mode 100644 — their siblings (`bounded.sh`, `playthrough-report.sh`) do too and `gate.sh` runs them with `bash`.
    - `[low]` `[patch]` the state comparison does not assert a kit-count line — patched: `ci/ipm-test.sh` fails when the state holds no `<file>.csv SC_Data.` line.
  - Intent Alignment (descriptive; its nine divergences)
    - `[low]` `[reject]` how `ocurush` is found on a judge's instance — same root cause as the registry row.
    - `[low]` `[reject]` IPM must be in the `%SYS` plus global-mapping state — M1 records it; the README text is P1's.
    - `[low]` `[reject]` `TESTONLY` is read by a shell check only — the spec makes it the one definition that 8.2 reuses.
    - `[medium]` `[patch]` `%All` and web-port clauses are not exercised end to end — same root cause as the first Verification Gap row (the `%All` path is now exercised through `zpm`).
    - `[low]` `[reject]` the USER attempt leaves what IPM compiled — same root cause as the Edge Case Hunter's USER row.
    - `[low]` `[reject]` the last-day miss is tested at `Ready`, not a whole game — the spec's test names `Ready`; the play-throughs of `ci/ipm-test.sh` and the content gates play whole games.
    - `[low]` `[reject]` the warm-up miss is tested with a double that does not play — the second game is the engine's real one; the AC names the line and the replay.
    - `[low]` `[reject]` the IPM surface is run only by `ci/ipm-test.sh` — by design; it passed in this pass (rc 0).
    - `[low]` `[reject]` the gateway's port change is limited to the base class — the doubles that set their own `PORT` are meant to fail in transport.

## Design Notes

**Governing decisions:** AD-15 (one installer; IPM runs it outside the install transaction; the clean-clone test runs the README's exact IPM command), AD-12 (throwaway stacks, gate), AD-13 (security, viewer), AD-18 (profiles; nothing else differs between them), AD-17 (install budget), AD-19 (recorded weather in gates), AD-7 (play-through). No AC contradicts an AD Rule.

**For the lead (Rule 20; the spec does not amend the spine):**
- (1) The Stack row "IPM 0.10.11, installed in namespace `SC`" holds for the package. IPM itself loads only in `%SYS` with `enable -map -globally` on this image (M1).
- (2) AD-13's viewer sentence describes the Docker `local` install. A package install makes no viewer (P2, veto window).
- (3) Owner action item: publishing `ocurush` to the community registry is owner-only. Until then the README's `zpm "install ocurush"` works only against a repository the judge points at the clone.

**Consumes:** `Installer.Run` and its steps (1.2 to 7.2), `PlayThrough` and the re-advance (2.7, 6.2c), `Viewer` (7.1). **Consumed-by:**
- 8.2 reuses `TESTONLY` for the images (DW-46).
- 8.3 writes the README around the `ipm-commands` block and states the package viewer rule.
- The clean-clone test (8.3) runs `ci/ipm-test.sh`.

Integration ACs: AC1 (`zpm` reads `module.xml` and runs `Run`; observable as the installed game answering health 200 and passing its play-throughs) and AC4.

**Ledger inbox:** DW-45 by AC5, DW-115 by AC3, DW-224 by AC6, DW-231 by AC4, DW-237 by AC7, DW-243 by AC4. Nothing is declined.

**Extend, don't copy:**
- `ipm-test.sh` takes its checks from `install-test.sh` (health, viewer state, idempotency). Its helpers are inline there, so it copies the few it needs; it does not build a shared library (8.3 may).
- `ViewerReadDouble` follows the `*Double` subclass pattern.
- The last-day test extends `TestThePlayThroughAdvancesAgainWhileASceneIsRaising`.
- `PreflightWords` is pure, like `WeatherLine` and `ObjectsLine`.

### Measured (plan stage, arm64 Mac; throwaway stacks `ocr-8-1p-ipm`, `-ipm2`, `-nonet`, all removed; for the platform facts)

- **M1. IPM.**
  - Source: `https://github.com/intersystems/ipm/releases/download/v0.10.11/zpm-0.10.11.xml`, 1,580,211 bytes, SHA-256 `9dcb6a893183e70ad4d128921ef356adece9994c0773bef595de541e7e9599a4`, MIT.
  - Loading it into `SC` (or `USER`) fails: 177 classes compile, then IPM's own module registration gives `ERROR #5770` and SQLCODE -30 on a `%IPM` table from embedded SQL.
  - Loading it in `%SYS` with `$System.OBJ.Load(file,"ck")` works in 12.3 to 13.0 s. `zpm "enable -map -globally"` then takes 0.4 to 0.8 s, after which `zpm "version"` in SC reads 0.10.11.
  - The load needs no network beyond the download (it worked under `network_mode: none`). The download comes from GitHub at test time. amd64 is not measured (inference: same image, same recipe).
  - The image already lists the product's own IPM modules in SC. That blocks nothing.
- **M2. Base stack.** `image:` set to the pin; healthy in 6 s with the production running. UnknownUser is enabled with no roles. `Config.Startup.Get` gives WebServer 1, WebServerPort 52773. `$System.CSP.GetPort()` does not exist.
- **M3. Transaction and root.**
  - `<Invoke>` has Class, Method, Phase/CustomPhase, When, CheckStatus (deprecated) and Arg, with no transaction control.
  - Activate/After runs at `$TLevel` 1 under a plain `zpm "load"`. It runs at 0 with `<Defaults><Parameter Name="NoTransaction">1</Parameter></Defaults>` (this also holds in a package and for `install`), with `-DNoTransaction=1`, or under a JOB.
  - The invoked method's `Write` lines show in zpm. A failed status shows `Activate FAILURE` / `ERROR!`. `iris session` exits 0 either way.
  - `${root}` is the folder itself under `load <dir>` and under a filesystem-repo `install`, and `/usr/irissys/ipm/<name>/<ver>/` under a `.tgz`.
  - `zpm "package"` reruns Activate (the whole installer). With only the Installer resource, the archive held only that class, because IPM re-exports resources under `src/cls/`.
  - The FileCopy draft packaged src (no Test), content and web as 321 KB. On a fresh container, `load` of it took 48.1 s, IPM compiled only the Installer, 131 OcuRush classes resulted with no Test, health was 200, and the warm-up passed.
- **M4. Timing.**
  - First install 49 to 51 s and second 20 to 22 s, both with the state identical (class list checksum, web apps, users, config keys, the five items).
  - A bare `PlayThrough.Game` in live weather faulted on a design rule, a day with three problems. In recorded weather it passed in 16.2 s. So the test plays in recorded weather (AD-19).
- **M5. Where Test is used.** Only `ci/install-test.sh` (Docker `local`) calls `OcuRush.Test` outside unit tests: `ServiceUser.LogHoldsPassword`, `Production.WorkflowRoleInstalled` and `SynchDouble`. So `Run` keeps loading `Test/` when it is present, and the package leaves the folder out.
- **M6. DW-237 against DW-224.**
  - DW-224's path is a different message ("...again failed: The season is over...").
  - DW-237's text (`NOISSUETEXT`) is `Advance.Settle` failing a scene that is still `raising` 10 s after phase 1. That happens when phase 2 keeps missing on every re-advance, when re-advances are slow on a loaded host, when the first advance takes 10 s or more (DW-222 shows a 6 s first advance), or with two issues for one scene.
  - The re-advance cannot close those paths, and no limit may rise. So the warm-up, which is not a gate, plays once more.

### Decided in-stage

- **D1. The package layout:** FileCopy to `${mgrdir}ocurush/` (M3). The game then does not depend on the clone. The kit's work folders (`Kit.WorkDir` = the same `mgr/ocurush/`, subfolders `kit`, `load`, `season`) are not FileCopy targets, so a reinstall keeps them.
- **D2. `package` is an argument, not a profile.** AD-18's three profiles keep their config. The flag only selects the viewer and the closing line, and it is stored in config so that steps keep `(root, profile)`.
- **D3. The preflight's "in a transaction" clause** makes AD-15's "outside IPM's install transaction" checkable. Removing `NoTransaction` turns `ci/ipm-test.sh` red.
- **D4. U-140, last day.** `Advance` reruns phase 2 before `Refusal`, so a `season-over` refusal on the last day comes after a fresh phase 2. `Ready` treats it like `day-in-play` and keeps polling. It passes once the scene has left `raising`, and the scene time still fails one that never does. This is U-140's acceptance. Days 1 and 2 already behave this way.
- **D5. One replay for DW-237**, only for a `NOISSUETEXT` fault, and stated on the `Warm:` line. A gate never replays (U-113's "never rerun red to green" applies to gates). The warm-up exists to compile statements.
- **D6. "The fixture's play-through"** means both: Rush Week (the package's season) through `PlayThrough.Run`, and fixture-3day through `ReloadSeason`, in recorded weather.
- **D7. The README command is `zpm "install ocurush"`.** The test reaches it through a filesystem repository over the copied clone (M3), the only harness addition. `load <dir>` also works (M3) and is 8.3's choice to mention.

### Decided in-stage (veto window)

- **P1. Public text: the README's `## Install with IPM`.** It reads "Needs IPM 0.10.11 (InterSystems Package Manager) on a Supply Chain Orchestrator instance. In an IRIS terminal, in the namespace SC:" followed by the block. 8.3 may reword it around the block.
- **P2. Security: a package install makes no viewer (DW-231).** The other option, a password of its own, would have to be printed or stored somewhere: a new secret-handling path. On an IPM install the judge signs in to `/csp/sc` with an account of their own instance. The dashboard link stays.
  - README consequence for 8.3: the viewer and its password apply to the Docker install only. The IPM paragraph says to sign in with an instance account.
- **P3. The package's closing line and the `Viewer:` line** use the words in Tasks.

### Size

Six ledger items plus the package. This is one implement pass at the upper end. If the lead prefers, the proposed split is 8.1 (package, DW-45, DW-115, DW-231, DW-243) and 8.1b (warm-up, DW-224 and DW-237: `PlayThrough`, `StepWarm`, `WarmUp` and the `Advance` test), planned next. Both change the engine hash, so splitting means regenerating the reports twice.

## Verification

**Shared surfaces:**
- the `Warm:` line (`WarmUp.LINE`, `ci/install-test.sh` :197-224);
- the install's step lines (the new `Classes:` line, the package `Viewer:` line; the `install-test.sh` order checks and its second-run comparison);
- `ViewerState`'s signature (`Test.Viewer`, `install-test.sh` :482);
- `Gateway.PORT` users (`ApiCase`, `ServiceUser`);
- `readme-block.sh` (`install-test.sh`, `workflow.test.sh`);
- `gate.sh suite_install` (`repo.test.sh`);
- the engine hash (both `playthrough.json`);
- the unit total: 759 before, about 769 planned (Installer 3, Viewer 2, Gateway 1, Advance 1, WarmUp 2). The implement stage states the declared total.

Every test added or changed passes on a fresh environment, in either order.

Every command runs in the foreground with `timeout: 600000`, its output in a file under the session scratchpad. Stacks are named `ocr-8-1-*`, at most two at once, each removed by the run that started it.

**Commands:**
- (loop) `bash ci/stack.sh up 8-1 u1`, then one call per class: `OCR_UNIT_STACK=ocr-8-1-u1 OCR_UNIT_CLASSES='<c>' bash ci/unit-test.sh` for `Installer`, `Viewer`, `Gateway`, `Advance`, `WarmUp`, `Boundary`, `ServiceUser` and `ApiCase` -- expected: all passed.
- (loop) `bash tests/ci/package.test.sh`, `bash tests/ci/workflow.test.sh`, `bash tests/ci/repo.test.sh`, `bash tests/ci/platform-facts.test.sh` -- expected: pass.
- (loop) `OCR_STORY_KEY=8-1 bash ci/ipm-test.sh` -- expected: rc=0; record `elapsed=`.
- (once) `OCR_STORY_KEY=8-1 bash ci/install-test.sh` -- expected: rc=0, `elapsed=` recorded against the base tree's on the same host.
- (once) Fresh test-profile `ocr-8-1-cg`: `bash ci/content-gate.sh ocr-8-1-cg fixture-3day`; on a fresh `local`, 2-CPU `ocr-8-1-rw`: `bash ci/content-gate.sh ocr-8-1-rw rush-week`. Then `bash ci/gate.sh content` -- expected: `PASS content`.
- (once) The full unit gate on a fresh, uncapped `ocr-8-1-f1`, one call per class or batch, as in 7.2's list -- expected: declared = passed.
- (once) Hermeticity: `Installer Viewer WarmUp Advance` on a fresh stack, then the reverse order -- expected: all green.
- (once) `bash ci/gate.sh shell`, then `bash ci/gate.sh paths`, with no `ocr-*` stack up -- expected: PASS.

**Pinning mutations** (to run and record as `mutation:` lines):
- AC1: remove `NoTransaction` → `ipm-test.sh` red on the transaction refusal.
- AC2: `StepConfig` stores a timestamp key → the second-run comparison is red.
- AC3: add a `FileCopy` of `Test/` → `package.test.sh` red.
- AC4: `StepViewer` ignores `package` → `TestAPackageInstallMakesNoViewer` red. The Catch no longer sets the status → `TestAFailedReadIsReported` red.
- AC5: drop each `PreflightWords` clause → `TestPreflightRefusesEachCase` red. The gateway uses `PORT` → `TestTheGatewayCallsTheStoredWebPort` red. Drop the `Classes:` report → `TestClassesWithNoFileAreReported` red.
- AC6: `Ready` accepts only `day-in-play` → the last-day test red. Drop the count → `WarmUp` `LINE` red.
- AC7: no replay → `TestAMissedSceneIsPlayedOnceMore` red.

Recorded (each applied, observed red, reverted; the file's SHA-256 equal before and after; run on throwaway stacks):
- mutation: AC1, `NoTransaction` and its `Defaults` removed from `module.xml` → `ci/ipm-test.sh` red: the first install in SC printed `ERROR!` with the installer's words about a transaction (level 1).
- mutation: AC2, `StepConfig` also stores `installedAt` = `$ZTimeStamp` → `ci/ipm-test.sh` red: the state after the second install differs on the line `config installedAt=`.
- mutation: AC3, a `FileCopy` of `src/OcuRush/Test/` added to `module.xml` → `tests/ci/package.test.sh` red (the folder check and the no-Test check).
- mutation: AC4, `StepViewer` reads the package flag as 0 → `TestAPackageInstallMakesNoViewer` red (the `Viewer: none (package install; ...)` line and the removal of the earlier viewer). `ViewerState`'s Catch no longer sets the status → `TestAFailedReadIsReported` red.
- mutation: AC5, each `PreflightWords` clause made unreachable (namespace, transaction, `%All`, web server) → `TestPreflightRefusesEachCase` red, four times. `Gateway.Rest` calls `..#PORT` → `TestTheGatewayCallsTheStoredWebPort` red. `OrphanClasses` names nothing → `TestClassesWithNoFileAreReported` red.
- mutation: AC6, `Ready` accepts only `day-in-play` → `TestThePlayThroughAcceptsTheSeasonOverRefusalOnTheLastDay` red (the day stays `raising`, a fault). The `Warm:` line without `(re-advances <n>)` → `WarmUp`'s `TestTheWarmUpPlaysAGameAndLeavesTheStart` red (it reads `LINE`).
- mutation: AC7, the replay condition made unreachable (`tGame = 0`) → `TestAMissedSceneIsPlayedOnceMore` red.
- mutation: AC5 (review pass), `SystemFacts` reports no roles for UnknownUser (the form of the defect found in review: the list value never matched `%All`) → `ci/ipm-test.sh` red at step 1b ("the install with UnknownUser holding %All did not end in ERROR!"). `Run` no longer writes the `Classes:` line → `ci/install-test.sh` red (the build log has no line 'Classes: every OcuRush class has its file').
- mutation: AC7 (review pass), the replay condition no longer requires the `NOISSUETEXT` words (any first fault is replayed) → `TestAnotherFaultIsNotPlayedAgain` red (two games asked for, and the error says two games faulted).
- mutation: AC8, `Run` no longer writes the `Classes:` line (the `install-test.sh` check added by this story) → `ci/install-test.sh` red, as above; the Warm line's pattern is pinned by the install's own `Warm:` line and `WarmUp`'s `LINE`.

**QA pass (files and tests; unit total 769 -> 770)** -- every mutation below was applied in the container only (a copy of the class loaded into the throwaway stack, the original loaded back after) or, for `ci/ipm-test.sh`, in the tree with a backup and a SHA-256 equal after; `git status --short` was unchanged by each.
- (QA) `ci/ipm-test.sh` (changed): `viewer_grants` reads, after each package install, that no user holds `OcuRushViewerRole`, no role has it among its granted roles, no web application matches it, and neither `ocurushviewer` nor `OcuRushViewerRole` holds an SQL privilege in `SC`, printing each count read and a positive control for each read (users holding `%All`, roles with granted roles, applications matching the player role, the engine role's SQL privileges); step 4b makes a viewer as an earlier Docker install would and runs the command again, which removes it; step 1b names a transaction when `NoTransaction` is missing.
- (QA) `src/OcuRush/Test/WarmUp.cls` (changed): `TestTheWarmLineCountsTheReAdvances` (the sum of `Installer.Reraised` over a built record, and the step's line with the double's mode `reraised`). The declared total is 770.
- (QA) `src/OcuRush/Test/Installer.cls` (changed): `TestPreflightRefusesEachCase` calls `Run` inside its transaction only when `Preflight` refused there, so a missing transaction clause no longer runs the real install.
- mutation: U-151, `StepViewer` reads the package flag as 0 (the viewer is made on a package install) → `ci/ipm-test.sh` red at step 2 on the `Viewer:` line; `TestAPackageInstallMakesNoViewer` red.
- mutation: U-151, the package branch keeps its `Viewer: none (package install; ...)` text and then calls `EnsureViewer` → `ci/ipm-test.sh` red at the viewer-grant check alone: `viewer-role-holders=1 ocurushviewer` and `viewer-sql-privileges-OcuRushViewerRole=1 TABLE OcuRush_Store.Game SELECT`.
- mutation: U-151, the package branch keeps its text and grants `SELECT ON OcuRush_Store.Game` to `ocurushviewer` (no user, no role exists) → `ci/ipm-test.sh` red at the viewer-grant check on `viewer-sql-privileges-ocurushviewer=1` alone (it is the only line that differs).
- mutation: U-151, `StepViewer`'s package branch calls no `DeleteViewer` → `ci/ipm-test.sh` red at step 4b ("the third, over an earlier viewer install left a viewer grant behind").
- mutation: U-151 reverse (a Docker `local` install makes the viewer), `StepViewer` makes no viewer for `local` → `TestOnlyTheLocalProfileMakesTheViewer` red ("it makes the viewer and names the user and the role"); `ci/install-test.sh` also asserts the viewer's exact state and sign-in on a `local` install.
- mutation: AC4 (read), `ViewerState`'s Catch sets no status → `TestAFailedReadIsReported` red.
- mutation: AC5 (preflight on a real stack), the transaction clause of `PreflightWords` made unreachable (`tlevel > 99999`) → `TestPreflightRefusesEachCase` red (five assertions) and no install ran (no `Install:` line in the run's output; `Gateway` then passed on the same stack, so the service credential was not rotated).
- mutation: AC5 (UnknownUser list), `SystemFacts` keeps UnknownUser's roles as the `$ListBuild` value (no `$ListToString`) → `ci/ipm-test.sh` red at step 1b: "the install with UnknownUser holding %All did not end in ERROR!". No other read of a `Security.*` list property in the diff compares a list with a string: `ViewerState` and the other product reads use `Security.*.Get`, which returns comma texts; the tests' own state reads only compare two reads with each other.
- mutation: AC1, `NoTransaction` set to 0 in `module.xml` → `ci/ipm-test.sh` red at step 1b with "the install ran inside a transaction (module.xml must set NoTransaction)".
- mutation: AC2, `StepConfig` stores `installedAt` = `$ZTimeStamp` → `ci/ipm-test.sh` red: `config installedAt=` differs between the two installs.
- mutation: AC3, a `FileCopy` of `src/OcuRush/Test/` added to `module.xml` → `tests/ci/package.test.sh` red (2 of 19).
- mutation: AC5 (gateway), `Gateway.Rest` calls `..#PORT` → `TestTheGatewayCallsTheStoredWebPort` red.
- mutation: AC5 (orphans), `OrphanClasses` names nothing → `TestClassesWithNoFileAreReported` red.
- mutation: AC6 (last day), `Ready` accepts only `day-in-play` → `TestThePlayThroughAcceptsTheSeasonOverRefusalOnTheLastDay` red ("the play-through's wait for day 3 ends with no fault"; re-run by code review after the test moved into the helper `RaisingDayIsWaitedFor`).
- mutation: AC6 (count), `StepWarm` prints a count of 0 (surviving before QA: `WarmUp` stayed green) → `TestTheWarmLineCountsTheReAdvances` red; `Reraised` counts days instead of summing their `reraised` → the same test red on the sum. The `Warm:` line without `(re-advances <n>)` → `TestTheWarmUpPlaysAGameAndLeavesTheStart` and `TestAMissedSceneIsPlayedOnceMore` red.
- mutation: AC7 (replay), the replay condition `tGame = 0` (never) → `TestAMissedSceneIsPlayedOnceMore` and `TestASecondMissFailsTheStepWithBothFaults` red; the replay for any fault (the `NOISSUETEXT` words not required) → `TestAnotherFaultIsNotPlayedAgain` red.
**Code review pass (unit total unchanged at 770: one helper method and one double, no `Test` method)** -- each mutation was loaded into the throwaway stack `ocr-8-1cr-u1` only and the tree's class loaded back after; the tree was not changed by any.
- (CR) `src/OcuRush/Test/InstallerFactsDouble.cls` (new), `Test/Installer.cls`, `Test/Advance.cls`, `Test/WarmUp.cls`, `Test/PlayThroughGameDouble.cls`, `ci/install-test.sh` (changed): see `### Review Findings`. On one stack: `Installer` 16/16, `Gateway` 18/18, `WarmUp` 9/9, `Advance` 37/37, `Boundary` 19/19, then `Advance WarmUp Installer` in reverse order 62/62.
- mutation: AC5 (the web port's source), `StepConfig` stores `Gateway.#PORT` in place of the port `SystemFacts` read → `TestThePackageFlagAndWebPortAreStored` red ("it stores that port, not a fixed one").
- mutation: AC5 (`Run` checks first), `Run` no longer calls `Preflight` → `TestPreflightRefusesEachCase` red ("and writes no step line", "and names the transaction": the run stopped at the scratch root's class load, no step ran); `Gateway` 18/18 after it on the same stack.
- mutation: AC7 (replay only after a missed scene), the replay condition takes the `NOISSUETEXT` words anywhere in the fault again → `TestAnotherFaultIsNotPlayedAgain` red ("one game was asked for", "and does not say that two games faulted").
- AC8 (`ci/install-test.sh`'s `Warm:` patterns with a replay): no test run can force a replay in the Docker build; the three patterns were checked against the four line shapes (run N, run N+1 with the suffix: match; run N+1 alone, run N with the suffix: no match).
- Not pinned, and why: a stored web port other than 52773 answering for real. The test stack's instance has one HTTP listener (52773, with 1972, 2188 and 37101 not HTTP), so a unit test cannot dial a second live web port without restarting the instance on another port; `TestTheGatewayCallsTheStoredWebPort` stores port 1 and shows the call dials it and the error names it, and `TestThePackageFlagAndWebPortAreStored` shows `StepConfig` stores the instance's own port.

## Auto Run Result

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
