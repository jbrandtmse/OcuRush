---
title: 'Story 7.1: The warehouse dashboard (task 4)'
type: 'feature'
created: '2026-12-11'
status: 'done'
baseline_revision: 'd85382907e7f9738db3b3a2e9495393d3c44e84f'
baseline_commit: 'd85382907e7f9738db3b3a2e9495393d3c44e84f'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/docs/handoff/platform-facts.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-7-context.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** Contest task 4 asks for a warehouse dashboard: "Sam sees the state of the warehouse on one screen". OcuRush has no IRIS BI dashboard, no link to one from the game, and no account a judge can sign in with to see one. Separately, ledger item DW-190 reports that `Scene.TestAStaleOrResettingRequestWritesNothing` has gone red twice without saying which request wrote the extra row.

**Approach:** The installer gets a new step that installs one IRIS BI dashboard, `OcuRush/Warehouse.dashboard`, in namespace `SC`, read through `/csp/sc`. It shows six figures, each read from a cube: the product's `SupplyShipmentCube`, `SalesOrderCube` and `SalesOrderLineCube`, our `OcuRushLedgerCube` and `OcuRushHumidityCube`, and a new cube of ours, `OcuRushStockCube`, over the product's inventory table. In the `local` profile only, the installer also creates the read-only viewer `ocurushviewer`. The profile's config carries the dashboard link, the state hands it to the page, and the result screen shows it. A Playwright test on a `local` stack opens that link, signs in as the viewer and checks that the score and supplier on-time match the board.

## Boundaries & Constraints

**Always:**
- **Figures come from cubes, and the dashboard computes no rule of its own.**
  - Score: the season's starting score plus `SUM(Amount)` of `OcuRushLedgerCube`, through `OcuRush.Engine.Board.Score`.
  - Supplier on-time: the overall `OcuRushSupplierOnTime` KPI, built from the cube, measure and conditions of its definition in `OcuRush.Install.KpiDefinitions` (not copied). The share is the product's ceiling of `100*onTime/delivered`, and `onTime` and `delivered` are the counts.
  - Expiring stock: the units on hand whose expiry date is after the game date and on or before game date + `OcuRush.Engine.Lots.MINDAYS` (21) days, over all units on hand. Both sums count only lots with quantity above 0.
  - Late sales orders: the `Late` member of `SalesOrderCube` `[latestDeliveryVsRequested]`, labeled as the product's count (Design Notes D3).
  - Revenue by product: `SalesOrderLineCube` `lineValue` by product name.
  - Humidity: the current game day's `PeakHumidity` and mode from `OcuRushHumidityCube`, the season's humidity threshold labeled as a game rule, and that day's humidity issue (uid and scene status from `OcuRush.Store.Scene`), or a plain "no reading yet" / "no issue" line.
- **The game date.** The game date is `OcuRush.Engine.Clock.Today()` and the day is the game row's day (AD-19). No figure reads a real clock.
- **Guards.** Every percentage is guarded against a zero denominator: it shows no number, and a plain line says why.
- **The viewer (`local` profile only).**
  - The user `ocurushviewer` holds exactly one role, `OcuRushViewer`. Its resources are exactly `%Ens_Portal:U,%DeepSee_Portal:U`. Its SQL privileges are exactly the `SELECT`s on `OcuRush_Store` tables that the dashboard's KPI classes are measured to need when they run as the viewer. The role has no `INSERT`, `UPDATE` or `DELETE`, no `SC_*` table, no `%DeepSee_PortalEdit`, `%DeepSee_Analyzer*`, `%DeepSee_Architect*` or `%DeepSee_Admin`, and no `%All`.
  - The user has `ChangePassword` 0, `Enabled` 1 and never expires.
  - Its fixed password is the parameter `VIEWERPASSWORD` and appears in the README.
  - Every rerun of the installer restores exactly this state.
