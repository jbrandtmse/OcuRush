# Epic 11 Context: A second season (if time allows)

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Give a returning player a second, shorter season with a different week's trouble. It is built by the same seeded generator on the same kit and chosen at install or by reload, so they can play again and see other choices hold up. It proves that a season is pure content (AD-4). First, a small page fix from the Epic 9 retrospective closes a double-press hole: an action the server accepted must stay busy until the game really answers. The season is a stretch. It must be done and green by December 19, or it waits until after the contest. No partial season ships. The epic runs on its own, on the owner's attended launch.

## Stories

- Story 11.0: Epic 9 Deferred Cleanup (an accepted action stays busy through a refused read, DW-286)
- Story 11.1: A second season

## Requirements & Constraints

- **Busy control (11.0):** after the server accepts a seated page's action (for example New game), a refused `GET /state` read (429 or any error) keeps the control busy. Only an `ok` or `nogame` read releases it. A Playwright `phases.spec.js` case proves it in this order: accepted action, then a 429 read and the control is still busy, then a good read releases it.
- **Second season (11.1):** the season is its own folder with its own design and scenes. `ActivateSeason` or `ReloadSeason` selects it. Its day 0 equals the supplied data. It plays start to finish, with a passing play-through report committed beside it. The installer's profile or the README says how to choose it.
- **Deferred items carried by 11.1:**
  - The season writer's guide in `docs/content-guide.md`. Every claim in it must be true of the code.
  - The dashboard's expiring figure and title read the good-stock rule from `Lots`, or a test ties them to `Lots.Good`.
  - A loader check, or a guide rule, for live weather. A season that can play live needs a day-only humidity scene on every day.
  - A measurement of the advance's call time on a CPU-capped stack. Cut OcuRush's own share only if it is measurable. Change no limit, pool, poll or queue.
- **Timing (AD-17), unchanged:**

  | Measure | Target | Gate fails past |
  | --- | --- | --- |
  | Advance until every scene is ready | 2 s | 4 s |
  | Click to outcome shown | 0.5 s | 1 s |
  | Reset | 1 s | (not stated) |
  | `ActivateSeason` | 30 s | (not stated) |

  The gate fails any measure past twice its target. No limit is raised.
- **Determinism:** the same season, seed and choices give the same days. Gating tests use recorded weather.
- **Public text:** the season's text is original, plain US English and names no real company or person. Narrative text holds no ASCII digit unless the field is marked `"literal": true`. Figures come from slots.
- **Gates:** every gating suite runs on throwaway `ocr-<story-key>-<purpose>` stacks through `ci/gate.sh`, never on the dev slot as evidence.

## Technical Decisions

- **A season is content (AD-4):**
  - The folder is `content/<season-id>/`. `season.json` holds:
    - the days (date, label), whose number is the season's length
    - the generator design: seed, designed late trucks, shortages, lots crossing the 21-day line, and the recorded weather sample per day
    - the game rules: fees, rates, score `start`, `maxScenesPerDay`, and every KPI threshold, such as the humidity peak
  - `scenes/` holds the scenes, and `season.json` lists their order.
  - No class holds a day count, date or season fact.
  - AD-4 names two shipped seasons today (`fixture-3day`, `rush-week`). The new folder is a third.
- **Generator:** `OcuRush.Season.Generator` (Embedded Python, standard library only) reads the design from the loader's accepted copy, never from a file, plus the kit CSVs.
  - It keeps every kit row as it stands on the snapshot date and designs only what lies after it.
  - The same kit, design and seed give byte-identical files.
  - Generated ids carry the season's own code prefix (`RW-` is Rush Week's). The generator refuses a prefix that any kit uid starts with.
  - Generated files stay in the container and are never committed.
  - A designed change that moves a snapshot-date figure is a listed exception in the design and in the README.
- **Loader (AD-6):** `OcuRush.Content.Loader` is the only reader of content files. The vocabularies are closed: event kinds `supplier`, `expiry`, `humidity`, plus trigger conditions, effect verbs, slots and art ids.
  - A scene has two or three options.
  - No day can exceed `maxScenesPerDay`.
  - A new verb, slot, condition or event kind is an engine story, not content.
- **Activation and reload:** `ActivateSeason(id)` is the one activation path: load, generate, load the dataset, check counts, KPI definitions from the rules, sync cubes, snapshot. `ReloadSeason(id)` (or `ci/content-reload.sh <container> <id>`) reloads without a reinstall.
- **Play-through gate (AD-7):** it plays only the active season, in recorded weather, taking every reachable scene and option.
  - It writes `content/<season>/playthrough.json` with the folder hash, `inputsHash` (art ids and named weather samples) and `engineHash` (`src/OcuRush` without `Test`).
  - `ci/gate.sh` fails on any hash drift.
  - A change under `src/OcuRush` (the loader check, BI, a speed cut) changes `engineHash`. Every season's report must then be regenerated.
- **Scene choice (AD-16):** a scene's trigger is `on: {kind, when}`, and the first match in declared order wins. Like events are grouped. An event with no matching scene is a loader error, or a play-through error where it cannot be found statically.
- **Pool sizing (AD-15):** the production pools are `2 × maxScenesPerDay`, at least 3. Rush Week sets 6 for machine-pace pool size only. The new season's value sizes the pools in the same way.
- **One clock (AD-19):** `Clock.Today()` is the only "today". Weather writes go only through `OcuRush Weather` (AD-14). The humidity threshold comes from the season's rules.
- **Page (AD-9):** the page renders server state only and holds no game rule. `GET /state` phases are `queue`, `dayStart`, `scenes`, `outcome`, `seasonEnd` and `resetting`. Errors use the shape `{"error":{"code","message"}}`. The seated page polls at most every 250 ms.

## UX & Interaction Patterns

- Busy and released states follow the server's answer, never a local guess.
- Motion goes through the one module that honors `prefers-reduced-motion`.
- The game stays playable by keyboard and as text.
- New art ids must be in `content/art-ids.json` and `web/art/catalog.json`. Undrawn art shows its alt text in a framed placeholder.

## Cross-Story Dependencies

- **Order:** 11.0 runs first, as the X.0 pass ahead of the season. It is page-only and does not depend on 11.1.
- **Before Epic 11:** it opens after Epic 9 and depends on Epic 6's generator and the Rush Week patterns.
- **Report regeneration:** 11.1's engine or BI changes force regenerated play-through reports for `fixture-3day`, `rush-week` and the new season.
- **Install path:** choosing the season at install touches the installer's profile or the README (AD-15, AD-18). Profiles differ only in `Config`.
