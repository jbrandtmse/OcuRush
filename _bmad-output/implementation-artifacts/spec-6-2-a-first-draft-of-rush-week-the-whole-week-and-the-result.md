---
title: "Story 6.2: A first draft of Rush Week, the whole week and the result"
type: 'feature'
created: '2026-12-10'
status: 'done'
baseline_revision: '12cb615fa9b8e8724615137e1e33fe0f596a7489'
baseline_commit: '12cb615fa9b8e8724615137e1e33fe0f596a7489'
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
- `src/OcuRush/Test/RushWeekContent.cls` (new, pure, batch 1; reads only through `Loader.Load` on `Config.Root()`'s `content/`) -- `TestEachDayHasItsScenes` (read from each scene's `day-at-least`/`day-at-most` conditions in the accepted copy; a gated scene is not a catch-all): on each day, each kind that has a scene allowed has exactly one allowed scene whose only conditions are day conditions. Days 1-3 allow supplier and expiry scenes, and a humidity scene too, because live weather can be damp on any day (AD-16, AD-14). Days 4-5 allow supplier and humidity scenes and no expiry scene. [AMENDED 2026-12-11, rework 1, lead ruling: was "Days 1-3 allow supplier and expiry scenes and no humidity scene"; CR-1 HIGH] Every scene is allowed on at least one day. `TestNoLotIsNamedByItsId`: no situation, stakes, recommendation, label, outcome or overnight line holds `{lot}` or `{nextLot}`. `TestEveryChoiceMatters`: each scene has options with pairwise different effect lists and at least one non-empty. The season holds at least one later effect and two `option-chosen` gates. `TestOneGamePlaysInAboutTenMinutes`: the Design Notes estimate lies in 7 to 13 minutes, and its message prints the minutes. -- AC1, AC2, DW-175.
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

### Review Findings

Code review 2026-12-11 (full; layers blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor). Fields: severity / fix-risk / footprint / spec-status.

- [x] [Review][Decision] HIGH: Rush Week stalls in live weather on a damp Monday to Wednesday [content/rush-week/scenes/humidity-thursday.json:3] — high / med (content edit, one test assertion, both reports regenerated) / in-story / spec-bound (Tasks: `TestEachDayHasItsScenes` "Days 1-3 allow ... no humidity scene"; Design Notes rows 10-12). The `local` and `demo` profiles play Rush Week (`Installer.SEASONS`) in live weather when the forecast service resolves (`Installer.StepWeather`). A live forecast kept at the new game covers game days 1 to 6 (`Weather.Covers`), and `Humidity.Detect` raises an event on any day whose peak reaches 88. The draft allows humidity scenes only on days 4 and 5, so `Advance.Events` refuses days 1 to 3 with "matches no scene ... so the day was not advanced", and every retry reads the same reading. Probe on `ocr-6-2cr-probe` (Detect with peak 93, then Events): days 1, 2 and 3 give no match, day 4 gives `humidity-thursday` and day 5 `humidity-friday`. The recorded December samples peak at 93 and 82, so a damp weekday is common (inference). Neither gate sees this: loader check 10 covers only kinds that have a scene that day, and the play-through runs recorded weather (AD-7). This breaks AD-16 ("Prevents: a day blocked forever") and AD-14 (live weather is a contest task). The 6.1 copy's unbounded `humidity-damp-air` covered every day. The implement review's `[false]` reject of "a day with no scene of a kind would stall the advance" was wrong. Resolved by best judgment (the spine is the contract): fix it in the rework. Recommended fix: drop `day-at-least 4` from `humidity-thursday`, so it is the humidity catch-all of days 1 to 4 and is reached on Thursday in recorded play. Change `humidity-friday-dried`'s "ran yesterday" to "ran earlier this week". Change `TestEachDayHasItsScenes`'s days 1 to 3 kinds to allow humidity, keeping its "own scene" check on the kinds of each part of the week. Make the "Cutting days" wording right for `humidity-thursday`. Regenerate the Rush Week report. Needs the lead's Rule 5 amendment of the two spec clauses first.
- [x] [Review][Patch] MED: AC1's "each day shows its own scene" had no pinning assertion [src/OcuRush/Test/RushWeekContent.cls:92] — med / low / in-story / clear (verification-gap). A catch-all could serve two days with every test green: shown with the original class, which stayed 4 of 4 with `supplier-wednesday` dropped and `supplier-tuesday` widened to day 3. `TestEachDayHasItsScenes` now asserts that no catch-all of a kind serves two days of the part of the week that raises that kind (mutation under `## Verification`).
- [x] [Review][Patch] MED: AC5's unit batches, install test and `art.spec.js` ran before the review-pass patches [spec `## Verification`] — med / low / in-story / clear (blind-hunter, acceptance-auditor). The changed callers of `ContentCopy` were rerun, and the stage prompt gives the rest to the lead's fresh check. The rework that the HIGH opens must rerun AC5's batches on its own final tree. DW-201 itself is delivered: the 723-of-723 run on fresh `ocr-6-2-f1` ran on a tree that holds 6.1's final `PlayThrough.DayFault` and `Loader.CheckSeason`.
- [x] [Review][Defer] MED: no per-day loader check that a kind an event can raise on a day has a scene that day [src/OcuRush/Content/Loader.cls:1243] — med / high / in-story / clear — deferred: DW-207 `escalated owner=burndown`. A per-day guard refuses `fixture-3day` as designed: it has a day-3 sample and its humidity scene is bounded to day 2 (probe: day 3 damp gives no match; theoretical, since only the recorded `test` profile plays the fixture). A day-3 scene would be unreachable in the recorded play-through. Guide check 10 says "so that no event can match no scene" (`docs/content-guide.md:450`).
- [x] [Review][Patch] LOW (Fix Pack): texts claim more than the verbs do [content/rush-week/scenes/supplier-tuesday-rushed-again.json:40] — low / low / in-story / clear (acceptance-auditor, reviewer). `tuesday-hold-off` "You stop paying for rushes." has no effect, and Wednesday can rush again. `expiry-tuesday` recommends "Sell what you can and write off the rest", which no option does. `friday-stop-drying` "nothing is spent today" is shown on the day Thursday's overnight fee is booked (`humidity-friday-dried.json:36`). `humidity-friday` "or accept the risk" names a risk that no verb or world step applies (`humidity-friday.json:16`).
- [x] [Review][Patch] LOW (Fix Pack): a verb that takes no `after`, given an `after` past the end, gets two faults at one path [src/OcuRush/Content/Loader.cls:1260] — low / low / in-story / clear (edge-case-hunter, acceptance-auditor). `CheckEffect`'s "does not take the parameter" and `CheckLaterInSeason`'s "would fall due" both land at `.after`. Skip effects whose verb is not in the vocabulary's `later.verbs`, and add a row that expects one fault. The Loader change moves `engineHash`, so both reports are regenerated in the rework.
- [x] [Review][Patch] LOW (Fix Pack): `CheckLaterInSeason`'s whole-number guard is not pinned [src/OcuRush/Content/Loader.cls:1260] — low / low / in-story / clear (verification-gap). Add an `after: 1.5` row on a scene allowed on the last day that expects one fault, in the same table as the item above.
- [x] [Review][Patch] LOW: the "gated, unbounded days" row gated `w-a` on its own option [src/OcuRush/Test/ContentLoader.cls:1213] — low / low / in-story / clear (blind-hunter). It is now gated on `w-c-b`. `ContentLoader` 24 of 24 on `ocr-6-2cr-probe`.
- [x] [Review][Patch] LOW: draft marker in `RushWeekContent`'s class doc [src/OcuRush/Test/RushWeekContent.cls:1] — low / low / in-story / clear (acceptance-auditor). "the Rush Week draft" is now "Rush Week".
- [x] [Review][Patch] LOW: `RushWeekContent.Allowed` and `OnlyDayConditions` hard-coded the day-condition names [src/OcuRush/Test/RushWeekContent.cls:38] — low / low / in-story / clear (acceptance-auditor; Rule 2, siblings `Loader.DayAllowed`/`OnlyDayConditions`/`DayBound` and `Engine.Scenes.Holds`). They now read the vocabulary's `day` bound (`DayBound`), as the loader and the engine do. Reason for the copy: they read the accepted `Scene` objects, which no sibling reads (the loader's helpers are private and read raw JSON), and a test oracle stays independent of the loader it checks. `RushWeekContent` 4 of 4.

