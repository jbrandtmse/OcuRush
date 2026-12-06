---
title: 'Story 3.1c: A late truck is a supplier scene'
type: 'feature'
created: '2026-12-05'
status: 'done'
baseline_revision: 'bacbb6ba8a3e61195dab1549bb90287f2b92b22b'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-1b-trucks-from-late-suppliers-slip.md'
warnings: [oversized]
deferred:
  - summary: >-
      The fixture's timings now sit over two product targets: advanceToReady max 2.347 s (target 2, limit 4) and clickToApplied max 0.505 s (target 0.5, limit 1) on a fresh stack.
    evidence: |-
      Content gate on a fresh ocr-3-1c-cg (pool 6): reset 0.695 s, advanceToReady 2.347 s (9 samples), clickToApplied 0.505 s (15 samples). The 3.1b report had advanceToReady 1.543 s. The second scene of days 2 and 3 adds a compose (KPI read, truck read, one purchase-order-line read per part) to each advance. The gate's limits hold; the targets are the owner's numbers, so no number was changed.
    location: >-
      content/fixture-3day/playthrough.json; src/OcuRush/Engine/Composer.cls SupplierFigures
    severity: medium
  - summary: >-
      SeasonActivation failed 6 of 15 methods once, in batch Production ResetRegistry SeasonActivation ServiceUser, on the first fresh gate stack of this pass.
    evidence: |-
      The first method to fail was TestReloadsTheSeasonRowWhenTheRecordIsKeptAndTheRowIsGone (activation counted 0 season rows after the load); the stack then held a second season as active. The same batch and the class alone then passed 6 times on a second fresh stack, and passed in the first pass. Nothing in this pass touches the activation path. Cause not found; to settle it, rerun the batch on several fresh stacks and read the engine log of a failing run.
    location: >-
      src/OcuRush/Test/SeasonActivation.cls TestReloadsTheSeasonRowWhenTheRecordIsKeptAndTheRowIsGone
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** Since 3.1b, trucks from suppliers under the season's threshold slip, but the slip is invisible to the player. No detector proposes a supplier event. The `supplier` kind has no issue-raising KPI, no slots and no verbs, so the task-1 KPI decides slips but no scene quotes it. DW-80 also asks for a test that every issue-raising KPI description fits the product's 128-character issue field.

**Approach:** A pure supplier detector turns the day's `plan.slips` into one `supplier` event. Its lead truck is the one with the most at stake, and the payload lists every slipped truck. A new issue-raising KPI, `OcuRushSupplierLate`, raises the event's issue. The composer quotes the task-1 KPI for the lead truck's supplier, and the truck's own figures, through new `supplier` slots. Three new verbs act on the lead truck: `expedite-truck`, `reorder-elsewhere` and `cancel-truck`. Each verb writes ledger lines and changes registry-declared product rows. The fixture gets one supplier scene. DW-80 is pinned by a pure test.

## Boundaries & Constraints

**Always:**
- AD-2: the event is a `RushEvent` row of kind `supplier`, and `OcuRushSupplierLate` raises its issue. The engine creates no issue.
- AD-16: the day's slipped trucks become one event with a payload list.
- AD-8: every figure is a slot. Each slot resolves through the gateway with its source, or is labeled a rule.
- AD-1 (e): every product write of a verb goes through a typed `OcuRush.Product.World` method, called in `Choice.Carry` under the world lock, in its one transaction:
  - `InsertLot` and `LandShipment` exist already;
  - `CancelShipment` is new, declaring `Writes SC_Data.SupplyShipment: status`.
- AD-5: every inserted row's uid starts `OCR-<run>-`. A reset or new game returns the fingerprint.
- AD-19: there is no clock read and no random draw. "Today" is `Engine.Clock.Today()`, and "most at stake" comes from game data only.
- Assertion messages carry codes, uids and counts only. Credentials are checked only through `Gateway.SecretIn`.
- Extend the siblings named under Design Notes; do not copy them.

**Never:**
- A new engine-role grant, a change to `OcuRushPlayer`, or a new AD-1 letter.
- A REST, cube or production call under the world lock.
- A write of `estimatedTimeOfArrival`, `hoursDelayed`, `cancelledDateTime` or any shipment column outside the registry.
- A new registry table or column.
- A change to the fingerprint's shape, to `docs/api.md`, to `tests/contract/state-shape.json`, or to any number the PRD or epics state as a target.
- New supplier trigger conditions.
- The 6.1 bullet. The humidity kind's KPI, slots or verbs (3.3b).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| One slip | Day 2 of `fixture-3day`: `822ba292…` slips | One event `OCR-<run>-D2-supplier-1`. Payload: `{truck, supplierId, supplier, eta, updatedEta, units, value, onTime, delivered, trucks}`. The top level is the lead truck. `trucks` lists every slipped truck in lead order. The issue is raised by `OcuRushSupplierLate`. | none |
| Several slips | Pure `Detect` on two or more slips | One event. The lead truck has the most `units`, then the earliest `eta`, then the lowest uid. `trucks` follows the same order. | none |
| No slip | `plan.slips` is empty | No supplier candidate | none |
| Composed | A supplier scene's analysis | Figures `supplier`, `units`, `worth`, `due`, `arrives`, `onTime`, `delivered`, `share` and `date`, each with its source. `share`, `onTime` and `delivered` are the task-1 KPI's entry for the truck's supplier, read at compose time. | A missing share or an unknown cost is a compose error, and the existing final-state rules fail the scene (U-44) |
| Wait (no effects) | Option A | Applied. No ledger row and no product write. The truck lands on its `updatedEta` day. | none |
| Expedite | `expedite-truck` with `fee` | One lot per part at the truck's destination, uid `<sceneId>-lot-<n>`, quantity = the line units, expiring at the game date + the part's shelf life. The truck is `Delivered`, `actualTimeOfArrival` = the game date at its ETA's time of day. Ledger: `fees` −worth×fee%. | none |
| Cancel + reorder | `cancel-truck` then `reorder-elsewhere`, each with a `fee` | The truck's `status` is `Canceled`. Lots as for expedite. Ledger lines: `fees` −worth×fee% (cancel); then `stock` +units +worth, `purchases` −worth and `fees` −worth×fee% (reorder). The truck never lands. | none |
| Truck not `Shipped` at the write | A raced or repeated landing or cancel | The (e) method refuses and the whole carry rolls back. The Apply error is counted (AD-16 final state). | Apply returns the error |
| A truck with no lines | `lineItems` is empty or has 0 units | It writes no lot and no zero-dollar line. Expedite still lands the truck, and cancel still cancels it. | none |
| Humidity effects | A humidity option with effects | Error: only `expiry` and `supplier` have facts | counted as today |
| Reset | After any of the above | Lots, ledger rows and events are gone. The truck is `Shipped` with no `updatedEta` or `actualTimeOfArrival`. The fingerprint equals the start. | as today |
| DW-80 | A `kpis` description over 128 characters | The pure test fails | test only |

</intent-contract>

## Code Map

- `src/OcuRush/Install/KpiDefinitions.cls` XData l.21-45: add a `kpis` entry after `expiry`. It copies the expiry entry's shape and changes only these fields:
  - `kind` `supplier`, `name` `OcuRushSupplierLate`;
  - `label` "OcuRush late-truck events";
  - `description` "Raises one issue per late-truck event of an OcuRush game." (57 characters);
  - `kpiConditions` `["[Kind].[H1].[Kind].&[supplier]"]`.

  `Installer.EnsureKpis` (l.423-449) then defines it for any season with a supplier scene. The listing grant on `OcuRushEventCube` exists already. `Reset.KpiNames` covers it.
- **New** `src/OcuRush/Engine/LateTrucks.cls`, the supplier detector and the truck reads. The sibling `Engine/Expiry.cls` gives the lead-plus-list shape.
  - `Detect(slips) As %DynamicObject` is pure. It returns "" or the lead's facts plus a `trucks` list (Matrix).
  - `Truck(sceneId, context, Output truck) As %Status` makes these reads through `Product.Dataset`:
    - `GetRecord("rushevents", sceneId)` → `payload.truck`;
    - `GetRecord("supplyshipments", uid)`;
    - per distinct part, `ListRecords("purchaseorderlines", …, {"productId"})` → `Composer.PartCost`.

    It returns `{truck, supplierId, location (destinationLocationId), eta (estimatedTimeOfArrival), updatedEta, lines: [{productId, units (quantityShipped), value, linesQuantity}], units, paths}`. A part with no cost is an error that names it.
  - `Worth(lines, percent=100)` is pure: `$Number(Σ units × value / linesQuantity × percent / 100, 2)`, rounded once. The `worth` figure and every verb use this one rule.
- `src/OcuRush/Engine/World.cls`:
  - `Slips` l.288-308: each slip also carries `units`, the sum of `lineItems[].quantityShipped`, or 0. Update the class doc l.30 and the `Slips` doc.
  - `Ordered` l.483: drop `[ Private ]` so the verbs' lot numbering reuses it.
- `src/OcuRush/Engine/Advance.cls` l.100-102: after the expiry candidate, push `{"kind": "supplier", "facts": (LateTrucks.Detect(tPlan.slips))}` when it is not "". Update the class doc l.5.
- `src/OcuRush/Content/Vocabulary.cls` XData:
  - `slots.supplier` = `["supplier", "units", "worth", "due", "arrives", "onTime", "delivered", "share"]`;
  - verbs `expedite-truck`, `reorder-elsewhere` and `cancel-truck`, each `{"kinds": ["supplier"], "params": {"fee": "percent"}}`.
