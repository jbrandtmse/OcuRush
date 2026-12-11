# Epic 6 Context: Rush Week

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Make the entry's real season exist and make it fast. The seeded generator designs a Monday-to-Friday week (December 14 to 18, 2026) on top of the unchanged supplied kit data, so that late trucks, expiring stock and damp weather all bite while day 0 still equals the kit apart from listed exceptions. A complete first draft of the five days' scenes and the season result plays start to finish and passes the play-through gate, and the choice path already meets its click targets (6.2b). The remaining work (6.2c) brings Rush Week's advance and reset inside the timing targets and explains the last slow click, so a judge's day advances and new games are quick on the demo. The generated dataset also counts as the entry's own dataset, and the draft keeps the entry complete even if the owner's rewriting sessions run short.

## Stories

- Story 6.1: The generator designs the week (done)
- Story 6.2: A first draft of Rush Week, the whole week and the result (done)
- Story 6.2b: Rush Week meets its timing targets (the choice path, the first click, the pools) (done)
- Story 6.2c: The advance and the reset meet their timing targets

## Requirements & Constraints

- **Timing targets stay as they are.** On a warm instance: advance to every scene ready in 2 s, click to `applied` in 0.5 s (a game's first click included), reset in 1 s, `ActivateSeason` in 30 s. The gate fails a run past twice the target (4 s advance, 1 s click). Measure each first, then fix. Never relax a number, widen a pool, or rerun a red gate to green: a red result is evidence, recorded with its probe.
- **The advance (6.2c, DW-124).** Meet 2 s on Rush Week's busiest day, including a live three-kind day played on a 2-CPU stack (amd64 measured 4.118 s). The product's analysis queue starts one analysis per 1.0 s. If that poll or its queuing blocks the target, measure a fix and take it to the Planner as a veto item before AD-15 or the queuing change lands.
- **The warm-up miss (6.2c, DW-209).** One image build failed its install warm-up game: scene `OCR-1-D1-expiry-1` was not raised within 10 s in `StepWarm` (1 of 2 builds, cause unknown). It is on the same issue-raise path as the advance. Measure and explain it, or fix it.
- **The reset's settle wait (6.2c).** The play-through's reset timing leaves out the reset's wait of at most 3 s for the product's analyses to settle, and a test pins that.
- **The slow click in the state read (6.2c, DW-205).** A Rush Week click passed the 1 s limit with its time in the `Turn.State` read that shows it applied (1.193 s, of which the read took 1.14 s across `Advance.Settle`, `Board.Close` and `State.Read`; an earlier 2.316 s reading was unprobed). Explain it with the probe that every gate run now records and fix it, or attribute it with numbers. It stays open until then; on a hosted run such a reading is a defect, never rerun to green.
- **The choice path is settled for the release (U-138).** Both choice holds are waiting, not work: the product's completion call sleeps about 5.0 s before it answers, the scene process waits for that answer inside its action-status report (holding an `OcuRush Scene` job 5 to 10 s), and `OcuRush Choice` holds its job about 5.5 s. The owner did not approve moving the report (V1); shortening the hold is post-contest backlog (DW-211). Rush Week's `maxScenesPerDay` stays 6 for pool size only. Do not change the choice path or the cap in this epic. The first click stays warmed at `ActivateSeason` and at every new game or reset (read only; an error is logged and does not fail the reset), and the content gate keeps sampling each game's first click.
- **The week's shape holds.** No day raises all three problems (late truck, expiring lot, damp air), and each problem shows at least once in the week. Lots cross the 21-day line on at least three days, and each crossing part keeps a good lot that day. Two to four trucks slip every day, and at least two key parts fall short over the week. The play-through fails a day outside the slip range, a crossing part with no good lot, or a three-kind day (`ThreeKindFault`). Timing work changes no scene, design, weather or rule.
- **Day 0 equals the supplied data** except the figures `design.exceptions` lists. An unlisted figure that moves, or a listed one that does not, fails the day-0 test.
- **Content rules (kept by any edit).** Scenes for days 1 to 5, each with two or three real choices; effects through existing engine verbs, consequences on later days, every figure from a slot, a result screen scored by the season's rules, about ten minutes for a person. Text is original plain US English naming no real company or person, never prints a lot's raw UUID, names an art id from `web/art/catalog.json`, and carries no draft marker. A three-day copy of the season still loads and plays.
- The full unit suite runs on each story's final tree.

## Technical Decisions

- **A season is content.** `content/rush-week/season.json` holds the days, the design (seed, `idPrefix` `RW`, trucks, lots, orders, `lateTrucks` by day, exceptions, slip range, a weather sample per day) and the rules (fees, score, slip threshold, `maxScenesPerDay`, KPI thresholds). No class holds a day count, a date or a season fact. `season.json` takes no comments, so the note on the cap lives in `docs/season-dataset.md`, which must stay true.
- **The generator** (`OcuRush.Season.Generator`) is Embedded Python using only the standard library, with no clock and no unseeded randomness: same kit commit, design and seed give byte-identical files. Kit CSVs and generated data are never committed.
- **Activation and reload.** `ActivateSeason` loads only generated rows onto the installed kit, checks counts, creates KPIs, syncs cubes, takes the reset snapshot and records source hashes. `ReloadSeason` and `ci/content-reload.sh` apply content without a reinstall. The `local` and `demo` profiles activate `rush-week`; `test` stays `fixture-3day`.
- **The installer** (`Installer.Run`, one entry point) adds production items through the `Ens.Config` API, never by editing the product's production class, sets the `Queue Issue Analysis` poll to 1 s and plays a warm-up game. A production-class compile drops these settings.
- **Pools (AD-15).** `OcuRush Scene` and `OcuRush Choice` get `2 × maxScenesPerDay` jobs, at least 3. A machine plays a day in about 2 s, so several days' choices are in flight; with 6 jobs a gate run failed (click 1.286 s), with 12 at most 6 scene and 8 choice jobs were busy at once.
- **Scene selection (AD-16):** the first matching `on: {kind, when}` trigger wins, in scene order; like events are grouped, at most `maxScenesPerDay` scenes a day. A scene whose issue has not reached `workflow` 10 s after phase 2 is marked `failed` and does not block the day.
- **The reset (AD-5, AD-17)** marks the game `resetting`, purges the `OcuRush` queues and aborts waiting scene processes, deletes the run's product rows and restores the snapshot, then syncs cubes. Its analysis wait (`Reset` ANALYSISWAIT, at most 3 s) is not counted against the 1 s target, and a wait that runs out is written to the engine log.
- **The play-through** (`OcuRush.Engine.PlayThrough`) records the AD-17 timings and writes `content/<season>/playthrough.json` with season, inputs and engine hashes. Any change under `src/OcuRush` outside `Test/` changes the engine hash, so both seasons' reports (`rush-week`, `fixture-3day`) must be regenerated on fresh stacks. `ci/gate.sh content` fails on any mismatch; `ci/content-gate.sh` gives up its seat when it ends.
- **Product reads only through the gateway.** Committed engine code never reads `Ens.*` queues or headers; a probe reads only OcuRush's store, and hold times from Ens headers are a measurement, not code.
- Gating and timing runs use throwaway `ocr-*` stacks, at most two at once, never the dev slot. Product `SC.*` classes on this path are deployed stubs, so measure their behavior; it cannot be read from source.

## Cross-Story Dependencies

- 6.2c measures on 6.2b's tree and 6.2's drafted week. A fix must not change the week's shape, the content rules or the committed choice path.
- AD amendments and any change to how the day's issues are analyzed or queued go to the Planner as veto items with measured numbers before they land. The spine is not edited by a story.
- Story 8.2 measures the amd64 install step (205 s against 180 s, DW-206) and Rush Week's clicks on the demo host (0.677 s on the hosted amd64 runner, DW-212; the 1 s gate stays) before the demo profile ships.
- Builds on Epic 3 (detectors, verbs, score, task KPIs, lots API) and Epic 5 (reload, full play-through coverage, hard content gate). A new verb, slot, condition or event kind is an engine change, not content.
- Epic 7's dashboard, Epic 8's README and the demo profile rely on Rush Week as the active season and on its timing. Epic 9 reuses the generator for a second season.
