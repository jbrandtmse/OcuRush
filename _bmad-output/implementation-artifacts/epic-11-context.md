# Epic 11 Context: A second season (if time allows)

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Give a returning player a second, shorter season built by the same seeded generator, so they can play again against a different week's trouble and see other choices hold up. Around the season, the epic clears Epic 9's leftover page fix, hardens the loader and the dashboard for the rules a second season relies on (live weather on every day, one good-stock rule), measures where the advance's time goes on a slower CPU, and brings the content guide up to what a season writer needs. The season is optional: it must be done and green by December 19, 2026, otherwise it waits until after the contest; no partial season ships. The second season, `gingerbread-week`, is built; what remains is the season writer's guide.

## Stories

- Story 11.0: Epic 9 Deferred Cleanup (done)
- Story 11.1: The live-weather loader check and the dashboard tied to Lots (done)
- Story 11.1b: The advance's call on a slower CPU (done: measured, no cut)
- Story 11.1c: A second season, Gingerbread Week (done)
- Story 11.1d: The season writer's guide

## Requirements & Constraints

- The guide work (DW-187) adds to `docs/content-guide.md` what a season writer still lacks: each slot's meaning, an example `season.json` with its JSON types, the weather sample's format, which scene an event becomes, what fails a play-through, how to start the gate's stack, and the reload paths in full.
- It must also say that a season with no slip range is exempt from the three-kind rule, and that a three-scene day waits 2 s or more in the product's queue.
- Every statement the guide adds must be true of the code, and `tests/ci/content-guide.test.sh` must check the new statements against the code. A scratch guide with a statement removed, or code whose wording changed, should turn the check red, as the existing break cases do.
- The guide is public text and a veto item: original plain US English, no real company or person, no other contest entry, no host address, no secret.
- Seasons that ship: `fixture-3day` (test fixture), `rush-week` (five days, Monday December 14 to Friday December 18, 2026, prefix `RW-`) and `gingerbread-week` (four days, Monday December 14 to Thursday December 17, 2026, prefix `GW-`). Day 0 of each is the kit's snapshot, Friday December 11, 2026, and every day-0 task figure equals the supplied data. The default install season, the demo profile and the online demo stay on `rush-week`.
- Timing gate (unchanged): advance to scenes ready at most 2 s, click to outcome at most 0.5 s, reset at most 1 s, `ActivateSeason` at most 30 s; the gate fails past twice the target.

## Technical Decisions

- **A season is content (AD-4).** `season.json` holds the days (date, label), the generator design (seed, designed shortages, late trucks, lots crossing the 21-day line, the recorded weather sample per day) and the game rules (fees, rates, score constants, `maxScenesPerDay`, KPI thresholds such as the humidity peak); `scenes/` holds the scenes. The day count is the length of the day list; no class holds a day count, a date or a season fact. The generator (Embedded Python, standard library only) reads the design from the loader's accepted copy and the kit CSVs, keeps every kit row as it stands, designs only what lies after the snapshot, and gives byte-identical output for the same kit, design and seed. Generated ids carry the season's prefix; generated files are never committed. `Installer.ActivateSeason(id)` is the one way to make a season active.
- **One loader, closed vocabularies (AD-6).** The loader is the only reader of content files and reports every error with file and JSON path. Event kinds are `supplier`, `expiry` and `humidity`. A new verb, slot, condition or kind is an engine story, not content.
- **Live-weather check.** A designed week (a season with a slip range) that has a damp-air rule must have, on every day, a humidity scene whose only conditions are day conditions; otherwise the loader names the first uncovered day. A season with no slip range, such as `fixture-3day`, is not held to it.
- **Play-through gate (AD-7).** `content/<season>/playthrough.json` carries the season folder hash, `inputsHash` (art ids and named weather samples) and `engineHash` (`src/OcuRush` without `Test`). `ci/gate.sh` fails on any drift, so any change under `src/OcuRush`, even a doc comment, forces all three seasons' reports to be regenerated.
- **Scenes per day (AD-16).** The first match in the season's declared scene order wins; at most `maxScenesPerDay` events a day, like events grouped.
- **Good stock.** `OcuRush.Engine.Lots` holds the one rule (quantity above 0, expiry after the game date + `MINDAYS`, 21), used by packing, the expiry scenes, task 2's API and the dashboard.
- **Weather and determinism (AD-14, AD-19).** Gating tests run on recorded weather; recorded samples are National Weather Service data listed in `ASSETS.md`. `OcuRush.Engine.Clock.Today()` is the only "today".
- **Tests run on throwaway `ocr-<story-key>-<purpose>` stacks (AD-12)**, at most two at once; the dev slot is only for loading and trying.

## Cross-Story Dependencies

- 11.1d is written against the guide as 11.1c left it and may use `gingerbread-week` as its worked example; its queue-wait sentence can cite 11.1b's slower-CPU section in `docs/handoff/platform-facts.md`.
- DW-187 also carries two guide gaps deferred by earlier stories: the slip range's field description does not mention the loader's humidity coverage check, and the guide tells a writer to give a day with a crossing lot a dry sample, while Gingerbread Week's damp Monday crossing is legal because no named truck is due that day.
- 11.1b changed no engine source, so `engineHash` is unchanged since 11.1. If 11.1d touches anything under `src/OcuRush` outside `Test/`, all three reports must be regenerated and pass.
- The epic builds on Epic 6 (generator and Rush Week) and Epic 5 (reload, full coverage gate).
