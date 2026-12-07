---
title: 'Story 3.4: Choices come back on later days'
type: 'feature'
created: '2026-12-06'
status: 'done'
baseline_revision: 'fce32458222fd9038bac6b2e833ced44574cc87e'
baseline_commit: 'fce32458222fd9038bac6b2e833ced44574cc87e'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** Every choice is carried out the moment it is made and is then forgotten. Nothing a player does on one day comes back on a later day, so the game cannot teach "what each choice really cost". There is also no overnight summary in `GET /state`. DW-109 adds that no one has decided where a scheduled consequence is stored, what content calls it, or how a reset covers it.

**Approach:** A content effect may carry `after` (a number of game days) and `overnight` (the line the overnight summary shows). Such an effect is a *later effect*. The vocabulary's new `later` entry lists the verbs that may be scheduled (`write-off-lot`, `dry-lot`) and the slots of the overnight line. When a choice is carried out, its later effects are not applied. Each one is stored as an `OcuRush_Store.Consequence` row, `scheduled`, due on the decision's day plus `after`. That row is written in the same transaction that marks the decision `applied`. When the due day is advanced, the advance re-reads the lot's facts before the world lock and works the effect out on the lot as the day's world step leaves it, through the existing `Choice.Effects`. Phase 1 then writes the lot and the ledger lines, which carry the causing scene and option, and marks the row `applied` with its composed overnight entry. `GET /state` lists the day's applied consequences under a new top-level `overnight`. The fixture gives `whole-lot-keep` a later write-off and `damp-air-dry` a later fee. Their outcome texts do not change.

## Boundaries & Constraints

**Always:**
- AD-2 and AD-16: consequences are applied in phase 1 (under the world lock, in its one transaction), after the world step and before the day's event rows. They are not events, raise no issue, and do not count toward `maxScenesPerDay`. `Content.Loader.CheckDays` is unchanged, so DW-137 stays theoretical.
- AD-4 and AD-6: the verb, its parameters, `after` and the overnight line are content. No class holds a consequence's share, fee, delay or text. The vocabulary lists which verbs may be scheduled, and the loader refuses any other.
- AD-1: product reads go through `Dataset`. Lot and ledger writes go through the existing (e) methods `SetLotQuantity` and `InsertLedger`. There is no new (e) method, gateway member or letter.
- AD-5: a consequence row carries its run, and only rows of the current run are applied. Reset clears the store (`ClearStore`), the `OCR-` ledger rows and the lot quantities, as it does today.
- AD-8: every figure of an overnight line fills a slot that has a value and a source.
- AD-13: the one grant change is `INSERT ON SC_Data.RushLedger` for `OcuRushEngine`, listed in `Test.WebApps` and shown over real HTTP. `OcuRushPlayer` is unchanged.
- AD-19: no new clock read. Determinism holds: the same season, choices and seed give the same consequences and lines.
- Extend, don't copy (Design Notes, "Extend"). Every stored-data, grant, text and contract item is built as written and marked for the lead's ruling. Assertion messages carry only codes, uids and counts.

**Never:**
- Consequences for supplier verbs, a new verb class, a new event kind or condition, or a change to `ResetRegistry`, the custom objects, the KPIs, the production items, the engine log's codes or `Content.Loader.CheckDays`.
- A change to any ruled text (U-51, U-53, U-55, U-58, U-60), including the outcome texts of `whole-lot-keep` and `damp-air-dry`.
- The day's board, the season's result or the score (3.4b), or applying a consequence outside phase 1.
- A request to `api.weather.gov` from any test, shell test, content gate or probe. A printed credential, engine-log row, capture, failed assertion's text or product error text.

## I/O & Edge-Case Matrix

`fixture-3day`, recorded mode. *Run* is the current run. The day-1 whole lot is `6742eed0-28ce-41d8-9e13-4f691b079fe2` (`PART010`, 1,804 units, measured by `ExpiryScene`). The day-1 lot at stake for damp air is `OCR-<run>-D1-lot-2` (`PART002`, 2,860 units, $6.00 a unit, measured by 3.3b). Figures marked (inference) are measured in Task 1.

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Later fee | Day 1: `damp-air-dry` (today: `dry-lot` fee 2; later: `dry-lot` fee 1, after 1); then day 2 is advanced over HTTP | Day 1 writes one row, `scheduled`, due on day 2, plus today's `fees` line only. Day 2's phase 1 writes ledger `OCR-<run>-D1-humidity-1-later1-L1`: day 2, `2026-12-15`, scene `OCR-<run>-D1-humidity-1`, option `damp-air-dry`, verb `dry-lot`, `fees`, amount minus 1% of the lot's worth at cost on its units after day 2's world step ($171.60, inference), units null, payload `{lot, item, fee: 1, decidedDay: 1}`. The row is `applied`. `state.overnight.consequences[0]` has text "The dehumidifiers kept running through the night to hold lot OCR-<run>-D1-lot-2 dry, which cost another $171.60." | none |
| Later write-off | Day 1: `whole-lot-keep` (later: `write-off-lot` share 50, after 1); then day 2 | Day 1 writes nothing to the product. Day 2's phase 1 takes the lot from 1,804 to 902 and writes `OCR-<run>-D1-expiry-1-later1-L1`: `stock`, units -902, amount minus 902 units at cost. The overnight text names the lot, 902 units, the part's name and the amount | none |
| Nothing came back | Day 1 played with option A everywhere; day 2 | `overnight` is `{day: 2, date: "2026-12-15", consequences: []}`. No `-later` ledger row exists | none |
| Day 0 or resetting | `POST /game`, or a reset in progress | `overnight` is `null` | none |
| Came to nothing | A later write-off whose lot holds 0 units after the world step, or a fee of $0.00 | The row is `applied` with an empty `View`, no ledger line and no lot write, and it is not listed | none |
| Two on one lot | Two later effects on one lot fall due the same day | The second works out from what the first left (`LaterRule`) | none |
| Due after the season | Chosen on the season's last day | The row stays `scheduled` and is never applied. A reset clears it | none |
| Reset | Choices scheduled on day 1, then `POST /game` | No `Consequence` row is left. The new game's day 2 applies nothing, and its fingerprint is the starting one | none |
| Old run | A `scheduled` row of another run due on day 1 | It is never applied. It stays `scheduled`, and no ledger line or lot write is made for it | none |
| Phase 1 fails | `Commit` is refused (`game-moved-on`) or a write fails | It rolls back: no lot write, no ledger line, and the row stays `scheduled`. The retried advance applies it exactly once | Rolled back |
| Read fails | A facts or figures read of a due consequence fails before the lock | The advance returns the error and writes nothing (as a failed `World.Plan` read does) | Error returned; retry |
| Bad content | `after` without `overnight` or the reverse; `after` outside 1..7; `after` on a verb that `later.verbs` does not list; an unknown slot, unbalanced braces or a digit in `overnight` | The loader refuses it, with the file and JSON path | Refused |
| A verb that writes | A later effect whose verb gives product writes (pure check) | `Later.Work` returns an error naming the verb | Error |

</intent-contract>

## Code Map

Paths are under `src/OcuRush/`. Line numbers are at HEAD `6f31170ec084cf4986fdd523fde34a4f1c1da56b`.

- `Content/Vocabulary.cls` XData l.53-84:
  - add `"later": {"verbs": ["write-off-lot", "dry-lot"], "slots": ["date", "item", "lot", "units", "amount"]}`;
  - add `paramTypes.days` `{"min": 1, "max": 7}`;
  - update the class doc (l.9-14) and add `Later()`, which returns the entry.
  - Verb `params` stay as they are: every listed param is required (`Loader.CheckEffect` l.853-864), so `after` is not a verb param.
- `Content/Effect.cls` l.15-25:
  - add `Property after As %Integer;`, a later effect's delay in game days (param type `days`);
  - add `Property overnight As %String(MAXLEN = 1000);`, the overnight line, slotted with `later.slots`.
- `Content/Loader.cls` `CheckEffect` l.841-871:
  - when the verb is in `later.verbs`, skip the "does not take the parameter" fault (l.868-871) for `after` and `overnight`;
  - fault "A later effect needs both after and overnight." at the missing one's path;
  - check `after` against `paramTypes.days` with the existing range text;
  - check `overnight` with `CheckOneText(text, 1, later.slots, 0, …)` (l.896);
  - a verb outside `later.verbs` keeps today's fault for both keys.
