---
title: "Story 2.4b: The day's world step"
type: 'feature'
created: '2026-12-03'
status: 'draft'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** Nothing moves the warehouse from one game day to the next. No artifact says what a day does to the product's tables (DW-1), or what the first advance does with the weekend between day 0 (Friday, December 11) and day 1 (Monday, December 14) (DW-9). Story 2.4c's advance needs this world step for its phase 1.

**Approach:** Record the world-step rule and the calendar rule (Design Notes, "The rule"; the lead writes it into the spine as a Conventions row). Then build `OcuRush.Engine.World.Step(day)`. The caller holds the world lock. The step reads the product in-process through a new gateway concern class, `OcuRush.Product.World`, whose methods are all letter (e). It lands the trucks due in the day's covered dates as new `ProductInventory` lots, and then packs the day's need from the oldest good stock first. It writes only `SC_Data.ProductInventory`, which the reset registry already lists, so a reset restores the starting fingerprint.

## Boundaries & Constraints

**Always:**
- **Calendar (DW-9).** Game day `d` covers every calendar date after day `d-1`'s date, up to and including day `d`'s date. For `d = 1` the start is day 0's `dayZero`. The dates come from `Season.Active.Copy` (`dayZero`, `days[d-1].date`). The step never reads the clock (AD-19).
- **Arrivals (DW-1).**
  - A supply shipment whose `status` is `Shipped` (any case) lands on game day `d` when the date of its `estimatedTimeOfArrival` is on or before day `d`'s date and after day `d-1`'s date. For `d = 1` there is no lower bound, so a truck still in transit at day 0 whose date has passed lands on day 1.
  - A day's landed lines of one part (`productId`) at one location (the shipment's `destinationLocationId`) become one new lot. It is inserted into `SC_Data.ProductInventory` with:
    - `uid` `OCR-<run>-D<d>-lot-<n>`, where `n` counts from 1 in (part, location) order;
    - `productId` and `siteLocationId`;
    - `quantity`, the sum of the lines' `quantityShipped`;
    - `storageDate`, the game date;
    - `expirationDate`, the game date plus the part's shelf life. The shelf life is the whole days from `dayZero` to the date of the latest `expirationDate` among the part's lots whose uid does not start `OCR-`.
  - A part that lands but has no such lot is an error that names it, and nothing is written.
  - Shipment rows are not written.
- **Packing (DW-1).**
  - The need of a part at a location is the sum, over each covered date and each `SC_Data.DemandPlan` row at that location active on that date (`startDate`'s date ≤ date < that date + `timeFrameDays`), of `quantity / timeFrameDays` (the product's `DailyDemand`) times the BOM `quantity` of the part in that row's basket. Only BOM lines with `isAlternate` 0 count. The sum is rounded half up once per part, location and day.
  - Packing runs after the day's arrivals.
  - It takes from good lots of that part at that location, earliest `expirationDate` first, then lowest uid, by lowering `quantity`. A good lot has a quantity above 0 and an expiry date after the game date plus 21 days.
  - What good stock cannot cover is the part's shortfall. The step reports it in its summary and writes it nowhere.
  - Expired and short-dated lots are never packed or written. Expiry is a read against the game date.
- **One rule for good lots.** `OcuRush.Engine.Lots.Good(lots, item, asOf, minDays = ..#MINDAYS, location = "")` returns the good lots in packing order. `MINDAYS` is 21, AD-14's default. Packing uses this function, and so will 2.4c's detector and 3.2's API.
- **Lock and transaction.**
  - `Step(day, Output summary)` returns an error, and writes nothing, unless this process holds `^OcuRush.Lock("world")`. It checks `$Get(^$LOCK("^OcuRush.Lock(""world"")","OWNER")) = $Job` (measured). It also returns an error when `day` is not 1 to the season's day count.
  - The step never takes or releases the lock (DW-59 stays closed).
  - It runs its writes inside its own `TSTART`/`TCOMMIT`, nested within the caller's (measured). On any error it runs `TROLLBACK 1` and returns the error.
  - It makes no REST call and no production or cube call.