Rejected:
- `low` (blind-hunter, edge-case-hunter) `ci/gate.sh`'s later check passes a row with no numeric `applied` or one that jq cannot read: `PlayThrough.LaterReport` always writes a number, and a guard adds branches. It becomes real if the report's writer changes.
- `low` (blind-hunter) the guide does not explain the gate's later-row line: the loader's check 11 refuses such content first, and the line names the season and the option.
- `low` (blind-hunter) "Cutting days" leaves out the later-effect rule: "Later verbs" and check 11 give it, and the fault names the fix.
- `false` (blind-hunter) "The 6 only sizes those jobs" claims too much: with one scene per kind and three kinds, no other use of the value binds.
- `low` (blind-hunter, edge-case-hunter) `ContentCopy` and `RushWeekCut` go on after a failed precondition and end in an error: the test is red either way, the first failed assertion names the cause, and a guard adds branches.
- `low` (blind-hunter, verification-gap) `later_agrees` skips "On day " and greps a vacuous `after`: the three distinctive pieces can fail (recorded mutations), and drift in the first two words is unlikely.
- `false` (blind-hunter) `CHOICEMINUTES`'s comment is wrong: it gives 15 s as 0.25 of a minute, and the third of a minute a day is in the method's doc.
- `low` (blind-hunter, edge-case-hunter, acceptance-auditor) the implement results say "advanceToReady passes the 2 s target" (the reports hold 2.464 s and 2.164 s), and the triage counts are off: the fix edits the spec under review. The rework's results replace these lines.
- `false` (blind-hunter, verification-gap) QA's `season-dataset.test.sh` edit is uncommitted: it is in scope, and the lead commits it.
- `false` (verification-gap) AC4's hand-played time is not recorded: AC4 gives it to the lead's smoke.
- `low` (acceptance-auditor) `expiry-wednesday` has no option with a later-day consequence: Design Notes row 9 decides it for the three-day cut (spec-bound).
- `false` (acceptance-auditor) the install test ran as `ocr-gate-install`: a process note in the cycle log, and the stack removed itself.

Code review 2026-12-11, rework 1 re-review (full; layers blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor; diff `12cb615..HEAD`). Fields: severity / fix-risk / footprint / spec-status.

Previous round's open items:
- [x] CR-1 HIGH closed. Damp air has a catch-all on every day: `humidity-thursday` (`day-at-most 4`), then `humidity-friday-dried` or `humidity-friday` (`day-at-least 5`). Supplier has one on each of days 1 to 5. Expiry has scenes on days 1 to 3 only, and no expiry event can come on day 4 or 5. Probe on `ocr-6-2cr2-cg`: the kit's lots cross the line on days 1 to 3 only (none expires on January 7 or 8, 2027), and every part's shelf life is 38 days or more, so no landed lot crosses before day 6. The recorded week is unchanged: both regenerated reports keep round 1's scores and each scene's played count (`humidity-thursday` 5, on day 4). The stall assertion can fail: the rework's two mutations show it.
- [x] AC5 on the final tree: recorded under `## Verification`. This review also ran `RushWeekContent ContentLoader` from HEAD on a fresh `ocr-6-2cr2-unit` (28 of 28), and `ci/gate.sh content` on HEAD (PASS).
- [x] The four texts now claim only what their options do. Two more of the same kind are patched below.
- [x] A non-later verb with `after`, and `after: 1.5`, each give one fault at `.after`. `AssertFaults` checks the exact count, and both rows have a recorded mutation.
- AC4's estimate is a faithful reading of the AC, not a looser test. It counts the designed week. `WeekKinds` reads the same scenes as before the ruling, the band and the constants are unchanged, and longer text still turns the test red. The Design Notes' estimate paragraph still says "each kind ... allowed that day"; the lead may mark it amended. That is a spec edit, so this review did not make it. The live-weather worst case is DW-208.
- `thursday-damp-wait`'s "this choice costs nothing" is true on each of days 1 to 4: the option has no effect.

- [x] [Review][Patch] LOW: option outcomes claimed a whole day's spending [content/rush-week/scenes/supplier-tuesday-rushed-again.json:40, content/rush-week/scenes/humidity-friday.json:44] — low / low (text; the Rush Week report regenerated) / in-story / clear (blind-hunter, edge-case-hunter, acceptance-auditor). `tuesday-hold-off`'s "You pay no fee today" is false in live weather on a damp Monday or Tuesday, when a `dry-lot` fee lands on day 2. `friday-damp-wait`'s "nothing is spent today" is false after a Friday rush or reorder, in recorded weather too. Both now say "this choice costs nothing", as `thursday-damp-wait` does.
- [x] [Review][Patch] LOW: `humidity-friday-dried` assumed the dehumidifiers were still on [content/rush-week/scenes/humidity-friday-dried.json:20] — low / low / in-story / clear (edge-case-hunter). When `thursday-damp-dry` was chosen only on days 1 to 3, "Keep the dehumidifiers running" and "Switch them off" spoke of machines that stopped days earlier. The new text is "Run the machines only while the damp lasts.", "Run the dehumidifiers today", "Do not run them today" and "The dehumidifiers do not run today, and this choice costs nothing."
- [x] [Review][Patch] LOW: `expiry-tuesday`'s recommendation listed the options and recommended nothing [content/rush-week/scenes/expiry-tuesday.json:20] — low / low / in-story / clear (blind-hunter). It now reads "Clear what you can today: a kept lot loses a quarter of its units tomorrow." (`tuesday-lot-keep`: write-off-lot, share 25, after 1).
- [x] [Review][Patch] LOW: "Cutting days" gave a circular reason for removing `humidity-thursday` [docs/content-guide.md:492] — low / low / in-story / clear (blind-hunter). It now gives the real reason: in a three-day season the scene's latest day is day 3, and `thursday-damp-dry`'s later effect would fall due on day 4, which `CheckLaterInSeason` refuses. The Design Notes give the old reason for the cut edit; that is the spec's text and is not edited here.
- [x] [Review][Patch] LOW: `CheckLaterInSeason`'s doc said "one bad after is one fault" [src/OcuRush/Content/Loader.cls:1240] — low / low / in-story / clear (edge-case-hunter). That is false in two cases. `sell-lot` with `after: 1.5` draws two faults, one from the schema walk and one from `CheckEffect`. An unknown verb's `after` draws no fault. The doc now says that the other checks fault such an effect and this check adds none. Both reports were regenerated, because the change moves `engineHash`.
- [x] [Review][Patch] LOW: `TestEachDayHasItsScenes`'s doc said "no day can stall in live weather" [src/OcuRush/Test/RushWeekContent.cls:100] — low / low / in-story / clear (blind-hunter). It now says "no day stalls in live weather on a kind the season's rules can raise".
- [x] [Review][Patch] LOW: `docs/season-dataset.md` said no day raises more than two scenes [docs/season-dataset.md:47] — low / low / in-story / clear (acceptance-auditor). In live weather, a damp Monday, Tuesday or Wednesday raises three. It now says "no day raises more than three scenes, one of each kind, and no day of the recorded week more than two."
- [x] [Review][Patch] LOW: AC1's "own scene" mutation line predated the rework's change to the test [spec `## Verification`] — low / low / in-story / clear (verification-gap). The mutation was rerun on the reworked class; its line is below.
- [x] [Review][Defer] LOW: a live-weather game that is damp on Monday to Wednesday estimates 13.3 minutes, over AC4's 13 [src/OcuRush/Test/RushWeekContent.cls:227] — low / med / in-story / clear (blind-hunter, edge-case-hunter) — deferred: DW-208, `wontfix-accepted`, reopened if the AC4 smoke or a hand-played live-weather game takes over 13 minutes.
- [x] [Review][Defer] MED: the guide's check 10 says that no event can match no scene, and nothing tells an author that a kind live weather raises needs a catch-all on every day [docs/content-guide.md:450] — med / high / in-story / clear (blind-hunter) — deferred: occurrence on DW-207 (`escalated owner=burndown`).

