# Epic 7 Context: The dashboard and "What is real here"

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Make the product's work visible in two ways. On a local install, a judge signs in with a read-only viewer account and opens an IRIS BI warehouse dashboard (contest task 4) whose figures match the game's end-of-day board and season result. In the game, every scene gets a "What is real here" panel: the product issue behind the scene, the KPI that raised it, every figure with its source, and the calls made to the product. The epic closes the fourth contest task and backs the claim that the product is not a prop. The dashboard is done; the panel is next, together with a fix so that a new game or a seat handover never fails because the product is still finishing earlier choices.

## Stories

- Story 7.1: The warehouse dashboard (task 4) (done)
- Story 7.2: The "What is real here" panel

## Requirements & Constraints

- **Panel content.** For each scene: the issue uid and status; the raising KPI with its value and thresholds; every figure with its source; the day's raise calls and the scene's own calls (method, path, milliseconds); the weather mode and fetch time for humidity; and the game rules used, labeled as game rules. A value the product computes from the real clock carries "computed by the product as of <real date>".
- **Later effects count on their day (DW-156).** A later effect's product reads are logged with the original scene's event uid, so the due day's calls miss them today. The panel must count them on the day they run.
- **New game and handover always succeed (DW-230).** A new game or a seat handover that starts while scene processes are still running must succeed. The reset waits for or retries the processes it clears, within the reset limit where it can, and never leaves the game on "The last reset did not finish" for that cause.
- **Why a busy day takes longer (U-139 (2), owner decision).** The panel, or else the README's known-limits section (Story 8.3), says plainly that a busy day takes a second or two longer because the product starts one issue analysis per second. Plain words, no blame.
- **Timing does not move.** Targets: advance 2 s, click 0.5 s, reset 1 s. The gate fails past 4 s, 1 s and 2 s. The last amd64 run had almost no room under two targets (slowest click 0.494 s, slowest reset 0.984 s), so add no product read to the click or reset path without measuring it. Never relax a number or rerun a red to green.
- **Dashboard and viewer stay as delivered.** The board, the result and the dashboard show the same score and supplier on-time. The viewer account exists in the `local` profile only, is read-only, and reaches only the dashboard and its cubes. `demo` and `test` have no viewer and no dashboard link.
- **Security and public text.** Never give `%All` to an unauthenticated application and never widen `OcuRushPlayer` to fix a failure. Change no shipped account. Public text is plain US English and claims only what the product does.

## Technical Decisions

- **The panel's data comes only from the gateway (AD-8).** Every figure fills a slot that resolves through the gateway to a value and its source (KPI, table and record, REST path, or a game rule). The page shows the scene's `real` block as it is and never computes or rewords a figure.
- **The block exists; the panel does not.** `GET /state` already returns `real` with `issue`, `kpi`, `figures`, `calls`, `dayCalls` and `weather`, defined in `docs/api.md`. It has no separate list of game rules (a rule shows only as a figure's source) and no "as of" mark. What the panel lacks is added on the server, not worked out in the page.
- **State contract (AD-9).** The page calls only `/ocurush/api` and holds no game rule. Adding a key is allowed. Renaming or removing one changes the Api, the page and `tests/contract/state-shape.json` in one story. `docs/api.md` defines `dayCalls` as the day's calls that name no scene, so the DW-156 fix updates that text too.
- **What holds up a reset (platform fact M17).** A scene process can still be running 16 to 20 s after its choice reads `confirmed`. The reset's delete of that process gives up on its lock after about 10 s, and the game stays `resetting`. Simply waiting for the processes cannot meet the 1 s target. `productStatus` does not show when they have ended; an unfinished `OcuRush_Production.SceneProcess` row whose scene has a decision does. That the product's 25 s wait for an action status on an already closed issue holds them is an inference: measure it before building on it.
- **Reset rules that bind the fix (AD-5, AD-17).** Work of an earlier run is refused under the engine lock and changes nothing, so a process that outlives the reset must not write into the next game. After a reset the starting fingerprint holds exactly, with zero waiting processes. No holder of the world lock waits on the production or on a REST call. The only wait kept out of the reset's time is the one for unfinished issue analyses, at most 3 s, and one that runs out is logged. Product, `Ens*` and `Security.*` calls stay in `OcuRush.Product.*`, each in-process one under its exception letter (AD-1).
- **Layers.** `OcuRush.BI` may read Engine, Season and Store, read only, so the dashboard reuses the game's rules and day instead of copying them. It writes nothing, and none of those layers may depend on BI.
- **One clock (AD-19).** KPIs, cube filters and queries take the game date from `OcuRush.Engine.Clock.Today()` or filter on dates the engine stamps. The real clock is read only for provenance times, call timings and the seat timeout. The product computes arrival categories of shipments in transit from the real clock, so the on-time KPI counts delivered shipments only.
- **Engine hash.** Any change under `src/OcuRush` outside `Test/` changes it, so the `rush-week` and `fixture-3day` play-through reports are regenerated on fresh stacks. `ci/gate.sh content` fails on a mismatch.
- **Tests.** Gating tests run on throwaway `ocr-*` stacks in recorded weather, never on the dev slot. Many `SC.*` classes are stubs without source: read `docs/handoff/platform-facts.md` first, then measure.

## UX & Interaction Patterns

- Every scene has the panel. It works by keyboard, with focus always visible (a 3-pixel warm ring), on a tablet, and in reduced motion. A Playwright test proves keyboard and reduced motion.
- All motion goes through the single motion module, which honors `prefers-reduced-motion`. Colors, type, spacing and durations come from `web/theme/tokens.css` only, and the panel follows the holiday frame in `docs/art-direction.md`.
- Game rules are labeled as game rules, apart from the product's figures.
- The result screen's dashboard link shows on a local install only and opens in a new tab, so the player keeps the seat. The demo shows the same figures on the board and the result.

## Cross-Story Dependencies

- 7.2 does not depend on the dashboard. It builds on Epic 2 (the `real` block and the reset), Epic 3 (later effects, weather, the board), Epic 4 (the page, the seat handover, Playwright) and Epic 6 (Rush Week as the active season in `local` and `demo`).
- Story 8.2's unattended demo relies on the reset fix: every handover between players is a reset.
- Story 8.3's README documents the dashboard, the viewer account and "What is real here". If 7.2 does not carry the busy-day line, 8.3 must.
- Story 8.1 decides how an IPM install treats the viewer account (DW-231); that is not part of this epic.
