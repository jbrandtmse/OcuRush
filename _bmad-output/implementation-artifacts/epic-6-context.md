# Epic 6 Context: Rush Week

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Make the entry's real season exist and make it fast. The seeded generator designs a Monday-to-Friday week (December 14 to 18, 2026) on top of the unchanged supplied kit data, so that late trucks, expiring stock and damp weather all bite while day 0 still equals the kit apart from listed exceptions. A complete first draft of the five days' scenes and the season result plays start to finish, passes the play-through gate and has been measured against the timing targets (6.2b, 6.2c). The last story (6.3, the burn-down) closes Epic 6's open ledger entries before the epic merges, so that no known timing spike or flaky test rides into Epic 7. Those entries are the cube sync's 2 s lost-lock retry, which pushes a reset or a click past its limit when the product's minute task runs beside it, one test that waits a fixed pause and is flaky, and two checks that no test pins. The generated dataset also counts as the entry's own dataset, and the draft keeps the entry complete even if the owner's rewriting sessions run short.

## Stories

- Story 6.1: The generator designs the week (done)
- Story 6.2: A first draft of Rush Week, the whole week and the result (done)
- Story 6.2b: Rush Week meets its timing targets (done)
- Story 6.2c: The advance and the reset meet their timing targets (done)
- Story 6.3: Epic 6 burn-down

## Requirements & Constraints

- **Timing numbers never move.** On a warm instance the targets are advance 2 s, click to `applied` 0.5 s, reset 1 s and `ActivateSeason` 30 s. The gate fails a run past twice the target (limits 4 s, 1 s and 2 s). The reset's wait of at most 3 s for the product's analyses to settle is not counted in the reset's seconds and is reported beside them. Measure first, then fix. Never relax a number, add a pause or a wait, widen a pool, or rerun a red gate until it passes: a red result is evidence, and it is recorded with its probe. On a hosted run, a click over 1 s is a defect.
- **The bar for the burn-down.** Each ledger entry is fixed with a test that pins it (a mutation that removes the fix must turn the test red) or closed with evidence when it is adjudicated.
- **The lost-lock retry, in the reset and the click.** When the product's minute task starts beside a reset or a click, OcuRush's product cube sync counts the task's unfinished sync row as a lost lock, and its retry waits 2 s. A reset measured 2.49 s past its settle wait, and the board's sync in a click took 2.069 s. The fix stops counting another process's unfinished sync as a lost lock. It does not change a pause, a wait, a pool or a limit. Measure it with the minute task started inside a reset, before and after the fix, and on the click path with the click probe. The same retry serves the install, phase 2, the board and the reset, so all four must keep working, and a cube build that really loses its lock must still be retried. In the same window the minute task can raise issues for the reset's deleted rows, so the settle wait can run out. That wait is not counted in the reset's seconds.
- **Tests wait for a state, not for time.** A test that reads an issue after a fixed `Hang` can go red on a cold stack, because the product answers 500 while the issue's analysis runs. Wait for the analysis to finish, or read the status through the list.
- **Faults are pinned through their real entry point.** Check the good-lot day fault through the play-through's day-fault method, not only through the pure helper or a passing report. The reload's day-0 comparison needs a test that reloads a season in which only `dayZero` changed.
- **The choice path, the advance and the cap are settled for the release.** Both choice holds wait on the product's completion call (about 5 s) and do no work there. Shortening them is post-contest backlog. The advance's wait in the product's analysis queue is reported beside its seconds and is never subtracted; AD-17 stays unchanged (the lead's veto ruling U-139, option B; the owner may still reverse it). Rush Week's `maxScenesPerDay` stays 6, and only to size the pools. Leave the choice path, the pools, the `Queue Issue Analysis` poll and the product's queuing as they are. The first click stays warmed at `ActivateSeason` and at each new game or reset.
- **The week's shape holds.** No day raises all three problems, and each problem shows at least once. Lots cross the 21-day line on at least three days, and each such part keeps a good lot that day. Two to four trucks slip every day, and at least two key parts fall short over the week. Day 0 equals the supplied data except the figures that `design.exceptions` lists. Timing and test work changes no scene, design, weather or rule.
- **Content rules, kept by any edit.** Days 1 to 5 hold scenes with two or three real choices. Their effects use existing engine verbs, their consequences land on later days, and every figure comes from a slot. Text is original plain US English. It names no real company or person, never prints a lot's raw UUID, names an art id from `web/art/catalog.json` and carries no draft marker. A three-day copy of the season still loads and plays.
- The full unit suite runs on each story's final tree. Compare its total with the declared `Test` count.

