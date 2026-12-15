---
title: 'Story 11.1: A second season, part 1: the live-weather loader check and the dashboard tied to Lots'
type: 'feature'
created: '2026-12-14'
status: 'done'
baseline_revision: '2464982825d111b65af42d4a187912512d4cd52b'
baseline_commit: '2464982825d111b65af42d4a187912512d4cd52b'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Two checks are missing before a second season can be written safely. First, the loader checks the `humidity` kind only on days that have a humidity scene. In live weather any day can be damp, so a designed week whose humidity scenes skip a day stops a live game's advance on a damp day (`Engine/Advance.cls:205-207`). The play-through cannot catch this, because it plays recorded weather (DW-267). Second, the dashboard's expiring figure has its own good-stock window (`BI/Figures.cls:82-93`) instead of the one rule in `OcuRush.Engine.Lots`. Its title types "21 days" (`BI/Dashboard.cls:43`), and no test ties either one to `Lots` (DW-244).

**Approach:** Extend the loader's per-day check (`CheckDays`). A season with a slip range and a damp-air rule must have, on every day, a humidity scene whose only conditions are day conditions. Give `Lots` one pure predicate for "good on a date". Use it in `Lots.Good` and in `Figures.ExpiringUnits`, and pin the dashboard's figure and title to `Lots` with tests. Correct the content guide's check 10 so it stays true. Then regenerate both seasons' play-through reports, because `engineHash` changes. This is the first of four siblings that Story 11.1 is split into (see Design Notes).

## Boundaries & Constraints

**Always:**
- The loader stays the only reader of content files and reads no engine setting (AD-6). It reports each fault once, with its file and JSON path, in its fixed order.
- A "slip range" is what the play-through already uses (`PlayThrough.cls:725-729`): both `design.slipsPerDayMin` and `design.slipsPerDayMax` are given. A "damp-air rule" is `rules.humidity`. A day-only scene is one that `OnlyDayConditions` accepts.
- Rush Week and `fixture-3day` still load with no fault, and their folders do not change. Only their `playthrough.json` reports are regenerated.
- `Lots` stays the one rule for good stock (AD-14). The new predicate is pure, and `Lots.Good`'s results, order and signature do not change.
- The dashboard's titles and figures show the same words and numbers as before. `Lots.MINDAYS` stays 21.
- Comments state the contract only (Rule 14). Code is ASCII.
- Gating runs use throwaway `ocr-11-1-*` stacks (AD-12). Slot A (`ocurush-slot-a`, namespace `SC`) is only for loading and compiling.

**Never:**
- No new event kind, condition, verb, slot, season field or schema property, and no class that holds a season fact (AD-4, AD-6). No change to `content/fixture-3day/` or `content/rush-week/` other than the two reports.
- No change to the advance's handling of an event that matches no scene (AD-16), to weather modes, to `Config`, or to any timing limit, pool, poll or queue (AD-17).
- No new season folder, no README change and no full rewrite of the guide in this story: those belong to the split siblings.
- No live weather fetch in any gating test (AD-19).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Designed week with a gap (DW-267) | 3 days, slip range 0..4, `rules.humidity`; one humidity scene `day-at-most 2` | Refused | One fault: `win/season.json` `$.scenes`, message starts `Day 3 ` and says that live weather can bring damp air on any day |
| No slip range | Same scenes and rule, no `slipsPerDayMin`/`Max` | Accepted, no fault | No error expected |
| Designed week covered | Slip range, damp-air rule, one humidity scene with no condition | Accepted, no fault | No error expected |
| Designed week, day with only a gated humidity scene | Slip range, damp-air rule; day 3's only humidity scene has `units-at-least` | Refused by the existing catch-all fault only (`$.scenes`, "On day 3 ...") | No second fault for that day |
| Designed week, damp-air rule, no humidity scene at all | Slip range, `rules.humidity`, no humidity scene | Refused by the existing `CheckDampScenes` fault only (`$.rules.humidity`) | No new fault |
| Designed week, no damp-air rule | Slip range, no `rules.humidity`, no humidity scene | Accepted | No error expected |
| Shipped seasons | `content/rush-week`, `content/fixture-3day` | Both accepted, no fault | No error expected |
| Expiring units at the window's edges (DW-244) | Units expiring on the game date, the next day, the game date + `MINDAYS`, and + `MINDAYS` + 1 | `ExpiringUnits` counts the second and third only. That equals the units after the game date less the units of `Lots.Good`'s lots | No error expected |

</intent-contract>

## Code Map

