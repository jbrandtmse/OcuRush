---
title: 'Story 3.1: The supplier on-time KPI (task 1)'
type: 'feature'
created: '2026-12-05'
status: 'done'
baseline_revision: 'd2273ff88027d9dee4a692a72fc63feb086a6e9d'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-0c-stale-completions-and-the-repair-hardened-and-pinned.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** Task 1 does not exist yet. The product holds no on-time KPI by supplier. The day-0 test cannot check each supplier's share (DW-2), and the reset fingerprint lacks the task-1 KPI (U-18). The world step lands trucks only as new lots and never writes the shipment rows, so a KPI over the product's supply shipment cube could never move during a game.

**Approach:** `ActivateSeason` creates one Business KPI, `OcuRushSupplierOnTime`, through the documented KPI API. It is a percentage over `SupplyShipmentCube`, expanded by supplier. The denominator is the delivered shipments. The numerator is those that arrived no more than 8 hours after the requested time. The world step marks each landed truck `Delivered`, with its arrival time, through a new (e) write. The reset puts those rows back, reading only the shipments in transit at day 0 (a registry `scope`). The fingerprint gains the KPI per supplier.

## Boundaries & Constraints

**Always:**
- Every product call goes through `OcuRush.Product.*` (AD-1). The KPI is made and read through documented REST. The truck write is one typed (e) method that declares `Writes SC_Data.SupplyShipment: status, actualTimeOfArrival`. The reset's restore is a documented-REST `PATCH`.
- The KPI's denominator counts delivered shipments only. For an in-transit shipment the product computes the arrival category from the real clock (`CubeUtil.getHoursLateWithDefaultActual`), so in-transit rows must never enter the KPI (AD-19).
- Arrival times are derived only from the shipment's ETA and the game's dates. There is no clock read and no random draw.
- The world lock is never held across a REST or cube call (Conventions, Concurrency).
- Assertion messages carry codes and counts only. Credentials are checked only through `Gateway.SecretIn`.
- Extend the existing siblings named under Design Notes; do not copy them.