- **New** `Store/Consequence.cls` (`%Persistent`, modeled on `Store/Scene.cls`):
  - properties: `SceneId` String(50) [Required] (the causing scene), `Seq` %Integer (the later effect's place among the option's later effects, from 1), `OptionId` String(64), `Kind` String(16), `Run`, `Day` (the decision's day), `DueDay`, `Effect` String(4000) (JSON `{verb[, share][, price][, fee], after, overnight}`), `Status` String(16) (`scheduled`, then `applied`), and `View` String(32000) (the overnight entry as JSON, "" until applied and "" when it came to nothing);
  - `Index SceneSeqIdx On (SceneId, Seq) [ Unique ]`;
  - `Schedule(sceneId, seq, run, day, kind, optionId, effect)` (SQL `INSERT`);
  - `Due(run, day)`, the `scheduled` rows of that run due that day as `{id, sceneId, seq, run, day, dueDay, kind, optionId, effect}`, ordered by `SceneId`, `Seq`;
  - `MarkApplied(id, run, view)`: one `UPDATE … WHERE ID = ? AND Run = ? AND Status = 'scheduled'`, an error unless exactly 1 row changed;
  - `Overnight(run, day)`, the `View`s of the `applied` rows due that day whose `View` is not "", in `SceneId`, `Seq` order;
  - the compiler writes `Storage`. `Reset.ClearStore` (`Engine/Reset.cls` l.362-381) clears it with no change.
- **New** `Engine/Later.cls`:
  - `Split(effects, Output today, Output later)` (pure): an effect with `after` is later.
  - `Work(run, day, date, stock, Output entries, Output after)`, before the lock: for each `Consequence.Due` row,
    - `Choice.Facts(sceneId, run, {kind, day: <due day>}, .facts)`;
    - set `facts.quantity` to the lot's quantity in `stock` (`World.Plan`'s after-step stock), or 0 when it is absent, and chain it per lot across entries;
    - run `Choice.Effects([effect without after and overnight], facts, .take, .lines, .writes)`; non-empty `writes` is an error naming the verb;
    - number the lines with `Uid(sceneId, seq, n)` = `<sceneId>-later<seq>-L<n>`, and add `decidedDay` to each payload;
    - when there are lines, compose `view` = `{scene, option, verb, decidedOn, text, figures, ledger}` (`Composer.LaterFigures` + `Composer.Filled`).
    - `entries` is `[{id, sceneId, seq, optionId, take, lines, view}]`, and `after` is `stock` with each take applied. An error is returned.
  - `Apply(run, day, date, entries)`, under the caller's lock and transaction, with no REST call: for each entry, `SetLotQuantity` (when there is a take), `InsertLedger` for each line (day, date, sceneId, optionId), then `Consequence.MarkApplied`. It writes through `Parameter GATEWAY = "OcuRush.Product.World"`.
- `Engine/Choice.cls`:
  - `Seen` l.371-378: also copy `after` (number) and `overnight` (string) when set.
  - `Work` l.270-274: `Later.Split(tSeen.effects, .tToday, .tLater)`. Read `Facts` only when `tToday` is non-empty, run `Effects(tToday, …)`, and pass `tLater` to `Carry`.
  - `Carry` l.506-550: a new argument `later`. After the ledger lines (l.531-535) and before `MarkApplied` (l.536), call `Consequence.Schedule` once per later effect (`DueDay` = `seen.day + after`).
  - `Facts` l.386: drop `[ Private ]`; `ChoiceFactsDouble` still compiles.
  - Update the class doc (l.1-18) and the docs of `Apply`, `Effects` (l.293-299) and `Carry` (l.496-505).
- `Engine/Advance.cls`:
  - `Advance` l.109-128: after the weather call (l.115) and before the detectors (l.117), call `Later.Work(tPlan.run, tDay, tPlan.date, tStock, .tLater, .tStock)`, so the detectors read the stock the consequences leave. Pass `tLater` to `Commit`, and set `summary.overnight` to the entries' views.
  - `Commit(plan, events, Output refusal, later = "")` l.192-231: after `World.Apply` (l.207), and when `later` is an object, call `Later.Apply(plan.run, plan.day, plan.date, later)`. Existing callers (`Test/Advance.cls`, `Test/Routes.cls`) do not change.
  - Update the docs l.1-30, l.71-82 and l.182-191.
- `Engine/Composer.cls`:
  - **new** `LaterFigures(item, lot, take, lines, date, context, Output figures)`. It calls `LotFigures` (l.147, private, same class) and keeps only `item` and `lot`. It adds:
    - `units`: `take.before - take.after`, or 0, with the source `{rule, from: [lot path]}`;
    - `amount`: minus the sum of the lines' amounts, as dollars, with the source `{rule, from: [lot path, lines path]}`;
    - `date`: `date`, with the source `{rule: "the game date", from: []}`.
    - It returns them in `later.slots` order.
  - Add `OVERNIGHTMAX` = 512 and update the class doc.
- `Engine/State.cls` `Read` l.36-70: add top-level `overnight`. It is `null` at day 0 and while `resetting`; otherwise it is `{day, date, consequences: Consequence.Overnight(run, day)}`. Update the doc l.1-21.
- `Engine/PlayThrough.cls`:
  - `Game` keeps the game's applied consequences `[{option, verb}]` (store, before its reset);
  - `Gather` l.387 sums them;
  - the report gains `later` = `[{option, verb, applied}]`, one per later effect of the season in content order, where `applied` is the number of games that applied it. This is information, not a fault.
  - Update the class doc.
- `Product/Security.cls` `ENGINEGRANTS` l.43: add `;INSERT ON SC_Data.RushLedger`.
- `Product/World.cls`: the class doc l.1-11 and the `InsertLedger` doc l.80-86 say that a later effect also writes a line in phase 1. The method is unchanged.
- Content:
  - `content/fixture-3day/scenes/expiry-whole-lot.json`: `whole-lot-keep` `effects` becomes `[{"verb": "write-off-lot", "share": 50, "after": 1, "overnight": <Design Notes 4>}]`.
  - `content/fixture-3day/scenes/humidity-damp-air.json`: `damp-air-dry` `effects` gains `{"verb": "dry-lot", "fee": 1, "after": 1, "overnight": <Design Notes 4>}` after its fee-2 effect.
  - `content/fixture-3day/playthrough.json` is regenerated. It is a real change, so it is kept.
- Docs and contract:
  - `docs/api.md`: l.11 (the `POST /day/advance` row: one sentence) and "The state" l.78-86 (the key list and an `overnight` bullet);
  - `tests/contract/state-shape.json`: `overnight` required, `["object", "null"]`.
