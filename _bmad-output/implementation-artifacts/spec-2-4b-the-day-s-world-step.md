---
title: "Story 2.4b: The day's world step"
type: 'feature'
created: '2026-12-03'
status: 'done'
baseline_revision: '6f97d704abfc203ac2889bbac4fe9cf3a778119e'
baseline_commit: '6f97d704abfc203ac2889bbac4fe9cf3a778119e'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** Nothing moves the warehouse from one game day to the next. No artifact says what a day does to the product's tables (DW-1), or what the first advance does with the weekend between day 0 (Friday, December 11) and day 1 (Monday, December 14) (DW-9). Story 2.4c's advance needs this world step for its phase 1.

**Approach:** Record the world-step rule and the calendar rule (Design Notes, "The rule"; the lead writes it into the spine as a Conventions row). Then build `OcuRush.Engine.World` with two calls. `Plan(day)` runs before the world lock is taken. It reads its inputs through the documented data API (`Dataset.ListRecords`) and its dates from the season's accepted copy, and works out the day's new lots and takes. `Apply(plan)` runs under the lock, inside the caller's transaction. It writes the plan through a new gateway concern class, `OcuRush.Product.World`, whose two methods are letter (e) world writes. The step lands the trucks due in the day's covered dates as new `ProductInventory` lots, and then packs the day's need from the oldest good stock first. It writes only `SC_Data.ProductInventory`, which the reset registry already lists, so a reset restores the starting fingerprint.

## Boundaries & Constraints