- **AD-1 (e).**
  - Every SQL call is a method of `OcuRush.Product.World` (extends `Gateway`) whose doc comment names "Exception (e)" and declares what it touches:
    - `Inserts SC_Data.ProductInventory` (`InsertLot`);
    - `Writes SC_Data.ProductInventory: quantity` (`SetLotQuantity`);
    - for the reads (`Lots`, `InTransitLines`, `DemandPlan`, `BillOfMaterials`), a new `Reads SC_Data.<Table>[, SC_Data.<Table>]` line.
  - `ResetRegistry.CheckMethod` accepts a `Reads` line as a declaration and does not check it against the registry.
  - Writes check `SQLCODE` and the affected row count. Inserts omit `recordCreatedTime` and `lastUpdatedTime`.
  - In SQL, a timestamp is compared with `'YYYY-MM-DD HH:MM:SS'` text. Never compare `CAST(… AS DATE)` with an ISO text literal (measured wrong).
- `summary`, a dynamic object, holds:
  - `day`, `date`, and `covers` (the covered ISO dates);
  - `landed`: one `{uid, productId, siteLocationId, quantity, expirationDate}` per new lot;
  - `packing`: one `{productId, siteLocationId, need, packed, shortfall, takes: [{uid, before, after}]}` per part and location with a need above 0.
- The step draws no random number. The same season, kit and day give the same writes, and only the run differs between games.
- The registry is unchanged: `ProductInventory` already lists `quantity`, and inserted `OCR-` rows are deleted by reset.

**Never:**
- No advance, no `Store.Game` change, no `RushEvent`, no `Store.Scene`, no route, no cube sync. Those are 2.4c and 2.4d.
- No write to `SupplyShipment`, `SalesOrder`, `SalesShipment` or any table besides `ProductInventory`. Those tables hold 1,777 to 7,161 rows, past reset's 1000-row `ListRecords` page (DW-53).
- No content-schema change and no new season field. No `Store` class.
- No REST call, `Ens` call or cube call under the lock. No lock taken in `Engine.World`.
- No change to `irislib/`, `irissys/`, `_bmad/`, `.claude/`, `CLAUDE.md`, the spine or `epics.md`. The lead makes the suggested edits in Design Notes.
- Destructive work runs only on throwaway `ocr-2-4b-*` stacks, never on the dev slot.

## I/O & Edge-Case Matrix

The reference figures were measured from the kit's rows on `ocr-2-4b-measure`, applying this rule in a scratch simulation.

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Day 1, weekend and overdue trucks (DW-9) | New game at day 0, the lock held, `Step(1)` | `covers` holds `2026-12-12`, `2026-12-13` and `2026-12-14`. The data API lists 16 new `OCR-<run>-D1-lot-<n>` lots (one per part) holding 38,804 units: 27,517 due before Dec 12, 4,659 on Dec 12, 4,125 on Dec 13 and 2,503 on Dec 14. The PART003 lot expires `2027-01-22` (shelf life 39 days) and the PART008 lot `2027-02-01` (49 days) | No error expected |
| Day 1 packing | Same | The need totals 3,873, packed in full (for example PART008 1,046 and PART003 519). PART003 takes 519 from its lot expiring 2027-01-11, and its lots expiring Dec 14 to Jan 4 are unchanged. PART008 empties its five good kit lots (380 units) and then takes 666 of the day-1 lot (1,528 → 862). Total units afterwards: 157,714 | — |
| Days 2 and 3 | `Step(2)`, then `Step(3)`, after `Step(1)` | Day 2 covers only `2026-12-15`: 10 lots, 3,880 units, need 1,391. Day 3 covers only `2026-12-16`: 8 lots, 2,770 units, need 1,093. Totals afterwards: 160,203 and then 161,880 | — |
| Same days twice | Steps 1 to 3; `NewGame`; steps 1 to 3 | The lot rows and the summaries are equal once `OCR-<run>-` is normalized in every uid | — |
| Reset after three days | Steps 1 to 3, then `Reset` | The fingerprint equals `Starting()` within 1 s (estimated 0.4 s: 34 deletes and 30 patches; measured 0.29 s for 16 and 25) | Status stays `resetting` on error |
| No lock | `Step(1)` without the lock | Error "the world step runs only under the world lock"; nothing written | Status returned |
| Day outside the season | `Step(0)`, `Step(4)` | Error naming the day; nothing written | Status returned |
| A write fails part-way | The gateway double fails the first `SetLotQuantity` | Error returned; the lots are as before (120 rows, 122,783 units); `$TLEVEL` is unchanged | `TROLLBACK 1` |
| Shortfall (pure function) | Good stock 50, need 80 | Takes all 50 in expiry order and reports shortfall 30; expired, short-dated and zero lots untouched | — |

