---
title: "Story 6.2: A first draft of Rush Week, the whole week and the result"
type: 'feature'
created: '2026-12-10'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: ['oversized']
owned_ledger: ['DW-85', 'DW-124', 'DW-145', 'DW-175', 'DW-176', 'DW-201', 'DW-202', 'DW-204', 'DW-205']
deferred: []
---

<intent-contract>

## Intent

**Problem:** `content/rush-week/` holds only three scenes copied byte for byte from the fixture. They are catch-alls with the fixture's text. Two of their texts print a lot's raw UUID (DW-175). The damp-air scene offers a later effect on Friday, and that effect falls due after the season and is never applied, which makes that choice free (DW-145; the committed report reads `damp-air-dry` applied 0). Nothing shows that the week can be cut to three days by a content edit. 6.1's whole-suite unit check was not rerun on its final tree (DW-201).

**Approach:** Write a complete first draft of the week: twelve day-bound scenes, so that each day reads like its own day, with two of them gated on an earlier choice. They cover all three problems, use only the engine's verbs and slots, and pass the play-through with every scene and option taken. The loader gains one check: a later effect must fall due inside the season. The fixture's two later-effect scenes get a day bound so they pass the check, and the fixture's played paths stay the same. New tests pin the draft's rules and show that a three-day cut loads and plays. The guide documents the first report, the first-match rule and the cut. The timing work of the merged story moves to the sibling `6-2b` (Design Notes, "Split"). This content is a first draft for the owner's sessions to rewrite. The files carry no draft marker.

## Boundaries & Constraints

**Always:**
- The week's shape stays 6.1's (U-135, DW-202). Monday to Wednesday raise a supplier scene and an expiry scene. Thursday and Friday raise a supplier scene and a damp-air scene. No day raises all three. `design`, `rules` and the weather are unchanged, and so is `maxScenesPerDay` 6 (interim, U-136).
- Every text is original, plain US English, and names no real company or person (U-16). Each figure comes from a slot. No text uses the `{lot}` or `{nextLot}` slot (DW-175). Name a lot by its part and expiry date, or leave it out. Text claims only what the verbs do: a supplier verb acts on the event's lead truck, the one the slots describe, and a lot verb acts on the event's lot.
- Each scene names one of the art ids `late-truck-bay`, `short-dated-shelf` or `damp-dock-door` (DW-176). It has two or three options, and they differ in their effects.
- A later effect falls due no later than the season's last day, on every day its scene can occur (DW-145).
- Every AD-17 number stays (2 / 0.5 / 1 s targets, 4 s and 1 s gate limits, 30 s activation), and so do AD-7's hashes, the 300 s / 20-game bounds, `ThreeKindFault`, the slip range and the good-lot check.

