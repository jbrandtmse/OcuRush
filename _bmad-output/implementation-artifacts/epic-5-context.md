# Epic 5 Context: Content sessions toolkit

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

The owner writes the season's scenes and design in live sessions with the game running. This epic gives those sessions their tooling: one command reloads an edited season into a running instance without a reinstall, and a play-through that covers every reachable scene and choice runs before the change is saved, so content can never break the engine or the build. It opens by closing the Epic 4 retrospective's fix-now items (seat and queue robustness when a reset fails or an answer is lost, and the shared page-test helpers), so the content work starts on a stable seat. Epic 6 (Rush Week) depends on this toolkit to write its five-day season.

## Stories

- Story 5.0: Epic 4 deferred cleanup
- Story 5.1: Reload a season into a running instance
- Story 5.2: Full coverage and a hard gate

## Requirements & Constraints

- Season content is data files with one schema and one loader that checks them. On errors the loader reports each one with its file and JSON path, and nothing changes.
- One command reloads a content change into a running instance, without a reinstall. If only scenes or rules changed, the new copy is loaded and the game reset. If the design changed, the dataset is regenerated and reloaded (at most 30 s). Either way the play-through then runs and its report is printed.
- A reload over a played game resets before it takes the new snapshot, so Take and Reset do not refuse each other. The installer's new game and snapshot run their resets under the turn lock. A reload after an upgrade that changed the reset registry must not keep trucks a game landed as `Delivered` in the new snapshot: either reset with the current registry before retaking it, or refuse the reload. Pin this with a test.
- `docs/content-guide.md` explains, in plain words, the season and scene files, the vocabularies (verbs, slots, conditions, art ids), the digit rule and `literal`, and the reload command.
- Play-through coverage: on a season whose scenes depend on earlier choices, it searches paths until every reachable (scene, option) pair is covered, and reports each unreachable scene with the reason. A five-day season finishes within 5 minutes on a warm instance.
- Hard gate: a change under `content/<season>/` without a matching passing `playthrough.json` fails `ci/gate.sh`, and the failure names the season. The report lists literal text fields and the slowest steps against the timing targets.
- Timing targets on a warm instance (unchanged): advance to every scene ready at most 2 s, click to outcome at most 0.5 s, reset at most 1 s, season activation at most 30 s. The gate fails past twice the target. The reset settle path must log a settle wait that runs out, and a test must open the late-analysis window (the second analysis deletion). The story proposes wording for the timing targets that names the settle ceiling.
- Seat rules' numbers are unchanged: queue cap 20, `503` past it, idle 3 min with someone waiting or 30 min alone, 120 s queue-place expiry. A reset failed during a handover needs a bounded backoff (for example a stamp in `^OcuRush.Seat`), so that later gated requests and queued polls do not each re-run it or write a new failure row. Queued visitors still see an honest view. A failed `POST /seat` leaves no place stored. The season-end `pagehide` leave also clears the stored token, and a reload after it is tested.
- Flaky test DW-177 (`Production:TestADriftedItemIsReconciled`): find its cause or wait on a product readiness signal, never a sleep. An unchanged rerun that passes is not a fix.
- Every finding is fixed with a test that pins it, or closed with evidence.
- A non-test change under `src/OcuRush/` makes the committed play-through report stale (its engine hash). Regenerate the report and pass the content gate in the same story. A unit class stays within its 140 s budget.
- Public text: US English, plain words, repo-relative paths only.

## Technical Decisions

- **One loader, closed vocabularies:** `OcuRush.Content.*` classes extend `%JSON.Adaptor` and refuse unknown fields. `OcuRush.Content.Loader` is the only reader of content files and walks them itself so that it can collect every error. The vocabularies live in `OcuRush.Content.Vocabulary`, and art ids in `content/art-ids.json`. A new verb, slot, condition or event kind is an engine story, never a content change.
- **Season activation:** `OcuRush.Install.Installer.ActivateSeason(id)` is the only way to make a season active. It loads and checks the content, generates the dataset (deterministic and seeded, never committed), loads only the generated rows with the product's loader, defines the KPIs from the rules, syncs the cubes and takes the snapshot that resets return to. Today it refuses to replace a loaded season's rows and names `ReloadSeason` as the way to do that.
- **Reload:** `OcuRush.Install.Installer.ReloadSeason(id)`, wrapped by `ci/content-reload.sh <container> <seasonId>`, runs the loader, then `ActivateSeason` if the design changed, then a reset, then the play-through. The instance is named explicitly. The content-session instance belongs to the planner, and no build stage touches it.
- **Play-through:** `OcuRush.Engine.PlayThrough` refuses unless its season is active and the dataset matches the snapshot. It plays the real product pipeline at machine speed with recorded weather. Reachability uses the same trigger evaluation as the day step, a single engine method shared by both. It reports unreachable scenes, unfilled slots, effect errors, scenes that never reached `workflow`, decisions that never reached `applied`, literal fields, the timings, and a reset that misses the fingerprint. It writes `content/<season>/playthrough.json` with the season folder's SHA-256 (report excluded) and `engineHash` (the `src/OcuRush` source without `Test`).
- **Day scenes:** the day step picks each event's scene by its `on: {kind, when}` trigger, taking the first match in `season.json`'s declared order. At most `maxScenesPerDay` scenes run a day, and like events are grouped. An event with no matching scene is a loader error when it can be found statically, and otherwise a play-through error.
- **Reset and locks:** a reset deletes the game's issues, analyses, tasks and `OCR-` rows, restores the registry's columns from the snapshot and syncs the cubes. The turn lock is always taken before the world lock (10 s timeout), never under it, and no holder of the world lock waits on the production or on REST.
- **Determinism:** `OcuRush.Engine.Clock.Today()` is the only "today" in business logic. Same season, seed and choices give the same days.
- **Throwaway stacks:** gating suites run on `ocr-<story-key>-<purpose>` stacks through the `ci/` scripts, at most two at once. The dev slot is for loading and trying, never gate evidence.
- **Page tests:** Playwright in `tests/e2e`. Story 5.0 creates one shared "advance until not busy" helper and shared `open`/`sleep`/`clone` in `tests/e2e/support.js`, and moves the seat tests from `phases.spec.js` into their own spec with no test lost.

## Cross-Story Dependencies

- 5.0 also corrects `Engine/Seat.cls`'s doc to say when the seat state is cleared and which clock it reads. It proposes wording for the seat rules that names the 120 s queue-place expiry and what counts as activity, for the lead's ruling. It reconciles `epics.md`'s Story 3.3 and 3.4b timing lines with the as-built values. A maximum seat time and restart clearing belong to Story 8.2, not this epic.
- 5.1 builds on Epic 2's loader and play-through and on `ActivateSeason`, the snapshot and the reset from Epics 2 to 4. Story 5.2's coverage search and gate run over the reload path that 5.1 builds.
- `content/rush-week/` is empty. Only `fixture-3day` has scenes and a committed report, so no shipped season yet has five days with scenes that depend on earlier choices for 5.2 to test on. Epic 6 writes Rush Week with this toolkit and opens after this epic.
