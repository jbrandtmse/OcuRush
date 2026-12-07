---
title: 'Story 3.2b: The expiry scene names the next good lot'
type: 'feature'
created: '2026-12-06'
status: 'done'
baseline_revision: 'd8fef0527dca870cee0f82ddd10c2a99f0ecc2f6'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** Task 2's rule now has a public route (`GET /ocurush/api/lots/next/<itemId>`, Story 3.2), but the expiry scene does not use it. A scene says that a lot is short-dated and never says which lot packing takes next, so what a player sees on the dock does not match what a judge can check. The expiry kind also has only two verbs (`sell-lot`, `write-off-lot`), and the story asks for at least three. Separately, the supplier scene's stakes sentence puts the KPI's rounded-up share beside its counts as if they were equal (DW-126, ruling U-51).

**Approach:** The expiry detector also names the lead part's next good lot with `Lots.Next` (the head of `Lots.Good`, the function the route serves), on the stock it already holds, and records it in the event's payload. The composer reads that lot's record and fills four new slots. The fixture's two expiry scenes name it. A third expiry verb, `donate-lot`, gives a share of the lot away; it extends `write-off-lot`. The supplier stakes text becomes U-51's sentence. A real-HTTP test shows that each day's expiry scene names the lot the route answers for the same date, and that each expiry verb writes its ledger lines and changes only the lot's row.

## Boundaries & Constraints

**Always:**
- AD-14: one rule. The detector names the next lot only through `Lots.Next`; it decides crossing lots through `Lots.Good` as today. Packing (`World.Draw`) keeps `Lots.Good`. No class of ours holds a second good-lot rule.
- AD-8: every new figure resolves through the gateway (`Product.Dataset.GetRecord`) with its source, and every composer call carries `{run, day, eventUid}`.
- AD-6: each new slot and the new verb are in `OcuRush.Content.Vocabulary`; the verb has one class `OcuRush.Engine.Effect.DonateLot`.
- AD-19: the detector stays pure and reads no clock; days are counted from the game date.
- AD-1, AD-5, AD-13: the new verb writes only through the existing `Choice.Carry` path (`SetLotQuantity`, `InsertLedger`); no grant, gateway method, letter or registry entry changes.
- Public text is exactly the text under Design Notes, and is marked for the lead's ruling. Narrative text holds no ASCII digit.
- Assertion messages carry codes, uids and counts only. Credentials are checked only through `Gateway.SecretIn`.
- Extend the siblings named under Design Notes; do not copy them.

**Never:**
- A change to `Lots.Good`, `Lots.Next`, `Lots.NextInStock`, the route `GET /lots/next/<itemId>`, its texts, `docs/api.md` or `tests/contract/state-shape.json`.
- A change to packing, slips, landings, the supplier verbs, `Choice.Effects` or `Choice.Carry`.
- A new KPI, product column, registry table or column, store field, season-file field, trigger condition, grant, (e) method or gateway letter.
- A change to a number the PRD or epics state as a product target.

## I/O & Edge-Case Matrix

`fixture-3day`, played over real HTTP as the unprivileged web user. Day 0 is 2026-12-11; days 1 to 3 are December 14 to 16. Lead lots (unchanged): day 1 `PART010` 1,804 units, 20 days left (`expiry-whole-lot`); day 2 `PART012` 762, 21 (`expiry-short-dated`); day 3 `PART011` 164, 21 (`expiry-short-dated`).

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Next lot named | Each day, once its scenes are ready | The expiry scene's `nextLot`, `nextUnits`, `nextExpiresOn` and `nextDaysLeft` figures equal `lot.uid`, `lot.quantity`, the first 10 characters of `lot.expirationDate` and `lot.daysLeft` of `GET /lots/next/<lead part>?asOf=<game date>`. They also equal the independent reference (`SeasonActivation.Figures` over the stock read then) and the event payload's `next`. The situation holds the `nextLot` text. | none |
| Next lot unchanged by an expiry choice | Day 1, after option B (`donate-lot`) is applied | `GET /lots/next/PART010` answers the same lot as before the choice: the crossing lot was never good | none |
| Lead part has no good lot | Pure `Detect` over stock in which the lead part has no good lot on the date | The facts have no `next` key; the rest is as today | none at detection |
| Compose with no next lot | An expiry event row whose payload has no `next`, for a part with a unit cost | `Compose` is an error that names the scene, the part and "no good lot"; no view. The scene then fails by the final-state rules (10 s) with its existing message. | as other compose errors |
| Donate | Day 1, option B `whole-lot-donate` (`donate-lot`, share 50) | The lot holds 902 units; one ledger line `L1` `donate-lot` `stock` −902 units, −4961.00. Of the `tables` of `Snapshot.Fingerprint` taken before and after the choice, only `SC_Data.ProductInventory` (units −902) and `SC_Data.RushLedger` (rows +1) differ. The other fingerprint counts are not compared, because the product's tasks and processes move with its confirmation. | none |
| Mark down | Day 1, option A `whole-lot-markdown` (`sell-lot` 100 at 60) | The lot holds 0; `L1` `stock` −1804 −9922.00 and `L2` `sales` +5953.20; same two differences | none |
| Write off | Day 2, option A `short-dated-write-off` (`write-off-lot` 100) | The lot holds 0; one `stock` line, −762 units at the part's cost; same two differences | none |
| Keep | Day 3, option B `short-dated-keep` | No ledger line; no registry difference | none |
| Supplier stakes (DW-126) | Day 2's supplier scene | "Its parts are worth $625.00 at cost. Cocoa Ridge Chocolatiers has delivered 293 trucks, 255 of them on time, and its on-time score stands at 88." (the counts and score as `Suppliers.OnTimeById` reads them then) | none |

</intent-contract>

## Code Map

- `src/OcuRush/Engine/Expiry.cls` (62 lines). `Detect` l.15-60. After the lead is picked (l.58), add `next` to the result when `##class(OcuRush.Engine.Lots).Next(stock, tLead.item, date)` is an object: `{lot: uid, location: siteLocationId, units: +quantity, expiresOn: first 10 chars of expirationDate, daysLeft: $ZDateH(expiresOn,3) - tToday}`. No `next` key when it is "". Keys and order of the other facts stay as they are. Rewrite the class doc (l.1-3, "a first version" goes) and `Detect`'s doc (l.7-14): crossing through `Lots.Good`, the next lot through `Lots.Next`, `next` present only when the lead part has a good lot on `date`.
- `src/OcuRush/Engine/Composer.cls` (305 lines).
  - `ExpiryFigures` l.104-132. After the cost check (l.119-121) and before the figures, take `tNext = tPayload.%Get("next")`. If it is not an object, throw "the part <item> has no good lot on <game date>, so the scene cannot name the next good lot". Otherwise `GetRecord("productinventories", tNext.lot, .tNextLot, context)`, `tNextPath = tApi _ "productinventories/" _ tNext.lot`, and add:
    - `nextLot`: value and text `tNextLot.uid`; source `{rule: <Design Notes 4a>, from: [tApi _ "productinventories?pageSize=1000", tNextPath]}`;
    - `nextUnits`: `+tNextLot.quantity`, `FormatUnits`, `Record(tNextPath, "quantity")`, number;
    - `nextExpiresOn`: first 10 chars of `tNextLot.expirationDate`, `FormatDate`, `Record(tNextPath, "expirationDate")`;
    - `nextDaysLeft`: `DaysBetween(tToday, that date)`, `FormatUnits`, `{rule: <Design Notes 4b>, from: [tNextPath]}`, number.
  - Update `ExpiryFigures`' doc (l.99-103) and the class doc (l.11-12).