- `src/OcuRush/Content/Loader.cls:1202-1236` -- `CheckDays`: per day, per kind, `tHas` (a scene is allowed that day) and `tCatchAll` (a day-only one). The existing fault is "On day d every scene of the kind ... has a condition besides the day". The new check belongs in this loop (Rule 2: extend it).
- `src/OcuRush/Content/Loader.cls:36` -- the doc list item that says "A kind with no scene on a day is not checked". It must name the new exception.
- `src/OcuRush/Content/Loader.cls:380-389` -- `CheckDampScenes`: a damp-air rule with no humidity scene at all is already a fault. The new check adds none in that case.
- `src/OcuRush/Content/Loader.cls:342-351` -- `Run` order: `CheckDampScenes` runs before `CheckDays`. `Loader.cls:1272-1304` -- `DayAllowed`, `OnlyDayConditions`, `DayBound`.
- `src/OcuRush/Engine/PlayThrough.cls:725-729` -- the play-through's own "range given" test (`slipsPerDayMin`/`Max` both set). Use the same meaning.
- `src/OcuRush/Engine/Advance.cls:205-207` -- the stop that DW-267 is about. Read-only.
- `src/OcuRush/Test/ContentLoader.cls:292-326,388-400,533-552` -- the `Windows` XData cases, `WindowFiles` (a three-day `win` season with no range and no humidity rule) and `TestDayWindowsDecideTheLimits`. Extend the cases with optional design and rule fields instead of adding a parallel builder. `:447` -- `TestFixtureIsAccepted`.
- `src/OcuRush/Test/RushWeekContent.cls:1-5` -- already pins Rush Week's damp-air catch-all on every day. Read-only.
- `content/fixture-3day/scenes/humidity-damp-air.json` -- `day-at-most 2` with a later `dry-lot` (`after` 1). The fixture has no slip range, so it is not held to the rule (D2).
- `src/OcuRush/Engine/Lots.cls:11,23-55` -- `MINDAYS`. `Good` compares `$Extract(expirationDate,1,10) ] asOf + minDays` inline: move this into the new predicate.
- `src/OcuRush/BI/Figures.cls:79-93` -- `ExpiringUnits(byDate, today, days)`: its own window `(d ] today) && '(d ] today+days)`.
- `src/OcuRush/BI/ExpiringKpi.cls:1-4,41` -- calls `ExpiringUnits(..., Lots.#MINDAYS)`. Its doc names the window's rule.
- `src/OcuRush/BI/Dashboard.cls:43` -- the Expiring widget's title, "Stock expiring within 21 days of the game date, ...". The text stays as it is.
- `src/OcuRush/Test/Dashboard.cls:17-27,61-81,196-233` -- `Widgets` XData title words, the title loop, `TestTheExpiringShareUsesTheGameDate` (its pure line hard-codes 21) and `AssertAgainstReference` (it writes its own window).
- `docs/content-guide.md:450` -- check 10. `tests/ci/content-guide.test.sh:402-412,452` -- `check_ten_agrees` and its call. The break cases near `:594-606` show the pattern.
- `ci/content-gate.sh`, `ci/stack.sh`, `ci/unit-test.sh`, `ci/gate.sh` -- regeneration and gates (the commands are under Verification).

## Tasks & Acceptance

**Execution:**
1. `src/OcuRush/Content/Loader.cls` -- in `CheckDays`, when the design gives a slip range, the season has `rules.humidity` and at least one scene of kind `humidity` is read, find the first day from 1 to the last on which no humidity scene is allowed. Add one fault: file `<season>/season.json`, path `$.scenes`, message `Day <d> has no humidity scene whose only conditions are day conditions. A season with a slip range and a damp-air rule needs one on every day, because live weather can bring damp air on any day.` A day that has a humidity scene but no day-only one keeps only the existing fault. Update the doc list item at `:36` and `CheckDays`' doc to match. -- DW-267.
2. `src/OcuRush/Test/ContentLoader.cls` -- let `WindowFiles` take an optional `range` (adds `slipsPerDayMin` 0 and `slipsPerDayMax` 4) and an optional `damp` (adds `rules.humidity` `{"threshold": 88, "items": ["PART001"]}`) from a case. Add the matrix's six loader rows as `Windows` cases. Each fault row asserts the file, the path and the day in the message, and each accepted row asserts zero faults. -- DW-267 pinning test.
3. `src/OcuRush/Engine/Lots.cls` -- add `ClassMethod IsGood(expires As %String, asOf As %String, minDays As %Integer = {..#MINDAYS}) As %Boolean`, which is 1 when the date of `expires` (its first ten characters) is after `asOf` plus `minDays` days. It is pure. `Good` uses it for its date test. Its doc says that every reader of the window uses it. -- DW-244.
4. `src/OcuRush/BI/Figures.cls` -- `ExpiringUnits` counts a date when it is after `today` and `'##class(OcuRush.Engine.Lots).IsGood(date, today, days)`. Default `days` to `Lots.#MINDAYS`. Update the doc of `Figures` and `ExpiringKpi` to say that the window is `Lots`'. -- DW-244.
5. `src/OcuRush/Test/Dashboard.cls` -- (a) Replace the pure line at `:208-209` with the matrix's edge case. Build the dates from one fixed game date and `Lots.#MINDAYS`. Assert `ExpiringUnits` = the units after the date less the units of `Lots.Good` over the same lots, given as lot objects of one part. (b) Make `AssertAgainstReference` compute its expiring units from `Lots.Good` (per part of the listed lots) instead of its own window. (c) In `TestTheDashboardShowsTheSixFigures`, assert that the Expiring title holds `"within " _ ##class(OcuRush.Engine.Lots).#MINDAYS _ " days of the game date"`. -- DW-244 pinning tests.
6. `docs/content-guide.md` -- make check 10 say the new rule in one added sentence after the existing one. Quote the new fault's words with `<d>` for the day, and keep every phrase that `check_ten_agrees` already reads. -- keeps the guide true of the code (D5).
7. `tests/ci/content-guide.test.sh` -- extend `check_ten_agrees` to read the new fault's text from `Loader.cls` (`literal_text`) and require it in check 10. Add one break case: a scratch guide without the sentence fails, naming check 10.
8. `content/fixture-3day/playthrough.json`, `content/rush-week/playthrough.json` -- regenerate both on throwaway stacks after the last source change (Verification). Commit only passing reports. -- AD-7.

