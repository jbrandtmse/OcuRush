# Epic 6 Context: Rush Week

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Make the entry's real season exist. The seeded generator designs a Monday-to-Friday week (December 14 to 18, 2026) on top of the unchanged supplied kit data, so that late trucks, expiring stock and damp weather all bite while day 0 (Friday, December 11, 2026) still equals the kit exactly. A complete first draft of the five days' scenes and the season result then plays start to finish and passes the play-through gate. This matters because the supplied data alone does not make the three problems hurt. The generated dataset also counts as the entry's own dataset, and the draft guarantees a complete entry even if the owner's content-rewriting sessions run short.

## Stories

- Story 6.1: The generator designs the week
- Story 6.2: A first draft of Rush Week, the whole week and the result

## Requirements & Constraints

- **Day 0 equals the supplied data.** The generator keeps every kit row as it stands on the snapshot date and adds only what lies after it: arrivals, slips, orders, forecasts and weather during the week. At day 0, every figure the four tasks report must match reference figures computed independently from the kit (122,783 units in 120 lots; 8 expired lots with 5,091 units; 54 lots with 64,569 units, 52.6%, expiring within 21 days; each supplier's on-time share; the next-expiring lot per item). A designed change that moves a snapshot-date figure must be listed as an exception in the design, and the day-0 test fails if it is not listed.
- **The design must make every problem bite on every day:** firm demand for two or three key parts above stock on set days; two to four late trucks a day, named in the design and carrying the short parts from suppliers expected to stay under the slip threshold, with the content gate checking that each day really produces two to four slips; purchase orders to act on; lots crossing the 21-day line each day, each part keeping a good lot that day (the gate fails otherwise); a recorded weather sample per day.
- **Determinism:** the same kit commit, design and seed give byte-identical files, and a changed design field changes them. `ActivateSeason` takes at most 30 s.
- `docs/season-dataset.md` explains in plain words what the season adds and how to reproduce it. The README draws on it later.
- The `local` and `demo` install profiles switch from `fixture-3day` to `rush-week`.
- **Content:** scenes for days 1 to 5 cover all three problems. Each scene has two or three real choices whose effects use existing engine verbs and whose consequences land on later days. Every figure comes from a slot. The season ends on a result screen scored by the season's rules, and a person can play the whole season in about ten minutes. The text is original plain US English and names no real company or person. A lot is never named by its raw UUID: use its expiry date or a short label, or leave it out. Every scene names an art id from the art catalog. This is a first draft, but the files carry no draft marker.
- **Cuttable:** a three-day copy of the season loads and plays, which shows that cutting days 4 and 5 is a content edit only.
- **Timing on the busiest day:** the advance makes every scene ready within 2 s, and each choice is `applied` within 0.5 s, including a game's first click (warm the choice path at `ActivateSeason` and at new game). Find out whether the choice job's ~5.5 s hold is waiting or work, and shorten it if it is waiting, rather than only widening the pool. If the product's 1 s issue-analysis poll blocks the 2 s advance, measure the fix and bring it to the Planner as a veto item before changing the installer or the queuing. The targets stay.
- **Gate hardening:** the play-through refuses, naming the season, when the active season's stored copy did not come from the folder it hashes. `ci/content-gate.sh` gives up the seat when it ends, pass or fail, and stops if `POST /seat` does not grant a seat. The reset timing leaves out the reset's analysis-settle wait, and a test pins that. The content guide says how a new season gets its first `playthrough.json`, and that the first matching scene of a kind wins.

## Technical Decisions

- **A season is content.** `content/rush-week/season.json` holds the days (date and label), the generator design (seed, shortages, `design.lateTrucks`, lots crossing the 21-day line, the weather sample per day) and the game rules (fees, rates, `rules.score.start`, `rules.slip.threshold`/`days`, `maxScenesPerDay`, KPI thresholds such as the humidity peak). `scenes/` holds the scenes. No class holds a day count, a date or a season fact.
- **The generator** is `OcuRush.Season.Generator`: Embedded Python, standard library only, no clock and no unseeded randomness. It reads the design from the loader's accepted copy, never from a file. It writes the kit's file names and headers, prefixes generated ids with `RW-`, refuses a prefix that a kit uid starts with, and writes only inside the container. The kit CSVs and the generated data are never committed.
- **Activation:** `ActivateSeason` loads only the generated rows onto the installed kit (the product's loader is insert-only, and a duplicate uid is rejected), then checks counts, creates the KPIs from the rules, syncs the cubes and takes the reset snapshot. The kit check counts only kit rows. `ReloadSeason` / `ci/content-reload.sh` apply content changes without a reinstall.
- **The world step** owns slips, arrivals, packing (good lots: expiry after game date + 21 days, earliest expiry first) and late orders. The first advance covers Saturday through Monday. A named truck slips only when its supplier's on-time KPI is under the threshold, and at most once.
- **Scene selection:** the first matching `on: {kind, when}` trigger wins, in `season.json`'s scene order. No day may produce more than `maxScenesPerDay` scenes, and like events are grouped. Narrative text holds no ASCII digit unless the field is marked `"literal": true`.
- **The play-through** (`OcuRush.Engine.PlayThrough`) plays in recorded weather mode and writes `content/rush-week/playthrough.json` with the season, inputs and engine hashes. That file is committed, and `ci/gate.sh` fails on any hash mismatch.
- **Score** = `rules.score.start` + the sum of the ledger amounts, read through the `OcuRushLedger` KPI.
- `OcuRush Scene` and `OcuRush Choice` pools are `2 × maxScenesPerDay`, at least 3.
- Gating tests run on throwaway `ocr-*` stacks, never on the dev slot.

## Cross-Story Dependencies

- Story 6.2's scenes depend on Story 6.1's design and dataset: scene triggers, slots and consequences assume the designed shortages, slips and expiry crossings.
- Depends on Epic 3 (detectors, effect verbs, score, the three task KPIs and the lots API) and Epic 5 (reload, full play-through coverage, hard content gate). A new verb, slot, condition or event kind is an engine change, not content.
- Epic 7's dashboard and board figures, Epic 8's README (which draws on `docs/season-dataset.md`) and the demo profile rely on Rush Week being the active season. Epic 9 reuses the same generator for a second season.