Rejected:
- `low` (acceptance-auditor, blind-hunter) the Design Notes' estimate paragraph was not amended for `WeekKinds`: the filter is a faithful reading of AC4 (above), and the fix is an edit to the spec under review.
- `false` (acceptance-auditor) the rework makes the AC4 test more tolerant: it reads the same scenes of the designed week as before the ruling, with the same band.
- `false` (edge-case-hunter) an expiry crossing on day 4 or 5 stalls Rush Week: the probe above shows that none can occur. The general loader gap stays with DW-207.
- `false` (blind-hunter) no gate plays damp air and an expiry scene on the same day: `fixture-3day` raises both on day 1 of every game, and the lot verbs take only the units left (`SellLot.Lines`).
- `false` (verification-gap) the oracle's `rules.slip` line can never fail: the assertion it feeds fails when a supplier catch-all is missing (the own-scene mutation), and the line takes effect for a week whose `WeekKinds` leaves supplier out.
- `false` (acceptance-auditor) hermeticity was not rerun: the two changed classes ran in forward order (fresh `ocr-6-2r-f1`, and `ocr-6-2cr2-unit` here) and in reverse (28 of 28), and the other classes are unchanged.
- `false` (acceptance-auditor) the rework's two result sections contradict each other: one covers the loop on `u1`, the other the once-only commands.
- `false` (edge-case-hunter, blind-hunter) the Auto Run Result covers only rework 1: Rule 14 says that a rework pass's result covers only that pass.
- `false` (edge-case-hunter) `baseline_commit` lost the story's base: it holds the pass's baseline by design, and the story base is in the cycle log.
- `low` (verification-gap) AC1's art ids and option count, and AC2's result score and busiest day, have no `mutation:` line: this is outside the rework, and round 1 settled the art check.
- `low` (acceptance-auditor, blind-hunter) the spec's Always clause "No day raises all three" is unqualified, and its Summary calls the non-whole skip new: both are spec edits, and the lead's ruling scopes U-135 to the recorded week. `docs/season-dataset.md:62` describes the measured recorded week and is accurate.

## Spec Change Log

- 2026-12-11, rework 1 (lead): CR-1 HIGH, Rush Week stalls on a damp Monday to Wednesday in live weather (AD-16, AD-14). Ruled (decide; the spine is the contract, comply first): `humidity-thursday` is allowed on days 1-4; the Tasks line for `TestEachDayHasItsScenes` and Design Notes row 10 are amended in place. The recorded week's shape (U-135) is unchanged. Open items: the unchecked `[Review]` items under `### Review Findings`.

## Review Triage Log