**Acceptance Criteria:**
- AC1 (DW-267): Given a season whose design gives a slip range and whose rules give a damp-air rule, and whose humidity scenes leave some day with no day-only humidity scene, when `OcuRush.Content.Loader.Load` reads it (as `ReloadSeason`, `ActivateSeason` and `ci/content-reload.sh` do), then it is refused with exactly one new fault, on `<season>/season.json` at `$.scenes`, naming the first such day. A season with no slip range, a designed week with no damp-air rule, and a designed week covered on every day load with no new fault.
- AC2: Given the shipped content folder, when Rush Week and `fixture-3day` are loaded, then both are accepted with no fault.
- AC3 (DW-244): Given an installed instance at day 0 and again at day 1, when the dashboard's Expiring KPI is read, then its units expiring equal the units on hand after the game date less the units of `Lots.Good`'s lots at the game date. Its title says "within <`Lots.MINDAYS`> days of the game date". `Figures.ExpiringUnits` at the window's edges counts what `Lots.IsGood` leaves out, and nothing else.
- AC4: Given `docs/content-guide.md`, when `tests/ci/content-guide.test.sh` runs, then check 10 quotes the loader's new fault and the suite passes. A scratch guide without the sentence fails, naming check 10.
- AC5: Given the final tree, when both seasons' reports are regenerated and `bash ci/gate.sh content` runs, then both reports pass against the new `engineHash` and every timing is within AD-17's limits. No limit is changed.

### Review Findings