</intent-contract>

## Code Map

- **New** `src/OcuRush/Product/World.cls`: extends `OcuRush.Product.Gateway` (2.0's concern-class pattern). Every method's doc comment names "Exception (e)" and its declaration line.
  - Reads:
    - `Lots(Output lots As %DynamicArray) As %Status`: every `ProductInventory` row, as `{uid, productId, siteLocationId, quantity, expirationDate}`. The expiry is the logical `YYYY-MM-DD HH:MM:SS` text.
    - `InTransitLines(Output lines) As %Status`: the lines of shipments whose `status` is `Shipped`, as `{shipment, arrival, location, line, lineNumber, productId, quantity}`. Measured: 110 shipments and 184 lines. Shipment uid = line's `supplyShipmentId`.
    - `DemandPlan(Output rows) As %Status`: `{uid, productId, locationId, startDate, timeFrameDays, quantity}`, 39 rows.
    - `BillOfMaterials(Output lines) As %Status`: lines with `isAlternate` 0, as `{productId, itemId, quantity}`. Measured: 39 lines, all with `isAlternate` 0 and no effective dates.
  - Writes:
    - `InsertLot(uid, productId, siteLocationId, quantity, expirationDate, storageDate) As %Status`;
    - `SetLotQuantity(uid, quantity) As %Status`, which errors unless one row changed.
  - The reads take no filter: the engine filters, so the rule lives in the engine.
- **New** `src/OcuRush/Engine/Lots.cls`:
  - `Parameter MINDAYS = 21`;
  - `Good(lots, item, asOf, minDays, location)`: a pure function over a `Lots` array. A lot is good when its `quantity` is above 0 and the date of its `expirationDate` is after `asOf` + `minDays`. Good lots are ordered by `expirationDate` text, then uid.
- **New** `src/OcuRush/Engine/World.cls`, with `Parameter GATEWAY = "OcuRush.Product.World"`, called through `$ClassMethod(..#GATEWAY, …)` (the `Cubes.SYNCHTASK` double pattern):
  - `Step(day, Output summary) As %Status`;
  - pure helpers that tests call:
    - `Need(demand, bom, after, through) As %DynamicObject`, keyed `<part>|<location>`. Sum integer numerators per `timeFrameDays`, so that a half is exact;
    - `Draw(lots, item, location, need, asOf, Output takes) As %Integer` (the shortfall), using `Lots.Good`;
    - `Landings(lines, after, through) As %DynamicObject`.
  - Run from `Reset.Run()`, dates from `Season.Active.Copy`.
- `src/OcuRush/Engine/ResetRegistry.cls`:
  - `CheckMethod` (line ~79) accepts `Reads SC_Data\.\w+(, SC_Data\.\w+)*` as a declaration;
  - the class doc lists the third form.
- Tests:
  - **New** `src/OcuRush/Test/World.cls` (extends `GameCase`; takes the lock itself; test classes are outside `Test.Reset`'s lock scan).
  - **New** `src/OcuRush/Test/WorldRule.cls` (extends `%UnitTest.TestCase`, needs no instance).
  - **New** doubles, which have no tests:
    - `src/OcuRush/Test/WorldGatewayDouble.cls` extends `Product.World`, with `SetLotQuantity` returning an error;
    - `src/OcuRush/Test/WorldStepDouble.cls` extends `Engine.World`, with `GATEWAY` naming the double.
  - Changed:
    - `src/OcuRush/Test/WorldWriteDouble.cls`: new sample `RegisteredRead` (`Reads SC_Data.SupplyShipment, SC_Data.SupplyShipmentLine`);
    - `src/OcuRush/Test/ResetRegistry.cls`: `TestAnUnregisteredWriteIsAFault` expects 7 checked and 5 faults, and that `RegisteredRead` is not a fault;
    - `src/OcuRush/Test/ProductMemberMap.cls`: entry `World|M|BillOfMaterials,DemandPlan,InTransitLines,InsertLot,Lots,SetLotQuantity`, the method total 53 → 59, `World` in the superclass test, and the doc updated.
- `docs/handoff/platform-facts.md`, section "The data": add the measured facts from Design Notes. Cite classes by name only.
- Read-only context:
  - `Engine.Reset` (`Run`, `RestoreTables`, `#LOCKSECONDS`);
  - `Engine.Snapshot` (`Fingerprint`, `Starting`);
  - `Test.GameCase` (`Timed`, setup and teardown);
  - `Test.Reset:TestNoCallToTheProductRunsUnderTheWorldLock` (scans only classes that take the lock; `Engine.World` takes none);
  - `Test.Boundary` (`Letters`, the real-tree scan);
  - `Cubes` (the `SYNCHTASK` parameter pattern);
  - `Dataset.ListRecords`.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Product/World.cls`: the six (e) methods, as in the Code Map. The gateway concern for AD-1 (e).
- `src/OcuRush/Engine/ResetRegistry.cls`: the `Reads` declaration form. Reads under the lock are in-process (Design Notes, AD-1 reading).
- `src/OcuRush/Engine/Lots.cls`: `Good`, the one good-lot rule (AD-14).
- `src/OcuRush/Engine/World.cls`: `Step` and its pure helpers, as in Boundaries. DW-1 and DW-9.
- `src/OcuRush/Test/WorldRule.cls`: no instance needed.
  - `TestGoodLotsComeInExpiryOrder`: excludes expired, zero and short-dated lots. Expiry on `asOf+21` is out and on `asOf+22` is in. Equal expiry falls back to lowest uid. `location` filters.
  - `TestPackingReportsTheShortfall`: the matrix's shortfall row.
  - `TestNeedCoversEveryDateAndRoundsHalfUp`: a three-date window; a row that starts inside the window and one that ends inside it; non-alternate lines only; quantity 1 over 2 days for one date gives 1 (half up).
- `src/OcuRush/Test/World.cls`: the matrix rows on the real product. Lots are read through `Dataset.ListRecords("productinventories")`, the documented data API.
  - `TestDayOneLandsEveryTruckDueByMonday` (DW-9): the day-1 rows, plus days 2 and 3 covering only their date.
  - `TestPackingTakesTheOldestGoodStockFirst` (DW-1): the packing rows, plus the invariant that no lot with an expiry date on or before game date + 21 changes.
  - `TestTheSameDaysGiveTheSameWrites`.
  - `TestAResetAfterThreeDaysGivesTheStartingFingerprint`: through `Timed`, ≤ 1 s.
  - `TestTheStepRunsOnlyUnderTheLockForASeasonDay`.
  - Each test that takes the world lock releases it on every path, a failed assertion included, before its teardown resets.
  - `TestAFailedWriteLeavesNothing`: `WorldStepDouble`.
  - `TestTheWorldStepCallsNoRest`, from the class dictionary:
    - every method of `Product.World` names (e) and its code holds no `Rest(`;
    - `Engine.World` names no `OcuRush.Product` class except through `GATEWAY`, and holds no `Lock`, `##class(OcuRush.Product.Cubes)` or `Rest(`.
- `src/OcuRush/Test/WorldWriteDouble.cls`, `src/OcuRush/Test/ResetRegistry.cls`, `src/OcuRush/Test/ProductMemberMap.cls`: as in the Code Map.
- `src/OcuRush/Test/WorldGatewayDouble.cls`, `src/OcuRush/Test/WorldStepDouble.cls`: the rollback doubles.
- `docs/handoff/platform-facts.md`: the measured facts.

**Acceptance Criteria:**
- AC 1 (DW-9): Given a new game on the fixture at day 0 and the world lock held, when `Engine.World.Step(1)` runs, then the product's data API lists one new `OCR-<run>-D1-lot-<n>` lot per part, holding every in-transit truck dated on or before Monday, December 14. That includes Saturday's, Sunday's and those overdue at day 0: 38,804 units. Each lot's expiry is the landing date plus the part's kit shelf life. Days 2 and 3 land only their own date's trucks (`TestDayOneLandsEveryTruckDueByMonday`).
- AC 2 (DW-1): Given the same game, when the step packs, then each part's need (daily demand times BOM quantity over the covered dates, rounded half up) is taken from its good lots, earliest expiry first. No expired or short-dated lot changes, and a shortfall is reported, not written (`TestPackingTakesTheOldestGoodStockFirst`, `Test.WorldRule`).
- AC 3: Given two games, when steps 1 to 3 run in each, then the product holds the same lot rows apart from the run in their uids, and the summaries are equal (`TestTheSameDaysGiveTheSameWrites`).
- AC 4 (Integration: `Engine.Reset` consumes the step's rows): Given three days stepped, when `Engine.Reset.Reset()` runs, then the fingerprint equals the starting fingerprint within 1 s (`TestAResetAfterThreeDaysGivesTheStartingFingerprint`).
- AC 5 (AD-1 (e)): Given the tree, when `Test.ResetRegistry`, `Test.Boundary` and `TestTheWorldStepCallsNoRest` run, then every `Product.World` method names (e) with a declaration the registry accepts, every write's table and column is registered, and the step makes no REST call.
- AC 6: Given no world lock, or a day outside the season, or a write that fails part-way, when `Step` runs, then it returns an error and the product's lots are as before (`TestTheStepRunsOnlyUnderTheLockForASeasonDay`, `TestAFailedWriteLeavesNothing`).
- AC 7: Given the tree, when the gate suites `shell`, `unit` and `install` run, then each prints `PASS`, the unit total equals the declared count, and `Boundary`, `Clock` and `ContentReaders` report no finding.

## Spec Change Log

- 2026-12-04: lead spec gate: AD-1 reading not accepted (U7 comply); re-plan with REST reads before the lock and read-modify-write only inside (e) methods. Status reset to draft.

## Review Triage Log

## Design Notes

**Governing ADs:**
- AD-1 (e): one typed method per write, declared and checked against the registry. Reads under the lock are in-process (reading below).
- AD-2: the step is phase 1's world writes. It runs under the lock and in a transaction.
- AD-4: dates come from content, and day 0 is the supplied data. No class holds a date or a season fact; the shelf life comes from the starting rows.
- AD-5: `OCR-<run>-` uids, the registry, and a reset to the fingerprint.
- AD-14: one good-lot function, the task-2 rule, `minDays` 21.
- AD-17: reset ≤ 1 s, which is why there is one lot per part and day.
- AD-19: no clock read and no randomness.
- Conventions: Concurrency (no REST under the lock), "Season load and kit check" (kit rows versus `OCR-` and prefix rows), Dates, Product defects (SQL inserts).

**Measured while planning** (throwaway `ocr-2-4b-measure`, 2026-12-04 UTC, removed; the dev slot was not used):
- **Kit, `ProductInventory`.**
  - 120 lots, all at `LOC-WARE-001`. Only `uid`, `productId`, `siteLocationId`, `quantity`, `quantityUom` and `expirationDate` are filled. There is no lot number and no storage date.
  - The product records carry no shelf life (`SC_Data.Product.shelfLife` is empty).
  - The day-0 figures were confirmed by SQL: 8 expired lots hold 5,091 units, and 54 lots with 64,569 units expire on or before Jan 1.
- **Kit, shipments.**
  - 1,777 shipments: 1,667 `Delivered`, the last of them on Dec 11, and 110 `Shipped`.
  - The `Shipped` ones are dated Dec 4 to Dec 19 at 09:00. All are bound for `LOC-WARE-001`, and none has a null `estimatedTimeOfArrival`. They hold 184 lines, at most 3 per shipment.
  - `committedTimeOfArrival` and `requestedTimeOfArrival` are filled too; `predictedTimeOfArrival` and `updatedEta` are empty.
- **Kit, demand.**
  - 39 demand-plan rows for the 8 baskets at the warehouse, with `timeFrameDays` 7, 30 or 90.
  - `DailyDemand` is `quantity / timeFrameDays`, written as a repeating decimal: 3 rows have `DailyDemand * timeFrameDays <> quantity`.
  - Sales orders: 400 `Open`. In Dec 11 to 14 there are 1 to 7 baskets a day, far below the plan.
  - The kit's late orders at day 0 (`Open` or `PartialShip`, requested to ship before Dec 11): 107.
- **SQL.**
  - An in-process insert into `SC_Data.ProductInventory` (no `recordCreatedTime`/`lastUpdatedTime`) gives SQLCODE 0. The product sets both times, and the class's `DSTIME` journal records the change, so a cube sync sees it.
  - 40 inserts took 16 ms, and 30 updates 41 ms.
  - `CAST(ts AS DATE) <= '2026-12-14'` matched all 110 shipments, which is wrong. Comparing `ts < '2026-12-15 00:00:00'` is right.
  - Status values are stored in mixed case (`Shipped`, `Open`) and compare without regard to case.
- **Reset cost.** An empty reset took 0.12 s, a reset after 30 quantity patches 0.40 s, and one after 16 game lots and 25 patches 0.29 s. One lot per shipment line would make 172 lots over the fixture and break AD-17's 1 s.
- **Lock and transaction.** `^$LOCK(name,"OWNER")` returns the owning `$Job` while the process holds the lock, and "" after release. `TSTART` inside `TSTART`, then `TROLLBACK 1`, rolls back the inner level only.

**The rule (DW-1, DW-9), proposed spine text (Rule 20; the lead writes it).** This is a new Consistency Conventions row after "Concurrency":

> | World step | Measured and decided (Story 2.4b). The advance to game day *d* covers every calendar date after day *d−1*'s date (day 0's for *d* = 1) up to and including day *d*'s date. The first advance of `fixture-3day` (day 0 Friday 2026-12-11; days Monday 2026-12-14 to Wednesday 2026-12-16) and of `rush-week` covers Saturday, Sunday and Monday. In order: (1) arrivals: a supply shipment still `Shipped` lands on the first game day whose date is on or after the date of its `estimatedTimeOfArrival` (one overdue at day 0 lands on day 1), and a day's landed lines of a part at a location become one `ProductInventory` lot `OCR-<run>-D<d>-lot-<n>` stored on the game date, expiring after the part's shelf life: the days from day 0 to the part's latest kit expiry; shipment rows are not written (a story that writes them pages `ListRecords` first, DW-53); (2) packing: a part's need is the sum, over the covered dates and the demand-plan rows active on them, of `DailyDemand` times the non-alternate BOM quantity, rounded half up per day, taken from good lots (`OcuRush.Engine.Lots.Good`: quantity above 0, expiry date after the game date + 21 days) earliest expiry first, then lowest uid, by lowering `quantity`; what good stock cannot cover is the day's shortfall, reported and not written; expired and short-dated lots are never packed, and expiry writes nothing; (3) orders: no sales order or shipment is written; the late sales orders at day 0 are the kit's (`Open` or `PartialShip`, requested to ship before day 0: 107); from day 1 an open or partly shipped order requested to ship on a date game day *d* covers (day 0's date counts for *d* = 1) is late when day *d* fell short of a part one of its baskets needs, and otherwise fulfilled. The step runs under the world lock inside the caller's transaction, reads in-process through `OcuRush.Product.World` (AD-1 (e), `Reads SC_Data.<Table>` declarations), writes only `SC_Data.ProductInventory` and draws no random number |

- Memlog line: `uv run --no-cache _bmad/scripts/memlog.py append --workspace <spine-dir> --type decision --text "World step (DW-1, DW-9): Conventions row; AD-1 (e) covers the world step's in-process reads under the lock, declared as Reads lines; no AD text changes"`.

**Lead rulings (2026-12-04, unattended) — RE-PLAN against these:**
- **AD-1 reading: NOT accepted as proposed** (doctrine U7 step 1, comply). Letter (e) covers the day's world WRITES; standalone in-process reads of `SC_Data` would add a new kind of in-process exception where a documented call exists, and AD-1 is cited by done stories, so the run cannot extend it. Re-plan to comply:
  1. Every input the step needs that it does not write (in-transit shipment lines, the demand plan, the bill of materials, the stock list used for planning) is read through the documented REST data API (`Dataset.ListRecords`, paged if a table holds more than one page) BEFORE the world lock is taken — or from the season's accepted copy where the content already holds it — so no REST call runs under the lock and no product read runs in-process outside (e).
  2. Under the lock, each (e) world-write method may read the rows of the table it writes, in the same method, as part of that write (read-modify-write of the same rows, e.g. re-reading a lot's quantity before decrementing it); declare that with the method's existing table-and-columns line (no separate `Reads` declaration form). If a row it re-reads no longer matches the plan, the write fails and the step rolls back.
  3. `Engine.Lots.Good` stays a pure rule over values passed in.
  Keep the rules you chose (calendar, arrivals, shelf life, packing, orders as a recorded rule, stock table only) and the figures; update the Code Map, the I/O matrix, the tasks, the verification and the 1 s reset estimate for the extra REST reads.
- **World-step and calendar rules (DW-1, DW-9), veto window, inbox U-20:** accepted as planned; the "World step" Conventions row is written into the spine by the lead after the re-plan (with any wording the re-plan changes).

**For the lead's ruling (veto window):**
- **AD-1 reading (recommended: accept, no AD text change).** Letter (e) also covers the world step's in-process reads of `SC_Data` tables, made under the lock. Each is one gateway method named "Exception (e)" with a `Reads SC_Data.<Table>` line, accepted by `CheckDeclarations` and never checked against the registry. This follows the existing reads under (a), (c) and (h) ("a read of the cube event log", "a read of the production configuration"). It is forced by the Concurrency convention: the step must read the stock it writes under the lock, where no REST call may run. The supply shipment table also has 1,777 rows, past one `ListRecords` page. Rejected alternatives:
  - reading through REST before the lock, which races an effect applied in between and needs paging;
  - putting each read inside its write method, which moves the rule into the gateway.
- **Ruled within the rule, as game design (product default 1; recorded here for the spine):**
  - the weekend folds into day 1;
  - packing follows the demand plan (the AC's "daily demand times BOM quantity"), not the 1 to 7 baskets of firm orders a day;
  - the shelf life comes from the kit;
  - late orders are tied to a packing shortfall.

  None of these changes a product-target number.

**Decided in-stage (small, reversible, inside this story):**
1. Shelf life comes from the kit's own rows, not from a new content field. The kit has no shelf life column, and no number is guessed. Measured shelf lives: 38 to 51 days, except PART001 (candy canes) at 725. So a landed lot is good stock.
2. One lot per part, location and day. Their expiry is identical, and per-line lots (172) would break AD-17's 1 s reset (measured costs above).
3. The step checks lock ownership and never takes the lock. 2.4c's advance takes it, and DW-59 (wontfix-accepted, reopen if a second class takes the lock with its own literal) is not reopened here.
4. The step uses its own nested transaction with `TROLLBACK 1` on error, so a failed step leaves nothing, also when it is called alone.
5. Gateway reads return whole small sets (≤ 184 rows) and the engine filters. The rule is testable as pure functions.
6. `storageDate` is the landing game date (a business date, per the Dates convention). `lotNumber` is left empty, like the kit's.
7. A landing part with no kit lot is an error, not a default shelf life (product default 2).
8. The shortfall is returned, not persisted. No consumer exists in Epic 2, and keeping it is the overnight-summary or board story's choice (`Consumed-by`).
9. `MINDAYS` 21 is a parameter of `Engine.Lots`, AD-14's stated default for task 2.

**Ledger (Rule 17):**
- DW-1: addressed. The rule is recorded (proposed spine row), and AC 2 with the matrix's packing rows implements arrivals and packing. Order fulfilment and late orders are recorded as rules, and no story in Epic 2 shows them (see Consumed-by).
- DW-9: addressed. The calendar rule is recorded, AC 1 and its matrix row implement it, and the fixture's dates are in the proposed row.

**Integration ACs (Rule 1):**
- AC 4: `Engine.Reset` consumes the rows the step writes, on a real instance, and returns the starting fingerprint.
- AC 1 and AC 2: `Engine.World` consumes `Product.World` on a real instance, and the product's data API shows the effect.
- No advance consumes `Step` in this story. The first is 2.4c.

**Consumed-by:**
- 2.4c: phase 1 calls `World.Step(day)` under the lock inside its transaction, and the expiry detector uses `Lots.Good` (its "first next-good-lot rule").
- 3.1: slipped trucks change the landing input (DW-8). (Inference) the KPI moving as trucks land needs shipment writes, and those need paging first (DW-53).
- 3.2: the task-2 API is `Product.World.Lots` plus `Lots.Good`.
- The story that shows late sales orders (AD-14's dashboard, Epic 7; or 3.4's board) counts them by the rule from the step's shortfall.

**Consumes:** `Gateway`, `Engine.Reset.Run`, `Season.Active.Copy`, `ResetRegistry`, `Snapshot`, `Test.GameCase`, `Dataset.ListRecords`.

**Extend, don't copy (Rule 2):**
- `Product.World` extends `Gateway`.
- `Engine.Lots.Good` is the one good-lot rule, which 2.4c and 3.2 reuse instead of copying.
- `CheckMethod` gains a form; no second checker is written.
- `Test.World` extends `GameCase`.
- The doubles follow `CubeTaskDouble`/`GatewayDouble`, and `WorldWriteDouble` gains a sample.

## Verification

All commands run from `/Users/jbrandt/git/contests/contest-50/OcuRush`, each in the foreground with `timeout: 600000`, one test class per call. At most two `ocr-*` projects exist at once. State-changing work runs only on `ocr-2-4b-dev` and the gates' own stacks, never on the dev slot `c50-rush-a`.

**Commands:**
- (loop) `bash ci/stack.sh up 2-4b dev`. Expected: `project=ocr-2-4b-dev`. After a class change, copy the file into the stack and load it with `$SYSTEM.OBJ.Load(<path>,"ck")`.
- (loop) Run one class per call: `World`, `WorldRule`, `ResetRegistry`, `Boundary`, `ProductMemberMap`, `Reset`, `Gateway`, `Clock`, `ContentReaders`, each under `OcuRush.Test`. Use `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-2-4b-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'`. Expected: each method `passed`.
- (once) `bash ci/stack.sh down ocr-2-4b-dev`. Then, each in its own call: `OCR_STORY_KEY=2-4b bash ci/gate.sh shell`, `… unit` and `… install`. Expected: `PASS` each, with the unit total equal to the declared count.
- (once) Planned mutations (Rule 19). Load each into `ocr-2-4b-dev` from a scratchpad copy, observe red, reload the repo file, confirm `git status --short` and `git diff --stat` are unchanged, and record the line as `mutation:`:
  - AC 1: the window covering only the game date → `TestDayOneLandsEveryTruckDueByMonday` red (2,503 units). One lot per line → red (lot count).
  - AC 2: `Lots.Good` ordering by latest expiry, or skipping the 21-day test → `TestPackingTakesTheOldestGoodStockFirst` and `TestGoodLotsComeInExpiryOrder` red. Rounding down → `TestNeedCoversEveryDateAndRoundsHalfUp` red.
  - AC 3: lot numbers from a global counter that survives a new game → `TestTheSameDaysGiveTheSameWrites` red.
  - AC 4: lots inserted as `OCX-` instead of `OCR-` → `TestAResetAfterThreeDaysGivesTheStartingFingerprint` red (the reset stops on a row that is neither a game row nor in the snapshot).
  - AC 5: `InsertLot` declaring `Inserts SC_Data.Location` → `Test.ResetRegistry` red. The `Reads` form removed from `CheckMethod` → red. A `..Rest(` added to a `Product.World` method → `TestTheWorldStepCallsNoRest` red.
  - AC 6: the owner check removed → `TestTheStepRunsOnlyUnderTheLockForASeasonDay` red. `TCOMMIT` in place of `TROLLBACK 1` → `TestAFailedWriteLeavesNothing` red.
  - AC 7: an `OnBeforeAllTests` error in `Test.World` → `gate.sh unit` FAIL (declared count).

**Shared surfaces:**
- `ResetRegistry.CheckMethod`'s declaration grammar and `WorldWriteDouble`'s sample count (`Test.ResetRegistry`);
- `ProductMemberMap`'s map and totals;
- the declared `Test*` count;
- the `ProductInventory` rows every `GameCase` test resets around;
- `Test.Boundary`'s real-tree scan (new `SC_Data` SQL, each under (e));
- `Test.Gateway`'s no-duplicate-name check (the new method names);
- `Test.Reset`'s lock scan, which is unchanged because `Engine.World` takes no lock.

The implement stage searches `src/OcuRush/Test` and `ci/` for each of these and updates every assertion of the old shape. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-4b-*`.
- `git ls-files '*.csv'` lists nothing new.

## Auto Run Result

Status: ready-for-dev
Blocking condition: none