## Technical Decisions

- **A season is content.** `content/rush-week/season.json` holds the days, the design (seed, `RW` prefix, trucks, lots, `lateTrucks`, exceptions, slip range and a weather sample per day) and the rules. No class holds a day count, a date or a season fact. `docs/season-dataset.md` must stay true.
- **The generator** (`OcuRush.Season.Generator`) is Embedded Python that uses only the standard library, reads no clock and draws no unseeded random numbers, so its output is byte-identical. Kit CSVs and generated data are never committed.
- **Activation and reload.** `ActivateSeason` is the only way to make a season active. `ReloadSeason` and `ci/content-reload.sh` apply content without a reinstall, and activate again when the design changed. The `local` and `demo` profiles activate `rush-week`; `test` stays `fixture-3day`.
- **The installer** (`Installer.Run`) adds production items and the 1 s analysis poll through `Ens.Config`. It never edits the product's production class.
- **The reset (AD-5, AD-17)** purges the queues and aborts waiting scene processes, deletes the run's product rows and restores the snapshot. It then lets analyses settle (at most 3 s, not counted) and syncs every cube that the game, the board or the dashboard reads.
- **Product defects.** A cube build that loses its lock is retried. The product's rebuild task reports success even when a build lost its lock, so each cube's latest build row is checked. The product's minute task runs the cube sync, then the KPI issue raise, then the issue clean-up.
- **The play-through** records the timings with probes. The advance probe has `call`, `queue`, `scenes` and `reraised`. The click probe splits the read into `settle`, `close` and `state`. The reset reports its `settle`. The play-through writes `content/<season>/playthrough.json` with the season, the inputs and the engine hashes. Any change under `src/OcuRush` outside `Test/` changes the engine hash, so both seasons' reports (`rush-week` and `fixture-3day`) must then be regenerated on fresh stacks. `ci/gate.sh content` fails on a mismatch.
- **Product reads only through the gateway.** Committed engine code never reads `Ens.*` queues or headers. Most product `SC.*` classes on these paths are deployed stubs, so check `docs/handoff/platform-facts.md` first and measure their behavior on a stack.
- Gating and timing runs use throwaway `ocr-*` stacks (at most two at once), never the dev slot.

## Cross-Story Dependencies

- 6.3 works on 6.2c's tree. 6.2c's review measured the lost-lock retry and routed it to the burn-down. The fix lives in the product cube sync that earlier stories (2.x and 3.4b) wrote, so tests of the install, phase 2, the board or the reset may move.
- A story does not amend an AD. Measured changes to queuing or timing rules go to the Planner as veto items first.
- Story 8.2 measures three things on the demo host before the demo profile ships: the amd64 install step (205 s against 180 s), Rush Week's clicks (0.677 s hosted) and the advance of a live day with all three kinds (4.118 s hosted, against the 4 s limit).
- Epic 6 builds on Epic 3 (detectors, verbs, score, KPIs and the lots API) and Epic 5 (reload, full coverage and the hard gate). A new verb, slot, condition or event kind is an engine change, not content.
- Epic 7's dashboard and Epic 8's README and demo profile rely on Rush Week as the active season and on its timing. Epic 9 reuses the generator for a second season.