Code review 2026-12-14 (full mode; layers blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor, plus the reviewer's Rule 2 check). 27 rows, 6 entries after grouping (high 0, med 1, low 5), 16 rejected.

- [x] [Review][Patch] AC1's damp-air term has no case that can fail: a designed week with a humidity scene and no damp-air rule [src/OcuRush/Test/ContentLoader.cls:405] -- med, fix-risk low (one test-side `Windows` case), in-story, clear. The only range-without-rule case has no humidity scene, so `AnyHumiditySceneRead` already blocks the new fault. Dropping `$IsObject(..Obj(tRules, "humidity"))` from `tDesigned` adds a second fault at `season.json $.scenes` beside the scene's `$.on.kind` fault, and nothing goes red (verification-gap).
- [x] [Review][Patch] Check 10's new text names the wrong first day and points at "the fault above" [docs/content-guide.md:450] -- low, fix-risk low (one line, guide checks re-run), in-story, clear (D5: the guide stays true of the code). The fault names the first day with no humidity scene at all, not the first day with no day-only one. "The fault above" reads as the quoted `Day <d>` fault or the advance's fault, while a gated-only day gets this check's per-day fault (blind-hunter+acceptance-auditor).
- [x] [Review][Patch] Two test descriptions were not updated for what they now check [src/OcuRush/Test/ContentLoader.cls:625, tests/ci/content-guide.test.sh:456] -- low, fix-risk low (comment and label only), in-story, clear. `TestDayWindowsDecideTheLimits`' header names only the limit and the catch-all; the guide check's label names only the advance's fault (Rule 14) (blind-hunter+acceptance-auditor).
- [x] [Review][Patch] `LotsWindow` and `AssertWindowEdges` rebuild `WorldRule`'s `Lot` and `Uids` inline [src/OcuRush/Test/LotsWindow.cls:47,50,51-54,73; src/OcuRush/Test/Dashboard.cls:224] -- low, fix-risk low (test-side, same values), in-story, clear. Rule 2: `OcuRush.Test.WorldRule` already has both helpers for the pure `Lots` tests, and no reason is recorded for the copies (reviewer).
- [x] [Review][Defer] Rush Week's advance maximum (2.404 s) is over AD-17's 2 s target [content/rush-week/playthrough.json] -- deferred: pre-existing, not caused by this change (slowest sample: call 0.273 s, queue 1.995 s; within the 4 s limit AC5 names). Low, fix-risk med, out-of-footprint; ledger: occurrence on DW-271 (routed, 11-1b) (blind-hunter).
- [x] [Review][Defer] The slip range's field docs do not name the loader's new humidity coverage [docs/content-guide.md:83, src/OcuRush/Content/Design.cls:36] -- deferred: the guide's season.json table is DW-187's scope (11-1d, "each slot's meaning"); the `Design.cls` half is engine source (an engineHash regeneration for one doc clause), and the rule is stated in `Loader`'s class doc and `CheckDays`. Low, fix-risk low, in-epic; ledger: occurrence on DW-187 (blind-hunter).

**Rejected:**
- `low` Unit total records disagree (D8 and the Auto Run Result say 815, QA says 818) and no full run at 818 is recorded (verification-gap, acceptance-auditor) -- the fix edits the spec under review; 818 is the declared count (`ci/unit-test.sh` counts 818 `Test*` methods), the 3 new methods are pure and ran green in both orders, and the lead's fresh check runs the full suite.
- `low` Check 10 adds four sentences where Task 6 says one (acceptance-auditor) -- each sentence is guidance D5 asked for ("stays true"); trimming accurate text is not a correction, and the lead's D5 veto sees the text as written.
- `false` `IsGood`'s own doc does not say every reader uses it (acceptance-auditor) -- the sentence is in `Lots`' class doc beside it ("The date test itself is IsGood, which every reader of the window uses"); no reader is misled.
- `low` The guard test reads the fault with its own `sed`, tied to `tNoDamp`, not `literal_text` (acceptance-auditor, blind-hunter) -- `literal_text` joins every literal on the line and the `Fault` line starts with `"$.scenes"`, so it cannot be used as is; a rename or a matching doc line fails loudly ("was not read").
- `false` Matrix row 4 uses `option-chosen`, not `units-at-least` (acceptance-auditor) -- `units-at-least` is allowed for `expiry` only (`Vocabulary.cls:73`), so the row cannot be built as written; the case pins the row's behavior with an allowed gated condition.
- `low` The gap case checks that the message contains "Day 3 ...", not that it starts with it (acceptance-auditor) -- the whole first sentence is matched; a prefix that kept it is not a realistic regression, and the fix adds a branch.
- `false` No test has a gated-only day and an uncovered day together (blind-hunter) -- the gated-only case already fails if the new check counted gated-only days (`AssertFaults` counts faults: 2 against 1).
- `low` The window-edge test is duplicated, a pure copy sits in the instance-bound `Dashboard`, and `LotsWindow` has a pass-through `%OnNew` (blind-hunter) -- Task 5a puts the edge case in `Dashboard`; `LotsWindow`'s edges derive from `MINDAYS` and add year-end, leap-day and date-time cases; the `%OnNew` shape is the project's test-class convention.
- `false` A test pins a date-time `asOf` that the doc does not promise (blind-hunter) -- `IsGood`, like `Good` before it, reads `$Extract(asOf, 1, 10)` on purpose; the assertion pins real behavior and nothing breaks.
- `false` `CoverDampDays`' doc promises more than its hard-coded day 3 (blind-hunter) -- the fixture's scene is `day-at-most 2` in a three-day season, so the days it leaves out are day 3; a changed fixture fails both tests at reload.
- `low` `tests_added=4` in the cycle log, and D8 before D7 in the spec (blind-hunter, edge-case-hunter) -- the fixes edit the lead's cycle log and the spec under review, which this stage does not write.
- `false` `AssertWindowEdges` collides when `MINDAYS` is 0 or 1 (edge-case-hunter) -- `MINDAYS` is 21 by AD-14, and `WorldRule` asserts it.
- `false` A date-time `byDate` key on the game date counts as expiring (edge-case-hunter) -- the only caller (`ExpiringKpi.Read`) keys `byDate` by `$ZDate(..., 3)`, and the old window counted such a key the same way.
- `false` An empty `productId` raises `<SUBSCRIPT>` in `AssertAgainstReference` (edge-case-hunter) -- every listed lot of the kit has a part id; a loud error on input the data cannot produce is correct.
- `false` `2 ** (tOffset + 2)` loses precision past `MINDAYS` 57 (edge-case-hunter) -- `MINDAYS` is 21 (AD-14); the largest value is 2 ** 26.
- `false` A malformed `asOf` or `today` no longer raises when no lot reaches `IsGood` (edge-case-hunter) -- every caller passes an engine-stamped date or one the route checks (`NextInStock`).

## Spec Change Log

## Review Triage Log

### 2026-12-14 - Review pass
- verdicts: 18 findings - high 0, medium 0, low 5, false 13, maybe-false 0
- findings:
  - `[low]` `[patch]` Loader class doc list item (`Loader.cls:36`) still says an unchecked kind (edge hunter; verification-gap other finding) - real, task 1 required it; doc item now names the humidity exception. Patched by the stage.
  - `[low]` `[patch]` No break case for a loader fault text that changed (blind hunter) - real; `content-guide.test.sh` has a scratch `Loader.cls` with reworded text, red naming check 10. Patched by the stage.
  - `[false]` `[reject]` Scoping by a slip range is a proxy for live weather (blind hunter) - spec D2 and Task 1 fix the scope: the fixture cannot meet the rule.
  - `[false]` `[reject]` Good now recomputes the limit per lot, slowing the advance (blind hunter) - measured on slot A: `IsGood` costs 0.45 microseconds a call, so about 0.5 ms for 1000 lots; the report maxima vary run to run (2.4 s and 2.0 s now, within 4 s).
  - `[false]` `[reject]` Reference reads `Lots.Good`, so it is not independent (blind hunter; verification-gap other finding) - Task 5b requires it; `AssertWindowEdges` pins the edges with fixed numbers.
  - `[low]` `[reject]` Spec text stale, mutation lines as bare bullets (blind hunter) - the Auto Run Result is rewritten at finalize; the lines are tracking text; not worth a change.
  - `[low]` `[reject]` `ExpiringKpi` passes `MINDAYS` explicitly (blind hunter; verification-gap other finding; intent-alignment note) - harmless; the figure reads the one rule either way and the title test catches a changed `MINDAYS`.
  - `[false]` `[reject]` Damp-air term of the designed-week condition is not pinned (verification-gap) - a season with a humidity scene and no `rules.humidity` is refused by an existing fault, so no accepted case exists to pin; a Windows case for it was tried and refused as expected.
  - `[false]` `[reject]` Only one end of the slip range is not tested (verification-gap) - a half range is refused by the existing fault "The slip range needs both ends"; tried and confirmed.
  - `[low]` `[patch]` AC5 has no `mutation:` line (verification-gap) - real; one added newline in `Lots.cls` turned `ci/gate.sh content` red on both reports; reverted; line recorded.
  - `[false]` `[reject]` "First such day" can differ from the first day lacking a day-only scene (edge hunter) - Task 1 and D6 name the first day with no humidity scene; a gated-only day keeps the existing fault.
  - `[false]` `[reject]` `Good` no longer raises for a bad `asOf` when no lot matches (edge hunter) - `NextInStock`'s route checks `asOf`, and the engine passes the game date.
  - `[false]` `[reject]` Loader and play-through differ on a non-number slip bound (edge hunter) - the loader's own type checks refuse such a design first.
  - `[false]` `[reject]` Empty `productId` breaks the reference build (edge hunter) - every lot of the product has a part id; theoretical.
  - `[false]` `[reject]` `CoverDampDays` has no guard on the fixture scene's options (edge hunter) - a test helper, and a changed fixture fails the tests loudly.
  - `[false]` `[reject]` No test links the check to the advance's live stop (intent-alignment) - live weather is barred from gating tests by AD-19; the loader's verdict is the stated surface.
  - `[false]` `[reject]` The title stays a literal (intent-alignment) - spec D4 takes the DW's "or a test ties" branch.
  - `[false]` `[reject]` Both seasons' reports changed only in hash and timing (intent-alignment, descriptive) - as AC5 expects.

## Design Notes

**Governing decisions:** AD-4 (a season is content; no class holds a season fact), AD-6 (one loader, closed vocabularies, faults with file and path), AD-7 (`engineHash` changes, so both reports are regenerated and `ci/gate.sh` checks them), AD-12 (throwaway stacks), AD-14 (`Lots` is the one good-stock rule, and the dashboard is task 4), AD-16 (an event with no matching scene is a loader error where it can be found statically; DW-267 is such a case for designed weeks), AD-17 (no limit changed), AD-19 (recorded weather in gates). No AC contradicts an AD's Rule.

**Lead rulings relied on:** R1 (a new season folder is not an AD-4 conflict; carried to 11.1c), R2 (split, engine changes first), R3 to R6 (carried to 11.1c as written), R7 (no limit raised), R8 (each sibling independently green; no partial season), R9 (continuity: 11.0 is page-only and shares no code; Rush Week's 6.1 and 6.2 specs and the guide were read for the seasons' rules).

**Ledger inbox (Rule 17):** DW-267: tasks 1, 2 and 6, AC1 and AC2. DW-244: tasks 3 to 5, AC3.
- Declined DW-271: moved to split sibling 11.1b.
- Declined DW-187: moved to split sibling 11.1d.

**Integration ACs (Rule 1/2):** `Lots.IsGood` is a shared function. `Consumed-by:` `Lots.Good` (packing, the expiry and humidity detectors, `GET /lots/next`) and `Figures.ExpiringUnits` → `ExpiringKpi` → the dashboard's Expiring widget. AC3 is the consumer AC: the KPI read through `%DeepSee` on a real instance gives `Lots.Good`'s reference. The loader check's `Consumed-by:` is Story 11.1c, whose season must pass it, and every `ReloadSeason`/`ActivateSeason`. `Consumes:` none new.

**Extend, don't copy (Rule 2):** the loader check extends `CheckDays`' per-day, per-kind loop, and the tests extend `WindowFiles` and the `Windows` cases. `IsGood` takes the comparison out of `Good`, so `Good` and `ExpiringUnits` share one comparison instead of two copies.

**Decided in-stage:**
- D1. **Split into four siblings** (R2). The order is engine first, then the open-ended measurement, then the season, then the guide. 11.1 is deterministic and small. DW-271 is an open-ended stack measurement, so it is its own story and its result cannot hold up 11.1. A cut there lands before the new season's first report (R2's one regeneration). The guide (DW-187) was routed "where a second season is written" (Epic 5 decision sheet), so it follows the season and can use what writing it taught. Each sibling is green on its own. If 11.1b is not done by December 16, the lead may run 11.1c before it to protect R8's date. A later cut would then regenerate three reports, which is mechanical.
- D2. **DW-267's scope is a designed week (a season with a slip range) that has a damp-air rule.** The rule is not universal because the fixture cannot meet it. Its humidity scene must stop at day 2 (`dry-lot` `after` 1 would fall due after day 3, a loader fault). A day-3 humidity scene would be unreachable in its recorded weather (day 3 is dry, `Test.Advance:754`), and an unreachable scene fails the play-through. Making day 3 damp would change the behavior of about 57 test classes that use the fixture. The check does not run at activation time either: the loader reads no engine setting (AD-6), the warm-up plays recorded weather in a live instance, and `ReloadSeason` skips `ActivateSeason` when only scenes change. "Designed week" is the play-through's own meaning (the three-kind rule), and the guide already uses it ("A season with no range, such as a small test season, is not held to it"). The test profile plays recorded weather only (`Installer.StepWeather`). The DW also allows a guide rule; this story does both. This is reversible inside the story.
- D3. **The fault's words** (task 1) are public text that no PRD or UX document specifies. The lead files them as a veto item, together with D5's guide sentence.
- D4. **DW-244 takes the DW's "or a test ties" branch for the title.** The title is static XData in a `%DeepSee` dashboard, so it cannot read a parameter. A test pins it to `Lots.MINDAYS` instead, and the words do not change. The figure itself now reads the rule from `Lots`.
- D5. **The guide changes by one sentence** in check 10, so that it stays true once the loader changes. The full writer reference (DW-187) is 11.1d.
- D6. Each fault is reported once. A day with gated-only humidity scenes keeps the existing catch-all fault. A damp-air rule with no humidity scene keeps `CheckDampScenes`' fault. The check reports the first uncovered day only, as the existing per-day faults do.
- D8. **Two tests of `Test.PlayThrough` needed a covered scratch copy.** `TestADayOutsideTheSlipRangeFailsTheRun` and `TestADayWithAllThreeKindsFailsTheRun` reload a copy of the fixture with a slip range and so became a designed week with a damp-air rule, which the new check refuses (day 3). A test helper, `CoverDampDays`, adds a day-3 humidity scene to the scratch copy only; the fixture folder is unchanged and the tests' assertions are unchanged. The unit total stays 815 (no `Test*` method added).
- D7. Only `humidity` is checked. The other kinds come from the seeded world and the player's choices, which the play-through explores. Only damp air comes from live weather, which the play-through never plays.