**Never:**
- Add a verb, slot, condition, event kind or schema field. Change the composer, the world step, the production, the pools or AD-15 (that work is 6.2b's).
- Raise a limit or rerun a red hosted run to green. Make a test more tolerant.
- Put a draft marker in any file. Edit `epics.md` or the spine.
- Touch the dev slot except read-only, or any instance other than the `ocr-6-2-*` stacks this run starts. Reach `api.weather.gov`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| The draft plays (Integration) | `ci/content-gate.sh <stack> rush-week` after `content-reload.sh` | report `pass`, `stopped: covered`, `unreachable: []`, every option of the 12 scenes taken, at most 10 games, every `later` row applied at least once | a fault fails the gate; the run's numbers are recorded |
| Later effect past the end | a scene allowed on day 5 of 5 with an effect `after: 1` | loader fault at `$.options[i].effects[j].after`: `On day 5 this later effect would fall due on day 6, after the season's last day, day 5, so it would never be applied.` | season refused |
| Bounded later effect | the same scene with `day-at-most 4` | no fault | none |
| Gated scene, unbounded days | only an `option-chosen` condition, `after: 1`, 3 days | fault for day 3 (only day conditions bound a scene) | season refused |
| Fixture under the check | `expiry-whole-lot` and `humidity-damp-air` with `day-at-most 2` | loads; the gate's taken counts are the committed report's (whole-lot 3, short-dated 6, late-truck 6, damp-air 3) | none |
| Three-day cut (Integration) | a copy of the season with the cut edit (Design Notes) | `Loader.Load` gives no fault; `Installer.ReloadSeason` from the copy passes its play-through | any class change needed fails the AC: HALT |
| Lot named by id | a Rush Week text using `{lot}` or `{nextLot}` | `RushWeekContent.TestNoLotIsNamedByItsId` red, naming file and path | test fails |

</intent-contract>

## Code Map

- `content/rush-week/season.json` -- `scenes` lists the three copies; `design`, `rules`, `days` stay. `content/rush-week/scenes/{expiry-short-dated,supplier-late-truck,humidity-damp-air}.json` -- copies to be replaced (`git rm`). Fixture texts in `content/fixture-3day/scenes/` show the slot use.
- `src/OcuRush/Content/Vocabulary.cls` XData -- the closed lists: conditions `day-at-least`, `day-at-most`, `units-at-least`, `days-left-at-most`, `option-chosen`. Slots per kind (supplier: `supplier, units, worth, due, arrives, onTime, delivered, share`; expiry: `item, units, expiresOn, daysLeft, value, nextUnits, nextExpiresOn, nextDaysLeft` (plus `lot`, `nextLot`, not to be used); humidity: `peak, threshold, forecast, fetchedAt, source, item, units, value, expiresOn` (plus `lot`); `*`: `date`). Verbs and later verbs (`write-off-lot`, `dry-lot`). Later slots: `date, item, lot, units, amount`.
- `src/OcuRush/Content/Loader.cls` -- `Run` :307 (the checks' order; the new check goes after `CheckDays`), `CheckDays` :1200, `DayAllowed` :1236, `DayBound` :1262, `CheckLater` :1053, `Fault` :430. The class doc's numbered check list :11-45 gains the new item.
- `src/OcuRush/Engine/Composer.cls` -- `SupplierFigures` :240 (the lead truck only, with no count slot, so text never states a number of trucks), `ExpiryFigures` :118 and `LotFigures` :151 (`lot`/`nextLot` are raw uids), `HumidityFigures` :219. Text limits: situation and stakes 512, recommendation 128, label 64, outcome 512 characters after filling.
- `src/OcuRush/Engine/Effect/*.cls` -- what each verb does: `expedite-truck` lands the lead truck today, `cancel-truck` with `reorder-elsewhere` buys the parts elsewhere today, the sell, write-off and donate verbs act on the event's lot, `dry-lot` charges a fee, `sell-damp-lot` sells part of the damp-air lot.
- `src/OcuRush/Engine/PlayThrough.cls` -- `Search` :221 (greedy, then `Target` :276 for gated scenes), `MAXGAMES` 20, `SEARCHSECONDS` 300, an unreachable scene is a fault :144, `DayFault` :489.
- `src/OcuRush/Test/RushWeek.cls` -- `OnBeforeAllTests` :27 (activate in replace mode, new game), `TestTheWeekBites` :144 (the shape, DW-202; content-independent), `RestoreFixture` from `GameCase` :~210.
- `src/OcuRush/Test/GameCase.cls` `ContentCopy` :295. `ScratchCase` `NewDir`/`WriteFiles`/`Bytes`. `SeasonReload` `ReloadSeasonReport` :191 and `EditedCopy` :115 (the edit-a-copy pattern). `Installer.ReloadSeason` :655 (loader, activation if the design changed, reset, play-through), `ReloadContent` :590.
- `src/OcuRush/Test/ContentLoader.cls` -- 13 `"after"` effects in its test seasons. Any test season whose later effect can fall due after its last day now draws the new fault. `PlayThroughFiveDay` has none.
- `tests/e2e/art.spec.js` :332 -- "every scene file of the content names an art id of the catalog" (DW-176, runs over every season folder).
- `docs/content-guide.md` -- trigger :213, condition :220, later verbs :374, "What the loader checks" :432, "Reloading a season" :449, "Before you save" :481; `tests/ci/content-guide.test.sh` pins its sentences. `docs/season-dataset.md` scene limit :47; `tests/ci/season-dataset.test.sh`.
- `content/fixture-3day/scenes/expiry-whole-lot.json` (day 1 only: PART010 1,804 units; `Test/Advance.cls` :129) and `humidity-damp-air.json` (day 1 only, the fixture's one damp day).

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Content/Loader.cls` -- new private `CheckLaterInSeason(season)`, called from `Run` right after `CheckDays`. For each parsed scene, each option and each effect with a numeric `after`, take the latest game day `d` in 1..N that `DayAllowed` allows (if there is one). If `d + after > N`, fault at the effect's `after` path with the Matrix sentence, once per effect. The class doc's list gains the item. Extend `DayAllowed`, never copy it. -- DW-145.
- `content/fixture-3day/scenes/expiry-whole-lot.json`, `humidity-damp-air.json` -- add `{"condition": "day-at-most", "value": 2}` to `on.when`. -- DW-145.
- `src/OcuRush/Test/ContentLoader.cls` -- `TestALaterEffectMustFallDueInTheSeason`: a table of the three Matrix loader rows plus the fixture loading clean. Update every existing test season that draws the new fault: add a day bound where the test is not about the last day, and leave the expected-fault lists exact. Grep `"after"` in `src/OcuRush/Test`. -- DW-145.
- `content/rush-week/scenes/*.json` + `content/rush-week/season.json` `scenes` -- `git rm` the three copies. Write the twelve scenes of Design Notes ("The draft"), in that order. -- AC1, AC2, DW-175, DW-176, DW-202.
- `src/OcuRush/Test/RushWeekContent.cls` (new, pure, batch 1; reads only through `Loader.Load` on `Config.Root()`'s `content/`) -- `TestEachDayHasItsScenes` (read from each scene's `day-at-least`/`day-at-most` conditions in the accepted copy; a gated scene is not a catch-all): on each day, each kind that has a scene allowed has exactly one allowed scene whose only conditions are day conditions. Days 1-3 allow supplier and expiry scenes and no humidity scene. Days 4-5 allow supplier and humidity scenes and no expiry scene. Every scene is allowed on at least one day. `TestNoLotIsNamedByItsId`: no situation, stakes, recommendation, label, outcome or overnight line holds `{lot}` or `{nextLot}`. `TestEveryChoiceMatters`: each scene has options with pairwise different effect lists and at least one non-empty. The season holds at least one later effect and two `option-chosen` gates. `TestOneGamePlaysInAboutTenMinutes`: the Design Notes estimate lies in 7 to 13 minutes, and its message prints the minutes. -- AC1, AC2, DW-175.
- `src/OcuRush/Test/RushWeekCut.cls` (new, `GameCase`, run alone) -- `TestThreeDaysLoadAndPlay`: write a scratch copy of Rush Week with the cut edit (Design Notes). Assert `Loader.Load` gives no fault. Run `ReloadSeason("rush-week", <copy>)` through `SeasonReload.ReloadSeasonReport`, and assert the report reads `pass` with 3 days played and no unreachable scene. `OnAfterAllTests` restores the fixture on every path. -- AC3.
- `docs/content-guide.md` + `tests/ci/content-guide.test.sh` -- (R4) the first `playthrough.json` of a new season: make it the active season by reload or profile, then run the content gate. (R12) The first matching scene of a kind wins, in `scenes` order, so list a gated or narrower scene before its kind's catch-all; one listed after it never occurs. The new loader fault, in "What the loader checks" and in "Later verbs". A short "Cutting days" section with the cut edit. The shell checks pin the three statements and read the fault sentence from `Loader.cls`, the way the three-kind check reads it from `PlayThrough.cls`. -- R4, R12, DW-145, AC3.
- `docs/season-dataset.md` -- add one plain sentence at the scene-limit bullet: the 6 sizes the installer's scene and choice jobs, and only until the installer sizes them another way. It is not a choice of the week's design (U-136 interim note; `season.json` cannot hold a comment, and no schema field may be added). -- U-136.
- Reports -- regenerate `content/rush-week/playthrough.json` and `content/fixture-3day/playthrough.json` with `ci/content-gate.sh` on a fresh test-profile stack from the final tree (`engineHash` and both folder hashes change). `bash ci/gate.sh content` gives `PASS content`. -- AC2.
- `## Verification` -- the full unit suite in batches on the final tree (DW-201), a `mutation:` line for each AC's pinning test, the gate numbers, the estimate's minutes, and every failed gate run's timings (input for 6.2b).

**Acceptance Criteria:**
- AC1: Given Rush Week active, when a game advances through days 1 to 5, then each day shows its own supplier scene and, on Monday to Wednesday, its expiry scene and, on Thursday and Friday, its damp-air scene. Each scene has two or three options with different effects, from the engine's verbs, and at least one with a consequence on a later day: a later effect, a later scene gated on it, or stock the following days pack from (Friday's land in the result). Every figure fills from a slot, no text names a lot by its uid, and every art id is in `web/art/catalog.json`.
- AC2: Given the final tree, when the content gate plays Rush Week on a fresh stack, then it passes, covered, with every scene and option taken and every later effect applied in some game. It ends on the result screen with the score `rules.score.start` plus the ledger (the play-through's season-end check). The busiest day is within AD-17's limits. The report is committed, and `ci/gate.sh content` passes for both seasons.
- AC3: Given a copy of Rush Week with days 4 and 5 cut by the content edit only, when it is loaded and reloaded, then the loader finds no fault and its play-through passes.
- AC4: Given the draft, when the estimate runs and the lead plays one game by hand at the smoke, then one game takes about ten minutes (estimate 7 to 13 minutes, and the hand-played time recorded).
- AC5: Given the final tree, when the unit batches, both content gates, the install test, `art.spec.js` and the shell suites run on fresh stacks, then all pass (DW-201 re-proves 6.1's AC8).

## Spec Change Log

## Review Triage Log

## Design Notes

**The draft.** These are design choices within the ACs. The implement stage writes the text and may retune a fee, share or price, and records any change here. The scene and option ids are final. The scene order in `scenes` is the table's. Art is by kind: supplier `late-truck-bay`, expiry `short-dated-shelf`, humidity `damp-dock-door`.

| # | Scene id | `on` | Options (`id`: effects) |
|---|---|---|---|
| 1 | `supplier-monday` | supplier, day-at-most 1 | `monday-truck-wait`: none; `monday-truck-rush`: expedite-truck fee 10; `monday-truck-reorder`: cancel-truck fee 5 + reorder-elsewhere fee 20 |
| 2 | `supplier-tuesday-rushed-again` | supplier, day 2 only, option-chosen `monday-truck-rush` | `tuesday-rush-again`: expedite-truck fee 8; `tuesday-hold-off`: none |
| 3 | `supplier-tuesday` | supplier, day 2 only | `tuesday-truck-wait`: none; `tuesday-truck-rush`: expedite-truck fee 12; `tuesday-truck-reorder`: cancel-truck fee 5 + reorder-elsewhere fee 18 |
| 4 | `supplier-wednesday` | supplier, day 3 only | `wednesday-truck-wait`: none; `wednesday-truck-rush`: expedite-truck fee 10; `wednesday-truck-reorder`: cancel-truck fee 4 + reorder-elsewhere fee 22 |
| 5 | `supplier-thursday` | supplier, day 4 only | `thursday-truck-wait`: none; `thursday-truck-rush`: expedite-truck fee 14; `thursday-truck-reorder`: cancel-truck fee 5 + reorder-elsewhere fee 20 |
| 6 | `supplier-friday` | supplier, day-at-least 5 | `friday-truck-wait`: none; `friday-truck-rush`: expedite-truck fee 15; `friday-truck-reorder`: cancel-truck fee 5 + reorder-elsewhere fee 25 |
| 7 | `expiry-monday` | expiry, day-at-most 1 | `monday-lot-markdown`: sell-lot share 100 price 60; `monday-lot-donate`: donate-lot share 50; `monday-lot-keep`: write-off-lot share 50 after 1 + overnight |
| 8 | `expiry-tuesday` | expiry, day 2 only | `tuesday-lot-sell-half`: sell-lot share 50 price 70; `tuesday-lot-write-off`: write-off-lot share 100; `tuesday-lot-keep`: write-off-lot share 25 after 1 + overnight |
| 9 | `expiry-wednesday` | expiry, day 3 only | `wednesday-lot-markdown`: sell-lot share 100 price 55; `wednesday-lot-donate`: donate-lot share 100; `wednesday-lot-keep`: none (no later effect: a three-day cut ends here) |
| 10 | `humidity-thursday` | humidity, day 4 only | `thursday-damp-dry`: dry-lot fee 2 + dry-lot fee 1 after 1 + overnight; `thursday-damp-sell`: sell-damp-lot share 50 price 70; `thursday-damp-wait`: none |
| 11 | `humidity-friday-dried` | humidity, day-at-least 5, option-chosen `thursday-damp-dry` | `friday-keep-drying`: dry-lot fee 1; `friday-stop-drying`: none |
| 12 | `humidity-friday` | humidity, day-at-least 5 | `friday-damp-dry`: dry-lot fee 2; `friday-damp-sell`: sell-damp-lot share 50 price 65; `friday-damp-wait`: none |

"Day *d* only" is `day-at-least d` with `day-at-most d`. Moods are the writer's choice. No overnight line names `{lot}`. The coverage is planned as three greedy games plus targeted games for the two gated scenes, at most about 7 games. A run over 10 games, or over 240 s of search, means the gating is too wide, and the gated scenes are trimmed first. The verbs on these paths are the ones the 6.1 gate took on every day with the slip range and good-lot checks green, so no path should leave the range (the gate decides).

**The cut edit (AC3)**, the smallest content edit: `days` and `design.weather` cut to the first three; scenes 5, 6, 10, 11 and 12 removed from `scenes` and `scenes/`; `rules.humidity` removed, because the loader requires a humidity scene for that rule. Everything else is kept, including the late trucks due after day 3 (they never land in a three-day game). If the loader or the play-through needs another content edit, record it here and in the guide. If it needs a class change, the AC fails: HALT `blocked`.

**The ten-minute estimate (AC4; decided in-stage):** for each day and each kind, take the longest scene allowed that day. Count the words of its situation, stakes, recommendation and every option's label and outcome, with a slot counted as one word. Minutes = words / 200 + 0.25 × scenes + days / 3 (reading at 200 words a minute, 15 s a choice, 20 s an advance and its board). Aim for about 90 to 120 words a scene.

**Split (decided in-stage, per the brief's size rule; veto window: ACs move to a sibling).** The merged story does not fit one implement pass: twelve scenes with a gated search, a loader rule, two new test classes, both reports and the whole unit suite already fill it. The timing work is its own measurement-heavy pass. Sibling **`6-2b-rush-week-meets-its-timing-targets`** (the lead inserts it after 6.2 in `epics.md`) takes these bullets of Story 6.2, unchanged:
- DW-85 (every choice `applied` within 0.5 s on the busiest day, or the pool sized so).
- Both U-50 bullets (why a choice holds its job 5 to 10 s, shortened if waiting; the choice path warmed at `ActivateSeason` and at new game, with the gate sampling the first click).
- DW-124 (the 2 s advance on the busiest day; a fix to the product's 1 s poll or the queuing goes to the Planner as a veto item first).
- DW-204 and U-136's main part: the AD-15 pool-sizing amendment proposal with measured numbers, as a deliverable the lead carries to the owner as a veto item (the spec does not amend the spine), and Rush Week's `maxScenesPerDay` back to 3, or the reason to keep 6 written into the proposal.
- DW-205 (a probe on every gate run; a hosted red is a defect).
- Epic 5 retro R1 (the play-through's reset timing leaves out the settle wait, with a pinning test).

6.2 keeps every other bullet: the content ACs, U-16, DW-145, DW-175, DW-176, DW-201, DW-202, R4, R12 and U-136's interim note. 6.2b re-proves the gates on 6.2's content. No AC is dropped.

**Ledger (Rule 17).** Addressed: DW-145 (Loader task, AC2), DW-175 (Always, `TestNoLotIsNamedByItsId`), DW-176 (Always, `art.spec.js` in AC5), DW-201 (AC5, the full batches), DW-202 (Always: the shape is kept, `TestEachDayHasItsScenes`, `RushWeek.TestTheWeekBites` stays green). Declined, each moved to `6-2b` (Split): DW-85, DW-124, DW-204 and DW-205, the timing pass. The lead re-owns them.

**Decided in-stage.**
- Scenes are day-bound, so each day reads as its own day. Two gates show consequences on later days, and the search stays small.
- DW-175 is fixed in content: the slots stay, because the fixture and tests use them, and a test guards Rush Week's text.
- The DW-145 check is static and conservative: only day conditions bound a scene. The fixture is bounded on the two scenes that occur only on day 1, so its played paths are unchanged.
- The U-136 note goes in `docs/season-dataset.md`, the nearest place to the cap: JSON takes no comment, and the schema refuses unknown fields.
- A local gate red on a timing limit is recorded with its numbers and run once more. A second red on the same tree stops the pass `blocked`, with the numbers.

**Governing ADs:** AD-4 (a season is content, and cutting days is a content edit), AD-6 (one loader, closed vocabularies; the new check is one more "it checks at least" item, which the lead may add to the Content files convention under Rule 20), AD-7 (the gate, the reports, the hashes), AD-16 (first match in declared order; a catch-all per day and kind), AD-17 (limits unchanged), AD-11 (art ids from the catalog), AD-19 (deterministic games), AD-12 (throwaway stacks), AD-15 (unchanged; 6.2b). Conventions: Content files (later effects, U-16), Public text.

**Consumes / Consumed-by (Rule 1/2).** No new service. Extends `Loader.CheckDays`/`DayAllowed` (no copy), `GameCase.ContentCopy`/`RestoreFixture`, `SeasonReload.ReloadSeasonReport` and `EditedCopy`'s edit-a-copy pattern (`RushWeekCut` reuses them), and `Loader.Load` (`RushWeekContent`). Consumers of the content and the check, tested against a real instance: `ci/content-gate.sh` and `Installer.ReloadSeason` (Matrix rows "The draft plays" and "Three-day cut"), the install's warm game (`ci/install-test.sh`), and the amd64 workflow's Rush Week gate. Consumed by 6.2b (timings on this content), Epic 7 (dashboard on Rush Week) and Epic 8 (README).

## Verification

Run from the repository root. First check that `git rev-parse --show-toplevel` equals `/Users/jbrandt/git/contests/contest-50/OcuRush`.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`, and nothing that changes a remote or starts CI. Never read or write `_bmad-output/unattended`, and never run `_bmad/scripts/unattended-inbox.sh`. Never read or grep `deferred-work.md`. Do not edit `epics.md` or the spine. Never paste InterSystems reference source, and never load anything from `irislib/` or `irissys/`. Never `rm` a computed path (Rule 22): use `git rm <literal path>` and restore with `git checkout -- <file>` or `cp`. Read each document once (Rule 13). Never `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once. Pass all of this, with the working directory, to every subagent.
- Every command runs in the foreground with `timeout: 600000`, one class, batch, spec or suite per call, and never two test-runner calls in one message. Never use `Monitor` or `run_in_background`. A class that would pass 10 minutes is split.
- **Host guard:** before each `ci/stack.sh up`, time `docker ps`. If it takes over 10 s, or an `up` times out, start nothing more and report; no retry. On a `401` or "OAuth token revoked", stop and report.
- Anything that writes runs only on `ocr-6-2-*` stacks this run starts and removes, at most two at once, on 127.0.0.1. The dev slot `c50-rush-a` (`server` `ocurush-slot-a`, `namespace` `SC`) is read-only; check `iris_server_info` before any MCP call.
- 🔒 Never print a credential value, a seat token, an engine-log row's text or a product error text. Send a failing test's or gate's output to `<scratch>/impl-6-2/` and print only names, line numbers, counts and seconds. Select `ci/unit-test.sh` totals by `^unit:`.

**Shared surfaces:**
- Rush Week's scene list and ids, and the fixture's two scene triggers (folder hashes; tests that read the fixture's `on`).
- The loader's fault lists (every test season with a later effect).
- Both `playthrough.json` reports.
- The active season (`RushWeek` and `RushWeekCut` change it and restore the fixture on every path).
- The guide and dataset-page sentences the shell tests pin.
- The unit total: 717 before, 723 planned (`ContentLoader` +1, `RushWeekContent` 4, `RushWeekCut` 1).

Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (once) `time docker ps`, then `bash ci/stack.sh up 6-2 u1`.
- (loop) `OCR_UNIT_STACK=ocr-6-2-u1 OCR_UNIT_CLASSES='ContentLoader RushWeekContent ContentReaders ContentVocabulary' bash ci/unit-test.sh > <scratch>/impl-6-2/u-content.txt 2>&1; echo rc=$?` -- expected: all passed.
- (loop) `bash ci/content-reload.sh "$(docker compose -p ocr-6-2-u1 ps -q iris)" rush-week > <scratch>/impl-6-2/rl.txt 2>&1; echo rc=$?` -- expected: `content-reload: PASS rush-week`, covered; record games and seconds.
- (loop) `RushWeek` alone, then `RushWeekCut` alone, each `OCR_UNIT_STACK=ocr-6-2-u1 OCR_UNIT_CLASSES='<class>' bash ci/unit-test.sh ...` (may pass 150 s) -- expected: all passed. Remove `u1` when the loop ends.
- (once, DW-201) Full unit gate on a fresh `ocr-6-2-f1`, one call per batch, using the batches, single classes and per-method runs (`LaterScene`, `BoardScene`) of `spec-4-2-one-seat-a-queue-and-a-reset-between-players.md`'s `## Verification`. Add `SeasonReload`, `ReloadGuards`, `DatasetPaging`, `DecisionChosen`, `PlayThroughFiveDay`, `RushWeek` and `RushWeekCut` alone, `PlayThroughSearch` in batch 5, and `ReservedPort` and `RushWeekContent` in batch 1 -- expected: 723 declared, 723 passed. Remove `f1`.
- (once) Hermeticity on a fresh `ocr-6-2-f2`, one class per call, forward then reverse: `ContentLoader`, `RushWeekContent`, `RushWeek`, `RushWeekCut`, `PlayThrough`, `SeasonReload`, `PlayThroughFiveDay`, `Advance` -- expected: all green. Remove `f2`.
- (once, may pass 150 s) On a fresh test-profile `ocr-6-2-cg` from the final tree: `bash ci/content-gate.sh ocr-6-2-cg fixture-3day`, then `bash ci/content-reload.sh "$(docker compose -p ocr-6-2-cg ps -q iris)" rush-week`, then `bash ci/content-gate.sh ocr-6-2-cg rush-week`, each to `<scratch>/impl-6-2/` with `echo rc=$?`. Remove `cg`. Then `bash ci/gate.sh content` -- expected: `PASS content`. Record games, seconds, the coverage and the timing maxima against 2 / 0.5 / 1 s.
- (once, may pass 150 s) `bash ci/install-test.sh > <scratch>/impl-6-2/install.txt 2>&1; echo rc=$?` -- expected: pass; the warm game plays the draft.
- (once) `OCR_STORY_KEY=6-2 bash ci/e2e.sh browser e2e/art.spec.js > <scratch>/impl-6-2/art.txt 2>&1; echo rc=$?` -- expected: pass (DW-176).
- (once, last, no `ocr-*` stack up) one call each: `bash tests/ci/content-guide.test.sh`, `bash tests/ci/season-dataset.test.sh`, `bash tests/ci/content-gate.test.sh`, `bash tests/ci/content-reload.test.sh`, `bash tests/ci/repo.test.sh`, `bash tests/ci/workflow.test.sh`, `bash ci/gate.sh paths`, `bash ci/local-paths.sh`, then `bash ci/gate.sh shell` -- expected: `rc=0`, `PASS`.
- Mutation lines (Rule 19). Apply each in a throwaway stack's copy, or put the repo file back byte for byte (`git status --short` unchanged). Planned:
  - AC1: give `supplier-wednesday` a `{lot}` in a scratch copy, so `TestNoLotIsNamedByItsId` goes red; drop `expiry-wednesday`, so `TestEachDayHasItsScenes` goes red.
  - AC2 / DW-145: remove the new check's call, so `ContentLoader.TestALaterEffectMustFallDueInTheSeason` goes red; on the stack, swap the order of scenes 2 and 3 in the installed `season.json`, so the reload's play-through reports `supplier-tuesday-rushed-again` unreachable.
  - AC3: keep scene 10 in the cut copy, so `RushWeekCut` goes red.
  - AC4: double one scene's stakes text in a scratch copy, so `TestOneGamePlaysInAboutTenMinutes` goes red.
  - AC5: put back HEAD's fixture report, so `ci/gate.sh content` goes `FAIL`.

**Manual checks:**
- Read every scene for plain US English, US spellings, no real company or person, and no claim beyond what the verbs do.
- The lead's smoke plays one game in a browser and records the minutes (AC4).

## Auto Run Result

Status: ready-for-dev
Blocking condition: none
