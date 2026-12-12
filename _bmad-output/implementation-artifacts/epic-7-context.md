# Epic 7 Context: The dashboard and "What is real here"

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Make the product's work visible in two ways. On a local install, a judge signs in with a read-only viewer account and opens an IRIS BI warehouse dashboard over the product's cubes and OcuRush's own (contest task 4). It shows the figures Sam cares about, and they match the game's end-of-day board and season result. In the game, every scene gets a "What is real here" panel that shows the product issue behind the scene, the KPI that raised it, every figure with its source, and the calls made to the product. The epic matters because it closes the fourth contest task and backs the claim that the product is not a prop. It builds on Rush Week as the active season and must not cost any of the timing the earlier epics won.

## Stories

- Story 7.1: The warehouse dashboard (task 4)
- Story 7.2: The "What is real here" panel

## Requirements & Constraints

- **Dashboard content.** The dashboard shows at least: the percentage of inventory expiring within 21 days of the game date, late sales orders, revenue by product, supplier on-time (task 1), the current humidity and its issue, and the season score. It is built over the product's cubes and ours, and the installer installs it on every instance with IRIS BI enabled for `/csp/sc`.
- **Same figures as the game.** The game's board and result already read the same KPIs through the gateway. A test opens the dashboard from the result screen's link on a local install and checks that it shows the same score and supplier on-time as the board.
- **Viewer account.** The `local` profile only creates `ocurushviewer`, read-only on the dashboard and its cubes and nothing else. It has a fixed password written in the README. That password is not a secret, because the account is read-only and reachable only on 127.0.0.1. The install's closing lines name the account and point to the README. The `demo` and `test` profiles create no viewer.
- **Panel content.** For each scene the panel shows the issue uid and status, the raising KPI with its value and thresholds, every figure with its source, the day's raise calls and the scene's own calls (method, path, milliseconds), the weather mode and fetch time for humidity, and the game rules used, labeled as game rules. A value the product computes from the real clock carries "computed by the product as of <real date>". The panel works by keyboard and in reduced motion, and a Playwright test proves it.
- **Ledger items in scope.** DW-156 (7.2): a later effect's product reads are logged with the original scene's event uid, so the day's calls miss them. The panel must count them on the day they run. DW-190 (7.1): `Scene.TestAStaleOrResettingRequestWritesNothing` must report each extra scene-process log row's code and source when it fails. A red with that output is fixed in 7.1.
- **U-139 (2) (owner decision, 2026-12-12):** the panel, or else the README's known-limits section (Story 8.3), says plainly that a busy day takes a second or two longer because the product starts one issue analysis per second. Plain words, no blame.
- **Timing does not move.** The targets are advance 2 s, click 0.5 s and reset 1 s. The gate fails a run past the limits of 4 s, 1 s and 2 s. Never relax a number, add a pause or rerun a red to green.
- **Security and public text.** Never give `%All` to an unauthenticated application, and never widen `OcuRushPlayer` to fix a failure. Change no shipped account. Write public text in plain US English.

## Technical Decisions

- **"What is real here" comes only from the gateway (AD-8).** Every figure fills a slot that resolves through the gateway to a value and its source. The scene's `real` block (`issue`, `kpi`, `figures`, `calls`, `dayCalls`, `weather`) already exists in `GET /state` and is described in `docs/api.md`. The page shows the block as it is and never computes or rewords a figure.
- **The page renders server state (AD-9).** It calls only `/ocurush/api` and holds no game rule. A story may add keys to the state. Renaming or removing one changes the Api, the page and `tests/contract/state-shape.json` in the same story.
- **The contest tasks are product features (AD-14).** Task 4's dashboard is IRIS BI, opened from the game. The online demo exposes only `/ocurush`, with no `/csp/sc`, so the demo shows the task through the board and the result. The profile's config carries the dashboard link (AD-18). An allow-listed read-only dashboard path on the demo proxy stays off.
- **Cubes.** Our cubes over the custom objects live in `src/OcuRush/BI/Late/` and are compiled by the installer after the objects exist, outside the package's normal compile. The dashboard goes under `OcuRush.BI`. KPI and cube names start `OcuRush`. The installer adds the dashboard step after the web applications and before `ActivateSeason` (AD-15) and stays idempotent.
- **Product quirks that apply here.** The KPI values call ignores a dimension filter, so read by expanding one dimension. A cube is not current until it is built or synced. A build that loses its lock is retried, and each cube's latest build row is checked. Guard percentage KPIs against a zero denominator. The reset syncs every cube that the game, the board or the dashboard reads.
- **One clock (AD-19).** Every KPI, cube filter and query we define takes the game date from `OcuRush.Engine.Clock.Today()` or filters on dates the engine stamps. Read no real clock except for provenance times and call timings.
- **The engine hash.** Any change under `src/OcuRush` outside `Test/` changes the engine hash, so the `rush-week` and `fixture-3day` play-through reports must be regenerated on fresh stacks. `ci/gate.sh content` fails on a mismatch.
- Gating tests run on throwaway `ocr-*` stacks in recorded weather, never on the dev slot. Many product `SC.*` classes are deployed stubs, so check `docs/handoff/platform-facts.md` first and measure their behavior on a stack.

## UX & Interaction Patterns

- Every scene has a "What is real here" panel (UX-DR6). It opens from the scene, works by keyboard and on a tablet, and follows the single motion module, which honors `prefers-reduced-motion`.
- The panel uses theme tokens only (`web/theme/tokens.css`) and keeps the holiday frame. It labels game rules as game rules, apart from the product's figures.
- The result screen carries the dashboard link on a local install. The demo shows the same figures on the board and the result instead.

## Cross-Story Dependencies

- 7.1 and 7.2 are independent of each other. Both build on Epic 3 (the task KPIs, the board and the ledger KPI behind the score), Epic 4 (the page, its result screen and Playwright) and Epic 6 (Rush Week as the active season in `local` and `demo`).
- Epic 6's retro items go to Epic 8, not to this epic, under owner decision U-140: DW-224 (the last-day re-advance in the warm-up) to 8.1, DW-225, DW-227 and DW-228 to 8.2, and DW-226 (guide and dataset wording) to 8.3.
- Epic 8 depends on this epic: the README (8.3) documents the viewer account, its password, how to open the dashboard and "What is real here". If 7.2 does not carry the U-139 (2) line, 8.3 must.