**Split: Story 11.1b: The advance's call on a slower CPU**
As a player on the online demo, I want the advance's own work to take as little time as it can on a slow CPU, so that a day is ready close to its target on the demo host.
- Given a throwaway stack capped with `OCR_STACK_CPUS` (`docker update --cpus`, as Story 8.2b M1) and Rush Week in recorded weather, when the advance's call is measured, then `docs/handoff/platform-facts.md` records where the call's time goes: OcuRush's own steps against the product's calls, including `SyncCubes`' `LastCubeEventId` and `LockRows` on phase 2 and reset step 4. Anything not measured is labelled (inference).
- DW-271: on a slower CPU the advance's call grows 1.3-3x while the product's queue stays about 2 s. Measure where the call's time goes on a CPU-capped stack (`docker --cpus`) and cut OcuRush's own share if it is measurable, with no limit, pool, poll or queue changed (ledger; routed by burndown 2026-12-14).
- Given a cut under `src/OcuRush`, when it lands, then every season's report is regenerated and passes, and `ci/gate.sh content` passes. With no measurable share, nothing under `src/OcuRush` changes and the measurement is the deliverable.

**Split: Story 11.1c: A second season**
As a returning player, I want a second season with a different week's trouble, so that I can play again and see other choices hold up.
- **Given** a second season folder with its own design and scenes, **When** `ActivateSeason` or `ReloadSeason` selects it, **Then** the generator builds its dataset from the same kit with day 0 equal to the supplied data, and the season plays start to finish with a passing, committed play-through report. **And** the installer's profile or the README names how to choose it.
- The season has fewer than five game days and its day 0 is 2026-12-11 (AD-4). Its id and code prefix collide with no `rush-week`/`RW-`, `fixture-3day` or kit uid prefix. Its trouble (shortages, late trucks, expiring lots, weather) differs from Rush Week's. Its names, labels and narrative are original plain US English, name no real company or person, and hold no ASCII digit outside `"literal": true` fields. They are recorded as "Decided in-stage" for the lead's veto (R3).
- It is a designed week with a slip range, and it passes 11.1's live-weather check: a day-only humidity scene on every day when it has a damp-air rule. A content test pins this, like `Test.RushWeekContent`.
- The default install season, the demo profile and the online demo stay on `rush-week` (R4). Weather is only recorded NWS samples, existing or newly recorded, each new one in `ASSETS.md` with source, fetch time and public-domain status. No gate fetches live weather (R5). Art uses existing ids where it can. Any new art is original, holiday-themed and in `ASSETS.md` (R6).
- Its play-through meets AD-17's gate on the throwaway stacks unchanged. Its `maxScenesPerDay` sizes the pools as AD-15 says, and the clicks are measured at that size (R7). It is done and green by December 19, 2026. A season folder is only activatable once its report passes (R8).
- The lead records the spine update (a third shipped season; the Deferred row "A second season" marked built) when it lands (R1).