- Tests: read-only helpers and patterns.
  - `Test/SupplierSceneCase.cls` `ChooseDay` l.73 (`expiryOption` 2 = keep; `humidityOption` 1 = dry), `SceneOf`, `Ledger` l.179;
  - `Test/ChoiceApplied.cls` `LotQuantity` l.31, `LedgerRows` l.38 (a scene's rows now include its `-later` rows);
  - `Test/HumidityScene.cls` `LeadLot` and `AssertVerbInItsOwnGame` l.234 (pattern);
  - `Test/Scene.cls` `UnitValue`;
  - `Test/Advance.cls` l.241-323 (in-process `Commit` with a plan);
  - `Test/GameCase.cls` `Unclean` l.225 (add `Consequence` to the store tables it counts);
  - `Test/WebApps.cls` l.120-141 (add `"TABLE SC_Data.RushLedger INSERT"`, sorted).

## Tasks & Acceptance

**Execution** (in order):
1. Measure first on `ocr-3-4-dev`. Record the results under a new Design Notes heading, "Measured (implement stage)", placed after "Decided in-stage". Every item is an inference until it is measured.
   - (a) With `INSERT ON SC_Data.RushLedger` granted, a day-2 advance over HTTP (as `OcuRushPlayer`, through `Turn`) inserts a later ledger line. Without the grant, it fails. If it fails with the grant too, stop `blocked` with the SQLCODE only.
   - (b) After day 2's world step, `OCR-<run>-D1-lot-2` holds 2,860 units, giving a fee of $171.60. `6742eed0-28ce-41d8-9e13-4f691b079fe2` holds 1,804 units, giving 902 written off.
   - (c) Day 2's advance-to-ready with a due consequence stays inside the 4 s gate limit.
2. `Content/Vocabulary.cls`, `Content/Effect.cls`, `Content/Loader.cls` (AC 5).
3. `Store/Consequence.cls`; `Engine/Later.cls`; `Engine/Composer.cls` `LaterFigures` (AC 1, 2, 4).
4. `Engine/Choice.cls` (`Split` use, `Seen`, `Carry`, public `Facts`) (AC 1).
5. `Engine/Advance.cls` (`Work` before detection, `Commit` applies) and `Product/Security.cls` (AC 1, 3, 6).
6. `Engine/State.cls`, `docs/api.md`, `tests/contract/state-shape.json` (AC 2).
7. `Engine/PlayThrough.cls`, the two fixture scenes, and the `Product/World.cls` docs (AC 7).
8. Shared-surface pins. Search `src/OcuRush/Test` and `tests/` first, for `whole-lot-keep`, `damp-air-dry`, `LedgerRows`, `effects.Count()`, `ENGINEGRANTS`, `RushLedger`, `Unclean`, `Commit(` and `"later"`.
   - `ContentLoader` l.499: the keep option now has one effect.
   - `WebApps` privileges list.
   - `GameCase.Unclean` store tables.
   - `ExpiryScene` keeps the day-1 lot before day 2 (l.223), so day 2 now writes off half of that lot. Its day-2 assertions concern day 2's own lot and the deltas around the choice, so it should stay green. Verify.
   - `Boundary`'s scan list gains `OcuRush.Engine.Later` and `OcuRush.Store.Consequence`.
   - `PlayThroughRun` asserts the report's `later`.
9. New and changed tests (Verification, "Tests"), then the hermeticity check, the gates and the mutations.

**Acceptance Criteria:**
- AC 1 (Story AC; AD-2, AD-1, AD-13; Rule 3; the Integration AC). Given `fixture-3day`, when `damp-air-dry` (and, in its own game, `whole-lot-keep`) is chosen on day 1 over real HTTP and day 2 is advanced over HTTP, then the consequence is applied in day 2's phase 1. The Matrix's lot write and ledger line exist, with the causing scene, option and verb, on day 2. The `Consequence` row is `applied`, and no other ledger line was added for the causing scene. (`LaterScene:TestADryingChoiceComesBackTheNextMorning`, `TestAKeptLotIsWrittenOffTheNextMorning`)
- AC 2 (Story AC: the overnight summary; AD-8). Given AC 1's day 2, when `GET /state` is read, then `overnight` is `{day: 2, date, consequences}`. `consequences` holds exactly one entry, whose `text` is the fixture's overnight line filled with figures equal to an independent read (the lot's units before and after, its part's name, and the ledger amount), whose `figures` carry sources, and whose `ledger` holds the line uids. A day with nothing due gives `[]`, and day 0 gives `null`. (the same two tests; `State` contract)
- AC 3 (Story AC: "in phase 1"). Given a due consequence, when `Commit` is refused or fails, then nothing of it is written and its row stays `scheduled`. When `Commit` succeeds, the lot and ledger writes are committed with the game row at `raising`, before `Raise` runs. (`LaterScene:TestAConsequenceIsPartOfPhaseOne`, in-process, cubes synced)
- AC 4 (consequence rules). Given in-memory effects, facts and after-step stock, when `Later.Split`, `Later.Work`'s pure parts and the overnight fill are called, then:
  - `Split` keeps the later effects apart;
  - the due day is the decision day plus `after`;
  - the quantity comes from the after-step stock, chained per lot;
  - a verb with writes is an error;
  - "came to nothing" gives no line and no view;
  - the uid has the planned form, and the payload holds `decidedDay`;
  - the overnight line is filled exactly, within its length limit.
  (`LaterRule` +5)
- AC 5 (AD-6; DW-109 vocabulary). Given a season, when it is loaded, then every Matrix "Bad content" case is refused with its path. The fixture loads with two later effects. `later.verbs` are lot verbs whose `Writes` is empty, and each has a class. (`ContentLoader:TestALaterEffectIsChecked`, `ContentVocabulary:TestEveryLaterVerbWritesNoProductRow`)
- AC 6 (DW-109 reset; AD-5). Given consequences scheduled on day 1, when `POST /game` answers, then no `Consequence` row is left and the fingerprint is the starting one. A `scheduled` row of another run is never applied by this run's advance. (`LaterScene:TestAResetRemovesEveryScheduledConsequence`)
- AC 7 (gates). Given fresh `ocr-3-4-*` stacks, when the unit gate, the shell suite and `ci/content-gate.sh <stack> fixture-3day` run, then all pass, with 544 declared and run. The report's `later` shows both later effects applied at least once. Its real change to `playthrough.json` is kept.

### Review Findings

Code review 2026-12-07 (follow-up review of the implement stage's patch pass; tier 1, mode full; layers blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor, all on the session's model). 0 decision-needed, 11 patch (all applied), 0 defer, 16 rejected. Fields: severity | fix-risk | footprint | spec-status.

- [x] [Review][Patch] `after` other than 1 was never used, so "the due day is the decision day plus `after`" (AC 4) was unpinned: a due day of the decision's day plus 1 passed every test (blind-hunter) — med | low | in-story | clear. `LaterRule` stores an `after` 3 row and asserts it is due on day 4 alone [src/OcuRush/Test/LaterRule.cls:54]
- [x] [Review][Patch] `Consequence.Overnight`'s due-day filter was never observed: without it day 3's state would list day 2's consequences again (verification-gap) — med | low | in-story | clear. `LaterRule` asserts the applied entry is not listed on the next day [src/OcuRush/Test/LaterRule.cls:54]
- [x] [Review][Patch] The advance's handling of a failed `Later.Work` was unpinned (Matrix "Read fails"), and the recorded AC 6 mutation went red only through it (verification-gap) — med | low | in-story | clear. `TestADryingChoiceComesBackTheNextMorning` stores a due row whose scene cannot be read: the HTTP advance is answered 500, the game stays at day 1, both rows `scheduled`, the lot and ledger untouched; with the row removed the advance is retried [src/OcuRush/Test/LaterScene.cls:74]
- [x] [Review][Patch] "and leaves no entry" for an unreadable scene could not fail: the row sorted first, so `Work` failed before any entry existed (verification-gap; implement patch pass) — med | low | in-story | clear. The row's scene id now sorts after the run's two scenes [src/OcuRush/Test/LaterScene.cls:176]
- [x] [Review][Patch] AC 6's lot and ledger checks of the old run's row could not fail: the row's scene had no event row and the markdown left the lot at 0 (verification-gap) — low | low | in-story | clear. The old run's row now names this game's own expiry scene, and the donation leaves 902 units a write-off would halve [src/OcuRush/Test/LaterScene.cls:299]
- [x] [Review][Patch] The `Advance` method doc lacked the `Later.Work` step and the summary's `overnight` (Code Map l.71-82) (acceptance-auditor, blind-hunter) — low | low | in-story | clear [src/OcuRush/Engine/Advance.cls:72]
- [x] [Review][Patch] Docs claimed more than the code: the `Later` class doc ("the same reads as at the choice", "keeps no entry", "another is an error"), the `LaterFigures` doc (the date's source names no path) and the `Advance` class doc's detector parenthesis (edge-case-hunter, blind-hunter) — low | low | in-story | clear [src/OcuRush/Engine/Later.cls:1; src/OcuRush/Engine/Composer.cls:174; src/OcuRush/Engine/Advance.cls:7]
- [x] [Review][Patch] `LaterRule:TestTheOvernightLineIsFilled` left call-log rows tagged run 7, a run a gate reaches (verification-gap) — low | low | in-story | clear. Its context is run 987007 [src/OcuRush/Test/LaterRule.cls:135]
- [x] [Review][Patch] `ContentVocabulary:TestEveryLaterVerbWritesNoProductRow` carried `tWrites` from one verb to the next, so its list check held for the first verb only (verification-gap) — low | low | in-story | clear [src/OcuRush/Test/ContentVocabulary.cls:119]
- [x] [Review][Patch] `StateRule.ReadyScene` called its overnight consequence a day-1 answer, which the engine cannot give (blind-hunter) — low | low | in-story | clear. Its doc says the consequence is a later day's, there so every contract key is present [src/OcuRush/Test/StateRule.cls:21]
- [x] [Review][Patch] Mutation lines: the patch pass's came-to-nothing and `Work`-failure assertions, AC 2's null at day 0 and AC 4's `Split` had none, and the U-47 line said a revoked grant turns the class red, which holds only for the method alone (verification-gap, review run) — low | low | in-story | clear. Recorded and corrected under Verification [spec `## Verification`]

Rejected:
- (acceptance-auditor) The Matrix's "Read fails" says the advance writes nothing, while the day's weather reading is written before `Work` — low; the fix edits the frozen Matrix; the reading staying is the advance's documented behavior and `Work` itself writes nothing (by-design).
- (edge-case-hunter, blind-hunter) A due row whose `Work` fails every time blocks the day until a new game — low; Decided in-stage 2 (an error fails the advance and is retried); failing one row alone needs a status beyond `scheduled` and `applied` (U-61's stored data, a veto item); no shipped content fails (wontfix-theoretical: real if a stack run shows a later effect failing two advances in a row).
- (edge-case-hunter, blind-hunter) The loader accepts an overnight line of 513 to 1,000 characters that `Fill` refuses at 512 — low; the scene texts have the same split (`Option.outcome` 1,000 against `OUTCOMEMAX` 512); a check needs a fault text beyond the ruled ones; the shipped lines are 100 and 169 characters (wontfix-theoretical: real if a season's overnight line fills to over 512 characters).
- (edge-case-hunter) The play-through passes when no game applied a later effect — spec-bound: `later` is "information, not a fault" (by-design).
- (edge-case-hunter) `Later.Apply` does not check that it holds the lock and a transaction — low; its one caller is `Commit`, under the lock in its transaction (wontfix-theoretical: real if a second caller appears).
- (edge-case-hunter) Scene ids sort as text, so D10 would come before D9 — false: the season is five days (owner-fixed) and a day's scenes are capped (AD-16), so no id has two digits there.
- (edge-case-hunter) A bare `TRollback` in the tests would roll back an outer transaction — false: `%UnitTest` opens no transaction around a method, and each test asserts `$TLevel` after.
- (blind-hunter) The reads behind an overnight line are not listed in `GET /state` — by-design: the ruled consequence is `{scene, option, verb, decidedOn, text, figures, ledger}`; the gateway logs each read with run, day and event uid (AD-8), and each figure names its source.
- (blind-hunter) Each due entry reads the lot and the part's lines twice (`Facts`, then `LotFigures`) — low; this review's fresh content gate measured advanceToReady max 2.501 s and 2.339 s against 3.3b's 2.484 s and 2.361 s, no measurable cost; the fix undoes the `LotFigures` reuse (wontfix-accepted reopen_if=a content gate's advanceToReady on a day with due consequences passes the 4 s limit).
- (blind-hunter) `Later.Work` lacks `World.Plan`'s "not under the world lock" check — low; its one caller runs before `Commit`, and `Choice.Facts`, which it calls, has no such check either (wontfix-theoretical: real if a caller under the world lock appears).
- (blind-hunter) The reused loader texts ("mark the object literal", "a slot of this kind") and `Composer.Filled`'s error words fit an overnight line badly — the loader texts' reuse is ruled (Design Notes 4, by-design); `Filled`'s words are a developer's error text, and a fix adds a parameter to a shared method (wontfix-accepted reopen_if=a content author or a player is shown an overnight fill error).
- (verification-gap) No test shows that the detectors read the stock the consequences leave — low; the wiring passes `Work`'s stock on, and the fixture has no consequence that changes a detection; a pin needs a scratch season or a detector double (wontfix-accepted reopen_if=a season's later effect acts on a lot a detector reads on its due day).
- (verification-gap) `LaterRule`'s "nothing is worked out" cannot fail — false: without `Resolve`'s output initialization the first verb's take is undefined and the test errors red.
- (verification-gap) `LaterNotCarried`'s route and `Seen` refusals cannot fail under a change to `Carry` — false as a defect: they pin that those refusals store nothing (a schedule at record time turns them red); the `Carry`-level cases carry QA's mutation.
- (verification-gap) The "due after the season" assertion pins only `Due`'s day filter — false as a defect: the claim is true, and the existing `season-over` refusal keeps an advance from passing the last day.
- (verification-gap) AC 7 still says 544 declared — the fix edits the spec under review; the QA block records 548.

## Spec Change Log

## Review Triage Log

### 2026-12-07 - Review pass
- verdicts: 29 findings - high 0, medium 2, low 27, false 0, maybe-false 0
- findings:
  - `[medium]` `[patch]` (verification-gap) `Later.Work`'s error path (a verb with no class, a scene whose facts cannot be read) has no test; the Matrix rows "Read fails" and "A verb that writes" were pinned only at `Resolve` - added to `LaterScene:TestAConsequenceIsPartOfPhaseOne` (two rolled-back rows: an unknown verb and an unknown scene, each `Work` not OK with no entry); mutation: `Work`'s `Catch` returns OK -> that test red (2 assertions).
  - `[medium]` `[patch]` (verification-gap) "Came to nothing" and "Due after the season" were not exercised through `Work`, `Apply` and the store - added to the same test (a stock holding none of the kept lot, one more row due on day 4): no take, no line, no entry, the row applied with no view, not listed, the row due after the season stays scheduled.
  - `[low]` `[patch]` (verification-gap) `LaterRule:TestALaterEffectWorksOnTheLotAsTheDayLeavesIt` used runs 7 and 8 in the real store, which a fresh stack reaches - now runs 987007 to 987009.
  - `[low]` `[patch]` (verification-gap) `LaterScene.AssertEntry`'s source check (`SourceText '= ""`) could not fail - now asks for an object with a rule or a path.
  - `[low]` `[patch]` (verification-gap) `ContentVocabulary:TestEveryLaterVerbWritesNoProductRow` read a missing writes list as "no product row" - now asserts the list exists, then its size.
  - `[low]` `[reject]` (verification-gap) the `give-away` case asserts only `StatusNotOK` - the verb-naming text is pinned for the three writing verbs in the same test; a verb with no class is named by `Choice.Effects` (existing).
  - `[low]` `[reject]` (verification-gap) `BAD-1` event case may fail before `Apply` - the `id = 999999` case beside it fails after the first entry's lot and ledger writes, which is the pin; this one is the second route.
  - `[low]` `[reject]` (verification-gap) clauses with no own `mutation:` line - Rule 19 asks one per AC; each AC has at least one.
  - `[low]` `[reject]` (verification-gap) `TestTheOvernightLineIsFilled` reads the kit part's name from the product - the install's data is the precedent of `ExpiryScene` and `EffectRule`, and the test says so.
  - `[low]` `[reject]` (verification-gap, blind-hunter) `summary.overnight` has no reader - the spec's Code Map for `Advance` asks for it.
  - `[low]` `[reject]` (blind-hunter, edge-case) an overnight template under 1,000 characters can fill to over 512 and fail the advance - scene texts have the same load-time and fill-time limits, and the failure is the ruled "advance returns the error and retries" (Decided in-stage 2); a long template is a content author's fault the loader cannot size without the figures.
  - `[low]` `[reject]` (blind-hunter) a failed `Work` blocks the day - ruled: "A read error fails the advance and writes nothing" (Decided in-stage 2); now pinned (patch 1).
  - `[low]` `[reject]` (blind-hunter, edge-case) a later effect that never applies still passes the play-through - the spec says `later` is "information, not a fault".
  - `[low]` `[reject]` (blind-hunter, edge-case) `PlayThrough.Applied` counts rows that came to nothing and swallows a read error - theoretical in a play-through that reads its own store; a failure there shows as `applied` 0, which `PlayThroughRun` pins for the fixture.
  - `[low]` `[reject]` (blind-hunter) the loader cannot size `after` against the season - the spec's Decided in-stage 4 ("due after the last day stays scheduled").
  - `[low]` `[reject]` (blind-hunter) `Later.Work` depends on the keys `Choice.Facts` reads from `seen`; `Vocabulary.Later()` re-parses the XData - `LaterScene` pins the call with a real `Facts` read; the parse is a cache hit of a compiled XData.
  - `[low]` `[reject]` (blind-hunter) `clickToApplied` max 0.582 s against the 0.5 s target - a measurement, inside the 1 s gate limit (recorded under Verification; the targets are never asserted).
  - `[low]` `[reject]` (blind-hunter) the `ContentVocabulary` check "not a verb of a truck" reads only the first kind - each later verb has one kind, and the test lists the verbs.
  - `[low]` `[reject]` (blind-hunter) no loader case for a non-integer `after`, no `Carry` test with two later effects, no test of an advance past the season - `ContentLoader` has the range cases; the two-effects-on-one-option path is the chained block and the fixture's two later effects; the season's end is the new row due on day 4.
  - `[low]` `[reject]` (edge-case) a lot missing from the day's stock reads as 0 units, so the effect comes to nothing - the stock is the world plan's for the whole inventory; a lot gone from it is a deleted lot, which no game path does.
  - `[low]` `[reject]` (edge-case) the active season has no day entry for a row's day - the season cannot change inside a run (AD-5), and the run's rows are cleared by reset.
  - `[low]` `[reject]` (edge-case, claim) scene-id order is text order, so day 10 sorts before day 2 - the state's scenes use the same order; the seasons are five days or fewer.
  - `[low]` `[reject]` (edge-case) the loader assumes `Vocab.later` exists - the vocabulary is this class's own XData.
  - `[low]` `[reject]` (edge-case) a `Carry` that commits a row after `Work` read `Due` - the advance refuses while a scene of the day is in play; a failed scene chosen again at the same moment as an advance is the only path and the row is still stored, never lost.
  - `[low]` `[reject]` (edge-case) a stored `View` that is not JSON makes `GET /state` fail - the view is written only by `Apply` from `ToJSON`.
  - `[low]` `[reject]` (intent-alignment, descriptive) the HTTP surface reaches the fee, the write-off, the reset and the old-run rows; the other Matrix rows are reached at `Work`, `Apply` and `Commit`, which the in-process test now covers for "Read fails", "Came to nothing" and "Due after the season".
  - `[low]` `[reject]` (intent-alignment) the advance's response body does not carry `overnight`; the intent names `GET /state`.
  - `[low]` `[reject]` (intent-alignment) the grant is in `ENGINEGRANTS` and the HTTP tests need it - confirmed by Task 1: without it the advance fails.
  - `[low]` `[reject]` (intent-alignment) the HTTP fee test cannot tell the after-step quantity from the choice-time one (both 2,860); `LaterRule` and `LaterScene` (1,000-unit stock) do.

## Design Notes

### For the lead's ruling (veto window; planned in full, built as written unless vetoed)

**1. Stored data (DW-109).**
- (a) *Where a scheduled consequence is stored:* the new table `OcuRush_Store.Consequence` (columns in the Code Map), in the engine's own store.
  - A row is written in `Choice.Carry`'s transaction (in the scene process), so a choice that is not carried out schedules nothing.
  - It is applied by the advance whose day is its `DueDay`, and no other.
  - Statuses are `scheduled`, then `applied`.
  - *Alternative rejected:* a `RushEvent` row of a new kind, because AD-2 closes the kinds and the event cube would count it.
  - *Alternative rejected:* a ledger row dated ahead, because the ledger cube and 3.4b's board would count a line that has not happened.
- (b) *Its AD-6 vocabulary term:* a **later effect**. That is an effect with `after` (a new parameter type, `days`, 1 to 7) and `overnight` (its line, slotted). The vocabulary's new `later` entry names the verbs that may be scheduled (`write-off-lot`, `dry-lot`) and the slots of the line (`date`, `item`, `lot`, `units`, `amount`). Content schema: `Content.Effect.after` and `Content.Effect.overnight`.
- (c) *The reset registry covering it:* unchanged. The row is cleared with the store by `Reset.ClearStore`, which deletes every persistent `OcuRush.Store.*` class and so needs no code. That is the precedent of `Store.Scene.Facts` (3.3b). What an applied consequence writes is already registered: `SC_Data.RushLedger` rows (`OCR-` uids, deleted) and `SC_Data.ProductInventory.quantity` (restored). So `Signature()` and the starting snapshot do not change. `Test.GameCase.Unclean` counts the new table.
- (d) *Ledger:*
  - lines are written in phase 1, on the request path;
  - uid `<sceneId>-later<seq>-L<n>` (at most 34 characters for a 6-digit run). It starts `OCR-<run>-`, and it sorts after the scene's own `-L<n>` lines;
  - `day` and `gameDate` are the due day's;
  - `sceneId` and `optionId` are the causing decision's ("ledgered with the decision that caused it");
  - `verb` is the effect's;
  - payload is the verb's own (`Payload`) plus `decidedDay`.
- (e) *State contract:* the top-level key `overnight` (Design Notes 4). `docs/api.md` and `tests/contract/state-shape.json` change together, and keys are only added.
- (f) *The play-through report* gains `later` (Code Map).
- (g) Not changed: the custom objects, the KPIs, the engine log's codes, the production items and settings, the gateway members and letters.

**2. Grant.**
- `OcuRushEngine` gains `INSERT ON SC_Data.RushLedger`, added to `ENGINEGRANTS` and `Test.WebApps`' list.
- This is the epic context's open decision ("a phase-1 consequence that writes the ledger is on the request path and needs a decision"). It is the same grant as `INSERT ON SC_Data.RushEvent`, which phase 1 already holds.
- The route test is `LaterScene`, over real HTTP as the unprivileged web user. Roles after the call equal roles before (existing `WebApps` and `Routes` pins).
- *Alternative rejected:* writing the lines from the scene process or phase 2. The AC requires phase 1, and the lines must commit atomically with the day.
- `OcuRushPlayer` does not change, and neither does the lot write: `UPDATE (quantity) ON SC_Data.ProductInventory` is already granted.

**3. Which verbs and options (the story's "choose which existing verbs").**
- `write-off-lot` (expiry) and `dry-lot` (humidity) may be scheduled. They are lot verbs with no product writes beyond the lot, so the existing `Effects` works them out on the due day unchanged.
- Supplier verbs are not schedulable. A truck's later-day facts (it may have landed, slipped further or been canceled) would need rules of their own. A waited truck already comes back on a later day through the world step (it lands on its slipped date).
- The fixture puts the later effects on `whole-lot-keep` (expiry C) and `damp-air-dry` (humidity B):
  - they are not option A, so the tests that choose option A are unaffected;
  - the play-through takes them on day 1 of games 3 and 2, so both are applied on day 2 (its `Pick` takes the least-taken option, the first among equals);
  - `short-dated-keep` is only ever taken on day 3, so a later effect there would never be applied.

**4. Public text** (plain US English, no digit, every figure through a slot). Each item is for the lead's ruling. No ruled text changes.
- Overnight lines (content):
  - `whole-lot-keep`: "Lot {lot} stayed on the shelf, too close to its expiry date to ship to customers. Overnight, {units} units of {item} were pulled and written off, worth {amount} at cost."
  - `damp-air-dry`: "The dehumidifiers kept running through the night to hold lot {lot} dry, which cost another {amount}."
  - The two outcome texts stay as ruled. They promise nothing for later, so a choice on the season's last day says nothing untrue. The consequence is told only when the product has applied it.
- Figure-source rule texts (in `figures`, as DW-138 showed these are public):
  - `units`: "the units the later effect took off the lot, from what the lot held after the day's world step";
  - `amount`: "what the later effect cost: minus the sum of its ledger lines, worked out from the lot's units and the part's unit cost";
  - `date`: the existing "the game date".
- Loader fault (content authors): "A later effect needs both after and overnight." Every other refusal reuses an existing text.
- `docs/api.md`:
  - The key list becomes `{"seat", "game", "scenes", "board", "result", "weather", "overnight"}`.
  - New bullet: "`overnight` is `null` at day 0 and while a reset is in progress. Otherwise it is `{"day", "date", "consequences"}`: the game day and date, and what earlier choices brought about overnight, before the day's events, in the order of the scenes that made them (`[]` when nothing came back that night). A consequence is `{"scene", "option", "verb", "decidedOn", "text", "figures", "ledger"}`: the id of the scene whose choice made it, the option chosen, the effect's verb, the game date the choice was made on, the plain line that says what happened, its figures (`{"slot", "value", "text", "source"}`, as in a scene's `real.figures`) and the uids of the ledger lines it wrote. A consequence that came to nothing, such as a write-off of a lot with no units left, is not listed."
  - Appended to the `POST /day/advance` row: "Before it raises the new day's events, it carries out what earlier choices set for that day; `GET /state` lists them in `overnight`."
- `state-shape.json` description of `overnight`: "What earlier choices brought about overnight on the game day: null at day 0 and while a reset is in progress; consequences is [] when nothing came back."

**5. Truthfulness.** A line is shown only for a consequence the product applied in that day's phase 1, with that day's figures. "Came to nothing" is not listed. A consequence due after the season is never shown.

**6. Spine (Rule 20, the lead's).** No AD's Rule changes:
- AD-2's phase 1 already holds "the world writes", and consequences are world writes through (e) methods;
- AD-5's registry lists product tables, and the store is cleared by its own rule.

Proposed for the lead:
- add to the "Player-request privileges" row: "Story 3.4 adds `INSERT` on `SC_Data.RushLedger`: a later effect's ledger lines are written in phase 1", citing the lead's ruling id for item 2;
- add to "Content files": "an effect with `after` and `overnight` is a later effect (Story 3.4)".

No owner-only item. No number stated as a product target changes. No AC contradicts an AD's Rule, and no NFR is unmeasurable (Rule 5).

### Decided in-stage (each reversible inside this story)

1. *The facts are read again on the due day* (`Choice.Facts`, the same reads as at the choice). The quantity is the lot's after the day's world step (`World.Plan`'s `stock`), chained across entries. A share is of what the lot holds that morning, and a take never conflicts with packing. The detectors read the stock the consequences leave.
2. *A read error fails the advance and writes nothing*, as a failed `World.Plan` read does, so a passing error is retried and nothing is dropped. There is no `failed` status and no new engine-log code. A persistent error would need a lot record or part cost the game has already read for the same lot. That is theoretical; it would become real if a stack run shows a later effect failing two advances in a row.
3. *Came to nothing* is `applied` with no line and no view, so it is not listed.
4. *A later effect due after the last day* stays `scheduled` until the reset. 3.4b may read it for the result.
5. *`days` is 1 to 7*: a week, a vocabulary bound, not a season fact.
6. *`overnight` is always an object from day 1 on*, with an empty list when nothing is due, so the page needs no special case.
7. *Order in phase 1:* world step, then consequences, then the day's event and scene rows, then the game row.
8. *No split.* Estimate: about 570 source lines in 14 files (new `Engine/Later.cls` about 220, `Store/Consequence.cls` about 110) and about 580 test lines. 3.3b, done in one pass, was about 520 and 750.
9. *Planning probes:* none. No stack was started, the dev slot was not called, and the forecast service was not contacted. The grant and the fixture figures are inferences from precedent (`INSERT ON SC_Data.RushEvent` in phase 1; `ExpiryScene`'s 1,804; 3.3b's 2,860 and $17,160.00), measured in Task 1. The tree was clean (HEAD `6f31170ec084cf4986fdd523fde34a4f1c1da56b`, `OCR-epic3`).

### Measured (implement stage)

Measured on the throwaway stack `ocr-3-4-dev` (fixture `fixture-3day`, recorded mode, real HTTP as the unprivileged web user), with `keep` (`whole-lot-keep`) and `dry` (`damp-air-dry`) chosen on day 1 and day 2 advanced over HTTP:
- (a) The grant. With `INSERT ON SC_Data.RushLedger` on `OcuRushEngine` (and nothing else changed), the day-2 advance answers 200 and inserts the two later ledger lines (`<scene>-later1-L1` for each scene), and the two `Consequence` rows read `applied`. With the grant revoked, the same advance answers 500 `server-error`, the game stays at day 1, no lot or ledger write remains and both rows stay `scheduled`; after the grant is back, the retried advance applies them exactly once (two `-later` ledger rows). The grant is enough: no other privilege was added or needed.
- (b) The figures. After day 2's world step `OCR-<run>-D1-lot-2` holds 2,860 units, so the later fee is minus $171.60 (1 percent of $17,160.00), and `6742eed0-28ce-41d8-9e13-4f691b079fe2` holds 1,804 units, so 902 are written off, at $4,961.00 at cost. The texts of both overnight lines came out as ruled.
- (c) Timing. Day 2's advance answered in 0.61 s and its scenes were ready 2.02 s after the call, with a due consequence, inside the 4 s limit of the gate (the play-through's own timings are inside it too, `PlayThroughRun`).
- The play-through's largest ledger count at a game's end is now 9 rows (it was 8): the write-off's line joins game 3's.

### Governing ADs (Rule 6)
- AD-1: (e) methods only; reads through `Dataset`.
- AD-2: phase 1 applies the consequences.
- AD-4: rules in content.
- AD-5: run-scoped rows; reset coverage.
- AD-6: vocabulary `later`, schema, loader.
- AD-7: the play-through is rerun.
- AD-8: slots and sources.
- AD-12: `ocr-3-4-*` stacks only.
- AD-13: one engine grant.
- AD-16: not a scene; the cap is untouched.
- AD-17: the gate limits.
- AD-19: no clock read; deterministic.
- Conventions: World step, Concurrency (reads before the lock), Content files, Output, Public text, Player-request privileges.

### Integration (Rules 1-2)
- Integration AC: AC 1 and AC 2. The consumer is `GET /state` over real HTTP, whose `overnight` comes from the store row phase 1 wrote, with the product's ledger rows and lot read back independently.
- Consumes: `Choice.Facts`/`Effects`/`Carry`, `EffectVerb` verbs, `World.Plan`'s stock, `Composer.LotFigures`/`Filled`, `Product.World.SetLotQuantity`/`InsertLedger`, `Reset.ClearStore`, `Store.Scene.Facts`.
- Consumed-by:
  - 3.4b (the board's ledger figures include later lines on their due day; the result may report consequences still `scheduled`);
  - 4.1 (the page renders `overnight` at `dayStart`);
  - 6.x (Rush Week's later effects);
  - 7.1 (the dashboard's ledger KPIs).

### Extend, don't copy (Rule 2)
- `Later.Work` works effects out through `Choice.Effects` and reads facts through `Choice.Facts` (made public), not copies.
- `LaterFigures` reuses `LotFigures`, `Figure`, `Record` and the formats, and the line is filled by `Composer.Filled`.
- `Later.Apply` writes through the existing `SetLotQuantity` and `InsertLedger`.
- `Store.Consequence` follows `Store.Scene`'s patterns (`KeepView`, `ForDay`).
- The loader reuses `CheckOneText` and the range text.

### Ledger (Rule 17)
- DW-109 (routed here): addressed. Storage, vocabulary term and registry coverage are decided in item 1(a) to (c), and AC 5 and AC 6 pin them.

**No network in tests:** no unit test, shell test, content-gate run or probe may reach the real forecast service. `GameCase` keeps every test in recorded mode. Live-mode tests use `OcuRush.Test.WeatherStub` only. No real request is planned or allowed in this story.

### Lead rulings (U-61, veto window; decided 2026-12-07)

Accepted as planned: Design Notes "For the lead's ruling" items 1 to 6, built exactly as written.
- Item 1 (stored data, DW-109): `OcuRush_Store.Consequence`, the AD-6 term "later effect" (`after` 1..7 days, `overnight`), the vocabulary's `later` entry (`write-off-lot`, `dry-lot`), the ledger uid `<sceneId>-later<seq>-L<n>` with `decidedDay`, the state key `overnight` (keys only added; `docs/api.md` and `tests/contract/state-shape.json` change together), and the play-through report's `later`. The reset registry is unchanged; `Test.GameCase.Unclean` counts the new table.
- Item 2 (grant): `OcuRushEngine` gains exactly `INSERT ON SC_Data.RushLedger`, nothing else. `OcuRushPlayer` is unchanged. **U-47's condition stands:** `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` keeps an exact list — update that list by exactly this one grant and record a mutation that turns it red (an extra grant, and the missing grant). No other role, grant or privilege changes.
- Item 3 (verbs and fixture options): as planned.
- Items 4 and 5 (public text): every text exactly as written in item 4. **The text is public and ruled: keep it word for word; any wording change the implementation needs goes back to the lead as `## Clarification Needed`.** No digit in text; every figure is a slot. A consequence line is shown only for a consequence the product applied that night.
- Item 6 (spine): the lead extended the "Player-request privileges" and "Content files" rows (lint 0 findings).
- Task 1's grant measurement is a gate: if the day-2 advance cannot write the ledger line with exactly this grant, stop `blocked` with the figures. Never widen a role further to make it pass.

**No network in tests:** no unit test, shell test, content-gate run or probe may reach the real forecast service (`GameCase` starts every test in recorded mode).

**Print rule (every stage):** when a test or probe fails, send its output to a file under `/private/tmp/claude-501/s/409686680537/scratchpad/impl-3-4/` (QA: `qa-3-4/`; review: `cr-3-4/`) and print only the failing test's name, the assertion's line number and codes.

## Verification

Run from `/Users/jbrandt/git/contests/contest-50/OcuRush`, and check `git rev-parse --show-toplevel` first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`. Never read or write `_bmad-output/unattended`, and never run `_bmad/scripts/unattended-inbox.sh`. Never `rm` a computed path (Rule 22): restore with `git checkout -- <file>` or `cp`. Pass all of this, the working directory and Rule 13's read-once rule to every subagent.
- Every command runs in the foreground with `timeout: 600000`, one class or batch per call, and each finishes under 150 s. Never use `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once.
- State-changing work runs only on `ocr-3-4-*` stacks this run starts and removes, at most two at once, on 127.0.0.1. The dev slot `c50-rush-a` (`server` `ocurush-slot-a` on every MCP call) is for read-only probing. Touch no other instance.
- 🔒 Never print a credential value, an engine-log row's text, a capture's text, a failed assertion's text, a product error text, or any query result that could hold the service password. Print counts, booleans and codes, or text that `OcuRush.Product.Gateway.SecretIn` has cleared. When a test or probe fails, send its output to a file under `/private/tmp/claude-501/s/409686680537/scratchpad/<stage>-3-4/` (`impl-3-4/`, `qa-3-4/`, `cr-3-4/`), and print only names, line numbers and codes (for example `grep -oE '^FAIL [A-Za-z.]+'`). Pass this paragraph to any subagent.
- No unit test, shell test, content gate or probe reaches `api.weather.gov`. `GameCase` keeps starting every test in recorded mode.
- Unit tests assert timing only against the gate's bounds, never the targets. A test that steps days in-process calls `Reset.SyncCubes()` after each day. A test that plays day 1 to its end chooses the humidity scene too, and days 2 and 3 the supplier scene.
- **Shared surfaces:**
  - `Content.Vocabulary` (`later`, `paramTypes.days`) and `Content.Effect`'s fields (`ContentVocabulary`, `ContentLoader`);
  - the fixture's `whole-lot-keep` and `damp-air-dry` effects (`ContentLoader` l.499, `ExpiryScene`, `HumidityScene`, `ChoiceAgain`, `ChoiceStale`);
  - a scene's ledger rows now include its `-later` rows on the due day (`LedgerRows`);
  - the state keys (`overnight`) and `tests/contract/state-shape.json`;
  - `OcuRushEngine`'s privileges (`WebApps`);
  - the store tables (`GameCase.Unclean`);
  - `Advance.Commit`'s signature (optional argument);
  - `Boundary`'s scan list;
  - the play-through report (`later`, rows, hash);
  - the declared count, 533 → 544.
- Every test added or changed passes on a fresh environment, in either order.

**Tests** (533 → 544 declared; +11):
- **New** `Test/LaterRule.cls` (pure, +5):
  - `TestSplitKeepsTheLaterEffectsApart`;
  - `TestALaterEffectWorksOnTheLotAsTheDayLeavesIt` (after-step quantity, chaining, the uid form, `decidedDay`);
  - `TestALaterVerbThatWritesIsAnError`;
  - `TestALaterEffectThatComesToNothingWritesNoLine`;
  - `TestTheOvernightLineIsFilled` (exact Matrix text; length limit).
- **New** `Test/LaterScene.cls` (`Extends OcuRush.Test.SupplierSceneCase`, +4):
  - `TestADryingChoiceComesBackTheNextMorning` (AC 1, AC 2; HTTP);
  - `TestAKeptLotIsWrittenOffTheNextMorning` (AC 1, AC 2; HTTP; the lot 1,804 → 902);
  - `TestAConsequenceIsPartOfPhaseOne` (AC 3; in-process `Plan`/`Later.Work`/`Commit`, a refused `Commit`, then a good one; `Reset.SyncCubes()` after);
  - `TestAResetRemovesEveryScheduledConsequence` (AC 6; `POST /game`, an old-run row).
- `Test/ContentLoader.cls` +1: `TestALaterEffectIsChecked` (each "Bad content" case, with the ruled fault text).
- `Test/ContentVocabulary.cls` +1: `TestEveryLaterVerbWritesNoProductRow`.
- Changed, with no count change: `ContentLoader` (fixture keep option), `WebApps` (list), `GameCase.Unclean`, `Boundary` (scan list), `PlayThroughRun` (`later` in the report), `State` (`overnight` null at day 0 against the contract), and any pin found in Task 8.

**Commands:**
- (loop) `bash ci/stack.sh up 3-4 dev`. Expected: `project=ocr-3-4-dev` and `web=127.0.0.1:<port>`.
  - Copy each changed file in with `docker compose -f docker-compose.yml -p ocr-3-4-dev cp <file> iris:/opt/ocurush/<path>`, then `Do $SYSTEM.OBJ.Load("<path>","ck")` in `iris session IRIS -U SC`. In a session, use `$System.Status.IsOK(sc)`, since `$$$` macros do not expand there.
  - After a content or `ENGINEGRANTS` change: `Do ##class(OcuRush.Install.Installer).ActivateSeason("fixture-3day")` (and `EnsureEngineAccess` for the grant), then `Reset`.
  - After a host changes, restart the production.
- (once) Task 1 (a) to (c) on `ocr-3-4-dev`, printing only uids, counts, booleans, SQLCODEs and ms.
- (loop) One class per call among `LaterRule`, `LaterScene`, `ContentLoader`, `ContentVocabulary`, `EffectRule`, `ChoiceRule`, `State`, `WebApps`, `Boundary`, `Clock`, `ExpiryScene` and `HumidityScene`: `OCR_UNIT_STACK=ocr-3-4-dev OCR_UNIT_CLASSES='<class>' bash ci/unit-test.sh > /private/tmp/claude-501/s/409686680537/scratchpad/impl-3-4/<class>.txt 2>&1`. Print the exit code and the `unit:` counts line only. Expected: no failed method. Record each class's time.
- (once) Unit gate on a fresh `ocr-3-4-f1` (`bash ci/stack.sh up 3-4 f1`), one call per batch, with output to the scratchpad, printing the exit code and counts only. The batches:
  - `AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild WeatherRule HumidityRule LaterRule`
  - `CustomCubes CustomObjects Gateway`
  - `Generator Installer Issues Kit ProductMemberMap`
  - `Production ResetRegistry SeasonActivation ServiceUser`
  - `WebApps WorldLock WorldPlan WorldRule`
  - `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule EngineLog`
  - each alone: `Scene`, `SceneFinal`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`, `PlayThrough`, `PlayThroughFault`, `LaterScene`, `HumidityScene`, `HumidityCap`, `WeatherAhead`, `WeatherGuard`, `Weather`, `Advance`, `Routes`, `NextLot`, `ExpiryScene`, `Reset`, `World`, `Choice`, `ChoiceApplied`, `ChoiceAgain`, `ChoiceStale`, `PlayThroughRun`, `AdvanceRepair`, `SupplierOnTime`, `SupplierOnTimeGame`, `Slip`, `SupplierScene`, `SupplierSceneGames`.

  A class or batch past 140 s is split (a class by its methods, as 3.3b's gate did). Expected: every call passes, with 544 declared and run.
- (once) Hermeticity on `ocr-3-4-f1` before it is removed: each `LaterScene` method alone in reverse order, then `LaterRule`, `ContentLoader` and `WebApps`. Expected: pass; `Unclean()` ""; no `Consequence` row; mode `recorded`. Then `bash ci/stack.sh down ocr-3-4-f1`.
- (once) Content gate on a fresh `ocr-3-4-cg`:
  - `OCR_CONTENT_GATE_TIMEOUT=140 bash ci/content-gate.sh ocr-3-4-cg fixture-3day > /private/tmp/claude-501/s/409686680537/scratchpad/impl-3-4/content-gate.txt 2>&1`, then `bash ci/gate.sh content`. Expected: `PASS fixture-3day`, `PASS content`.
  - With `jq`, print only booleans, counts and `timings.*.max`:
    - 11 option ids taken;
    - `later` lists `whole-lot-keep`/`write-off-lot` and `damp-air-dry`/`dry-lot`, each with `applied` ≥ 1;
    - `unreachable`, `literal` and `faults` are empty;
    - `RushEvent` 5 and `HumidityReading` 3;
    - `fingerprint` `starting`.
  - **Keep** the regenerated `content/fixture-3day/playthrough.json`. It is a real change: the season hash (two scene files), the new `later` key and the ledger rows. Then `bash ci/stack.sh down ocr-3-4-cg`.
- (once) `bash ci/gate.sh shell` with no `ocr-*` project up. Expected: `PASS shell`, including the `state-shape.json` contract test.
- (once) Mutations (Rule 19), each loaded from a scratchpad copy on `ocr-3-4-dev` and never by editing the repository. Afterwards, reload the repository file and confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC 1: `Carry` skips `Schedule` → `LaterScene:TestADrying…` red. `Later.Apply` skips `InsertLedger` → `TestADrying…` and `TestAKeptLot…` red.
  - AC 2: `State` drops `overnight` → `TestADrying…` red. `LaterFigures` takes `amount` as the sum without the minus sign → `TestAKeptLot…` and `LaterRule:TestTheOvernightLine…` red.
  - AC 3: `Later.Apply` is called after `Commit`'s `TCommit` (outside the transaction) → `TestAConsequenceIsPartOfPhaseOne` red.
  - AC 4: `Work` uses the read quantity, not the after-step stock → `LaterRule:TestALaterEffectWorks…` red. `Work` ignores non-empty writes → `TestALaterVerbThatWrites…` red.
  - AC 5: the loader accepts `after` without `overnight` → `ContentLoader:TestALaterEffect…` red. Adding `expedite-truck` to `later.verbs` → `ContentVocabulary:TestEveryLaterVerb…` red.
  - AC 6: `Consequence.Due` ignores `Run` → `TestAResetRemoves…` red.
  - AC 7: the play-through omits `later` → `PlayThroughRun` red.

**Manual checks:**
- `git diff` touches no spine, `epics.md`, `ci/`, `ASSETS.md`, `Engine/ResetRegistry.cls`, `Install/CustomObjects.cls`, `Install/KpiDefinitions.cls`, `Install/ProductionItems.cls` or `BI/`. `Product/Security.cls` changes only `ENGINEGRANTS`.
- Every public text matches Design Notes 4 word for word. No ASCII digit appears in content narrative. No non-ASCII character appears in code.
- At the end, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-3-4-*`.

**Recorded results (implement stage; mutation lines, Rule 19):**
- Unit gate on a fresh `ocr-3-4-f1`: every batch and single class passed, 544 declared and run (after `StateRule`'s fixtures gained `overnight`, 72 keys to 87). `LaterScene` ran per method (about 46, 46, 9 and 59 s), forward and in reverse order; `LaterRule`, `ContentLoader` and `WebApps` after it passed; afterwards `Unclean()` was "", no `Consequence` row remained and the mode was `recorded`.
- Content gate on a fresh `ocr-3-4-cg`: `PASS fixture-3day`, `PASS content`; `later` lists `whole-lot-keep`/`write-off-lot` and `damp-air-dry`/`dry-lot`, each `applied` 1; `unreachable`, `literal`, `faults` empty; `RushEvent` 5, `HumidityReading` 3, `RushLedger` 9; fingerprint `starting`; timings max: advance-to-ready 2.248 s, click-to-applied 0.582 s, reset 0.742 s. `playthrough.json` kept (hash, `later`, ledger rows 8 to 9).
- `bash ci/gate.sh shell`: `PASS shell`.
- mutation: `Carry` skips `Schedule` -> `LaterScene:TestADryingChoiceComesBackTheNextMorning` red.
- mutation: `Later.Apply` skips `InsertLedger` -> `TestADrying...` and `TestAKeptLotIsWrittenOffTheNextMorning` red.
- mutation: `State` drops `overnight` -> `TestADrying...` red.
- mutation: `LaterFigures` amount without the minus sign -> `TestAKeptLot...` and `LaterRule:TestTheOvernightLineIsFilled` red.
- mutation: `Later.Apply` after `Commit`'s `TCommit` -> `TestAConsequenceIsPartOfPhaseOne` red.
- mutation: `Resolve` keeps the read quantity -> `LaterRule:TestALaterEffectWorksOnTheLotAsTheDayLeavesIt` red; `Work` reads `facts.quantity`, or skips the per-lot chaining -> `TestAConsequenceIsPartOfPhaseOne` red; writes check disabled -> `LaterRule:TestALaterVerbThatWritesIsAnError` red.
- mutation: loader accepts `after` without `overnight` -> `ContentLoader:TestALaterEffectIsChecked` red; `expedite-truck` in `later.verbs` -> `ContentVocabulary:TestEveryLaterVerbWritesNoProductRow` red.
- mutation: `Consequence.Due` ignores `Run` -> `LaterScene:TestAResetRemovesEveryScheduledConsequence` red.
- mutation: the play-through omits `later` -> `PlayThroughRun` red.
- mutation (U-47): the role's list in `WebApps` lacks the grant, or the role holds one more (`GRANT UPDATE ON SC_Data.RushLedger TO OcuRushEngine`) -> `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` red in a run of the class; the grant revoked from the role -> that method red when it runs alone (in a run of the class, `TestEnsureEngineAccessRepairsDrift` runs first and puts a revoked privilege back).

**QA stage (2026-12-06; throwaway stack `ocr-3-4-dev`, removed at the end).** Every AC and Matrix row was checked against the existing tests. Pinned already: AC 1 to AC 7; the two overnight lines, the two figure-source texts (`LaterRule:TestTheOvernightLineIsFilled`) and the loader fault (`ContentLoader:TestALaterEffectIsChecked`), word for word. Two gaps found and closed; nothing else was added:
- Gap 1 (Task "a choice that is refused, stale or not carried out schedules nothing"): no test asserted that a choice the route refuses, a stale completion, an expired one, or a carry that fails after the row was written leaves no `Consequence` row.
- Gap 2 (the real-HTTP path as the unprivileged web user): the roles-after-equal-roles-before pin (`Routes`) advanced day 1, where no later effect is due, so the new `INSERT ON SC_Data.RushLedger` write was never under that check.
- (QA) `src/OcuRush/Test/LaterNotCarried.cls` (new, +3): `TestARefusedOrStaleChoiceSchedulesNothing`, `TestACarriedOutChoiceSchedulesItsConsequenceOnce`, `TestAChoiceThatFailsAfterSchedulingLeavesNoConsequence`.
- (QA) `src/OcuRush/Test/ChoiceLaterDouble.cls` (new, a double of `Engine.Choice` whose last write, the decision to `applied`, fails; no test of its own).
- (QA) `src/OcuRush/Test/LaterRoles.cls` (new, +1): `TestALaterEffectIsAppliedUnderTheEngineRoleForThatCallOnly`.
- Declared tests 544 to 548.
- mutation: `Engine.Choice.Carry` stores the consequence before the refusal check (a refused choice schedules) -> `LaterNotCarried:TestARefusedOrStaleChoiceSchedulesNothing` red (the other two red as well).
- mutation: `Engine.Choice.Carry` commits the stored consequence at once (`TCommit`, `TStart`), outside the decision's transaction -> `LaterNotCarried:TestAChoiceThatFailsAfterSchedulingLeavesNoConsequence` red (the other two green).
- mutation: `Engine.Turn.Serve` without `New $ROLES` (the engine role outlives the call) -> `LaterRoles:TestALaterEffectIsAppliedUnderTheEngineRoleForThatCallOnly` red.
- mutation: `Later.Apply` writes the ledger line with another option id -> `LaterRoles:TestALaterEffectIsAppliedUnderTheEngineRoleForThatCallOnly` red.
- mutation: `Reset.ClearStore` skips `OcuRush.Store.Consequence` -> `LaterScene:TestAResetRemovesEveryScheduledConsequence` red (a reset between scheduling and the due day; an existing test, now shown red).
- Each mutation was loaded from a scratchpad copy and reverted by reloading the repository file; each file is byte-identical to the repository's (`cmp`), and `git status --short` shows only the three new test files.
- Runs on `ocr-3-4-dev`: `LaterNotCarried` 3 of 3 (about 12 s), `LaterRoles` 1 of 1 (about 47 s), the two as one batch (about 56 s), `Boundary` 15 of 15, `Clock` 3 of 3. After them `Unclean()` was "", no `Consequence` row remained and the mode was `recorded`.

**Code review (2026-12-07; throwaway stacks `ocr-3-4-cg`, `ocr-3-4-f1` and `ocr-3-4-cg2`, all removed).** Gates on fresh stacks built from the final tree, after the review's patches:
- Unit gate on `ocr-3-4-f1`: every batch and single class passed, 548 declared and 548 run (`LaterScene` per method: 47, 46, 9 and 59 s). Afterwards `Unclean()` was "" and no `Consequence` row remained.
- Content gate on `ocr-3-4-cg2`, twice: `PASS` both; `later` both applied 1; `unreachable`, `literal`, `faults` empty; `RushLedger` 9; fingerprint `starting`; 11 options taken. Timing maxima, run 1 and run 2: advanceToReady 2.385 s and 2.175 s, clickToApplied 0.663 s and 0.212 s, reset 0.801 s and 0.811 s. Two earlier runs on fresh `ocr-3-4-cg` (same product code, before the doc-only patches): advanceToReady 2.501 s and 2.339 s, clickToApplied 0.584 s and 0.215 s, reset 0.774 s and 0.715 s. `playthrough.json` changed in timings only each time and was restored to `0d7cfd9`'s bytes.
- `bash ci/gate.sh shell` with no `ocr-*` project up: `PASS shell`.

Each mutation was loaded from a scratchpad copy into `ocr-3-4-cg` and reverted by loading the repository file again; the target test ran alone:
- mutation: `Later.Work` composes a view for an entry with no lines -> `LaterScene:TestAConsequenceIsPartOfPhaseOne` red (3 assertions: came to nothing has no entry and is not listed).
- mutation: `Later.Work`'s `Catch` keeps the entries it made -> `LaterScene:TestAConsequenceIsPartOfPhaseOne` red (2 assertions: the unknown verb and the unreadable scene, each after earlier entries).
- mutation: `Consequence.Schedule` dues a row on the decision's day plus 1 -> `LaterRule:TestALaterEffectWorksOnTheLotAsTheDayLeavesIt` red (2 assertions: the `after` 3 row).
- mutation: `Consequence.Overnight` drops `DueDay = ?` -> `LaterRule:TestALaterEffectWorksOnTheLotAsTheDayLeavesIt` red (the entry is listed on its due day alone).
- mutation: `Advance.Advance` calls `Later.Work` with `Do` (its error is ignored) -> `LaterScene:TestADryingChoiceComesBackTheNextMorning` red (6 assertions: the advance with an unreadable due row is answered 500 and writes nothing).
- mutation: `Consequence.Due` and `Consequence.MarkApplied` both ignore `Run` -> `LaterScene:TestAResetRemovesEveryScheduledConsequence` red (2 assertions: the old run's row on this game's scene stays `scheduled`, the lot and the ledger as the donation left them). `Due` alone ignoring `Run` fails that advance at `MarkApplied`.
- mutation: `Later.Split` keeps no effect apart -> `LaterRule:TestSplitKeepsTheLaterEffectsApart` red.
- mutation: `State.Read` sets `overnight` from day 0 -> `State:TestTheStateAtDayZeroAndDuringAStoppedReset` red.
- The repository's files are unchanged by the mutations (`git status --short` shows only the review's patches and QA's three files).

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** A content effect may carry `after` and `overnight`. When a choice is carried out, such a later effect is stored as an `OcuRush_Store.Consequence` row (`scheduled`, due on the decision's day plus `after`) in the transaction that marks the decision `applied`. The advance to the due day works it out before the lock on the lot as the day's world step leaves it (`Later.Work`, through `Choice.Facts` and `Choice.Effects`), and phase 1 applies it after the world step (`Later.Apply`: lot quantity, ledger lines, row `applied` with its overnight entry). `GET /state` lists the day's entries in a new top-level `overnight`. The fixture's `whole-lot-keep` (write-off of 50 percent, after 1) and `damp-air-dry` (fee 1, after 1) carry the two later effects, with the ruled lines. `OcuRushEngine` gained `INSERT ON SC_Data.RushLedger`, nothing else. The grant was measured first: with it the day-2 advance writes the line, without it the advance fails and nothing is written.

**Files changed.**
- `src/OcuRush/Content/Vocabulary.cls`, `Effect.cls`, `Loader.cls`: the `later` entry, `days` type, `after` and `overnight`, `CheckLater`.
- `src/OcuRush/Store/Consequence.cls` (new), `Engine/Later.cls` (new): the store and the later-effect work and apply.
- `src/OcuRush/Engine/Choice.cls`, `Advance.cls`, `Composer.cls`, `State.cls`, `PlayThrough.cls`: split and schedule, work before the lock and apply in phase 1, `LaterFigures`, `overnight` in the state, `later` in the report.
- `src/OcuRush/Product/Security.cls`, `Product/World.cls`: the one grant; docs.
- `content/fixture-3day/scenes/expiry-whole-lot.json`, `humidity-damp-air.json`, `playthrough.json`: the two later effects; the regenerated report (season hash, `later`, ledger rows 8 to 9, new timing maxima), kept.
- `docs/api.md`, `tests/contract/state-shape.json`: `overnight`.
- Tests: new `Test/LaterRule.cls` (+5), `Test/LaterScene.cls` (+4), `ContentLoader` +1, `ContentVocabulary` +1; changed `WebApps`, `GameCase`, `Boundary`, `State`, `StateRule`, `HumidityScene`, `PlayThroughRun`, `ChoiceRaceDouble`.

**Review.** 29 findings from the four layers: 2 medium patched (the `Work` error path and the "came to nothing" and "due after the season" paths now have tests), 3 low patched (test hermeticity of `LaterRule`, the source assertion, the writes assertion), 0 deferred, 24 low rejected with the recorded reasons. No HIGH.

**Follow-up review recommended: true.** Two mediums were patched. The unverified risk: the new `Work` failure and "came to nothing" assertions in `TestAConsequenceIsPartOfPhaseOne` were run on one stack and shown red by one mutation; they are test-only.

**Verification.** Fresh `ocr-3-4-f1`: every batch and single class passed, 544 declared and run, then the changed classes again on `ocr-3-4-p1` after the patches (`LaterScene` per method, `LaterRule`, `ContentVocabulary`, `ContentLoader`, `Boundary`, `Clock`). Hermeticity (reverse order, `Unclean()` "", no `Consequence` row, mode `recorded`), content gate on `ocr-3-4-cg` (`PASS fixture-3day`, `PASS content`; timing maxima: advance-to-ready 2.248 s, click-to-applied 0.582 s, reset 0.742 s) and `bash ci/gate.sh shell` (`PASS shell`) passed. All `ocr-3-4-*` stacks are removed.

**Residual risks.** `clickToApplied`'s maximum, 0.582 s, is over the 0.5 s product target (inside the 1 s gate limit; it was 0.245 s in the last committed report), from 18 samples on one stack; the lead may want a second reading. `LaterScene` runs about 160 s as a class, so its gate runs per method. The first implement pass sent two `unit-test.sh` runs in one message on its own stack (both passed).
