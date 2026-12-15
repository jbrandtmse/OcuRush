# Epic 11 Context: A second season (if time allows)

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Give a returning player a second, shorter season built by the same seeded generator, so they can play again against a different week's trouble and see other choices hold up. Before the season itself, the epic clears Epic 9's leftover page fix, hardens the loader and the dashboard for the rules a second season relies on (live weather on every day, one good-stock rule), measures where the advance's time goes on a slower CPU, and brings the content guide up to what a season writer needs. The season is optional: it must be done and green by December 19, 2026, otherwise it waits until after the contest; no partial season ships.

## Stories

- Story 11.0: Epic 9 Deferred Cleanup (done)
- Story 11.1: The live-weather loader check and the dashboard tied to Lots (done)
- Story 11.1b: The advance's call on a slower CPU
- Story 11.1c: A second season
- Story 11.1d: The season writer's guide

## Requirements & Constraints

- The second season (FR24) is another content folder under `content/<season-id>/`, activated by `ActivateSeason` or `ReloadSeason`; fewer than five game days; day 0 is the kit's snapshot (Friday, December 11, 2026) and every day-0 task figure equals the supplied data.
- Its season id and generated-id code prefix collide with no existing season (`fixture-3day`, `rush-week`, prefix `RW-`) and with no kit uid prefix; its trouble differs from Rush Week's.
- It is a designed week with a slip range, so it must pass the live-weather loader check from 11.1: a day-only humidity scene on every day. A content test pins the season.
- Text is original plain US English, names no real company or person, and holds no ASCII digit outside `"literal": true` fields. New art, if any, is original and listed in `ASSETS.md`; new weather is recorded National Weather Service samples only, each listed in `ASSETS.md` with its source, fetch time and public-domain status.
- The default install season, the demo profile and the online demo stay on `rush-week`. The installer's profile or the README says how to choose the new season.
- The play-through must pass, be committed, and meet the timing gate unchanged: advance to scenes ready at most 2 s, click to outcome at most 0.5 s, reset at most 1 s, `ActivateSeason` at most 30 s. The gate fails past twice the target.
- The slower-CPU work (DW-271) measures the advance's call on a stack capped with `OCR_STACK_CPUS` (`docker --cpus`) in Rush Week with recorded weather. It records in `docs/handoff/platform-facts.md` where the time goes, OcuRush's own steps against the product's calls, and labels anything not measured "(inference)". It may cut only OcuRush's own share, with no limit, pool, poll or queue changed. If there is no measurable share, nothing under `src/OcuRush` changes and the measurement is the deliverable.
- The guide work (DW-187) adds to `docs/content-guide.md`: each slot's meaning, an example `season.json` with JSON types, the weather sample format, which scene an event becomes, what fails a play-through, how to start the gate's stack, the full reload paths, that a season with no slip range is exempt from the three-kind rule, and that a three-scene day waits 2 s or more in the product's queue. Every added statement must be true of the code and checked by `tests/ci/content-guide.test.sh`.
- Public text names no other contest entry, no host address and no secret.

## Technical Decisions

- **A season is content (AD-4).** `season.json` holds the days, the generator design (seed, designed shortages, late trucks, lots crossing the 21-day line, the recorded weather sample per day) and the game rules (fees, rates, score `start`, `maxScenesPerDay`, KPI thresholds such as the humidity peak). No class holds a day count, a date or a season fact. The generator (Embedded Python, standard library only) reads the design from the loader's accepted copy and the kit CSVs, keeps every kit row as it stands, designs only what lies after the snapshot, and produces byte-identical output for the same kit, design and seed. Generated files are never committed.
- **One loader, closed vocabularies (AD-6).** The loader is the only reader of content files and reports every error with file and JSON path. Event kinds are `supplier`, `expiry` and `humidity`. A new verb, slot, condition or kind is an engine story, not content.
- **Play-through gate (AD-7).** `content/<season>/playthrough.json` carries the season folder hash, `inputsHash` (art ids and named weather samples) and `engineHash` (`src/OcuRush` without `Test`). `ci/gate.sh` fails if any of them drifts, so any change under `src/OcuRush` (including 11.1b's cut) means regenerating every season's report.
- **Scenes per day (AD-16).** The first match in the season's declared scene order wins; at most `maxScenesPerDay` events a day, like events grouped. Rush Week sets `maxScenesPerDay` to 6 for pool sizing only (production items pool `2 × maxScenesPerDay`, at least 3).
- **Good stock (Lots).** `OcuRush.Engine.Lots.Good` is the one rule: quantity above 0, expiry after the game date + `MINDAYS` (21). Packing, the expiry scenes, task 2's API and the dashboard's expiring figure all use it.
- **Weather (AD-14, AD-19).** All gating tests run in recorded mode. In live mode any day can be damp, which is why a live-capable season needs a day-only humidity scene every day.
- **Determinism and one clock (AD-19).** `OcuRush.Engine.Clock.Today()` is the only "today" in business logic.
- **Tests run on throwaway `ocr-<story-key>-<purpose>` stacks (AD-12)**, at most two at once; the dev slot is only for loading and trying.

## Cross-Story Dependencies

- 11.1c depends on 11.1's live-weather loader check and must pass it.
- 11.1d is written against the guide as it stands after 11.1c.
- 11.1b and 11.1c both affect the committed play-through reports: a source change from 11.1b changes `engineHash` and forces both existing seasons' reports (and the new season's, if present) to be regenerated.
- The epic builds on Epic 6 (generator and Rush Week) and Epic 5 (reload, full coverage gate). It runs as its own attended run, and opens after Epic 9.