**Split: Story 11.1d: The season writer's guide**
As a season writer, I want the content guide to tell me everything the loader, the generator and the gate expect, so that I can write a season without reading the code.
- DW-187: `docs/content-guide.md` gives a season writer what R1's sections leave out: each slot's meaning, an example `season.json` with its JSON types, the weather sample's format, which scene an event becomes and what fails a play-through, how to start the gate's stack, and the reload paths in full; every claim true of the code (ledger; routed by Epic 5 decision sheet 2026-12-10, unattended ruling, veto).
- The ledger's occurrences are covered too: the guide says that a season with no slip range is exempt from the three-kind rule, and that a three-scene day waits 2 s or more in the product's queue. `tests/ci/content-guide.test.sh` checks the new statements against the code. The text is public, so the lead files it as a veto item.

## Verification

**Shared surfaces:**
- The loader's fault sets: the `Windows` cases and every test that asserts a whole fault list for a season with a slip range and a damp-air rule (search `src/OcuRush/Test` for `slipsPerDayMin` and `"humidity": {`; `PlayThroughFiveDay`'s season covers every day).
- Guide check 10: `tests/ci/content-guide.test.sh` `check_ten_agrees`.
- The dashboard: `Test.Dashboard` (the title words and the reference), and `tests/e2e/dashboard.spec.js` (titles and figures unchanged).
- The engine hash: both `playthrough.json` reports.
- The unit total: record the before count on the first run and expect +0 methods (the cases are added inside existing methods) unless a new `Test*` method is added, in which case expect that number more.