### 2026-12-11 - Review pass
- verdicts: 29 findings - high 0, medium 2, low 24, false 3, maybe-false 0 (the ten intent-alignment rows are descriptive and graded low, no defect)
- findings:
  - `[medium]` `patch` (blind-hunter, edge-case-hunter, verification-gap) the "bounded" row of `TestALaterEffectMustFallDueInTheSeason` used `day-at-least 5` with `day-at-most 4`, which no day allows, so it passed through the skip of a never-allowed scene and did not pin the bound -- the row is now `day-at-most 4` with `after 1` (accepted), and a row `day-at-most 4` with `after 2` is refused at day 4; mutation `>` to `>=` in `CheckLaterInSeason` turns the "bounded" row red
  - `[low]` `reject` (blind-hunter) the estimate band 7 to 13 is weak against a one-scene edit (AC4's mutation doubles all twelve scenes) -- the band and the longest-scene method are the spec's Design Notes decision, spec-bound
  - `[low]` `patch` (blind-hunter, edge-case-hunter) `GameCase.ContentCopy(id)` went on to an undefined season after a failed load -- it now returns the scratch folder after the failed assertion
  - `[low]` `patch` (blind-hunter, edge-case-hunter, verification-gap) `RushWeekCut` compared against a literal 12 scenes -- the count is read from the copied season file before the cut
  - `[low]` `reject` (blind-hunter) weekday and share words in the texts are not tied to the conditions -- the week's shape is fixed (U-135), no harm is reachable in this season, and the cut removes the scenes it would matter for
  - `[low]` `reject` (blind-hunter) `wednesday-lot-keep` and the Friday truck options look dominant -- the table of Design Notes fixes these options and effects (a first draft for the owner's rewrite)
  - `[low]` `reject` (blind-hunter) `supplier-tuesday-rushed-again` warns of a habit while its rush fee (8) is under the regular one (12) -- flavor text that claims no verb behavior, the fee is the table's, and a text edit would change the folder hash and the committed reports for no player harm
  - `[low]` `reject` (blind-hunter) the guide lists weather as check 12 while `Run` reads samples before `CheckDays` -- the order was already inexact before this story (weather was item 11 after the days checks), and the new item is in its right place against the days checks
  - `[false]` `reject` (blind-hunter) the guide does not say a gated scene is bounded by the season's last day -- the "Later verbs" sentence says it in as many words
  - `[low]` `reject` (edge-case-hunter) a scene that no day allows is skipped by `CheckLaterInSeason` -- the doc comment states it and the play-through faults a scene that never occurs
  - `[false]` `reject` (edge-case-hunter) a day with no scene of a kind would stall the advance -- check 10 (a catch-all on each day of each kind that has a scene) and the 5-game gate cover it, and the week's shape is 6.1's
  - `[low]` `reject` (edge-case-hunter) the awk and head reads in `content-guide.test.sh` could miss a `#` line or a split sentence -- hypothetical for the guide as written; a guard would be more code than the risk
  - `[medium]` `patch` (verification-gap) nothing enforced AC2's "every later effect applied in some game": the gate read no `later` row, so a report with `applied 0` (the DW-145 symptom) still passed -- `ci/gate.sh content` now fails a season whose report has a `later` row applied 0, naming the season and the option, and `content-gate.test.sh` has a failing and a passing case; mutation `applied == 0` to `applied == -1` turns the new test red
  - `[low]` `patch` (verification-gap) `RushWeekContent.TestEveryChoiceMatters` had no `mutation:` line -- written (below)
  - `[false]` `reject` (verification-gap) `art.spec.js` has no `mutation:` line -- the story adds no change to that test; it was pinned by 6.1
  - `[low]` `patch` (verification-gap) AC3's mutation went red at the loader, so the reload half of `TestThreeDaysLoadAndPlay` had no shown red -- a second mutation is written (below)
  - `[low]` `reject` (verification-gap) the DW-145 mutation shows the check can fail, not that it protects a Rush Week effect -- the swap-of-scenes mutation on the stack and the new gate check cover the protected effects
  - `[low]` `reject` (verification-gap) every fault path in the new test is at option 0, effect 0 -- an index swap is unlikely and a case with a second option adds fixture code
  - `[low]` `reject` (intent-alignment) the diff implements the content-and-engine reading; rendered text and a player's view are not asserted by a unit test -- the gate plays the week and the lead's smoke reads it (AC4); no divergence to act on
  - `[low]` `reject` (intent-alignment) DW-145's behavior (a later effect applied) was shown only by the committed report -- closed by the gate check patched above (shared root cause with the medium row)
  - `[low]` `reject` (intent-alignment) the three-day cut is a test on a scratch copy and a guide section, not a committed folder -- the spec decides it (AC3, "the cut edit")
  - `[low]` `reject` (intent-alignment) the three expiry scenes share one situation line, and the two damp-air scenes nearly share theirs -- the slots differ by day and the stakes and recommendations are day-specific; a first draft for the owner's rewrite
  - `[low]` `reject` (intent-alignment) DW-201 has no repository counterpart outside the spec's results -- DW-201 asks for a recorded re-run, which the Verification holds
  - `[low]` `reject` (intent-alignment) the estimate test counts template words, not rendered text -- the Design Notes decide the method
  - `[low]` `reject` (intent-alignment) the loader check works from day conditions alone and not from the days the weather raises a scene -- the Design Notes decide it (static, conservative)
  - `[low]` `reject` (intent-alignment) the fixture's played paths are evidenced by unchanged taken counts, with timing numbers changed -- the counts are what the Matrix row names
  - `[low]` `reject` (intent-alignment) no unit test plays the full Rush Week -- the content gate and the install test do, by design
  - `[low]` `reject` (intent-alignment) the cut edit also removes `rules.humidity` -- the Design Notes name this edit, and the guide says so
  - `[low]` `reject` (intent-alignment) `TestEachDayHasItsScenes` does not require every scene to carry a day condition -- the spec words it as one catch-all per kind and day, which it pins

### 2026-12-11 - Review pass (rework 1, follow-up pass)
- verdicts: 20 findings - high 0, medium 1, low 19, false 0, maybe-false 0 (the eight intent-alignment rows are descriptive and graded low, no defect; a finding that two layers reported is one row)
- findings:
  - `[low]` `reject` (blind-hunter, edge-case-hunter) `friday-damp-wait` still says "nothing is spent today" -- `humidity-friday` is reached only when `thursday-damp-dry` was never chosen, and `dry-lot` is the only verb with a fee on a later day, so no fee is booked on that path; a text edit would change the folder hash and both reports for no player harm
  - `[low]` `reject` (blind-hunter) `humidity-thursday` and its option ids still say Thursday on days 1 to 4 -- the scene and option ids are final (Design Notes) and the lead's ruling names the id
  - `[low]` `reject` (blind-hunter, edge-case-hunter, verification-gap) days 1 to 3 of `humidity-thursday` are never played -- the recorded weather is dry then (AD-7), the verbs are the ones played on day 4, and a forced-weather play-through is wider than the open items; the structural test is the ruling's
  - `[low]` `reject` (blind-hunter, verification-gap) the stall guard lives in the test, not the loader -- carried: DW-207 (a per-day loader check, `escalated owner=burndown`)
  - `[low]` `reject` (blind-hunter, edge-case-hunter) expiry on days 4 and 5 can match no scene -- same root cause as DW-207 (a per-day check of the kinds an event can raise), and the season's rules raise no expiry event
  - `[low]` `reject` (blind-hunter) `docs/season-dataset.md` says no damp-air scene comes on days 1 to 3 -- it describes the recorded sample, which is dry then, and says so in the sentence
  - `[low]` `patch` (blind-hunter) the comment of `RushWeekCut.Cut` names one direction of the loader's rule -- it now says the damp-air rule and the humidity scenes are each required with the other (checked against `Loader`)
  - `[low]` `reject` (blind-hunter) the reports' timings moved between runs -- a regenerated report, as the story requires
  - `[medium]` `patch` (verification-gap) the rules-derived stall assertion could not fail on its own: its kinds were a subset of the hard-coded `tOwn` -- `tOwn` is now built from `WeekKinds` and the kinds `rules.slip` and `rules.humidity` raise, and the redundant loop is removed; mutations: `day-at-least 4` put back and the `rules.humidity` line removed from the test each turn it red
  - `[low]` `patch` (verification-gap) `WeekKinds` and the `tOwn` literal repeated the week's shape -- closed by the same patch (one source)
  - `[low]` `reject` (verification-gap) the `WeekKinds` filter of the estimate is pinned by a 13.3 against 13 margin -- the band is the Design Notes' decision (spec-bound), as in the first review
  - `[low]` `reject` (verification-gap) `RushWeekContent` reads the installed copy -- the existing design; the fresh-stack unit run covers the repo files
  - `[low]` `reject` (intent-alignment) A: "no day raises all three" is held by the designed week, while days 1 to 3 allow damp air -- the lead's ruling (spec change log), live weather can be damp on any day
  - `[low]` `reject` (intent-alignment) B: the check skips non-later verbs and non-whole `after` values -- the open Fix Pack items ask for it
  - `[low]` `reject` (intent-alignment) C: unit tests pin the content, and the hosted gate plays it -- by design; both ran on the final tree
  - `[low]` `reject` (intent-alignment) D: the cut edit grew by one scene, `humidity-thursday` -- the guide and `RushWeekCut` agree and no class changed
  - `[low]` `reject` (intent-alignment) the new loader rows go beyond the matrix's rows -- the open Fix Pack items name them
  - `[low]` `reject` (intent-alignment) the diff alone does not show the gate rerun -- the report hashes and the Verification results show it
  - `[low]` `reject` (intent-alignment) DW-201 is a process item -- rerun in this pass (723 of 723)
  - `[low]` `reject` (intent-alignment) the cut-playing test is unchanged -- it already removed `humidity-thursday`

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
| 10 | `humidity-thursday` | humidity, day-at-most 4 (days 1-4: live weather can be damp before Thursday; the recorded week is damp on day 4 only) [AMENDED 2026-12-11, rework 1, lead ruling; was "day 4 only"] | `thursday-damp-dry`: dry-lot fee 2 + dry-lot fee 1 after 1 + overnight; `thursday-damp-sell`: sell-damp-lot share 50 price 70; `thursday-damp-wait`: none |
| 11 | `humidity-friday-dried` | humidity, day-at-least 5, option-chosen `thursday-damp-dry` | `friday-keep-drying`: dry-lot fee 1; `friday-stop-drying`: none |
| 12 | `humidity-friday` | humidity, day-at-least 5 | `friday-damp-dry`: dry-lot fee 2; `friday-damp-sell`: sell-damp-lot share 50 price 65; `friday-damp-wait`: none |

"Day *d* only" is `day-at-least d` with `day-at-most d`. Moods are the writer's choice. No overnight line names `{lot}`. The coverage is planned as three greedy games plus targeted games for the two gated scenes, at most about 7 games. A run over 10 games, or over 240 s of search, means the gating is too wide, and the gated scenes are trimmed first. The verbs on these paths are the ones the 6.1 gate took on every day with the slip range and good-lot checks green, so no path should leave the range (the gate decides).

**The cut edit (AC3)**, the smallest content edit: `days` and `design.weather` cut to the first three; scenes 5, 6, 10, 11 and 12 removed from `scenes` and `scenes/`; `rules.humidity` removed, because the loader requires a humidity scene for that rule. Everything else is kept, including the late trucks due after day 3 (they never land in a three-day game). If the loader or the play-through needs another content edit, record it here and in the guide. If it needs a class change, the AC fails: HALT `blocked`.

**The ten-minute estimate (AC4; decided in-stage):** for each day and each kind the designed (recorded) week raises that day, take the longest scene allowed that day [AMENDED 2026-12-11, rework 1, lead, after CR-2: was "each kind, take the longest scene allowed that day"; see the rework 1 note below and DW-208]. Count the words of its situation, stakes, recommendation and every option's label and outcome, with a slot counted as one word. Minutes = words / 200 + 0.25 × scenes + days / 3 (reading at 200 words a minute, 15 s a choice, 20 s an advance and its board). Aim for about 90 to 120 words a scene.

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

**Implement-stage decisions.**
- No fee, share or price of the table was retuned: every figure of "The draft" is as written, and the gate took every path with the slip range and good-lot checks green.
- `CheckLaterInSeason` skips an `after` outside the limits of the type `days`: `CheckLater` already faults it, so one bad value is one fault (the `after 8` row of `TestALaterEffectIsChecked` keeps its one fault).
- `GameCase.ContentCopy` takes an optional season id (extended, not copied): `RushWeekCut` copies `rush-week` from the installed folder through `Loader.Load` while the fixture stays active. `ContentLoader.LaterFiles` is a season of eight days with its scene on day 1 only, so a later effect of 1 to 7 days falls due inside it.
- The loader list in the guide gains item 11 (later effects) and the weather item becomes 12. The AD-6 "it checks at least" list (Content files convention) is the lead's to extend under Rule 20.
- The estimate (AC4, `RushWeekContent.TestOneGamePlaysInAboutTenMinutes`) reads 10.5 minutes: 1264 words over the longest scene of each kind on each day, 10 scenes, 5 days. The hand-played minutes are the lead's smoke (not measured here); the install's warm game played Rush Week in 26.1 s.
- Rework 1: the estimate (AC4) reads the longest scene of each kind that the designed week raises on a day (`RushWeekContent.WeekKinds`: supplier and expiry on days 1 to 3, supplier and damp air on days 4 and 5), not every kind allowed that day. `humidity-thursday` is allowed on days 1 to 4 for live weather, but the designed game never raises damp air before Thursday. The estimate reads 10.6 minutes (1278 words, 10 scenes, 5 days). `TestEachDayHasItsScenes` takes as its oracle the day's kinds of the week plus the kinds the season's rules can raise (`rules.slip` supplier, `rules.humidity` damp air).
- The Matrix row for the spec's own `## Verification` first bullet named the absolute working directory, which `ci/local-paths.sh` refuses in a tracked file; it now says "the working directory the lead passes".

**Governing ADs:** AD-4 (a season is content, and cutting days is a content edit), AD-6 (one loader, closed vocabularies; the new check is one more "it checks at least" item, which the lead may add to the Content files convention under Rule 20), AD-7 (the gate, the reports, the hashes), AD-16 (first match in declared order; a catch-all per day and kind), AD-17 (limits unchanged), AD-11 (art ids from the catalog), AD-19 (deterministic games), AD-12 (throwaway stacks), AD-15 (unchanged; 6.2b). Conventions: Content files (later effects, U-16), Public text.

**Consumes / Consumed-by (Rule 1/2).** No new service. Extends `Loader.CheckDays`/`DayAllowed` (no copy), `GameCase.ContentCopy`/`RestoreFixture`, `SeasonReload.ReloadSeasonReport` and `EditedCopy`'s edit-a-copy pattern (`RushWeekCut` reuses them), and `Loader.Load` (`RushWeekContent`). Consumers of the content and the check, tested against a real instance: `ci/content-gate.sh` and `Installer.ReloadSeason` (Matrix rows "The draft plays" and "Three-day cut"), the install's warm game (`ci/install-test.sh`), and the amd64 workflow's Rush Week gate. Consumed by 6.2b (timings on this content), Epic 7 (dashboard on Rush Week) and Epic 8 (README).

## Verification

Run from the repository root. First check that `git rev-parse --show-toplevel` equals the working directory the lead passes (an absolute path, not written here).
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

**Results (implement pass).**
- Gate numbers, both seasons, from the final tree on fresh `ocr-6-2-cg` (first run green for each; no gate run was red, no image build failed, no limit was raised):
  - fixture-3day: pass, covered, 3 games, 62.3 s; advanceToReady max 2.164 s (target 2, limit 4); clickToApplied max 0.309 s (0.5, 1); reset max 0.303 s (1, 2); taken counts as committed (whole-lot 3, short-dated 6, late-truck 6, damp-air 3), later rows applied 1 and 1.
  - rush-week: pass, covered, 5 games (limit 10), 89.4 s (limit 300); advanceToReady max 2.464 s (game 3, day 5); clickToApplied max 0.303 s (game 4, day 2, `supplier-tuesday`); reset max 0.334 s; 25 advances, 50 clicks, 5 resets; all 12 scenes seen with every option taken (0 untaken), `unreachable` empty, later rows applied: `monday-lot-keep` 1, `tuesday-lot-keep` 1, `thursday-damp-dry` 2; scores 93854.85, 82442.2, 87613.6, 92097.3, 82174.62. The reload runs gave advanceToReady 2.144 s (u1) and 2.313 s (cg), clickToApplied 0.309 s and 0.304 s, reset 0.368 s and 0.336 s. `bash ci/gate.sh content` gives `PASS content`.
  - advanceToReady maxima (2.164 s and 2.464 s) are over the 2 s target and inside the 4 s limit on both seasons (input for 6.2b).
- Estimate: 10.5 minutes (1264 words, 10 scenes, 5 days).
- Unit totals on fresh `ocr-6-2-f1`: declared 723, run 723, passed 723, failed 0 (batches 1 to 7: 129, 53, 52, 33, 66, 7, 15; 50 single classes; `LaterScene` 4 and `BoardScene` 2 by method, each "All PASSED"). Hermeticity on fresh `ocr-6-2-f2`, forward and reverse, `ContentLoader`, `RushWeekContent`, `RushWeek`, `RushWeekCut`, `PlayThrough`, `SeasonReload`, `PlayThroughFiveDay`, `Advance`: all green both ways.
- `ci/install-test.sh`: rc 0, "install-test: ok", warm game of rush-week in 26.1 s (it ran as `ocr-gate-install`, its default name, because `OCR_STORY_KEY` was not set; it removed itself). `OCR_STORY_KEY=6-2 bash ci/e2e.sh browser e2e/art.spec.js`: 38 passed. Shell: `content-guide` 84, `season-dataset` 21, `content-gate` 81, `content-reload` 29, `repo` 46, `workflow` 33 passed; `ci/gate.sh paths`, `ci/local-paths.sh`, `ci/gate.sh shell` pass.
- The harness moved any call past about 170 to 180 s to the background whatever `timeout` said; long runs were waited for in the same session.
- Mutation lines (Rule 19); each applied to a stack's copy (a `docker cp` of a scratch copy), the repo tree untouched, then put back and rerun green:
  - mutation: AC1: `{lot}` added to the stakes of `expiry-monday` (a `{lot}` in a supplier scene is refused by the loader first) -> `RushWeekContent.TestNoLotIsNamedByItsId` red; `expiry-wednesday` bounded to `day-at-most 2` so day 3 loses its expiry scene -> `RushWeekContent.TestEachDayHasItsScenes` red.
  - mutation: AC2 / DW-145: the call of `CheckLaterInSeason` removed from `Loader.Run` -> `ContentLoader.TestALaterEffectMustFallDueInTheSeason` red (the past-the-end and gated rows); scenes 2 and 3 swapped in the staged `season.json` -> the reload's play-through reports `supplier-tuesday-rushed-again` unreachable ("shadowed", rc 1).
  - mutation: AC3: `humidity-thursday` left out of `RushWeekCut`'s removed scenes (scene 10 kept) -> `RushWeekCut.TestThreeDaysLoadAndPlay` red (the loader: "Humidity scenes need a damp-air rule").
  - mutation: AC4: the situation, stakes and recommendation of all twelve scenes doubled -> `TestOneGamePlaysInAboutTenMinutes` red (13.4 minutes, 1852 words). Doubling one scene's stakes alone adds about 0.1 minute, so it cannot leave 7 to 13.
  - mutation: AC5: HEAD's fixture report put back -> `ci/gate.sh content` `FAIL content`; the regenerated report put back, `PASS content`.

**Results (review pass, patches).** The patches touch test classes, `ci/gate.sh` and its shell test only; no scene, no `src/OcuRush` non-test file and no report changed, so the reports' hashes stay.
- Rerun on a fresh `ocr-6-2-u1` (removed after): `ContentLoader RushWeekContent ContentReaders ContentVocabulary` 36 of 36; `RushWeekCut` 1 of 1; `PlayThrough` 10 of 10; `PlayThroughRun PlayThroughFault PlayThroughBoardFault` 16 of 16 (the classes that call `ContentCopy`). `tests/ci/content-gate.test.sh` 83, `content-guide` 84, `season-dataset` 21, `content-reload` 29, `repo` 46, `workflow` 33, all passed; `bash ci/gate.sh content` gives `PASS content`.
- The full 723-test batches, the hermeticity pass, both gates, the install test and `art.spec.js` ran before the review pass on the same scenes, reports and engine source (723 of 723 and green, above); they were not rerun after these test-only and gate-script patches (a risk for the lead's own run).
- mutation: AC2 / DW-145 (bound): `>` made `>=` in `CheckLaterInSeason`, compiled on the stack -> `ContentLoader.TestALaterEffectMustFallDueInTheSeason` red on the "bounded" row (also `TestALaterEffectIsChecked`, `TestFixtureIsAccepted` and three more); the original put back, `ContentLoader` 24 of 24.
- mutation: AC2 (later applied): `select(.applied == 0)` made `select(.applied == -1)` in `ci/gate.sh` -> `tests/ci/content-gate.test.sh` "fails a passing report whose later row was applied in no game" red (82 passed, 1 failed); the file put back by `cp`, 83 passed.
- mutation: AC1: the effects of the third option of `supplier-monday` set to the second's in the stack's installed copy -> `RushWeekContent.TestEveryChoiceMatters` red ("pairwise different effects"); the original put back by `docker cp`.
- mutation: AC3 (reload half): `RushWeekCut` made to reload a fresh uncut copy (`ContentCopy`) instead of the cut one -> `TestThreeDaysLoadAndPlay` red on "every game advanced through three days" and "no removed scene is in the report"; the class put back, 1 of 1.

**Results (QA pass).** Throwaway stack `ocr-6-2-qa-u1` (removed after; no `ocr-*` stack remains). Tests added or changed (QA):
- (QA) `tests/ci/season-dataset.test.sh`: `scene_limit_interim` and two scratch-copy cases pin the U-136 interim sentence of `docs/season-dataset.md` (the 6 only sizes the installer's jobs, only until the installer sizes them another way, not a choice of the week's design); 24 passed. No unit test was added, so the declared unit total stays 723.
- Reruns on the tree at HEAD: `ContentLoader` 24 of 24, `RushWeekContent` 4 of 4, `RushWeekCut` 1 of 1 (79 s); `RushWeekContent ContentLoader` and the reverse order each 28 of 28; `content-reload.sh rush-week` PASS (107 s) then `content-gate.sh rush-week` PASS (5 games, covered, `unreachable` empty, advanceToReady max 2.282 s, clickToApplied 0.269 s, reset 0.343 s; the regenerated report put back by `git checkout`); shell: `content-guide` 84, `content-gate` 83, `content-reload` 29, `season-dataset` 24; `ci/gate.sh shell` and `ci/gate.sh content` PASS; `ci/local-paths.sh` clean.
- mutation: AC2 (later applied, gate): `select(.applied == 0)` made `select(.applied == -1)` in `ci/gate.sh` -> `tests/ci/content-gate.test.sh` "fails a passing report whose later row was applied in no game" red (82 of 83); the check's `srcrc=1` made `true` -> the same case red; `ci/gate.sh` put back byte for byte.
- mutation: AC2 / DW-145 (bounded row): `>` made `>=` in `CheckLaterInSeason`, compiled on the stack -> `ContentLoader.TestALaterEffectMustFallDueInTheSeason` red on "bounded" (and five more tests: 5 of 24 failed); put back, 24 of 24.
- mutation: AC2 / DW-145 (too-late rows): the day loop of `CheckLaterInSeason` made to walk from day 1 up (the earliest allowed day, not the latest) -> `TestALaterEffectMustFallDueInTheSeason` red on "bounded, still too late" and "gated, unbounded days" (1 of 24); put back, 24 of 24.
- mutation: AC1: `{lot}` added to the stakes of `expiry-monday` in the stack's installed copy -> `RushWeekContent.TestNoLotIsNamedByItsId` red; `expiry-wednesday` widened to days 2 to 3 so day 2 has two catch-all expiry scenes -> `TestEachDayHasItsScenes` red ("day 2 has exactly one catch-all expiry scene"); the installed copy put back.
- mutation: AC3: `wednesday-lot-keep` given the later effect of `monday-lot-keep` in the stack's installed copy (it falls due on day 4, so a three-day cut must refuse it) -> `RushWeekCut.TestThreeDaysLoadAndPlay` red at the loader (the new later-effect fault at `expiry-wednesday.json $.options[2].effects[0].after`); the installed copy put back.
- mutation: AC4: situation, stakes and recommendation of all twelve scenes doubled in the installed copy -> `RushWeekContent.TestOneGamePlaysInAboutTenMinutes` red (13.4 minutes, 1852 words); put back, 4 of 4.
- mutation: U-136 sentence: "and only until the installer sizes them another way" deleted from `docs/season-dataset.md` -> `tests/ci/season-dataset.test.sh` "the page says the scene limit is only the installer's job sizing, for now" red; put back by `git checkout`.

**Results (code review).** Throwaway stack `ocr-6-2cr-probe` (removed after); the patched test classes were loaded onto it with `$System.OBJ.Load`. Reruns: `RushWeekContent` 4 of 4, `ContentLoader` 24 of 24.
- mutation: AC1 (own scene each day): in the stack's installed copy, `supplier-wednesday` was dropped from `scenes` and its file, and `supplier-tuesday` was widened to `day-at-most 3`. The class as built stayed green (4 of 4, the gap). The patched class went red: `RushWeekContent.TestEachDayHasItsScenes` "each day shows its own scene: no catch-all serves two days of its kind's part of the week" (3 of 4). The installed copy was put back by `docker cp` (sha256 equal to the repo's), then 4 of 4.

**Results (rework 1, implement).** Throwaway stack `ocr-6-2r-u1` (removed after; no `ocr-*` stack remains). The edited classes were loaded onto it with `$System.OBJ.Load` and the scene files copied into its installed `content/`; the repo tree was never mutated. No report was regenerated and none of the `(once)` commands ran (the lead's). No engine, composer, world-step, pool, AD-15 or AD-17 number changed and no limit was raised.
- Changes: `humidity-thursday` lost `day-at-least 4` (days 1 to 4); the texts of the Fix Pack row (`tuesday-hold-off` outcome, `expiry-tuesday` recommendation, `friday-stop-drying` outcome, `humidity-friday` recommendation) say only what the verbs do, `humidity-friday-dried` says "earlier this week", and `thursday-damp-wait` says "this choice costs nothing" (the scene can now follow an earlier day's overnight fee); `Loader.CheckLaterInSeason` skips an effect whose verb is not a later verb, and its doc names the three skips; the guide's "Cutting days" no longer says that the damp-air scenes come on days 4 and 5 (`humidity-thursday` is named as allowed on days 1 to 4 and removed with the rule); `tests/ci/content-guide.test.sh` pins no bound of `humidity-thursday` and needed no edit (84 passed).
- Tests: `RushWeekContent.TestEachDayHasItsScenes` now takes days 1 to 3 as supplier, expiry and damp air, asserts on every day a catch-all scene of each kind the season's rules can raise (`rules.slip` supplier, `rules.humidity` damp air) and of each kind of the day's allowed kinds, and checks the "own scene" rule against `WeekKinds` (the kinds the designed week raises: supplier and expiry on days 1 to 3, supplier and damp air on days 4 and 5). `TestOneGamePlaysInAboutTenMinutes` reads the longest scene of each `WeekKinds` kind only, because live weather's damp air on days 1 to 3 is not part of the designed game (counting it read 13.3 minutes, 1674 words, 13 scenes); the recorded week's shape is unchanged. `ContentLoader.TestALaterEffectMustFallDueInTheSeason` gained two rows: a verb that takes no `after` (`sell-lot` with `after 1` on a day-5 scene) and `after 1.5` on a day-5 scene, each expecting one fault at `.after`. The unit total stays 723.
- Runs: `ContentLoader RushWeekContent ContentReaders ContentVocabulary` 36 of 36; `RushWeekCut` 1 of 1 (87 s); `ci/content-reload.sh rush-week` PASS (covered, 5 games, 104.1 s, `unreachable` empty, later rows applied 1, 1 and 2, `humidity-thursday` and `humidity-friday-dried`/`humidity-friday` played as before, advanceToReady max 2.312 s, clickToApplied max 0.302 s, reset max 0.333 s); `bash tests/ci/content-guide.test.sh` 84 passed.
- mutation: CR-1 / stall (every kind the rules can raise has a catch-all on every day): `day-at-least 4` put back on `humidity-thursday` in the stack's installed copy (HEAD's file by `docker cp`) -> `RushWeekContent.TestEachDayHasItsScenes` red on days 1, 2 and 3 ("allows exactly the kinds of its part of the week and the kinds the season's rules can raise"); the installed copy put back by `docker cp`, 4 of 4, `git status --short` unchanged.
- mutation: CR-1 / stall (the rules are the oracle): the `rules.humidity` line of `tRaisable` removed from a copy of the class, loaded on the stack -> the same assertion red on days 1, 2 and 3 (the allowed kinds then hold damp air, which the oracle no longer expects); the class put back, 4 of 4.
- mutation: AC1 (own scene, `WeekKinds`): the own-scene check made to read the allowed kinds (`tOwn`) instead of `WeekKinds` in a copy of the class -> `TestEachDayHasItsScenes` red ("no catch-all serves two days", `humidity-thursday` on days 1 to 4); the class put back, 4 of 4.
- mutation: AC4 (estimate): the `WeekKinds` filter removed from `TestOneGamePlaysInAboutTenMinutes` in a copy of the class -> red (13.3 minutes, 1674 words, 13 scenes); put back, 4 of 4.
- mutation: DW-145 (verb guard): `'..InList(..Vocab.later.verbs, ...)` removed from `CheckLaterInSeason`, compiled on the stack -> `ContentLoader.TestALaterEffectMustFallDueInTheSeason` red on the "a verb that cannot be scheduled, past the end" row (two faults at one path); the original put back, 24 of 24.
- mutation: DW-145 (whole-number guard): `'..IsInteger(...)` removed from `CheckLaterInSeason`, compiled on the stack -> the same test red on the "an after that is not a whole number, past the end" row; the original put back, 24 of 24.

**Results (rework 1, final tree).** Stacks `ocr-6-2r-f1` (unit), `ocr-6-2r-cg` (gates), the install test as `ocr-6-2r-install` and the art run as `6-2r`; all removed, no `ocr-*` stack remains. No gate run was red, no image build failed, no limit was raised.
- Unit gate on a fresh `ocr-6-2r-f1`: declared 723, run 723, passed 723, failed 0 (batches 1 to 7: 129, 53, 52, 33, 66, 7, 15 = 355; 50 single classes = 362; `LaterScene` 4 and `BoardScene` 2 by method, each `All PASSED`). `RushWeekContent ContentLoader` in reverse order: 28 of 28.
- Gates on a fresh test-profile `ocr-6-2r-cg`, first run green for each, both reports regenerated from the final tree and `bash ci/gate.sh content` gives `PASS content`:
  - rush-week: pass, covered, 5 games (limit 10), 108.3 s (limit 300); advanceToReady max 2.433 s (target 2, limit 4); clickToApplied max 0.309 s (0.5, 1); reset max 0.328 s (1, 2); 12 of 12 scenes played with every option taken, `unreachable` empty, `humidity-thursday` played once a game (day 4) with options taken 2, 2 and 1, so each day shows the same kinds as before; later rows applied: `monday-lot-keep` 1, `tuesday-lot-keep` 1, `thursday-damp-dry` 2.
  - fixture-3day: pass, covered, 3 games, 42.8 s; advanceToReady max 2.187 s; clickToApplied max 0.263 s; reset max 0.307 s; later rows applied 1 and 1.
  - The reload on the same stack gave PASS (96 s).
- Estimate: 10.6 minutes (1278 words, 10 scenes, 5 days; the kinds of `WeekKinds` only).
- `ci/install-test.sh` as `OCR_STORY_KEY=6-2r`: rc 0, "install-test: ok", warm game of rush-week in 39.2 s. `OCR_STORY_KEY=6-2r bash ci/e2e.sh browser e2e/art.spec.js`: 38 passed. Shell: `content-guide` 84, `season-dataset` 24, `content-gate` 83, `content-reload` 29, `repo` 46, `workflow` 33 passed; `ci/gate.sh paths`, `ci/local-paths.sh`, `ci/gate.sh shell` pass.
- The harness moved calls past about 180 s to the background; each was waited for in the same session.

**Results (code review, rework 1).** These runs used throwaway stacks, and each was removed afterwards. No `ocr-*` stack remains.
- On a fresh `ocr-6-2cr2-unit` from HEAD: `RushWeekContent ContentLoader` 28 of 28.
- On a fresh test-profile `ocr-6-2cr2-cg` built from the patched tree. Its first `up` failed in the image build's warm-up game: `OCR-1-D1-expiry-1` was not raised within 10 s, on unchanged fixture content (DW-209). The second `up` was green.
  - `content-gate fixture-3day`: pass, covered, 3 games, 38.6 s; advanceToReady max 2.107 s, clickToApplied max 0.304 s, reset max 0.317 s.
  - Reload of `rush-week`: PASS.
  - `content-gate rush-week`: pass, covered, 5 games, 90.2 s; advanceToReady max 2.441 s (over the 2 s target, inside the 4 s limit: input for 6.2b), clickToApplied max 0.323 s, reset max 0.342 s. 12 of 12 scenes, every option taken, `unreachable` empty, later rows applied 1, 1 and 2. Scores and played counts equal round 1's.
  - `RushWeekContent ContentLoader`: 28 of 28.
- `ci/gate.sh content`: PASS.
- Shell: `content-guide` 84 passed, `season-dataset` 24 passed, `content-gate` 83 passed; `ci/local-paths.sh` and `ci/gate.sh paths` pass.
- Estimate: 10.5 minutes (1275 words, 10 scenes, 5 days).
- Probe: the kit's shelf lives run from 38 to 725 days. The kit's lots that expire on January 1 to 9, 2027 cross on days 1 to 3, or after day 5.
- mutation: AC1 (own scene, reworked class): in `ocr-6-2cr2-cg`'s installed copy, `supplier-wednesday` was dropped from `scenes` and its file, and `supplier-tuesday` was widened to `day-at-most 3`. `RushWeekContent.TestEachDayHasItsScenes` went red ("each day shows its own scene ..."; 3 of 4). The three files were put back by `docker cp`, sha256 equal to the repo's, and the class went back to 4 of 4.

**Manual checks:**
- Read every scene for plain US English, US spellings, no real company or person, and no claim beyond what the verbs do.
- The lead's smoke plays one game in a browser and records the minutes (AC4).

- Lead smoke (AC4, 2026-12-11): one Rush Week game played by hand in the browser on a fresh `local` stack (`ocr-6-2-smk1`), live weather: damp on Monday (89%) and Thursday (93%), so 11 scenes; Monday's damp air got `humidity-thursday` (CR-1 fix seen live), Friday got `humidity-friday-dried` ("earlier this week"); later effects showed overnight; the season result read 90,266.35. Wall time 1 min 41 s at an agent's pace, which is not a person's; at a person's pace the game is about 11.4 minutes by AC4's own formula (inference: the designed week's 10.6 minutes plus one more scene), inside 7 to 13, so DW-208's reopen condition is not met. A person's timed game is the owner's.

## Auto Run Result

Status: done
Blocking condition: none

**Summary (rework 1).** The HIGH of code review CR-1 is closed: `humidity-thursday` is allowed on days 1 to 4, so a damp Monday to Wednesday in live weather matches a scene and the advance no longer stalls (AD-16, AD-14); the recorded week still plays the same kinds on each day. `humidity-friday-dried` says "earlier this week". The four texts that claimed more than their verbs do were corrected. `Loader.CheckLaterInSeason` skips effects whose verb is not a later verb and a non-whole `after`, so one bad `after` is one fault; two new rows pin it. `RushWeekContent.TestEachDayHasItsScenes` takes the day's kinds of the week plus the kinds the season's rules can raise as its oracle. The guide's "Cutting days" is corrected. Both reports were regenerated on the final tree. AC5 was rerun on the final tree. No engine, composer, world-step, pool, AD-15 or AD-17 number changed, and no limit was raised.

**Gate numbers** (final tree, first run green for each, no failed gate run, no failed image build):
- rush-week: pass, covered, 5 games (limit 10), 108.3 s (limit 300); `advanceToReady` max 2.433 s (target 2, limit 4), `clickToApplied` max 0.309 s (0.5, 1), `reset` max 0.328 s (1, 2). The `advanceToReady` maximum is over the 2 s target and inside the 4 s limit (input for 6.2b).
- fixture-3day: pass, covered, 3 games, 42.8 s; `advanceToReady` max 2.187 s, `clickToApplied` max 0.263 s, `reset` max 0.307 s.
- Ten-minute estimate: 10.6 minutes. Unit totals: declared 723, run 723, passed 723 (fresh `ocr-6-2r-f1`). The install test and `art.spec.js` (38 passed) pass, as do the shell suites.

**Files changed.** `content/rush-week/scenes/{humidity-thursday,humidity-friday-dried,humidity-friday,supplier-tuesday-rushed-again,expiry-tuesday}.json` (the ruling and the text claims); `src/OcuRush/Content/Loader.cls` (`CheckLaterInSeason` skips); `src/OcuRush/Test/{ContentLoader,RushWeekContent,RushWeekCut}.cls` (tests and a comment); `docs/content-guide.md` ("Cutting days"); `content/{rush-week,fixture-3day}/playthrough.json` (regenerated); this spec.

**Review.** 20 findings from the four layers; patches applied 3 (one medium: the rules-derived assertion that could not fail on its own; two low: the `WeekKinds` duplication and a comment in `RushWeekCut`); items deferred 0; the rest rejected with the reasons in the Review Triage Log (DW-207 carries the per-day loader check).

**Follow-up review recommended: false.** This was a follow-up pass and it patched no high.

**Residual risks.** `humidity-thursday` on days 1 to 3 is pinned by structure only; no test plays live weather on those days (the gates play recorded weather, AD-7), and the timing of a damp day 1 to 3 raising all three kinds is 6.2b's (DW-124).