- `src/OcuRush/Content/Effect.cls`: `Property fee As %Integer;`, documented as "A fee as a percentage of the cost of the event's truck (parameter type **percent**)". The loader's `CheckEffect` (l.675-705) already checks it generically.
- `src/OcuRush/Engine/Composer.cls`:
  - `Figures` l.74-78: add `kind = "supplier"` → new private `SupplierFigures(scene, context, .by)`, shaped like `ExpiryFigures` l.101-129. It calls `LateTrucks.Truck` and `Suppliers.OnTimeById(.shares, context)`. A truck whose `supplierId` has no share is an error.
  - Sources:
    - `share`, `onTime` and `delivered`: `{method GET, path "/api/SC/scbi/v1/kpi/values/OcuRushSupplierOnTime?expandDimension=supplier", field "value"|"details.rawValue"|"details.baseValue"}`;
    - `supplier`: the `suppliers` list path, field `name`;
    - `due` and `arrives`: the truck record's `estimatedTimeOfArrival` and `updatedEta`, as dates;
    - `units` and `worth`: rules with `from` the truck and line paths.
  - Formats: units, onTime, delivered and share with `FormatUnits`; worth with `FormatDollars`; dates with `FormatDate`.
  - Update the class doc.
- `src/OcuRush/Engine/EffectVerb.cls`: add a non-abstract `Writes(effect, facts, ByRef lot As %Integer, Output writes As %DynamicArray) As %Status`, whose default is `[]`. A write is one of:
  - `{"write":"lot", uid, productId, siteLocationId, quantity, expirationDate}`;
  - `{"write":"land", uid, arrivedAt}`;
  - `{"write":"cancel", uid}`.

  `lot` counts the lots the option has numbered so far. Lot uids are `<facts.scene>-lot-<n>`. Update the class doc's contract paragraph: supplier facts are `{kind, scene, truck, supplierId, location, eta, date, lines, units, lots}`.
- **New** `src/OcuRush/Engine/Effect/ExpediteTruck.cls`, `ReorderElsewhere.cls` and `CancelTruck.cls`. Each extends `EffectVerb` and reuses `Line` and `Payload`.
  - `Lines` returns units 0 and the ledger lines of the Matrix. Each line's payload is `{truck, supplierId, fee}`, and reorder's `stock` line adds `lots` (uids). A 0 amount writes no line.
  - `Writes`: expedite writes the lots, then `land` at `facts.date _ $Extract(facts.eta, 11, *)`. Reorder writes the lots. Cancel writes `cancel`.
- `src/OcuRush/Engine/Choice.cls`:
  - `Seen` l.362-368: copy `fee` as `share` and `price` are copied.
  - `Facts` l.377-398: dispatch by kind. `expiry` is unchanged. `supplier` → new private `SupplierFacts`:
    - it calls `LateTrucks.Truck`;
    - it reads `ListRecords("productinventories", …, 1000)` for `World.ShelfLife(stock, season.dayZero)`;
    - its lots are `World.Landings([truck record], "", "9999-12-31")` in `World.Ordered` order, expiring `Clock.Today()` + the shelf life. A part with no shelf life is an error, as in `World.Build`.
    - Any other kind is an error naming the two kinds that have facts.
  - `Effects` l.299-320: add a trailing `Output writes As %DynamicArray`. It calls each verb's `Writes` after `Lines`, threading `lot`.
  - `Work` l.273-274 passes the writes to `Carry`.
  - `Carry` l.408-440: after the refusal check, perform each write through `..#GATEWAY` (`InsertLot` with `storageDate` = today, `LandShipment`, `CancelShipment`), then the take, the ledger lines and the marks. An unknown `write` is an error.
  - Update the class and method docs.
- `src/OcuRush/Product/World.cls`: new `CancelShipment(uid)`, shaped like `LandShipment`:
  - it reads `status`, and refuses a missing row or one that is not `Shipped` (any case);
  - `UPDATE SC_Data.SupplyShipment SET status = 'Canceled' WHERE uid = ? AND status = ?`, checking `SQLCODE` and 1 row;
  - doc lines "Exception (e)" and `Writes SC_Data.SupplyShipment: status`;
  - update the class doc l.1-8.
