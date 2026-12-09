# Epic 4 Context: The game in a browser, with the holiday theme

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

A visitor plays the season in a themed browser page served by the instance: they take the single seat or wait in a short queue, and every player starts from a clean day 1. The page is a pure renderer of server state, so the engine finished in Epics 2 and 3 becomes playable by judges and demo visitors without any game rule moving into JavaScript. The cleanup, the page, the seat and queue, the holiday frame, the art catalog and every drawn scene and item (through 4.5b) are done. What remains is Story 4.6, the epic's burn-down: close the open ledger entries (a first-run test failure on fresh stacks, a reset timing bound that disagrees with the settle ceiling, and a flaky unit test) before the epic merges, so no known flake or timing gap rides into the next epic.

## Stories

- Story 4.0: Epic 3 Deferred Cleanup
- Story 4.0b: Product guards, the handoff facts and repo-relative paths
- Story 4.1: The page plays the season
- Story 4.2: One seat, a queue and a reset between players
- Story 4.2b: The page's seat, queue and heartbeat
- Story 4.3: The holiday frame: tokens, palette, snow and motion
- Story 4.4: The art catalog and the key illustrations
- Story 4.5: Illustrations for every scene kind and item
- Story 4.5b: The packing line's baskets hold the drawn products
- Story 4.6: Epic 4 burn-down

## Requirements & Constraints

- Burn-down rule: each chartered entry is either fixed with a test that pins it or closed with evidence at its ledger adjudication. A flake or first-run failure is fixed at its cause or its test is made hermetic; an unchanged rerun passing is not a fix.
- Timing on a warm instance: advance to every scene ready at most 2 s; click to outcome shown at most 0.5 s; reset at most 1 s; season activation at most 30 s. The gate fails past twice the target (limits 4 s, 1 s, 2 s for advance, click, reset). These targets and limits do not change; a test bound and the code's wait ceiling must agree, by measurement.
- Reset is real: after a game with data-changing choices, a reset or new game returns the starting fingerprint exactly (row counts and totals per registry table, task-1 KPI per supplier, ledger cube fact count, zero issues, analyses, tasks, waiting processes and ledger rows), and no analysis from the previous game arrives late.
- Single seat: one player at a time, a FIFO queue capped by config (default 20; past it `503`), idle rules, and a world reset before the next player is admitted. License use stays at or below 4 of 8 units with 10 simulated visitors.
- Accessibility: motion honors `prefers-reduced-motion`; every illustration has a text equivalent and the game plays without pictures; keyboard and tablet use.
- Security: `/ocurush` and `/ocurush/api` are unauthenticated and run with the one role `OcuRushPlayer`, never widened to fix a failure.
- A non-test change under `src/OcuRush/` makes the committed play-through report stale (its engine hash): regenerate the report and pass the content gate in the same story.
- A unit class stays within the 140 s per-class budget.
- Public text: US English, plain words; committed files carry repo-relative paths only (a check fails on any home-folder path).

## Technical Decisions

- **Throwaway stacks:** gating suites (unit classes `OcuRush.Test.*`, content gate, contract test, Playwright) run on `ocr-<story-key>-<purpose>` compose projects via the committed `ci/` scripts, at most two at once, removed on failure too; `ci/gate.sh` is the local gate. The dev slot is for loading, compiling and trying; a single unit class may run there while iterating, never as gate evidence. A first-run failure is investigated on a fresh stack, where it occurred.
- **Run-scoped work:** every inserted row has a `uid` starting `OCR-<run>-`, and every asynchronous unit (scene process, choice and weather requests, effects) carries its run; under the engine lock, work for a stale run is refused and logged. Reset purges the production's queues, aborts waiting scene processes, deletes the game's issues, analyses, options, tasks and `OCR-` rows, restores registry columns from the season snapshot, and syncs the cubes.
- **Season activation** takes the starting snapshot that resets return to; the play-through refuses unless its season is active and the dataset matches the snapshot.
- **Determinism:** one clock (`Clock.Today()`); no wall-clock reads in business logic except provenance, call timings and the seat timeout; gating tests use recorded weather. Same season, seed and choices give the same days.
- **Play-through report:** records the timings and a reset that misses the fingerprint; it is committed with the content, and the gate fails if the season's or the engine's hash differs from it.
- **Page stack:** static HTML, CSS and ES2022 modules under `web/` at `/ocurush/`, no framework or build step; the page holds no game rule and calls only `/ocurush/api`. Colors, type, spacing and motion live only in `web/theme/tokens.css`; one motion module; art through `web/art/catalog.json` and one drawing module per art id built from `web/art/kit.js`. Playwright `@playwright/test` 1.65.2 in `tests/e2e`, structure and labels only, no screenshot comparison.

## Cross-Story Dependencies

- 4.6 works on the engine and tests from earlier stories: the reset's settle wait came from 4.2 (DW-163, analyses arriving late after a new game), the reset fingerprint test from the Epic 2 engine, and the `SeasonActivation` and `PlayThroughBoardFault` test classes from earlier epics.
- 4.6 closes Epic 4; the epic merges after it. Epic 5 (content sessions) opens after Epic 4.
- Epic 6's `rush-week` scenes must each name a catalog art id; items cut by schedule in 4.5 are Epic 6's to pick from. Epic 7 owns the "What is real here" panel; Epic 8's unattended demo relies on this epic's seat and reset.
- Stretch, not scheduled: real products on the page via a new `GET /state` field and an item badge. Not part of this epic.