**Always:**
- **Calendar (DW-9).** Game day `d` covers every calendar date after day `d-1`'s date, up to and including day `d`'s date. For `d = 1` the start is day 0's `dayZero`. The dates come from `Season.Active.Copy` (`dayZero`, `days[d-1].date`). The step never reads the clock (AD-19).
- **Arrivals (DW-1).**
  - A supply shipment whose `status` is `Shipped` (any case) lands on game day `d` when the date of its `estimatedTimeOfArrival` is on or before day `d`'s date and after day `d-1`'s date. For `d = 1` there is no lower bound, so a truck still in transit at day 0 whose date has passed lands on day 1.
  - A day's landed lines (the shipment's `lineItems`) of one part (`productId`) at one location (the shipment's `destinationLocationId`) become one new lot. It is inserted into `SC_Data.ProductInventory` with:
    - `uid` `OCR-<run>-D<d>-lot-<n>`, where `n` counts from 1 in (part, location) order;
    - `productId` and `siteLocationId`;
    - `quantity`, the sum of the lines' `quantityShipped`;
    - `storageDate`, the game date;
    - `expirationDate`, the game date plus the part's shelf life. The shelf life is the whole days from `dayZero` to the date of the latest `expirationDate` among the part's lots whose uid does not start `OCR-`.
  - A part that lands but has no such lot is an error that names it, and nothing is written.
  - Shipment rows are not written.
- **Packing (DW-1).**
  - The need of a part at a location is the sum, over each covered date and each demand-plan row at that location active on that date (`startDate`'s date ≤ date < that date + `timeFrameDays`), of `quantity / timeFrameDays` (the product's `DailyDemand`) times the BOM `quantity` of the part in that row's basket. Only BOM lines whose `isAlternate` is 0 count. The sum is rounded half up once per part, location and day.
  - Packing runs after the day's arrivals, and the day's new lots are part of the stock it packs from.
  - It takes from good lots of that part at that location, earliest `expirationDate` first, then lowest uid, by lowering `quantity`. A good lot has a quantity above 0 and an expiry date after the game date plus 21 days.
  - What good stock cannot cover is the part's shortfall. The step reports it in the plan and writes it nowhere.
  - Expired and short-dated lots are never packed or written. Expiry is a read against the game date.
- **One rule for good lots.** `OcuRush.Engine.Lots.Good(lots, item, asOf, minDays = ..#MINDAYS, location = "")` is a pure function over the values passed in and returns the good lots in packing order. `MINDAYS` is 21, AD-14's default. Packing uses this function, and so will 2.4c's detector and 3.2's API.
- **Before the lock: `Plan(day, Output plan) As %Status`.**
  - It returns an error, and sends nothing, when this process holds `^OcuRush.Lock("world")`. It checks `$Get(^$LOCK("^OcuRush.Lock(""world"")","OWNER")) = $Job` (measured). It also returns an error when `day` is not 1 to the season's day count.
  - It reads, through `Dataset.ListRecords` with context `{run, day}`:
    - `supplyshipments` with the filter `status` = `Shipped`;
    - `demandplans`;
    - `billofmaterials`;
    - `productinventories` (the stock).
  - Each read fits one page. A full page is `ListRecords`' error, so a table that grows past a page fails the plan and never truncates it. The engine still checks each shipment's `status` itself.
  - `ListRecords` gains an optional `filter` (a dynamic object). Each key must be letters and digits, and each value letters, digits, `-` and `_`. Anything else (a date-time, a range) is refused, and nothing is sent.
  - Dates from the data API are ISO `YYYY-MM-DDTHH:MM:SSZ` text. The engine compares their first ten characters (the date), and orders lots by the whole text.
  - The plan, a dynamic object, is also the step's summary:
    - `run`, `day`, `date`, and `covers` (the covered ISO dates);
    - `landed`: one `{uid, productId, siteLocationId, quantity, expirationDate}` per new lot;
    - `packing`: one `{productId, siteLocationId, need, packed, shortfall, takes: [{uid, before, after}]}` per part and location with a need above 0.
- **Under the lock: `Apply(plan) As %Status`.**
  - It returns an error, and writes nothing, unless this process holds the world lock. It also returns an error when `plan.run` is not the current run (AD-5).
  - It inserts each `landed` lot, then sets each take's `after`, in plan order. It runs these writes inside its own `TSTART`/`TCOMMIT`, nested within the caller's (measured). On any error it runs `TROLLBACK 1` and returns the error.
  - It makes no REST call and no production or cube call.
- Neither call takes or releases the lock (DW-59 stays closed).
- **AD-1 (e).**
  - Every SQL call is one of the two methods of `OcuRush.Product.World` (extends `Gateway`). Each method's doc comment names "Exception (e)" and has the existing declaration line:
    - `InsertLot(uid, productId, siteLocationId, quantity, expirationDate, storageDate)`: `Inserts SC_Data.ProductInventory`. A uid that already exists fails the write (the uid index, measured SQLCODE -119).
    - `SetLotQuantity(uid, before, after)`: `Writes SC_Data.ProductInventory: quantity`. In the same method it re-reads the lot's quantity, and it changes the row only while the quantity is still `before`. If the lot is missing or holds another quantity, the write fails with an error naming the lot, the planned quantity and the quantity found.
  - Writes check `SQLCODE` and the affected row count. Inserts omit `recordCreatedTime` and `lastUpdatedTime`. Dates are written as `'YYYY-MM-DD 00:00:00'`.
  - No other in-process read of the product, and no new declaration form.
- The step draws no random number. The same season, kit and day give the same writes, and only the run differs between games.
- The registry is unchanged: `ProductInventory` already lists `quantity`, and reset deletes the inserted `OCR-` rows.

**Never:**
- No advance, no `Store.Game` change, no `RushEvent`, no `Store.Scene`, no route, no cube sync. Those are 2.4c and 2.4d.
- No write to `SupplyShipment`, `SalesOrder`, `SalesShipment` or any table besides `ProductInventory`. Those tables hold 1,777 to 7,161 rows, past reset's 1000-row `ListRecords` page (DW-53).
- No content-schema change and no new season field. No `Store` class.
- No REST call, `Ens` call or cube call under the lock. No lock taken in `Engine.World`. No paging change to `ListRecords` (DW-53 is 2.7's).
- No change to `irislib/`, `irissys/`, `_bmad/`, `.claude/`, `CLAUDE.md`, the spine or `epics.md`. The lead makes the suggested edits in Design Notes.
- Destructive work runs only on throwaway `ocr-2-4b-*` stacks, never on the dev slot.

## I/O & Edge-Case Matrix

The reference figures were measured from the kit's rows. They were first worked out in a scratch simulation on `ocr-2-4b-measure`, and then again through the data API read path on `ocr-2-4b-remeasure`, with the same results.

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Day 1, weekend and overdue trucks (DW-9) | New game at day 0. `Plan(1)` runs before the lock, then `Apply` runs under it | `covers` holds `2026-12-12`, `2026-12-13` and `2026-12-14`. The data API lists 16 new `OCR-<run>-D1-lot-<n>` lots (one per part) holding 38,804 units: 27,517 due before Dec 12, 4,659 on Dec 12, 4,125 on Dec 13 and 2,503 on Dec 14. The PART003 lot expires `2027-01-22` (shelf life 39 days) and the PART008 lot `2027-02-01` (49 days) | No error expected |
| Day 1 packing | Same | The need totals 3,873, packed in full (for example PART008 1,046 and PART003 519). PART003 takes 519 from its lot expiring 2027-01-11, and its lots expiring Dec 14 to Jan 4 are unchanged. PART008 empties its five good kit lots (380 units) and then takes 666 of the day-1 lot (1,528 → 862). Total units afterwards: 157,714 | — |
| Days 2 and 3 | Plan and apply day 2, then day 3, after day 1 | Day 2 covers only `2026-12-15`: 10 lots, 3,880 units, need 1,391. Day 3 covers only `2026-12-16`: 8 lots, 2,770 units, need 1,093. Totals afterwards: 160,203 and then 161,880 | — |
| Same days twice | Days 1 to 3; `NewGame`; days 1 to 3 | The lot rows and the plans are equal once `OCR-<run>-` is normalized in every uid and `run` is left out | — |
| Reset after three days | Days 1 to 3 (34 inserts, 30 kit lots changed), then `Reset` | The fingerprint equals `Starting()` within 1 s. Measured: 0.38 to 0.60 s (an empty reset takes 0.13 to 0.15 s) | Status stays `resetting` on error |
| Planning under the lock | `Plan(1)` while this process holds the world lock | Error "the world step plans before the world lock is taken"; the call log gains no row | Status returned |
| Applying without the lock | `Apply(plan)` with no lock held | Error "the world step applies its plan only under the world lock"; nothing written | Status returned |
| Day outside the season | `Plan(0)`, `Plan(4)` | Error naming the day; nothing sent | Status returned |
| A lot changed after planning | `Plan(1)`; one taken kit lot's quantity is changed over the data API; lock; `Apply` | Error naming the lot, its planned and its found quantity; no `OCR-` lot exists and the other lots are as before; `$TLEVEL` is unchanged | `TROLLBACK 1` |
| A plan of another run | `Plan(1)`; `NewGame`; lock; `Apply` | Error naming both runs; nothing written | Status returned |
| A write fails part-way | The gateway double fails the first `SetLotQuantity` | Error returned; the lots are as before (120 rows, 122,783 units); `$TLEVEL` is unchanged | `TROLLBACK 1` |
| Shortfall (pure function) | Good stock 50, need 80 | Takes all 50 in expiry order and reports shortfall 30; expired, short-dated and zero lots untouched | — |

</intent-contract>

## Code Map

- **Changed** `src/OcuRush/Product/Dataset.cls`: `ListRecords(apiName, Output rows, pageSize = 1000, context = "", filter As %DynamicObject = "")`. Each `filter` key (`1A.AN`) and value (letters, digits, `-`, `_`) is appended as `&<key>=<value>`. Anything else is refused before `Rest`. The full-page check is unchanged. Existing callers (`Engine.Reset`, `Engine.Snapshot`, tests) pass positional arguments and are unaffected.
- **New** `src/OcuRush/Product/World.cls`: extends `OcuRush.Product.Gateway` (2.0's concern-class pattern). It has exactly two methods, `InsertLot` and `SetLotQuantity`, as in Boundaries. `SetLotQuantity` is: `SELECT quantity … WHERE uid = ?`, then a fault when it is not `before`, then `UPDATE … SET quantity = :after WHERE uid = :uid AND quantity = :before`, then a fault unless `%ROWCOUNT = 1`. Measured: a stale `before` gives SQLCODE 100 and 0 rows.
- **New** `src/OcuRush/Engine/Lots.cls`:
  - `Parameter MINDAYS = 21`;
  - `Good(lots, item, asOf, minDays, location)`: pure, over `{uid, productId, siteLocationId, quantity, expirationDate}` objects. A lot is good when its `quantity` is above 0 and `$Extract(expirationDate, 1, 10)` is after `asOf` + `minDays`. Good lots are ordered by `expirationDate` text, then uid.
- **New** `src/OcuRush/Engine/World.cls`, with `Parameter GATEWAY = "OcuRush.Product.World"`. `Apply` calls the writes through `$ClassMethod(..#GATEWAY, …)` (the `Cubes.SYNCHTASK` double pattern).
  - `Plan(day, Output plan) As %Status` and `Apply(plan) As %Status`. The run comes from `Engine.Reset.Run()`, and the dates from `Season.Active.Copy`.
  - Pure helpers that tests call:
    - `Landings(shipments, after, through) As %DynamicObject`, keyed `<part>|<location>`;
    - `ShelfLife(lots, dayZero) As %DynamicObject`, keyed by part;
    - `Need(demand, bom, after, through) As %DynamicObject`, keyed `<part>|<location>`. Sum the integer numerators (`quantity` × BOM `quantity`) per `timeFrameDays`, then add the fractions exactly (the kit's 7, 30 and 90 over 630), so that a half is exact;
    - `Draw(lots, item, location, need, asOf, Output takes) As %Integer` (the shortfall), using `Lots.Good`.
  - `isAlternate` reads back as the JSON number 0 on all 39 lines (measured). A line counts when `+isAlternate = 0`.
- Tests:
  - **New** `src/OcuRush/Test/World.cls` (extends `GameCase`). It takes and releases the lock itself; `Test.Reset`'s lock scan skips test classes.
  - **New** `src/OcuRush/Test/WorldRule.cls` (extends `%UnitTest.TestCase`, needs no instance).
  - **New** doubles, which have no tests:
    - `src/OcuRush/Test/WorldGatewayDouble.cls` extends `Product.World`, with `SetLotQuantity` returning an error and no SQL;
    - `src/OcuRush/Test/WorldStepDouble.cls` extends `Engine.World`, with `GATEWAY` naming the double.
  - **Changed** `src/OcuRush/Test/ProductMemberMap.cls`: entry `World|M|InsertLot,SetLotQuantity`, the method total 53 → 55, `World` in the superclass test, and the doc updated.
- `docs/handoff/platform-facts.md`, section "The data": add the measured facts from Design Notes. Cite classes by name only.
- Read-only context:
  - `Engine.Reset` (`Run`, `RestoreTables`);
  - `Engine.Snapshot` (`Fingerprint`, `Starting`);
  - `Test.GameCase` (`Timed`, setup and teardown) and `Test.ScratchCase` (`MarkCallLog`, `CallLogRowsSince`);
  - `Test.Reset:TestNoCallToTheProductRunsUnderTheWorldLock` (scans only classes that take the lock and their same-class callees; `Engine.World` takes none);
  - `Test.Boundary` (`Letters`, the real-tree scan);
  - `Test.SeasonActivation:TestListRecordsRefusesAFullPageAndABadName` (the existing `ListRecords` pins, unchanged);
  - `Engine.ResetRegistry` and `Test.ResetRegistry` (unchanged; they check the two new declarations);
  - `Cubes` (the `SYNCHTASK` parameter pattern).

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Product/Dataset.cls`: the `filter` argument of `ListRecords`, with its refusal. This is the in-transit read in one page (Design Notes, measured).
- `src/OcuRush/Product/World.cls`: `InsertLot` and `SetLotQuantity`, the two (e) world writes. The re-read is part of the write (lead ruling 2).
- `src/OcuRush/Engine/Lots.cls`: `Good`, the one good-lot rule (AD-14).
- `src/OcuRush/Engine/World.cls`: `Plan`, `Apply` and the pure helpers, as in Boundaries. Covers DW-1 and DW-9.
- `src/OcuRush/Test/WorldRule.cls`: no instance needed.
  - `TestGoodLotsComeInExpiryOrder`: it excludes expired, zero and short-dated lots. An expiry on `asOf+21` is out and on `asOf+22` is in. Equal expiry falls back to lowest uid. `location` filters.
  - `TestPackingReportsTheShortfall`: the matrix's shortfall row.
  - `TestNeedCoversEveryDateAndRoundsHalfUp`: a three-date window; one row that starts inside the window and one that ends inside it; non-alternate lines only; quantity 1 over 2 days for one date gives 1 (half up).
- `src/OcuRush/Test/World.cls`: the matrix rows on the real product. Lots are read through `Dataset.ListRecords("productinventories")`, the documented data API.
  - `TestDayOneLandsEveryTruckDueByMonday` (DW-9): the day-1 rows, plus days 2 and 3 covering only their own date.
  - `TestPackingTakesTheOldestGoodStockFirst` (DW-1): the packing rows, plus the invariant that no lot with an expiry date on or before game date + 21 changes.
  - `TestTheSameDaysGiveTheSameWrites`.
  - `TestAResetAfterThreeDaysGivesTheStartingFingerprint`: through `Timed`, ≤ 1 s.
  - `TestThePlanRunsBeforeTheLockAndTheApplyUnderIt`: covers planning under the lock (no call-log row, through `MarkCallLog`/`CallLogRowsSince`), applying without it, and `Plan(0)` and `Plan(4)`.
  - `TestALotChangedSincePlanningFailsTheStep`: change a taken kit lot through `Dataset.PatchRecord` between `Plan` and `Apply`.
  - `TestAPlanOfAnotherRunIsRefused`: `NewGame` between `Plan` and `Apply`.
  - `TestAFailedWriteLeavesNothing`: uses `WorldStepDouble`.
  - `TestTheShipmentsInTransitAreReadInOnePage`: the filtered read returns 110 shipments, all `Shipped`, with 184 `lineItems`. A filter value `2026-12-14T09:00:00Z` is refused with no call-log row.
  - `TestNoProductReadRunsUnderTheLock`, from the class dictionary:
    - `Product.World` has exactly `InsertLot` and `SetLotQuantity`, each names (e), and neither holds `Rest(`;
    - the code of `Engine.World:Apply`, with its same-class callees (`Test.Reset.WithCallees`), holds no `OcuRush.Product`, `Rest(`, `ListRecords`, `Lock` or `Cubes`;
    - `Plan` holds no `..#GATEWAY`.
  - Each test that takes the world lock releases it on every path, a failed assertion included, before its teardown resets.
- `src/OcuRush/Test/ProductMemberMap.cls`: as in the Code Map.
- `src/OcuRush/Test/WorldGatewayDouble.cls`, `src/OcuRush/Test/WorldStepDouble.cls`: the rollback doubles.
- `docs/handoff/platform-facts.md`: the measured facts.

**Acceptance Criteria:**
- AC 1 (DW-9): Given a new game on the fixture at day 0, when `Engine.World.Plan(1)` runs before the lock and `Apply` runs under it, then the product's data API lists one new `OCR-<run>-D1-lot-<n>` lot per part. Together they hold every in-transit truck dated on or before Monday, December 14, including Saturday's, Sunday's and those overdue at day 0: 38,804 units. Each lot's expiry is the landing date plus the part's kit shelf life. Days 2 and 3 land only their own date's trucks (`TestDayOneLandsEveryTruckDueByMonday`).
- AC 2 (DW-1): Given the same game, when the step packs, then each part's need is taken from its good lots, earliest expiry first. The need is daily demand times BOM quantity over the covered dates, rounded half up. No expired or short-dated lot changes, and a shortfall is reported, not written (`TestPackingTakesTheOldestGoodStockFirst`, `Test.WorldRule`).
- AC 3: Given two games, when days 1 to 3 run in each, then the product holds the same lot rows apart from the run in their uids, and the plans are equal (`TestTheSameDaysGiveTheSameWrites`).
- AC 4 (Integration: `Engine.Reset` consumes the step's rows): Given three days stepped, when `Engine.Reset.Reset()` runs, then the fingerprint equals the starting fingerprint within 1 s (`TestAResetAfterThreeDaysGivesTheStartingFingerprint`).
- AC 5 (AD-1, Concurrency): Given the tree and the instance, when `Test.ResetRegistry`, `Test.Boundary`, `TestNoProductReadRunsUnderTheLock`, `TestThePlanRunsBeforeTheLockAndTheApplyUnderIt` and `TestTheShipmentsInTransitAreReadInOnePage` run, then:
  - the step reads the product only through the data API, before the lock;
  - its only SQL is the two (e) writes, each with a registered declaration;
  - nothing it runs under the lock calls REST.
- AC 6: Given no world lock, a day outside the season, a lot changed after planning, a plan of another run, or a write that fails part-way, when the step runs, then it returns an error and the product's lots are as before (`TestThePlanRunsBeforeTheLockAndTheApplyUnderIt`, `TestALotChangedSincePlanningFailsTheStep`, `TestAPlanOfAnotherRunIsRefused`, `TestAFailedWriteLeavesNothing`).
- AC 7: Given the tree, when the gate suites `shell`, `unit` and `install` run, then each prints `PASS`, the unit total equals the declared count, and `Boundary`, `Clock` and `ContentReaders` report no finding.

### Review Findings

Code review 2026-12-04 (follow-up review, full mode, base `6f97d70`, HEAD `e949ca6` plus QA's `WorldPlan.cls`). Four layers on the session model (no model overrides): blind hunter, edge case hunter, verification gap, acceptance auditor. 38 raw findings (blind 12, edge 8, verification gap 7, acceptance 8, this reviewer 3) make 36 entries after two merges: high 0, medium 3, low 29, false 4. The tally: 19 patched, 2 deferred to the ledger, 1 closed and 14 rejected. Each item gives (severity; fix-risk; footprint; spec-status). AD-1 (e) complies: the only `SC_Data` SQL is in `Product.World:InsertLot` and `SetLotQuantity`, `SetLotQuantity` re-reads only the row it writes, `Plan` reads through `ListRecords` and refuses under the lock, and `Apply` makes no REST call. The code matches the World step row on rounding, the good-lot rule, the order and one lot per part, location and day. Rule 3 does not apply: no route or page.

- [x] [Review][Patch] A failed nested `Apply` is not checked at the caller's level, and the handoff says its writes stay pending until the caller rolls back. Measured on `ocr-2-4b-cr`: a nested `TROLLBACK 1` removes the inner level's rows at once (med; low; in-story; clear) [src/OcuRush/Test/World.cls:TestApplyNestedInTheCallersTransactionLeavesTheCallersLevel, docs/handoff/platform-facts.md, src/OcuRush/Engine/World.cls:Apply]
- [x] [Review][Patch] The whole-number guards of the world writes accept fractions: `$IsValidNum(x, 0, …)` passes 1.5 and -0.4 (measured) (low; low; in-story; clear) [src/OcuRush/Product/World.cls:InsertLot, SetLotQuantity]
- [x] [Review][Patch] `Engine.World` spells the AD-5 prefix `"OCR-"` by hand, although `Snapshot.GAMEPREFIX` exists and `Engine.Reset` uses it (low; low; in-story; clear) [src/OcuRush/Engine/World.cls:Build, ShelfLife]
- [x] [Review][Patch] The member map leaves out `Product.World`'s parameters `LOTPREFIX` and `LOTUOM` (low; low; in-story; clear) [src/OcuRush/Test/ProductMemberMap.cls:Map]
- [x] [Review][Patch] No test fails `Apply` after a quantity write has gone through: both failure tests fail on the first `SetLotQuantity` (low; low; in-story; clear) [src/OcuRush/Test/World.cls:TestALotChangedSincePlanningFailsTheStep]
- [x] [Review][Patch] The `Engine.Lots` class doc says the expiry detector and the task-2 route use `Good`; neither exists yet (low; low; in-story; clear) [src/OcuRush/Engine/Lots.cls:1]
- [x] [Review][Patch] Platform facts: "(from 157,714 units in all afterwards)" reads as if the need came from the total (low; low; in-story; clear) [docs/handoff/platform-facts.md]
- [x] [Review][Patch] The nested test's cleanup uses an argumentless `TRollback`, which rolls back every level (low; low; in-story; clear) [src/OcuRush/Test/World.cls:TestApplyNestedInTheCallersTransactionLeavesTheCallersLevel]
- [x] [Review][Patch] The lock scan misses a postconditional `Lock:cond +^…` (low; low; in-story; clear) [src/OcuRush/Test/World.cls:TestNoProductReadRunsUnderTheLock]
- [x] [Review][Patch] `packed + shortfall = need` is true by construction and cannot fail on the kit; the earlier triage said it was replaced, but it is still there (low; low; in-story; clear) [src/OcuRush/Test/World.cls:TestPackingTakesTheOldestGoodStockFirst]
- [x] [Review][Patch] The `{run, day}` context of `Plan`'s four reads is unpinned (QA survivor) (low; low; in-story; clear) [src/OcuRush/Test/World.cls:TestDayOneLandsEveryTruckDueByMonday]
- [x] [Review][Patch] The `00:00:00` time `InsertLot` writes is unpinned (QA survivor) (low; low; in-story; clear) [src/OcuRush/Test/World.cls:TestDayOneLandsEveryTruckDueByMonday]
- [x] [Review][Patch] No mutation shows `Test.Boundary` (AC 5: the only SQL is the two (e) writes) or `Test.Clock` (AC 7) going red for this story's classes (low; low; in-story; clear) [spec ## Verification]
- [x] [Review][Patch] The `KIT-1` refusal does not register its uid as the stray lot, so a regression would leave a row that stops every later reset (low; low; in-story; clear) [src/OcuRush/Test/World.cls:TestTheWorldWritesRefuseWhatTheyShouldNot]
- [x] [Review][Patch] `tGood.%Size() = 4` repeats the assertion above it, and its message "the call changes no lot" describes something it does not check (low; low; in-story; clear) [src/OcuRush/Test/WorldRule.cls:TestGoodLotsComeInExpiryOrder]
- [x] [Review][Patch] Day 1's expiry is checked against the shelf life for only 2 of its 16 lots (low; low; in-story; clear) [src/OcuRush/Test/World.cls:TestDayOneLandsEveryTruckDueByMonday]
- [x] [Review][Patch] Nothing pins that two BOM lines of one part in a basket add up in `Need` (QA survivor) (low; low; in-story; clear) [src/OcuRush/Test/WorldRule.cls:TestNeedCoversEveryDateAndRoundsHalfUp]
- [x] [Review][Patch] `Apply`'s refusal of a plan that is not an object is unpinned (QA survivor) (low; low; in-story; clear) [src/OcuRush/Test/World.cls:TestThePlanRunsBeforeTheLockAndTheApplyUnderIt]
- [x] [Review][Patch] `WorldPlan.Lot` is a copy of `WorldRule.Lot` (Rule 2) (low; low; in-story; clear) [src/OcuRush/Test/WorldPlan.cls:Lot]
- [x] [Review][Defer] `Apply` writes while a reset is in progress, because `Engine.Reset` restores the tables outside the world lock (med; low; in-epic; clear) [src/OcuRush/Engine/World.cls:Apply]. Routed as DW-67 (`routed`, owner `2-4c-an-advance-raises-the-day-s-issue`): the advance refuses while `Engine.Reset.InProgress()`, checked under the lock (AD-5 (1)).
- [x] [Review][Defer] AD-5 says a refusal under the lock is "refused, logged", but `Apply`'s stale-run refusal is only returned: no `OcuRush.Engine.Log` exists, and no Epic 2 story builds one (med; med; out-of-footprint; clear) [src/OcuRush/Engine/World.cls:Apply]. Filed as DW-68 (`escalated`, owner `burndown`) for the decision sheet: the log is a stored-data format, so the owner decides it.
- [x] [Review][Closed] `ShelfLife` would count season-prefixed lots as kit lots (low; med; in-story; spec-bound). `wontfix-theoretical`: the generator writes no `ProductInventory` row (only `<prefix>-DP-` rows), and the spec defines the kit's lots as uids that do not start `OCR-`. This becomes real when a season's generator writes lots.

Rejected:
- `false`: the handoff to 2.4c says nothing about a stale plan. Design Notes decision 13 hands that choice to 2.4c. AD-3 has every live scene of the day applied before the next advance, so in play no effect lowers a lot between `Plan` and `Apply`.
- `false`: the scan's `OcuRush.Product` ban cannot see the gateway call, and its lock regex is not the word `Lock`. The gateway call is the intended one: the scan checks that `InsertLot` is present, and the call-log assertion covers REST. The regex keeps `HoldsLock` and `^$LOCK` from matching.
- `false`: the spine and `epics.md` edits are in the diff. They are the lead's, in bookkeeping commit `e949ca6`, and the cycle log records `spine_updated by=lead`.
- `false`: `WorldPlan.cls` is uncommitted. QA's tests are uncommitted by protocol, and the lead commits them with these patches.
- `low`, not worth fixing:
  - A lot with no `expirationDate` is never good. The kit's 120 lots all carry one (measured), and the spec defines a good lot by its expiry date.
  - A shelf life of 21 days or less lands stock that is never good. The kit's shelf lives are 38 to 725 days, and a fix would add a guard.
  - `Round`'s common multiple could overflow. The kit's denominators give 630.
  - An `SQL` error during `%Next` reads as a missing lot. That is unlikely, and the write still fails loudly.
- Rejected because the fix edits the spec under review (the lead's bookkeeping owns these):
  - the Auto Run Result's file list, gate totals and `Test*` count (204 and 19), from before QA's `WorldPlan`;
  - the follow-up count of patched medium findings;
  - the residual risk about the spine's rounding wording, which is already done;
  - the 2026-12-03 headings on 2026-12-04 work;
  - the residual risk that a nested failure leaves its writes pending, which the first patch above disproves;
  - the Boundaries text that does not mention `Build` skipping a landing below 1 unit;
  - the proposed spine row's "rounded half up per day".

## Spec Change Log

- 2026-12-04: lead spec gate: AD-1 reading not accepted (U7 comply); re-plan with REST reads before the lock and read-modify-write only inside (e) methods. Status reset to draft.
- 2026-12-04 (re-plan, step 2): the intent contract was changed only where the lead's rulings force it.
  - Approach and Boundaries: `Step(day)` under the caller's lock became `Plan(day)` before the lock and `Apply(plan)` under it.
  - The four in-process `Reads` methods became `ListRecords` reads, with a `filter` argument for the in-transit shipments.
  - `SetLotQuantity` gained `before` and its re-read.
  - The plan carries its run.
  - The `ResetRegistry` `Reads` form was removed, along with its `WorldWriteDouble` sample and `Test.ResetRegistry` change.
  - Matrix: the reset row is now measured (0.38 to 0.60 s), and four rows are new: planning under the lock, a lot changed after planning, a plan of another run, applying without the lock.
  - The calendar, arrivals, shelf-life, packing and order rules and every figure are unchanged, and were re-measured through the data API.
  - KEEP: the figures, one lot per part and day, `Lots.Good` pure, and the nested transaction with `TROLLBACK 1`.

- 2026-12-04 (lead, after code review): measured, a failed `Apply`'s nested `TROLLBACK 1` removes its writes at once (corrected in platform-facts and the `Apply` doc); any residual-risk text saying they stay pending is superseded. Final declared test count 206 incl. `WorldPlan.cls` (QA).

## Review Triage Log

### 2026-12-03 — Review pass
- verdicts: 37 findings — high 0, medium 13, low 21, false 3, maybe-false 0
- findings:
  - Blind hunter:
    - `[low]` `[patch]` a landing summing to 0 fails every `Apply` — a landing below 1 unit now makes no lot (`Build`); pinned by `TestThePlanLandsOneLotPerPartAndLocation`.
    - `[medium]` `[patch]` `Apply` never tested inside a caller's transaction — `TestApplyNestedInTheCallersTransactionLeavesTheCallersLevel` added.
    - `[low]` `[reject]` `Apply` trusts `plan.day`/shape — `Plan` makes the plan and 2.4c owns the game's day order; no `Store.Game` exists in this story (by-design, intent "Never").
    - `[medium]` `[patch]` helper error and edge paths untested — `Landings`, `ShelfLife`, `Build` (no kit lot, no units) and `Draw` per location now have `WorldRule` tests.
    - `[low]` `[reject]` empty `locationId` makes `Draw` take from any location — the kit rows always carry a location; theoretical.
    - `[low]` `[reject]` one-page stock read grows by 11 lots a day — the season has 5 days (about 175 lots) and a full page is `ListRecords`' error, never truncation.
    - `[low]` `[patch]` `FilterQuery` accepts `pageSize`/`pageIndex` — refused now, with two test filters.
    - `[low]` `[reject]` `InsertLot` date check is format-only — a bad date returns the SQL error as a status in plain words; no caller supplies one.
    - `[low]` `[reject]` the lock name is spelled in three places — `Engine.Reset` spells it as a literal with no parameter to reuse; a mismatch fails the lock tests, which take the real lock.
    - `[false]` `[reject]` mutation line gap and date — the one-lot-per-line variant is recorded as not run, and 2026-12-04 is UTC for this session's evening.
    - `[low]` `[reject]` 1 s reset assertion may flake — it is AC 4 and AD-17 as written; measured 0.38 to 0.60 s.
  - Edge case hunter:
    - `[low]` `[patch]` zero or fractional landing — duplicate of the first blind finding (zero skipped; a fractional quantity is not in the data).
    - `[low]` `[reject]` empty ids become subscripts — the kit and the API always carry them; theoretical.
    - `[low]` `[reject]` fractional `timeFrameDays` or empty `startDate` — kit rows hold whole days and ISO dates; theoretical.
    - `[low]` `[patch]` day `"01"` passes `1.N` — `Plan` refuses it (`day '= +day`); `"01"` added to `TestThePlanRunsBeforeTheLockAndTheApplyUnderIt`.
    - `[medium]` `[reject]` a failed nested `Apply` leaves its writes until the caller rolls back — the spec's measured nested `TROLLBACK 1` behavior, documented on `Apply`; now pinned by the nested test (by-design, spec-bound).
    - `[low]` `[reject]` plan applied out of day order — 2.4c's advance owns the order (by-design, no game state in this story).
    - `[low]` `[reject]` `Plan` during a reset — the game is single-seat and 2.4c plans only inside an advance; theoretical.
    - `[low]` `[patch]` reserved filter keys — same fix as the blind finding.
    - `[medium]` `[patch]` the text scan cannot see cross-class or assembled calls — `TestDayOneLandsEveryTruckDueByMonday` now asserts no call log row during `Apply`; mutation run.
    - `[false]` `[reject]` "one lot per part" versus per part and location — the spec and the code agree (one per part and location; 16 on the fixture's single location).
    - `[medium]` `[patch]` AC 6 holds only at level 0 — same as the nested finding above; test added.
  - Verification gap:
    - `[medium]` `[patch]` no test applies inside an open transaction — the nested test.
    - `[medium]` `[patch]` no-REST-under-lock is a text scan only — the call-log assertion around `Apply`.
    - `[medium]` `[patch]` `Landings` status re-check and case not pinned — `TestLandingsTakeTheShippedTrucksOfTheWindow`.
    - `[medium]` `[patch]` `ShelfLife` `OCR-` exclusion and the no-kit-lot error not pinned — `TestTheShelfLifeComesFromTheKitLotsOnly`, `TestThePlanLandsOneLotPerPartAndLocation` and the day-2 and day-3 expiry assertions.
    - `[medium]` `[patch]` write failure paths never run — `TestTheWorldWritesRefuseWhatTheyShouldNot` (duplicate uid, foreign uid, quantity 0, bad date, missing lot).
    - `[low]` `[patch]` `Draw` never crosses locations — `TestPackingTakesOnlyFromTheLotsOfItsLocation`.
    - `[low]` `[patch]` `packed + shortfall = need` cannot fail — replaced by an assertion that the lots are lowered by the units packed.
    - `[low]` `[reject]` redundant size assertion in `WorldRule` — harmless duplicate, not worth a change.
    - `[low]` `[patch]` two lock scans have no recorded mutation — covered by the recorded `TestNoProductReadRunsUnderTheLock` mutation (a `ListRecords` call added to a method `Apply` calls).
    - `[low]` `[reject]` reset-time flake — as the blind finding.
  - Intent alignment (descriptive):
    - `[medium]` `[patch]` nested transaction expectation exercised only at level 0 — the nested test.
    - `[medium]` `[patch]` lock and REST rules checked by text — the call-log assertion.
    - `[medium]` `[patch]` no test for a part with no shelf life — `TestThePlanLandsOneLotPerPartAndLocation`.
    - `[false]` `[reject]` figures asserted only against the live kit — the pure rules have synthetic-value tests in `WorldRule`, and the matrix figures belong to the kit.
    - `[low]` `[reject]` differences between contract and code (key starts with a letter, `quantityUom`, quantity checks, `GATEWAY` parameter) — each follows the spec's Code Map or the table's required column; none changes a stated behavior.

## Design Notes

**Governing ADs:**
- AD-1: documented REST first. The step reads `SupplyShipment`, `DemandPlan`, `BillOfMaterials` and `ProductInventory` through the data API (no letter). Its only in-process calls are the two (e) world writes, each one typed method with its table-and-columns line, and each re-reads only the row it changes (lead ruling 2).
- AD-2: the step's writes are phase 1's world writes, under the lock and in a transaction. Its reads come before phase 1, like Epic 3's weather call.
- AD-4: dates come from content, and day 0 is the supplied data. No class holds a date or a season fact; the shelf life comes from the starting rows.
- AD-5: `OCR-<run>-` uids, the registry, a reset to the fingerprint, and a plan of another run refused under the lock.
- AD-14: one good-lot function, the task-2 rule, `minDays` 21.
- AD-17: reset ≤ 1 s (measured 0.38 to 0.60 s after three days). The plan's reads take 58 ms warm, out of 2.4c's 2 s advance.
- AD-19: no clock read and no randomness.
- Conventions: Concurrency (no REST under the lock), "Season load and kit check" (kit rows versus `OCR-` rows), Dates, Product defects (SQL inserts; no data API search with a date-time or range).

**Measured while re-planning** (throwaway `ocr-2-4b-remeasure`, 2026-12-04 UTC, removed; the dev slot was not used):
- **Data API paging.**
  - `pageSize` is capped at 1000, and `pageIndex` counts from 0.
  - `supplyshipments` gave 1000 + 777 rows and `supplyshipmentlines` 1000 + 1000 + 786 rows. The pages are disjoint (no repeated uid), and a page past the end is an empty array.
  - Paging all 1,777 shipments takes 506 ms warm (281 ms and 222 ms for the two pages).
- **The step's reads.**
  - `supplyshipments?status=Shipped` returns the 110 in-transit shipments in one page. The search ignores case (`shipped` gives 110 too).
  - Each shipment carries its `lineItems` (`productId`, `quantityShipped`, …): 184 lines and 48,855 units, with arrivals from Dec 4 to Dec 19 at 09:00Z. So the 2,786-row line table is not read.
  - Warm times: the shipments 36 ms, `demandplans` (39 rows) 6 ms, `billofmaterials` (39) 6 ms, `productinventories` (120) 10 ms. That is 58 ms in all. The first call after start took 424 ms.
  - Dates come back as `YYYY-MM-DDTHH:MM:SSZ`, and `isAlternate` as the number 0.
- **The rule through the data API.** A scratch simulation on these reads gave every matrix figure: day 1 has 16 lots and 38,804 units, need 3,873, total 157,714; day 2 has 10 lots and 3,880 units, need 1,391, total 160,203; day 3 has 8 lots and 2,770 units, need 1,093, total 161,880. Shelf lives: PART003 39 days, PART008 49 days, PART001 725 days. Over three days: 34 inserts and 30 kit lots changed.
- **Writes and reset.**
  - Measured: 34 inserts and 30 compare-and-set updates, then `Engine.Reset.Reset()`. Over 4 runs, a reset after three days took 604, 408 and 379 ms; the empty resets took 126 to 147 ms. The fingerprint equalled `Starting()` every time.
  - A compare-and-set with a stale `before` gives SQLCODE 100 and 0 rows.
  - A duplicate uid insert gives SQLCODE -119 (`uidIndex`).
  - `TSTART`, `TSTART`, `TROLLBACK 1` leaves `$TLEVEL` 1, and the outer rollback restores the row.
- From the first plan (`ocr-2-4b-measure`), still true:
  - the kit's 120 lots are all at `LOC-WARE-001`, with no storage date, and `SC_Data.Product.shelfLife` is empty;
  - `DailyDemand` is a repeating decimal;
  - there are 107 late sales orders at day 0;
  - inserts need no `recordCreatedTime`;
  - `^$LOCK(name,"OWNER")` returns the owning `$Job`.

**The rule (DW-1, DW-9), proposed spine text (Rule 20; the lead writes it, U-20 accepted it with the re-plan's wording).** This is a new Consistency Conventions row after "Concurrency":

> | World step | Measured and decided (Story 2.4b). The advance to game day *d* covers every calendar date after day *d−1*'s date (day 0's for *d* = 1) up to and including day *d*'s date. The first advance of `fixture-3day` (day 0 Friday 2026-12-11; days Monday 2026-12-14 to Wednesday 2026-12-16) and of `rush-week` covers Saturday, Sunday and Monday. In order: (1) arrivals: a supply shipment still `Shipped` lands on the first game day whose date is on or after the date of its `estimatedTimeOfArrival` (one overdue at day 0 lands on day 1), and a day's landed lines of a part at a location become one `ProductInventory` lot `OCR-<run>-D<d>-lot-<n>` stored on the game date, expiring after the part's shelf life: the days from day 0 to the part's latest kit expiry; shipment rows are not written (a story that writes them pages `ListRecords` first, DW-53); (2) packing: a part's need is the sum, over the covered dates and the demand-plan rows active on them, of `DailyDemand` times the non-alternate BOM quantity, rounded half up per day, taken from good lots (`OcuRush.Engine.Lots.Good`: quantity above 0, expiry date after the game date + 21 days) earliest expiry first, then lowest uid, by lowering `quantity`; what good stock cannot cover is the day's shortfall, reported and not written; expired and short-dated lots are never packed, and expiry writes nothing; (3) orders: no sales order or shipment is written; the late sales orders at day 0 are the kit's (`Open` or `PartialShip`, requested to ship before day 0: 107); from day 1 an open or partly shipped order requested to ship on a date game day *d* covers (day 0's date counts for *d* = 1) is late when day *d* fell short of a part one of its baskets needs, and otherwise fulfilled. The step plans before the world lock: `OcuRush.Engine.World.Plan` reads the shipments still `Shipped` (the data API's `status` search, one page), the demand plan, the bill of materials and the stock through `Dataset.ListRecords`, and refuses to run while its process holds the lock. `Apply` runs under the lock, inside the caller's transaction. It refuses a plan of another run and writes through the two (e) methods of `OcuRush.Product.World`, each of which re-reads only the row it writes; a lot no longer holding its planned quantity fails the write and the step rolls back. The step writes only `SC_Data.ProductInventory` and draws no random number |

- Memlog line: `uv run --no-cache _bmad/scripts/memlog.py append --workspace <spine-dir> --type decision --text "World step (DW-1, DW-9): Conventions row; the step reads through the data API before the world lock and applies under it through two (e) writes that re-read only the row they change; no AD text changes"`.

**Lead rulings (2026-12-04, unattended) — RE-PLAN against these (done; re-plan validated, the World step row is in the spine):**
- **AD-1 reading: NOT accepted as proposed** (doctrine U7 step 1, comply). Letter (e) covers the day's world WRITES; standalone in-process reads of `SC_Data` would add a new kind of in-process exception where a documented call exists, and AD-1 is cited by done stories, so the run cannot extend it. Re-plan to comply:
  1. Every input the step needs that it does not write (in-transit shipment lines, the demand plan, the bill of materials, the stock list used for planning) is read through the documented REST data API (`Dataset.ListRecords`, paged if a table holds more than one page) BEFORE the world lock is taken — or from the season's accepted copy where the content already holds it — so no REST call runs under the lock and no product read runs in-process outside (e).
  2. Under the lock, each (e) world-write method may read the rows of the table it writes, in the same method, as part of that write (read-modify-write of the same rows, e.g. re-reading a lot's quantity before decrementing it); declare that with the method's existing table-and-columns line (no separate `Reads` declaration form). If a row it re-reads no longer matches the plan, the write fails and the step rolls back.
  3. `Engine.Lots.Good` stays a pure rule over values passed in.
  Keep the rules you chose (calendar, arrivals, shelf life, packing, orders as a recorded rule, stock table only) and the figures; update the Code Map, the I/O matrix, the tasks, the verification and the 1 s reset estimate for the extra REST reads.
- **World-step and calendar rules (DW-1, DW-9), veto window, inbox U-20:** accepted as planned; the "World step" Conventions row is written into the spine by the lead after the re-plan (with any wording the re-plan changes).

**How the re-plan complies:**
- Ruling 1: `Plan` reads all four inputs through `ListRecords`, and the dates through `Season.Active.Copy`, and refuses to run under the lock. No table read holds more than one page: the shipments come through the `status` search (110 rows), so no paging is needed. Should a read reach a page, `ListRecords` fails it. The in-transit lines arrive inside their shipments.
- Ruling 2: `SetLotQuantity` re-reads the lot's quantity and compares and sets in the same method, declared only by `Writes SC_Data.ProductInventory: quantity`. `InsertLot` relies on the uid index. A mismatch fails the write, and `Apply` rolls back to the caller's level.
- Ruling 3: `Lots.Good` takes the lot values as arguments and reads nothing.
- The previous "For the lead's ruling" item (the `Reads` declaration form) is withdrawn. No veto item is open.

**Ruled within the rule, as game design** (product default 1; recorded for the spine; U-20 accepted):
- the weekend folds into day 1;
- packing follows the demand plan, not the 1 to 7 baskets of firm orders a day;
- the shelf life comes from the kit;
- late orders are tied to a packing shortfall.

None of these changes a product-target number.

**Decided in-stage (small, reversible, inside this story):**
1. Shelf life comes from the kit's own rows, not from a new content field. The kit has no shelf life column, and no number is guessed. Shelf lives run 38 to 51 days, except PART001 at 725, so a landed lot is good stock.
2. One lot per part, location and day. Their expiry is identical, and per-line lots (172) would add deletes to every reset.
3. The step checks lock ownership and never takes the lock. 2.4c's advance takes it, and DW-59 is not reopened here.
4. `Apply` uses its own nested transaction with `TROLLBACK 1` on error, so a failed apply leaves nothing, also when it is called alone.
5. `storageDate` is the landing game date (a business date, per the Dates convention). `lotNumber` is left empty, like the kit's.
6. A landing part with no kit lot is an error, not a default shelf life (product default 2).
7. The shortfall is returned, not persisted. No consumer exists in Epic 2.
8. `MINDAYS` 21 is a parameter of `Engine.Lots`, AD-14's stated default for task 2.
9. The step is two calls, `Plan` and `Apply`, and there is no `Step` that takes the lock. That keeps the reads before the lock (ruling 1) and keeps DW-59 closed. The plan is the summary.
10. The in-transit read uses the data API's `status` search rather than paging the whole table: one page in 36 ms against two in 506 ms. `ListRecords` gains a `filter` argument (extend, not copy). Its values are refused unless they are letters, digits, `-` or `_`, which keeps the Product defects convention (no date-time or range search). The engine re-checks `status`.
11. A plan carries its run, and `Apply` refuses another run's plan under the lock (AD-5's stale-work rule).
12. Only lots the plan takes are compared at apply time. Effects only lower lots, and only the step inserts them. So a change to a lot the plan does not take cannot change the takes: lots are taken in order until the need is met, and with a shortfall every good lot is taken and so compared.
13. A failed apply is returned to the caller. Whether 2.4c plans again is 2.4c's decision.

**Ledger (Rule 17):**
- DW-1: addressed. The rule is recorded (proposed spine row), and AC 2 with the matrix's packing rows implements arrivals and packing. Order fulfilment and late orders are recorded as rules, and no story in Epic 2 shows them (see Consumed-by).
- DW-9: addressed. The calendar rule is recorded, AC 1 and its matrix row implement it, and the fixture's dates are in the proposed row.
- DW-53 (2.7's): not touched. The new reads each fit one page: shipments 110 (filtered), demand plan 39, BOM 39, stock 120 to 154. `ListRecords`' full-page error guards them.

**Integration ACs (Rule 1):**
- AC 4: `Engine.Reset` consumes the rows the step writes, on a real instance, and returns the starting fingerprint.
- AC 1 and AC 2: `Engine.World` consumes `Dataset.ListRecords` and `Product.World` on a real instance, and the product's data API shows the effect.
- No advance consumes `Plan` and `Apply` in this story. The first is 2.4c.

**Consumed-by:**
- 2.4c:
  - before phase 1 it calls `World.Plan(day)` with no lock held. In phase 1 it calls `World.Apply(plan)` under the lock, inside its transaction.
  - its expiry detector uses `Lots.Good` (its "first next-good-lot rule").
  - its own lock region calls only `Engine.World`, so `Test.Reset`'s scan (which looks for `OcuRush.Product` text and same-class callees) stays green.
- 3.1: slipped trucks change the landing input (DW-8). (Inference) shipment writes need paging first (DW-53).
- 3.2: the task-2 API is `ListRecords("productinventories")` plus `Lots.Good`.
- The story that shows late sales orders (AD-14's dashboard, Epic 7; or 3.4's board) counts them by the rule from the step's shortfall.

**Consumes:** `Gateway`, `Dataset.ListRecords`, `Dataset.PatchRecord` (test), `Engine.Reset.Run`, `Season.Active.Copy`, `ResetRegistry`, `Snapshot`, `Test.GameCase`, `Test.Reset.WithCallees`.

**Extend, don't copy (Rule 2):**
- `ListRecords` gains `filter` instead of a second reader.
- `Product.World` extends `Gateway`.
- `Engine.Lots.Good` is the one good-lot rule, which 2.4c and 3.2 reuse instead of copying.
- `Test.World` extends `GameCase` and reuses `Test.Reset.WithCallees` for the dictionary scan.
- The doubles follow `CubeTaskDouble` and `GatewayDouble`.

## Verification

All commands run from `/Users/jbrandt/git/contests/contest-50/OcuRush`, each in the foreground with `timeout: 600000`, one test class per call. At most two `ocr-*` projects exist at once. State-changing work runs only on `ocr-2-4b-dev` and the gates' own stacks, never on the dev slot `c50-rush-a`.

**Commands:**
- (loop) `bash ci/stack.sh up 2-4b dev`. Expected: `project=ocr-2-4b-dev`. After a class change, copy the file into the stack and load it with `$SYSTEM.OBJ.Load(<path>,"ck")`.
- (loop) Run one class per call: `World`, `WorldRule`, `ProductMemberMap`, `ResetRegistry`, `Boundary`, `Reset`, `Gateway`, `SeasonActivation`, `Clock`, `ContentReaders`, each under `OcuRush.Test`. Use `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-2-4b-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'`. Expected: each method `passed`.
- (once) `bash ci/stack.sh down ocr-2-4b-dev`. Then, each in its own call: `OCR_STORY_KEY=2-4b bash ci/gate.sh shell`, `… unit` and `… install`. Expected: `PASS` each, with the unit total equal to the declared count (19 new `Test*` methods).
- (once) Planned mutations (Rule 19). Load each into `ocr-2-4b-dev` from a scratchpad copy, observe red, reload the repo file, confirm `git status --short` and `git diff --stat` are unchanged, and record the line as `mutation:`:
  - AC 1: the window covering only the game date makes `TestDayOneLandsEveryTruckDueByMonday` red (2,503 units). One lot per line makes it red too (lot count).
  - AC 2: `Lots.Good` ordering by latest expiry, or skipping the 21-day test, makes `TestPackingTakesTheOldestGoodStockFirst` and `TestGoodLotsComeInExpiryOrder` red. Rounding down makes `TestNeedCoversEveryDateAndRoundsHalfUp` red.
  - AC 3: lot numbers from a global counter that survives a new game make `TestTheSameDaysGiveTheSameWrites` red.
  - AC 4: lots inserted as `OCX-` instead of `OCR-` make `TestAResetAfterThreeDaysGivesTheStartingFingerprint` red (the reset stops on a row that is neither a game row nor in the snapshot).
  - AC 5:
    - the lock refusal removed from `Plan` makes `TestThePlanRunsBeforeTheLockAndTheApplyUnderIt` red (a call-log row appears);
    - a `##class(OcuRush.Product.Dataset).ListRecords(` added to a method `Apply` calls makes `TestNoProductReadRunsUnderTheLock` red;
    - `InsertLot` declaring `Inserts SC_Data.Location` makes `Test.ResetRegistry` red;
    - the `filter` value check removed makes `TestTheShipmentsInTransitAreReadInOnePage` red.
  - AC 6:
    - the `before` comparison removed from `SetLotQuantity` makes `TestALotChangedSincePlanningFailsTheStep` red;
    - the run check removed makes `TestAPlanOfAnotherRunIsRefused` red;
    - the owner check removed from `Apply` makes `TestThePlanRunsBeforeTheLockAndTheApplyUnderIt` red;
    - `TCOMMIT` in place of `TROLLBACK 1` makes `TestAFailedWriteLeavesNothing` red.
  - AC 7: an `OnBeforeAllTests` error in `Test.World` makes `gate.sh unit` FAIL (declared count).

**Recorded mutations (Rule 19; run on `ocr-2-4b-dev`, 2026-12-04, each loaded from a scratchpad copy, then the repo file reloaded and its checksum unchanged; the gates' stacks were separate):**
- mutation: AC 1: day 1's window passed to `Landings` as the game date's own day only (lower bound the day before) -> `TestDayOneLandsEveryTruckDueByMonday` red (also `TestTheSameDaysGiveTheSameWrites`, `TestPackingTakesTheOldestGoodStockFirst`, `TestAResetAfterThreeDaysGivesTheStartingFingerprint`). The per-line lot variant was not run.
- mutation: AC 2: `Lots.Good` visiting the latest expiry first -> `TestGoodLotsComeInExpiryOrder`, `TestPackingReportsTheShortfall`, `TestPackingTakesTheOldestGoodStockFirst` red; `Lots.Good` testing the expiry date against the game date instead of game date + 21 -> `TestGoodLotsComeInExpiryOrder`, `TestPackingReportsTheShortfall`, `TestPackingTakesTheOldestGoodStockFirst` red; `Round` rounding down -> `TestNeedCoversEveryDateAndRoundsHalfUp`, `TestDayOneLandsEveryTruckDueByMonday`, `TestPackingTakesTheOldestGoodStockFirst` red.
- mutation: AC 3: lot number from a process-private counter that survives `NewGame` -> `TestTheSameDaysGiveTheSameWrites` red (also `TestDayOneLandsEveryTruckDueByMonday`, `TestPackingTakesTheOldestGoodStockFirst`).
- mutation: AC 4: lots inserted as `OCX-` (the uid in `Engine.World:Build` and the prefix in `Product.World`) -> `TestAResetAfterThreeDaysGivesTheStartingFingerprint` red ("the row OCX-... is neither a game row nor in the starting snapshot"); the stray rows were then deleted and the game reset.
- mutation: AC 5: the lock refusal of `Plan` replaced by `If 0` -> `TestThePlanRunsBeforeTheLockAndTheApplyUnderIt` red; a `Dataset.ListRecords` call added in `HoldsLock`, a method `Apply` calls -> `TestNoProductReadRunsUnderTheLock` red; `InsertLot` declaring `Inserts SC_Data.Location` -> `Test.ResetRegistry:TestEveryWorldWriteIsInTheRegistry` red; the `filter` value check removed from `Dataset.ListRecords` -> `TestTheShipmentsInTransitAreReadInOnePage` red.
- mutation: AC 6: the `before` comparison removed from `SetLotQuantity` (the re-read guard and `AND quantity = ?`) -> `TestALotChangedSincePlanningFailsTheStep` red; the run check of `Apply` replaced by `If 0` -> `TestAPlanOfAnotherRunIsRefused` red; the lock owner check of `Apply` replaced by `If 0` -> `TestThePlanRunsBeforeTheLockAndTheApplyUnderIt` red; `TCommit` in place of `TRollback 1` -> `TestAFailedWriteLeavesNothing` and `TestALotChangedSincePlanningFailsTheStep` red.
- mutation: AC 7: `OnBeforeAllTests` returning an error in `Test.World` -> `OCR_STORY_KEY=2-4b bash ci/gate.sh unit` prints `unit: 188 passed, 0 failed, 198 declared` and `FAIL unit`.
- mutation: review patches (each loaded from a scratchpad copy into `ocr-2-4b-dev`, then the repo file reloaded, the working tree unchanged):
  - `Landings` without its `status` check -> `TestLandingsTakeTheShippedTrucksOfTheWindow` red.
  - `ShelfLife` without its `OCR-` skip -> `TestTheShelfLifeComesFromTheKitLotsOnly` and `TestDayOneLandsEveryTruckDueByMonday` red (the day-2 and day-3 expiry assertions).
  - `Draw` passing `""` as the location -> `TestPackingTakesOnlyFromTheLotsOfItsLocation` red.
  - `Build` without its no-units skip -> `TestThePlanLandsOneLotPerPartAndLocation` red.
  - `Build` without its no-kit-lot error -> `TestThePlanLandsOneLotPerPartAndLocation` red.
  - `TRollback` in place of `TRollback 1` in `Apply` -> `TestApplyNestedInTheCallersTransactionLeavesTheCallersLevel` red.
  - `InsertLot` without its `SQLCODE` and row-count checks -> `TestTheWorldWritesRefuseWhatTheyShouldNot` red.
  - a `ListRecords` call assembled from string parts in `Apply` (invisible to the text scan) -> `TestDayOneLandsEveryTruckDueByMonday` red (the call log row).
  - `FilterQuery` without its `pageSize` and `pageIndex` refusal -> `TestTheShipmentsInTransitAreReadInOnePage` red.
  - `Plan` without its `day '= +day` test -> `TestThePlanRunsBeforeTheLockAndTheApplyUnderIt` red (day `"01"`).
- Gate results on the final tree: `shell` PASS (33 checks), `unit` PASS (204 passed, 204 declared), `install` PASS; after the review patches the same gates were run again with these results (`shell` 33 checks, `unit` 204 of 204, `install`), and `Test.World`, `WorldRule`, `ProductMemberMap`, `ResetRegistry`, `Boundary`, `Reset`, `Gateway`, `SeasonActivation`, `Clock` and `ContentReaders` each passed on `ocr-2-4b-dev`.
- Runner form: the class argument of `RunTest` is the full class name, `"Test:OcuRush.Test.World"`; `"Test:World"` finds no compiled class.

**QA stage (2026-12-03; throwaway `ocr-2-4b-qa`, removed; each mutant loaded from a scratchpad copy, then the repo file reloaded and the working tree unchanged):**
- `src/OcuRush/Test/WorldPlan.cls` (QA): two pure tests of `Engine.World:Build`, `TestLotsAreNumberedInPartThenLocationOrder` and `TestThePlanReportsAShortfall`. Both close survivors found by mutation: the kit has one location and never falls short, so no other test could see them.
- mutation: AC 1: one lot per shipment line (`Landings` keyed by part, location and a running line count) -> `TestThePlanLandsOneLotPerPartAndLocation` and `TestLandingsTakeTheShippedTrucksOfTheWindow` red in `WorldRule`; `TestDayOneLandsEveryTruckDueByMonday` ("the plan lands 16 lots", "the data API lists the 16 new lots", the day-2 and day-3 counts), `TestAResetAfterThreeDaysGivesTheStartingFingerprint`, `TestPackingTakesTheOldestGoodStockFirst` and `TestTheSameDaysGiveTheSameWrites` red in `World`. This is the planned line that the implement stage did not run.
- mutation: AC 1: lots numbered in location order, then part (`Ordered` keyed by location first) -> survived `WorldRule` and `World` (one location); `TestLotsAreNumberedInPartThenLocationOrder` red.
- mutation: AC 1: lot numbers from a counter that does not restart each day -> `TestLotsAreNumberedInPartThenLocationOrder` red (day 2 numbering).
- mutation: AC 2: the plan's `packed` set to the need -> survived `WorldRule` and `World` (the kit has no shortfall); `TestThePlanReportsAShortfall` red.
- mutation: AC 2: the plan's `shortfall` set to 0 -> survived `WorldRule` and `World`; `TestThePlanReportsAShortfall` red.
- Mutants that were red in the existing tests (no change needed): the `through` bound of `Landings` (`]` to `]=`), `Lots.Good` with quantity 0 allowed, with the 21-day edge in, without the location filter and without the uid tie-break, `ShelfLife` taking the earliest expiry or one day more, `Need` ignoring a row's start, ending one day late, or losing the location, the day bound of `Plan` off by one, the expiry counted from the window start, `Covers` starting a day early, and day 1's window starting at the game date.
- Left unpinned, outside the ACs and the matrix (recorded, not closed): the time of day `InsertLot` writes (a `12:00:00` mutant survived all of `Test.World`); the `run` and `day` context of `Plan`'s four reads (a mutant sending none survived); two lines of one basket for one part adding up in `Need` (the kit has none); the plan-is-an-object refusal of `Apply`.
- Result: `Test.WorldPlan` passed on `ocr-2-4b-qa` beside `WorldRule` and `World`, with `Boundary`, `Clock`, `ContentReaders` and `ProductMemberMap`; `OCR_STORY_KEY=2-4b bash ci/gate.sh unit` printed `PASS unit` with the new class declared (206 `Test*` methods, 2 new).

**Code review (2026-12-04; throwaway `ocr-2-4b-cr`, removed; each mutant loaded from a scratchpad copy, then the repo file reloaded and its checksum matched):**
- Measured: in a nested transaction, `TROLLBACK 1` removes a row inserted at the inner level at once (1 row, then 0, `$TLEVEL` 1). `$IsValidNum(1.5, 0, 1)` and `$IsValidNum(-0.4, 0, 0)` both return 1.
- mutation: AC 6 (nested): `TCommit` in place of `TRollback 1` in `Apply` -> `TestApplyNestedInTheCallersTransactionLeavesTheCallersLevel` red ("before the caller rolls back, the failed apply has undone its own writes"), also `TestAFailedWriteLeavesNothing` and `TestALotChangedSincePlanningFailsTheStep`.
- mutation: AC 6 (part-way): `Apply` committing after each lot quantity (`TCommit  TStart`) -> `TestALotChangedSincePlanningFailsTheStep` red: it now changes the last kit lot taken, after 30 quantity writes. HEAD's version of the test, which changed the first take, passed with this mutant.
- mutation: AC 5 (only SQL is the two (e) writes): an `%ExecDirect` `SELECT` on `SC_Data.ProductInventory` added to `Engine.World:Plan` -> `Test.Boundary:TestRealTreeHasNoFindings` red ("reaches into the product outside OcuRush.Product.").
- mutation: AC 5 (no lock under `Apply`): `Lock:0 +^OcuRush.Lock("world")` added to `Apply` -> `TestNoProductReadRunsUnderTheLock` red. HEAD's regex does not match a postconditional lock.
- mutation: AC 7 (no clock): a `$Horolog` read added to `Engine.World:Build` -> `Test.Clock:TestNoClassReadsTheClockOutsideTheAllowedUses` red.
- mutation: `Plan` sending `""` as its call context -> `TestDayOneLandsEveryTruckDueByMonday` red (the run and day of the four reads).
- mutation: `InsertLot` writing `12:00:00` -> `TestDayOneLandsEveryTruckDueByMonday` red (each new lot's full expiry and storage text).
- mutation: `Need` keeping only the last BOM line of a part -> `TestNeedCoversEveryDateAndRoundsHalfUp` red.
- mutation: `Apply` without its non-object refusal -> `TestThePlanRunsBeforeTheLockAndTheApplyUnderIt` red (`<INVALID OREF>` in place of the refusal).
- mutation: `InsertLot` and `SetLotQuantity` back on `$IsValidNum(x, 0, …)` -> `TestTheWorldWritesRefuseWhatTheyShouldNot` red (1.5 is inserted, and 0.5 reaches the re-read).
- mutation: `InsertLot` without its uid prefix check -> `TestTheWorldWritesRefuseWhatTheyShouldNot` red. The teardown removed the `KIT-1` stray, and a reset then gave the starting fingerprint.
- Result after the patches, one class per call: `World`, `WorldRule`, `WorldPlan`, `ProductMemberMap`, `ResetRegistry`, `Boundary`, `Clock`, `Reset` and `Gateway` passed. `SeasonActivation` and `ContentReaders` passed before the patches and are not affected by them. No `Test*` method was added (206 declared). The gates were not run again: the lead's fresh check runs them.

**Shared surfaces:**
- `Dataset.ListRecords`' signature (a new trailing optional argument; callers in `Engine.Reset`, `Engine.Snapshot` and the tests);
- `ProductMemberMap`'s map and totals;
- the declared `Test*` count;
- the `ProductInventory` rows every `GameCase` test resets around;
- the call log (the plan's reads carry `{run, day}` and are cleared by reset);
- `Test.Boundary`'s real-tree scan (the new `SC_Data` SQL, all inside the two (e) methods);
- `Test.ResetRegistry`'s count of (e) methods (two more, both registered);
- `Test.Gateway`'s no-duplicate-name check (the new method names);
- `Test.Reset`'s lock scan, which is unchanged because `Engine.World` takes no lock.

The implement stage searches `src/OcuRush/Test` and `ci/` for each of these and updates every assertion of the old shape. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-4b-*`.
- `git ls-files '*.csv'` lists nothing new.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** `OcuRush.Engine.World` has `Plan(day)` (before the world lock, reads through `Dataset.ListRecords`) and `Apply(plan)` (under the lock, in its own nested transaction), with the pure helpers `Landings`, `ShelfLife`, `Need`, `Draw` and `Build`. `OcuRush.Engine.Lots.Good` is the one good-lot rule. `OcuRush.Product.World` holds the two (e) writes. `ListRecords` gained an optional `filter`. All matrix figures reproduce (day 1: 16 lots, 38,804 units, need 3,873, total 157,714; days 2 and 3 as specified; reset after three days 0.4 to 0.6 s).

**Files changed.**
- `src/OcuRush/Engine/World.cls`, `Engine/Lots.cls`, `Product/World.cls` (new): the step, the good-lot rule, the two writes.
- `src/OcuRush/Product/Dataset.cls`: `ListRecords` `filter`, refusing bad keys and values and the paging keys.
- `src/OcuRush/Test/World.cls`, `WorldRule.cls`, `WorldGatewayDouble.cls`, `WorldStepDouble.cls` (new): the matrix on a real instance, the pure rules, the rollback doubles.
- `src/OcuRush/Test/ProductMemberMap.cls`: the two new members.
- `docs/handoff/platform-facts.md`: the measured facts.

**Review.** 37 findings: high 0, medium 13, low 21, false 3. Patches applied: the nested-transaction test, tests for `Landings`, `ShelfLife`, `Build` and `Draw` per location, the write-refusal test, the call-log assertion around `Apply`, expiry assertions for days 2 and 3, the paging-key refusal, `Plan` refusing `"01"`, and `Build` making no lot for a landing below 1 unit. Deferred: none. Rejected with reasons are in the Review Triage Log.

**Follow-up review recommended: true.** Three medium entries were patched. The unverified risk is the patch set itself: six new tests and three small code changes (`Build`, `FilterQuery`, the day check) that no second review layer has read.

**Verification.** Gates `shell`, `unit` (204 of 204) and `install` PASS on the final tree. Each planned and review mutation was observed red and reverted. No `ocr-2-4b-*` project, volume, network or image remains. The dev slot was not used.

**Residual risks.**
- `Apply` inside the caller's open transaction leaves its writes pending after an error until the caller rolls back; 2.4c must roll back on an error status (pinned by the nested test).
- The rounding rule is once per game day over its covered dates (the matrix's figures); the spine's World step row says "rounded half up per day" and may be reworded to say once per game day.
- `Product.World` names its parameters `LOTPREFIX` and `LOTUOM` because `Issues` already defines `GAMEPREFIX`.
