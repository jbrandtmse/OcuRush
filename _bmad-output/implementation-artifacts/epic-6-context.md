# Epic 6 Context: Rush Week

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Make the entry's real season exist and make it fast. The seeded generator designs a Monday-to-Friday week (December 14 to 18, 2026) on top of the unchanged supplied kit data, so that late trucks, expiring stock and damp weather all bite while day 0 (Friday, December 11, 2026) still equals the kit apart from listed exceptions. A complete first draft of the five days' scenes and the season result plays start to finish and passes the play-through gate. The remaining work brings Rush Week's busiest day inside the timing targets on the drafted week and states the production pool rule honestly, so a judge's first click and every advance on the demo are quick and no content value exists only to size a pool. The supplied data alone does not make the three problems hurt; the generated dataset also counts as the entry's own dataset, and the draft keeps the entry complete even if the owner's rewriting sessions run short.

## Stories

- Story 6.1: The generator designs the week (done)
- Story 6.2: A first draft of Rush Week, the whole week and the result (done)
- Story 6.2b: Rush Week meets its timing targets

## Requirements & Constraints

- **Timing targets stay as they are.** On a warm instance: advance to every scene ready in 2 s, click to `applied` in 0.5 s (a game's first click included), reset in 1 s, `ActivateSeason` in 30 s. The gate fails a run past twice the target (4 s advance, 1 s click). Measure each first, then fix; never relax a number.
- **The choice hold (6.2b).** A choice holds its `OcuRush Choice` job 5.0 to 5.5 s, and about 6% of holds last 10.1 s. The 5.0 s is the product's completion call; the extra 5 s is unexplained. Find out whether the time is waiting or work. If it is waiting, shorten it: a wider pool only hides it.
- **The first click (6.2b).** Warm the choice path at `ActivateSeason` and at new game, so a judge's first click meets 0.5 s. The content gate keeps sampling the first click.
- **The advance (6.2b).** Measure the advance on the busiest Rush Week day. If the product's 1 s issue-analysis poll blocks the 2 s target, measure a fix (for example how the day's issues are analyzed or queued) and take it to the Planner as a veto item before the installer, AD-15 or the queuing changes.
- **Pool sizing (6.2b, owner decision).** AD-15 sizes the `OcuRush Scene` and `OcuRush Choice` pools as `2 × maxScenesPerDay` from one day, while about five days of choices can be in flight. Rush Week's `maxScenesPerDay` is 6 only to get 12 jobs (6 jobs: 4 of 12 gate runs failed `clickToApplied`; 12 jobs: 26 of 27 passed). Resolve it here: an AD-15 amendment goes to the Planner as a veto item with measured numbers, and the cap returns to 3. A reason to keep 6 must be written into the AD and go to the Planner too. Until then, the note at the scene limit in `docs/season-dataset.md` says the 6 sizes the pools. Never raise a season's cap for pool size alone.
- **Unexplained outliers (6.2b).** One gate run read `clickToApplied` 2.316 s with no job queue: put a probe on every gate run. On a hosted run such a reading is a defect, never rerun to green. One image build failed its install warm-up game (scene `OCR-1-D1-expiry-1` not raised within 10 s in `StepWarm`; 1 of 2 builds, cause unknown). It is on the same issue-raise path as the advance: measure and explain it, or fix it.
- **The reset's settle wait (6.2b).** The play-through's reset timing leaves out the reset's wait (at most 3 s) for the product's analyses to settle, and a test pins that.
- **The week's shape holds.** No day raises all three problems (late truck, expiring lot, damp air); each problem shows at least once in the week; lots cross the 21-day line on at least three days, each crossing part keeps a good lot that day; two to four trucks slip every day; at least two key parts fall short over the week. Monday to Wednesday raise a supplier and an expiry scene with dry weather; Thursday and Friday a supplier and a damp-air scene. The play-through fails a day outside the slip range, a crossing part with no good lot, or a three-kind day (`ThreeKindFault`), on every choice path.
- **Day 0 equals the supplied data** except figures `design.exceptions` lists (`units`, `lots`, `expiringShare`); an unlisted figure that moves, or a listed one that does not, fails the day-0 test.
- **Content rules (kept by any edit).** Scenes for days 1 to 5 with two or three real choices each, effects through existing engine verbs, consequences on later days, every figure from a slot, a result screen scored by the season's rules, about ten minutes to play. Text is original plain US English, names no real company or person, never prints a lot's raw UUID, and names an art id from `web/art/catalog.json`. No draft marker in the files. A three-day copy of the season still loads and plays.
- The full unit suite runs on the final tree.

## Technical Decisions

- **A season is content.** `content/rush-week/season.json` holds the days, the design (seed, `idPrefix` `RW`, designed trucks, lots, orders, `lateTrucks` by day, exceptions, slip range, weather sample per day) and the rules (fees, `rules.score.start`, `rules.slip.threshold`/`days`, `maxScenesPerDay`, KPI thresholds such as humidity 88). No class holds a day count, a date or a season fact. `season.json` takes no comments.
- **The generator** (`OcuRush.Season.Generator`) is Embedded Python, standard library only, no clock or unseeded randomness; same kit commit, design and seed give byte-identical files. Kit CSVs and generated data are never committed.
- **Activation:** `ActivateSeason` loads only generated rows onto the installed kit (the product's loader only inserts), checks counts, creates KPIs, syncs cubes, takes the reset snapshot and records source hashes. `ReloadSeason` and `ci/content-reload.sh` apply content without a reinstall. `local` and `demo` profiles activate `rush-week`; `test` stays `fixture-3day`.
- **The installer** (one entry point, `Installer.Run`) adds production items through the `Ens.Config` API, never by editing the product's production class; it sets the `Queue Issue Analysis` poll to 1 s and plays a warm-up game, then restores the run number. A production-class compile drops these settings.
- **Scene selection:** the first matching `on: {kind, when}` trigger wins, in scene order; like events are grouped; at most `maxScenesPerDay` scenes a day. A scene whose issue has not reached `workflow` 10 s after phase 2 is marked `failed`.
- **The play-through** (`OcuRush.Engine.PlayThrough`) records the timings and writes `content/<season>/playthrough.json` with season, inputs and engine hashes. Any change under `src/OcuRush` outside `Test/` changes the engine hash, so both seasons' reports (`rush-week`, `fixture-3day`) must be regenerated on fresh stacks; a content change (such as the cap) regenerates that season's report. `ci/gate.sh content` fails on any mismatch. `ci/content-gate.sh` gives up its seat when it ends.
- Gating and timing runs use throwaway `ocr-*` stacks, never the dev slot.

## Cross-Story Dependencies

- 6.2b measures and tunes on 6.2's drafted week; a fix must not change the week's shape or break the content rules above. `docs/season-dataset.md` must stay true (the scene-limit note in particular).
- AD-15 pool changes and any change to how the day's issues are analyzed or queued go to the Planner as veto items with measured numbers before they land.
- Builds on Epic 3 (detectors, verbs, score, task KPIs, lots API) and Epic 5 (reload, full play-through coverage, hard content gate). A new verb, slot, condition or event kind is an engine change, not content.
- Epic 7's dashboard, Epic 8's README and the demo profile rely on Rush Week as the active season and on its timing; Epic 9 reuses the generator for a second season.