Every test added or changed passes on a fresh environment, in either order.

Every command runs in the foreground with `timeout: 600000`, with its output in a file under the session scratchpad. Never start a second copy of a command or end the turn while one runs. Stacks are named `ocr-11-1-*`. At most two `ocr-*` stacks are up at once, and each is removed by the agent that started it. A unit stack runs the classes built into it, so after a source change, rebuild it or load the changed classes into it. After every gate run before the final regeneration, run `git checkout -- content/<season>/playthrough.json`.

**Commands:**
- (loop) `bash ci/stack.sh up 11-1 u1`, then one call per class: `OCR_UNIT_STACK=ocr-11-1-u1 OCR_UNIT_CLASSES='<c>' bash ci/unit-test.sh` for `ContentLoader`, `RushWeekContent`, `RushWeekCut`, `PlayThroughFiveDay`, `SeasonReload`, `ReloadGuards`, `Dashboard`, `NextLot`, `World` -- expected: all passed.
- (loop) `bash tests/ci/content-guide.test.sh` -- expected: pass, with the new check and break case.
- (once) `OCR_STORY_KEY=11-1d OCR_STACK_PROFILE=local bash ci/e2e.sh browser e2e/dashboard.spec.js` -- expected: pass.
- (once) Regeneration, after the last source change:
  - `OCR_STACK_PROFILE=local OCR_STACK_CPUS=2 bash ci/stack.sh up 11-1 rw`, then `bash ci/content-gate.sh ocr-11-1-rw rush-week`;
  - `bash ci/stack.sh up 11-1 cg`, then `bash ci/content-gate.sh ocr-11-1-cg fixture-3day`;
  - remove both stacks, then `bash ci/gate.sh content`.
  - Expected: PASS. Record each season's advance, click and reset maxima.
- (once) The full unit suite on a fresh `ocr-11-1-f1` built from the final tree, in batches of about 100 tests, one call each: `OCR_UNIT_STACK=ocr-11-1-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh` -- expected: declared = passed = the new total.
- (once) Hermeticity: `ContentLoader Dashboard` on a fresh stack, then `Dashboard ContentLoader` on another; `tests/ci/content-guide.test.sh` twice -- expected: all green.
- (once) `bash ci/gate.sh shell`, then `bash ci/gate.sh paths`, with no `ocr-*` stack up -- expected: PASS.