- `src/OcuRush/Content/Vocabulary.cls` XData l.66 and l.71-72: expiry slots gain `"nextLot", "nextUnits", "nextExpiresOn", "nextDaysLeft"` (after `value`); verbs gain `"donate-lot": {"kinds": ["expiry"], "params": {"share": "percent"}}`.
- **New** `src/OcuRush/Engine/Effect/DonateLot.cls`: `Extends OcuRush.Engine.Effect.WriteOffLot`, `Parameter VERB = "donate-lot";`, and a class doc (Design Notes 3). No method of its own: `WriteOffLot.Lines` writes `..#VERB` (inference: an inherited class method reads the subclass's parameter; `EffectRule` measures it. If it does not, move `WriteOffLot.Lines`' body into an `EffectVerb` helper that takes the verb, used by both, and record it under Spec Change Log).
- `src/OcuRush/Engine/Effect/WriteOffLot.cls` l.1-3: doc names `donate-lot` as its one subclass. No code change.
- `content/fixture-3day/scenes/expiry-whole-lot.json`, `expiry-short-dated.json`, `supplier-late-truck.json`: exactly Design Notes 2 (expiry) and 1 (the supplier `stakes`, the only supplier change). Option ids, letters, order, conditions, art and mood are unchanged. Only `whole-lot-donate`'s effect changes (`write-off-lot` → `donate-lot`, share 50).
- `content/fixture-3day/playthrough.json`: rewritten by the content gate (the hash changes). Commit the real change.
- Tests (pins to update; shared surfaces):
  - `src/OcuRush/Test/Scene.cls`: `TestTheSceneProcessWritesTheSceneAndWaits` l.177-179 builds the new whole-lot situation from the payload's `next.lot` record (units with commas, days from 2026-12-14). `TestASceneThatCannotBeComposedIsAnErrorThatNamesIt` l.501-540: add the no-next-lot case (an event for `PART010` whose payload has no `next`, lot = a `PART010` lot read at l.510). The PROD001 case keeps its error, because the cost check comes first. Docs of both.
  - `src/OcuRush/Test/ComposerRule.cls` l.160 `tWide`: add `nextLot` (`..Text(50)`), `nextUnits` "9,999,999", `nextExpiresOn` "September 30, 2027", `nextDaysLeft` "999".
  - `src/OcuRush/Test/ContentLoader.cls` l.484-485: the effect is `donate-lot 50|`; rename `tWriteOff` to `tDonate`.
  - `src/OcuRush/Test/ChoiceApplied.cls` l.20 doc and l.147: the verb is `donate-lot`.
  - `src/OcuRush/Test/SupplierScene.cls` l.58: U-51's sentence, counts through `Composer.FormatUnits`.
  - `src/OcuRush/Test/EffectRule.cls`: l.1-4 doc; `TestEachVerbTakesItsShare…` l.42-53 loops over `DonateLot` too (cases 1 to 3); `TestEachVerbWritesItsLedgerLines` l.57-77 adds `donate-lot` of half → `[{"verb":"donate-lot","account":"stock","amount":-4961,"units":-902,"payload":{"lot":"LOT-1","item":"PART010","share":50}}]`.
  - `src/OcuRush/Test/AdvanceRule.cls`: a new test beside `TestTheDetectorGroupsTheLotsThatCrossTheLine` l.76, reusing `Lot`/`Crossing`.
  - `src/OcuRush/Test/SupplierSceneCase.cls` `ChooseDay` l.51-62: a fourth argument `expiryOption As %Integer = 0`, the index chosen in an `expiry` scene. Callers are unchanged.
  - **New** `src/OcuRush/Test/ExpiryScene.cls` extends `Test.SupplierSceneCase` (real HTTP; each test resets; waits for confirmations).
- Read-only: `Engine/Lots.cls` (`Good` l.23, `Next` l.59); `Engine/World.cls` `Plan` l.50 (its `stock` output is the stock as `Apply` leaves it, which `Detect` gets at `Advance.cls` l.101) and `Draw` l.480; `Engine/Choice.cls` `ExpiryFacts` l.408 and `Effects` l.300 (the donate verb needs no new fact); `Engine/EffectVerb.cls` `Units`, `Dollars`, `Payload`, `Line`; `Test/SeasonActivation.cls` `Figures` l.214; `Test/ChoiceApplied.cls` `LedgerRows`, `Line`, `LotQuantity`, `LotOf`; `Engine/Snapshot.cls` `Fingerprint` l.157, `Differences` l.184; `Test/NextLot.cls` (how 3.2 compares answers with `Figures`).

## Tasks & Acceptance

**Execution** (in this order):
1. Measure first, on `ocr-3-2b-dev`, and record under Design Notes. Each is an inference until measured; if one is false, adapt and record it under Spec Change Log:
   - (a) For days 1 to 3 with every choice "wait"/first option, the next good lot of each day's lead part (`GET /lots/next/<part>?asOf=<date>`): uid, quantity, expiry, days left.
   - (b) `DonateLot.Lines` writes the verb `donate-lot` (the inherited-parameter inference).
   - (c) A warm expiry compose time (ms) before and after the change, for the record.