- **New** `content/fixture-3day/scenes/supplier-late-truck.json`, with the texts under Design Notes.
- `content/fixture-3day/season.json`: `scenes` becomes `["expiry-whole-lot", "expiry-short-dated", "supplier-late-truck"]`. The design is unchanged, so the dataset is unchanged.
- `content/fixture-3day/playthrough.json`: rewritten by the content gate (new hash, scenes, rows). Keep it.
- `docs/handoff/platform-facts.md`: add a "Supplier scenes (measured, Story 3.1c)" section with the measurements Task 1 asks for.
- Read-only:
  - `Engine/Scenes.cls` `Choose` (no change: supplier triggers take only day conditions);
  - `Engine/State.cls` (the `real` block is generic);
  - `Production/SceneProcess.cls` (Compose and Apply are generic; the scene job is `_Ensemble` with `%All`, so the verbs' writes need no grant);
  - `Engine/Reset.cls` `PatchBack` (a landed or canceled truck leaves the `Shipped` scope and is patched back);
  - `Engine/ResetRegistry.cls` (`status` is already registered);
  - `Engine/PlayThrough.cls` (kind-agnostic).

## Tasks & Acceptance

**Execution** (in this order):
1. Measure first, on `ocr-3-1c-dev`, and record the results in `platform-facts.md`. Each item below is an inference until it is measured. If one is false, adapt the code as noted and record it under Spec Change Log.
   - (a) `GetRecord("supplyshipments", <uid>)` carries `lineItems` with `productId` and `quantityShipped`, as the list does. If not, read the list with the `status` filter and pick the truck by uid.
   - (b) `UPDATE … SET status = 'Canceled'` on a `Shipped` truck gives SQLCODE 0 and 1 row. The truck then leaves `ListRecords(…{"status":"Shipped"})`. `Suppliers.OnTime` does not change after `Reset.SyncCubes()`. A reset puts the truck back.
   - (c) `OcuRushSupplierLate` raises one issue for a supplier event row, and none for an expiry row.
2. `KpiDefinitions`, `Vocabulary`, `Content/Effect` -- definition, slots, verbs, `fee` -- AC 2, 3, 6.
3. `Engine/World.cls` (`units`, `Ordered`), `Engine/LateTrucks.cls`, `Engine/Advance.cls` -- detector -- AC 1.
4. `Engine/Composer.cls` -- `SupplierFigures` -- AC 2.
5. `Product/World.cls` `CancelShipment`; `Engine/EffectVerb.cls`; the three verb classes; `Engine/Choice.cls` -- AC 3, 4.
6. Fixture scene and `season.json` -- AC 2, 3, 8.
7. Shared-surface tests, updated in place (search `src/OcuRush/Test` for: `"152|3|0"`, `OwnNames`, `SlipShipment`, `76`, `slips.%ToJSON`, `tWide`, `"supplier"`, `expiry-short-dated"]`, `TestTheSecondKindNeedsItsOwnDefinition`, `no issue for the supplier row`):
   - `WorldRule` l.261: the slip JSON gains `units`.
   - `World`: `OwnNames` and `tDeclared` gain `CancelShipment`. `ProductMemberMap`: `World` gains `CancelShipment`, and the count goes 76 → 77.
   - `ComposerRule:TestTheFixtureScenesFitTheProductFields` `tWide` gains the supplier slots:
     - `supplier`: `..Text(80)`;
     - `units`, `onTime` and `delivered`: "9,999,999";
     - `worth`: "$99,999,999.99";
     - `due` and `arrives`: "September 30, 2027";
     - `share`: "100".
   - `Issues:TestTheSecondKindNeedsItsOwnDefinition` uses kind `humidity` (no definition yet) instead of `supplier`.
   - `Issues:TestAnExpiryEventRaisesOneIssue` writes its control row with a kind that no KPI raises, `unraised`. `CustomObjects` and `CustomCubes` change their `kind: "supplier"` rows the same way, and their `[Kind]` member assertion follows. Otherwise the product's minute task can now raise a supplier issue for a row that is not the game's: `OCRTEST-…` uids are not game issues, so the reset would leave that issue behind.
   - `Issues:TestActivationDefinesTheKpiOfEachSceneKind` also checks `OcuRushSupplierLate`, the same way it checks the expiry KPI.
   - `ContentLoader:TestFixtureIsAccepted`: the fixture's scene list.
   - `PlayThroughRun`: its rows assertion takes the new report's values.
   - Any test that plays day 2 or 3 to its end must choose the supplier scene too. `SupplierOnTimeGame.PlayDay` already chooses option A of every scene, and A is wait, so its figures (89/7/6, 21/14/8) hold.
8. Tests. 7 new `Test*` methods: 454 → 461.
   - **New** `src/OcuRush/Test/SupplierScene.cls` (extends `Test.ApiCase`; real HTTP as the unprivileged web user; each test resets):
     - `TestTheLateTruckIsASceneThatQuotesTheKpiAndRushingItLandsItToday`:
       - Day 1 is played. Day 2 is advanced through `POST /day/advance`.
       - `GET /state` holds `OCR-<run>-D2-supplier-1`: kind `supplier`, `ready`, three options.
       - Its `share`, `onTime` and `delivered` figures equal `Suppliers.OnTimeById` for `SUP-0003`, read right after. The `share` source path is the KPI path.
       - Truck figures: units "250", worth "$625.00", due "December 15, 2026", arrives "December 16, 2026".
       - `real.issue.kpi` is `OcuRushSupplierLate`.
       - Choosing B gives `applied`. The truck reads `Delivered`, `actualTimeOfArrival` `2026-12-15T09:00:00Z`.
       - Lot `<sceneId>-lot-1`: `PART001`, 250, `LOC-WARE-001`.
       - One ledger row `<sceneId>-L1`, `fees` −62.50.
       - After `Reset.SyncCubes()`, Cocoa Ridge's on-time and delivered counts are each 1 higher than before the choice.
       - Roles after the test equal roles before.
     - `TestCancelingAndBuyingElsewhereStocksThePartsAndTheTruckNeverComes`:
       - Day 2: choose C. The truck is `Canceled`, and lot `<sceneId>-lot-1` holds 250 units.
       - Ledger: L1 `fees` −31.25; L2 `stock` +625.00 with units +250; L3 `purchases` −625.00; L4 `fees` −125.00.
       - Day 3 (option A everywhere): landed is 5. `822ba292…` is still `Canceled`, with no `actualTimeOfArrival`.
       - `OCR-<run>-D3-supplier-1` leads with `deb80f67…`, units 770, worth "$2,915.00".
       - A new game (`POST /game`): the fingerprint equals the start, and `822ba292…` is `Shipped` with no `updatedEta`.
   - `AdvanceRule:TestTheSupplierDetectorLeadsWithTheTruckWithTheMostAtStake`: pure `Detect` on inline slips covering ties on units and on eta; `[]` gives "".
   - `EffectRule`:
     - `TestEachSupplierVerbWritesItsLinesAndItsProductRows`: the inline facts of `deb80f67…`'s three lines, worth 2915.00. Fee 10 → expedite lines and writes (3 lots, then `land`). Cancel 5 → −145.75 and `cancel`. Reorder 20 → +770/+2915.00, −2915.00, −583.00 and 3 lots. Facts with no lines give no lines and no lots.
     - `TestTheWritesOfAnOptionAreNumberedAcrossItsEffects`: `Choice.Effects` with cancel then reorder numbers the lots from 1. An expiry option gives `[]` writes.
   - `World:TestACancelIsWrittenOnlyToATruckInTransit`: `CancelShipment` refuses a missing uid and a `Delivered` kit row, with the record unchanged (read through `Dataset.GetRecord`). The first cancel of a truck in transit succeeds, and a second is refused. The test resets after.
   - `Issues:TestEveryIssueKpiDescriptionFitsTheIssueField` (DW-80, pure): at least 2 `kpis` entries; each `description` is non-empty and at most 128 characters.
   - Extend `SupplierOnTimeGame:TestTwoGamesInARow…`: it also compares, across both games, each day's scene ids (with the run removed), kinds, content ids, and the supplier scenes' figure texts (AC 5).
9. `docs/handoff/platform-facts.md` -- the measured facts.

**Acceptance Criteria:**
- AC 1 (Story AC; AD-2, AD-16; "most at stake"): Given `fixture-3day`, when days 1 to 3 advance, then:
  - day 1 has no supplier event;
  - day 2 has exactly one, leading with `822ba292…` (units 250);
  - day 3 has exactly one, leading with `deb80f67…` (units 770);
  - each event's issue is raised by `OcuRushSupplierLate`;
  - with several slips, the lead has the most units, then the earliest ETA, then the lowest uid.

  (`SupplierScene` ×2, `AdvanceRule:TestTheSupplierDetector…`)
- AC 2 (Story AC; AD-8, AD-14; Rule 3; Integration AC, Rule 1): Given the day-2 supplier scene over real HTTP, when `GET /state` reads it, then consumer `GET /state` shows a `supplier` scene. Its texts are filled only from slots. Its `share`, `onTime` and `delivered` figures equal the task-1 KPI's entry for the truck's supplier, and their source names the KPI's REST path. (`SupplierScene:TestTheLateTruck…`)
- AC 3 (Story AC): Given the three supplier verbs, when each is chosen, then each writes its ledger lines and changes only the registry-declared product rows of the Matrix:
  - expedite: `ProductInventory` inserts, plus the shipment's `status` and `actualTimeOfArrival`;
  - reorder: `ProductInventory` inserts;
  - cancel: the shipment's `status`.

  `CheckDeclarations` passes. (`SupplierScene` ×2, `EffectRule` ×2, `ResetRegistry`)
- AC 4 (AD-1 (e)): Given a missing truck or one that is not `Shipped`, when `CancelShipment` runs, then it writes nothing and errors. The letter test and `ProductMemberMap` pass. (`World:TestACancel…`, `ProductMemberMap`)
- AC 5 (AD-5, AD-19): Given a game with an expedite or a cancel and reorder, when a new game starts, then the fingerprint equals the start. Given the same choices, two games give the same supplier events and figures. `Clock` and `Boundary` pass. (`SupplierScene:TestCanceling…`, `SupplierOnTimeGame:TestTwoGames…`)
- AC 6 (DW-80): Given `KpiDefinitions`, when the test reads its `kpis`, then every description is 1 to 128 characters. (`Issues:TestEveryIssueKpiDescription…`)
- AC 7 (AD-13): Given the unprivileged web user, when it advances to day 2 and chooses a supplier option over HTTP, then roles after equal roles before, and `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` passes unchanged. No grant is added. (`SupplierScene:TestTheLateTruck…`, `WebApps`)
- AC 8 (AD-6, AD-7, AD-17): Given the story's tree on fresh `ocr-3-1c-*` stacks, when the unit gate, the shell suite and `ci/content-gate.sh <stack> fixture-3day` run, then all pass. `playthrough.json` covers all three options of `supplier-late-truck` and is kept. The `reset`, `advanceToReady` and `clickToApplied` maxima are recorded under Verification.

### Review Findings

Code review 2026-12-06 (`bmad-code-review`, tier 1 full, model policy full-opus; layers Blind Hunter, Edge Case Hunter, Verification Gap and Acceptance Auditor, each a subagent; baseline `bacbb6b`, HEAD `6973595` plus QA's uncommitted tests). 35 layer findings, 29 after normalizing: 13 entries (high 0, medium 3, low 10) and 16 rejected. No AD mismatch: every U-49 item matches (the scene file is byte-identical to the ruled block above), U-50's pool, its doc and `Test.Production` match, `WebApps` and the engine grants are unchanged from `bacbb6b`, nothing calls REST, a cube or the production under the world lock, and the World step sentence holds (a canceled truck is outside the `Shipped` read, and a reset patches it back, pinned by `World:TestACancel...`, `SupplierScene:TestCanceling...` and `SupplierSceneGames`).

- [x] [Review][Defer] (medium; fix-risk low; in-story) The stakes text equates the KPI's share with the counts beside it: the product rounds the KPI value up, so day 2 reads "255 ... arrived on time, which is 88 percent" (87.0) and day 3 "170 ... 61 percent" (60.3) [content/fixture-3day/scenes/supplier-late-truck.json] -- deferred: public text ruled word for word (U-49); `decision-pending` DW-126 with a suggested rewording for the owner or lead
- [x] [Review][Patch] (medium; low; in-story) Matrix "Expedite" (one lot per part, each expiring after its own part's shelf life) was pinned against the product only on the one-part day-2 truck: `SupplierScene:TestTheLateTruck...` now rushes day 3's three-part truck and asserts its three lots (part order, units, destination, storage and expiry dates), the landing and the fee [src/OcuRush/Test/SupplierScene.cls]
- [x] [Review][Patch] (medium; low; in-story) Matrix "Composed" ("each with its source", AD-8): the sources of `supplier`, `units`, `worth`, `due` and `arrives` were not asserted; now pinned [src/OcuRush/Test/SupplierScene.cls; `SupplierSceneCase.SourceText`]
- [x] [Review][Patch] (low; low; in-epic) `Suppliers.Path()` rebuilt the KPI-values path apart from the call that reads it (a Rule 2 copy) and was checked only against itself: one builder, `Product.Issues.KpiValuesPath`, now serves `KpiValues` and `Path()`, and `SupplierScene` asserts the literal path [src/OcuRush/Product/Issues.cls; src/OcuRush/Engine/Suppliers.cls]
- [x] [Review][Patch] (low; low; in-story) A slip's `units` (`World.TruckUnits`) was pinned only with one-unit trucks: the event rows' lead is now asserted (day 2: `822ba292...`, 250, one truck; day 3: `deb80f67...`, 770, one truck) [src/OcuRush/Test/SupplierScene.cls; `SupplierSceneCase.Lead`]
- [x] [Review][Patch] (low; low; in-story) No test told a rush landed on the game date from one landed at its estimate: `EffectRule` also rushes on a later game date [src/OcuRush/Test/EffectRule.cls]
- [x] [Review][Patch] (low; low; in-story) AC 1's raising KPI was pinned for day 2 only: day 3's `real.issue.kpi` is asserted [src/OcuRush/Test/SupplierScene.cls]
- [x] [Review][Patch] (low; low; in-story) `ChoiceRule`'s `$Get(tFacts) = ""` could not fail (`Facts` clears `facts` on entry and in its `Catch`): removed with its doc clause [src/OcuRush/Test/ChoiceRule.cls]
- [x] [Review][Patch] (low; low; in-story) `ChoiceRaceDouble.ARRIVED` was the time a real rush writes, so "the truck is as the landing left it" could not tell the two apart: now 08:30 [src/OcuRush/Test/ChoiceRaceDouble.cls]
- [x] [Review][Patch] (low; low; in-story) `Product.World`'s `InsertLot` and `LandShipment` docs and errors named only the world step ("though the plan lands it"), though a choice now calls them; the `LOTPREFIX` doc said lots only [src/OcuRush/Product/World.cls]
- [x] [Review][Patch] (low; low; in-story) The `EffectVerb.Lines` doc named `{verb, share, price}` and "none when units is 0", which the truck verbs contradict [src/OcuRush/Engine/EffectVerb.cls]
- [x] [Review][Patch] (low; low; in-story) Seven assertion messages this story added or rewrote appended free text (faults, call-log rows, an error text), against the Always rule "codes, uids and counts only" [src/OcuRush/Test/Issues.cls; src/OcuRush/Test/PlayThrough.cls]
- [x] [Review][Patch] (low, Rule 19; low; in-story) No `mutation:` line for AC 3's `ResetRegistry`, AC 4's letter test and `ProductMemberMap`, or AC 5's `Boundary`: applied and recorded under Verification
- Ledger: DW-80 is resolved by the final tree (`Issues:TestEveryIssueKpiDescriptionFitsTheIssueField`, its mutation recorded), left for the lead's adjudication. DW-124 `routed` to 6.2 with the breakdown under Verification (the cause is the product's analysis queue, not this story's code). DW-125 `wontfix-accepted`: 4 fresh-stack reruns passed. DW-85 occurrence appended (click maxima 0.487 and 0.484 s).

Rejected:
- `low` (Blind, Edge) truck verb combinations that stock the parts twice (`reorder-elsewhere` alone, `expedite-truck` with it) succeed: the implement triage's premise ("fails the carry loudly") holds only for two truck-ending verbs, but the outcome is what such an option says. The reorder buys the parts (stock and purchase lines) and the truck, bought already, still lands, so the books stay consistent; the fixture pairs the reorder with a cancel, and a guard would forbid a coherent option.
- `low` (Blind, Edge) a season with late trucks and no supplier scene loads, then cannot pass a slip day: whether a named truck slips is decided at run time, so AD-16 makes it a play-through error, and the content gate plays every day before a season is committed; a loader rule is more than a direct correction.
- `low` (Blind) the KPI and supplier figure sources name the list path and field, not the entry (label, uid): the Code Map specifies these sources (spec-bound).
- `false` (Verification Gap) the roles check cannot see the supplier code: it pins the request's roles (AC 7's clause) and goes red on a role mutation in `Turn`; the verbs run in the production host by design (Code Map), and AC 7's no-grant pin is `WebApps`, whose mutation is recorded.
- `low` (Verification Gap) the race test's "no lot" part is vacuous in cases 2 and 3: the combined assertion stays falsifiable through its ledger and status parts, and case 1 pins the lot rollback (mutation recorded).
- `low` (Verification Gap) the race test's clean-up waits about 40 s: day 2's two scene processes wait for choices the test never makes, so `Settle` cannot end early whatever the decision; the class ran in 70 to 75 s.
- `low` (Verification Gap) `SupplierFacts`' "no shelf life" error has no test: no kit truck carries a part with no kit lot (as the implement triage's "no cost" row).
- `false` (Edge) the lead truck not `Shipped` when the facts are read: it slipped to the next day and the day gate needs the choice applied before the next advance, so it is in transit; expedite and cancel refuse otherwise (QA's race test).
- `low` (Edge) a truck worth 0 writes lots and no stock line; a null KPI value shows "0 percent"; `TruckUnits` and `LateTrucks.Truck` differ on 0 or negative lines: each already rejected in the implement triage, no new evidence.
- `low` (Edge) the race test's decisions take the scene's `RaisedAt`, so they would expire 15 s after the raise: its three cases finish within a few seconds of it.
- `false` (Edge) `ChoiceRaceDouble` ignores the status of its landing: a failed staging leaves the truck in transit, the engine's carry then lands it and writes the lot and line, and `AssertStatusNotOK` goes red.
- `low` (Edge) `ChoiceRepaired` meets `<INVALID OREF>` on a non-JSON state: the error still fails the test; a guard adds a branch.
- `false` (Acceptance) the fee in the scene file against AD-4's "season.json holds ... the game rules (fees ...)": AD-4 prevents season facts in classes; an effect's parameters are scene content under AD-6's parameter types, as `share` and `price` since Epic 2, and U-49 ruled `fee`.
- `false` (Acceptance) the fresh-stack unit gate predates QA's tests: this review ran the full gate on the final tree (Verification).

## Spec Change Log

- 2026-12-06, lead (U-50): the first implement pass stopped `blocked` because the content gate failed on `clickToApplied` (3.428 s, fresh stack; a choice holds its job about 5.5 s, and pool 4 made the day-3 second click wait). The lead amended AD-15: the `OcuRush Scene` and `OcuRush Choice` pools are `2 × maxScenesPerDay`, at least 3. No AC, text or gate sampling changed. The first pass's work stays in the working tree and is continued, not redone.
- 2026-12-05, implement pass 2 (U-50 applied): `Install.ProductionItems.List` gives `OcuRush Scene` and `OcuRush Choice` the pool `max(3, 2 * maxScenesPerDay)` (6 on the fixture). `Test.Production` pins the new figures. No AC, text or gate sampling changed.

## Review Triage Log

### 2026-12-05 - Review pass
- verdicts: 34 findings - high 0, medium 4, low 28, false 0, maybe-false 2 (the intent auditor's 7 descriptive divergences are the last 7 rows)
- findings:
  - `[low]` `[reject]` Blind: nothing stops contradictory effect combinations (reorder alone, expedite with cancel) - spec Design Note 7 rules no new guard; the fixture's options are right and a bad combination fails the carry loudly.
  - `[low]` `[reject]` Blind: fee amounts are not shown to the player - the scene text is ruled word for word (U-49, no digit in text); a fee slot is new scope.
  - `[low]` `[reject]` Blind: the reorder outcome says "a higher price" - the cost is the stock at cost plus the reorder fee (`fees`), which is a higher price; the text is ruled and any change goes to the lead.
  - `[medium]` `[patch]` Blind: error paths of the new code are untested - supplier counterparts added to `Scene:TestASceneThatCannotBeComposed...` (unknown truck, never-slipped truck); the "no cost" check cannot be reached with kit data (see the compose-error row of the verification-gap layer).
  - `[low]` `[reject]` Blind: `World.TruckUnits` and `LateTrucks.Truck` treat a zero or negative line differently - the kit has none, and the sums agree for positive lines.
  - `[medium]` `[defer]` Blind: the gate timings are over the product targets (advanceToReady 2.347 s, clickToApplied 0.505 s) and inside the limits - targets are the owner's; recorded in `deferred:`.
  - `[low]` `[patch]` Blind: `PlayThroughRun` bounds the ledger at most 6 - now an exact pin of 6.
  - `[low]` `[reject]` Blind: the `supplier` figure's source is the suppliers list - the Code Map names it.
  - `[low]` `[reject]` Blind: `EffectVerb.Payload` picks the truck shape by sniffing `truck` in the facts - the two kinds' facts are disjoint and tested.
  - `[low]` `[reject]` Blind: only the lead truck gets a scene - AD-16 and the spec's approach.
  - `[low]` `[patch]` Blind: the `ProductMemberMap` message omits Story 3.1c - fixed.
  - `[low]` `[reject]` Blind: `PlayThrough:TestAPlayThroughThatCannot...` ignores timing faults - it pins 3 never-taken options and 0 other faults; the double's timing is not its subject.
  - `[low]` `[reject]` Edge: an option with contradictory truck verbs rolls back - same as the blind layer's first row.
  - `[low]` `[reject]` Edge: the lead truck not `Shipped` at the facts read gives no lots for a reorder - a scene is composed while the truck ships, expedite and cancel refuse at the write, and a reorder alone is the content misuse of the first blind-layer row.
  - `[low]` `[reject]` Edge: an event with no `truck` key - the detector always writes it.
  - `[low]` `[reject]` Edge: a non-numeric share - `Slips` required a numeric value to raise the event.
  - `[low]` `[reject]` Edge: more than 1000 lots in stock - the fixture holds 152 lots and `World.Build` reads the same page.
  - `[low]` `[reject]` Edge: fractional quantities or an ETA without a time of day - kit data has neither.
  - `[low]` `[reject]` Edge: a truck worth 0 writes lots and no stock line - no part of the kit costs 0.
  - `[medium]` `[patch]` Verification gap: the lots' expiration and storage dates are unpinned - asserted in both `SupplierScene` tests, mutation recorded.
  - `[medium]` `[patch]` Verification gap: the compose and facts error paths have no test - see the error-path row of the blind layer; the "no cost" check is `reject` (low): no kit truck reaches it without a product-row write.
  - `[low]` `[patch]` Verification gap: no mutation lines for the pool change, AC 8 and AC 5's second clause - run and recorded.
  - `[low]` `[reject]` Verification gap: the pool test and `OcuRush Choice` - the live jobs of `OcuRush Choice` are now asserted.
  - `[maybe-false]` `[reject]` Other: `ChoiceRepaired`'s "awaiting" read may race the longer wait - the class passed in both passes (118 s and 119 s); no race was shown.
  - `[maybe-false]` `[reject]` Other: `Settle` ends after 40 s with no assertion - a pattern the base tests share, and `Unclean()` catches the damage.
  - `[low]` `[patch]` Other: the `PlayThroughRun` ledger bound is an upper bound only - same as the blind layer's ledger-bound row.
  - `[low]` `[reject]` Other: the fault total of `PlayThrough` is not asserted - same as the blind layer's timing-fault row.
  - `[low]` `[reject]` Intent: the carry's rollback is not tested for a supplier write - the carry transaction is one for all effects, and `ChoiceApplied:TestAnErrorPartWayThroughTheEffectsRollsEverythingBack` pins the rollback; `World:TestACancel...` pins the refusal.
  - `[low]` `[patch]` Intent: the Wait option's "no ledger row and no product write" has no assertion - added to `SupplierScene:TestCanceling...`, mutation recorded.
  - `[low]` `[reject]` Intent: the several-slips event is checked only by the pure test - the fixture has one slip a day; the pure test is the AC 1 pin.
  - `[low]` `[reject]` Intent: the scene quotes the live KPI, the payload the deciding one - decided in Design Notes 2.
  - `[low]` `[reject]` Intent: the DW-80 test sits in a class that extends `GameCase` - it reads only `KpiDefinitions.List()`.
  - `[low]` `[reject]` Intent: `Clock.Today()` is read before and under the lock - a game date, not a wall clock; one game day.
  - `[low]` `[reject]` Intent: the pool change and the new report follow the U-50 ruling - no divergence.

## Design Notes

**Public text, for the lead's ruling (U-16; plain US English; no digits; every figure is a slot).** `content/fixture-3day/scenes/supplier-late-truck.json`:

```json
{
  "id": "supplier-late-truck",
  "on": {"kind": "supplier"},
  "art": "late-truck-bay",
  "mood": "tense",
  "situation": "A truck from {supplier} carrying {units} units of parts was due on {due}. It is now expected on {arrives}.",
  "stakes": "Its parts are worth {worth} at cost. Of the {delivered} trucks {supplier} has delivered, {onTime} arrived on time, which is {share} percent.",
  "recommendation": "Rush the truck only if the parts cannot wait.",
  "options": [
    {"id": "late-truck-wait", "label": "Wait for the truck", "outcome": "The truck stays on the road and is expected on {arrives}.", "effects": []},
    {"id": "late-truck-rush", "label": "Pay to rush it in today", "outcome": "The truck arrives today, {date}, and its parts go into stock. The rush costs a fee.", "effects": [{"verb": "expedite-truck", "fee": 10}]},
    {"id": "late-truck-reorder", "label": "Cancel it and buy elsewhere", "outcome": "The truck is canceled, and the same parts are bought from another source. They arrive today at a higher price, and canceling costs a fee.", "effects": [{"verb": "cancel-truck", "fee": 5}, {"verb": "reorder-elsewhere", "fee": 20}]}
  ]
}
```

The KPI label "OcuRush late-truck events" and description "Raises one issue per late-truck event of an OcuRush game." are also public. Option A comes first so that tests choosing the first option keep the 3.1b figures.

**Decided in-stage** (each is reversible inside this story):
1. *Most at stake* means the most units on the truck (the sum of its line quantities, which the plan already reads). Ties go to the earliest ETA, then the lowest uid, mirroring `Expiry.Detect` (most units, then earliest date, then lowest uid). Dollars at cost would need purchase-order reads in the advance; that is a one-function change if the lead prefers it. The fixture has at most one slip a day, so the order is pinned by the pure test.
2. *The scene quotes the KPI as the product computes it when the scene is composed*, after the day's landings and cube sync. It does not quote the value read before the day. The deciding value stays in the event payload. On day 2, 87 decided and 88 is shown (inference). The text never claims the share is under the threshold.
3. *"Each verb writes ledger rows and changes registry rows"* is read strictly. All three verbs change product rows. "Wait" is an option with no effects, like the expiry scenes' "Keep it on the shelf". This also meets the looser reading.
4. *Ledger accounts.* `stock` keeps its meaning (units and cost moved into or out of stock by a decision). `fees` and `purchases` are cash. Expedite writes no `stock` line, because the truck's goods were bought already and the world step's landings write none either.
5. *Effects act on the lead truck only*, as expiry effects act on the lead lot. A verb's lots get uid `<sceneId>-lot-<n>`, so they cannot collide with the day's `OCR-<run>-D<d>-lot-<n>`.
6. *An expedited truck* lands at the game date at its ETA's time of day, the overdue rule of `World.Arrivals`. On the fixture this is the requested time, so the KPI counts it on time.
7. *Two truck-ending effects in one option* get no new guard. The second (e) write refuses, the carry rolls back, and the error is counted.
8. *No split.* The story is about 15 source and content files (5 new), 7 new tests and about 10 test classes updated in place. That is about 1.2 times 3.1b, which finished in one pass. The detector and scene, and the verbs, are one goal: a supplier scene whose options only wait ships nothing that the AC asks for. If the lead prefers a split anyway, the clean seam is a 3.1d holding Tasks 5's verbs, `Content.Effect.fee` and the Matrix rows Expedite to Humidity.
9. The tree was clean at planning (HEAD `4c6f2332070781f6a76ac08927470527fb2e17a7`). The kit's shipment lines, purchase-order lines and stock were read at the pinned commit into the scratchpad only (SHA-256 prefixes match `KitManifest`). The figures from them:
   - `822ba292…`: one line, `PART001`, 250 units at 2.50 = $625.00;
   - `deb80f67…`: `PART008` 370, `PART004` 50 and `PART003` 350, 770 units = $2,915.00;
   - both are requested at their ETA (`822ba292…` 2026-12-15 09:00, `deb80f67…` 2026-12-16 09:00).

**For the lead's ruling** (veto window; planned fully, and built as written unless vetoed):
1. *Stored data:*
   - (a) the product-stored KPI definition `OcuRushSupplierLate`;
   - (b) the new written value `Canceled` (US spelling; the kit uses only `Shipped` and `Delivered`) in the registered column `SC_Data.SupplyShipment.status`;
   - (c) the supplier `RushEvent` payload shape;
   - (d) the ledger accounts `fees` and `purchases` (3.4b's score rule, DW-108, will read them);
   - (e) the season-file field `fee` on effects (`Content.Effect`).
2. *New (e) method:* `Product.World.CancelShipment`, `Writes SC_Data.SupplyShipment: status`. There is no new registry column or table.
3. *Privileges:* none. The verbs run in the scene process (`_Ensemble`); the advance's inserts are the existing `RushEvent` insert. If a route test meets SQLCODE -99, stop and report it. Never widen the role.
4. *Public text:* above.
5. *Spine (Rule 20; optional, for the lead to write):* a sentence for the Conventions "World step" row: "A choice's supplier effects write through `InsertLot`, `LandShipment` and `CancelShipment` (status `Canceled`); a canceled truck never lands."
6. *Note for 3.3b (not filed here):* `CustomCubes` writes `OCRTEST-` humidity rows. Once a humidity KPI exists, the product's minute task may raise a non-game issue for them, the same hazard this story fixes for supplier rows.

No owner-only item. No number stated as a product target changes. No AC contradicts an AD's Rule, and no NFR is unmeasurable (Rule 5).

**Governing ADs (Rule 6):**
- AD-1: (e) `CancelShipment`; REST reads outside the lock.
- AD-2: an issue-raising KPI per kind.
- AD-3: statuses unchanged.
- AD-5: OCR uids; registry; reset.
- AD-6: vocabulary and verb classes; the `fee` schema field.
- AD-7: content gate.
- AD-8: slot sources.
- AD-13: no grant.
- AD-14: supplier scenes quote task 1.
- AD-16: one grouped event, `Choose`, final states.
- AD-17: timings.
- AD-19: `Clock.Today`, no draw.
- Conventions: Content files, World step, Concurrency, Output, Product defects (128-character description, `%NOT`, zero denominator, the stray-issue filter limited to our own issue KPIs).

**Integration (Rules 1-2):**
- Consumes:
  - `World.Plan`'s `slips` (3.1b);
  - `Suppliers.OnTimeById` (3.1b);
  - `Composer.PartCost`, `World.Landings`, `World.ShelfLife` and `World.Ordered`;
  - `Product.World.InsertLot` and `LandShipment`;
  - `Reset` `PatchBack`.
- Integration AC: AC 2 (consumer `GET /state`, over real HTTP).
- Consumed-by:
  - 3.4 (consequences may follow a supplier decision);
  - 3.4b (ledger accounts in the board and score);
  - 6.1 and 6.2 (Rush Week's late trucks become supplier scenes);
  - 7.2 (`real.figures` sources).

**Extend, don't copy (Rule 2):**
- `Expiry.Detect`'s shape → `LateTrucks.Detect`.
- `ExpiryFigures` → `SupplierFigures` (same `Figure`, `Record` and `Format*`).
- `Choice.Facts`, `Effects` and `Carry` are extended, not forked.
- `EffectVerb` gains `Writes`; `Line`, `Payload` and `PartCost` are reused.
- `World.Landings`, `ShelfLife` and `Ordered` are reused for the verbs' lots.
- `LateTrucks.Truck` serves both the composer and the facts.
- Decided copy: `CancelShipment`'s guard shape copies `LandShipment`'s. AD-1 (e) wants one typed method per write that re-reads its own row (3.1b's decision 7).

**Ledger (Rule 17):** DW-80 is addressed by AC 6. It was the only inbox entry.

**Measured in Task 1 and while implementing** (throwaway `ocr-3-1c-dev`; counts, keys and supplier names only; also in `docs/handoff/platform-facts.md`, "Supplier scenes"):
- (a) true: `GET supplyshipments/<uid>` carries `lineItems` with `productId` and `quantityShipped`, as the list does. No fallback was needed.
- (b) true: `UPDATE ... SET status = 'Canceled' WHERE uid = ? AND status = ?` on a `Shipped` truck gives SQLCODE 0 and 1 row (SQLCODE 100 and 0 rows the second time); the truck leaves `ListRecords(... {"status":"Shipped"})` (110 to 109); `Suppliers.OnTime` is unchanged after `Reset.SyncCubes()`; a reset puts the truck back (`Shipped`, no `updatedEta` or `actualTimeOfArrival` key) and took 0.18 s.
- (c) true: `OcuRushSupplierLate` raises one issue for a `supplier` event row, and none for an `expiry` row.
- The figures the scene quotes on the fixture: day 2 shows Cocoa Ridge at 88 (255 of 293) after the 87 (254 of 292) that decided the slip, as inferred; day 3 shows Prairie Crunch at 61 (170 of 282).
- **Not in the plan: two scenes a day fill the choice pool (DW-85).** `OcuRush Choice` holds a job about 5.5 s per choice and the pool is `max(3, maxScenesPerDay + 1)`, 4 on the fixture. With the new scene the fixture has 1, 2 and 2 scenes on days 1 to 3, so the play-through's second click of day 3 waits about 1.4 s for a free job: `clickToApplied` max 1.42 to 1.62 s on warm runs and 3.43 s on a fresh stack's first run (limit 1 s). The content gate and `PlayThroughRun` fail on that one timing fault. Raising the pool of `OcuRush Choice` and `OcuRush Scene` to 5 or 6 on the same stack gives 0.19 to 0.20 s. No code path of this story is slow: a supplier choice with a free job took 0.07 to 0.18 s. See the Auto Run Result for the decision this needs.

### Lead rulings (U-49, veto window; decided 2026-12-06)

- **Accepted as planned:** the KPI definition `OcuRushSupplierLate` with its label and description, the written value `Canceled`, the supplier event payload, the ledger accounts `fees` and `purchases`, the effect field `fee`, the (e) method `CancelShipment`, no new grant, and the scene file `supplier-late-truck.json` exactly as written above. The lead has written the spine sentence (item 5). The humidity-row hazard (item 6) is routed to 3.3b as DW-123.
- Text stays exactly as ruled; any wording change the implementation needs goes back to the lead. Every figure is a slot; no digit in text.
- Measure the three labelled inferences first (Task 1) and record them in `## Design Notes` before writing the tests that depend on them. If a measurement contradicts the plan, stop with `blocked` and the figures.
- The reset stays at most 1 s on a warm instance (NFR1); record the content gate's reset and click maxima in `## Verification`. Unit tests assert only the gate's bounds.

### Lead rulings (U-50, veto window; decided 2026-12-06)

- **AD-15 amended:** `Install.ProductionItems.List` gives `OcuRush Scene` and `OcuRush Choice` the pool `max(3, 2 * maxScenesPerDay)` (6 for the fixture). Update the class's doc comment and the tests that pin the old figure (`Production` and any other), keeping each test's intent.
- Continue from the working tree: the first pass's source, tests and content are kept. Do not revert them.
- Then rerun the unit gate batches that failed or that the pool touches, the shell suite and `ci/content-gate.sh <stack> fixture-3day` on a fresh `ocr-3-1c-*` stack, and keep the new `playthrough.json` it writes (the real change). Record the `reset`, `advanceToReady` and `clickToApplied` maxima under Verification. If `clickToApplied` still passes the 1 s gate limit with pool 6, stop `blocked` with the figures; do not change how the gate samples.
- Failing test output goes to a scratch file under `/private/tmp/claude-501/s/409686680537/scratchpad/impl-3-1c/`; print only the test name, line and status codes, never assertion text, engine-log text or product error text.

## Verification

Run from `/Users/jbrandt/git/contests/contest-50/OcuRush`. Check `git rev-parse --show-toplevel` first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`. Never read or write `_bmad-output/unattended`, never run `_bmad/scripts/unattended-inbox.sh`, and never `rm` a computed path (Rule 22).
- Every command runs in the foreground with `timeout: 600000`, one class or batch per call, and finishes under 150 s. Never `Monitor` and never `run_in_background`. Every `Agent` call passes `run_in_background: false`.
- State-changing work runs only on `ocr-3-1c-*` stacks this run starts and removes, at most two at once, bound to 127.0.0.1. The dev slot `c50-rush-a` (profile `ocurush-slot-a`) is read-only. Touch no other instance.
- 🔒 Never print a credential value, an engine-log row's text, a capture's text, a failed assertion's text, a product error text, or any query result that could hold the service password. Print counts, booleans, codes, or text that `OcuRush.Product.Gateway.SecretIn` has cleared. When a test or probe fails, send its output to a file under `/private/tmp/claude-501/s/409686680537/scratchpad/plan-3-1c/`, and print only names, line numbers and codes. Pass this paragraph to any subagent.
- Unit tests assert timing only against the gate's bounds, never the targets. A test that steps days in-process calls `Reset.SyncCubes()` after each day.
- **Shared surfaces:**
  - the fixture's scene list and season hash (`ContentLoader`, `playthrough.json`);
  - the `RushEvent`, `RushLedger`, `ProductInventory` and `SupplyShipment` row counts of a game (`PlayThroughRun`);
  - the vocabulary's verbs, slots and effect parameters (`ContentVocabulary`, `ComposerRule`);
  - the `kpis` list (`Issues`, `Reset.KpiNames`);
  - `Product.World`'s members (`World`, `ProductMemberMap`);
  - the plan's slip shape (`WorldRule`);
  - the event-cube `Kind` members and non-game supplier rows (`CustomCubes`, `CustomObjects`, `Issues`);
  - every test that plays day 2 or 3 to its end;
  - the unit gate's batch list and declared count (461).
- Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (loop) `bash ci/stack.sh up 3-1c dev` -- expected: `project=ocr-3-1c-dev`.
  - After each change, `docker compose -f docker-compose.yml -p ocr-3-1c-dev cp <file> iris:/opt/ocurush/<same path>`, then `Do $SYSTEM.OBJ.Load("<path>","ck")` in `iris session IRIS -U SC`.
  - Copy `content/` in, and run `Installer.ActivateSeason("fixture-3day")` again after the KPI list, the vocabulary, the schema or the fixture changes.
  - Restart the production after loading a changed host or engine class that a host runs (`Choice`, `Composer`, `EffectVerb`, the verbs).
  - Expected: compiled; activation OK.
- (loop) One class per call, among `SupplierScene`, `AdvanceRule`, `EffectRule`, `World`, `WorldRule`, `Issues`, `ComposerRule`, `ContentVocabulary`, `ContentLoader`, `CustomCubes`, `CustomObjects`, `ProductMemberMap`, `ResetRegistry`, `PlayThroughRun`, `SupplierOnTimeGame`, `Slip`, `Boundary` and `Clock`:
  - `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:OcuRush.Test.<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-3-1c-dev exec -T iris iris session IRIS -U SC > <scratchpad file> 2>&1`;
  - then `grep -cE 'passed|failed'` and `grep -E '^ {4,6}(OcuRush|Test).*failed'` on the file;
  - expected: no failed method.
  - Record each class's time. If `SupplierOnTimeGame` or `SupplierScene` runs over 140 s, move its last method into a new sibling class (`SupplierOnTimeHttp` or `SupplierSceneCancel`) that runs alone, and record the move here.
- (once) The unit gate on a fresh `ocr-3-1c-f1`, one call per batch: `OCR_UNIT_STACK=ocr-3-1c-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh > <scratchpad file> 2>&1`, printing only the exit code and counts. The batches:
  - `Advance AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild`
  - `CustomCubes CustomObjects Gateway`
  - `Generator Installer Issues Kit ProductMemberMap`
  - `Production ResetRegistry SeasonActivation ServiceUser`
  - `Routes`
  - `Scene WebApps WorldLock WorldPlan WorldRule`
  - `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule EngineLog`
  - `PlayThrough PlayThroughFault`
  - each alone: `Reset`, `World`, `Choice`, `ChoiceApplied`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`, `ChoiceAgain`, `ChoiceStale`, `PlayThroughRun`, `SceneFinal`, `AdvanceRepair`, `SupplierOnTime`, `SupplierOnTimeGame`, `Slip`, `SupplierScene` (and any class split off above).

  A class that `ci/unit-test.sh` lists and no batch names runs alone. Then `bash ci/stack.sh down ocr-3-1c-f1` -- expected: every batch passes; 461 declared and run.
- (once) Content gate on a fresh `ocr-3-1c-cg`: `OCR_CONTENT_GATE_TIMEOUT=140 bash ci/content-gate.sh ocr-3-1c-cg fixture-3day > <scratchpad file> 2>&1`, then `bash ci/gate.sh content`, then `bash ci/stack.sh down ocr-3-1c-cg`.
  - Expected: `PASS fixture-3day` and `PASS content`.
  - `playthrough.json` changes for real reasons: a new scene, a new hash and new row counts. Keep it, with its timings, and record the `reset`, `advanceToReady` and `clickToApplied` maxima here. The timing-only restore does not apply.
  - If the gate needs more than 140 s, record the time and stop with a `TOOLING:` note. Do not raise any bound past one call's limit.
- (once) Hermeticity on `ocr-3-1c-f1`, before it is removed: each new or changed method of `SupplierScene`, `World`, `Issues` and `SupplierOnTimeGame` runs alone, one per call, in reverse order -- expected: pass; `Unclean()` "".
- (once) `bash ci/gate.sh shell` with no `ocr-*` project up -- expected: `PASS shell`.
- (once) Mutations (Rule 19), each loaded from a scratchpad copy on `ocr-3-1c-dev`. Afterwards load the repository file again, and confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC 1:
    - `Detect` leads with the fewest units → `AdvanceRule:TestTheSupplierDetector…` red;
    - `Advance` drops the supplier candidate → `SupplierScene:TestTheLateTruck…` red.
  - AC 2: `SupplierFigures` takes the share of the first supplier in the answer → `SupplierScene:TestTheLateTruck…` red.
  - AC 3:
    - `ExpediteTruck` without its `land` write → `SupplierScene:TestTheLateTruck…` red;
    - `ReorderElsewhere` without its `fees` line → `EffectRule:TestEachSupplierVerb…` red;
    - `CancelTruck` writes no `cancel` → `SupplierScene:TestCanceling…` red.
  - AC 4: `CancelShipment` without its status check, and with no `AND status = ?` → `World:TestACancel…` red.
  - AC 5:
    - the verbs' lot uid prefix changed to `FX-`, with `InsertLot`'s prefix check removed → `SupplierScene:TestCanceling…` red (fingerprint);
    - the expedite time read from `$Horolog` → `Clock` red.
  - AC 6: the supplier description padded to 129 characters → `Issues:TestEveryIssueKpiDescription…` red.
  - AC 7: grant the engine role one extra column privilege, `UPDATE (hoursDelayed) ON SC_Data.SupplyShipment` → `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` red; revoke it and confirm green.

**Manual checks:**
- `git diff` touches no spine, no `epics.md`, no `docs/api.md`, no `tests/contract/` and no `ci/` script.
- No text claims more than the code does. No non-ASCII character is in the code.
- At the end, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-3-1c-*`.

**Results (implement pass 2 and review, 2026-12-05; stacks `ocr-3-1c-dev`, `-pdev`, `-cg`, `-f1`, `-f2` and `-w1`, all removed; nothing named `ocr-3-1c-*` is left in Docker):**
- Unit gate on fresh stacks, one call per batch: 461 declared and run, 461 passed. Counts per batch: 91, 32, 55, 46, 21, 42, 55, `PlayThrough` 5 and `PlayThroughFault` 8; alone `Reset` 22, `World` 17, `Choice` 12, `ChoiceApplied` 7, `SceneResponse` 5, `ChoiceConfirmed` 4, `ChoiceRepaired` 4, `ChoiceAgain` 5, `ChoiceStale` 2, `PlayThroughRun` 1, `SceneFinal` 8, `AdvanceRepair` 4, `SupplierOnTime` 4, `SupplierOnTimeGame` 4, `Slip` 5, `SupplierScene` 2. `Boundary` and `Clock` are in the first batch and pass. The batch `Production ResetRegistry SeasonActivation ServiceUser` failed on `ocr-3-1c-f1` (`SeasonActivation` 6 of 15 methods, once; see `deferred:`) and passed on the fresh `ocr-3-1c-f2` 6 times, where the rest of the gate ran.
- Class run times on `f2` (the call, with the script's start-up): `SupplierOnTimeGame` 116 s, `ChoiceRepaired` 119 s, `PlayThroughFault` 109 s, `SceneFinal` 95 s, `Choice` 81 s, `SupplierScene` 22 s. No class was split; the one batch split is `PlayThrough` / `PlayThroughFault`.
- Content gate on fresh `ocr-3-1c-cg` (`OCR_CONTENT_GATE_TIMEOUT=140`, 44 s): **PASS fixture-3day**, then `bash ci/gate.sh content`: **PASS content**. Maxima (pool 6): `reset` 0.695 s (target 1, limit 2; 3 samples), `advanceToReady` 2.347 s (target 2, limit 4; 9 samples), `clickToApplied` 0.505 s (target 0.5, limit 1; 15 samples). `content/fixture-3day/playthrough.json` is the new report (season hash `f9f33485...`; rows 155 lots, 5 events, 6 ledger lines, 0 readings; all three options of the supplier scene taken) and is kept. `advanceToReady` and `clickToApplied` are slightly over their targets and inside their limits (`deferred:`).
- `bash ci/gate.sh shell` with no `ocr-*` project up: `PASS shell` (33 passed).
- Hermeticity (each method alone on a fresh stack): the two `SupplierScene` methods, `Scene:TestASceneThatCannotBeComposedIsAnErrorThatNamesIt` and `Production:TestADriftedItemIsReconciled` pass alone; the pass-1 hermeticity runs of `World`, `Issues` and `SupplierOnTimeGame` stand, those classes being unchanged since.
- Review patches: lot dates asserted in both `SupplierScene` tests (storage date and expiry = game date + the part's shelf life); supplier counterparts in `Scene:TestASceneThatCannotBeComposedIsAnErrorThatNamesIt` (a truck the product does not hold; a truck never slipped); `Production:TestADriftedItemIsReconciled` also pins the listed and saved pool and the live jobs of `OcuRush Choice`; `PlayThroughRun` pins 6 ledger rows exactly; `SupplierScene:TestCanceling...` asserts that waiting on day 3 writes no ledger line and leaves the truck in transit; the `ProductMemberMap` message names Story 3.1c. No `Test` method was added: 461.
- Shared surfaces changed by pass 2: the pool size of `OcuRush Scene` and `OcuRush Choice` (`Production`; no other test pins it).
- mutation: AC 1 `Detect` leads with the fewest units (`-units` to `units` in its order key) -> `AdvanceRule:TestTheSupplierDetectorLeadsWithTheTruckWithTheMostAtStake` red.
- mutation: AC 1 `Advance` drops the supplier candidate -> `SupplierScene:TestTheLateTruckIsASceneThatQuotesTheKpiAndRushingItLandsItToday` and `TestCancelingAndBuyingElsewhere...` red.
- mutation: AC 2 `SupplierFigures` takes the share of the first supplier in the answer -> `SupplierScene:TestTheLateTruck...` red.
- mutation: AC 3 `ExpediteTruck` without its `land` write -> `SupplierScene:TestTheLateTruck...` red.
- mutation: AC 3 `ReorderElsewhere` without its `fees` line -> `EffectRule:TestEachSupplierVerbWritesItsLinesAndItsProductRows` and `TestTheWritesOfAnOptionAreNumberedAcrossItsEffects` red.
- mutation: AC 3 `CancelTruck` writes no `cancel` -> `SupplierScene:TestCancelingAndBuyingElsewhereStocksThePartsAndTheTruckNeverComes` red.
- mutation: AC 3 `Choice.SupplierFacts` expires the lots at the game date + 0 instead of + the shelf life -> `SupplierScene:TestTheLateTruck...` and `TestCanceling...` red (the expiry assertion only).
- mutation: AC 3 the `late-truck-wait` option given a `cancel-truck` effect (scratch copy of the scene file) -> `SupplierScene:TestCancelingAndBuyingElsewhere...` red (the wait assertion).
- mutation: AC 4 `CancelShipment` without its status check and without `AND status = ?` -> `World:TestACancelIsWrittenOnlyToATruckInTransit` red.
- mutation: AC 5 the verbs' lot uid prefix `FX-` with `InsertLot`'s prefix check removed -> `SupplierScene:TestCancelingAndBuyingElsewhere...` red.
- mutation: AC 5 the expedite arrival date read from `$Horolog` -> `Clock:TestNoClassReadsTheClockOutsideTheAllowedUses` red.
- mutation: AC 5 (second clause) `SupplierFigures` appends the run id to the `supplier` figure text -> `SupplierOnTimeGame:TestTwoGamesInARowLandTheSameTrucksAndGiveTheSameFigures` red.
- mutation: AC 6 the supplier description padded to 129 characters -> `Issues:TestEveryIssueKpiDescriptionFitsTheIssueField` red.
- mutation: AC 7 `GRANT UPDATE (hoursDelayed) ON SC_Data.SupplyShipment TO OcuRushEngine` -> `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` red; after the `REVOKE` it is green.
- mutation: AC 8 / U-50 `ProductionItems.List` `2 * maxScenes` changed back to `maxScenes + 1` -> `Production:TestThePoolOfTheSceneItemFollowsTheMostScenesOfADay` and `TestADriftedItemIsReconciled` red.
- mutation: AC 8 `season.json` without `supplier-late-truck` in `scenes` -> `ContentLoader:TestFixtureIsAccepted` red (the loader refuses the season, so `PlayThroughRun` keeps the active one).
- mutation: Matrix "Composed" `SupplierFigures` without its "no updated arrival" check -> `Scene:TestASceneThatCannotBeComposedIsAnErrorThatNamesIt` red. The "no cost" check of `LateTrucks.Truck` has no mutation line: every kit part has a purchase-order line, so no test without a product-row write reaches it (triage `reject`).
- Each mutant was loaded from a scratchpad copy; the repository was never edited for one, and `git status --short` and `git diff --stat` were the same before and after them.
- Manual checks: the diff touches no spine, no `epics.md`, no `docs/api.md`, no `tests/contract/` and no `ci/` script; no non-ASCII character was added; Docker shows nothing named `ocr-3-1c-*` (containers, volumes, networks, images).

**QA pass (qa stage, 2026-12-05; stack `ocr-3-1c-dev`, removed):**
- Gaps found against the Matrix and closed, all test files (QA): a supplier option whose truck is no longer in transit when the choice is carried out (Matrix "Truck not `Shipped` at the write"; the carry's rollback and the counted Apply error had no test); a scene of a kind with no facts (Matrix "Humidity effects"; no test read the error); the three options each in a game of their own over HTTP with a new game after each (roles, ledger lines, product rows, fingerprint and the truck's day-0 value); two games with the same non-trivial choices (cancel and reorder) giving the same day-2 and day-3 scenes, figures and ledger lines.
- Owner condition U-49 (a reset and a new game restore a truck's `Canceled` status to its day-0 value): pinned directly by `World:TestACancelIsWrittenOnlyToATruckInTransit` (a reset after a cancel; in transit again, 110 trucks) and `SupplierScene:TestCancelingAndBuyingElsewhere...` (a new game over HTTP: the starting fingerprint and `Shipped|0|0`); the new `SupplierSceneGames:TestEachOptionInItsOwnGameAndANewGameBringsDayZeroBack` also compares the truck with the snapshot's row after each option (a canceled truck included). No new test was needed for it; the mutation below shows all three red.
- New files (QA): `src/OcuRush/Test/SupplierSceneCase.cls` (abstract; the helpers moved out of `SupplierScene.cls`, plus `Signature` and `AssertDayZero`), `src/OcuRush/Test/SupplierSceneGames.cls` (1 test), `src/OcuRush/Test/ChoiceRaceDouble.cls` and `src/OcuRush/Test/ChoiceFactsDouble.cls` (doubles, no tests). Changed (QA): `src/OcuRush/Test/SupplierScene.cls` (now extends `SupplierSceneCase`; +1 test, `TestAChoiceOfATruckThatIsNoLongerInTransitCarriesNothingOut`), `src/OcuRush/Test/ChoiceRule.cls` (+1 test). The declared count is 461 + 3 = 464.
- Runs on `ocr-3-1c-dev` through `ci/unit-test.sh` (`OCR_UNIT_STACK`): `Boundary Clock` 18 of 18; `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule EngineLog` 56 of 56; `Scene WebApps WorldLock WorldPlan WorldRule` 42 of 42; `World` 17 of 17; `SupplierScene` 3 of 3 (66 s with the script's start-up); `SupplierSceneGames` 1 of 1 (43 s).
- mutation: U-49 `Reset.RestoreRow` drops `status` from the patch of a truck that reads `Canceled` -> `World:TestACancelIsWrittenOnlyToATruckInTransit`, `SupplierScene:TestCancelingAndBuyingElsewhereStocksThePartsAndTheTruckNeverComes` and `SupplierSceneGames:TestEachOptionInItsOwnGameAndANewGameBringsDayZeroBack` red.
- mutation: Matrix "Truck not Shipped" `Choice.Carry` ignores the refusal of `LandShipment` -> `SupplierScene:TestAChoiceOfATruckThatIsNoLongerInTransitCarriesNothingOut` red.
- mutation: Matrix "Truck not Shipped" `Choice.Carry` ignores the refusal of `CancelShipment` -> the same test red.
- mutation: Matrix "Truck not Shipped" `Choice.Carry` commits instead of rolling back on an error -> the same test red (the lot written before the refused landing stays).
- mutation: Matrix "Humidity effects" `Choice.Facts` no longer errors for a kind with no facts -> `ChoiceRule:TestASceneOfAKindWithNoFactsIsAnErrorThatNamesTheKindsThatHaveThem` red.
- mutation: AC 5 (same choices, same figures) `Composer.SupplierFigures` adds a per-call counter to the `units` figure text -> `SupplierSceneGames:TestEachOptionInItsOwnGameAndANewGameBringsDayZeroBack` red.
- Each mutant was loaded from a scratchpad copy and the repository file loaded again afterwards; `git status --short` shows no change to any file outside `src/OcuRush/Test/`.

**Code review (2026-12-06; stacks `ocr-3-1c-u1`, `-u2`, `-u3`, `-cg1`, `-cg2` and `-f1`, all removed; nothing named `ocr-3-1c-*` is left in Docker):**
- Unit gate on the fresh `ocr-3-1c-f1`, final tree (the review's patches included), one call per batch: 464 declared and run, 464 passed. Counts: `Production ResetRegistry SeasonActivation ServiceUser` 46 (run first); the first batch 91 (`Boundary` and `Clock` pass); 32; 55; `Routes` 21; 42; 56; `PlayThrough` 5; `PlayThroughFault` 8; alone `Reset` 22, `World` 17, `Choice` 12, `ChoiceApplied` 7, `SceneResponse` 5, `ChoiceConfirmed` 4, `ChoiceRepaired` 4, `ChoiceAgain` 5, `ChoiceStale` 2, `PlayThroughRun` 1, `SceneFinal` 8, `AdvanceRepair` 4, `SupplierOnTime` 4, `SupplierOnTimeGame` 4, `Slip` 5, `SupplierScene` 3, `SupplierSceneGames` 1. Call times: the first batch 120 s, `ChoiceRepaired` 122 s, `SupplierOnTimeGame` 116 s, `PlayThroughFault` 109 s, `SupplierScene` 70 s, `SupplierSceneGames` 44 s. No `Test` method was added: 464.
- Hermeticity: `SupplierScene:TestTheLateTruck...` and then `TestCanceling...`, each alone on `f1` (the reverse of the class order): both pass.
- `bash ci/gate.sh shell` with no `ocr-*` project up: `PASS shell` (33 passed).
- Content gate, run 1 on the fresh `ocr-3-1c-cg1` (`OCR_CONTENT_GATE_TIMEOUT=140`, 48 s): `PASS fixture-3day`, then `PASS content`. Maxima: `reset` 0.722 s (3 samples), `advanceToReady` 2.382 s (9 samples), `clickToApplied` 0.487 s (15 samples). Hash `f9f33485...`, rows unchanged (155 lots, 5 events, 6 ledger lines, 8 trucks in transit).
- Content gate, run 2 on the fresh `ocr-3-1c-cg2`: `PASS fixture-3day`, `PASS content`. Maxima: `reset` 0.689 s, `advanceToReady` 2.327 s, `clickToApplied` 0.484 s (3, 9 and 15 samples). Both runs changed only the three timings of `content/fixture-3day/playthrough.json`, which was restored byte for byte to its `441730e` version after each.
- **DW-124, where the advance's time goes** (throwaway `ocr-3-1c-u1`; scratch copies of `Advance`, `Composer` and `SceneProcess` with time marks, loaded only there; two games after a cold first one; milliseconds from the advance call; only labels, timings and REST paths were printed):
  - The advance call: settling and repair 0; `Plan`'s six reads 55 to 97 (shipments 10 to 42, task-1 KPI 8 to 15, suppliers 5, demand plan 7, bill of materials 6 to 7, stock 11 to 14); detection and events 3; phase 1 3 to 10; cube sync 100 to 133; `kpiissues` 7 to 8 per kind; the issue list and the analysis start 15 per scene. The call returns at 0.21 to 0.26 s.
  - The wait for the scenes' issues: the product's `Queue Issue Analysis` hands the first scene to `OcuRush Scene` 0.4 to 0.85 s after the call, at its next poll, and the day's second scene exactly 1.0 s after the first (1,001 to 1,006 ms on all four two-scene days measured), though both analyses were started 15 ms apart. The queue starts one analysis per call interval, which AD-15 sets to 1 s (`SC.Core.BP.Service.QueueIssueAnalysis` is deployed without source; measured).
  - The compose per scene: expiry 29 to 31; supplier 45 (one part) and 58 to 79 (three parts: three purchase-order-line reads of 14 to 15 each, the KPI read 15, the supplier read 5). Writing the analysis and the task 2; the next state poll marks the scene ready within 0.1 s.
  - Result: the eight two-scene days measured were ready at 1.62 to 2.25 s (1.80 to 1.89 s on the warm instrumented games), and a day can reach about 2.4 s when the first poll falls late; a one-scene day at 0.43 to 0.95 s (2.17 s on the cold first advance of a fresh stack, which the gate's warm-up advance absorbs).
  - Cause: the product's queue and AD-15's 1 s interval, so earlier code: a day's second scene waits one interval. This story's code adds at most 80 ms (the supplier compose); folding its per-part reads into one would save at most 30 ms. No 3.1c fix: DW-124 is `routed` to 6.2 (with DW-85), whose Rush Week days carry more scenes; the fix needs AD-15's interval changed (an owner veto item) or another way to start the analyses.
- **DW-125:** the batch `Production ResetRegistry SeasonActivation ServiceUser`, run as the first batch on four fresh stacks (`u1`, `u2`, `u3`, `f1`), passed 46 of 46 each time. Not reproduced: `wontfix-accepted`, `reopen_if` a second failure.
- **DW-80:** resolved by the final tree; `Issues:TestEveryIssueKpiDescriptionFitsTheIssueField` pins it (mutation above).
- mutation: AC 3 `CancelShipment` declares `Writes SC_Data.SupplyShipment: status, cancelledDateTime` (a column the registry lacks) -> `ResetRegistry:TestEveryWorldWriteIsInTheRegistry` red.
- mutation: AC 4 `CancelShipment`'s doc without "Exception (e)" -> `Boundary:TestRealTreeHasNoFindings` red (the letter test).
- mutation: AC 4 `CancelShipment` renamed `CancelTruckShipment` -> `ProductMemberMap:TestEveryMovedMemberLivesInItsConcernClass` red.
- mutation: AC 5 `LateTrucks.Truck` calls `SC.Data.SupplyShipment` in-process -> `Boundary:TestRealTreeHasNoFindings` red.
- mutation: AC 2 (Matrix "Composed") the `due` figure names the field `updatedEta` -> `SupplierScene:TestTheLateTruckIsASceneThatQuotesTheKpiAndRushingItLandsItToday` red (the sources assertion).
- mutation: AC 2 `Suppliers.Path()` calls `KpiValuesPath` without the dimension -> `SupplierScene:TestTheLateTruck...` red (the literal path).
- mutation: AC 1 `World.TruckUnits` counts lines instead of units -> `SupplierScene:TestTheLateTruck...` red (the event's lead).
- mutation: AC 3 (Matrix "Expedite") `Choice.SupplierFacts` gives every lot the first part's shelf life -> `SupplierScene:TestTheLateTruck...` red (two of day 3's lot expiries).
- mutation: AC 3 `ExpediteTruck` lands the truck at its estimate (`facts.eta`) -> `EffectRule:TestEachSupplierVerbWritesItsLinesAndItsProductRows` red.
- Each mutant was loaded from a scratchpad copy into a throwaway stack and the repository's copy loaded again (production restarted around each); the repository was never edited for one.
- Shared surfaces changed by the review: none that another test asserts (`Product.Issues` gains `KpiValuesPath`; `SupplierSceneCase` gains `SourceText` and `Lead`).

## Auto Run Result

Status: done
Blocking condition: none

Summary: story 3.1c is built and verified. A late truck is a supplier scene: a pure detector (`Engine.LateTrucks`) turns the day's slips into one `supplier` event led by the truck with the most units; the KPI `OcuRushSupplierLate` raises its issue; the composer quotes the task-1 KPI and the truck's own figures; three verbs (`expedite-truck`, `reorder-elsewhere`, `cancel-truck`) write ledger lines and, through `Product.World` (`InsertLot`, `LandShipment`, the new `CancelShipment`), product rows; the fixture gets `supplier-late-truck`; DW-80 is pinned. This pass applied U-50: the `OcuRush Scene` and `OcuRush Choice` pools are `max(3, 2 * maxScenesPerDay)` (6 on the fixture), and the content gate now passes with `clickToApplied` 0.505 s.

Files changed (this pass, on top of the first pass): `src/OcuRush/Install/ProductionItems.cls` (pool formula and docs), `src/OcuRush/Test/Production.cls`, `Scene.cls`, `SupplierScene.cls`, `PlayThroughRun.cls`, `ProductMemberMap.cls` (pins and review patches), `docs/handoff/platform-facts.md` (pool note), `content/fixture-3day/playthrough.json` (the real new report: a new hash, three scenes, 155 lots, 5 events, 6 ledger lines, 15 click samples). The first pass's files are as the Code Map lists them.

Review: 34 findings, 0 high; 8 rows patched (lot dates, supplier compose error cases, pool test and mutation lines, exact ledger pin, wait-option pin, message), 1 finding deferred (timings over two product targets) plus one unexplained `SeasonActivation` failure on one stack, also in `deferred:`, and 25 rows rejected with their reasons in the triage log. Follow-up review recommended: false (no high patched, one medium pair patched in tests only).

Verification: see `## Verification` (461 of 461 tests, content gate and `PASS content`, `PASS shell`, 18 mutations red, stacks removed).

Residual risks: `advanceToReady` 2.347 s and `clickToApplied` 0.505 s are over their targets (2 s and 0.5 s) and inside the gate's limits; `SeasonActivation` failed once on a first gate stack with no cause found; an option that combines truck verbs contradictorily fails at choice time, not at load time (Design Note 7).