**Pinning mutations** (each applied, observed red, reverted, the tree byte-identical, then recorded here as a `mutation:` line):
- AC1: the new check's condition replaced by `0` in `CheckDays` → `ContentLoader` "designed week with a gap" case red.
- AC2: the slip-range condition dropped from the new check → `ContentLoader.TestFixtureIsAccepted` red (the fixture's day 3).
- AC3: `ExpiringUnits` back to its own window with `days + 1` → `Dashboard` edge case red. `Lots.MINDAYS` 21 → 20 → the Expiring title assertion red.
- AC4: check 10's new sentence removed from `docs/content-guide.md` → `content-guide.test.sh` red, naming check 10.

- mutation: AC1: `If (tNoDamp '= "") && ..AnyHumiditySceneRead()` replaced by `If 0 && ...` in `CheckDays` → `ContentLoader.TestDayWindowsDecideTheLimits` red on "a designed week with a gap in its humidity scenes is refused" (refused, fault count, day and reason); reverted, `Loader.cls` byte-identical.
- mutation: AC2: the slip-range test dropped from `tDesigned` → `ContentLoader.TestFixtureIsAccepted` red (the fixture's day 3), with `TestALaterEffectMustFallDueInTheSeason`, `TestAnOptionChosenConditionIsChecked`, `TestAScoreRuleIsChecked` and the no-range window case; reverted.
- mutation: AC3: `ExpiringUnits` set back to its own window with `days + 1` → `Dashboard.TestTheExpiringShareUsesTheGameDate` red (the edge case and both reference reads); `Lots.MINDAYS` 21 → 20 → `Dashboard.TestTheDashboardShowsTheSixFigures` red on the Expiring title; both reverted.
- mutation: AC4: the sentence "There is one exception, for a designed week: ..." removed from check 10 of `docs/content-guide.md` → `content-guide.test.sh` red, "check 10: it does not quote 'Day <d> has no humidity scene ...'"; restored, byte-identical.
- mutation: AC5: one added newline at the end of `src/OcuRush/Engine/Lots.cls` -> `bash ci/gate.sh content` red on both seasons ("the report's engine hash ... is not the source's"); reverted from a copy, tree byte-identical, and the gate green again.

**QA additions (QA):**
- (QA) `src/OcuRush/Test/LotsWindow.cls` (new, 3 `Test*` methods, pure, no instance; the unit total is now 815 + 3 = 818): `IsGood` at the window's edges, over a year end and a leap day, with a date-time and with 0, 7 and the default days; `Good` keeps exactly the lots after the window; `ExpiringUnits` counts the units from the day after the game date to the last day of the window and nothing else, equal to the units after the game date less the units of `Good`'s lots.
- (QA) `src/OcuRush/Test/ContentLoader.cls`: three more `Windows` cases (no new method): a two-day gap names the first day, once; a gap between two scenes names the middle day; humidity scenes that start on day 2 name day 1. The build's single-gap case could not tell the first uncovered day from the last, because only day 3 was uncovered.
- mutation: AC1 first uncovered day (QA): the `(tNoDamp = "")` guard dropped in `CheckDays`, so the last uncovered day is named → `ContentLoader.TestDayWindowsDecideTheLimits` red on "a designed week with a gap of two days names the first of them, once" (the build's single-gap case stayed green); reverted, `Loader.cls` byte-identical.
- mutation: AC3 `IsGood` edge (QA): `+ minDays` changed to `+ minDays - 1` in `Lots.IsGood` → `LotsWindow` all 3 methods red; reverted, `Lots.cls` byte-identical.
- mutation: AC3 "and nothing else" (QA): the `(tDate ] today)` term dropped from `Figures.ExpiringUnits` → `LotsWindow.TestExpiringUnitsCountsWhatTheWindowLeavesOutAndNothingElse` red (the two `Lots` tests stay green); reverted, `Figures.cls` byte-identical.
- (QA) Run: `ContentLoader LotsWindow` then `LotsWindow ContentLoader` on a fresh `ocr-11-1-q1`: 27 passed, 0 failed, 27 declared, in both orders; `Dashboard` 10 of 10 and `RushWeekContent` 4 of 4 on the same stack; `tests/ci/content-guide.test.sh` 101 passed. The stack was removed.

**Code review additions (CR):**
- mutation: AC1 damp-air term (CR): `&& $IsObject(..Obj(tRules, "humidity"))` dropped from `tDesigned` in `CheckDays`, in a scratch copy loaded into `ocr-11-1-cr` (the tree untouched) → `ContentLoader.TestDayWindowsDecideTheLimits` red on "a designed week with a humidity scene and no damp-air rule keeps the scene's fault alone" ("nothing else is reported", "each fault is reported once"; 23 of 24); the tree's `Loader.cls` reloaded → 24 of 24; tree byte-identical.
- (CR) Run on a fresh `ocr-11-1-cr` built from the patched tree: `ContentLoader LotsWindow` and `LotsWindow ContentLoader` 27 of 27 each; `Dashboard` 10 of 10; `tests/ci/content-guide.test.sh` 101 passed; `bash ci/gate.sh content` PASS (no engine source changed, so the reports stand). The stack was removed. Unit total declared: 818 (+0 `Test*` methods; the new case is inside `TestDayWindowsDecideTheLimits`).

## Auto Run Result

Status: done
Blocking condition: none

**Implemented.** The loader's `CheckDays` refuses a designed week (slip range plus `rules.humidity`, at least one humidity scene) when a day has no humidity scene allowed: one fault, `<season>/season.json` at `$.scenes`, naming the first such day (DW-267). `Lots.IsGood` is the one pure good-stock test, used by `Lots.Good` and `Figures.ExpiringUnits`; tests tie the figure's window edges, its reference and the Expiring title to `Lots` (DW-244). Check 10 of the content guide and its guard test carry the new fault. Both `playthrough.json` reports are regenerated for the new `engineHash`.

**Files changed.**
- `src/OcuRush/Content/Loader.cls`: the check, `AnyHumiditySceneRead`, and the doc of the class list item and `CheckDays`.
- `src/OcuRush/Engine/Lots.cls`: `IsGood`; `Good` uses it.
- `src/OcuRush/BI/Figures.cls`, `src/OcuRush/BI/ExpiringKpi.cls`: the window is `Lots`'.
- `src/OcuRush/Test/ContentLoader.cls`, `Test/Dashboard.cls`, `Test/PlayThrough.cls`: the six loader cases, the window-edge and reference tests, and `CoverDampDays` (D8).
- `docs/content-guide.md`, `tests/ci/content-guide.test.sh`: check 10's sentence, its reading from `Loader.cls`, two break cases.
- `content/rush-week/playthrough.json`, `content/fixture-3day/playthrough.json`: regenerated.

**Review.** 18 findings in the log below: 3 patched (the loader class doc item the handoff missed; a guide break case for a changed loader text; AC5's mutation line), 0 deferred, the rest rejected with the reasons recorded. Patched counts: high 0, medium 0, low 3. Follow-up review recommended: false.

**Verification.** Loop classes ContentLoader, RushWeekContent, RushWeekCut, PlayThroughFiveDay, SeasonReload, ReloadGuards, Dashboard, NextLot, World all passed on `ocr-11-1-u1`; the full suite (8 batches, fresh `ocr-11-1-f1`): declared = passed = 815 (+0 methods); `Dashboard.spec.js` 2 passed; hermeticity in both orders passed. After the review patches: `ContentLoader` re-run on a rebuilt `ocr-11-1-u2` (24 of 24); both reports regenerated on `ocr-11-1-rw` (`OCR_STACK_CPUS=2`) and `ocr-11-1-cg`; `bash ci/gate.sh content`, `shell` and `paths` PASS; `tests/ci/content-guide.test.sh` 101 passed. Maxima (advance, click, reset): rush-week 2.404, 0.399, 0.503 s; fixture-3day 1.971, 0.243, 0.331 s. All within AD-17; no limit changed. No `ocr-*` stack left up.

**Residual risk.** D3 and D5 (the fault's words and the guide sentence) are public text for the lead's veto. The check keys on a slip range (D2), so a season with a damp-air rule and no slip range, such as `fixture-3day`, is not held to it.
