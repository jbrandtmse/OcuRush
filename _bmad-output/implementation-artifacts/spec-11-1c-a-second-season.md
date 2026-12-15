---
title: 'Story 11.1c: A second season'
type: 'feature'
created: '2026-12-14'
status: 'done'
baseline_revision: 'eb67500ce988066a2ddbf9440201359c13e3a161'
baseline_commit: 'eb67500ce988066a2ddbf9440201359c13e3a161'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/docs/content-guide.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** OcuRush ships one playable season, Rush Week, so a returning player meets the same week's trouble again. Story 11.1 added the loader check that a second season needs. The season itself, its report, its tests and the README's way to choose it do not exist yet (Story 11.1, D1: the split).

**Approach:** Add `content/gingerbread-week/`, a four-day season built with the same generator, loader and `ActivateSeason`/`ReloadSeason` path. Change nothing under `src/OcuRush` outside `Test/`, so `engineHash` and the other two reports stand. Its trouble is different from Rush Week's: Cocoa Ridge's trucks run late, gingerbread house kit parts run short, and damp air comes on the first day and the last. It adds no lot, so day 0 equals the kit with no exceptions. Pin it with a content test and an instance test that extend Rush Week's, commit its passing play-through report, and add a README passage that says what it adds and how to choose it.

## Boundaries & Constraints

