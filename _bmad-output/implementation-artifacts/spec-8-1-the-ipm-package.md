---
title: 'Story 8.1: The IPM package'
type: 'feature'
created: '2026-12-12'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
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

## Review Triage Log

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

## Auto Run Result

Status: ready-for-dev
Blocking condition: none

Planned only (halt after planning). Owner-facing items for the lead: P1 to P3 (veto window); the spine notes (1) and (2) under "For the lead"; the registry publication (3) as an owner action item; the optional split under "Size".