**Never:**
- Slips, thresholds and the late-truck rule: those are 3.1b (DW-8).
- The supplier detector, scene, slots and verbs: those are 3.1c (DW-80).
- Any change to `OcuRushPlayer` or any new AD-1 letter.
- In-process SQL in the reset's restore.
- Paging all 1,777 shipments on every reset or fingerprint.
- An issue-raising flag on the task-1 KPI, and adding it to `Reset.KpiNames` (the stray-issue filter stays limited to OcuRush's issue-raising KPIs).
- A KPI condition with `%NOT` (measured: product 500).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Day-0 read | Fixture active, no advance | `Suppliers.OnTime` gives 6 entries keyed by supplier name, each `{value, onTime, delivered}`, equal to the kit reference | none |
| In-window truck | Day *d*: `Shipped` truck whose ETA date is in the window | Plan `arrivals` holds `{uid, supplierId, arrivedAt = ETA}`; Apply sets `status` `Delivered` and `actualTimeOfArrival` | none |
| Overdue truck | Day 1: `Shipped` truck whose ETA date ≤ `dayZero` | `arrivedAt` = the first covered date at the ETA's time of day (e.g. `2026-12-12T09:00:00Z`) | none |
| Truck no longer in transit | `LandShipment` on a row whose status is not `Shipped` (any case), or which is missing | Error naming the truck; nothing written; Apply rolls back its level | Apply returns the error |
| Bad arrival text | `arrivedAt` not `YYYY-MM-DDTHH:MM:SSZ` | Error; nothing sent | same |
| Bad dimension | `Issues.KpiValues(name, "sup plier", …)` | Refused; nothing sent | error status |
| Reset after a game | Some fixture trucks landed | Scoped list `status=Shipped`; each snapshot uid missing from it is `PATCH`ed back to `{status: Shipped, actualTimeOfArrival: null}`; cubes synced; fingerprint equals the start | a `PATCH` error stops the reset (status stays `resetting`) |
| Older snapshot | The snapshot holds no rows for the new table (older registry) | Non-game rows of that table are skipped, as today | none |

</intent-contract>

## Code Map

- `src/OcuRush/Install/KpiDefinitions.cls` -- the one KPI list (`kpis` per event kind, `ForKind`). Add an array `business` of `{task, definition}` (KPIs that raise no issue, made for every season) and `ForTask(task)`. Update the class doc.
- `src/OcuRush/Install/Installer.cls` -- `EnsureKpis` l.428-453 (called by `ActivateSeason` l.392): after the kinds, ensure each `business` definition with `Issues.EnsureKpiDefinition` (no listing grant). Update the docs at l.305 and l.421-427. Add no step.
- `src/OcuRush/Product/Issues.cls` -- `KpiValue` l.54-72. Add `KpiValues(name, dimension, Output values As %DynamicArray, context)`, which sends `kpi/values/<name>` plus `?expandDimension=<dimension>` when `dimension` is not "". It refuses a dimension that is not letters. It returns the answer's `values` array ("" when absent). `KpiValue` becomes a call of `KpiValues` with "" that picks the `kpi` label (behavior unchanged).
- `src/OcuRush/Product/Gateway.cls` l.43 `ROUTES` -- `GET /api/SC/scbi/v1/kpi/values/{name}` → `…/{name}{?query}`. `QueryFits` l.269 is unchanged.
- **New** `src/OcuRush/Engine/Suppliers.cls` -- `OnTime(Output shares As %DynamicObject, context As %DynamicObject = "") As %Status`:
  - takes the KPI name and dimension from `KpiDefinitions.ForTask("supplier-on-time")`;
  - reads through `Issues.KpiValues`;
  - returns `{<label>: {"value", "onTime": details.rawValue, "delivered": details.baseValue}}` in the product's order;
  - errors when the answer is not expanded by supplier or an entry lacks `details`.
- `src/OcuRush/Engine/ResetRegistry.cls` -- the `Items` XData. Add `{"table": "SC_Data.SupplyShipment", "api": "supplyshipments", "columns": ["status", "actualTimeOfArrival"], "scope": {"status": "Shipped"}}` and document `scope`. `CheckDeclarations` is unchanged.
- `src/OcuRush/Engine/Snapshot.cls`:
  - `Take` l.30, `Fingerprint` l.156: pass `tEntry.%Get("scope")` as the `ListRecords` filter.
  - `Kept` l.53-61: a listed column the record lacks is kept as JSON `null` (measured: a `Shipped` record has no `actualTimeOfArrival` key).
  - `Fingerprint` adds `"supplierOnTime"` from `Suppliers.OnTime`.
  - `Differences` l.174-195 names `supplierOnTime` when it differs.
  - Update the class and method docs (a scoped table's `rows` count only the scope).
- `src/OcuRush/Engine/Reset.cls`:
  - `RestoreTables` l.146-156: pass the scope.
  - `RestoreTable` l.159-194: for a scoped entry, a snapshot uid missing from the listed rows is patched back with its snapshot row instead of being an error.
  - `Differs` l.197-209: snapshot `null` equals a missing key.
  - Update the class doc's step 3.
- `src/OcuRush/Engine/World.cls`:
  - Factor the window test out of `Landings` l.188-213 into a private `InWindow(shipment, after, through)`.
  - `Build` l.93-128 adds `arrivals`: one `{uid, supplierId, arrivedAt}` per landed shipment, in uid order. `arrivedAt` is the ETA when its date is after `after`, else the first covered date plus the ETA's time.
  - `Apply` l.133-168 calls the gateway's `LandShipment` for each arrival after the lots and before the takes.
  - Rewrite the class doc l.1-21 (the step now also writes the landed trucks).
- `src/OcuRush/Product/World.cls` -- new `LandShipment(uid, arrivedAt)`, shaped like `SetLotQuantity` l.149-173:
  - It reads the status of the row it writes, refuses one not `Shipped`, then runs `UPDATE … SET status = 'Delivered', actualTimeOfArrival = '<date> <time>' WHERE uid = ? AND status = ?`.
  - It checks `SQLCODE` and 1 row.
  - Doc lines: "Exception (e)" and `Writes SC_Data.SupplyShipment: status, actualTimeOfArrival`. Update the class doc l.1-7.
- `src/OcuRush/Product/Security.cls` l.41 `ENGINEGRANTS`: append `SELECT (uid, status) ON SC_Data.SupplyShipment;UPDATE (status, actualTimeOfArrival) ON SC_Data.SupplyShipment`. Update the doc l.36-40.
- `docs/handoff/platform-facts.md` -- add a "Supplier on-time KPI (measured, Story 3.1)" section with the measured facts under Design Notes.
- `content/fixture-3day/playthrough.json` -- rewritten by the content gate. The `rows` gain a `SupplyShipment` key. Commit it.
- Read-only:
  - `Engine/Advance.cls`: `Find` l.240-247 already runs `Reset.SyncCubes` in phase 2 of every advance, so the KPI moves with no advance change.
  - `Engine/PlayThrough.cls` l.179-184 and l.385-397 (rows come from the fingerprint's `tables`).
  - `Install/Kit.cls` `KitDir()`.
- Test anchors (shared surfaces, updated in place):
  - `Test/ResetRegistry.cls` l.85 (4 → 5 tables). `TestEachEntryIsAReadableTable` l.73-86 passes the entry's scope.
  - `Test/World.cls` l.576-577: `OwnNames` gains `LandShipment`, and the loop bound follows the list. `TestDayOneLandsEveryTruckDueByMonday` l.159 also asserts 89 arrivals and 21 still `Shipped` after the apply. `TestAFailedWriteLeavesNothing` l.435 also asserts 110 still `Shipped`.
  - `Test/ProductMemberMap.cls`:
    - l.33 World gains `LandShipment`;
    - l.39 Issues gains `KpiValues`;
    - l.87 73 → 75;
    - its class doc.
  - `Test/Gateway.cls` l.265: add `GET /api/SC/scbi/v1/kpi/values/OcuRushSupplierOnTime?expandDimension=supplier` to the allowed samples.
  - `Test/Issues.cls` l.140-157: if it counts KPI-definition GETs, count by the expiry path only.
  - `Test/SeasonActivation.cls` `Reference` l.122-156 is the shape for the new Python reference.
  - `Test/KpiRestDouble.cls` serves the KPI read tests.
  - Search `src/OcuRush/Test` for `Fingerprint`, `Starting()`, `ResetRegistry`, `"Shipped"`, `supplyshipments`, `kpi/values`, `KpiValue(` and `OwnNames`.

## Tasks & Acceptance

**Execution** (in this order):
- `src/OcuRush/Product/Gateway.cls`, `src/OcuRush/Product/Issues.cls` -- `ROUTES` query on `kpi/values`; `KpiValues`; `KpiValue` through it -- the read of the KPI by supplier.
- `src/OcuRush/Install/KpiDefinitions.cls`, `src/OcuRush/Install/Installer.cls` -- the `business` list holding the definition under Design Notes; `ForTask`; `EnsureKpis` -- AC 1.
- `src/OcuRush/Engine/Suppliers.cls` (new) -- `OnTime` -- AC 1, 2, 5.
- `src/OcuRush/Product/World.cls`, `src/OcuRush/Engine/World.cls`, `src/OcuRush/Product/Security.cls` -- `LandShipment`, `arrivals`, `Apply`, grants, docs -- AC 3, 4, 6.
- `src/OcuRush/Engine/ResetRegistry.cls`, `src/OcuRush/Engine/Snapshot.cls`, `src/OcuRush/Engine/Reset.cls` -- scope, `Kept` null, fingerprint key, scoped restore -- AC 5.
- Shared-surface tests (Code Map) -- updated to the new shapes.
- Tests (new `Test*` methods; the declared count becomes 424 + 10 = 434):
  - **New** `src/OcuRush/Test/SupplierOnTime.cls` (extends `Test.ApiCase`):
    - `TestTheKpiIsDefinedAndAnswersEverySupplier`: the definition reads back equal to `ForTask`, and a second `EnsureKpis` is `unchanged`. The expanded and unexpanded reads answer OK, with 6 entries, each `delivered` > 0.
    - `TestTheSharesMoveAsTrucksLandOverTheFixture`: in-process `Engine.Advance.Advance` for days 1 to 3, with the Shipped count read through `Dataset.ListRecords` with the `status` filter (never SQL; `Test.Boundary`). After each day: the Shipped count is 21, 13, 7. Each supplier's `onTime`/`delivered` equal day 0 plus that supplier's arrivals so far, each counted on time when `arrivedAt` ≤ the record's `requestedTimeOfArrival` + 8 h. Each day changes at least one supplier's counts, and day 1 changes at least one `value`.
    - `TestAnAdvanceByThePlayerLandsTheTrucks`: real HTTP `POST /day/advance` (`AdvanceDay`). It answers 200; the total `delivered` is 1667 → 1756; roles after equal roles before.
  - `src/OcuRush/Test/SeasonActivation.cls` `TestDayZeroOnTimeSharesEqualTheKit` (DW-2):
    - The Python `OnTimeReference(shipmentsPath, suppliersPath)` reads `supplyShipments.csv` and `suppliers.csv` from `Kit.KitDir()`. A row with `DeliveryDate` is delivered; it is on time when (DeliveryDate − RequestedDeliveryDate) ≤ 8 h. The result is keyed by supplier `Name`.
    - `onTime` and `delivered` equal the reference per supplier, and |`value` − 100·onTime/delivered| < 1.
    - Pin: `Cocoa Ridge Chocolatiers 247/276|Golden Oven Bakery 186/292|Harvest Hollow Nut Co. 240/259|North Pole Confections 287/304|Prairie Crunch Snacks 159/267|Ribbon & Box Packaging 262/269`.
  - `src/OcuRush/Test/Reset.cls`:
    - `TestTheFingerprintHoldsTheOnTimeOfEachSupplier`: `supplierOnTime` equals `Suppliers.OnTime`, and `tables.SupplyShipment.rows` is 110.
    - `TestAResetPutsTheLandedTrucksBack`: three days of `World` steps then `Reset`; Shipped is 110, and the fingerprint (KPI included) equals the start. Before the reset, `Differences` names `SC_Data.SupplyShipment` and `supplierOnTime`.
  - `src/OcuRush/Test/World.cls`:
    - `TestALandedTruckIsWrittenDeliveredOnItsArrival`: a truck's record after Apply reads `Delivered` with `actualTimeOfArrival` = its `arrivedAt`.
    - `TestLandingATruckNotInTransitWritesNothing`: `LandShipment` on a `Delivered` kit row and on a missing uid errors, and the row is unchanged.
  - `src/OcuRush/Test/WorldRule.cls` `TestATruckArrivesOnItsEtaOrOnTheFirstDayItCanLand`: pure `Build` on inline shipments, covering the in-window and overdue cases.
  - `src/OcuRush/Test/KpiRead.cls` `TestTheValuesByDimensionComeBackAsTheProductListsThem`: with `KpiRestDouble`, the path carries `?expandDimension=supplier` and the array returns; a dimension with a space is refused, with nothing sent.
- `docs/handoff/platform-facts.md` -- the measured facts.

**Acceptance Criteria:**
- AC 1 (AD-14, AD-4, AD-1; Story AC 1): Given the installer or `ActivateSeason`, when it runs, then the product holds `OcuRushSupplierOnTime` as `KpiDefinitions` lists it (a rerun changes nothing), and its expanded read through the gateway answers with one entry per kit supplier, each with a share and a non-zero denominator, with no zero-denominator error at day 0 or after any fixture day. (`SupplierOnTime:TestTheKpiIsDefined…`, `…TestTheSharesMove…`)
- AC 2 (DW-2, U-17, AD-4): Given an activated season at day 0, when each supplier's share is read from the KPI, then its on-time and delivered counts equal the reference computed from the kit's files, and its value is that share in whole percent. (`SeasonActivation:TestDayZeroOnTimeSharesEqualTheKit`)
- AC 3 (AD-14, AD-19; Story AC 2): Given the fixture with 110 trucks in transit, when days 1 to 3 advance, then 89, 8 and 6 trucks land as `Delivered` at their arrival times, and each supplier's KPI counts equal day 0 plus its landed trucks. The value moves. (`SupplierOnTime:TestTheSharesMove…`, `World`, `WorldRule`)
- AC 4 (AD-13, U-22; real HTTP): Given the unprivileged web user, when it posts `/day/advance`, then the trucks land through the engine role's grants, and the roles after equal the roles before. (`SupplierOnTime:TestAnAdvanceByThePlayer…`)
- AC 5 (U-18, AD-5): Given a game that landed trucks, when it is reset or a new game starts, then every landed truck is back in transit and the fingerprint, with the KPI per supplier and the in-transit count, equals the starting one. (`Reset` ×2; `World:TestAResetAfterThreeDays…`; the play-through's fingerprint after every reset)
- AC 6 (AD-1 (e), AD-5): Given a truck that is not in transit, when `LandShipment` runs, then it writes nothing and errors; a failed Apply leaves every truck in transit; `CheckDeclarations` passes. (`World` ×2, `ResetRegistry`)
- AC 7 (AD-7, AD-17, AD-19, AD-1): Given the story's tree on fresh `ocr-3-1-*` stacks, when the unit gate (with `Boundary` and `Clock`), the shell suites and `ci/content-gate.sh <stack> fixture-3day` run, then all pass. Every timing stays inside its gate, and the play-through's reset maximum is recorded under Verification.

## Spec Change Log

## Review Triage Log

### 2026-12-05 - Review pass
- verdicts: 30 findings - high 0, medium 5, low 23, false 2, maybe-false 0; 5 patched (4 findings in 3 tests, plus 2 new tests), 25 rejected with reasons
- findings:
  - `[low]` `reject` Blind: the reset's 1 s assertion has a thin margin - the same shape as the existing "reset within a second" test, and the binding NFR1 condition names a measured 1 s; the content gate's maximum is recorded under Verification.
  - `[low]` `reject` Blind/Edge: the fingerprint fails when the KPI read fails - by design: the starting fingerprint must hold the KPI (U-18), and the reset fails closed.
  - `[low]` `reject` Blind/Edge: a date-only or malformed ETA makes `LandShipment` refuse and the day fail - the kit's ETAs are full ISO times and a refused write fails closed (AD-1 (e)); no reachable input.
  - `[low]` `reject` Blind/Edge: a shipment with no `lineItems` is written Delivered but makes no lot - pinned deliberately by the SH-2 case of `WorldRule`; the truck did arrive.
  - `[false]` `reject` Blind: the scope filter is case-exact while `InWindow` accepts any case - the kit holds 110 `Shipped` and the 110/21/13/7 counts are measured through the same filter.
  - `[low]` `reject` Blind: restore branches, `Differs` null cases and `Kept` for other tables have no tests of their own - covered end to end by `Reset:TestAResetPutsTheLandedTrucksBack`; the two missing matrix paths are patched (rows below).
  - `[low]` `reject` Blind: the value check is within 1 of the share - the spec's own decision (rounding is an inference, not a measured rule).
  - `[low]` `reject` Blind: no negative route tests for other query keys - `QueryFits` is unchanged and already tested; `KpiValues` limits the dimension.
  - `[low]` `reject` Blind: `Differences` names `supplierOnTime` without the supplier - the spec says it names the key.
  - `[low]` `reject` Blind: the Python reference assumes clean data - kit files are fixed.
  - `[low]` `reject` Edge: duplicate supplier labels or non-numeric counts in `OnTime` - the product's answer is keyed by supplier name and guards add complexity for no reachable input.
  - `[low]` `reject` Edge: a snapshot truck deleted by the product gives a PATCH 404 instead of the named error - the reset still stops with an error naming the call.
  - `[low]` `reject` Edge: a game or stray shipment outside the scope survives a reset - the engine writes no shipment rows other than the in-transit ones; scoping is the spec's decision 4.
  - `[medium]` `patch` Edge: `TestTheKpiIsDefined...` iterates a read that may be "" and aborts with an INVALID OREF - guarded.
  - `[false]` `reject` Edge: the spec says `Engine.Advance.Advance` but the test calls `AdvanceDouble.Advance` - the double extends `Advance` and settles the scene at once; every in-process advance test uses it.
  - `[medium]` `patch` Gap: `TestTheSharesMove...` passes with 2 assertions when the day is refused - the refusal is asserted "" and a missing `world` fails.
  - `[low]` `reject` Gap: the `Suppliers.OnTime` error guards have no test - a test needs a seam for a one-class read; the guards are defensive and AC 1 to 5 pin the happy path.
  - `[medium]` `patch` Gap: the older-snapshot matrix row has no test - new `Reset:TestAnOlderSnapshotWithoutTheShipmentRowsIsSkipped`.
  - `[medium]` `patch` Gap: a scoped PATCH error stopping the reset is unpinned - new `Reset:TestAScopedRestoreThatCannotPatchARowStaysResetting`.
  - `[low]` `reject` Gap: no test for a `Shipped` row with a stray arrival time - not reachable by the engine's own writes.
  - `[medium]` `patch` Gap: `TestDayZeroOnTimeSharesEqualTheKit` depends on earlier tests leaving day 0 - the test establishes its own day 0.
  - `[low]` `reject` Gap: the 1 s assertion margin - as above.
  - `[low]` `reject` Gap: `playthrough.json` not yet rewritten - the content gate writes it in the once phase.
  - `[low]` `reject` Gap: no positive control that the second `EnsureKpis` made calls - `TestTheKpiIsDefined...` also reads the definition back equal.
  - `[low]` `reject` Gap: `kpiDimensions[0]` assumed to be the supplier - the one definition has one dimension.
  - `[low]` `reject` Intent: readings enumerated; the diff implements the engine and gateway method reading with one real-HTTP test; no divergence to act on beyond the rows above.
  - `[low]` `reject` Intent: no test drives `ActivateSeason` from a state without the KPI - `Installer` and `SeasonActivation` runs on fresh stacks do (first activation).
  - `[low]` `reject` Intent: the scoped restore patches every missing snapshot row unconditionally - the spec's design (a row the game moved out of scope).
  - `[low]` `reject` Intent: fixture-specific literals in tests - the tests are fixture-bound by the spec.
  - `[low]` `reject` Intent: `LandShipment` guarded update untested for a mid-flight status change - one process under the world lock.


## Design Notes

**Measured in the plan stage** (throwaway `ocr-3-1-plan`, IRIS 2026.1 Build 234U, 2026-12-05, removed; probe class never committed; only counts, codes and KPI values printed):
- A percentage KPI over `SupplyShipmentCube` is accepted by `POST kpi/definitions` with no thresholds:
  - base `[actualTimeOfArrival].[H1].[value].&[Delivered]`;
  - condition `{[actualVsRequestedDelivery].[H1].[status].&[Early],[actualVsRequestedDelivery].[H1].[status].&[OnTime]}`;
  - `kpiDimensions` `[{"name":"supplier","label":"Supplier","cubeDimension":"[supplier].[H1].[name]"}]`.

  `GET kpi/values/<name>?expandDimension=supplier` as the service user answered 200 in 15-31 ms. The answer was `{kpiName, expandDimension, values:[{label:<supplier name>, value:<whole percent>, details:{rawValue, baseValue}}]}`, with names sorted. The unexpanded read gave `label` `kpi`: 1381/1667, value 83. The definition echoes exactly, and `EnsureKpiDefinition` reads `unchanged`. A KPI without `kpiDimensions` ignores `expandDimension`. The value is rounded up in every case seen (89.49 → 90; inference: not a measured rule, so tests compare within 1).
- Day 0 per supplier (rawValue/baseValue) equals the kit computation exactly: 247/276, 186/292, 240/259, 287/304, 159/267, 262/269.
- `%NOT [actualVsRequestedDelivery]…&[Late]` as a condition answers 500 `<INVALID OREF>`. A zero denominator answers 500 `<DIVIDE>`, both unexpanded and expanded.
- SQL `UPDATE SC_Data.SupplyShipment SET status, actualTimeOfArrival` gives SQLCODE 0 and 1 row (as `%All`). After `Cubes.SynchProductCubes` (11-37 ms) the KPI counts move. 100 such updates took 5 ms.
- A `Shipped` record over the data API has no `actualTimeOfArrival` key. `PATCH {"status":"Shipped","actualTimeOfArrival":null}` clears the column (SQL reads it null) in 4.3 ms per row; 100 patches took 0.43 s. After a sync the KPI returns to day 0.
- Listing all shipments takes 385 + 247 + 6 ms (pages 1,000/777/0). `status=Shipped` gives 110 rows in 40-118 ms.

**Decided in-stage:**
1. *On time is "no more than 8 hours after the requested time"* (the cube's Early and OnTime bands of `actualVsRequestedDelivery`). Against requested, the kit gives 59.6% to 97.4%, which matches the planning fact "about 60% to 97%". Against committed it gives 55.6% to 67.0%. The requested date comes from the purchase order, as the contest's task names. Reversible: one condition string.
2. *The KPI is not a kind's KPI.* It is listed under a new `business` array of `KpiDefinitions` and made for every season by `EnsureKpis` (no new installer step). `Reset.KpiNames` keeps reading `kpis` only.
3. *Arrival time:* the ETA when its date is inside the day's window; otherwise, which only happens on day 1 (56 kit trucks are overdue at day 0), the first covered date at the ETA's time of day. The trucks land on the dates the world-step convention already gives.
4. *No paging.* The registry `scope` keeps the snapshot, restore and fingerprint to the 110 trucks in transit at day 0, the only shipment rows the engine changes. DW-53 is resolved and stays so: the largest scoped read is 110 rows.
5. *The fingerprint keeps counts as well as the value* (`onTime`, `delivered`), because one truck may not move a whole percent.
6. The tree was clean at planning (HEAD `fab589c6f7426b7ef2cc2db2b6468c66b70372db`). The kit CSVs were read into the scratchpad for the reference only. No slot call was made.

**For the lead's ruling (veto window; planned fully, built as written unless vetoed):**
1. *Stored data:*
   - (a) the product-stored KPI definition `OcuRushSupplierOnTime`, exactly:
     `{"name":"OcuRushSupplierOnTime","label":"OcuRush supplier on-time delivery","description":"Share of each supplier's delivered supply shipments that arrived no more than 8 hours after the requested time.","type":"DeepSee","baseObject":"SupplyShipment","status":"Active","issueKpi":false,"deepseeKpiSpec":{"namespace":"SC","cube":"SupplyShipmentCube","kpiMeasure":"%COUNT","valueType":"percentage","kpiConditions":["{[actualVsRequestedDelivery].[H1].[status].&[Early],[actualVsRequestedDelivery].[H1].[status].&[OnTime]}"],"baseConditions":["[actualTimeOfArrival].[H1].[value].&[Delivered]"],"kpiDimensions":[{"name":"supplier","label":"Supplier","cubeDimension":"[supplier].[H1].[name]"}]}}`
   - (b) The game writes `SC_Data.SupplyShipment.status` (`Delivered`) and `actualTimeOfArrival` of the trucks it lands. The new registry entry with `scope` changes `Signature()`, so `ActivateSeason` resets to the old snapshot and retakes it.
   - (c) The fingerprint gains `supplierOnTime: {<name>: {value, onTime, delivered}}`, and `tables["SC_Data.SupplyShipment"].rows` counts the trucks in transit.
   - (d) The snapshot keeps an absent listed column as `null`.
2. *Privileges:* `ENGINEGRANTS` gains `SELECT (uid, status)` and `UPDATE (status, actualTimeOfArrival)` on `SC_Data.SupplyShipment`. `OcuRushPlayer` is unchanged. The gateway's route list allows a query on `kpi/values` (letters, digits, `-`, `_` only). If the route test meets SQLCODE -99 on a further column, the implement stage adds only that column privilege and records it here.
3. *Public text:* the KPI label and description above (judges see them in the product's KPI list; the description has 111 characters).
4. *Spine (Rule 20, for the lead to write):*
   - The Conventions "World step" row: replace "the step writes only `SC_Data.ProductInventory`" and "shipment rows are not written (a story that writes them pages `ListRecords` first, DW-53)" with: "each landed shipment is written `Delivered` with `actualTimeOfArrival` = its ETA, or on day 1 for a truck overdue at day 0 the first covered date at the ETA's time, through the (e) method `OcuRush.Product.World.LandShipment`; the reset registry scopes the shipment table to the rows in transit at day 0".
   - Add to "Product defects": `%NOT` in a KPI condition answers 500; for in-transit shipments the cube's arrival categories use the real clock, so the task-1 KPI counts delivered shipments only.
5. *Timing (a stated target):* a reset after a full fixture game adds a 40 ms scoped read plus about 4.3 ms per landed truck (103), so about 0.5 s on top of the committed 0.52 s: about 1.0 s, at or just over AD-17's 1 s target and inside the gate's 2 s (inference from the measured parts). The content gate's reset maximum is recorded. Over 2 s fails the gate, and the story stops `blocked`.

**Governing ADs (Rule 6):**
- AD-1: (e) `LandShipment`, REST KPI make and read, REST restore.
- AD-4: the KPI is made by `ActivateSeason`; day 0 equals the kit (DW-2).
- AD-5: registry, fingerprint, restore.
- AD-13: engine-role grants only.
- AD-14: the task-1 KPI over the supply shipment cube.
- AD-15: no new installer step.
- AD-17: reset timing above.
- AD-19: arrivals from ETA and game dates; delivered-only base.
- AD-7: content gate.
- Conventions: Concurrency (writes in phase 1 under the lock, sync in phase 2 outside it), Output, Product defects (zero denominator), Ids, Dates.

No AC contradicts an AD, and no NFR is unmeasurable (Rule 5).

**Integration (Rules 1-2):** introduces `OcuRush.Engine.Suppliers`.
- Integration AC: `Snapshot.Fingerprint` reads it, and the reset tests observe its figures (AC 5).
- **Consumed-by:**
  - 3.1b: which trucks slip, by each supplier's share against the season's threshold;
  - 3.1c: the scene's slots quote the share;
  - 3.4b: the board and result;
  - 7.1: the dashboard's supplier on-time figure.
- **Consumes:** `Issues.EnsureKpiDefinition`, `Dataset.ListRecords`/`PatchRecord`, `Cubes.SynchProductCubes`, `Engine.Advance` phase 2.

**Extend, don't copy (Rule 2):**
- `KpiValue` → `KpiValues`; `ForKind` → `ForTask`.
- `SetLotQuantity` is the shape of `LandShipment`.
- `Landings` and the arrivals share `InWindow`.
- `RestoreTable`, `Kept` and `Differs` gain the scope and null cases.
- `SeasonActivation.Reference` is the shape of `OnTimeReference`.

**Ledger (Rule 17):** DW-2 is addressed (AC 2 for the on-time share; AC 5 for the fingerprint's task-1 KPI). Its lot-rule part belongs to 3.2.

**Size:** 12 source files (one new), 10 new tests, about 8 updated tests and one doc. No split: the KPI cannot move (Story AC 2) without the shipment writes, and the reset cannot hold the fingerprint (U-18) without their restore. These are one goal, inside one pass of a size like 3.0c's.

### Lead rulings (U-47, veto window; decided 2026-12-05)

- **Accepted as planned:** the stored KPI definition, the shipment writes through (e) `LandShipment`, the scoped registry entry and its REST restore, the fingerprint's `supplierOnTime`, the snapshot's null for an absent column, the engine-role column grants, the `kpi/values` query string, and the KPI's label and description, all exactly as written above. The lead writes the two spine edits (World step convention; Product defects) with this ruling.
- **Binding condition (NFR1, a product target):** the reset stays at most 1 s on a warm instance after the fixture game. The estimate above is about 1.0 s. Measure it (the content gate's reset maximum, and a reset test after landing every fixture truck). If it exceeds 1 s, bring it under by running the scoped restore's `PATCH` calls in parallel (`%SYSTEM.WorkMgr`, a small bounded worker count, each worker through `Dataset.PatchRecord`, the reset still failing closed on any error) or another means that keeps AD-1 and AD-5. Never SQL in the restore, and never a raised target. If it cannot be brought under 1 s, stop with `blocked` and the measured figures; the owner decides.
- Record the measured reset time in `## Verification`.

## Verification

Run from `/Users/jbrandt/git/contests/contest-50/OcuRush`:
- Each command runs in the foreground with `timeout: 600000`, one class or batch per call, and is sized under 150 s. Never `Monitor`.
- At most two `ocr-*` projects at once; state-changing work runs only on `ocr-3-1-*` stacks this run starts and removes. The dev slot `c50-rush-a` (profile `ocurush-slot-a`) is read-only.
- 🔒 Never print a credential, an engine-log row's text, a capture's text, a failed assertion's text, or a query result that could hold the service password. Print counts, booleans, codes or `Gateway.SecretIn` results. When a test or probe fails, send its output to a file under `/private/tmp/claude-501/s/409686680537/scratchpad/plan-3-1/`, and print only names, line numbers and codes.
- Shared surfaces:
  - the fingerprint's shape (`Unclean`, every whole-JSON compare with `Starting()`);
  - the registry's table count and `Signature`;
  - the members of `Product.World` and `Product.Issues` (`World` l.576-577, `ProductMemberMap`);
  - `ROUTES` (`Gateway` l.265);
  - the shipments' in-transit count;
  - `ENGINEGRANTS`;
  - `KpiDefinitions` (the new `business` array);
  - `playthrough.json` `rows`;
  - the unit gate's batch list (`SupplierOnTime`).
- Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (loop) `bash ci/stack.sh up 3-1 dev` -- expected: `project=ocr-3-1-dev`. After each class change: `docker compose -f docker-compose.yml -p ocr-3-1-dev cp <file> iris:/opt/ocurush/<same path>`, then `Do $SYSTEM.OBJ.Load("<path>","ck")` in `iris session IRIS -U SC`. Rerun `Installer.ActivateSeason("fixture-3day")` once after the registry, definitions or grants change (and `Security.EnsureEngineAccess` if it does not reapply the grants) -- expected: compiled; activation OK.
- (loop) One class per call: `SupplierOnTime`, `SeasonActivation`, `Reset`, `World`, `WorldRule`, `KpiRead`, `ResetRegistry`, `ProductMemberMap`, `Gateway`, `Issues`, `Boundary`, `Clock`. Use `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:OcuRush.Test.<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-3-1-dev exec -T iris iris session IRIS -U SC > <scratchpad file> 2>&1`, then `grep -cE 'passed|failed'` and `grep -E '^ {4,6}(OcuRush|Test).*failed'` on the file -- expected: no failed method.
- (once) The unit gate on a fresh `ocr-3-1-f1`, one call per batch, `OCR_UNIT_STACK=ocr-3-1-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh > <scratchpad file> 2>&1`, with only the exit code and counts printed. Batches:
  - `Advance AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild`
  - `CustomCubes CustomObjects Gateway`
  - `Generator Installer Issues Kit ProductMemberMap`
  - `Production Reset ResetRegistry SeasonActivation ServiceUser`
  - `Routes`
  - `Scene WebApps World WorldLock WorldPlan WorldRule`
  - `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule EngineLog`
  - each alone: `Choice`, `ChoiceApplied`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`, `ChoiceAgain`;
  - `PlayThrough PlayThroughFault`;
  - each alone: `PlayThroughRun`, `SceneFinal`, `ChoiceStale`, `AdvanceRepair`, `SupplierOnTime`.

  A class that `ci/unit-test.sh` lists and no batch names runs alone. Then `bash ci/stack.sh down ocr-3-1-f1` -- expected: every batch passes; 434 declared.
- (once) Content gate on a fresh `ocr-3-1-cg`: `OCR_CONTENT_GATE_TIMEOUT=140 bash ci/content-gate.sh ocr-3-1-cg fixture-3day > <scratchpad file> 2>&1`, then `bash ci/gate.sh content`, then `bash ci/stack.sh down ocr-3-1-cg`.
  - Expected: `PASS fixture-3day` and `PASS content`.
  - `playthrough.json` gains `rows.SupplyShipment`. Commit it with its new timings, and record its `reset` maximum here.
  - If the only change is timing maxima, restore it byte for byte with `git checkout --`.
- (once) Hermeticity on `ocr-3-1-f1` before removal: `SupplierOnTime` and the new methods of `Reset` and `World` run in reverse method order from a renamed scratchpad copy, then the repo file is loaded again -- expected: pass; `Unclean()` "".
- (once) `bash ci/gate.sh shell` with no `ocr-*` project up -- expected: `PASS shell`.
- (once) Mutations (Rule 19). Apply each from a scratchpad copy on `ocr-3-1-dev`, observe red, load the repo file again, and confirm `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC 1: `EnsureKpis` skips `business` → `SupplierOnTime:TestTheKpiIsDefined…` red.
  - AC 2: the condition is `OnTime` only → `SeasonActivation:TestDayZeroOnTimeShares…` red.
  - AC 3: `Apply` skips `LandShipment` → `SupplierOnTime:TestTheSharesMove…` red. `arrivedAt` = the game date for all → `WorldRule:TestATruckArrives…` red.
  - AC 4: the `UPDATE` grant removed → `SupplierOnTime:TestAnAdvanceByThePlayer…` red.
  - AC 5: `RestoreTable` errors (as before) on a scoped snapshot uid → `Reset:TestAResetPutsTheLandedTrucksBack` red. `Kept` without null → the same test red. `Fingerprint` without `supplierOnTime` → `Reset:TestTheFingerprintHolds…` red.
  - AC 6: `LandShipment` without its status check → `World:TestLandingATruckNotInTransit…` red.
  - AC 7: a `$Horolog` read in `World.Build` → `Clock` red.

**Manual checks:**
- `git diff` touches no spine, `epics.md` or `ci/` script. The KPI text is US English and claims only what the KPI computes.
- At the end, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-3-1-*`.

### Results (implement and review passes, 2026-12-05)

- **Reset time (binding condition, NFR1):** the content gate's play-through `reset` maximum is 0.956 s (3 samples, committed in `content/fixture-3day/playthrough.json`, target 1, limit 2); the unit test after landing 103 trucks measured 0.905 to 0.924 s on four runs. Both are at most 1 s, so no parallel `PATCH` was added. The margin is about 45 ms on the gate figure.
- **Unit gate** on a fresh `ocr-3-1-f1`, every batch green, 436 declared and run (424 + 10 + 2 review tests): the second batch of `Scene WebApps World WorldLock WorldPlan WorldRule` first failed `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` (the test's `Privileges` list lacked the four new column privileges of the shipment table); the list was updated and `WebApps` passed. `Boundary` and `Clock` passed.
- **Content gate** on a fresh `ocr-3-1-cg`: `PASS fixture-3day`, `PASS content`. `playthrough.json` changed for a real reason (`rows.SupplyShipment` is 7, the in-transit trucks at the game's end) and also carries new timing maxima; both are kept. **Shell suites:** `PASS shell`, with no `ocr-*` project up.
- **Hermeticity:** `SupplierOnTime`, the new `Reset` methods and the new `World` methods ran one method per call in reverse order on `ocr-3-1-f1`: all passed, `Unclean()` "".
- **Shared surfaces updated:** the `ResetRegistry` count, `ProductMemberMap`, `Gateway` route sample, `World` own names and counts, and the `WebApps` privilege list.
- Mutations (each applied to a copy loaded on `ocr-3-1-f1`, the repo file loaded again after, the working tree untouched by construction):
  - mutation: `EnsureKpis` skips `business` -> `SupplierOnTime:TestTheKpiIsDefinedAndAnswersEverySupplier` red (the test drifts the stored definition first, so the installer step is what puts it back).
  - mutation: the KPI condition holds `OnTime` only -> `SeasonActivation:TestDayZeroOnTimeSharesEqualTheKit` red.
  - mutation: `Apply` skips the `LandShipment` loop -> `SupplierOnTime:TestTheSharesMoveAsTrucksLandOverTheFixture` red.
  - mutation: `arrivedAt` is the game date for every truck -> `WorldRule:TestATruckArrivesOnItsEtaOrOnTheFirstDayItCanLand` red.
  - mutation: the `UPDATE (status, actualTimeOfArrival)` privilege revoked -> `SupplierOnTime:TestAnAdvanceByThePlayerLandsTheTrucks` red.
  - mutation: `RestoreTable` errors on a scoped snapshot uid again -> `Reset:TestAResetPutsTheLandedTrucksBack` red.
  - mutation: `Kept` without the null (snapshot retaken) -> `Reset:TestAResetPutsTheLandedTrucksBack` red.
  - mutation: `Fingerprint` without `supplierOnTime` -> `Reset:TestTheFingerprintHoldsTheOnTimeOfEachSupplier` red.
  - mutation: `LandShipment` without its status check -> `World:TestLandingATruckNotInTransitWritesNothing` red.
  - mutation: a `$Horolog` read in `World.Build` -> `Clock:TestNoClassReadsTheClockOutsideTheAllowedUses` red.
  - mutation: `RestoreTable` without its `If 'tHeld Continue` -> `Reset:TestAnOlderSnapshotWithoutTheShipmentRowsIsSkipped` red (applied by the review patch pass).
- At the end no `ocr-3-1-*` container, volume, network or image remains.

## Auto Run Result

Status: done
Blocking condition: none

**Summary:** Task 1's supplier on-time KPI. `ActivateSeason` makes `OcuRushSupplierOnTime` (a percentage over `SupplyShipmentCube`, by supplier, delivered shipments only, on time = at most 8 hours after the requested time). The world step marks each landed truck `Delivered` with its arrival time through the (e) method `Product.World.LandShipment`. The reset registry scopes the shipment table to the 110 trucks in transit at day 0, and the scoped restore patches landed trucks back through the data API. The fingerprint gains `supplierOnTime`. Day-0 shares equal the kit exactly (247/276, 186/292, 240/259, 287/304, 159/267, 262/269).

**Files changed:**
- `src/OcuRush/Product/Gateway.cls`, `Product/Issues.cls`: `kpi/values` query route and `KpiValues`.
- `src/OcuRush/Install/KpiDefinitions.cls`, `Install/Installer.cls`: the `business` list, `ForTask`, `EnsureKpis`.
- `src/OcuRush/Engine/Suppliers.cls` (new): `OnTime`.
- `src/OcuRush/Product/World.cls`, `Engine/World.cls`, `Product/Security.cls`: `LandShipment`, `arrivals`, `Apply`, engine-role column grants.
- `src/OcuRush/Engine/ResetRegistry.cls`, `Snapshot.cls`, `Reset.cls`: scope, null column, fingerprint key, scoped restore.
- Tests: new `SupplierOnTime`; changed `SeasonActivation`, `Reset`, `World`, `WorldRule`, `KpiRead`, `ResetRegistry`, `ProductMemberMap`, `Gateway`, `WebApps`.
- `docs/handoff/platform-facts.md`, `content/fixture-3day/playthrough.json`.

**Review:** 30 findings (high 0, medium 5, low 23, false 2). Patched: the shares test now fails on a refused day, `TestTheKpiIsDefined...` guards a failed read and pins that the installer step restores a drifted definition, the day-0 test starts from a reset, and two new `Reset` tests cover the older-snapshot and the scoped-PATCH-error matrix rows. Nothing deferred. Every rejected finding and its reason is in the Review Triage Log.

**Follow-up review recommended:** true (five medium entries patched on this first pass, all in tests). The unverified risk is the reset's 1 s margin: the gate figure is 0.956 s against the 1 s target, and `Reset:TestAResetPutsTheLandedTrucksBack` asserts at most 1 s, so a slower host could turn it red; the `%SYSTEM.WorkMgr` parallel `PATCH` fallback of the lead's ruling is the remedy and was not needed here.

**Residual risks:** the reset margin above; the declared test count is 436, not the 434 the Tasks list states (the two review tests); `Suppliers.OnTime`'s error guards have no seam test.