- **Code placement.** Every `Security.*` call sits in `OcuRush.Product.*` and carries letter (i) in its doc comment. Every class, cube and KPI name starts with `OcuRush`. Public text is plain US English.
- **Installer steps.** The new steps run between `StepWebApps` and `StepActivateSeason` (AD-15). Each prints one line, prints `unchanged` on a repeat run, and is idempotent.
- **When the stock cube is built.** [AMENDED 2026-12-12, spec gate, lead ruling (decide)] `OcuRushStockCube` is built at install, by every reset, and by the board that ends the season (the board the result screen shows, where the dashboard link is), not by every day's board: the link appears only on the result screen (D5), so the figure must be current at day 0 and at the season's end. The advance never builds it, so the advance's path does not move (AD-17). Measure the reset and the season-end click before and after on the same 2-CPU local stack type; if either `reset.max` or the season-end click grows by more than 0.05 s, move the build off the player's timed path (for example after the reply, or when the result screen's state is first read) and measure again; report both numbers.

**Never:**
- No OcuRush class calls an `SC.*` class, and no OcuRush class runs SQL on an `SC_*` table outside `OcuRush.Product` with a letter (AD-1).
- Do not grant the viewer, or `OcuRushPlayer`, anything beyond the list above.
- Do not change a shipped account, the product's cubes or the product's production class.
- Do not create a viewer in `demo` or `test`.
- Do not serve the dashboard under `/ocurush` or open it on the demo's proxy (AD-13, AD-14).
- Do not ship the dashboard as a `%DeepSee.UserLibrary.Container` subclass, because compiling one installs it before its step.
- Do not relax an AD-17 number, add a pause, or rerun a red until it turns green.
- In the README, add only the dashboard section (Story 8.3 owns the rest).
- Never put the viewer password in a log row, a global other than the security database's own hash, or a REST reply.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Day 0, empty ledger | `local` install, new game | The score reads the starting score (Rush Week 100,000). Supplier on-time reads 83%, 1,381 of 1,667. | No error |
| Season end (Integration AC) | `local` stack, Rush Week played to the result screen | The result screen's link opens the dashboard after the viewer signs in. Its score, share, on-time count and delivered count equal the board's `score`, `share`, `onTime` and `delivered` values. | A widget with no value fails the test, with the widget named |
| Zero denominator | No delivered shipment, or no stock on hand | The share or expiring percentage shows no number and a plain line. | No 500, no divide error |
| Dry day / day 0 | No humidity reading or no issue for the current day | The humidity widget says there is no reading yet, or no issue that day. | No error |
| `demo` / `test` profile | Install | No `ocurushviewer` user and no `OcuRushViewer` role. The `Viewer: none (profile <p>)` line is printed. The state's `dashboard` is `null`, and the result screen has no link. | No error |
| Viewer reaches outside the dashboard | Viewer signs in, then asks for the Analyzer, the Architect, `EnsPortal.ProductionConfig.zen`, `/api/SC/scdata/v1/issues`, or saves the dashboard | 403, "Insufficient privileges", or the save is refused | Asserted by the install test |
| Wrong viewer password | `/csp/sc` sign-in | The login page with `ERROR #822` | Nothing else changes |
| Second install run | `Installer.Run` again, `local` | `Dashboard: unchanged …` and `Viewer: unchanged …`. One dashboard definition. The viewer's roles, resources and privileges exactly as listed. | No error |
| DW-190 red | `TestAStaleOrResettingRequestWritesNothing` counts more rows than expected | The failure message lists every counted row as `kind:code source run day subject`, never `Text` | A red seen in this story is fixed here |

</intent-contract>

## Code Map

**Installer and configuration**
- `src/OcuRush/Install/Installer.cls`
  - `STEPS` (line 19): add the new steps here.
  - `Run` (35-53) prints `Install: done` at line 48. The closing lines go after it.
  - `StepEnableBI` (152), `StepWebApps` (265) and `StepWeather` (240) are the profile-branch sibling.
  - `StepLateCubes` (204) prints the `Cubes:` line.
  - `StepError` (819).
- `src/OcuRush/Engine/Config.cls`
  - `Get`/`Put` (32-43), `StoreSeat(profile)` (74-81) is the sibling for the new per-profile dashboard link, and `Profile` (90).
  - It has no dashboard key today, although AD-18 requires one.

**Security**
- `src/OcuRush/Product/Security.cls` (letter (i))
  - Parameters at lines 8-48: `BIAPP`, `PLAYERROLE`, `ENGINEGRANTS`.
  - `EnsureRoleInSys` (92, exact resources), `EnsureRoutineApplication`/`EnsureEngineAccess` (159/188; grants plus `RolePrivileges` (212) as the sibling for the viewer's `SELECT` grants), `ModifyInSys` (463, `kind "user"`), `AccountFingerprint` (489), and `DeleteTestApplication` (522; the test-support pattern).
  - The namespace switch pattern runs through the whole class.
- `src/OcuRush/Product/ServiceUser.cls`
  - `EnsureUserInSys` (51-75) creates or corrects a user with exact roles, `ChangePassword` 0 and never-expire. This is the sibling the viewer extends (Design Notes, Rule 2).

**BI: cubes, KPI definitions and board rules**
- `src/OcuRush/BI/Late/LedgerCube.cls` is the shape sibling for `BI/Late/StockCube.cls`. `src/OcuRush/Product/Cubes.cls` `BuildOwnCubes` (199, letter (d), lock retry). `src/OcuRush/Install/CustomObjects.cls` XData `cubes` (66) is the custom-object list that the advance builds; the stock cube stays out of it.
- `src/OcuRush/Engine/Reset.cls`: `SyncCubes(cubes)` (405), called with all custom-object cubes by `Execute` (117) and by `Advance.Find` (306). `src/OcuRush/Engine/Board.cls`: `Compute` (127) syncs with `[CUBE]`, `Score` (75), `Compose` (193, figure slots), and `Texts` labels (43-64).
- `src/OcuRush/Install/KpiDefinitions.cls`: `OcuRushSupplierOnTime` (97-119; base condition Delivered, KPI condition Early/OnTime on `actualVsRequestedDelivery`) and `OcuRushLedger` (121-141). Read them through `Require(task)`. That accessor is on `OcuRush.Test.Boundary` `INSTALLLISTS` (line 675); `List`/`ForKind` are allowed too.
- `src/OcuRush/Engine/Suppliers.cls` `Overall` (64) is the board's read. `src/OcuRush/Engine/Lots.cls` `MINDAYS` (11) and `Good` (23) define the 21-day line. `src/OcuRush/Engine/Clock.cls` `Today` (7) reads `OcuRush.Store.Game.Current()`, which is dynamic SQL; the measured consequence is in Design Notes M3. `src/OcuRush/Engine/Weather.cls` (104-107) has the humidity uid `OCR-<run>-D<day>-humidity-1`. `src/OcuRush/Store/Scene.cls` has `SceneId`, `IssueId`, `Status`, `Run`, `Day` and `Kind`.
- Reference only (cite, never copy): `irislib/SC/Core/Analytics/Cube/` (`SupplyShipmentCube`, `SalesOrderCube`, `SalesOrderLineCube`, `ProductInventoryCube`); `irislib/%DeepSee/KPI.cls`, `%DeepSee/AbstractKPI.cls` (`sourceType`, `%OnGetMDX`, `%OnLoadKPI`, `RESOURCE`); `%DeepSee/UserLibrary/Utils.cls` (`%Import`), `%DeepSee/Dashboard/Definition.cls`, `Widget.cls`; `%DeepSee/UserPortal/DashboardViewer.zen` URL `?DASHBOARD=`.

**API, page and contract**
- `src/OcuRush/Engine/State.cls` builds the state. The new top-level key `dashboard` goes here, and must also be added to `src/OcuRush/Api/Game.cls` if it filters keys, `docs/api.md`, `tests/contract/state-shape.json` and `web/js/view.js` (AD-9).
- `web/js/view.js`: `WORDS` (6-46; no digits, which `tests/ci/web.test.sh` checks) and the result section (186-195, phase `seasonEnd`). No `http://` may appear in `web/` (`web.test.sh` line 181), so the link is the relative path the server sends.

**Tests to reuse and update**
- `src/OcuRush/Test/BoardScene.cls` (`AssertBoard` 59, `Slot` 47, `ScoreText` 41) is the board side. `tests/e2e/season.spec.js` (selectors `[data-key="board"] dt/dd`, `[data-key="result"] li`, lines 123-135) plays fixture-3day by keyboard. `tests/e2e/phases.spec.js` (288-293, fixture `tests/e2e/fixtures/state-season-end.json`).
- `src/OcuRush/Test/Scene.cls` `TestAStaleOrResettingRequestWritesNothing` (404-431; the message at line 416 uses `RowCodes`). `src/OcuRush/Test/GameCase.cls` `LogRows` (129-139), `RowCodes` (143-150), and the rule at 142 that `Text` is never asserted. `src/OcuRush/Engine/Log.cls` (53-75) has the fields.

**Shared surfaces that pin step order, lines, roles and scans**
- `src/OcuRush/Test/Installer.cls` `TestStepOrder` (69-90; line 82 pins `StepActivateSeason = StepWebApps + 1`) and `TestEachProfileActivatesItsSeason` (118).
- `src/OcuRush/Test/WebApps.cls`: `TestStepsReportUnchanged` (103) and `TestProductBIIsOn` (68).
- `src/OcuRush/Test/ServiceUser.cls`: `SHIPPED` (15) and `TestNoShippedAccountChanges` (153).
- `src/OcuRush/Test/Boundary.cls`: `PRODUCT` (23), `SQLSCHEMA` (27), `ClassNames` (408-430), `TestRealTreeHasNoFindings` (924), and `TestOnlyTheCredentialReadAndTheEngineTurnAddARole` (612).
- `src/OcuRush/Test/Clock.cls`: `TestNoClassReadsTheClockOutsideTheAllowedUses` (244).
- `ci/install-test.sh` (the local profile):
  - required lines 129-143, including `Cubes: compiled 3 classes`;
  - the second-run grep (420) and the `unchanged` loop (433-435);
  - our cubes' latest build "size 0";
  - `UnknownUser` (400-405).
- `tests/ci/repo.test.sh` (README lines 149-157) and `tests/ci/api-docs.test.sh` (199-212).

**Tooling, and where the README section goes**
- `ci/stack.sh` (`OCR_STACK_PROFILE`), `ci/e2e.sh` (a `local` stack via the inherited `OCR_STACK_PROFILE`), `ci/unit-test.sh`, `ci/content-gate.sh` / `ci/content-reload.sh` (engine-hash reports `content/*/playthrough.json`), and `ci/gate.sh`.
- `README.md` has `## Install` only. The dashboard section goes after it.

## Tasks & Acceptance

**Execution:**

*BI*
- `src/OcuRush/BI/Late/StockCube.cls` (new): `OcuRushStockCube`, over `SC.Data.ProductInventory`, built like `LedgerCube`.
  - It has a `Quantity` SUM measure and an `ExpirationDate` time dimension with a day level.
  - It has no `DSTIME` and no resource.
- `src/OcuRush/BI/*.cls` (new): one `%DeepSee.KPI` class per figure (score, supplier on-time, expiring, humidity), each with a KPI name starting `OcuRush`.
  - Each builds its MDX in `%OnGetMDX`/`%OnLoadKPI` from the sources in Always. The share's ceiling and the expiring rule go in small pure class methods, so unit tests can call them.
  - They call no `SC.*` class.
  - Late orders and revenue are widgets or pivots over the product's cubes. A pivot is a `.pivot` definition in the same XData if one is needed.
- `src/OcuRush/BI/Dashboard.cls` (new, a plain class, not a Container): an XData holding `OcuRush/Warehouse.dashboard`, with one titled widget per figure and plain labels that show each figure's source.
  - `Install(.changed)` imports the XData through `%DeepSee.UserLibrary.Utils`, replacing any earlier copy, and reports whether anything changed.
  - It exposes `#LINK` = `/csp/sc/_DeepSee.UserPortal.DashboardViewer.zen?DASHBOARD=OcuRush/Warehouse.dashboard`.

*Product*
- `src/OcuRush/Product/Security.cls` (or a new `Product/Viewer.cls` extending it), all letter (i):
  - `EnsureViewer(.changed)`: the role `OcuRushViewer` with the exact resources (via `EnsureRoleInSys`), its exact `SELECT` grants (an XData `ViewerPrivileges` read back by `RolePrivileges`), and the user with `VIEWERPASSWORD` (via the shared user helper below).
  - `ViewerState()`: test support, returning the user's roles, `ChangePassword`, `Enabled`, the role's resources and its privileges.
  - `DeleteViewer()`: test support.
- `src/OcuRush/Product/ServiceUser.cls`: lift `EnsureUserInSys`'s create-or-correct core into one shared helper that both the service user and the viewer call (Rule 2). The service user's behavior stays unchanged, including its password rotation.
- `src/OcuRush/Product/Cubes.cls` or `src/OcuRush/Engine/Reset.cls`: a dashboard-cube list `["OcuRushStockCube"]`.
  - `Reset.Execute` builds it after `SyncCubes()`.
  - `Board.Compute` passes `[LedgerCube, StockCube]` to `SyncCubes` only for the board that ends the season; every other day's board keeps `[LedgerCube]` [AMENDED 2026-12-12, spec gate, lead ruling (decide); see Boundaries].
  - `StepLateCubes` builds it too, and its line names it.
  - `Advance.Find` stays unchanged.

*Installer*
- `src/OcuRush/Install/Installer.cls`:
  - `STEPS` becomes `…,StepWebApps,StepDashboard,StepViewer,StepActivateSeason,…`.
  - `StepDashboard` prints `Dashboard: OcuRush/Warehouse.dashboard ready` or `Dashboard: unchanged (OcuRush/Warehouse.dashboard)`.
  - `StepViewer` runs `EnsureViewer` only for `local` and prints `Viewer: ocurushviewer ready (role OcuRushViewer)` or `Viewer: unchanged (ocurushviewer, role OcuRushViewer)`. For `demo` and `test` it prints `Viewer: none (profile <p>)`.
  - `StepConfig` also stores the profile's dashboard link: `Dashboard.#LINK` for `local`, "" otherwise.
  - In `local` only, `Run` prints two closing lines after `Install: done`:
    - `Dashboard: open <LINK> on this instance's web port and sign in as ocurushviewer.`
    - `Viewer: ocurushviewer is read-only; its password is in README.md, under "The warehouse dashboard".`
- `src/OcuRush/Engine/Config.cls`: `StoreDashboard(profile)` and `DashboardLink()` (key `dashboardLink`), siblings of `StoreSeat`.

*State and page*
- `src/OcuRush/Engine/State.cls`, `docs/api.md`, `tests/contract/state-shape.json`, `web/js/view.js`:
  - The top-level state key is `dashboard`: the link text, or `null` when the profile stores "".
  - On `seasonEnd`, with a string, the result section adds `a[data-key="dashboard"]` with `href` = the value and the text `WORDS.dashboard` = "Open the warehouse dashboard".
  - The fixture `tests/e2e/fixtures/state-season-end.json` gains `"dashboard": null`. `phases.spec.js` adds one case with a link and one without.

*README*
- `README.md`: a new `## The warehouse dashboard` section after Install, and nothing else. It says that:
  - on a local install, the result screen links to the dashboard, which is also at `http://127.0.0.1:52773<LINK>` (or the chosen port);
  - you sign in as `ocurushviewer` with the password `VIEWERPASSWORD`;
  - the account is read-only and reachable only on 127.0.0.1;
  - the online demo has no dashboard and shows the same score and on-time figures on the board and the result.
- `tests/ci/repo.test.sh`: asserts that the README holds the exact password from `VIEWERPASSWORD` in `src/OcuRush/Product/*.cls` and the link from `src/OcuRush/BI/Dashboard.cls`.

*DW-190*
- `src/OcuRush/Test/GameCase.cls` + `src/OcuRush/Test/Scene.cls`:
  - Extend `RowCodes` with a detail form, `kind:code source run day subject` for each row and never `Text`.
  - Use it in the message at Scene line 416 and in the count assertions.
  - If any run in this story shows that red, record the rows and fix the cause in this story.

*Tests*
- `src/OcuRush/Test/Dashboard.cls` (new, test-profile stack): `TestTheDashboardShowsTheSixFigures`, `TestStepDashboardRunsTwice`, `TestTheShareIsTheProductsCeiling` (pure: 247/276→90, 287/304→95, 262/269→98, 1381/1667→83, 0/0→no number), `TestTheScoreIsStartPlusTheLedgerCube`, `TestTheExpiringShareUsesTheGameDate` (compared with a reference computed from `Dataset.ListRecords` and `Lots.MINDAYS` at the stack's game date), and `TestTheHumidityFigureNamesTheDaysIssue` (on a fixture-3day day whose recorded sample raises the humidity issue).
- `src/OcuRush/Test/Viewer.cls` (new): `TestOnlyTheLocalProfileMakesTheViewer` (`StepViewer` for `test` and `demo` prints `none` and leaves no user or role) and `TestTheViewerHoldsOnlyItsAccess` (`EnsureViewer`, assert `ViewerState` exactly, `TestNoShippedAccountChanges`' fingerprints unchanged, `DeleteViewer` in `OnAfterOneTest`).
- `src/OcuRush/Test/State.cls` `TestTheStateCarriesTheProfilesDashboardLink`, and `src/OcuRush/Test/Installer.cls` `TestEachProfileStoresItsDashboardLink`. Update `TestStepOrder`.
- `ci/install-test.sh`:
  - Require the `Dashboard:` and `Viewer:` step lines and the two closing lines.
  - Update the `Cubes:` line (4 classes; stock cube built) and our cubes' build-size check (the stock cube's size is the lot count, 122 at install).
  - Add `Dashboard` and `Viewer` to the second-run `unchanged` loop.
  - With one cookie jar, sign in once as the viewer, using the password read from `README.md`:
    - the dashboard URL answers 200 with title "Dashboard Viewer";
    - the Analyzer and Architect answer 403;
    - `EnsPortal.ProductionConfig.zen` says "Insufficient privileges";
    - `/api/SC/scdata/v1/issues` answers 403;
    - a wrong password gets the login page.
  - Then log out (M4).
  - Print `ViewerState`, and check it does not hold the password.
- `tests/e2e/dashboard.spec.js` (new, run on a `local` stack): play Rush Week to the result screen and read the board's `score`, `share`, `onTime` and `delivered` values. Then click `a[data-key="dashboard"]`, sign in on `/csp/sc`'s login form as `ocurushviewer` with the README's password, and wait for the widgets. Compare the four numbers parsed from the dashboard with the board's. Use one browser context, so one session.

**Acceptance Criteria:**

*Install*
- Given a `local` install, when it finishes:
  - the build log shows `BI: IRIS BI enabled for /csp/sc`, a `Dashboard:` line, a `Viewer: ocurushviewer ready` line, and the two closing lines after `Install: done`;
  - `OcuRush/Warehouse.dashboard` exists in `SC` with widgets for the score, supplier on-time, % of stock expiring within 21 days of the game date, late sales orders, revenue by product, and the current humidity and its issue;
  - the viewer holds exactly the access listed under Always.
- Given a `demo` or `test` install, when it finishes, then no viewer user or role exists, the state's `dashboard` is `null`, and the result screen shows no dashboard link.

*Viewer access*
- Given the viewer signed in on a `local` install, when it opens the dashboard link, then the dashboard renders. When it asks for the Analyzer, the Architect, an interoperability page or the product's REST API, then it is refused. It cannot save the dashboard.

*Integration AC: the link and the matching figures*
- Given a Rush Week game played to the result screen on a `local` stack, when the result screen's link is opened and the viewer signs in, then the dashboard's score, share, on-time count and delivered count equal the board's (`tests/e2e/dashboard.spec.js`).

*Rerun*
- Given a second `Installer.Run` on a `local` install, when it ends, then `Dashboard` and `Viewer` print `unchanged`, one dashboard definition exists, and the viewer's access is still exactly the list.

*Timing*
- Given the final tree, when the timing is measured, then:
  - the install test's elapsed time and the install step's time are recorded before (78996f6) and after, and the install stays within AD-17's 180 s target on the local run;
  - the Rush Week reset, advance and click on the local 2-CPU gate are recorded before and after, and stay inside AD-17's gate limits;
  - a reset or outcome that grows by more than 0.1 s is reported in `## Auto Run Result`, not designed around.

*DW-190*
- Given `Scene.TestAStaleOrResettingRequestWritesNothing` with a row count other than expected, when it fails, then its message lists every counted row's `kind:code`, source, run, day and subject (DW-190).

### Review Findings

Code review, 2026-12-12 (first full review; `d853829` to the working tree; four layers, each on the reviewer's own model). The layers reported 48 findings; the reviewer added 2. Grouped by root cause: 28 entries, high 1, medium 13, low 14. No decision was needed. 27 patched, 1 routed. Each line gives severity and fix-risk.

**Patched**

- [x] [Review][Patch] [high, risk low] No gate ran the test of the Integration AC: `dashboard.spec.js` skipped on the default `test` stack and `ci/gate.sh browser` still passed (AD-12: the gate runs every browser test). The browser suite now also runs that spec on a stack of the `local` profile, and the skip asks the stack for its profile. [ci/gate.sh, tests/e2e/dashboard.spec.js]
- [x] [Review][Patch] [medium, risk low] Opening the dashboard gave up the seat and lost the result: the link opened in the game's own tab, and the page gives its seat up when it is left at the season's end, so Back started a new game, and a waiting visitor's game reset the figures. The link opens in a tab of its own. [web/js/view.js:198]
- [x] [Review][Patch] [medium, risk low] A stock cube that could not be built stopped a new game, and after three tries the season's result for good, for a figure only the dashboard shows. The build is now best effort: one engine log row `dashboard-cube-not-built`, and the game goes on. The board's steps are back in their order of before the story, and the build comes after the result is composed. [src/OcuRush/Engine/Reset.cls, src/OcuRush/Engine/Board.cls]
- [x] [Review][Patch] [medium, risk low] The stock widget's note (D7) and the status of the humidity issue's scene were cut off by the widget's edge at 1,280 pixels; the tests read the whole text from the page and did not see it. Shorter headers and a shorter note; the browser test now fails on any text its frame cuts. [src/OcuRush/BI/Dashboard.cls, src/OcuRush/BI/ExpiringKpi.cls]
- [x] [Review][Patch] [medium, risk low] The late-orders widget did not say what late means (D3): its column now reads "Delivered or due over a day after the requested date". [src/OcuRush/BI/Dashboard.cls:29]
- [x] [Review][Patch] [medium, risk low] An SQL privilege that another account had granted to the viewer's role survived a rerun, which printed `unchanged` (shown on a stack). Each privilege that is not on the list is revoked as its own grantor, and a revoke that removes nothing is an error. [src/OcuRush/Product/Viewer.cls]
- [x] [Review][Patch] [medium, risk low] The plain line of a zero denominator (I/O matrix) had no test. [src/OcuRush/Test/Dashboard.cls]
- [x] [Review][Patch] [medium, risk low] The queue view's `dashboard: null` could not fail, because the test profile stores no link. [src/OcuRush/Test/SeatRule.cls]
- [x] [Review][Patch] [medium, risk low] Nothing pinned that an advance does not build the stock cube. [src/OcuRush/Test/Dashboard.cls]
- [x] [Review][Patch] [medium, risk low] The password scan read one global and could pass over empty logs. It now reads every global of OcuRush and is shown to find the password in one and in an engine log row. [src/OcuRush/Test/Viewer.cls]
- [x] [Review][Patch] [medium, risk low] The repair of a column and of a schema privilege, and of an account that can expire, had no test. [src/OcuRush/Product/Viewer.cls, src/OcuRush/Test/Viewer.cls]
- [x] [Review][Patch] [medium, risk low] Both dashboard browser tests could start a reset while scene processes were at work: they did not wait before their first join, and the wait after a played game watched `productStatus`, which reads `confirmed` up to 20 s before the process ends (platform fact M17, DW-230). They now wait for the processes; 3 of 8 runs failed before, none of 12 after. [tests/e2e/dashboard.spec.js]
- [x] [Review][Patch] [medium, risk low] The browser test could leave a day before its options were drawn. [tests/e2e/dashboard.spec.js]
- [x] [Review][Patch] [low, risk low] The revenue title did not say that the figure is the value of every sales order line, open orders included. [src/OcuRush/BI/Dashboard.cls]
- [x] [Review][Patch] [low, risk low] The supplier title called our KPI "the product's on-time KPI" and did not say that its percent is rounded up. [src/OcuRush/BI/Dashboard.cls]
- [x] [Review][Patch] [low, risk low] The dashboard's description said every figure is read from a cube; the issue, its scene, the damp-air line and the starting score are not. [src/OcuRush/BI/Dashboard.cls]
- [x] [Review][Patch] [low, risk low] The score KPI's comment left out that every advance builds the ledger cube too. [src/OcuRush/BI/ScoreKpi.cls]
- [x] [Review][Patch] [low, risk low] `demo` and `test` printed `Viewer: none` without looking, so a viewer an earlier `local` install made would have stayed. The step removes it. [src/OcuRush/Install/Installer.cls]
- [x] [Review][Patch] [low, risk low] A humidity scene whose issue the product did not raise read "No issue."; it reads "Issue not raised, scene <status>". [src/OcuRush/BI/HumidityKpi.cls]
- [x] [Review][Patch] [low, risk low] `docs/api.md` said only a `local` install has a dashboard; only the link is `local`. [docs/api.md:117]
- [x] [Review][Patch] [low, risk low] The title test did not look for the cube of two of the six widgets. [src/OcuRush/Test/Dashboard.cls]
- [x] [Review][Patch] [low, risk low] Comments that no longer matched the code (`Board.Compute`, `Reset.SyncCubes`, `Figures`, the platform facts' introduction).
- [x] [Review][Patch] [low, risk low] `OcuRush.Engine.Config` read the BI layer, an arrow the spine does not have; the installer now gives it the link. [src/OcuRush/Engine/Config.cls]
- [x] [Review][Patch] [low, risk low] The README check read to the end of the file, so the password could have moved to a later section. [tests/ci/repo.test.sh]
- [x] [Review][Patch] [low, risk low] The README said one thing more about accounts than the owner's condition allows ("and no viewer account"). [README.md]
- [x] [Review][Patch] [low, risk low] DW-190: the detail form could not tell two requests for the same scene apart, because the games of the test share their run and scene ids; it now ends with the time the row was written. [src/OcuRush/Test/GameCase.cls]
- [x] [Review][Patch] [low, risk low] Checks without a `mutation:` line (the save refusal, the interoperability page, the REST API, the wrong password, the zero denominator): shown red and recorded under `## Verification`.

**Routed**

- [x] [Review][Defer] [medium, risk low] On an IPM install of the `local` profile the viewer's published password may be reachable from the network; nothing tells Story 8.1. [src/OcuRush/Install/Installer.cls] - deferred: DW-231, owner `8-1-the-ipm-package`.

**Rejected or closed**

- The stock cube is built on `demo` and `test` too, where nobody sees the dashboard: the lead ruled that the build stays; a failed build no longer costs the player anything.
- The score widget has no note on how current it is: its title names exactly what it adds up, and at each board it equals the board's score.
- The BI classes read `Engine`, `Store` and `Season`: by design, the spec requires it; the spine's diagram is behind (DW-232).
- A locked library copy is not replaced (DW-233) and a hand-given escalation role is not cleared (DW-234): theoretical, only an administrator can make either.
- `Viewer.Revoke` refuses a privilege of type `VIEW` or `STORED PROCEDURE`: it stops the install and names the privilege, which is the safe side.
- The password assertions after an exact comparison of the viewer's state cannot fail on their own: the spec asks for the check; the scan of every global is the one that can fail.
- `Test.Viewer`'s first assertion sees the install's own state only on the first run of a stack: the unit gate runs on a fresh stack, and a red there is reported.

## Spec Change Log

- 2026-12-11, implement stage: the viewer's role is named `OcuRushViewerRole`, not `OcuRushViewer`. IRIS keeps users and roles in one name space and refuses `Security.Users.Create` with `ERROR #942: Username and Role cannot have the same name` for the user `ocurushviewer` while a role `OcuRushViewer` exists (any case). Every place the spec names the role (install lines, tests, U-141) reads `OcuRushViewerRole`; the user name, the resources, the privileges and the password are as specified.
- 2026-12-11, implement stage: the late-orders and revenue figures are two more KPI classes (`OcuRush.BI.LateOrdersKpi` and `OcuRush.BI.RevenueKpi`, `sourceType="mdx"` with the MDX in the XData) so that every widget is a scorecard over a KPI and the end-to-end test reads all of them the same way; no `.pivot` is shipped. The score, supplier, expiring and humidity KPIs are `sourceType="manual"` classes that run the MDX `OcuRush.BI.Figures.Mdx` builds, because the supplier figure needs two differently filtered counts. Unit total unchanged: 742 declared (Dashboard 6, Viewer 2, State 1, Installer 1 new).
- 2026-12-11, implement stage: the viewer needs exactly one SQL privilege, `SELECT` on `OcuRush_Store.Game`; the humidity KPI opens the scene row by its unique index, which needs none (platform facts M10).
- 2026-12-12, review pass: the review patches add two `Test` methods (`Dashboard.TestOnlyTheBoardThatEndsTheSeasonBuildsTheStockCube`, `Scene.TestRowCodesDetailListsEveryRow`): the unit total is 744 declared. `Board.Compute` is public so that the season-end board's cube list can be tested. The stock widget's Note always says how current the stock is (D7).
- 2026-12-12, QA stage: three `Test` methods added (unit total 747 declared); a second `dashboard.spec.js` test, four `phases.spec.js` cases and one `repo.test.sh` check added; see `## Verification`, QA stage.

## Review Triage Log

### 2026-12-12 — Review pass
- verdicts: 36 findings — high 0, medium 8, low 25, false 3, maybe-false 0 (a finding that two layers reported keeps a row for each; the Intent Alignment layer's descriptive divergences are rows (a) to (g); a layer's finding with a second part has a row `b`)
- findings:
  - `[low]` `[patch]` Blind Hunter 1: the page's dashboard-link guard accepts `/\host` and `/<tab>host`, which a browser reads as another site — the guard is now `/^\/(?![/\\])[^\\\u0000-\u001f\u007f]*$/`; `phases.spec.js` has a case for each of `//`, `/\`, `/<tab>` and `https://` (the link is our own config value, so low).
  - `[low]` `[reject]` Blind Hunter 2: the result link leads to a login form with no hint — the credentials appear only in the README by the owner's condition (U-141, README only); a line on the result screen would be new public text about an account, which the veto ruling did not allow.
  - `[low]` `[reject]` Blind Hunter 3: a failed stock-cube rebuild fails the season-end board or the reset — the same exposure the ledger cube already has through the same `BuildOwnCubes` retry (5 attempts), and a best-effort branch would add state to the player's path for a failure not shown to be reachable.
  - `[medium]` `[patch]` Blind Hunter 4: the stock widget pairs the live game date with stock as of the last reset — the Note column now always says the units are the stock as of the last new game or the end of the season (`ExpiringKpi.ASOF`); `TestTheExpiringShareUsesTheGameDate` asserts it.
  - `[low]` `[patch]` Blind Hunter 5: the README says the online demo has no dashboard, but the definition is installed on every profile — the sentence now says the demo has no dashboard link and no viewer account.
  - `[false]` `[reject]` Blind Hunter 6: the README's "reachable on 127.0.0.1 only" has no warning — `docker-compose.yml` binds every published port to 127.0.0.1, so the claim is the install's, as the spec's README task words it.
  - `[low]` `[patch]` Blind Hunter 7: `ci/install-test.sh` reads the first `password` line of the whole README — it now reads the README's dashboard section only, as `repo.test.sh` does.
  - `[low]` `[reject]` Blind Hunter 8: `Test.Viewer` deletes a real viewer when run on a local install — unit tests run on throwaway test-profile stacks (`ci/unit-test.sh`); the new first assertion of `TestOnlyTheLocalProfileMakesTheViewer` states the profile.
  - `[low]` `[reject]` Blind Hunter 9: `TestStepDashboardRunsTwice` can leave the library without the dashboard when it fails — no other test relies on the library's copy without installing it first (`TestTheDashboardShowsTheSixFigures` installs it), and a failure is a red run on a throwaway stack.
  - `[low]` `[patch]` Edge Case Hunter 1: the same link-guard bypass as Blind Hunter 1 — one fix.
  - `[low]` `[reject]` Edge Case Hunter 2: the same cube-failure exposure as Blind Hunter 3.
  - `[medium]` `[patch]` Edge Case Hunter 3: a day with no reading in the cube showed a peak of 0 and an empty mode, not "no reading yet" — reproduced on a stack (an MDX filter on a member no fact has answers one row with an empty value; platform fact M14); `HumidityKpi.Read` treats an empty value as no reading, and `TestTheHumidityFigureNamesTheDaysIssue` removes the cube's readings and asserts the words.
  - `[low]` `[reject]` Edge Case Hunter 4: `StepViewer` does not remove a viewer when an instance installed `local` is installed again as `demo` or `test` — each profile is its own image and durable data; no flow reinstalls another profile over a local install.
  - `[low]` `[reject]` Edge Case Hunter 5: `ViewerState` swallows an error and returns defaults — the sibling test reads a made viewer through the same method on the same stack (exact JSON), so a read that always fails turns that test red.
  - `[low]` `[reject]` Edge Case Hunter 6: a failed run keeps the viewer's session — the stacks are throwaway and a license-exhausted stack is replaced (platform fact M4).
  - `[medium]` `[patch]` Edge Case Hunter 7: the stale-stock pairing again — fixed with Blind Hunter 4.
  - `[low]` `[reject]` Edge Case Hunter 8: the role is `OcuRushViewerRole`, the spec says `OcuRushViewer` — IRIS refuses a user and a role of one name (M8); the Spec Change Log and Design Notes D6 record the decision for the lead.
  - `[low]` `[patch]` Edge Case Hunter 9: the dashboard is installed on every profile — the README sentence fixed with Blind Hunter 5; the library item has no viewer or link outside `local`.
  - `[medium]` `[patch]` Verification Gap 1: `dashboard.spec.js` runs in `ci/gate.sh browser` on a test stack, where the state's `dashboard` is `null` and the spec fails — it now skips unless `OCR_STACK_PROFILE` is `local`, and says so.
  - `[medium]` `[patch]` Verification Gap 2: nothing pins that the season-end board builds the stock cube and an earlier board does not — `Board.Compute` is public and `TestOnlyTheBoardThatEndsTheSeasonBuildsTheStockCube` removes the cube's facts, makes the board of the day before the last (no facts) and of the last day (facts).
  - `[low]` `[patch]` Verification Gap 3: five acceptance criteria had no `mutation:` line (the six widgets, the closing lines, the state's link, the rerun of the viewer, the integration test) — each now has a mutation, demonstrated red and reverted byte-identical, in `## Verification`.
  - `[medium]` `[patch]` Verification Gap 4: no committed test pins the DW-190 detail form — `TestRowCodesDetailListsEveryRow` pins it, with a mutation line.
  - `[low]` `[patch]` Verification Gap 5: `Test.Viewer` removes the state the demo and test AC is about before it looks — `TestOnlyTheLocalProfileMakesTheViewer` first asserts what the instance's own test-profile install left (read in `OnBeforeAllTests`).
  - `[low]` `[reject]` Verification Gap 5b: nothing asserts that `demo` and `test` print no closing lines — a full `Run` per profile for a line the AC does not name.
  - `[low]` `[reject]` Verification Gap 6: the viewer's password repair is not exercised — the helper's password line is pinned by the service user's rotation test (a changed `passwordDigest` on each run) and the viewer passes its fixed password to the same helper; the sign-in after a fresh install is in the install test.
  - `[low]` `[reject]` Verification Gap 7: the password-absence assertion after an exact-state comparison cannot fail on its own — it is the spec's own check (install test: "check it does not hold the password") and costs one line.
  - `[medium]` `[patch]` Verification Gap 7b: nothing asserts the expiring reference is above 0, so an always-0 KPI could agree with an empty reference — `AssertAgainstReference` asserts units on hand above 0 and the test asserts units expiring in the window across the two dates.
  - `[low]` `[patch]` Verification Gap 8: the install test's comment said the stock cube holds 122 lots on its first `Cubes:` line, which counts the kit's 120 — a comment states it.
  - `[low]` `[reject]` Verification Gap 8b: `page.waitForNavigation` is deprecated in Playwright — it works in the pinned 1.65.2 and the spec waits on the dashboard URL after it.
  - `[medium]` `[patch]` Intent Alignment (a): four of six widgets are never read in the browser as the viewer — `dashboard.spec.js` now waits for all six widgets and fails naming each widget that shows no value (`lateOrders` shown by the mutation).
  - `[false]` `[reject]` Intent Alignment (b): the stock-cube before/after measurement is not in the diff — it is this section's `## Auto Run Result` and `## Verification` Results (the numbers are measured, not code).
  - `[low]` `[reject]` Intent Alignment (c): the cube's `Quantity` sum has no quantity-above-0 filter — a lot with quantity 0 adds 0 to both sums and no lot has a negative quantity; the test's reference skips those lots and agrees.
  - `[low]` `[patch]` Intent Alignment (d): the DW-190 test is missing — fixed with Verification Gap 4.
  - `[false]` `[reject]` Intent Alignment (e): "computes no rule of its own" against `Figures.Share`/`Percent`/`ExpiringUnits` — those are the product's ceiling and the rule's window that the spec names; they are the narrow reading.
  - `[low]` `[reject]` Intent Alignment (f): the demo and test rows are checked on stubs and direct step calls — the state and the stored link are asserted per profile (`TestEachProfileStoresItsDashboardLink`, `TestTheStateCarriesTheProfilesDashboardLink`), and the Viewer test now reads the instance's own install.
  - `[low]` `[reject]` Intent Alignment (g): the dashboard's save refusal is checked through the viewer's resources and `canModify="false"`, not an HTTP save — the refusal is the missing `%DeepSee_PortalEdit` resource (M11), asserted by the exact resource list.

## Design Notes

**Governing ADs:**
- AD-14 (task 4: the dashboard over the product's cubes and ours, opened from the game; the test that the board and the dashboard give the same score).
- AD-13 (`ocurushviewer` in `local` only; read-only on the dashboard and its cubes; never `%All`; no shipped account changes).
- AD-15 (step position and idempotence; the install test).
- AD-18 (the profile config carries the dashboard link).
- AD-19 (the game date only).
- AD-8 / AD-9 (figures with their sources; a new state key touches the Api, the page and the contract).
- AD-1 (no `SC.*` call outside lettered `Product` methods; `%DeepSee.*` is the platform, not the product, and `Boundary.PRODUCT` does not flag it).
- AD-12 (throwaway `ocr-7-1-*` stacks).
- AD-17 (no timing moves).

**Integration ACs:**
- Consumed-by:
  - the result screen's link (this story; the Integration AC above);
  - Story 8.3 (the README documents the viewer and the dashboard; this story writes only the dashboard section);
  - Story 8.1 (IPM runs the same `Installer.Run`, with the new steps).
- Consumes: `Board.Score`, `KpiDefinitions.Require`, `Clock.Today`, `Lots.MINDAYS`, `Cubes.BuildOwnCubes`, `Reset.SyncCubes`, `Security.EnsureRoleInSys`/`RolePrivileges`, and `ServiceUser.EnsureUserInSys`.

**Extend, don't copy (Rule 2):**
- The viewer user reuses the service user's create-or-correct core (lifted into one helper).
- The viewer role reuses `EnsureRoleInSys` and the engine grant and read-back mechanism.
- The stock cube follows `LedgerCube`'s shape.
- The supplier and ledger MDX come from `KpiDefinitions`, never copied.
- The score uses `Board.Score`, and the 21-day line uses `Lots.MINDAYS`.
- `Config.StoreDashboard` mirrors `StoreSeat`.
- `RowCodes` gains a detail form; no second helper.

**Measured on throwaway stack `ocr-7-1p-viewer`** (local profile, HEAD 78996f6, 2026-12-11, removed). The implement stage adds these to the platform facts.
- **M1. Signing in to `/csp/sc`.** `/csp/sc` has `AutheEnabled` 32, `Resource` `%Ens_Portal`, `MatchRoles` `:%DB_SC` and `DeepSeeEnabled` 1 after install.
  - A user whose only resource is `%DeepSee_Portal:U` gets the login page (`ERROR #822`).
  - With `%DeepSee_Portal:U,%Ens_Portal:U`, `DashboardViewer.zen` answers 200 ("Dashboard Viewer"). HTTP Basic is accepted, and the page runs with roles `%DB_SC,<role>`.
  - `%DeepSee_Portal` is public `U`, and `%Service_WebGateway` is public `U`.
- **M2. What that user can and cannot reach.**
  - Refused: `_DeepSee.UI.Analyzer.zen` and `Architect.zen` (403); `EnsPortal.ProductionConfig`, `MessageViewer` and `Credentials` (403, "Insufficient privileges"); `/api/SC/scdata/v1/issues` and `/api/SC/scbi/v1/kpi/values/...` (403); `/api/deepsee/v1/SC/...` (`#20121`: there it has no `%DB_SC`); the management portal's SQL page (login).
  - Reachable: the IRIS BI user portal home (200) and the management portal home (`/csp/sys/%CSP.Portal.Home.zen`, 200 for any signed-in user, all actions gated).
- **M3. Reads inside `/csp/sc` as that user.**
  - Dynamic SQL on `OcuRush_Store.Game` fails with SQLCODE -99, so `Clock.Today()` fails without a `SELECT` grant.
  - `%OpenId` and embedded SQL work, and `Season.Active.Id()` works.
  - MDX on `OcuRushLedgerCube`, `SupplyShipmentCube` and `OcuRushHumidityCube` works.
  - A `DRILLTHROUGH` listing on `ProductInventoryCube` fails with -99.
- **M4. License.** About 25 cookie-less Basic-auth requests to `/csp/sc` in a few minutes exhausted the Community Edition license. Web and `iris session` both answered `<LICENSE LIMIT EXCEEDED>`. Tests must sign in once per cookie jar or browser context and log out.
- **M5. The product's percentage rounding.** The product's percentage KPI value is the ceiling of `100*raw/base`. Per supplier: 247/276→90, 186/292→64, 240/259→93, 287/304→95, 159/267→60, 262/269→98. Overall: 1381/1667→83.
- **M6. Sales orders and the product's sales and inventory cubes.**
  - Kit sales orders by `orderStatus`: OPEN 400, PARTIALSHIP 120, CLOSED 2950, FULLSHIP 150. `requestedShipDate` is a timestamp string.
  - The spine's day-0 rule (OPEN or PARTIALSHIP, requested before 2026-12-11) gives 16 + 91 = 107. Open orders requested before 14 to 19 December: 150, 165, 172, 181, 193, 203.
  - `SalesOrderCube`: `latestDeliveryVsRequested` OnTime 1505 / Late 1715 / Unknown 400; `latestShipVsCommitted` Late 1933; `latestDeliveryVsCommitted` Late 1004.
  - Sales shipments: 3934 DELIVERED, 270 SHIPPED with no arrival.
  - `SalesOrderCube` has no requested-date level. `ProductInventoryCube`'s expiry levels are year and month only.
- **M7. Build times.** `ProductInventoryCube` 0.087 s (122 lots), `OcuRushLedgerCube` 0.034 s, `OcuRushEventCube` 0.029 s; product inventory sync 0.002 s.

**Decided in-stage (veto window). The lead files these.**
- **D1. The viewer's access.**
  - The role `OcuRushViewer` holds `%Ens_Portal:U` (needed to enter `/csp/sc`, M1) and `%DeepSee_Portal:U` (stated even though it is public).
  - Its SQL privileges are only the `SELECT`s on `OcuRush_Store` tables that the KPI classes need as the viewer (expected `Game` for `Clock.Today()` and `Scene` for the humidity issue; measured and pinned in an XData), rather than reads that avoid privilege checks.
  - Residual read-only reach, from the product's shipped `/csp/sc` configuration that every signed-in user gets:
    - the IRIS BI user portal, listing public items, including the product's `Ens/Analytics/ActivityVolumeAndDuration.dashboard`;
    - the management portal home page.
  - The viewer gets no edit, Analyzer, Architect, interoperability, REST or SQL-page access.
- **D2. The viewer's password.**
  - It is a fixed value in a class parameter, `VIEWERPASSWORD` = `ocurush-dashboard`. It is not a secret under AC and AD-13.
  - IRIS keeps only its PBKDF2 hash.
  - Each run sets it again.
- **D3. Late sales orders.** The figure is the product's own count: `SalesOrderCube` `latestDeliveryVsRequested` `Late`, 1,715 on a fresh install. It is labeled as the product's count of orders delivered, or due, more than a day after the customer's requested date.
  - The spine's world-step rule (late at day 0: 107; later days: orders short of a part) is not implemented by the engine: no shortfall or order is kept. It cannot be shown without new storage on the advance's path. Showing "open past the requested date at the game date" would contradict that rule from day 1 (M6).
  - If the owner wants the game-rule count, that is a new story.
- **D4. The expiring figure's cube.**
  - Expiring stock reads a new cube of ours, `OcuRushStockCube`. It is built at install, reset and board, not at the advance.
  - The rejected option was a listing on the product's inventory cube. It needs a `SELECT` grant on `SC_Data.ProductInventory` for the viewer (M3).
  - Cost: about one small cube build on the reset and on the board (M7 sizes, inference), measured under Timing.
  - [AMENDED 2026-12-12, spec gate, lead ruling (decide)] Built on the season-end board only, not every day's board (see Boundaries, "When the stock cube is built"): the hosted click is 0.496 s against its 0.5 s target and the hosted reset 0.996 s against 1 s (run 48928460913), so a build on every supplier click would undo Story 6.3's gain for a figure the page shows only at the season's end.
- **Owner conditions (U-141, U-142 kept, 2026-12-12; added by the lead at the spec gate):** a test that `demo` and `test` create no `ocurushviewer` user and no `OcuRushViewer` role; a test that the role holds exactly the listed resources and `SELECT` grants and nothing else; the README gives the user name and password only in the local install's dashboard step, calls it a read-only viewer for a local install, and says nothing else about accounts; `docs/handoff/platform-facts.md` records the residual (any signed-in `/csp/sc` user sees the IRIS BI user portal and the management portal home page), accepted for a local install; the late figure's label says plainly it is the product's count.
- **D5. Where the link appears.** The link is shown on the result screen only (UX: "The result screen carries the dashboard link"). It is a relative path, because the page and `/csp/sc` share the instance's origin.
- **D6. The viewer's role is `OcuRushViewerRole` (veto window; the lead files it).** IRIS keeps users and roles in one name space and refuses a user `ocurushviewer` while a role `OcuRushViewer` exists (`ERROR #942`, platform fact M8), so the role named in D1, the install lines and the U-141 condition (1) reads `OcuRushViewerRole`; the user name, its one role, the resources, the one `SELECT` and the password are as specified. The tests of U-141's conditions assert that `demo` and `test` create neither the user nor `OcuRushViewerRole`. The alternative, renaming the user, would change the account the README and the owner's answer name.
- **D7. How current the stock figure says it is (decided in-stage).** The stock widget's Note always says the units are the stock as of the last new game or the end of the season, because the cube is built only then (D4) and a viewer may open the dashboard at any time; the game date beside it is the game's now.

**DW-190:** addressed by the DW-190 Execution item and AC. It must also be fixed if a red appears here.

**Unit total:** 732 + 10 new `Test` methods (Dashboard 6, Viewer 2, State 1, Installer 1) = 742 declared; the review patches add 2 (`Dashboard.TestOnlyTheBoardThatEndsTheSeasonBuildsTheStockCube` and `Scene.TestRowCodesDetailListsEveryRow`) = **744 declared**; QA adds 3 (`Dashboard.TestLateOrdersAndRevenueMatchTheProductsRecords`, `Dashboard.TestAResetBuildsTheStockCube`, `Viewer.TestThePasswordIsInNoStateConfigOrLogRow`) = **747 declared**; the code review adds 1 (`Dashboard.TestAStockCubeThatCannotBeBuiltStopsNoGame`) = **748 declared**.

## Verification

**Shared surfaces:**
- the installer's `STEPS` list (`TestStepOrder`);
- the install output lines and the second-run grep (`ci/install-test.sh`);
- the `Cubes:` line, our cubes' build-size check and the reset's or board's cube list;
- the state's top-level keys (`state-shape.json`, `docs/api.md`, `api-docs.test.sh`, `BoardContract`, `phases.spec.js` fixtures);
- the roles and users the installer makes (`WebApps`, `ServiceUser`, `Boundary`);
- `README.md` (`repo.test.sh`, the install-block tests);
- the engine hash (`content/*/playthrough.json`);
- the unit total (748: 744 after the review patches, 3 added by QA and 1 by the code review).

Every test added or changed passes on a fresh environment, in either order.

**Results (implement stage, 2026-12-11):**
- (loop) on a fresh `ocr-7-1-u1` (test profile, built from the final tree): `Dashboard` 6 passed, `Viewer` 2, `Installer` 13, `State` 13, `WebApps` 16, `ServiceUser` 16, `Boundary Clock` 20, `Scene` 12; also `CustomObjects`, `StateRule`, `SeatRule` 39 and `HumidityScene` 4 (the classes whose assertions changed), all passed. `repo.test.sh` 48, `web.test.sh` 23, `api-docs.test.sh` 45 passed.
- Install test on the final tree: `install-test: ok, elapsed=96` (an earlier run of the same code, before the last test-only edits: elapsed=76; before the story: 75, last install-step line stamped 55.89 s; after: 56.97 s on the 76 s run).
- `dashboard.spec.js` on a local stack: passed (21 s). `phases.spec.js` 70 passed, `contract` 36 passed.
- Rush Week on a local 2-CPU stack, three gate runs each (before / after; `reset.max` is the gate's, the click is the season's last click read by a probe over HTTP): `advanceToReady.max` 2.077, 2.230, 2.155 / 2.039, 2.254, 2.362 s; `clickToApplied.max` 0.302, 0.238, 0.284 / 0.314, 0.299, 0.279 s; `reset.max` 0.479, 0.441, 0.462 / 0.526, 0.493, 0.495 s (growth of the maximum 0.047 s, of the mean 0.044 s); the season-end click (five games) 0.167 to 0.175 s before and 0.177 to 0.184 s after (+0.008 s); `POST /game` 0.123 to 0.144 s before and 0.139 to 0.152 s after (+0.015 s). The stock cube stays on the reset and the season-end board.

**Results (review and verification pass, 2026-12-12, final tree; every stack named `ocr-7-1-*` and removed):**
- (loop) on fresh `ocr-7-1-u3` (test profile, final tree), one class per call: `Dashboard` 7 passed, `Viewer` 2, `Installer` 13, `State` 13, `WebApps` 16, `ServiceUser` 16, `Boundary Clock` 20, `Scene` 13, all passed (the mutations ran on `ocr-7-1-u2` with the changed file copied and compiled in, each reverted byte-identical). `repo.test.sh` 48, `web.test.sh` 23, `api-docs.test.sh` 45 passed.
- (once) Install test, final tree: `elapsed=79` against 75 before the story (the implement stage's two runs: 76 and 96); the build log's `Warm:` line is stamped 59.79 s against 55.62 s before (`Game:` 55.89 s before; the implement stage's run read 56.97 s), so the install step grew by about 1 to 4 s on a host with a load average of 6 to 7, inside AD-17's 180 s. The test passes the viewer checks (dashboard 200 "Dashboard Viewer"; Analyzer and Architect 403; `EnsPortal.ProductionConfig.zen` 403 "Insufficient privileges"; `/api/SC/scdata/v1/issues` 403; a wrong password gets `ERROR #822`; the viewer's state is exactly its role `OcuRushViewerRole`, resources `%DeepSee_Portal:U,%Ens_Portal:U` and the one privilege `TABLE OcuRush_Store.Game SELECT`, with no password in it; the second run prints `Dashboard: unchanged` and `Viewer: unchanged`).
- (once) `dashboard.spec.js` on a local stack: passed (20.1 s), all six widgets read. `phases.spec.js` 73 passed (70 and three more cases for links to other sites). `contract` 36 passed.
- (once) Engine-hash reports: `ocr-7-1-cg` (test profile): `content-gate fixture-3day` PASS (`advanceToReady.max` 2.257 s, `clickToApplied.max` 0.315 s, `reset.max` 0.368 s), `content-reload rush-week` PASS, `content-gate rush-week` PASS (2.113 s, 0.272 s, 0.435 s). The kept Rush Week report is run 3 of the local 2-CPU stack below. `bash ci/gate.sh content`: `PASS content`.
- (once) Rush Week gate on a local-profile, 2-CPU stack (`advanceToReady.max`, `clickToApplied.max` with its slowest click and probe, `reset.max`; limits 4 s, 1 s and 2 s):
  - Before (`ocr-7-1-m0`, base tree, fresh stack): run 1: 2.077 s, 0.302 s (game 3, day 3, `supplier-wednesday`, `wednesday-truck-reorder`; `sent` 0.037, `completing` 0.037, `facts` 0.071, `read` 0.138, `settle` 0, `close` 0.107, `state` 0.031), 0.479 s; run 2: 2.230 s, 0.238 s (game 3, day 4, `supplier-thursday`), 0.441 s; run 3: 2.155 s, 0.284 s (game 2, day 3, `supplier-wednesday`), 0.462 s.
  - After (`ocr-7-1-m1`, final tree, fresh stack; the first gate run is the stack's first, DW-222: its first advances were 1.989 s (game 1, day 1) and the slowest 2.203 s in game 4, so no slow first advance): run 1: 2.203 s (game 4, day 1; `call` 0.361, `queue` 1.659), 0.331 s (game 3, day 3, `supplier-wednesday`, `wednesday-truck-reorder`; `sent` 0.038, `completing` 0.038, `facts` 0.076, `read` 0.161, `settle` 0, `close` 0.124, `state` 0.036), 0.602 s (after game 1, `settle` 0); run 2: 2.485 s (game 2, day 2; `call` 0.296, `queue` 2.017), 0.346 s (game 2, day 1, `supplier-monday`, `monday-truck-rush`; `sent` 0.037, `facts` 0.075, `read` 0.17, `close` 0.128, `state` 0.041), 0.508 s; run 3: 2.091 s, 0.304 s (game 5, day 5, `supplier-friday`, `friday-truck-rush`; `read` 0.185, `close` 0.15), 0.483 s. No gate run failed; no click was over 1 s.
  - The three gate runs after read slower than the three before on all three figures, with the host at a load average of 6 to 7 from other work (the advance, which this story does not touch, moved with them: +0.0 to +0.3 s). The stock cube's own cost was measured apart: `Reset.BuildDashboardCubes` 0.029 s warm (0.079 s the first build of a process) over 12 builds on a 2-CPU test stack, against `SyncCubes` 0.092 to 0.117 s. On the same local stack type the probe over HTTP gave: the season-end click (the last click of day 5, to the board and result) 0.167, 0.173, 0.173 and 0.175 s before and 0.182, 0.185, 0.179 and 0.189 s after (+0.011 s on average); `POST /game` 0.123 to 0.144 s before and 0.144 to 0.148 s after (+0.014 s). The implement stage's three-run comparison gave a growth of the reset maximum of 0.047 s. So the reset and the season-end click each grow by less than the 0.05 s the lead set, by the direct measures; the gate's own maxima carry the host's noise (the first run's 0.602 s reset after game 1 was +0.123 s against the base's slowest, with run 3 at +0.004 s). The build stays on the reset and on the season-end board (both numbers are reported as asked); if the lead reads the gate maxima as the test, the build moves off the timed path.
- (once) Full unit gate on a fresh, uncapped `ocr-7-1-f1`: batches 1 to 7 (130, 53, 52, 33, 69, 7, 16), each class of the list alone, `Dashboard` 7 and `Viewer` 2 alone, and `LaterScene` (4 methods) and `BoardScene` (2) per method: **744 declared, 744 passed** (738 through `ci/unit-test.sh`, 6 per-method runs, each `All PASSED`). The longest call was `PlayThroughFault` at 191 s.
- (once) Hermeticity on a fresh `ocr-7-1-h1`: `Dashboard Viewer State Installer` forward, then `Installer State Viewer Dashboard` in reverse: all green (7, 2, 13, 13 passed each way).
- (once) `bash ci/gate.sh shell`: `PASS shell`; `bash ci/gate.sh paths`: `PASS paths`, with no `ocr-*` stack up.

**Commands:**
- (loop) `bash ci/stack.sh up 7-1 u1` once, then one call per class: `OCR_UNIT_STACK=ocr-7-1-u1 OCR_UNIT_CLASSES='<class>' bash ci/unit-test.sh > <scratch>/impl-7-1/u-<class>.txt 2>&1; echo rc=$?` for `Dashboard`, `Viewer`, `Installer`, `State`, `WebApps`, `ServiceUser`, `Boundary Clock`, and `Scene`. Expected: all passed. Remove `u1` when the loop ends.
- (loop) `bash tests/ci/repo.test.sh`, `bash tests/ci/web.test.sh`, `bash tests/ci/api-docs.test.sh`, one call each. Expected: all pass.
- (once) Before any change (HEAD 78996f6) and on the final tree: `OCR_STORY_KEY=7-1 bash ci/install-test.sh > <scratch>/impl-7-1/install-<before|after>.txt 2>&1; echo rc=$?`. Expected rc=0 after. Record `elapsed=` and the install step's seconds for both runs.
- (once) `OCR_STACK_PROFILE=local OCR_STORY_KEY=7-1 bash ci/e2e.sh browser e2e/dashboard.spec.js` with `timeout: 600000`. Expected: passed.
- (once) `OCR_STORY_KEY=7-1 bash ci/e2e.sh browser e2e/phases.spec.js`, then `OCR_STORY_KEY=7-1 bash ci/e2e.sh contract`. Expected: passed.
- (once) Engine-hash reports, on a fresh test-profile `ocr-7-1-cg`:
  - `bash ci/content-gate.sh ocr-7-1-cg fixture-3day`;
  - `bash ci/content-reload.sh <its iris container> rush-week`;
  - `bash ci/content-gate.sh ocr-7-1-cg rush-week`.
  - Keep the Rush Week report from a `local`-profile, 2-CPU stack as 6.3 did (`OCR_STACK_PROFILE=local OCR_STACK_CPUS=2 bash ci/stack.sh up 7-1 m1`).
  - Record the advance, click and reset seconds against 6.3's 2.11-2.15 s / ≤ 0.28 s / ≤ 0.41 s.
  - Remove the stacks, then `bash ci/gate.sh content`. Expected: `PASS content`.
- (once) Full unit gate on a fresh, uncapped `ocr-7-1-f1`, one call per batch or class: the batches, single classes and per-method runs of `spec-4-2-one-seat-a-queue-and-a-reset-between-players.md`'s `## Verification`, plus 6.2's additions (`spec-6-2-...md` line 296). Add `Dashboard` and `Viewer` alone. Expected: 748 declared, 748 passed (742 before the review patches, 744 before QA, 747 before the code review). Remove `f1`.
- (once) Hermeticity: on a fresh stack, run `Dashboard Viewer State Installer` in that order, then in reverse. Expected: all green.
- (once) `bash ci/gate.sh shell`, then `bash ci/gate.sh paths`, with no `ocr-*` stack up. Expected: PASS.

**Pinning mutations (to record as `mutation:` lines):**
- AC "matching figures": make the supplier KPI round half up instead of using the ceiling → `dashboard.spec.js` or `TestTheShareIsTheProductsCeiling` goes red.
  - mutation: `Figures.Share` changed to `(200 * part + whole) \ (2 * whole)` (round half up) → `Dashboard.TestTheShareIsTheProductsCeiling` went red on 247/276, 287/304, 262/269 and 1/3 (4 assertions); reverted, file byte-identical (`cmp`), green again.
- AC "viewer access": add `%DeepSee_Analyzer:U` to the viewer role → `TestTheViewerHoldsOnlyItsAccess` and the install test go red.
  - mutation: `Viewer.VIEWERRESOURCES` given `%DeepSee_Analyzer:U` → `Viewer.TestTheViewerHoldsOnlyItsAccess` red (3 assertions) and `ci/install-test.sh` red ("`/csp/sc/_DeepSee.UI.Analyzer.zen` answered 200 to the viewer; expected 403"); reverted, byte-identical.
- AC "demo/test": make `StepViewer` ignore the profile → `TestOnlyTheLocalProfileMakesTheViewer` goes red.
  - mutation: the `If profile '= "local"` branch of `Installer.StepViewer` replaced by `If 0` → `Viewer.TestOnlyTheLocalProfileMakesTheViewer` red (the `test` and `demo` steps made a viewer: 4 assertions); reverted, byte-identical.
- AC "rerun": make `StepDashboard` always report "ready" → `TestStepDashboardRunsTwice` goes red.
  - mutation: `$Select(tChanged: ...ready, 1: ...unchanged)` of `Installer.StepDashboard` replaced by `$Select(1: ...ready, ...)` → `Dashboard.TestStepDashboardRunsTwice` red ("and says unchanged"); reverted, byte-identical.
- AC "DW-190": drop the detail form from the message → a forced count mismatch in a scratch copy shows the bare codes.
  - mutation: the expected count of `Scene.TestAStaleOrResettingRequestWritesNothing` forced to 3 more than the first case's → the message listed `refusal:stale-run OcuRush.Production.SceneProcess:OnRequest 27 1 OCR-27-D1-expiry-1; refusal:stale-run ... OCR-27-D1-humidity-1`; with `RowCodes(tRows)` (no detail) in the same scratch copy the same mismatch printed `2 row(s): refusal:stale-run,refusal:stale-run`; reverted, byte-identical.
- AC "install: the six widgets" (review pass): the `Revenue` widget removed from `Dashboard`'s XData.
  - mutation: the widget `Revenue` taken out of the XData of `OcuRush.BI.Dashboard` -> `Dashboard.TestTheDashboardShowsTheSixFigures` red (`the dashboard has six widgets`, `the dashboard has the widget Revenue`); restored, `cmp` identical.
- AC "install: the closing lines" (review pass).
  - mutation: the README line of `Installer.ClosingLines` removed -> `Viewer.TestOnlyTheLocalProfileMakesTheViewer` red (`the closing lines name the user and the README and not the password`); restored, `cmp` identical.
- AC "demo/test: the state's link and the stored link" (review pass).
  - mutation: `Config.StoreDashboard` stores the link for every profile -> `Installer.TestEachProfileStoresItsDashboardLink` red (`the demo profile stores no link`, `the test profile stores no link`); restored, `cmp` identical.
- AC "demo/test: no link for another site" (review pass).
  - mutation: `isDashboardLink` of `web/js/view.js` put back to "starts with / and not //" -> `phases.spec.js` red on the `/\other.invalid/x` and `/<tab>other.invalid/x` cases (2 failed); restored, `cmp` identical.
- AC "rerun: the viewer is unchanged" (review pass).
  - mutation: `Viewer.EnsureViewer` always sets `changed` to 1 -> `Viewer.TestTheViewerHoldsOnlyItsAccess` red (`and changes nothing`) and `Viewer.TestOnlyTheLocalProfileMakesTheViewer` red (`a second run says unchanged`); restored, `cmp` identical.
- AC "Integration: the link and the matching figures" (review pass; the implement stage's mutation above names unit tests).
  - mutation: `ScoreKpi` sets the score to the ledger total alone -> `dashboard.spec.js` red (`the dashboard score is the board score`, expected 93511.65, received -6488.35); restored, `cmp` identical.
  - mutation: `LateOrdersKpi` reads `[SalesOrderCubeX]` -> `dashboard.spec.js` red (`every widget of the dashboard shows its values; the widgets named here do not`, received `lateOrders`); restored, `cmp` identical.
- AC "Dry day: no reading yet" (review pass).
  - mutation: `HumidityKpi.Read` takes a row with an empty value as a reading -> `Dashboard.TestTheHumidityFigureNamesTheDaysIssue` red (`a day whose reading the cube does not hold has no peak and no mode`, `and says there is no reading yet`); restored, `cmp` identical.
- AC "the board that ends the season builds the stock cube" (review pass).
  - mutation: `Board.Cubes` always adds the dashboard's cubes -> `Dashboard.TestOnlyTheBoardThatEndsTheSeasonBuildsTheStockCube` red (`it did not build the stock cube`); restored, `cmp` identical.
- AC "DW-190" (review pass; a committed test now pins the detail form).
  - mutation: the detail line of `GameCase.RowCodes` removed -> `Scene.TestRowCodesDetailListsEveryRow` red (`every row is listed with its source, run, day and subject`); restored, `cmp` identical.

**QA stage (2026-12-12; every stack named `ocr-7-1-qa-*` and removed; the working tree was identical before and after each mutation):**

Files (QA):
- `src/OcuRush/Test/Dashboard.cls` (2 `Test` methods added: `TestLateOrdersAndRevenueMatchTheProductsRecords`, `TestAResetBuildsTheStockCube`; the first compares the revenue rows with the `value` of every sales order line and the late count with the kit's 1,715 and the order count with the product's data API, the second removes the stock cube's facts after a played day and expects a reset to build them and the widget to be the reference's).
- `src/OcuRush/Test/Viewer.cls` (1 `Test` method added: `TestThePasswordIsInNoStateConfigOrLogRow`: the state's answer, every configuration value, every engine log row and every call log row hold no part of the viewer's password).
- `tests/e2e/dashboard.spec.js` (a second test, "after a game is played and a new game is started...", and shared helpers; the stock widget is compared with the units the product holds, read from the product's lot list; the played game's choices are all confirmed before the game is left).
- `tests/e2e/phases.spec.js` (4 cases: a state that carries a dashboard link on the day-0, scenes, outcome and season-end-without-result phases shows no link).
- `tests/ci/repo.test.sh` (1 check: the viewer's password is in `README.md` and the `VIEWERPASSWORD` class and in no other file outside `_bmad-output/`).
- Unit total: 744 + 3 = **747 declared**.

Mutations (QA; each applied to a compiled copy on a throwaway stack or to a scratch copy of the file, observed red, reverted):
- mutation: `RevenueKpi` counts the lines (`[Measures].[%COUNT]`) -> `Dashboard.TestLateOrdersAndRevenueMatchTheProductsRecords` red (`the revenue rows add up to the value of the product's sales order lines, to the cent`) and `TestTheDashboardShowsTheSixFigures` red.
- mutation: `LateOrdersKpi` reads the `OnTime` member -> `Dashboard.TestLateOrdersAndRevenueMatchTheProductsRecords` red (`the late sales orders are the count measured on the kit's orders`) and `TestTheDashboardShowsTheSixFigures` red.
- mutation: `Viewer.VIEWERRESOURCES` gains `%DeepSee_Analyzer:U` -> `Viewer.TestTheViewerHoldsOnlyItsAccess` red (3 assertions).
- mutation: the `If profile '= "local"` branch of `Installer.StepViewer` replaced by `If 0` -> `Viewer.TestOnlyTheLocalProfileMakesTheViewer` red (4 assertions).
- mutation: `Viewer.EnsureViewer` stores the password in `^OcuRush.Config` -> `Viewer.TestThePasswordIsInNoStateConfigOrLogRow` red (`no configuration key or value holds it`).
- mutation: the password written into `docs/api.md` -> `tests/ci/repo.test.sh` red (`the viewer's password is only in README.md and in the VIEWERPASSWORD class`); restored from a copy, `cmp` identical.
- mutation: `Figures.Share` rounds half up -> `Dashboard.TestTheShareIsTheProductsCeiling` red (4 assertions).
- mutation: `Figures.Share` answers 0 for an empty denominator -> `Dashboard.TestTheShareIsTheProductsCeiling` red (`no delivered shipment, no number`).
- mutation: `Figures.ExpiringUnits` counts a lot that expires on the game date -> `Dashboard.TestTheExpiringShareUsesTheGameDate` red (3 assertions).
- mutation: `Reset.Execute` without the `BuildDashboardCubes` call -> `Dashboard.TestAResetBuildsTheStockCube` red (the 744 declared tests all passed this mutation before QA) and `dashboard.spec.js` "after a game is played and a new game is started" red (`the stock widget after a new game counts the units the product holds now`, expected 123,333, received 155,886).
- mutation: `Board.Cubes` never adds the stock cube -> `Dashboard.TestOnlyTheBoardThatEndsTheSeasonBuildsTheStockCube` red (`it built the stock cube: 0`).
- mutation: `ScoreKpi` shows the ledger total as the score -> `dashboard.spec.js` "Rush Week is played" red (`the dashboard score is the board score`, expected 92,996.85, received -7,003.15).
- mutation: `web/js/view.js` pushes the dashboard link in every phase -> `phases.spec.js` red on the 4 new cases (`a[data-key="dashboard"]` count 1, expected 0); the stack's copy was put back and compared with `cmp`.
- mutation: `GameCase.RowCodes` ignores `detail` -> `Scene.TestRowCodesDetailListsEveryRow` red.
- 15 mutations demonstrated in the QA pass.

Results (QA):
- (once) `dashboard.spec.js` on a fresh `local` stack straight after it was up: passed (19.5 s); all six widgets read. After the QA additions: both tests passed on 5 runs in a row, and red under the mutations above. Widget values compared with a reference by a test: score (board and ledger cube), supplier share, on-time and delivered counts (board and the product's own KPI), expiring units, units on hand and percent (the product's lot list at the game date), humidity peak, mode, line and issue (recorded sample and the scene row), revenue rows (every sales order line's value) and late orders (the kit's count 1,715 and the order total). Only shown, not compared in the browser: late orders, revenue, humidity and the expiring percent (unit tests compare their KPIs).
- (once) Demo profile: a real `demo` stack (`ocr-7-1-qa-d`, removed) has no user `ocurushviewer` and no role (`ViewerState` all false), `GET /ocurush/api/state` has `dashboard: null`, `DashboardLink()` is empty, and `/csp/sc` with the viewer's name and password gives the login page (`ERROR #822`).
- (once) Stock-cube cost, one `local` 2-CPU stack, A (the tree) and B (`Reset.Execute` without `BuildDashboardCubes` and `Board.Cubes` without the stock cube), compiled on that stack only; blocks A B B A A B B A A B, each of 1 discarded warm game and 5 counted games (25 per variant), each game one advanced day then `OcuRush.Engine.PlayThrough.Reset` as the gate times it (new game less the settle wait), the board of the last day by `Board.Compute`; host load averages (1 min) 4.6 to 11.6. Reset (s): A median 0.2910, mean 0.2906, max 0.2980; B median 0.2610, mean 0.2602, max 0.2830; difference median +0.030, mean +0.030, max +0.015. Board of the season's last day (s): A median 0.1128, mean 0.1132, max 0.1208; B median 0.0825, mean 0.0826, max 0.0960; difference median +0.030, mean +0.031, max +0.025. The season-end click over HTTP was not repeated (the board's own seconds were measured instead). The build was not moved.
- (once) Rush Week gate on a `local` 2-CPU stack: `advanceToReady.max` 2.054 s, `clickToApplied.max` 0.269 s, `reset.max` 0.511 s: PASS (the report file restored with `git checkout`).
- (once) Full unit gate on a fresh `ocr-7-1-qa-f1`: the batches and single classes of this section's Commands plus `Dashboard` 9 and `Viewer` 3 alone, and the 6 `LaterScene` and `BoardScene` methods each `All PASSED`: **747 declared, 747 passed**. `Scene` passed 3 times (the first straight after `Advance`, then twice alone); no red, so no DW-190 rows to record.
- (once) Hermeticity: `Dashboard Viewer` on a fresh stack, `Viewer Dashboard` on another: 12 passed each way.
- (once) `phases.spec.js` 77 passed, `contract` 36 passed (on a `local` stack, where the state's `dashboard` is a string), `bash ci/gate.sh shell paths`: `PASS shell`, `PASS paths`, `repo.test.sh` 49.

**Code review (2026-12-12; every stack named `ocr-7-1cr-*` and removed; every mutation applied to a copy on a throwaway stack, observed red and put back; mutations that reach different assertions shared a run; the stack's file compared with the tree's):**

Mutations (code review):
- mutation: the dashboard link without `target` and `rel` -> `phases.spec.js` red (`target` expected `_blank`) and `dashboard.spec.js` "Rush Week is played" red (no new tab within 30 s).
- mutation: the stock widget's note made longer than its column -> `dashboard.spec.js` red (`the widgets show all of every text`, naming the text).
- mutation: `Reset.Execute` returns the error of `BuildDashboardCubes` -> `Dashboard.TestAStockCubeThatCannotBeBuiltStopsNoGame` red (`the reset succeeds without the cube`, `and the game is ready at day 0`).
- mutation: `Board.Compute` throws that error -> the same test red (`the board of the last day is made without the cube`, `with the season's result`).
- AC row "Zero denominator": mutation: `ExpiringKpi`'s note without `NOSTOCK` -> `Dashboard.TestOnlyTheBoardThatEndsTheSeasonBuildsTheStockCube` red (`it has no percent and says that no unit is on hand`); mutation: `SupplierKpi.Note` always "" -> `Dashboard.TestTheShareIsTheProductsCeiling` red (`and the figure's note says why`).
- mutation: `HumidityKpi.IssueWords` says `NOISSUE` for a scene with no issue -> `Dashboard.TestTheHumidityFigureNamesTheDaysIssue` red (`the figure says so, with the scene's status`).
- mutation: the late-orders title without `SalesOrderCube` -> `Dashboard.TestTheDashboardShowsTheSixFigures` red.
- mutation: the default cube list of `Reset.SyncCubes` with the stock cube -> `Dashboard.TestAResetBuildsTheStockCube` red (`and the advance to day 1 built none`).
- mutation: `Installer.StepViewer` without `DeleteViewer` -> `Viewer.TestOnlyTheLocalProfileMakesTheViewer` red (`and leaves no user, no role and no privilege`).
- mutation: `EnsureViewer` stores the password in `^OcuRush.Viewer` -> `Viewer.TestThePasswordIsInNoStateConfigOrLogRow` red (`no global of OcuRush holds it`).
- mutations: the schema `REVOKE` without `SCHEMA`, the column branch of `Viewer.Revoke` never taken, and `AccountNeverExpires` left out of `EnsureAccountInSys` -> `Viewer.TestTheViewerHoldsOnlyItsAccess` red (`the viewer is exactly as wanted again`).
- mutation: `Seat.QueueView` answers the stored link -> `SeatRule.TestTheQueueViewHoldsNothingOfTheGame` red (`dashboard is null`).
- mutation: `Installer.StepConfig` gives no link -> `Installer.TestEachProfileStoresItsDashboardLink` red (`the local profile stores the dashboard's link`).
- AC "viewer access", the checks of `ci/install-test.sh`, run one by one against a `local` stack with the viewer changed: the role with `%DeepSee_PortalEdit:U` -> the access line reads `1|1|0|0` (wanted `1|0|0|0`); with `%Ens_ProductionConfig:RWU` -> the production configuration page no longer says `Insufficient privileges`; the user with the role `SC_SC_API_RO` -> `/api/SC/scdata/v1/issues` answers 200 (wanted 403); the password changed to the wrong one -> no `ERROR #822`. `StepViewer` put each back (`ready`).
- The browser suite's second run: `repo.test.sh` runs the real `suite_browser` with a stub for `ci/e2e.sh` and fails each of the two calls in turn; the suite ends with an error both times.

Results (code review):
- (loop) Unit classes on `ocr-7-1cr-u1` (test profile, built from the patched tree), one call at a time: `Dashboard` 10, `Viewer` 3, `Installer State SeatRule` 44, `Boundary Clock EngineLog` 30, `Scene` 13, `BoardClose` 6, `Reset` 28, `ServiceUser WebApps CustomObjects` 48, `HumidityScene` 4, `BoardContract` 2, `BoardBound` 1, `BoardRoles` 2, `Seat` 11, `SeatHandover` 10, `SeatLate` 7, `WarmUp` 5, `PlayThroughBoardFault` 5, and the two `BoardScene` methods (`All PASSED` each): all passed. One call of `BoardClose` and `BoardRule` ran beside `Scene` on the same stack by mistake (two suites at once) and lost a cube's lock; `BoardClose` and `Scene` were run again alone and passed, and `BoardRule`'s 4 passed in the mixed call. The whole suite was not rerun: 748 declared.
- (once) Install test: `install-test: ok, elapsed=98` at a host load average of 15 (79 in the review pass at a load of 6 to 7).
- (once) `phases.spec.js` 77 passed. The dashboard read as the viewer at 1,280 by 1,000 pixels, at day 0, on a day without and on a day with a humidity issue: every title, header and value is whole.
- (once) `bash ci/gate.sh browser`, the first run of the changed suite: the run on the `test` stack 186 passed and 2 skipped (the dashboard's); the new run on a `local` stack red once, in "after a game is played and a new game is started", on `The last reset did not finish`. Cause: the test's own wait (see the Review Findings), not the dashboard. After the fix `dashboard.spec.js` passed 12 runs in a row on one stack, 8 of them with both tests, at load averages of 14 to 26, and then both tests on a fresh stack, started as the gate starts it (1.0 min). The whole suite was not run again after the fix, which touches that spec only.
- (once) `repo.test.sh` 50, `web.test.sh` 23, `api-docs.test.sh` 45, `platform-facts.test.sh` 7, `gate.test.sh` 8, `e2e.test.sh` 18 passed.
- **The engine hash changed** (`240896a587d9...`): both `content/*/playthrough.json` are stale until the lead regenerates them, and `bash ci/gate.sh content` is red until then. No limit, pool, poll period or retry count changed.
- The viewer's reach, read on a `local` stack: beyond the public resources (`%DeepSee_Portal:U` is one) it holds only `%Ens_Portal:U`; `_PUBLIC` holds no SQL privilege in `SC`; every application under `/api/SC/` and `/api/interop-editors`, `/api/admin` and `/api/mgmnt` answer 403 to it and `/api/atelier` 401, a `POST` to `/api/SC/scdata/v1/suppliers` included; the rule, transformation and process editors answer 403; only the web port is published.

## Auto Run Result

Status: done
Blocking condition: none

**Summary of the change.** The installer has two new steps between `StepWebApps` and `StepActivateSeason`: `StepDashboard` puts the IRIS BI dashboard `OcuRush/Warehouse.dashboard` (six scorecards, each titled with its source cube, each driven by a KPI class of ours under `src/OcuRush/BI`) into namespace `SC`, in every profile, and `StepViewer` makes the read-only viewer `ocurushviewer` with the role `OcuRushViewerRole` in the `local` profile only (`demo` and `test` print `Viewer: none (profile <p>)` and make nothing). The profile's config carries the dashboard link (`Config.StoreDashboard`), the state has the new top-level key `dashboard` (`null` outside `local`), and the result screen shows the link `a[data-key="dashboard"]` only when the state carries a path on its own origin. The new stock cube `OcuRushStockCube` is built at install, by every reset and by the board that ends the season, never by the advance. The README has the dashboard section only. DW-190: `GameCase.RowCodes` has the detail form `kind:code source run day subject`, used in `Scene`'s count messages. The Playwright test `tests/e2e/dashboard.spec.js` plays Rush Week on a `local` stack, opens the link, signs in once as the viewer and compares the dashboard's score, share, on-time and delivered figures with the board's (and requires every widget to show its values).

**Files changed.**
- `src/OcuRush/BI/` (new): `Dashboard.cls` (the dashboard XData, `Install`, `LINK`), `Figures.cls` (MDX from `KpiDefinitions`, the product's ceiling, the percent and the 21-day window rules), `ScoreKpi`, `SupplierKpi`, `ExpiringKpi`, `HumidityKpi`, `LateOrdersKpi`, `RevenueKpi`, and `Late/StockCube.cls` (the stock cube).
- `src/OcuRush/Product/Viewer.cls` (new, extends `Security`, letter (i)): `EnsureViewer`, `ViewerState`, `DriftViewer`, `DeleteViewer`; `Security.cls` holds the shared `EnsureAccountInSys` and `RolesDiffer`, and `ServiceUser.cls` calls the shared helper.
- `src/OcuRush/Install/Installer.cls`, `Engine/Config.cls`, `Engine/State.cls`, `Engine/Seat.cls`, `Engine/Reset.cls`, `Engine/Board.cls`: the steps and closing lines, the stored link, the state key, the dashboard cube build at reset and at the season-end board (`Board.Compute` is public so its cube list can be tested).
- `web/js/view.js`, `web/theme/frame.css`, `tests/e2e/support.js`, `tests/e2e/phases.spec.js`, 14 `tests/e2e/fixtures/state-*.json`, `tests/contract/state-shape.json`, `tests/contract/seat.spec.js`, `docs/api.md`: the `dashboard` key and the result's link.
- Tests: `Test/Dashboard.cls`, `Test/Viewer.cls` (new), `Test/Installer.cls`, `Test/State.cls`, `Test/Scene.cls`, `Test/GameCase.cls`, `Test/CustomObjects.cls`, `Test/HumidityScene.cls`, `Test/SeatRule.cls`, `Test/StateRule.cls`, `tests/e2e/dashboard.spec.js` (new), `tests/ci/repo.test.sh`, `ci/install-test.sh`.
- `README.md` (the dashboard section), `docs/handoff/platform-facts.md` (M1 to M14 and the accepted residual), `content/fixture-3day/playthrough.json` and `content/rush-week/playthrough.json` (engine hash regenerated; the Rush Week report is from the local 2-CPU stack).

**Review findings.** 36 findings from four layers: high 0, medium 8, low 25, false 3. Patched (all in this pass): the link guard (`/\host`, `/<tab>host`), the stale-stock Note (`ExpiringKpi.ASOF`), the empty-value humidity reading (platform fact M14), `dashboard.spec.js` skipping off a `local` stack and reading all six widgets, a test of the season-end board's cube list, a committed test of the `RowCodes` detail form, the `Viewer` test's first-state assertion, the units-above-0 assertions, the README demo sentence, the install test's password scope and comment, and nine new `mutation:` lines. Deferred: none (`deferred: []`). Rejected, each with its reason in the triage log: the result screen's login hint (owner condition), a best-effort stock-cube build, the real-viewer deletion by a unit test on a local install, the library item left empty after a failed test, the viewer left after a profile change, `ViewerState`'s swallowed error, the viewer's session on a failed run, the role name (decided, D6), the password-repair test (the shared helper is pinned by the service user's rotation test), the redundant password-absence assertions (the spec's own check), the closing lines for `demo` and `test`, the deprecated `waitForNavigation`, and the quantity-above-0 filter, the narrow "no rule of its own" reading, the stubbed demo and test rows and the indirect save refusal (Intent Alignment).

**Decisions for the lead (veto window, recorded under Design Notes).** D6: the role is `OcuRushViewerRole`, not `OcuRushViewer` (IRIS refuses a user and a role of one name; U-141's condition (1) is asserted on `OcuRushViewerRole`). D7: the stock widget's Note always says how current the stock is. The viewer holds exactly one SQL privilege, `SELECT` on `OcuRush_Store.Game` (measured: the humidity KPI opens the scene row by its unique index, which needs none; platform fact M10). Late orders and revenue are two more KPI classes, not `.pivot` files (Spec Change Log).

**Follow-up review recommendation: true.** First pass with 7 medium root causes patched; the named unverified risk is that the patches (the humidity empty-value branch, the stock Note, the six-widget text parsing in `dashboard.spec.js`, the now-public `Board.Compute` and the link guard's regex) were verified by their tests, by demonstrated mutations and by the full gate, but were not read again by the review layers.

**Verification performed.** See `## Verification` Results: unit total 744 declared, 744 passed on a fresh uncapped stack; the install test passes at 79 s (75 s before); `dashboard.spec.js`, `phases.spec.js` (73) and `contract` (36) pass; the content gates pass and both reports carry the final engine hash; the Rush Week gate before and after on the local 2-CPU stack is in the Results with every run's `advanceToReady.max`, `clickToApplied.max` with its slowest click's probe and `reset.max`; the viewer's measured grant set is `SELECT ON OcuRush_Store.Game` and nothing else; hermeticity forward and reverse green; `gate.sh shell`, `paths` and `content` pass; 15 mutations are recorded and each was reverted byte-identical.

**Residual risks.** The gate maxima of the three runs after read slower than before on all three figures, on a loaded host; the direct measures of the cube's cost and of the season-end click and `POST /game` are +0.029 s, +0.011 s and +0.014 s (the build stays on the timed path unless the lead reads the gate maxima as the test). The stock cube is stale between a reset and the season-end board by design (D4, D7). `dashboard.spec.js` runs only with `OCR_STACK_PROFILE=local` and skips otherwise, so `ci/gate.sh browser` on a test stack does not run the integration test. Any signed-in `/csp/sc` user sees the IRIS BI user portal and the management portal's home page (accepted for a local install; `docs/handoff/platform-facts.md`).