2. `Engine/Expiry.cls` -- `next` in `Detect` -- AC 1, 2.
3. `Content/Vocabulary.cls`, `Engine/Composer.cls` -- slots and figures -- AC 1, 3.
4. `Engine/Effect/DonateLot.cls`, `WriteOffLot.cls` doc -- AC 4.
5. Content: the three scene files -- AC 1, 4, 5.
6. Tests. 3 new `Test*` methods (469 → 472) and the pin updates of the Code Map:
   - `AdvanceRule:TestTheDetectorNamesTheNextGoodLotOfTheLeadPart` (AC 2): inline stock whose lead part `PART6` crosses and also has an empty lot, a short-dated lot, a good lot at another location expiring first and a later good lot. `next` equals `{lot, location, units, expiresOn, daysLeft}` of `Lots.Next(stock, "PART6", date)` (the other location's lot). A lead part with no good lot gives facts with no `next` key and the same other facts.
   - `ExpiryScene:TestEachDaysExpirySceneNamesTheLotTheRouteServes` (AC 1, 3, 4; Rule 3). Days 1 to 3 over HTTP:
     - after each `Advance`: the Matrix "Next lot named" row, plus the `nextLot`/`nextUnits`/`nextExpiresOn`/`nextDaysLeft` sources (Design Notes 4; `SourceText`); the call log holds one `GET` of the next lot's path with the run, the day and the scene id; the texts are `FormatUnits`/`FormatDate` of the values.
     - day 1: take a fingerprint, choose B (`ChooseDay(state, 0, "", 1)`), then the Matrix "Donate" and "Next lot unchanged" rows.
     - day 2: fingerprint, option A in both scenes; the "Write off" row (dollars from `Scene.UnitValue("PART012", 762)`) and the DW-126 stakes text.
     - day 3: option B in the expiry scene ("Keep").
   - `ExpiryScene:TestMarkingTheWholeLotDownChangesOnlyItsLot` (AC 4): day 1, option A; the Matrix "Mark down" row.
7. Hermeticity, the gates and the mutations (Verification).

**Acceptance Criteria:**
- AC 1 (Story AC; AD-14; Rule 3; the Integration AC). Given days 1 to 3 of `fixture-3day` over real HTTP, when each day's expiry scene is ready, then its `nextLot`, `nextUnits`, `nextExpiresOn` and `nextDaysLeft` figures equal what `GET /ocurush/api/lots/next/<lead part>?asOf=<game date>` answers, and its situation names that lot. (`ExpiryScene:TestEachDays…`)
- AC 2 (Story AC: packing and the detector use the same function as the API). Given any stock, when `Expiry.Detect` runs, then `next` is `Lots.Next`'s lot for the lead part on the day, and there is none when the part has no good lot. Packing still draws through `Lots.Good`. (`AdvanceRule:TestTheDetectorNames…`, `WorldRule:TestGoodLotsComeInExpiryOrder`, `WorldRule:TestTheNextLotIsTheFirstGoodLot`)
- AC 3 (AD-8). Given an expiry scene, when it is composed, then each next-lot figure carries its source (a record of the next lot or a named game rule). An event with no next lot is a compose error that names the scene and the part. (`ExpiryScene:TestEachDays…`, `Scene:TestTheViewHoldsEveryFigureWithItsSource`, `Scene:TestASceneThatCannotBeComposed…`)
- AC 4 (Story AC: three verbs). Given the expiry verbs `sell-lot`, `write-off-lot` and `donate-lot`, when each is chosen over HTTP, then it writes its ledger lines, and the only registry tables whose fingerprint figures change are `SC_Data.ProductInventory` (the lot's units) and `SC_Data.RushLedger`. The vocabulary's verbs equal the verb classes. (`ExpiryScene` both tests, `EffectRule`, `ContentVocabulary:TestVerbsMatchEffectClasses`)
- AC 5 (DW-126, U-51). Given day 2's supplier scene, when it is ready, then its stakes are U-51's sentence filled from the figures. (`SupplierScene:TestTheLateTruck…`)
- AC 6 (AD-7, AD-1, AD-19; gates). Given the story's tree on fresh `ocr-3-2b-*` stacks, when the unit gate (`Boundary`, `Clock` and `WebApps` included), the shell suite and `ci/content-gate.sh <stack> fixture-3day` run, then all pass with 472 declared and run. `playthrough.json` carries the new hash and covers every option, `donate-lot`'s included. `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` passes unchanged.

### Review Findings

Code review 2026-12-06: tier `full` (spec), four layers (Blind Hunter, Edge Case Hunter, Verification Gap, Acceptance Auditor), baseline `d8fef05` to the working tree (QA's two tests included). 24 raw findings, 17 after grouping: 7 patch, 0 decision-needed, 0 defer, 10 rejected. Fields: severity; fix-risk; footprint; spec-status.

- [x] [Review][Patch] The gate and hermeticity evidence predate QA's two tests: 474 `Test*` methods are declared (472 + 2), and neither new test has run alone or on a fresh stack (medium; low; in-story; clear). Fix: the unit gate on a fresh stack with 474 declared and run, the three `ExpiryScene` methods each alone in reverse order, and `WorldRule:TestPackingDrawsFromTheEdgeOfTheGoodLotRule` alone. [src/OcuRush/Test/ExpiryScene.cls:258, src/OcuRush/Test/WorldRule.cls:167]
- [x] [Review][Patch] `ExpiryScene.Changed` copies the table loop of `Snapshot.Differences` with no stated reason (Rule 2): if `Differences` changes what makes a table differ, the test's check drifts from reset's (medium; low; in-story; clear; the spec names `Snapshot.Differences` for reuse). Fix: `Changed` asks `Differences` about the tables alone. [src/OcuRush/Test/ExpiryScene.cls:74, src/OcuRush/Engine/Snapshot.cls:186]
- [x] [Review][Patch] The `ExpiryScene` docs say a choice changes "only the lot's row", but the fingerprint compares table totals: it shows the inventory's units moved by the lot's change, not that every other row stayed put (low; low; in-story; clear). Fix: the docs say what is checked. [src/OcuRush/Test/ExpiryScene.cls:5, src/OcuRush/Test/ExpiryScene.cls:256]
- [x] [Review][Patch] One failed game in `TestEachExpiryVerbInItsOwnGame…` skips its `POST /game`, so the next verb's game starts mid-season and fails for an unrelated reason (low; low; in-story; clear). Fix: `AssertVerbInItsOwnGame` returns whether its game ended in a new game, and the test stops on 0. [src/OcuRush/Test/ExpiryScene.cls:215]
- [x] [Review][Patch] `AssertNamesTheRoutesLot` returns with no failure recorded when the route answers 200 with no lot, so day 2's next-lot checks could vanish silently (low; low; in-story; clear). Fix: assert the lot before returning. [src/OcuRush/Test/ExpiryScene.cls:30]
- [x] [Review][Patch] `ChooseDay`'s doc gives `expiryOption` as 0 to 2, but `expiry-short-dated` has two options, and index 2 there fails with `<INVALID OREF>` (low; low; in-story; clear). Fix: the doc gives each scene's range. [src/OcuRush/Test/SupplierSceneCase.cls:48]
- [x] [Review][Patch] `SupplierSceneCase`'s class doc names only the two supplier test classes, but `NextLot` and `ExpiryScene` extend it too, and it now chooses expiry options (low; low; in-story; clear). Fix: the doc names its users. [src/OcuRush/Test/SupplierSceneCase.cls:1]

Rejected (verdict, then Rule 15 disposition):
- `low`, `by-design` (Blind Hunter + Edge Case Hunter): `next` comes from `Lots.Next` across locations, while packing draws at the order's location, so "Packing now takes … {nextLot}" could name a lot that packing never takes. It cannot happen on either season: the kit's stock and shipments hold one location (measured on `ocr-3-2b-dev`: 1 distinct `siteLocationId`, 1 distinct `destinationLocationId`). It is also spec-bound: Decided in-stage 3 and Task 6 pin the cross-location head as intended, and the text is ruled (U-53). reopen_if: a season's stock holds a second `siteLocationId`.
- `false` (Acceptance Auditor): `ExpiryScene.Verbs` repeats `SupplierSceneCase.Ledger`. The two share only the usual loop that joins one field of each `ChoiceApplied.LedgerRows` row, and they join different fields (the verb against `uid|account|units|amount`). No rule or source of truth is duplicated.
- `low`, `wontfix-accepted` (Acceptance Auditor + Blind Hunter): QA's `TestEachExpiryVerbInItsOwnGame…` overlaps the two earlier `ExpiryScene` tests (about 25 s) and pins the supplier stakes a third time. What only it checks is the `POST /game` return after each verb and the stakes with the fixture's figures. Folding that into the other tests would be a restructure, not a direct correction. reopen_if: `ExpiryScene` takes more than 100 s in a unit-gate run, or a ruled stakes change needs edits in more than two test classes.
- `low`, `by-design` (Edge Case Hunter): a lead part with no good lot makes the scene uncomposable. This is ruled (U-53 item 7), and DW-128 is routed to 6.1. "The day is blocked" is false: AD-16 marks the scene failed after 10 s, and a failed scene does not block the day.
- `low`, `wontfix-theoretical` (Edge Case Hunter): a recompose reads the next lot by uid after the stock has changed. The implement triage rejected this, and there is no new evidence. Within a day the expiry verbs touch only the crossing lot, which was never good. A lot that a supplier verb inserts expires after every kit lot of its part, so it never becomes the head while another good lot exists. It becomes real if a verb can lower another lot's units.
- `low` (Edge Case Hunter): `AssertNamesTheRoutesLot` l.48-52 raises `<INVALID OREF>` when a next-lot figure is missing. The loop above has already recorded that failure, the error leaves the test red, and a guard would add branches.
- `low` (Edge Case Hunter): `Choice`, `ChoiceAgain` and `Scene` read `next.lot` from the payload and error when it is missing. The implement triage rejected this (an error, not a false green), and there is no new evidence.
- `low` (Edge Case Hunter): `Snapshot.Starting()` may be "", and its `%ToJSON` then raises `<INVALID OREF>`. That is a loud red, on a precondition that `GameCase.OnBeforeAllTests` and the reset before each test already require. `SupplierScene` and `SupplierSceneGames` read it the same way, and a guard would add branches.
- `false` (Verification Gap): the pinning tests of AC 2, AC 3, AC 4 and AC 6 have no `mutation:` line. Rule 19 asks for one demonstrated mutation per AC. AC 1 to AC 5 each have at least one recorded (AC 2 three, AC 3 two, AC 4 two). AC 6 is the gate AC, and this story changes neither its scripts nor `WebApps`.
- `false` (Verification Gap): three assertions are weaker than they look (day 1's same-lot check, the expectations taken from the payload, `AdvanceRule` l.122). The layer itself shows that each can go red, and `ExpiryScene` pins the lot against the route and against the independent reference.

## Spec Change Log

## Review Triage Log

### 2026-12-06 - Review pass
- verdicts: 26 findings - high 0, medium 3, low 21, false 2, maybe-false 0
- findings:
  - `[low]` `[reject]` Blind Hunter: an expiry event whose part has no good lot makes the scene uncomposable, no fallback - ruled U-53 item 7; the part with no good lot is DW-128, routed to 6.1; the fixture never reaches it (Measured (a)).
  - `[low]` `[reject]` Blind Hunter: the supplier stakes lost "percent", is outside the story, no plural - the sentence is U-51's, word for word; plural forms are unruled text, and a fix adds branches for a case the fixture does not reach.
  - `[low]` `[reject]` Blind Hunter: the whole-lot situation says "too soon to ship" while the recommendation says "sell" - the scene text is ruled word for word (U-53 item 2); a wording change goes to the lead.
  - `[low]` `[reject]` Blind Hunter: `donate-lot` has no mechanics of its own - Design Notes 3 states it is `write-off-lot` under its own verb; the ledger's Verb dimension tells them apart.
  - `[low]` `[reject]` Blind Hunter: `nextLot` is `Text(50)` where `lot` is `Text(36)` in `tWide` - the Code Map names `..Text(50)`; the wider text is the stricter fit test and harms nothing.
  - `[low]` `[reject]` Blind Hunter: `Choice`/`ChoiceAgain` build the expected outcome from the payload and fail with an error if `next` is missing - `ExpiryScene` pins the lot against the route; a missing `next` there is an error, not a false green.
  - `[low]` `[reject]` Blind Hunter: `ExpiryScene` repeats the supplier stakes assertion of `SupplierScene` - the plan names it (day 2's DW-126 stakes text, Tasks 6); no harm named beyond two reds for one text change.
  - `[low]` `[reject]` Blind Hunter: the extra read raised `clickToApplied`'s max to 0.766 s - the read is the spec's decision (Decided in-stage 1), the max is inside the 1 s gate limit, the earlier file already read 0.505 s over the 0.5 s target, and the choice path does not compose the scene.
  - `[low]` `[reject]` Blind Hunter: no singular forms ("1 units", "1 days left") - unruled text; the good-lot rule's minimum days keeps `nextDaysLeft` above one, and a fix adds branches.
  - `[low]` `[reject]` Edge Case Hunter: no-good-lot fallback (same as the first Blind Hunter finding) - ruled, DW-128.
  - `[low]` `[reject]` Edge Case Hunter: the next lot's record may differ from the payload at a recompose - the expiry verbs never touch the next lot (the crossing lot was never good); wontfix-theoretical until a verb can change another lot.
  - `[false]` `[reject]` Edge Case Hunter: the next lot's record may lack an expiry date or uid - the lot is the head of `Lots.Good`, which only counts lots with an expiration date and a uid; `ExpiryScene` reads all four figures.
  - `[low]` `[reject]` Edge Case Hunter: `nextLot`'s `from` lists the stock list the compose never read - Design Notes 4a names exactly that list and the lot's record path as ruled.
  - `[low]` `[reject]` Edge Case Hunter: the rule text says "expires first, then the lowest uid" - the wording is ruled (Design Notes 4a).
  - `[low]` `[reject]` Edge Case Hunter: `DonateLot` is financially identical to `write-off-lot` - Design Notes 3, by design.
  - `[low]` `[reject]` Edge Case Hunter: `SeasonActivation.Figures` reads one default page of stock - the fixture holds 155 inventory rows, and 3.2's `NextLot` test uses the same reference; no failure shown.
  - `[medium]` `[patch]` Verification Gap: nothing pins the donate option's "half" to share 50 (U-53 asks for it) - `ContentLoader:TestFixtureIsAccepted` now asserts the label says "half", the outcome starts "Half of the lot" and the share is 50; mutation recorded.
  - `[medium]` `[patch]` Verification Gap: the `short-dated-keep` outcome with `{nextLot}` is never read back - `ExpiryScene` day 3 reads the applied decision's outcome after the keep choice and asserts the filled sentence; mutation recorded.
  - `[low]` `[patch]` Verification Gap: pins with no `mutation:` line (AC 3 sources, AC 4 mark-down and write-off, AC 1 situation) - one recorded mutation per AC stands; one for AC 3's sources and the two for the new assertions were added.
  - `[low]` `[reject]` Verification Gap, other: `clickToApplied` max 0.766 s against the 1 s limit - inside the limit, the gate records it; see the timing finding above.
  - `[low]` `[reject]` Verification Gap, other: `nextLot` is `Text(50)`, `lot` is `Text(36)` - same as the width finding above.
  - `[low]` `[reject]` Intent Alignment: the lot is chosen at detection and the route is read later, so the match holds only while the stock does not change - Decided in-stage 1; the day's expiry choices never change the next lot, and the test pins it (day 1 after the choice).
  - `[low]` `[reject]` Intent Alignment: the no-next-lot error is asserted below HTTP - the Matrix row names `Compose` as the surface and the scene's failure by the final-state rules is existing behavior.
  - `[false]` `[reject]` Intent Alignment: the literal "88" is not pinned - the Matrix gives the counts and score as the KPI reads them then; the test builds the sentence from the live KPI over the ruled template, and the fixture's figures are 293, 255 and 88.
  - `[medium]` `[patch]` Intent Alignment: "half" is fixed text beside `share` 50, not a slot - the same root cause as the Verification Gap's "half" finding; the pairing is pinned there.
  - `[low]` `[reject]` Intent Alignment: the diff adds `{nextLot}` to the keep outcomes and changes the call-sequence pins - the keep outcomes are ruled text (U-53 item 2); the pins follow the fifth composer read.

## Design Notes

### Public text and stored data: for the lead's ruling (veto window; planned in full, and built as written unless vetoed)

**1. Supplier stakes (DW-126, ruling U-51, word for word).** `supplier-late-truck.json` `stakes`: "Its parts are worth {worth} at cost. {supplier} has delivered {delivered} trucks, {onTime} of them on time, and its on-time score stands at {share}." `share` stays the task-1 KPI value.

**2. Expiry scene texts** (plain US English, no digit, every figure through a slot). Unchanged fields are marked so.
- `expiry-whole-lot.json`:
  - `situation`: "{units} units of {item} in lot {lot} expire on {expiresOn}, too soon to ship to customers. Packing now takes the next good lot, {nextLot}: {nextUnits} units with {nextDaysLeft} days left."
  - `stakes`, `recommendation`: unchanged ("That is {value} at cost if it ages out on the shelf." / "Move the whole lot while it can still sell.").
  - Option A `whole-lot-markdown`: unchanged.
  - Option B `whole-lot-donate`: label "Give half of the lot to a food bank"; outcome "Half of the lot is given to a food bank and leaves stock at its cost. The rest stays on the shelf."; effect `{"verb": "donate-lot", "share": 50}`.
  - Option C `whole-lot-keep`: label unchanged ("Keep it on the shelf"); outcome "The lot stays in stock, and packing still takes lot {nextLot} first."
- `expiry-short-dated.json`:
  - `situation`: "{units} units of {item} in lot {lot} have {daysLeft} days left, too few to ship to customers. Packing now takes the next good lot, {nextLot}, which expires on {nextExpiresOn}."
  - `stakes`, `recommendation`, option A `short-dated-write-off`: unchanged.
  - Option B `short-dated-keep`: outcome "The lot stays in stock, and packing still takes lot {nextLot} first."

**3. The verb `donate-lot`** (expiry; parameter `share`, type `percent`). It gives `share` percent of the event's lot away: the units leave stock, valued at cost, in one `stock` ledger line whose verb is `donate-lot`. It brings in no money and costs no fee, so its dollars equal `write-off-lot`'s. Only the verb in the ledger tells them apart (the ledger cube's Verb dimension). The epic names "donate" as an example verb, and the fixture's option id `whole-lot-donate` already waits for it. Class doc: "The verb donate-lot: gives share percent of the event's lot to a food bank. It is write-off-lot under its own verb: the units leave stock, valued at cost, in one stock line, and no money comes in." *Alternative for the lead:* `return-lot`, which sends the units back for a credit (`stock` out at cost, `purchases` in at `price` percent). It is not chosen: the kit says nothing about returns, and a credit rate would be a new game rule.

**4. Figure sources** (shown in `real.figures`, which 7.2 renders):
- (a) `nextLot`'s rule: "the part's next good lot on the game date, as GET /ocurush/api/lots/next/<itemId> answers it: of the part's lots with stock that expire more than " _ `Lots.#MINDAYS` _ " days after the game date, the one that expires first, then the lowest uid". Its `from` is the stock list and the lot's record path.
- (b) `nextDaysLeft`'s rule: "the whole days from the game date to the day the next good lot expires".
- `nextUnits` and `nextExpiresOn` are the next lot's record fields `quantity` and `expirationDate`.

**5. Stored data.**
- The `payload` of an expiry `RushEvent` row (an existing JSON text attribute; Conventions: "later fields need no new object") gains `next`: `{lot, location, units, expiresOn, daysLeft}`. It is present only when the lead part has a good lot.
- `RushLedger.verb` gains the value `donate-lot` (existing column; account `stock`).
- No KPI, product column, registry table or column, store or ledger field, or season-file field. 3.4b's score (DW-108) still reads the accounts `stock`, `sales`, `fees` and `purchases`, unchanged.

**6. Engine vocabulary** (engine-owned, AD-6): slots `nextLot`, `nextUnits`, `nextExpiresOn`, `nextDaysLeft` for `expiry`; verb `donate-lot`.

**7. A part with no good lot left** (a decision with player-visible effect, so it is marked).
- *Decision:* the event carries no `next`. The composer refuses the scene with a named error, and the scene fails by the final-state rules (10 s, the existing message that tells the player to play the day's other scenes and go on). That is the safe choice: no text names a lot that is not there.
- *Unreachable on the fixture:* every part has a good lot at December 11 and 14 (3.2's planning figures). Task 1 (a) measures days 1 to 3.
- *Reachable in a season with designed shortages:* when a part's good stock is packed out on the day another of its lots crosses the line.
- *The alternative, a later engine story's:* a trigger condition (for example `good-units-at-least`) plus next-lot figures present only when there is a next lot. That changes `docs/api.md`'s "one figure for each slot of its kind", which this story must not change.
- *Recommendation:* 6.1's design keeps a good lot of every part whose lot crosses the line, and its content gate shows it. The lead may route that to 6.1.

**8. Rulings the lead must make, item by item:** public text (items 1, 2, 4); stored data (item 5); the new verb and slots (items 3, 6); the no-next-lot behavior (item 7). Roles, grants, web applications, authentication, gateway letters and methods, the registry and the spine: none change. No owner-only item. No number stated as a product target changes. No AC contradicts an AD's Rule, and no NFR is unmeasurable (Rule 5).

### Decided in-stage (each reversible inside this story)
1. *Where the next lot is decided.* It is decided in the detector, on the stock it already holds (the plan's after-step stock, the same rows `Apply` writes), and recorded in the event. The composer reads that lot's record for the figures. Recomputing it at compose time would need a second 1000-row stock read per scene and would leave the event row silent about which lot the scene names.
2. *Lead part only.* The scene names one lot, the lead's. The grouped `lots` list is unchanged.
3. *No location filter.* `Next` takes the head across locations, as the route does (3.2's rejected Edge 9: harmless while the kit has one location).
4. *`donate-lot` extends `write-off-lot`* (Rule 2): same rule, its own verb. No copy.
5. *Option ids and order unchanged.* Many tests and the play-through key on them. Only `whole-lot-donate`'s effect becomes the verb its id names.
6. *Two `ExpiryScene` tests.* One game covers donate (day 1), write-off (day 2) and keep (day 3); day 1's markdown needs a game of its own.
7. *No split.* The source changes are 4 classes (one new, of one line of code) and 3 content files. The tests are 1 new class (2 methods), 1 new method, and pin updates in 8 classes. That is smaller than 3.1c, which finished in one pass. The next-lot slots and the third verb are the one story AC.
8. *Planning probes.* The tree was clean at planning (HEAD `e0cca55c96aece754dcef1c6954dea7dad8c6a67`, branch `OCR-epic3`). The dev slot was not used, since it holds no OcuRush code. No stack was started.

### Measured (Task 1, on `ocr-3-2b-dev`, implement pass 2026-12-06)

- (a) Every fixture part has a good lot on days 1 to 3 (choices: first option each day), so Design Notes 7 stays unreachable on the fixture. `GET /lots/next/<lead part>?asOf=<game date>` answered `200`: day 1 `PART010` on 2026-12-14: lot `b8f4f7f6-3bf0-4184-8025-ed74ba0b106d`, 367 units, expires 2027-01-21, 38 days left; day 2 `PART012` on 2026-12-15: lot `f9c2647e-7dd2-4bc8-ae9c-7763279c9b44`, 1,652 units, expires 2027-01-09, 25 days left; day 3 `PART011` on 2026-12-16: lot `0a483934-961c-4dfd-8c10-97dde6741349`, 497 units, expires 2027-01-11, 26 days left. Each is the lot the day's scene named. (Day 2's lot had 1,677 units before day 2's packing: the answer follows the stock as the day leaves it.)
- (b) The inference holds: `DonateLot.Lines`, inherited from `WriteOffLot`, writes the verb `donate-lot` (`..#VERB` reads the subclass's parameter); no `EffectVerb` helper was needed.
- (c) Warm expiry compose (`Composer.Compose` of the day-3 scene, 6 runs in one process): 34.6 to 40.8 ms with the five gateway reads. The added read of the next lot's record takes about 4.5 ms in the call log, so the compose took about 31 to 36 ms before the change (derived, not run: the old composer cannot compose the new content).

### Governing ADs (Rule 6)
- AD-1: reads through `Dataset.GetRecord`; writes through the existing (e) `SetLotQuantity` and `InsertLedger`; no letter.
- AD-2: the event row carries the facts; the expiry KPI is unchanged.
- AD-3: the choice path is unchanged.
- AD-4: no season fact in a class.
- AD-5: no new inserted row kind; the registry is unchanged; the ledger is cleared by reset.
- AD-6: the vocabulary and one class per verb.
- AD-7: the play-through is rerun and the report recommitted.
- AD-8: each slot has a source.
- AD-13: no grant.
- AD-14: one function (`Lots.Good` and its head `Lots.Next`).
- AD-16: the detector proposes; `Scenes.Choose` is unchanged.
- AD-17: timings within the gate's limits.
- AD-19: the detector is pure; `Clock.Today()`.
- Conventions: Content files, World step (packing keeps `Lots.Good`), Concurrency, Output, Product defects (records read by uid; no date-time search), Public text.

### Integration (Rules 1-2)
- This story introduces no service. It consumes 3.2's function.
- Consumes: `Lots.Next` and `Lots.Good`; `Lots.NextInStock` through `GET /lots/next/<itemId>` (in the test); `Composer.Figures`/`Fill`; `Choice.Effects`/`Carry`; `EffectVerb`; `Snapshot.Fingerprint`/`Differences`; `SupplierSceneCase` and `ApiCase` helpers; `SeasonActivation.Figures`.
- Integration AC: AC 1. The consumer `GET /state` (the expiry scene's figures) and the route `GET /lots/next/<itemId>`, both over real HTTP against a real instance, name the same lot.
- Consumed-by:
  - 3.4b: its board and score read the ledger, `donate-lot` lines included;
  - Epic 4: the page renders the new texts and figures;
  - 6.x: Rush Week's expiry scenes use the next-lot slots and `donate-lot` (Design Notes 7);
  - 7.2: shows the figures' sources.

### Extend, don't copy (Rule 2)
- `Detect` calls `Lots.Next`.
- `ExpiryFigures` reads the next lot with `GetRecord`/`Record`/`Figure`, as it reads the crossing lot.
- `DonateLot` extends `WriteOffLot`.
- `ChooseDay` gains an argument instead of a second helper.
- `ExpiryScene` extends `SupplierSceneCase` and reuses `ChoiceApplied.LedgerRows`/`Line`/`LotQuantity`, `Scene.UnitValue`, `SeasonActivation.Figures` and `Snapshot.Differences`.

### Ledger (Rule 17)
- DW-126 (routed to this story): addressed by Design Notes 1, AC 5 and `SupplierScene`'s updated pin.

### Lead rulings (U-53, veto window; decided 2026-12-06)

- **Accepted as planned:** Design Notes items 1 to 7: the supplier stakes sentence of U-51 and the expiry texts word for word, the figure-source wording, the payload field `next`, the ledger verb value `donate-lot`, the four slots and the verb, and the no-next-lot behavior (the scene fails by the final-state rules). Text stays exactly as ruled; any wording change the implementation needs goes back to the lead. Every figure is a slot; no digit in text. The option's "half" goes with `share` 50 in the same file: a test pins that pairing.
- **Residual:** a part with no good lot left is DW-128, routed to 6.1. Add no trigger condition here and do not change `docs/api.md`.
- Measure the labelled unknown first (Task 1: the inherited class method reading the subclass's `VERB`; and that every fixture part has a good lot on days 1 to 3) and record it in `## Design Notes`; if a measurement contradicts the plan, take the spec's fallback or stop with `blocked` and the figures.
- The engine role gains no grant: `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` holds its list unchanged (owner condition U-47). `Test.Clock` and `Test.Boundary` stay green. `Lots.Good` stays the one rule.
- Failing test output goes to a scratch file under `/private/tmp/claude-501/s/409686680537/scratchpad/impl-3-2b/`; print only the test name, line and status codes, never assertion text, engine-log text or product error text.

## Verification

Run from `/Users/jbrandt/git/contests/contest-50/OcuRush`. Check `git rev-parse --show-toplevel` first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`. Never read or write `_bmad-output/unattended`, and never run `_bmad/scripts/unattended-inbox.sh`. Never `rm` a computed path (Rule 22): restore files with `git checkout -- <file>` or `cp`. Pass all of this, with the working directory and Rule 13's read-once rule, to every subagent.
- Every command runs in the foreground with `timeout: 600000`, one class or batch per call, and each finishes under 150 s. Never `Monitor` and never `run_in_background`; never `SendMessage`. Every `Agent` call passes `run_in_background: false`.
- State-changing work runs only on `ocr-3-2b-*` stacks this run starts and removes, at most two at once, bound to 127.0.0.1. The dev slot `c50-rush-a` (profile `ocurush-slot-a`, passed as `server` on every MCP call) is for read-only probing. Touch no other instance.
- 🔒 Never print a credential value, an engine-log row's text, a capture's text, a failed assertion's text, a product error text, or any query result that could hold the service password. Print counts, booleans and codes, or text that `OcuRush.Product.Gateway.SecretIn` has cleared. When a test or probe fails, send its output to a file under `/private/tmp/claude-501/s/409686680537/scratchpad/plan-3-2b/` (or the stage's own scratchpad folder, such as `.../scratchpad/impl-3-2b/`), and print only names, line numbers and codes. Pass this paragraph to any subagent.
- Unit tests assert timing only against the gate's bounds, never the targets; the tests added here assert none. A test that steps days in-process calls `Reset.SyncCubes()` after each day (the tests here step through HTTP, whose advance syncs).
- **Shared surfaces:**
  - the expiry slots of the vocabulary (`Scene:TestTheViewHolds…` counts one figure per slot; `ComposerRule`'s `tWide`);
  - the verbs (`ContentVocabulary`, `EffectRule`'s `ClassOf` loop);
  - the fixture's expiry and supplier texts and the `whole-lot-donate` effect (`Scene`, `ContentLoader`, `ChoiceApplied`, `SupplierScene`; `ChoiceAgain` l.193-199 chooses it and expects 902 units, which `donate-lot` keeps);
  - the expiry event payload (`Advance`' payload equality, which follows the facts);
  - `SupplierSceneCase.ChooseDay`;
  - `content/fixture-3day/playthrough.json`;
  - the unit gate's declared count (469 → 472).

  Search `src/OcuRush/Test` for each before changing it.
- Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (loop) `bash ci/stack.sh up 3-2b dev`. Expected: `project=ocr-3-2b-dev` and `web=127.0.0.1:<port>`. After each change, `docker compose -f docker-compose.yml -p ocr-3-2b-dev cp <file> iris:/opt/ocurush/<same path>`, then `Do $SYSTEM.OBJ.Load("<path>","ck")` in `iris session IRIS -U SC`. After the vocabulary or a fixture file changes, copy `content/` in and run `Do ##class(OcuRush.Install.Installer).ActivateSeason("fixture-3day")` again, as 3.1c did. (There is no `ReloadSeason` yet; it is 5.1's.) After a changed production host class, restart the production. Expected: compiled and loaded.
- (once) Task 1 on `ocr-3-2b-dev`. For (a), for days 1 to 3 (advance by `POST /day/advance`, `GET /state` until ready, first options), save `curl -s -o <scratchpad file> -w '%{http_code}\n' "http://$WEB/ocurush/api/lots/next/<part>?asOf=<date>"` and print only the status, uid, quantity, expiry date and days left. (b) is `EffectRule`'s result. For (c), print the ms only.
- (loop) One class per call, among `AdvanceRule`, `EffectRule`, `ComposerRule`, `ContentVocabulary`, `ContentLoader`, `Scene`, `ChoiceApplied`, `SupplierScene`, `ExpiryScene`, `WorldRule`, `Boundary` and `Clock`:
  - `OCR_UNIT_STACK=ocr-3-2b-dev OCR_UNIT_CLASSES='<class>' bash ci/unit-test.sh > <scratchpad file> 2>&1`;
  - print the exit code and the `unit:` counts line only; on a failure, `grep -nE '^ {4,6}(OcuRush|Test).*failed'` the file for names only;
  - expected: no failed method. Record each class's time.
- (once) The unit gate on a fresh `ocr-3-2b-f1`, one call per batch, printing the exit code and counts only: `OCR_UNIT_STACK=ocr-3-2b-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh > <scratchpad file> 2>&1`. The batches:
  - `Advance AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild`
  - `CustomCubes CustomObjects Gateway`
  - `Generator Installer Issues Kit ProductMemberMap`
  - `Production ResetRegistry SeasonActivation ServiceUser`
  - `Scene WebApps WorldLock WorldPlan WorldRule`
  - `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule EngineLog`
  - `PlayThrough`
  - `PlayThroughFault`
  - each alone: `Routes`, `NextLot`, `ExpiryScene`, `Reset`, `World`, `Choice`, `ChoiceApplied`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`, `ChoiceAgain`, `ChoiceStale`, `PlayThroughRun`, `SceneFinal`, `AdvanceRepair`, `SupplierOnTime`, `SupplierOnTimeGame`, `Slip`, `SupplierScene`, `SupplierSceneGames`.

  Any class `src/OcuRush/Test` holds that no batch names runs alone. A batch that goes past 140 s is split. Then `bash ci/stack.sh down ocr-3-2b-f1`. Expected: every batch passes, with 472 declared and run.
- (once) Content gate on a fresh `ocr-3-2b-cg`: `OCR_CONTENT_GATE_TIMEOUT=140 bash ci/content-gate.sh ocr-3-2b-cg fixture-3day > <scratchpad file> 2>&1`, then `bash ci/gate.sh content`, then `bash ci/stack.sh down ocr-3-2b-cg`.
  - Expected: `PASS fixture-3day` and `PASS content`.
  - The content changes, so `content/fixture-3day/playthrough.json` changes for real (the new hash). Keep it.
  - Check with `jq` that `scenes[].options[].id` are the same seven ids, each `taken` ≥ 1; that `unreachable`, `literal` and `faults` are empty; and that `rows` per table are within one game's writes. Print only those booleans, the hash prefix and the `timings.*.max`.
- (once) Hermeticity on `ocr-3-2b-f1` before it is removed: the 2 `ExpiryScene` methods each alone in reverse order, then `AdvanceRule:TestTheDetectorNamesTheNextGoodLotOfTheLeadPart` and `Scene:TestASceneThatCannotBeComposedIsAnErrorThatNamesIt` alone. Expected: pass; `Unclean()` "".
- (once) `bash ci/gate.sh shell` with no `ocr-*` project up. Expected: `PASS shell` (`api-docs` unchanged).
- (once) Mutations (Rule 19), each loaded from a scratchpad copy on `ocr-3-2b-dev`, never by editing the repository. Afterwards load the repository's file again and confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC 1: `ExpiryFigures` reads `nextUnits` from the crossing lot's record → `ExpiryScene:TestEachDays…` red.
  - AC 2: `Detect` picks `next` with a rule of its own (the earliest lot with stock expiring after `date`, no `minDays`) → `AdvanceRule:TestTheDetectorNames…` and `ExpiryScene:TestEachDays…` red.
  - AC 2: `Detect` names the next lot on `previous` instead of `date` → `AdvanceRule:TestTheDetectorNames…` red.
  - AC 3: `ExpiryFigures` skips the no-next-lot check → `Scene:TestASceneThatCannotBeComposed…` red.
  - AC 4: `DonateLot` takes no units (`Lines` with `units` 0) → `ExpiryScene:TestEachDays…` red (the lot quantity, the fingerprint's units).
  - AC 4: `DonateLot`'s `VERB` is `write-off-lot` → `ContentVocabulary:TestVerbsMatchEffectClasses` and `EffectRule` red.
  - AC 5: the supplier stakes text goes back to the old sentence (content copy) → `SupplierScene:TestTheLateTruck…` red.

**Manual checks:**
- `git diff` touches no spine, no `epics.md`, no `docs/api.md`, no `tests/contract/`, no `ci/` script, no `Engine/Lots.cls`, `World.cls`, `Choice.cls`, `Advance.cls`, `Turn.cls`, `Api/Game.cls`, `Product/*` or `Engine/ResetRegistry.cls`.
- The three scene files match Design Notes 1 and 2 word for word. `ComposerRule:TestTheFixtureScenesFitTheProductFields` passes.
- No non-ASCII character in code. No text claims more than the code does.
- At the end, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-3-2b-*`.

**Run record (implement pass, 2026-12-06):**
- Declared `Test*` methods: 472 (469 + 3). Per-class runs on `ocr-3-2b-dev`, all passed: `AdvanceRule` 8, `EffectRule` 6, `ComposerRule` 5, `ContentVocabulary` 4, `ContentLoader` 10, `Boundary`, `Clock`, `WorldRule`, `StateRule` (34 together, 3 s), `Scene` 12 (50 s), `ExpiryScene` 2 (25 s), `ChoiceApplied` 7 (26 s), `SupplierScene` 3 (69 s), `Choice` 12 (79 s), `ChoiceAgain` 5 (82 s), `SceneResponse` 5 (60 s), `ChoiceConfirmed` 4 (59 s), `SceneFinal` 8 (95 s), `PlayThrough` 5 (54 s), `PlayThroughRun` 1 (45 s).
- Pins found stale by the runs and updated (shared surfaces beyond the Code Map): `Choice:TestTheSameOptionAgainIsAcceptedAndAnotherIsRefused` and `ChoiceAgain:TestAChoiceNotCarriedOut...` (the keep outcome now names the next lot; the composer makes five reads, so the call letters are `CRF?FFFC` and `C400,R201,F200,?200,F200,F200,F200,C200`); `Scene:TestTheSceneProcessWritesTheSceneAndWaits` (option C's outcome is filled).
- Content gate (`ocr-3-2b-cg`, 45 s): `PASS fixture-3day`, `PASS content`. `playthrough.json`: hash `4a5be366...` (was `f9f33485...`); `result` pass; 3 games; the same eight option ids each `taken` at least 1 (`whole-lot-donate` 1, so `donate-lot` is covered; the spec's "seven ids" is eight with the supplier's three); `unreachable`, `literal`, `faults` empty; rows per table unchanged (`ProductInventory` 155, `RushEvent` 5, `RushLedger` 6, `HumidityReading` 0, `SupplyShipment` 8). Timings: `advanceToReady` max 1.866 s (was 2.347), `clickToApplied` max 0.766 s (was 0.505; limit 1 s), `reset` max 0.701 s (was 0.695; target 1 s). The timing lines changed with the hash, so the file is kept as written.
- Hermeticity on `ocr-3-2b-dev` (each method alone): `ExpiryScene:TestMarkingTheWholeLotDownChangesOnlyItsLot`, then `ExpiryScene:TestEachDaysExpirySceneNamesTheLotTheRouteServes`, `AdvanceRule:TestTheDetectorNamesTheNextGoodLotOfTheLeadPart` and `Scene:TestASceneThatCannotBeComposedIsAnErrorThatNamesIt` all passed.
- Mutations (Rule 19), each loaded from a scratchpad copy on `ocr-3-2b-dev`, then the repository's file loaded again; `git status --short` and `git diff --stat` were unchanged after each:
  - mutation: `ExpiryFigures` reads `nextUnits` from the crossing lot's record -> `ExpiryScene:TestEachDaysExpirySceneNamesTheLotTheRouteServes` red.
  - mutation: `Detect` names `next` with `Lots.Next(..., date, 0)` (no minimum days) -> `AdvanceRule:TestTheDetectorNamesTheNextGoodLotOfTheLeadPart` and `ExpiryScene:TestEachDaysExpirySceneNamesTheLotTheRouteServes` red.
  - mutation: `Detect` names `next` on `previous` instead of `date` -> `AdvanceRule:TestTheDetectorNamesTheNextGoodLotOfTheLeadPart` red.
  - mutation: `ExpiryFigures` skips the no-next-lot check -> `Scene:TestASceneThatCannotBeComposedIsAnErrorThatNamesIt` red.
  - mutation: `DonateLot.Lines` takes no units and writes no line -> `ExpiryScene:TestEachDaysExpirySceneNamesTheLotTheRouteServes` red.
  - mutation: `DonateLot`'s `VERB` is `write-off-lot` -> `ContentVocabulary:TestVerbsMatchEffectClasses` and `EffectRule:TestEachVerbWritesItsLedgerLines` red.
  - mutation: the supplier stakes text goes back to the old sentence (content copy, season activated again) -> `SupplierScene:TestTheLateTruckIsASceneThatQuotesTheKpiAndRushingItLandsItToday` red.
  - mutation: the donate option's label says "a quarter" with share 50 (content copy) -> `ContentLoader:TestFixtureIsAccepted` red (its new "half" assertion; the effect assertion alone passes).
  - mutation: the `short-dated-keep` outcome loses `{nextLot}` (content copy, season activated again) -> `ExpiryScene:TestEachDaysExpirySceneNamesTheLotTheRouteServes` red (the day 3 keep outcome).
  - mutation: `ExpiryFigures` gives `nextDaysLeft` an empty `from` -> `ExpiryScene:TestEachDaysExpirySceneNamesTheLotTheRouteServes` red (AC 3's sources).

**QA pass (2026-12-06), `ocr-3-2b-dev`:** two tests added (declared 472 -> 474), no new test file.
- `WorldRule:TestPackingDrawsFromTheEdgeOfTheGoodLotRule` (AC 2): `World.Draw` takes the lot 22 days out and leaves the lot 21 days out, and its takes are the uids of `Lots.Good`'s list. Gap found: with the limit of `Lots.Good` moved one day either way, the detector (`AdvanceRule:TestTheDetectorGroupsTheLotsThatCrossTheLine`), the route (`NextLot`) and `WorldRule`'s rule tests went red, and packing (`TestPackingReportsTheShortfall`) stayed green.
- `ExpiryScene:TestEachExpiryVerbInItsOwnGameLeavesOnlyItsLinesAndANewGameClearsThem` (AC 4, AC 5), `sell-lot`, `donate-lot` and `write-off-lot` each in a game of its own: lines of its own verb, only the inventory and ledger tables differ, then `POST /game` returns the starting fingerprint with the lot's units and no ledger line; day 2's supplier stakes equal U-51's sentence with the fixture's figures (293, 255, 88).
- Runs: `ExpiryScene` 3 passed (about 50 s), `WorldRule` 12 passed, `Boundary` and `Clock` 18 passed.
- mutation: the limit of `Lots.Good` one day later (`+ minDays + 1`) -> `WorldRule:TestPackingDrawsFromTheEdgeOfTheGoodLotRule`, `AdvanceRule:TestTheDetectorGroupsTheLotsThatCrossTheLine` and `AdvanceRule:TestTheDetectorNamesTheNextGoodLotOfTheLeadPart`, `NextLot:TestAtDayZeroEachItemsLotIsTheKitsReference` and `TestTheAnswerFollowsTheGameDateAcrossAdvances` red.
- mutation: the limit of `Lots.Good` one day earlier (`+ minDays - 1`) -> `WorldRule:TestPackingDrawsFromTheEdgeOfTheGoodLotRule`, `AdvanceRule:TestTheDetectorGroupsTheLotsThatCrossTheLine`, `NextLot` (the same two) red.
- mutation: `Suppliers.KeyByUid` keys `delivered` one higher -> `ExpiryScene:TestEachExpiryVerbInItsOwnGame...` red (the stakes literal); the two earlier `ExpiryScene` tests stay green.
- mutation: `Reset.Execute` skips `RestoreTables` for a new game -> `ExpiryScene:TestEachExpiryVerbInItsOwnGame...` red (the fingerprint and the lot's units); the two earlier tests stay green.
- Each mutation was loaded from a scratchpad copy, then the repository's file was loaded again; `Engine/Lots.cls`, `Suppliers.cls` and `Reset.cls` are unchanged in git.

**Code review pass (2026-12-06), after its patches (`ExpiryScene`, `SupplierSceneCase`; see `### Review Findings`):**
- mutation: `DonateLot.Lines` takes no units and writes no line, checked against `Changed`, which now goes through `Snapshot.Differences` -> `ExpiryScene:TestEachDaysExpirySceneNamesTheLotTheRouteServes` and `TestEachExpiryVerbInItsOwnGame...` red, the table-difference assertion among the failures. The class was loaded from a scratchpad copy on `ocr-3-2b-dev` and the repository's file loaded again (`Lines` inherited from `WriteOffLot` again); `git status --short` and `git diff --stat` were unchanged.
- Unit gate on fresh `ocr-3-2b-f1`, in the spec's batches with each other class alone: every run passed, 474 declared and 474 run (472 + QA's 2; `Boundary`, `Clock` and `WebApps` included; `ChoiceConfirmed`, `ChoiceRepaired`, `ChoiceStale`, `Slip`, `SupplierScene`, `SupplierSceneGames`, `NextLot`, `Routes` and `ExpiryScene` each alone). The slowest run was the `Advance` batch, at 124 s.
- Hermeticity on `ocr-3-2b-f1`, each method alone, with `Unclean()` "" after each game test. The three `ExpiryScene` methods ran in reverse order (`TestEachExpiryVerbInItsOwnGame...` first), then `WorldRule:TestPackingDrawsFromTheEdgeOfTheGoodLotRule`, `AdvanceRule:TestTheDetectorNamesTheNextGoodLotOfTheLeadPart` and `Scene:TestASceneThatCannotBeComposedIsAnErrorThatNamesIt`. All passed.
- Content gate on fresh `ocr-3-2b-cg`: `PASS fixture-3day` and `PASS content`. The hash `4a5be366...` is unchanged; all eight option ids were taken at least once; `unreachable`, `literal` and `faults` are empty; rows per table are unchanged. Timings: `advanceToReady` max 2.353 s (limit 4), `clickToApplied` max 0.491 s (limit 1), `reset` max 0.681 s. Only the timings changed, so `playthrough.json` was restored byte for byte to `85133e1`.
- `bash ci/gate.sh shell` with no `ocr-*` project up: `PASS shell`. Afterwards nothing named `ocr-3-2b-*` was left in `docker ps -a`, `volume ls`, `network ls` or `image ls`.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** Each day's expiry scene now names the lead part's next good lot. `Expiry.Detect` records `next` (`Lots.Next`) in the event payload; `Composer.ExpiryFigures` reads that lot's record and fills `nextLot`, `nextUnits`, `nextExpiresOn` and `nextDaysLeft`, each with its source; an event with no `next` is a compose error that names the scene and part. `donate-lot` (`DonateLot` extends `WriteOffLot`) is the third expiry verb. The three fixture scene files carry the ruled texts (U-53); the supplier stakes are U-51's sentence (DW-126). The play-through report is rewritten for the new hash.

**Files changed.**
- `src/OcuRush/Engine/Expiry.cls`: `next` in `Detect`.
- `src/OcuRush/Engine/Composer.cls`: next-lot figures and the no-next-lot error.
- `src/OcuRush/Content/Vocabulary.cls`: four slots and the verb.
- `src/OcuRush/Engine/Effect/DonateLot.cls` (new), `WriteOffLot.cls` (doc only).
- `content/fixture-3day/scenes/expiry-whole-lot.json`, `expiry-short-dated.json`, `supplier-late-truck.json`: ruled texts; only `whole-lot-donate`'s effect changed.
- `content/fixture-3day/playthrough.json`: new hash `4a5be366...`, `donate-lot` covered, timings of the last gate run.
- Tests: new `Test/ExpiryScene.cls` (2 methods) and `AdvanceRule:TestTheDetectorNamesTheNextGoodLotOfTheLeadPart`; pin updates in `Scene`, `ComposerRule`, `ContentLoader` (plus the "half" and share 50 pairing), `ChoiceApplied`, `SupplierScene`, `SupplierSceneCase`, `EffectRule`, `Choice` and `ChoiceAgain`.

**Review.** 26 findings: patches applied 3 entries (2 medium, 1 low: the "half" pairing, the day 3 keep outcome read-back, mutation lines); deferred 0; rejected 23 with reasons in the Review Triage Log (ruled text, DW-128, Design Notes decisions, theoretical). Patched counts: high 0, medium 2, low 1. Follow-up review recommended: false (the patches are test assertions, each shown red by a recorded mutation and green in the gate; no unverified risk to name).

**Verification (lead's gates, after the last patch).**
- Unit gate on fresh `ocr-3-2b-f1`, every batch and each class alone: all passed, 472 declared and run (`Boundary`, `Clock`, `WebApps` included; `ChoiceConfirmed` and `ChoiceRepaired` as separate runs). The slowest runs: `AdvanceRule` batch 125 s, `SupplierOnTimeGame` 125 s, `ChoiceRepaired` 119 s, `PlayThroughFault` 106 s.
- Hermeticity: the two `ExpiryScene` methods in reverse order, `AdvanceRule:TestTheDetectorNamesTheNextGoodLotOfTheLeadPart` and `Scene:TestASceneThatCannotBeComposedIsAnErrorThatNamesIt`, each alone: passed.
- Content gate on fresh `ocr-3-2b-cg`: `PASS fixture-3day`, `PASS content`; the same eight option ids each taken at least once (`whole-lot-donate` once, `donate-lot` covered); `unreachable`, `literal` and `faults` empty. Timings: `advanceToReady` max 2.227 s (limit 4), `clickToApplied` max 0.577 s (target 0.5, limit 1), `reset` max 0.709 s (target 1 s). The implement pass's run read 1.866 / 0.766 / 0.701 s: the click maximum varies between runs and was 0.505 s before the story.
- Shell gate with no `ocr-*` project up: `PASS shell`.
- `docker ps -a`, `volume ls`, `network ls`, `image ls`: nothing named `ocr-3-2b-*`.

**Residual risks.** A part with no good lot is DW-128 (routed to 6.1); the scene then fails by the final-state rules. `clickToApplied` stays over its 0.5 s target on some runs, inside the 1 s limit.