**Always:**
- The season, as designed (D2): id `gingerbread-week`, title "Gingerbread Week", prefix `GW`, `dayZero` `2026-12-11`. Four days: `2026-12-14` "Monday" to `2026-12-17` "Thursday".
- Design: `seed` 1217. One designed truck, `GW-SS-001`: `SUP-0003`, `CAR002`, `LOC-WARE-001`, eta `2026-12-17`, `PART005`, 400. Two firm orders of `PROD004` at `LOC-WARE-001`, `days` 1: `2026-12-16` and `2026-12-17`, 600 each to start with. No `lots` and no `exceptions`.
- `lateTrucks`, in this order: `822ba292-11dc-4e01-a12c-ea9845c23082`, `99571a54-2447-4517-bc51-04cd31d803c3` (due Tuesday), `134ab82d-db77-45ec-9a0f-82aed5a5c664` (Wednesday), `GW-SS-001` (Thursday). All four are `SUP-0003`'s.
- `slipsPerDayMin` 0, `slipsPerDayMax` 2. Weather: Monday and Thursday use `nws-2026-12-07` (peak 93, damp); Tuesday and Wednesday use `nws-2026-12-08` (peak 82, dry).
- `rules`: `maxScenesPerDay` 6 (D4); `slip` `{threshold 89, days 2}`; `humidity` `{threshold 88, items ["PART005","PART006"]}`; `score.start` 100000.
- Recorded week: Monday raises expiry and damp air. Tuesday and Wednesday raise a late truck and expiry. Thursday raises a late truck and damp air. No day raises all three kinds.
- Live-weather coverage: every day has exactly one humidity scene with only day conditions (11.1's check).
- The firm-order quantities and `GW-SS-001`'s quantity may be tuned, and only those, until matrix row 3 holds. If `SUP-0003` is not under 89 on a named truck's day, `slip.threshold` may go to 90. Record each change in this spec, in the README passage and in the tests.
- Scenes reuse Rush Week's patterns, closed vocabularies and the art ids `late-truck-bay`, `short-dated-shelf` and `damp-dock-door`. No new art and no new weather sample, so `ASSETS.md` does not change (R5, R6). The ten scenes, in season order:
  - `supplier-tuesday` (≤2), `supplier-wednesday-rushed-again` (3..3 + `option-chosen` of Tuesday's rush option), `supplier-wednesday` (3..3), `supplier-thursday` (≥4);
  - `expiry-monday` (≤1), `expiry-tuesday` (2..2), `expiry-wednesday` (3..3);
  - `humidity-monday` (≤1, with a `dry-lot` `after` 1 option), `humidity-thursday-dried` (≥4 + `option-chosen` of that dry option), `humidity-later` (≥2).
  - Gated scenes come before their kind's catch-all. At least one later effect, and 2 or 3 options per scene.
- All text is original, plain US English and holiday-themed. It names no real company or person and has no ASCII digit outside `{slots}`. No `"literal": true`. No text uses `{lot}` or `{nextLot}`.
- The README passage and `repo.test.sh`'s existing checks: all nine `##` headings stay, every existing sentence stays, and every existing check and break case stays green (R4).
- Gate runs use throwaway `ocr-11-1c-*` stacks (AD-12), at most two at once. Slot A (`ocurush-slot-a`, namespace `SC`) is for loading and compiling only. Code is ASCII, and comments state the contract only (Rule 14).

**Never:**
- No change under `src/OcuRush` outside `Test/`. No new kind, slot, verb, condition, season field or schema property. No class that holds a season fact, and no second activation path (AD-4, AD-6, AD-16; R1).
- No change to `Installer.SEASONS`, the demo profile, `content/rush-week/`, `content/fixture-3day/`, `content/weather/`, `content/art-ids.json` or `web/art/` (R4).
- No change to a timing limit, pool formula, poll or queue (AD-15, AD-17). No live weather fetch in any gate (AD-19). No new `##` README heading.
- No partial season. The folder lands only with its passing report, done and green by December 19, 2026 (R8).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| 1 Activation | Test stack (fixture active); `ActivateSeason("gingerbread-week","",1)` | Takes at most 30 s. The record reads `gingerbread-week\|GW`. Generated: `DemandPlan=2;PurchaseOrder=1;PurchaseOrderLine=1;SupplyShipment=1;SupplyShipmentLine=1;`, uids `GW-DP-001,GW-DP-002`, `GW-PO-001`, `GW-SS-001` and so on. The kit's counts equal the manifest. `GW-SS-001` is `SUP-0003` to `LOC-WARE-001`, shipped, due on `2026-12-17` | The fixture is restored whatever the outcome |
| 2 Day 0 equals the kit | Same, at day 0 | `Listed` is `[]`. `Unlisted(reference, figures, [])` is `""`. `122783\|120\|52.6`, `54\|64569\|8\|5091`, 16 items. The next lots and on-time shares equal the kit's reference | A moved figure is named |
| 3 The week bites | One game in process, no choices, recorded weather | Slips by uid: day 1 none; day 2 `822ba292…` and `99571a54…`; day 3 `134ab82d…`; day 4 `GW-SS-001`. Each supplier is under the threshold. Kinds: day 1 expiry and humidity; days 2 and 3 supplier and expiry; day 4 supplier and humidity. The humidity peak is at least the threshold on days 1 and 4 and under it on days 2 and 3. Each crossing part has a good lot. Over the four days at least two parts fall short, one of them `PART001` or `PART005` (Rush Week never runs either short) | The failing day is named |
| 4 Content pins | Loader on the installed folder | It loads with no fault. 4 days. Each day has exactly one catch-all per allowed kind, and the allowed kinds are `WeekKinds` plus what the rules can raise. Each catch-all serves only one day of its kind's part of the week. Every scene is reachable. No `{lot}`/`{nextLot}`. Choices differ. At least one later effect and two `option-chosen` gates. Reading time 5 to 11 minutes | No error expected |
| 5 Id and prefix are the season's own | Every other `content/*/season.json` | The id and `idPrefix` differ from each other season's (`rush-week`/`RW`, `fixture-3day`/`FX`) | Name the clash |
| 6 Play-through report | `local` stack, `OCR_STACK_CPUS=2`, the season reloaded and then gated | `result` pass, `stopped` covered, `unreachable` `[]`, `faults` `[]`, every option taken, every later effect applied, each timing within its limit. `bash ci/gate.sh content` passes all three seasons | A failure is recorded with its numbers. Nothing is raised |
| 7 Choosing it (Integration) | A running `local` stack; the README's reload command with `gingerbread-week`, then with `rush-week` | Exit 0 both times. Unauthenticated `GET /ocurush/api/state` then answers `game.season` `gingerbread-week`, day 0, `2026-12-11`, and after the second command `rush-week` | Exit 1 is recorded with the script's lines |
| 8 Defaults unchanged | `Installer.SEASONS`; `Test.Installer` | `local:rush-week,demo:rush-week,test:fixture-3day` | No error expected |

</intent-contract>

## Code Map

- `content/rush-week/season.json`, `content/rush-week/scenes/*.json` -- the model: field shapes, option and verb patterns, `option-chosen` gates and the `overnight` text of later effects. Read-only.
- `docs/content-guide.md:441-452` (the loader's checks, including 11.1's check 10), `:87-96,136-137,163,220,325-327,385,415-434` (ids, exceptions, scene limit, three kinds, order, gates, later effects, digits), `:500-524` (gate procedure: build the stack from the folder, `ci/content-reload.sh`, then `ci/content-gate.sh`). Read-only.
- `src/OcuRush/Content/Vocabulary.cls:66-101` -- kinds, conditions, verbs and their parameters, slots per kind, moods.
- `src/OcuRush/Season/Generator.cls:115-118` -- refuses a prefix that, followed by `-`, starts any kit uid. `GW-` starts none. `:143-215` -- the rows written for trucks and forecasts.
- `src/OcuRush/Engine/World.cls:13-25,289-310` -- a named truck that is due slips when its supplier's task-1 share is under `rules.slip.threshold`. It never slips twice, and it moves `slip.days` days. `src/OcuRush/Engine/Expiry.cls` -- crossing; `src/OcuRush/Engine/Humidity.cls:38-54` -- the damp test and how the item is picked.
- `src/OcuRush/Engine/PlayThrough.cls:696-765` -- `SlipFault` (the count is the day's supplier-scene trucks, 0 for none), `ThreeKindFault`, `GoodLotFaults`. `:254-330` -- the search. `:78,81` -- 20 games and 300 s.
- `src/OcuRush/Install/Installer.cls:22` -- `SEASONS` (stays). `:674` -- `ActivateSeason(id, contentDir, replace)`. `:924` -- `ReloadSeason`. `:777,906` -- pools resized from `maxScenesPerDay`.
- `src/OcuRush/Test/RushWeekContent.cls:11-22` -- parameters. `:67-70` -- `WeekKinds`. `:102-150` -- `TestEachDayHasItsScenes`; its "five days" is hard-coded at `:109`. `:156,184,218` -- the other three tests.
- `src/OcuRush/Test/RushWeek.cls:27-47` -- activation in replace mode, then `RestoreFixture`. `:51-72` -- `Text` and `Uids`; `Uids` hard-codes `RW-`. `:106-120` -- the day-0 test. `:144-195` -- `TestTheWeekBites`. `:200-209` -- the pool test.
- `src/OcuRush/Test/SeasonActivation.cls:354-415` -- `DayZeroFigures`, `ReferenceFigures`, `Unlisted`, `Listed`. `src/OcuRush/Test/SeasonReload.cls` `PoolOf`.
- `README.md:85-93` -- the Rush Week section, where the passage goes as a `###` subsection after `:93`. `tests/ci/repo.test.sh:213-231` -- `section` and the nine headings. `:356-387` -- `number_word` and `readme_rushweek` (the pattern to extend). `:476-547` -- its checks and break cases, which must stay as they are. `tests/ci/lib.sh:46-56` -- `dry_damp_days`.
- `ci/content-reload.sh` (needs bash, docker, tar and jq; refuses while a player holds the seat), `ci/content-gate.sh`, `ci/stack.sh`, `ci/unit-test.sh`, `ci/gate.sh:59-118` (loops over every `content/*/season.json`), `tests/e2e/art.spec.js:332-357` (loops over every scene's art).
- Kit facts used (checked against the pinned kit, whose SHA-256s match `KitManifest`): `SUP-0003` is 247/276 = 89.5 at day 0. Its trucks due Dec 12-13 land late on day 1, so it is under 89 from day 2 (the fixture measured 87-88). Its in-transit trucks due Dec 15 are `822ba292…` (`PART001` 250) and `99571a54…` (`PART004` 460), and Dec 16 `134ab82d…` (`PART005` 420). None is due Dec 17. `PROD004` (Gingerbread House Kit Basket) is `PART005`, `PART004`, `PART001` and `PART016`. Kit lots cross the 21-day line Monday (`PART002`, `PART004`, `PART010`), Tuesday (`PART012`) and Wednesday (`PART011`), and none on Thursday. `PART005` and `PART006` hold good lots all week. `PART005` has kit purchase-order lines.

## Tasks & Acceptance

**Execution:**
- `content/gingerbread-week/season.json` -- create it as Boundaries give it, scenes listed in season order -- the season (AD-4).
- `content/gingerbread-week/scenes/<id>.json` (10 files) -- write the ten scenes listed in Boundaries. Use Rush Week's option and verb patterns and new holiday text: Cocoa Ridge's late trucks, gingerbread house kit parts running short, gingerbread and shortbread going soft in damp air -- the content.
- `src/OcuRush/Test/RushWeekContent.cls` -- add `Parameter DAYS = 5`, use it in the day-count assertion, and make the class doc say "the season's days" -- so that a subclass can pin another season (Rule 2).
- `src/OcuRush/Test/GingerbreadWeekContent.cls` (new) -- `Extends OcuRush.Test.RushWeekContent`. Set `SEASON` = `gingerbread-week`, `DAYS` = 4, `LEASTMINUTES` = 5, `MOSTMINUTES` = 11. Override `WeekKinds`: day 1 `expiry,humidity`, days 2 and 3 `expiry,supplier`, day 4 `humidity,supplier`. Add `TestTheIdAndPrefixAreTheSeasonsOwn` (matrix row 5: load every other `content/*/season.json` with the loader) -- row 4 inherits the four tests.
- `src/OcuRush/Test/RushWeek.cls` -- `Uids(table, prefix As %String = "RW-")`, behavior unchanged -- reuse.
- `src/OcuRush/Test/GingerbreadWeek.cls` (new) -- `Extends OcuRush.Test.GameCase`, `ACTIVE` = `gingerbread-week`. Its activation hooks follow `RushWeek:27-47` (D6). Tests for matrix rows 1, 2 and 3, and the pool test (`PoolOf` at least 2 × days). Reuse `RushWeek.Text`/`Uids`, `SeasonActivation`'s day-0 helpers and `AdvanceDouble`.
- Tuning -- if row 3 fails on the starting quantities, change only the quantities (or the threshold) that Boundaries allow, and record the final values -- design within the ACs.
- `README.md` -- add `### Gingerbread Week, a second season` at the end of the Rush Week section. In plain words: four game days, Monday, December 14 to Thursday, December 17, 2026, from the same supplied data as of Friday, December 11. The rows the generator adds with the prefix `GW`. That it adds no lot, so every day-0 figure is the kit's. Its trouble: which supplier's trucks are late, which parts run short, which days are damp. That the install plays Rush Week. How to choose it: with the container running and no player holding the seat, a fenced line `bash ci/content-reload.sh "$(docker compose ps -q iris)" gingerbread-week`, what the script needs (bash, docker, tar, jq), about how long it takes, and that `rush-week` in its place goes back. Avoid the exact phrases `readme_rushweek` looks for -- R4, AD-4 (the README says what a season adds).
- `tests/ci/repo.test.sh` -- add `readme_second_season <README> <season.json>`, built from `section`, `number_word` and `dry_damp_days` (Rule 2). It checks the subsection's title, day count, first and last day, prefix, rows added, damp days, and the reload line carrying the season's id. Add break cases: a README whose command names another id, and a season of three days, each failing and naming the part -- pin the "names how to choose it" AC.
- `content/gingerbread-week/playthrough.json` -- produce it with the content gate (Verification) after the last content change, and commit it with the folder -- AD-7, R8.

**Acceptance Criteria:**
- Given the final tree, when `ActivateSeason` or `ReloadSeason` selects `gingerbread-week`, then the generator builds its dataset from the same kit with day 0 equal to the supplied data (rows 1 and 2), and the season plays start to finish with a passing, committed play-through report (row 6).
- Given the README, when a judge reads the Rush Week section, then it says what Gingerbread Week adds and names the verified command that chooses it (row 7). `tests/ci/repo.test.sh` passes with its new check, and with every existing check and break case as before.
- Given the folder, when the content tests run, then it has fewer than five days, day 0 `2026-12-11`, its own id and prefix, a slip range, and live-weather coverage on every day (rows 4 and 5). Its trouble differs from Rush Week's as row 3 pins.
- Given the default install, when it runs, then the active season is still `rush-week` (row 8), and no `src/OcuRush` file outside `Test/` changed (`git diff --stat`), so the other two reports still pass `ci/gate.sh content`.

### Review Findings

Code review, 2026-12-15. Full tier: the spec armed the acceptance auditor, and blind-hunter, edge-case-hunter, verification-gap and acceptance-auditor all ran, with no model override. 38 raw rows became 15 entries (0 high, 3 medium, 12 low): 11 patched, 4 deferred to the ledger, and the rest rejected below. Each entry gives its fix-risk.

- [x] [Review][Patch] (medium) The README said each day raises two of the three kinds without saying that holds only in recorded weather. A judge's `local` install stores live weather (`Installer.StepWeather`), where a damp Tuesday raises all three: the DW-226 root cause again [README.md:101]. Fix-risk low, one sentence. It now says "In that weather each day raises two of the three kinds of scene. In live weather a damp forecast can bring damp air on any day." `readme_second_season` pins it ("the live-weather caveat"), with a break case.
- [x] [Review][Patch] (medium) `ci/unit-test.sh` declared only the `Test*` methods a file writes out. So the four tests `GingerbreadWeekContent` inherits hid a class of up to four tests that could not start, `GingerbreadWeek` exactly: "6 passed, 0 failed, 6 declared", exit 0. This is the unit total on the spec's `Shared surfaces:` line, left in its old shape [ci/unit-test.sh:68]. Fix-risk med (shared runner), covered by its stub suite. The count now adds what a class inherits from a class of `src/OcuRush/Test`. `tests/ci/unit-test.test.sh` gains that case and counts inheritance in the whole-suite case: 14 passed.
- [x] [Review][Patch] (medium) The "id differs" assertion could not fail. The loader requires a season's id to equal its folder's name, and `OtherSeasons` skips the season's own folder [src/OcuRush/Test/GingerbreadWeekContent.cls:58]. Fix-risk low, a deletion. It is removed; the method doc says why ids cannot clash, and the prefix assertion keeps its recorded mutation.
- [x] [Review][Patch] (low) `tNotUnder` could not fail: `World.Slips` keeps a slip only for a share under the threshold and copies that share into the slip [src/OcuRush/Test/GingerbreadWeek.cls:127-133]. Fix-risk low, a deletion. It is removed. The slip uids pin the clause, and the threshold mutation is recorded.
- [x] [Review][Patch] (low) "they run the kit's gingerbread house parts short by Thursday" reads as every part, but two of the basket's four parts run short in the pinned game [README.md:101]. Fix-risk low. It now reads "they can run two of the basket's parts short by Thursday".
- [x] [Review][Patch] (low) "Its trouble is not Rush Week's" overclaimed: the kit's lots cross on the same days in both seasons (D3), and `PART004` runs short in both [README.md:101]. Fix-risk low. It now reads "Its trouble differs from Rush Week's."
- [x] [Review][Patch] (low) `second_season_folder` restated `ci/gate.sh content`: a pass result and every later effect applied. It also restated what a passing report already means: covered, nothing unreachable, no fault, every option taken, and the scene list under the folder's hash. And its comment claimed more than it checked [tests/ci/repo.test.sh:428-452]. Fix-risk low. It now checks only what no other gate checks: no literal marker, and Rush Week's three art ids, named in the comment. The three report break cases went with it: 111 passed, twice.
- [x] [Review][Patch] (low) `readme_second_season`'s header did not list the firm-order size it checks [tests/ci/repo.test.sh:389-391]. Fix-risk low, a comment. It lists the size now, and the live-weather caveat.
- [x] [Review][Patch] (low) `GingerbreadWeekContent`'s class doc did not mention `TestTheCalendarAndTheSceneOrder` [src/OcuRush/Test/GingerbreadWeekContent.cls:1-3]. Fix-risk low, a comment. Now it does.
- [x] [Review][Patch] (low) `RushWeekContent`'s doc named `SEASON`, `DAYS` and `WeekKinds` as what a subclass sets, but Gingerbread Week also sets the reading window [src/OcuRush/Test/RushWeekContent.cls:1]. Fix-risk low, a comment. It also names `LEASTMINUTES` to `MOSTMINUTES` now.
- [x] [Review][Patch] (low) No mutation showed that the `WeekKinds` override or `DAYS` binds. The recorded `expiry-wednesday` line credited them, but the base `WeekKinds(4)` equals the override's day 4 [## Verification]. Fix-risk low. Two mutations were applied to the stack's copy and observed red, their lines are recorded, and the attribution is corrected.
- [x] [Review][Defer] (low) Content guide :92-93 tells a writer to give a day with a crossing lot a dry sample. Gingerbread Week's damp Monday crossing is legal, because no named truck is due that day [docs/content-guide.md:92-93]. Deferred: occurrence on DW-187, owner `11-1d-the-season-writer-s-guide`, because this spec keeps the guide read-only. Fix-risk low.
- [x] [Review][Defer] (low) Ten stakes, recommendation and overnight lines repeat Rush Week's word for word, where the spec asks for new holiday text. The labels and outcomes follow the reused verb patterns, and every situation is new [content/gingerbread-week/scenes/*.json]. Deferred: DW-289 `wontfix-accepted`. Fix-risk med: a content edit re-runs the content gate. The lead holds the text veto (R3).
- [x] [Review][Defer] (low) Rule 2: `GingerbreadWeek` repeats `RushWeek`'s activation hooks, timing parameters and properties, about 30 lines, for the weak reason D6 gives [src/OcuRush/Test/GingerbreadWeek.cls:10-48, src/OcuRush/Test/RushWeek.cls:10-48]. Deferred: DW-290 `wontfix-accepted`, to reopen when a third season copies them. Fix-risk med: it moves code out of a passing class.
- [x] [Review][Defer] (low) Row 7's README command has no automated real-stack test for a season other than `fixture-3day` [tests/contract/reload.spec.js]. Deferred: DW-291 `wontfix-accepted`. Fix-risk med: a new local-profile stack test.

Rejected:
- false: `Peak` reads every period while the engine reads 24. Both committed samples hold exactly 24 periods, so the peaks agree (93 and 82), and the samples cannot change in this story.
- false: a failed `Copy` is dereferenced after its assertion. A raise inside a test method is a failed test, loudly.
- false: the spec's `status: done` and the uncommitted QA edits. The frontmatter is build-auto's state, and the lead commits.
- low: "Only Cocoa Ridge's trucks run late" may overclaim. The README's own wording uses "late truck" for a slip (:91), and the kit's overdue trucks land on day 1 in both seasons.
- low: the passage does not list each day's kinds or the expiring lots. The spec asks for the trucks, parts and damp days.
- low: no IPM way to switch, and no mention of the fresh day-0 game or that a rebuild goes back. The spec fixes the Docker reload line (D8), and the game opens at day 0.
- low: `readme_second_season` reads only the first order's size, does not derive the order days, the late trucks' days or the kinds sentence, and hard-codes the product name. The design is frozen with its report, the kit trucks' days are not in `season.json`, and the check is for this one season.
- low: `readme_rushweek` reads through the `###` subsection. No phrase overlaps today, and R4 freezes that check.
- low: `slip.days`, the order dates, the humidity items, and a pool test that accepts 8. No AC names them; the pool test mirrors `RushWeek`'s, and the timing gate catches a small pool.
- maybe-false, and it would only be low: the Wednesday and Thursday truck choices may never change a shortage, since both trucks carry `PART005`. To settle it, play a game that sells half of `PART005` on Monday and read Wednesday's and Thursday's packing.
- low: QA mutated two committed files and restored them. The hashes still match the report (the auditor recomputed them), so nothing remains in the tree; this is a process note for the lead.
- low: stale or contradictory spec and cycle-log text (D11, D13, the full-suite bullet, the `story_base` lines). Fixing it means editing the spec under review or the cycle log.
- low: the weather is looked up by position. `TestTheCalendarAndTheSceneOrder` pins the samples in day order.
- low: a failed start discards `RestoreFixture`'s status. The next `GameCase` class names the active season when it refuses (`GameCase:44`), the same as `RushWeek`.
- low: an empty `scenes/` folder makes `second_season_folder` pass vacuously. The loader and the content gate refuse that folder first.
- low: `day_phrase` for three days that are not adjacent. The helper predates this story, and this season cannot reach that case.
- low: one mutation per clause. Rule 19 asks for one per AC, and every AC has one.

## Spec Change Log

## Review Triage Log

### 2026-12-15 — Review pass
- verdicts: 29 findings — high 0, medium 2, low 24, false 3, maybe-false 0 (the intent audit's four descriptive rows are counted as low)
- findings:
  - `[low]` `[reject]` Blind: `docs/season-dataset.md` lists Rush Week only — the spec asks for a README passage, not a dataset page; the README subsection says what the season adds, and `season-dataset.test.sh` pins the page to Rush Week.
  - `[medium]` `[patch]` Blind and verification-gap: README figures (firm-order size) not tied to `season.json` — `readme_second_season` now derives "are 1,200 gingerbread house kit baskets each" from the forecasts' `quantity`, with a break case at 1,100 (repo.test.sh 103 passed).
  - `[low]` `[reject]` Blind: `humidity-later` stakes "Soft gingerbread" with a shortbread lot and "again" in live weather — scene wording; the fix changes a scene and so the report's hash for no player-visible harm in the recorded week.
  - `[low]` `[reject]` Blind: `supplier-wednesday-rushed-again` stakes warn of a habit while the fee is lower — the same pattern as Rush Week's rush scenes; wording only.
  - `[low]` `[reject]` Blind and edge: `OtherSeasons` lists any folder but `weather`, and `>= 2` is a magic number — the installed `content/` holds only season folders and `weather`; a stray folder is not reachable.
  - `[low]` `[patch]` Blind and verification-gap: `tUnder` reads backwards and is an engine invariant — renamed `tNotUnder` and the label says what is counted.
  - `[low]` `[reject]` Blind: README parenthesis on the first design and the word "seat" — the spec requires the tuning recorded in the README; "seat" is used the same way in the README's existing sections.
  - `[low]` `[patch]` Blind and verification-gap: the whole suite was not rerun after the `ContentReaders` fix — the full suite was rerun on the final tree in eight batches: 827 declared, 827 passed.
  - `[low]` `[reject]` Edge: truck `lineItems` empty or missing raises INVALID OREF instead of a failed assertion — the designed row has one line, and a raise is a failed test.
  - `[low]` `[reject]` Edge: `Peak` with an absent sample or null humidity — the loader checks every sample id and the samples are committed data.
  - `[low]` `[reject]` Edge: day-count assertion not fatal before indexing `tWant*(tDay)` — the season has four days and the raise still fails the test.
  - `[low]` `[reject]` Edge: a slip with a non-numeric value passes vacuously — slips carry the supplier's task-1 share, always numeric.
  - `[low]` `[reject]` Edge: duplicate of `OtherSeasons` above.
  - `[low]` `[reject]` Edge: README check does not cover a design that gains lots or exceptions — the story adds none; a later season needs its own check.
  - `[medium]` `[patch]` Edge: no assertion on day 0 or the slip range (AC 3) — `TestTheIdAndPrefixAreTheSeasonsOwn` asserts `2026-12-11|0|2`; mutation recorded.
  - `[low]` `[reject]` Edge: README names no short part — the part ids move with the tuning; the README says what the product does and the test pins parts only as a set.
  - `[low]` `[patch]` Verification-gap: the README's second-season figure has no mutation — covered by the 1,100 break case; line recorded.
  - `[low]` `[patch]` Verification-gap: row 3's shortage clause has no mutation line — recorded (quantity 600, red).
  - `[low]` `[patch]` Verification-gap: activation and pool tests have no mutation line — recorded (`eta`, `maxScenesPerDay`; red).
  - `[low]` `[patch]` Verification-gap: `WeekKinds`, `DAYS` and the reading window have no mutation line — recorded (`expiry-wednesday` range; red).
  - `[low]` `[reject]` Verification-gap: row 8 has only human evidence — no code touches `Installer.SEASONS`; `engineHash` and `Test.Installer` guard it.
  - `[false]` `[reject]` Verification-gap other: `tUnder` cannot fail — true as an engine invariant, kept as a guard on the slip rule; renamed with the finding above.
  - `[false]` `[reject]` Verification-gap other: the `tDamp` assertion duplicates the kinds assertion — the recorded-sample `Peak` assertion is the independent pin; the pair costs one line.
  - `[low]` `[patch]` Verification-gap other: no recorded outcome for the (once) commands — the Auto Run Result records them.
  - `[false]` `[reject]` Verification-gap other: `playthrough.json` mode 100755 — both sibling reports are 100755.
  - `[low]` `[reject]` Intent: rows 6 and 7 are exercised by the gate and a manual run, not by a unit test — the matrix names those surfaces (`ci/gate.sh`, the README command on a real stack); verified in the implement pass.
  - `[low]` `[reject]` Intent: row 3 runs in process through `AdvanceDouble` — the matrix says so.
  - `[low]` `[reject]` Intent: rows 4 and 8 rest on inherited tests and on the absence of change — as the spec's Extend note says.
  - `[low]` `[reject]` Intent: the tuning record is outside the diff — it is in the spec (D9).

## Design Notes

**Governing decisions:** AD-4 (a season is content; one activation path; day 0 is the kit; generated ids carry the prefix; the README says what a season adds), AD-6 (one loader, closed vocabularies; `ReloadSeason`/`ci/content-reload.sh`), AD-7 (the committed report; `ci/gate.sh content` over every season), AD-11 (art by id, `ASSETS.md`, NWS samples), AD-12 (throwaway stacks), AD-14 (task 1's KPI decides slips; task 3's humidity), AD-15 (pools are 2 × `maxScenesPerDay`), AD-16 (first match in declared order; one catch-all per day), AD-17 (timing gate unchanged), AD-19 (recorded weather in gates). No AC contradicts an AD's Rule. AD-4's "Two seasons ship" does not stop this story (R1). The lead records the spine update when the story lands: a third shipped season, and the Deferred row "A second season" marked built.

**Lead rulings relied on:** R1 (a new folder through the same path complies with AD-4; the lead updates the spine), R3 (calendar, names and story are designed here, and the text is a veto item), R4 (defaults stay; the README way; no engine change; keep every README sentence and pin), R5 (reuse the two NWS samples), R6 (reuse art ids), R7 (2-CPU `local` stack gate; pools per AD-15), R8 (time box; no partial season), R10 (11.1's live-weather check; a content test like `RushWeekContent`; day 0 tested as for Rush Week), R11 (Epic 6 specs, the guide and `content/rush-week/` were read as the model; 11.1 and 11.1b are the previous stories, and 11.1b changed no source, so `engineHash` is still `c3a5c7db…`).

**Ledger inbox (Rule 17):** none.

**Integration ACs (Rule 1/2):** this story adds content and tests, not a service. `Consumes:` `OcuRush.Season.Generator`, `Content.Loader` with 11.1's check, `Installer.ActivateSeason`/`ReloadSeason`, `ci/content-reload.sh`, `ci/content-gate.sh` and `SeasonActivation`'s day-0 helpers. Row 7 is the consumer AC: the README's command on a real stack, read back through `GET /ocurush/api/state`. `Consumed-by:` Story 11.1d, whose guide is written against the guide after this story and may use this season as its worked example.

**Extend, don't copy (Rule 2):** `GingerbreadWeekContent` extends `RushWeekContent` through parameters and `WeekKinds`. `GingerbreadWeek` reuses `RushWeek.Text`/`Uids` and the `SeasonActivation`/`SeasonReload` helpers. Its activation hooks copy about 20 lines of `RushWeek:27-47`, because `RushWeek`'s test methods pin Rush Week's own figures, so a subclass would inherit tests that fail. A shared base would rewrite a passing class inside the time box. `readme_second_season` reuses `readme_rushweek`'s helpers. The season reuses Rush Week's scene patterns.

**Decided in-stage** (the names, labels, scene text and README passage are public text for the lead's veto, R3/R4):
- D1. **Four days, Monday, December 14 to Thursday, December 17.** That is fewer than five, and day 0 is the kit's. Rush Week's Monday start keeps the kit's crossing days. A fifth day would add nothing: the kit has no crossing after Wednesday.
- D2. **Names:** id `gingerbread-week`, title "Gingerbread Week", prefix `GW`, labels "Monday" to "Thursday". The story: the last days to fill gingerbread house kit baskets, while Cocoa Ridge's trucks run late and damp air softens the gingerbread. `GW-` is no kit uid prefix and no other season's.
- D3. **How the trouble differs from Rush Week's.** Late trucks: Cocoa Ridge (`SUP-0003`) only, where Rush Week has `SUP-0002` and `SUP-0005`, and no named shipment is shared. Shortages: `PROD004` orders, so `PART001`/`PART005` can run short, where Rush Week has `PROD008`, `PART008` and `PART004`. Weather: damp Monday and Thursday, where Rush Week is damp Thursday and Friday. Expiring lots: the kit's own lots cross on the same dates in every season. Here Monday's crossing meets damp air instead of a late truck, and different packing draws on it. A designed lot would move day-0 figures and need listed exceptions and README text, so none is added (tie-break 4).
- D4. **`maxScenesPerDay` 6**, sized for the pools only (12 jobs each), like Rush Week. Story 6.2b measured that 6 jobs fail the click limit at machine pace. Activation resizes the pools, so 6 also keeps the pools at Rush Week's size when a judge switches seasons. No day raises more than two scenes.
- D5. **`slipsPerDayMin` 0.** Monday raises no late truck. Cocoa Ridge is at 89.5 until day 1's late landings, and a damp Monday with expiry must keep the supplier away. `slip.days` 2: a late truck misses two days, which is the shortage's bite.
- D6. **The instance test copies the activation hooks** (Rule 2 above). It runs alone on a throwaway stack, like `RushWeek`, because it changes the active season.
- D7. **No README `##` heading.** `repo.test.sh` pins nine. The passage is a `###` subsection of the Rush Week section, worded so that `readme_rushweek`'s break cases still fail as before.
- D8. **The reload line uses `docker compose ps -q iris`.** Compose gives the container no fixed name, and the script accepts an id.
- D9. **Tuning (matrix row 3): the two firm orders went from 600 to 1,200 units each.** With 600 each no part fell short in the recorded week (the part stock and the overdue trucks that land on day 1 cover them), so the test failed on "at least two parts fall short". Measured on a throwaway stack: 1,000 each ran only `PART004` short (day 4); 1,100 ran none; 1,200 each runs `PART004` short on days 3 and 4 and `PART001` short on day 4 (174 units). `GW-SS-001` stays at 400 units, and `slip.threshold` stays 89 (`SUP-0003` is under it on every named truck's day). The change is in the season file, in the README passage (which says the first design was 600) and in `GingerbreadWeek.TestTheWeekBites`, which pins 1200, 1200 and 400.
- D10. **`GingerbreadWeekContent` overrides `WeekKinds` and also pins one more thing than the spec lists:** `TestTheIdAndPrefixAreTheSeasonsOwn` requires at least two other season folders, so an install that lost them fails loudly rather than comparing against nothing.
- D11. **`GingerbreadWeek.TestTheWeekBites` reads the recorded sample's peak itself** (`Peak`, from `content/weather/<sample>.json`) and compares it with the humidity line for each day, besides asserting which kinds each day raises, so "under the line on days 2 and 3" is pinned on the sample and not only on the absence of a damp-air event.
- D12. **README passage:** the reload takes about a minute and a half (measured 78 s on a 2-CPU `local` stack), and the passage says so. It avoids every phrase `readme_rushweek` looks for, so that check and its break cases are unchanged.
- D13. **`readme_second_season` reads the subsection by its heading** (`### <title>, a second season`) and reports a missing subsection by name; its two break cases (a command that names another id, a season of three days) each fail with the part named.
- D14. **The two new test classes read no content file themselves** (`ContentReaders`, AD-6, found it on the first full-suite run): the recorded sample's peak is read from the accepted copy's `sampleObjects`, and `OtherSeasons` lists the folders of the content folder except `weather` and loads each with the loader.
- Full-suite result: 826 passed and 1 failed (`ContentReaders.TestOnlyTheLoaderReadsContentFiles`, the finding in D14) on the first run of the 818 + 9 = 827 tests; after the fix `ContentReaders`, `GingerbreadWeekContent`, `RushWeekContent`, `GingerbreadWeek` and `RushWeek` passed, in both orders on fresh stacks. The whole suite was not run a second time.

## Verification

**Shared surfaces:** the seasons that `ci/gate.sh content` loops over (a new folder that needs its report); `tests/e2e/art.spec.js`'s scene loop; README's Rush Week section and `tests/ci/repo.test.sh` (headings, `readme_rushweek` and its break cases); `RushWeekContent` (new `DAYS`); `RushWeek.Uids` (new optional argument); the active season of a unit stack (`GingerbreadWeek` changes it and restores the fixture); the unit total (818 before; record it on the first run and expect +9 `Test*` methods: 5 in `GingerbreadWeekContent` with the inherited ones, 4 in `GingerbreadWeek`).

Every test added or changed passes on a fresh environment, in either order.

Every command runs in the foreground with `timeout: 600000`, with its output in a file under the session scratchpad. Never start a second copy of a command or end the turn while one runs. Stacks are `ocr-11-1c-*`, at most two up at once, and each is removed by the agent that started it (`bash ci/stack.sh down <literal name>`). Build a stack only after the season folder is on disk; after a content or test change, rebuild it or `docker cp` the changed file in. After any gate run before the final one, run `git checkout -- content/<season>/playthrough.json` for the existing seasons.

**Commands:**
- (loop) `bash ci/stack.sh up 11-1c u1`, then one call per class: `OCR_UNIT_STACK=ocr-11-1c-u1 OCR_UNIT_CLASSES='<c>' bash ci/unit-test.sh` for `GingerbreadWeekContent`, `RushWeekContent`, `GingerbreadWeek`, `RushWeek` and `ContentLoader` -- expected: all passed, with 5, 4, 4, 5 and the current count of tests.
- (loop) `bash tests/ci/repo.test.sh` -- expected: pass, with the new check and its break cases.
- (once) Report and Integration (rows 6 and 7): `OCR_STACK_PROFILE=local OCR_STACK_CPUS=2 bash ci/stack.sh up 11-1c gw`. Then `bash ci/content-reload.sh "$(docker compose -p ocr-11-1c-gw ps -q iris)" gingerbread-week` (the README's line, with the project named), and an unauthenticated `GET /ocurush/api/state` on the stack's web port, which should show `gingerbread-week`, day 0. Then `bash ci/content-gate.sh ocr-11-1c-gw gingerbread-week`. Then the reload with `rush-week` and the state check again. Then `git checkout -- content/rush-week/playthrough.json` if it changed, and remove the stack. Then `bash ci/gate.sh content` -- expected: PASS for all three seasons. Record the advance, click and reset maxima.
- (once) `OCR_STORY_KEY=11-1c OCR_STACK_PROFILE=local bash ci/e2e.sh browser e2e/art.spec.js` -- expected: pass.
- (once) The full unit suite on a fresh `ocr-11-1c-f1` built from the final tree, in batches of about 100 tests, one call each: `OCR_UNIT_STACK=ocr-11-1c-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh` -- expected: declared = passed = 818 + 9.
- (once) Hermeticity: `GingerbreadWeek RushWeek` on a fresh stack, then `RushWeek GingerbreadWeek` on another; `GingerbreadWeekContent RushWeekContent` and the reverse; `tests/ci/repo.test.sh` twice -- expected: all green.
- (once) `bash tests/ci/season-dataset.test.sh`, `bash tests/ci/content-guide.test.sh`, `bash ci/gate.sh shell` and `bash ci/gate.sh paths`, with no `ocr-*` stack up -- expected: PASS. `git diff --stat` shows no `src/OcuRush` path outside `Test/`.

**Pinning mutations** (apply, observe red, revert, confirm the tree is byte-identical, and record a `mutation:` line here). For a content mutation, change the stack's copy with `docker cp`, or a scratch copy, never the committed file:
- Row 4: `humidity-later`'s `day-at-least` 2 → 3 → `GingerbreadWeekContent` red (the loader names day 2).
- Row 2: a designed lot added to the design → `GingerbreadWeek` day-0 test red (`units`/`lots` moved, not listed).
- Row 3: `134ab82d…` dropped from `lateTrucks` → `GingerbreadWeek.TestTheWeekBites` red on day 3.
- Row 5: `idPrefix` → `RW` → `TestTheIdAndPrefixAreTheSeasonsOwn` red.
- Row 6: one byte added to a scene file → `bash ci/gate.sh content` red naming `gingerbread-week`.
- Row 7: the README's reload line given another id → `repo.test.sh` red.

**Recorded mutations** (each applied to the stack's copy with `docker cp`, or to a scratch tree, observed red, and reverted; the committed files were never changed):
- mutation: `humidity-later` `day-at-least` 2 to 3 → `GingerbreadWeekContent` red (all five tests; the loader names "Day 2 has no humidity scene whose only conditions are day conditions").
- mutation: a designed lot (`PART011`, 300 units, `LOC-WARE-001`) added to the design → `GingerbreadWeek.TestDayZeroEqualsTheKit` red ("no figure moved" and the 122783|120|52.6 pin) and `TestGingerbreadWeekActivatesItsGeneratedRows` red (counts, `GW-` rows, "adds no lot").
- mutation: `134ab82d-db77-45ec-9a0f-82aed5a5c664` dropped from `lateTrucks` → `GingerbreadWeek.TestTheWeekBites` red on day 3 ("the trucks that slip" and "the day raises its planned kinds").
- mutation: `idPrefix` `GW` to `RW` → `GingerbreadWeekContent.TestTheIdAndPrefixAreTheSeasonsOwn` red ("the id prefix differs from that of rush-week").
- mutation: one space added to `scenes/expiry-monday.json` in a scratch copy of `ci/`, `content/` and `src/` → `bash ci/gate.sh content` red, "content: gingerbread-week: hash ... differs from its report's ...".
- mutation: the README's reload line ends in `rush-week` instead of `gingerbread-week` → `tests/ci/repo.test.sh` red, "second season: the README does not say 'bash ci/content-reload.sh ... gingerbread-week'" (101 passed, 1 failed); the README restored byte-identical (same MD5).
- mutation: both firm orders' `quantity` 1200 to 600 (the stack's copy of `season.json`) → `GingerbreadWeek.TestTheWeekBites` red ("the two firm orders are 1200 units each", "at least two parts fall short ... 0", "one of them is PART001 or PART005").
- mutation: the designed truck's `eta` `2026-12-17` to `2026-12-16` → `GingerbreadWeek.TestGingerbreadWeekActivatesItsGeneratedRows` red ("it is due on Thursday") and `TestTheWeekBites` red (day 3 and day 4 slips).
- mutation: `rules.maxScenesPerDay` 6 to 3 → `GingerbreadWeek.TestTheProductionHasAJobForEveryChoiceOfTheWeek` red (pools of 6 against 8 choices).
- mutation: `expiry-wednesday`'s `day-at-most` 3 to 4 → `GingerbreadWeekContent.TestEachDayHasItsScenes` red (day 4 allows more than the kinds of its part of the week; the base `WeekKinds(4)` equals the override's, so this line does not show the override binds: the two lines below do).
- mutation (review): `GingerbreadWeekContent.WeekKinds` day 1 `expiry,humidity` to `expiry,supplier` (the stack's copy of the class, compiled) → `TestEachDayHasItsScenes` red ("each day shows its own scene: no catch-all serves two days of its kind's part of the week"); the real class loaded back, 6 passed.
- mutation (review): `GingerbreadWeekContent` `DAYS` 4 to 5 (the stack's copy, compiled) → `TestEachDayHasItsScenes` red ("the season has 5 days").
- mutation (review): `rules.slip.threshold` 89 to 80 (the stack's copy of `season.json`, restored to the repository's MD5) → `GingerbreadWeek.TestTheWeekBites` red on days 2, 3 and 4 ("the trucks that slip", "the day raises its planned kinds"): the slips pin that Cocoa Ridge is under the threshold; rerun green after the restore.
- mutation (review): the second-season passage's "In live weather a damp forecast can bring damp air on any day." dropped from `README.md` (restored byte-identical, same MD5) → `tests/ci/repo.test.sh` red on `readme_second_season` ("the live-weather caveat"), 110 passed and 1 failed.
- mutation (review): `ci/unit-test.sh`'s declared count put back to a grep of each file's own `Test*` methods (restored byte-identical) → `tests/ci/unit-test.test.sh` red on the inherited-methods case (the runner printed "unit: 6 passed, 0 failed, 6 declared" and exited 0 while `GingerbreadWeek` could not start) and on the whole-suite count, 12 passed and 2 failed.
- mutation: `slipsPerDayMax` 2 to 3 → `GingerbreadWeekContent.TestTheIdAndPrefixAreTheSeasonsOwn` red ("the season's day 0 and its range of slips a day").
- mutation: the season's firm-order `quantity` 1200 to 1100 (a scratch copy of `season.json`) → `tests/ci/repo.test.sh` break case "a season whose firm orders are another size" passes only because the check fails naming "the size of a firm order".

**QA additions (QA)** -- test files created or changed by the QA stage (no content, no engine file, no report touched):
- (QA) `src/OcuRush/Test/GingerbreadWeekContent.cls` -- new `TestTheCalendarAndTheSceneOrder` (row 4: the four days and labels, each day's recorded sample, the ten scene ids in the season's order, each gated scene before the catch-all of its kind). The unit total is now 818 + 10.
- (QA) `tests/ci/repo.test.sh` -- new `second_season_folder` check (report passes, covers every scene, option and later effect, no literal text, only Rush Week's art ids) and nine break cases (damp days, rows, the way back, the missing subsection, an option no game took, a later effect no game applied, a literal scene, a failed report, another art id). 113 passed, twice.
- (QA) Hermeticity: `GingerbreadWeek RushWeek` then (fresh stack) `RushWeek GingerbreadWeek`: 9 passed each; `GingerbreadWeekContent RushWeekContent ContentReaders` and `ContentReaders GingerbreadWeekContent RushWeekContent`: 13 passed each. `bash ci/gate.sh content`, `shell` and `paths` PASS on the final tree. Stacks `ocr-11-1c-qa-u1` and `-u2` removed.

**QA mutations** (each applied to the stack's copy, a scratch copy of the tree, or a scratch copy of the folder; observed red; reverted; `git status --short` and `git diff` identical afterward):
- mutation: `days[3].label` `Thursday` to `Friday` (stack copy of `season.json`) → `GingerbreadWeekContent.TestTheCalendarAndTheSceneOrder` red ("the days run from Monday, December 14 to Thursday, December 17"); the other five tests stay green, so the calendar is pinned by the new test alone. (A first-day date shift is also red, but in all six tests through the loader.)
- mutation: `humidity-later` and `humidity-monday` exchanged in the `scenes` list → `TestTheCalendarAndTheSceneOrder` red ("each gated scene comes before the catch-all of its kind" and the order of the ten scenes).
- mutation: `Installer.SEASONS` `local:rush-week` to `local:gingerbread-week` (compiled on a throwaway stack, then the original compiled back) → `Installer.TestEachProfileActivatesItsSeason` red ("the local profile activates Rush Week"); row 8.
- mutation: one space appended to `src/OcuRush/Engine/Expiry.cls` (scratch copy of `ci/`, `content/`, `src/`) → `bash ci/gate.sh content` red for all three seasons ("the report's engine hash c3a5c7db... is not the source's 062e1a96..."): a change outside `Test/` is found.
- mutation: `playthrough.json` `result` `pass` to `fail` (scratch copy) → `bash ci/gate.sh content` red ("gingerbread-week: the report's result is fail, not pass").
- (review) `second_season_folder` no longer reads the report: its report checks restated `ci/gate.sh content` (a report that is not a pass fails there, and a pass already means every option taken and nothing unreachable), so the option-taken, later-effect and failed-report break cases were removed. Its pins are the literal marker and the art ids (the two lines around this one).
- mutation: the README's "damp on Monday and Thursday" to "Monday and Friday" (restored byte-identical) → `repo.test.sh` red on `readme_second_season`.
- mutation: `art` `tinsel-bay` in `scenes/expiry-monday.json` (restored byte-identical) → `repo.test.sh` red on `second_season_folder`.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** Gingerbread Week is a four-day second season (Monday, December 14 to Thursday, December 17, 2026) built through the same generator, loader and `ActivateSeason`/`ReloadSeason` path. Nothing under `src/OcuRush` outside `Test/` changed, so `engineHash` and the other two reports stand. The firm orders were tuned from 600 to 1,200 units each (D9) so that parts fall short.

**Files changed.**
- `content/gingerbread-week/season.json`, `scenes/*.json` (10), `playthrough.json` -- the season and its passing report (advance 1.94 s, click 0.244 s, reset 0.405 s).
- `src/OcuRush/Test/GingerbreadWeekContent.cls` (new), `GingerbreadWeek.cls` (new) -- content and instance pins; `RushWeekContent.cls` (`DAYS`), `RushWeek.cls` (`Uids` prefix argument).
- `README.md` -- `### Gingerbread Week, a second season`.
- `tests/ci/repo.test.sh` -- `readme_second_season` and three break cases.

**Review.** 29 findings: 0 high, 2 medium, 24 low, 3 false. Patched: README firm-order figure pinned to `season.json` with a break case; day 0 and slip range asserted; `tUnder` renamed; six mutation lines added; full suite rerun. Deferred: none. Rejected rows and their reasons are in the Review Triage Log.

**Follow-up review recommended:** false (two medium patches, both test-side and small).

**Verification.** On the final tree: all 100 test classes in eight foreground batches, 827 declared and 827 passed (818 + 9); `tests/ci/repo.test.sh` 103 passed, twice; `ci/gate.sh content` PASS for the three seasons, `ci/gate.sh shell` and `paths` PASS; `season-dataset.test.sh` 31 passed; `content-guide.test.sh` 101 passed. Run in the implement pass: matrix rows 6 and 7 on a 2-CPU `local` stack (reload, `GET /ocurush/api/state` read `gingerbread-week`, day 0, `2026-12-11`; back to `rush-week`), `e2e/art.spec.js` 38 passed, forward and reverse order of both test pairs. Every `ocr-11-1c-*` stack was removed.

**Residual risks.** The scene text, labels and README passage are public text for the lead's veto (R3, R4). The README names "Cocoa Ridge", the kit's name for `SUP-0003`. The architecture spine still says two seasons ship; the lead updates it. `docs/season-dataset.md` describes Rush Week only.
