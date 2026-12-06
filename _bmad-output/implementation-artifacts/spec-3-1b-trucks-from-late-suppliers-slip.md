---
title: 'Story 3.1b: Trucks from late suppliers slip'
type: 'feature'
created: '2026-12-05'
status: 'done'
baseline_revision: 'a7a68d8b59831cf50f59c207ffcfc97bcfdac06a'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-1-the-supplier-on-time-kpi-task-1.md'
warnings: [oversized]
deferred:
  - summary: >-
      A failed task-1 KPI or supplier read inside World.Plan is not covered by a test.
    evidence: |-
      Plan makes its REST reads through classes it names directly, so a test would need a seam that does not exist.
      The line is the same $$$ThrowOnError as the four sibling reads, none of which has a failure test either.
    location: >-
      src/OcuRush/Engine/World.cls Plan
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Every truck lands on its estimated date, whatever its supplier's record. The task-1 KPI exists (3.1) but decides nothing, although AD-14 says the day step uses it to decide which trucks slip. DW-8 also asks which source of late trucks wins: the KPI threshold (AD-14) or the season design's late trucks (AD-4, Story 6.1).

**Approach:** One rule (DW-8). The season's design names the trucks that may run late (`design.lateTrucks`). The season's rules give the threshold and how far a truck slips (`rules.slip`). On each game day, the day step reads the task-1 KPI before the world lock. A named truck due that day slips when its supplier's share is under the threshold. A slip writes the product's `updatedEta` for that truck through a new (e) method, so the existing window rule lands the truck on its new day. A truck slips at most once.

## Boundaries & Constraints

**Always:**
- AD-1: the slip write is one typed (e) method, `OcuRush.Product.World.SlipShipment`, declaring `Writes SC_Data.SupplyShipment: updatedEta`. The KPI and supplier reads are documented REST, made in `World.Plan` before the world lock. The reset's restore stays `PATCH` through the data API.
- AD-19: the slip decision and the new time come only from the KPI's answer, the season's rules and design, the game dates and the truck's ETA. No clock read and no random draw.
- Day 0 equals the kit: the design's late trucks change no generated file and write nothing at activation.
- Assertion messages carry codes, uids and counts only. Credentials are checked only through `Gateway.SecretIn`.
- Extend the siblings named under Design Notes; do not copy them.

**Never:**
- The supplier detector, kind KPI, scene, slots or verbs (3.1c). No `RushEvent` row.
- A change to `OcuRushPlayer`, a new AD-1 letter, or a REST or cube call under the world lock.
- A write of `estimatedTimeOfArrival`, `hoursDelayed` or any shipment column other than `updatedEta` (plus 3.1's landing columns).
- Slipping a truck the design does not name, or a truck that already has an `updatedEta`.
- A change to the fingerprint's shape, to `docs/api.md`, or to any number the PRD or epics state as a target (AD-17's 1 s reset, 2 s advance).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Named, supplier under threshold | Named truck, `Shipped`, no `updatedEta`, due in day *d*'s window; KPI `value` < `threshold` | In `plan.slips`, not in `arrivals`/`landed`. Apply writes `updatedEta` = day *d*'s date + `days` at the ETA's time of day (`YYYY-MM-DDTHH:MM:SSZ`) | none |
| Named, supplier at or above | Same, `value` ≥ `threshold` | Lands as before | none |
| Not named | Any supplier | Lands as before | none |
| Overdue named truck | Day 1, ETA before day 0, supplier under | `updatedEta` = day 1's date + `days`, not the ETA + `days` | none |
| Already slipped | `updatedEta` set | Never slips again. It lands on the game day whose window holds the date of `updatedEta`, with `arrivedAt` = `updatedEta` | none |
| Slip past the season | `updatedEta` after the last day | Stays in transit to the season's end | none |
| No share | The supplier has no KPI entry or no supplier record | Does not slip | none |
| Nothing named due | No named truck without `updatedEta` is in the window | No KPI or supplier read; `slips` is `[]` | none |
| KPI read fails | A named truck is due; the product errors | `Plan` returns the error; nothing written | the advance fails as for any Plan read |
| `SlipShipment` refused | Uid missing, not `Shipped`, already has `updatedEta`, or bad time | Error naming the truck; nothing written; Apply rolls back its level | Apply returns the error |
| No slip rule | `rules.slip` absent (or `lateTrucks` empty) | No slip, no extra read (today's behavior) | none |
| Bad content | `threshold` outside 1-100, `days` < 1, empty or duplicate `shipment`, `lateTrucks` without `rules.slip`, a `shipment` that is not a kit truck in transit | Loader fault with file and JSON path; the generator refuses an unknown or delivered uid and writes nothing | activation fails |

</intent-contract>

## Code Map

- `content/fixture-3day/season.json` -- add, as the last keys, `design.lateTrucks` with the four uids under Design Notes and `rules.slip` `{"threshold": 89, "days": 1}`.
- **New** `src/OcuRush/Content/Slip.cls` (shaped like `Content/Forecast.cls`): `threshold` `%Integer(MINVAL=1, MAXVAL=100)` Required, and `days` `%Integer(MINVAL=1)` Required.
- **New** `src/OcuRush/Content/LateTruck.cls`: `shipment` `%String(MAXLEN=64)` Required.
- `src/OcuRush/Content/Rules.cls` -- `slip As OcuRush.Content.Slip` (optional), placed after `maxScenesPerDay`.
- `src/OcuRush/Content/Design.cls` -- `lateTrucks As list Of OcuRush.Content.LateTruck` (optional), placed after `forecasts`.
- `src/OcuRush/Content/Loader.cls` -- `CheckSeason` (forecast check at l.581-591): add the semantic checks: a `shipment` listed twice, and `lateTrucks` non-empty with no `rules.slip`. Each fault carries its path, for example `$.design.lateTrucks[1].shipment`. Shape checks (range, required) come from the schema walker. Update the class doc's check list (l.21).
- `src/OcuRush/Season/Generator.cls` `Write` (Python, l.43-147) -- after the forecast loop, check each `design.lateTrucks[n].shipment`. It must be the first-column uid of a row of `supplyShipments.csv` whose `Status` column (found by its header name) is `Shipped`. Otherwise `fail("design.lateTrucks[n].shipment <uid> is not a supply shipment in transit in the kit.")`. Generate no row for late trucks. Update the class doc l.7-9.
- `src/OcuRush/Engine/Suppliers.cls` -- add `OnTimeById(Output shares, context = "") As %Status`. It calls `OnTime`, then `Dataset.ListRecords("suppliers", …, context)`, and returns `{<supplier uid>: {name, value, onTime, delivered}}`. It errors when a KPI label matches no supplier name, or matches two. Measured record keys: `uid` and `name`. Update the class doc.
- `src/OcuRush/Engine/World.cls`:
  - `Plan` l.40-66: after the shipments read, when `tSeason.rules.slip` is an object and `design.lateTrucks` is non-empty, build the named set. Only when `..Due(…)` finds a named truck in the window, call `Suppliers.OnTimeById(.tShares, tContext)`, before demand, BOM and stock. Pass `slip = {threshold, days, trucks: {uid: 1}, shares}` to `Build`.
  - `Build` l.96-131: add a trailing optional argument `slip As %DynamicObject = ""`. Compute `tSlips = ..Slips(…)` first. Pass `Landings` and `Arrivals` only the shipments that do not slip. Return `slips` (`[]` when none).
  - New pure `Due(shipments, bound, through, trucks)`: the named, `Shipped`, no-`updatedEta` shipments in the window.
  - New pure `Slips(shipments, bound, date, slip)`: one `{uid, supplierId, supplier, eta, updatedEta, value, onTime, delivered}` per slipping truck, in uid order.
  - New private `Eta(shipment)`: `updatedEta` when present, else `estimatedTimeOfArrival`. `InWindow` l.222-230 and `Arrivals` l.236-262 use it, so a slipped truck lands at its `updatedEta`.
  - `Apply` l.138-178: after the arrivals and before the takes, call `$ClassMethod(..#GATEWAY, "SlipShipment", uid, updatedEta)` for each `plan.%Get("slips")` entry. Skip this when the key is absent.
  - Rewrite the class doc l.1-21 (slips step, the extra reads, the new write).
- `src/OcuRush/Product/World.cls` -- new `SlipShipment(uid, updatedEta)`, shaped like `LandShipment` l.181-214:
  - It validates the time like `LandShipment`.
  - In the same method, it runs `SELECT status, updatedEta … WHERE uid = ?`. It refuses a missing row, a row that is not `Shipped` (any case), and a row whose `updatedEta` is not null.
  - It runs `UPDATE SC_Data.SupplyShipment SET updatedEta = ? WHERE uid = ? AND status = ? AND updatedEta IS NULL` and checks `SQLCODE` and 1 row.
  - Doc lines: "Exception (e)" and `Writes SC_Data.SupplyShipment: updatedEta`. Update the class doc l.1-7.
- `src/OcuRush/Engine/ResetRegistry.cls` -- the `SupplyShipment` entry's `columns` become `["status", "actualTimeOfArrival", "updatedEta"]`. The scope is unchanged.
  - No other change is needed in `Snapshot.Kept`, `Reset.RestoreTable` or `Differs`. They already keep an absent column as null, patch a differing in-scope row, and patch back a row that left the scope. The signature change makes `ActivateSeason` retake the snapshot.
- `src/OcuRush/Product/Security.cls` l.42 `ENGINEGRANTS` -- `SELECT (uid, status, updatedEta) ON SC_Data.SupplyShipment;UPDATE (status, actualTimeOfArrival, updatedEta) ON SC_Data.SupplyShipment`. Update its doc.
- `docs/handoff/platform-facts.md` -- add a "Supply shipment slips (measured, Story 3.1b)" section with the plan-stage measurements under Design Notes.
- `content/fixture-3day/playthrough.json` -- rewritten by the content gate. The season hash changes, and `rows.SC_Data.SupplyShipment` goes 7 → 8. Commit it.
- Read-only:
  - `Engine/Advance.cls` l.97: `Plan` runs before the lock, and `summary.world` carries `slips`.
  - `Engine/Reset.cls` l.167-271 (restore paths), `Engine/Snapshot.cls` l.55-67 (`Kept`).
  - `Season/Active.cls` `Copy`.
  - `Install/Installer.cls` l.334-337: the design goes to the generator.
- Shared-surface tests (updated in place; search `src/OcuRush/Test` for `89, 8, 6`, `"89,8,6"`, `21,13,7`, `1764`, `1770`, `103`, `OwnNames`, `LandShipment`, `ENGINEGRANTS`):
  - `Test/SupplierOnTime.cls`:
    - `INTRANSIT` l.15 → `21,14,8`;
    - the landed list l.124 → `89, 7, 6`;
    - the docs at l.106 and l.177.
  - `Test/SupplierOnTimeGame.cls`:
    - `LANDED` l.20 → `89,7,6`;
    - delivered totals in the docs at l.135-137 and l.186: 1756, 1763, 1769;
    - `ShippedMap` l.42 also keeps each truck's `updatedEta`.
  - `Test/World.cls`:
    - `TestDayOneLandsEveryTruckDueByMonday` l.166: the expected call-log reads add the KPI read and `GET suppliers`, in `Plan`'s order. Arrivals stay 89 and in transit 21.
    - l.393: the 21 trucks in transit after day 1 are still all dated after Monday. No day-1 slip.
    - l.339 doc: 103 → 102.
    - l.645-646: `OwnNames` and `tDeclared` gain `SlipShipment` with its declaration.
  - `Test/Reset.cls` l.558-569: 103 → 102.
  - `Test/ProductMemberMap.cls`:
    - l.34 `World` gains `SlipShipment`;
    - l.88: 75 → 76;
    - the class doc.
  - `Test/WebApps.cls` l.135-138: add `TABLE SC_Data.SupplyShipment.updatedEta SELECT` and `… UPDATE`.
  - `Test/ContentLoader.cls` `TestFixtureIsAccepted` l.447: assert the slip rule `89|1` and the four late-truck uids in order.

## Tasks & Acceptance

**Execution** (in this order):
- `src/OcuRush/Content/Slip.cls`, `LateTruck.cls` (new), `Rules.cls`, `Design.cls`, `Loader.cls` -- schema and checks -- AC 7.
- `src/OcuRush/Season/Generator.cls` -- the late-truck check -- AC 7.
- `content/fixture-3day/season.json` -- the fixture's slip rule and late trucks -- AC 1, 2.
- `src/OcuRush/Engine/Suppliers.cls` -- `OnTimeById` -- AC 1.
- `src/OcuRush/Product/World.cls`, `src/OcuRush/Engine/ResetRegistry.cls`, `src/OcuRush/Product/Security.cls` -- `SlipShipment`, the registry column, the grants -- AC 4, 5, 6.
- `src/OcuRush/Engine/World.cls` -- `Due`, `Slips`, `Eta`, `Plan`, `Build`, `Apply`, docs -- AC 1, 2, 3.
- Shared-surface tests (Code Map) -- updated to the new shapes and counts.
- Tests. New `Test*` methods, so the declared count becomes 440 + 10 = 450:
  - **New** `src/OcuRush/Test/Slip.cls` (extends `Test.GameCase`):
    - `TestTheDayStepSlipsTheNamedTrucksOfSuppliersUnderTheThreshold`: in-process `Test.AdvanceDouble.Advance` for days 1-3. Before each day, read `Suppliers.OnTimeById`. It checks:
      - each day's `world.slips` holds exactly the uids under Design Notes, each with that day's `value`;
      - the named trucks that were kept are in that day's arrivals, and the unnamed trucks of suppliers under the threshold land;
      - `822ba292…` reads `updatedEta` `2026-12-16T09:00:00Z` after day 2. On day 3 it is `Delivered` with `actualTimeOfArrival` at that time, although Cocoa Ridge is still under 89;
      - `deb80f67…` is still `Shipped` with `updatedEta` `2026-12-17T09:00:00Z` at the end;
      - landed 89, 7, 6; in transit 21, 14, 8; delivered totals 1756, 1763, 1769;
      - Cocoa Ridge's on-time count does not rise for `822ba292…` (it arrived 24 h after the requested time).
    - `TestAResetPutsTheSlippedTrucksBack`: after the three days, `Reset`. 110 trucks are in transit, none lists `updatedEta`, and the fingerprint equals `Starting()`.
  - `src/OcuRush/Test/WorldRule.cls`:
    - `TestANamedTruckSlipsOnlyWhenItsSupplierIsUnderTheThreshold`: pure `Build` on inline shipments and shares. It covers every slip row of the Matrix: under, at, not named, overdue, already slipped, no share, `days` 2.
    - `TestASlippedTruckLandsOnItsUpdatedEta`: the window and `arrivedAt` follow `updatedEta`, on a later day and past the season.
  - `src/OcuRush/Test/World.cls`:
    - `TestASlipIsWrittenOnceAndOnlyToATruckInTransit`: `SlipShipment` refuses a `Delivered` kit row, a missing uid, an already-slipped truck and a bad time, and the record is unchanged (read through `Dataset.GetRecord`). The first slip of a truck in transit succeeds, and the test resets after.
    - `TestAFailedWriteLeavesNoSlip`: day 1 applied normally, then day 2 through `Test.WorldStepDouble`, which fails at a take after the slip. `822ba292…` lists no `updatedEta`.
  - `src/OcuRush/Test/SupplierOnTime.cls` `TestTheSharesByIdNameEverySupplier`: 6 entries keyed `SUP-0001` … `SUP-0006`, whose names and counts equal `OnTime`'s.
  - `src/OcuRush/Test/Generator.cls`:
    - `TestRefusesALateTruckNotInTransit`: a `Delivered` kit uid and an unknown uid are each refused, naming the field, and nothing is written.
    - `TestLateTrucksChangeNoFile`: the fixture design with and without `lateTrucks` gives the same `dataset` hash.
  - `src/OcuRush/Test/ContentLoader.cls` `TestTheSlipRuleAndTheLateTrucksAreChecked`: inline seasons with a threshold of 0 and of 101, `days` 0, an empty `shipment`, a duplicate `shipment`, and `lateTrucks` without `rules.slip`. Each gives its fault, with file and path.
  - Extend in place:
    - `SupplierOnTimeGame:TestAGameOverHttp…` also asserts the two slips from the product's records, and that roles after the game equal roles before (AC 4).
    - `SupplierOnTimeGame:TestTwoGamesInARow…` also compares each day's in-transit `updatedEta` map (AC 3).
- `docs/handoff/platform-facts.md` -- the measured facts.

**Acceptance Criteria:**
- AC 1 (Story AC; DW-8; AD-14, AD-4): Given `fixture-3day` with threshold 89 and four named trucks, when days 1 to 3 advance, then each day's slips are exactly the named trucks due that day whose supplier's KPI value (read before the day) is under 89:
  - day 1: none. Cocoa Ridge is at 90, so `f4d42743…` lands;
  - day 2: `822ba292…` (Cocoa Ridge 87). `70a70c59…` (Ribbon & Box 97) lands;
  - day 3: `deb80f67…` (Prairie Crunch 61);
  - every unnamed truck lands as in 3.1.

  (`Slip:TestTheDayStep…`, `WorldRule:TestANamedTruck…`)
- AC 2 (the season's rule): Given a slipped truck, when the days go on, then:
  - it holds `updatedEta` = its due day's date + `days`, at its ETA's time of day;
  - it lands on the game day that covers that date, at that time, and never slips twice;
  - a slip past the last day stays in transit;
  - landed 89, 7, 6; in transit 21, 14, 8.

  (`Slip:TestTheDayStep…`, `WorldRule:TestASlippedTruck…`)
- AC 3 (AD-19): Given the same season and choices, when two games are played in a row, then the same trucks slip to the same times with the same figures; `Clock` and `Boundary` pass. (`SupplierOnTimeGame:TestTwoGames…`, `Clock`)
- AC 4 (AD-13, U-22; real HTTP; Integration AC, Rule 1): Given the unprivileged web user, when it plays the three days through the routes, then `World.Plan` reads `Suppliers.OnTimeById`, and the slips are written through the engine role and are seen in the product's shipment records. Roles after the game equal roles before. (`SupplierOnTimeGame:TestAGameOverHttp…`)
- AC 5 (AD-5): Given a game with slips, when it is reset or a new game starts, then every truck is in transit with no `updatedEta`, and the fingerprint equals the start. (`Slip:TestAResetPuts…`, `SupplierOnTimeGame`, the play-through's fingerprint after every reset)
- AC 6 (AD-1 (e)): Given a truck that is missing, not in transit or already slipped, when `SlipShipment` runs, then it writes nothing and errors. A failed Apply leaves no slip. `CheckDeclarations` and the letter test pass. (`World` ×2, `ResetRegistry`, `ProductMemberMap`)
- AC 7 (AD-4, AD-6): Given a season with a bad slip rule or bad late trucks, when it is loaded or activated, then the loader or the generator refuses it, naming the field. Given valid late trucks, the dataset is byte-identical to the same design without them, and `SeasonActivation:TestDayZeroOnTimeSharesEqualTheKit` still passes. (`ContentLoader`, `Generator` ×2, `SeasonActivation`)
- AC 8 (AD-7, AD-17): Given the story's tree on fresh `ocr-3-1b-*` stacks, when the unit gate (with `Boundary` and `Clock`), the shell suites and `ci/content-gate.sh <stack> fixture-3day` run, then all pass. The play-through's `reset` maximum is recorded under Verification. `playthrough.json` is committed with `rows.SC_Data.SupplyShipment` 8.

### Review Findings

Code review 2026-12-05/06 (`bmad-code-review`, tier full, model policy full-opus; layers Blind Hunter, Edge Case Hunter, Verification Gap, Acceptance Auditor; baseline `a7a68d8`, HEAD `e7289fd` plus QA's uncommitted tests). 39 layer findings: 13 entries (high 0, medium 4, low 9), 14 rejected. No AD mismatch; every U-48 ruled item matches.

- [x] [Review][Patch] (medium; fix-risk low; in-story) `Test.World`'s multi-day tests depended on the product's once-a-minute `SynchCube` (which syncs `SupplyShipmentCube`, seen on slot A): a sync between day 1 and day 2 makes Cocoa Ridge 87, so day 2 slips its truck and the asserted `10|3880` breaks. `ThreeDays` and `TestDayOneLands...` now sync after each day, as the advance's phase 2 does; day 2 `1|9|3630|1391`, day 3 `1|7|2250|1093` [src/OcuRush/Test/World.cls]
- [x] [Review][Patch] (medium; low; in-story) Matrix "Overdue named truck" was pinned only through `Build`; `Plan`'s own day-1 gate was not. New `Slip:TestAnOverdueNamedTruckSlipsOnDayOne` [src/OcuRush/Test/Slip.cls]
- [x] [Review][Patch] (medium, Rule 2; low; in-story) Near-copy test helpers: `Slip.Reads` copied `World.ReadsSince`, and the in-transit `updatedEta` count was written out four times beside `Slip.Slipped`. `ReadsSince` moved to `ScratchCase`; `Slip.DayOneReads` builds the expected read list once; every count calls `Slip.Slipped` [src/OcuRush/Test/ScratchCase.cls, Slip.cls, World.cls, SupplierOnTimeGame.cls]
- [x] [Review][Patch] (low; low; in-story) DW-122's supplier half: `KeyByUid`'s refusal of an empty supplier list (what keeps a failed supplier read fail-closed) was unpinned; now asserted [src/OcuRush/Test/SupplierOnTime.cls]
- [x] [Review][Patch] (low; low; in-story) The no-read check slipped all four named trucks, so `Plan`'s window was unpinned; it now slips only the day-1 truck [src/OcuRush/Test/World.cls]
- [x] [Review][Patch] (low; low; in-story) AC 4's roles check ran on day 1, which writes no slip; the probe now advances day 2 and checks the slip it wrote [src/OcuRush/Test/SupplierOnTimeGame.cls]
- [x] [Review][Patch] (low; low; in-story) `Slips` doc says "a number"; the guard refused only `""`. Guard is now `$IsValidNum`, with a non-numeric case in `WorldRule` [src/OcuRush/Engine/World.cls:297]
- [x] [Review][Patch] (low; low; in-story) `Slip`'s `tKeptSeen = 2` could not fail; it now counts kept trucks found among the arrivals [src/OcuRush/Test/Slip.cls]
- [x] [Review][Patch] (low; low; in-story) platform-facts: the 3.1 trucks and privileges bullets now note 3.1b's figures; the 15-30 ms figure is labeled an inference; the trucks are named by supplier, not "first/fourth" [docs/handoff/platform-facts.md]
- [x] [Review][Patch] (low; low; in-story) Code docs: `Plan` names the KPI/supplier read and the keying error; `SLIPPED` doc; "first/second named truck" texts; the `WorldRule` doc on a truck not `Shipped`; `SlipShipment` "updated", not "later"; `Test.World`'s class doc lists the ledger write [Engine/World.cls, Product/World.cls, Test/*.cls]
- [x] [Review][Patch] (low, Rule 19; low; in-story) No `mutation:` line for AC 3, AC 6, AC 7's byte-identical clause or AC 8: applied and recorded under Verification
- [x] [Review][Defer] (medium; med; out-of-footprint) An in-place upgrade that runs `Reset(1)` over an older-registry snapshot keeps a slip, since `Differs` walks only the snapshot's keys [src/OcuRush/Engine/Reset.cls:253] -- deferred: same root cause as DW-120 (routed to 5.1); occurrence appended
- [x] [Review][Defer] (low; AD-17) `clickToApplied` max 0.509 s and 0.556 s on fresh stacks (target 0.5 s, limit 1 s); 0.131 s on a warm re-run. The excess is the first, cold click through Epic 2's choice path (breakdown under Verification); no file of that path changed in this story -- deferred: DW-85 occurrence; the choice path and the target are unchanged

Rejected:
- `false` (Edge) an ETA not in `YYYY-MM-DDTHH:MM:SSZ` form makes `SlipShipment` fail under the lock: the data API renders the `%DateTime` in that form (measured, plan stage), and `LandShipment` already depends on it.
- `false` (Edge) the commit says the KPI is read "on each game day": the ruled spine row says "only on a day a named truck is due", which the code does; a commit message cannot be patched.
- `low` (Blind, Acceptance) a KPI label matching no supplier record (the cube's `nullReplacement` "Unknown") fails the day, while the Matrix row "No share" says such a supplier's truck does not slip; the Code Map specifies the error. Not reachable: every kit shipment's supplier has a record, and nothing in the game writes a shipment. wontfix-theoretical; real when a dataset or verb writes a shipment whose `supplierId` has no supplier record (6.1's designed shipments). The error also keeps a failed supplier read fail-closed (DW-122).
- `low` (Blind, Verification Gap) `Unclean()` and the fingerprint cannot see a leftover `updatedEta`: by-design (Design Notes decision 6 names the tests that catch it); a check in `Unclean` would add a REST read to every `GameCase` test start.
- `low` (Blind) QA's two-game HTTP table test overlaps `TestTwoGamesInARow...`: it asserts which named truck lands each day and the 24 h lateness per game, and the class runs in 90 to 112 s, under the 150 s call limit.
- `low` (Blind) fixture uids repeated across test classes: already rejected in the implement triage (pinned fixture data); no new evidence.
- `low` (Acceptance) the slips-before-takes order of `Apply` is not pinned: AC 6 ("a failed Apply leaves no slip") holds in either order; observing the uncommitted slip from the double would need a product read under the lock.
- `low` (Edge) stale shares when phase 2's sync failed for 10 s: needs a failing cube sync and `Settle` opening the day; the product's minute task resyncs; the fix would add a sync to `Plan`.
- `low` (Edge) `rules.slip.days` has no maximum; (Edge, Verification Gap) the generator compares `Shipped` exactly; (Edge) no `Status` header gives a not-in-transit message: each already rejected in the implement triage, no new evidence.
- `low` (Acceptance) the frontmatter `deferred:` entry is stale: the fix edits the spec's intent record; DW-122 carries it.

## Spec Change Log

## Review Triage Log

### 2026-12-05 - Review pass
- verdicts: 27 findings - high 0, medium 9, low 16, false 2, maybe-false 0 (Blind Hunter 10, Edge Case Hunter 9, Verification Gap 8, Intent Alignment 0: its report is descriptive and names no defect)
- findings:
  - `[low]` `patch` Blind: platform-facts "Reset timing" bullet states 103 trucks, 34 lots, 7 in transit - the bullet now says it was measured before the slip rule and gives the new figures.
  - `[false]` `reject` Blind: a slip depends on cube freshness - Advance synchronizes the cubes after each day and `Plan` reads the KPI before the next (Design Notes: "read before the day"); `Test.World` steps with no sync and says so in its doc.
  - `[low]` `patch` Blind: a share with no `value` ("" is under every number in ObjectScript) would slip - `Slips` skips it; `WorldRule:TestANamedTruck...` pins it (mutation M14).
  - `[medium]` `patch` Blind: `OnTimeById`'s no-match and two-match errors untested - keying split out as `KeyByUid`; `SupplierOnTime:TestTheSharesByIdNameEverySupplier` calls it with inline data (mutation M15).
  - `[medium]` `patch` Blind: no `Plan`-level check of "no KPI read when nothing named is due" - `World:TestASlipIsWrittenOnceAndOnlyToATruckInTransit` slips the four named trucks and asserts day 1's plan reads only its four tables (mutation M13).
  - `[low]` `reject` Blind: thin load-time validation (`days` has no MAXVAL; no kit-uid check in the loader; no unknown-field test) - spec-bound: the spec fixes the range, the generator owns the kit check (AC 7), and the schema walker's unknown-field refusal is pinned by the existing loader tests.
  - `[medium]` `patch` Blind: `Generator:TestRefusesALateTruckNotInTransit` took its delivered uid from the live product, which also holds landed trucks after a game - it reads a `Delivered` row of the kit's `supplyShipments.csv` instead. (Its member, the generator's message for a missing Status header, is `reject` low: the kit header is pinned.)
  - `[low]` `reject` Blind: `SlipShipment`'s time checks tested with two bad values only - same `$ZDateH`/`$ZTimeH` pair as `LandShipment`; a calendar-impossible date raises and is caught.
  - `[low]` `reject` Blind: fixture values hard-wired in tests - by design; the fixture is pinned data and the Design Notes table says why 89.
  - `[low]` `reject` Blind: `Due` runs in `Plan` and again in `Slips` - one pure function over the same inputs; the two cannot disagree.
  - `[low]` `patch` Edge: blank share value (same root as the Blind row) - patched there.
  - `[low]` `reject` Edge: `days` without MAXVAL - spec-bound (see above).
  - `[low]` `reject` Edge: `Plan` fails the day when `OnTimeById` fails - spec-bound (Matrix: "KPI read fails"), and the safe behavior.
  - `[low]` `reject` Edge: empty supplier uid or name - theoretical; the product's supplier records carry both.
  - `[low]` `reject` Edge: a fetch error after `%Next()` reads as "not in the product" - same shape as `LandShipment`; the write is not reached and the error names the truck.
  - `[low]` `reject` Edge: generator compares `Shipped` exactly - the kit's literal, and the spec says `Shipped`.
  - `[low]` `reject` Edge: BOM or case in the CSV header - theoretical; the kit file is pinned by hash.
  - `[medium]` `patch` Edge: `playthrough.json` still at the old hash and 7 rows - the content gate run rewrote it (hash `6fffb135...`, `SC_Data.SupplyShipment` 8).
  - `[false]` `reject` Edge: no KPI read on days with nothing due - intended (Design Notes decision 4); now pinned (see M13).
  - `[medium]` `patch` Gap: "no KPI read when nothing is due" unpinned - patched with the Blind row above.
  - `[medium]` `patch` Gap: `OnTimeById` error paths untested - patched with the Blind row above.
  - `[medium]` `defer` Gap: a failed KPI read in `Plan` has no test - `Plan` hardwires its REST reads, so a test needs a new seam; the line is the same `$$$ThrowOnError` as its four sibling reads. In the frontmatter `deferred:` list.
  - `[medium]` `patch` Gap: `Generator` test depends on live game state - patched with the Blind row above.
  - `[low]` `reject` Gap: three generator branches unpinned (value is not a list, shipments file not listed, no Status column) - fail closed; unlikely.
  - `[medium]` `patch` Gap: `playthrough.json` not in the diff - rewritten by the content gate.
  - `[low]` `patch` Gap: doc comments of `Landings`, `InWindow` and `Arrivals` named `estimatedTimeOfArrival` - they now name the due time (`Eta`).
  - `[low]` `patch` Gap: a null share value would slip - patched with the Blind row above.

## Design Notes

**DW-8: one rule for late trucks (addressed; for the lead's ruling).** *The season's design names the trucks that can be late. The task-1 KPI decides, each day, which of them are late. The season's rules say by how much.* A truck named in `design.lateTrucks` that comes due on game day *d* (`Shipped`, no `updatedEta`, its ETA date in *d*'s window) slips when its supplier's `OcuRushSupplierOnTime` value, read before *d*'s world lock, is under `rules.slip.threshold`. It then gets `updatedEta` = *d*'s date + `rules.slip.days` days, at its ETA's time of day, and lands on the game day whose window holds that date. A truck slips at most once. Every other truck lands by its ETA as in 3.1.
- AD-14 holds as written: the day step uses the KPI to decide which trucks slip.
- AD-4 holds as written: the design holds the late trucks, the rules hold the threshold, and day 0 equals the kit, because nothing is written before the first advance and the generator writes no row for a late truck.
- No AD changes.
- *Why not every due truck of a supplier under the threshold:* measured from the kit's files with 3.1's landing rule, Rush Week's dates and threshold 80 give **31 slips on day 1**, then 2, 3, 3 and 0. That would break 6.1's "two to four late trucks a day" and swamp its designed shortages. With threshold 89 it is 31, 4, 4, 3, 1.
- *Why not the ledger's example (the design names the slips; the KPI only flags and quotes):* it contradicts AD-14 and this story's AC, because the KPI would decide nothing.
- *The AC's reading:* "shipments from suppliers whose on-time share is under the season's threshold slip by the season's rule" is read with the rule's scope: the design names which shipments can slip. The lead may instead restate the AC as "the season design's late trucks that come due slip when their supplier's on-time share is under the season's threshold, by the season's rule". That narrows the AC's wording, so it is the lead's call (Rule 5). This spec does not edit `epics.md`.
- *On `fixture-3day`* (simulated from the kit files with 3.1's rule; its no-slip run reproduces 3.1's measured 89/8/6 and 1756/1764/1770):

  | Day | KPI values before the day (Cocoa Ridge / Ribbon & Box / Prairie Crunch) | Named trucks due | Slips | Landed | In transit | Delivered |
  |---|---|---|---|---|---|---|
  | 1 | 90 / 98 / 60 | `f4d42743-8302-4e8e-b8ee-ae50ae402518` (Cocoa Ridge) | none | 89 | 21 | 1756 |
  | 2 | 87 / 97 / 61 | `822ba292-11dc-4e01-a12c-ea9845c23082` (Cocoa Ridge), `70a70c59-a128-498b-b322-008e583038dc` (Ribbon & Box) | `822ba292…` → `2026-12-16T09:00:00Z` | 7 | 14 | 1763 |
  | 3 | 88 / 97 / 61 | `deb80f67-33ec-4ed7-ad3d-f3abb1e9ebde` (Prairie Crunch); `822ba292…` lands (slipped once) | `deb80f67…` → `2026-12-17T09:00:00Z` (after the season) | 6 | 8 | 1769 |

  Cocoa Ridge is kept on day 1 and slips on day 2: the share the game lowered decides. `822ba292…` was requested for December 15 at 09:00 and lands 24 h late, so Cocoa Ridge ends at 256/295 (87) instead of 257/295.
  - Roles of the four named trucks: kept by the gate, slipped and landed later, kept above the threshold, and slipped past the season.
  - The decisions do not depend on rounding. Day 1's Cocoa Ridge share is 247/276 = 89.49%, which is not under 89 whether the product rounds it to 90 (measured) or 89, or the counts are compared. Every other value is at least 2 away from 89.
  - If the content gate finds an expiry scene unreachable, swap in another kit truck with the same role (same day, a supplier on the same side of 89), and record the swap here.
- *On Rush Week (Story 6.1):* 6.1's design names its two to four late trucks a day, carrying the short parts, in `design.lateTrucks`, from suppliers it expects to stay under the threshold. For example, with threshold 80, Golden Oven runs about 64 to 62 and Prairie Crunch about 60 to 59 across the week, while every other supplier stays at 87 or above (simulated from the kit files; inference for the generated week). The trucks slip exactly as named: two to four a day. A named truck whose supplier is at or above the threshold arrives on time. When the generator designs new in-transit shipments, 6.1 extends the generator's late-truck check to accept them.

**Measured in the plan stage** (throwaway `ocr-3-1b-plan`, HEAD 32d4c35, removed; probes from stdin, nothing committed; only codes, counts, keys and supplier names printed):
- `UPDATE SC_Data.SupplyShipment SET updatedEta = ? WHERE uid = ? AND status = ? AND updatedEta IS NULL` gives SQLCODE 0 and 1 row. Repeated on a truck that already has it, it gives SQLCODE 100 and 0 rows.
- The data API's `status=Shipped` record then carries `updatedEta` as `2026-12-15T09:00:00Z` (a string, the same form as `estimatedTimeOfArrival`). A truck without one has no key. No kit truck has one (the kit CSV has no such column). `hoursDelayed` is absent.
- `PATCH {"updatedEta": null}` clears it (the key is gone), and so does `{"status":"Shipped","actualTimeOfArrival":null,"updatedEta":null}`.
- `GET suppliers` lists 6 records with `uid`, `name`, `primaryLocationId`, `type` and `status`: `SUP-0001` North Pole Confections … `SUP-0006` Ribbon & Box Packaging. It took 89 ms cold and 5 to 9 ms warm. `Suppliers.OnTime` took 8 to 19 ms. Day-0 values were 90, 64, 93, 95, 60, 98, as in 3.1.
- `SupplyShipmentCube` reads no `updatedEta` (its arrival dimensions use the requested, committed, estimated, predicted and actual times), so a slip moves the KPI only when the truck lands.

**Decided in-stage** (reversible inside this story):
1. The gate compares the KPI's `value`, the whole percent the product reports and 3.1c will quote, using strictly under. Comparing the counts instead is a one-line change.
2. The new time is the due day's date + `days`, not the ETA + `days`. Otherwise a weekend truck (ETA Saturday, day 1 covers Saturday to Monday) would "slip" inside its own day.
3. The slip is written to the product's `updatedEta` ("latest updated ETA"; the original ETA is kept), not to a store row. The existing window rule then lands the truck with no new state. "Once" is a test of that column. The product shows the slip. 3.1c's verbs (for example, expedite) can change it as a registry-declared product row.
4. The KPI and supplier reads happen only when a named truck is due, so a KPI outage cannot block a day that has nothing to decide. A supplier with no share does not slip.
5. The plan shape `slips` is in-process only. `POST /day/advance` answers `{run, game, events}` and does not change.
6. The fingerprint is unchanged. A leftover `updatedEta` is caught by `Slip:TestAResetPuts…` and by the two-games test, not by a new fingerprint key (a stored-data change not worth it here).
7. `SlipShipment` copies `LandShipment`'s time check rather than sharing a helper. Every member of `Product.World` is a listed world write (`World:TestNoProductReadRunsUnderTheLock` pins the member list), and AD-1 (e) wants one typed method per write that re-reads its own row.
8. The tree was clean at planning (HEAD `32d4c3520485f3d5655540d8eff5f0d03dba72b2`). The kit files were read from a local copy at the pinned commit `90f15b90…`, into the scratchpad only.

**For the lead's ruling (veto window; planned fully, built as written unless vetoed):**
1. *DW-8's rule and the AC reading* (above).
2. *Stored data and format:*
   - (a) The season-file fields `rules.slip` `{threshold, days}` and `design.lateTrucks` `[{shipment}]`, both optional, with the fixture's values `89`, `1` and the four uids.
   - (b) The game writes `SC_Data.SupplyShipment.updatedEta` through the (e) method `SlipShipment`.
   - (c) The registry's shipment `columns` gain `updatedEta`. The `Signature()` change makes `ActivateSeason` retake the snapshot.
3. *Privileges:* `ENGINEGRANTS` adds `updatedEta` to the shipment's `SELECT` and `UPDATE` column lists. `OcuRushPlayer` is unchanged. If the route test meets SQLCODE -99 on another column, add only that column and record it here.
4. *Spine (Rule 20, for the lead to write):* the Conventions "World step" row.
   - Before (1), add: "(0) slips: a shipment the season's design names in `lateTrucks`, still `Shipped` with no `updatedEta`, that would land on day *d* slips when its supplier's on-time share (the task-1 KPI's value, read in `Plan` before the world lock, only on a day a named truck is due) is under `rules.slip.threshold`. It is written `updatedEta` = day *d*'s date + `rules.slip.days` days at its ETA's time of day, through the (e) method `OcuRush.Product.World.SlipShipment`, and does not land that day. A truck slips at most once."
   - In (1), "the date of its `estimatedTimeOfArrival`" becomes "the date of its `updatedEta` when it has one, else of its `estimatedTimeOfArrival`".
   - `Plan` also reads "the task-1 KPI and the suppliers when a named late truck is due".
   - "the three (e) methods" becomes "four".
   - The step also writes "the slipped shipments' `updatedEta`".
5. *Story 6.1 (another epic's block):* a bullet saying its design names its late trucks in `design.lateTrucks`, and the generator's in-transit check extends to designed shipments. This is for the lead or orchestrator to route.

No owner-only item. No number stated as a product target changes. The reset adds about one sequential `PATCH` of about 4 ms per slipped truck still in transit (1 in the fixture). An advance with a named truck due adds about 15 to 30 ms (inference from the measured reads).

**Governing ADs (Rule 6):**
- AD-1: (e) `SlipShipment`; REST reads in `Plan`; REST restore.
- AD-4: design and rules in content; day 0 equals the kit.
- AD-5: registry column, restore, fingerprint unchanged.
- AD-6: schema classes and loader checks.
- AD-7: content gate.
- AD-13: engine-role column grants only.
- AD-14: the KPI decides the slips.
- AD-17: timings above.
- AD-19: no clock and no draw.
- Conventions: World step, Concurrency (KPI read before the lock), Output, Product defects (KPI counts delivered only; ISO data API).

No AC contradicts an AD's Rule. No NFR is unmeasurable (Rule 5).

**Integration (Rules 1-2):** this story extends the service `Engine.Suppliers` (`OnTimeById`) and the plan's output (`slips`).
- Integration AC: AC 4 (consumer `World.Plan` reads `OnTimeById`; the product's records over real HTTP show the slips).
- **Consumed-by:**
  - 3.1c: its detector reads `world.slips`, and its figures read `OnTimeById` for the slipped truck's supplier;
  - 6.1: the design's `lateTrucks` and the generator check.
- **Consumes:** `Suppliers.OnTime` and `LandShipment` (3.1), the scoped restore (3.1), `Dataset.ListRecords`, `Season.Active.Copy`.

**Extend, don't copy (Rule 2):**
- `OnTime` → `OnTimeById`.
- `InWindow`/`Arrivals` gain `Eta`.
- `Build` gains an optional argument.
- `Content.Forecast` is the shape of `Slip` and `LateTruck`.
- The generator's forecast-id check is the shape of the late-truck check.
- `SupplierOnTimeGame`'s tests are extended rather than copied.
- Decided copy: `SlipShipment`'s time check (item 7 above).

**Ledger (Rule 17):** DW-8 is addressed by the rule above and AC 1 and 2. It was the only inbox entry.

**Size and split:** about 12 source files (3 new), 10 new tests, about 8 updated test classes, and one doc, the size of 3.1. No split. The content fields, the slip write and the gate are one goal: a schema with no reader, or a write with no rule, ships nothing on its own.

### Lead rulings (U-48, veto window; decided 2026-12-05)

- **Accepted as planned:** DW-8's rule and the AC reading (no `epics.md` edit), the season-file fields `rules.slip` and `design.lateTrucks` with the fixture's values, the (e) method `SlipShipment` writing `updatedEta`, the registry column, and the engine role's `updatedEta` column grants, all exactly as written above. The lead has written the spine's World step row (item 4) with this ruling.
- **Not written yet:** the Story 6.1 bullet (item 5) is an acceptance change in another epic; it waits for the Contest Planner's answer. Build nothing in this story that depends on it.
- The reset stays at most 1 s on a warm instance (NFR1); record the content gate's reset maximum in `## Verification`. Unit tests assert only the gate's 2 s bound.

## Verification

Run from `/Users/jbrandt/git/contests/contest-50/OcuRush`. Check `git rev-parse --show-toplevel` first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`. Never read or write `_bmad-output/unattended`, never run `_bmad/scripts/unattended-inbox.sh`, and never `rm` a computed path (Rule 22).
- Every command runs in the foreground with `timeout: 600000`, one class or batch per call, and finishes under 150 s. Never `Monitor` and never `run_in_background`. Every `Agent` call passes `run_in_background: false`.
- State-changing work runs only on `ocr-3-1b-*` stacks this run starts and removes, at most two at once. The dev slot `c50-rush-a` (profile `ocurush-slot-a`) is read-only. Touch no other instance.
- 🔒 Never print a credential value, an engine-log row's text, a capture's text, a failed assertion's text, or any query result that could hold the service password. Print counts, booleans, codes, or text that `OcuRush.Product.Gateway.SecretIn` has cleared. When a test or probe fails, send its output to a file under `/private/tmp/claude-501/s/409686680537/scratchpad/plan-3-1b/`, and print only names, line numbers and codes. Pass this paragraph to any subagent.
- Unit tests assert timing only against the gate's 2 s bound, never the 1 s target.
- **Shared surfaces:**
  - the fixture's truck counts (landed 89/7/6, in transit 21/14/8, delivered 1756/1763/1769, 102 landed): `SupplierOnTime`, `SupplierOnTimeGame`, `World`, `Reset`;
  - `World.Plan`'s call-log reads (`World:TestDayOneLands…`);
  - `Product.World`'s members (`World` l.645-646, `ProductMemberMap`);
  - the registry's shipment columns and `Signature`;
  - `ENGINEGRANTS` (`WebApps`);
  - the content schema (`ContentLoader:TestFixtureIsAccepted`);
  - the plan's keys (`World.PlanText` comparisons);
  - `playthrough.json` (hash, `rows`);
  - the unit gate's batch list (`Slip`).
- Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (loop) `bash ci/stack.sh up 3-1b dev` -- expected: `project=ocr-3-1b-dev`.
  - After each change, `docker compose -f docker-compose.yml -p ocr-3-1b-dev cp <file> iris:/opt/ocurush/<same path>`, then `Do $SYSTEM.OBJ.Load("<path>","ck")` in `iris session IRIS -U SC`.
  - Run `Installer.ActivateSeason("fixture-3day")` again after the schema, the season file, the registry or the grants change (and `Security.EnsureEngineAccess` if activation does not reapply the grants). Copy `content/fixture-3day/` in as well.
  - Expected: compiled; activation OK.
- (loop) One class per call, among `Slip`, `WorldRule`, `World`, `SupplierOnTime`, `SupplierOnTimeGame`, `Generator`, `ContentLoader`, `ResetRegistry`, `ProductMemberMap`, `WebApps`, `Reset`, `SeasonActivation`, `Boundary` and `Clock`:
  - `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:OcuRush.Test.<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-3-1b-dev exec -T iris iris session IRIS -U SC > <scratchpad file> 2>&1`;
  - then `grep -cE 'passed|failed'` and `grep -E '^ {4,6}(OcuRush|Test).*failed'` on the file;
  - expected: no failed method.
- (once) The unit gate on a fresh `ocr-3-1b-f1`, one call per batch: `OCR_UNIT_STACK=ocr-3-1b-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh > <scratchpad file> 2>&1`, printing only the exit code and counts. The batches:
  - `Advance AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild`
  - `CustomCubes CustomObjects Gateway`
  - `Generator Installer Issues Kit ProductMemberMap`
  - `Production ResetRegistry SeasonActivation ServiceUser`
  - `Routes`
  - `Scene WebApps WorldLock WorldPlan WorldRule`
  - `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule EngineLog`
  - `PlayThrough PlayThroughFault`
  - each alone: `Reset`, `World`, `Choice`, `ChoiceApplied`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`, `ChoiceAgain`, `ChoiceStale`, `PlayThroughRun`, `SceneFinal`, `AdvanceRepair`, `SupplierOnTime`, `SupplierOnTimeGame`, `Slip`.

  A class that `ci/unit-test.sh` lists and no batch names runs alone. Then `bash ci/stack.sh down ocr-3-1b-f1` -- expected: every batch passes; 450 declared and run.
- (once) Content gate on a fresh `ocr-3-1b-cg`: `OCR_CONTENT_GATE_TIMEOUT=140 bash ci/content-gate.sh ocr-3-1b-cg fixture-3day > <scratchpad file> 2>&1`, then `bash ci/gate.sh content`, then `bash ci/stack.sh down ocr-3-1b-cg`.
  - Expected: `PASS fixture-3day`, `PASS content`.
  - `playthrough.json` changes for a real reason: the season file and its hash changed, and `rows.SC_Data.SupplyShipment` is 8. Keep the change, with its timings, and record the `reset` and `advanceToReady` maxima here.
  - The timing-only restore does not apply: the hash changed.
- (once) Hermeticity on `ocr-3-1b-f1` before removal: `Slip`, the new `World` and `WorldRule` methods, and the changed `SupplierOnTimeGame` methods run one method per call, in reverse order -- expected: pass; `Unclean()` "".
- (once) `bash ci/gate.sh shell` with no `ocr-*` project up -- expected: `PASS shell`.
- (once) Mutations (Rule 19), each from a scratchpad copy loaded on `ocr-3-1b-dev`. After each, load the repo file again and confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC 1: `Slips` ignores the share → `Slip:TestTheDayStep…` red. `<` becomes `<=` → `WorldRule:TestANamedTruck…` red.
  - AC 2: `Slips` ignores an existing `updatedEta` → `Slip:TestTheDayStep…` red. `InWindow` uses `estimatedTimeOfArrival` only → `Slip:TestTheDayStep…` red. The new time is the ETA + `days` → `WorldRule:TestANamedTruck…` red (the overdue case).
  - AC 3: the slip time read from `$Horolog` → `Clock` red.
  - AC 4: the `UPDATE (… updatedEta)` grant removed → `SupplierOnTimeGame:TestAGameOverHttp…` red.
  - AC 5: `updatedEta` removed from the registry columns, with the snapshot retaken → `Slip:TestAResetPuts…` red.
  - AC 6: `SlipShipment` without its `updatedEta` check → `World:TestASlipIsWritten…` red. `Apply` writes the slips before its `TStart` → `World:TestAFailedWriteLeavesNoSlip` red.
  - AC 7: the generator check removed → `Generator:TestRefusesALateTruck…` red. The loader's duplicate check removed → `ContentLoader:TestTheSlipRule…` red.

**Manual checks:**
- `git diff` touches no spine, no `epics.md`, no `docs/api.md` and no `ci/` script. No text claims more than the code does.
- At the end, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-3-1b-*`.

**Results (implement pass, 2026-12-05):**
- Unit gate on fresh `ocr-3-1b-f1`, every batch passed: 90, 32, 54, 46, 21, 42, 53 and 13 in the eight batches, and 22, 16, 12, 7, 5, 4, 4, 5, 2, 1, 8, 4, 4, 3 and 2 for `Reset`, `World`, `Choice`, `ChoiceApplied`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`, `ChoiceAgain`, `ChoiceStale`, `PlayThroughRun`, `SceneFinal`, `AdvanceRepair`, `SupplierOnTime`, `SupplierOnTimeGame` and `Slip`. Total 450 passed, 0 failed, 450 declared; no class with a `Test` method is outside a batch. `Boundary` and `Clock` are in the first batch.
- Hermeticity on `ocr-3-1b-f1` (one method per call, reverse order, `Unclean()` empty after each): `Slip` (2), `World:TestAFailedWriteLeavesNoSlip`, `World:TestASlipIsWrittenOnceAndOnlyToATruckInTransit`, `WorldRule` (2) and `SupplierOnTimeGame` (`TestTwoGames...`, `TestAGameOverHttp...`) all passed.
- Content gate on fresh `ocr-3-1b-cg`: `PASS fixture-3day`; `bash ci/gate.sh content`: `PASS content`; `bash ci/gate.sh shell` with no `ocr-*` project up: `PASS shell` (33 passed). Both stacks were removed; `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-3-1b-*`.
- `playthrough.json` changed for real reasons and is kept: the season hash is now `6fffb1350f7d19c1aefb6199dc8958a990f66ef3f68f1e4ac7d81932a1342663`, `rows.SC_Data.ProductInventory` is 152 (was 154) and `rows.SC_Data.SupplyShipment` is 8 (was 7). Its timings changed with the run and are kept with it: `reset` max 0.777 s (target 1 s, limit 2 s; 3 samples), `advanceToReady` max 1.543 s (target 2 s; 9 samples), `clickToApplied` max 0.575 s (target 0.5 s, limit 1 s; 9 samples). The reset is under the 1 s target (NFR1). `clickToApplied` is over its 0.5 s target on this run and under its 1 s limit; the choice path is not changed by this story (inference: machine load, since the earlier run read 0.495 s).
- Mutations (Rule 19), each applied from a scratchpad copy on `ocr-3-1b-dev`, then the repository file loaded again; the repository tree was never edited, so `git status --short` and `git diff --stat` did not change:
  - mutation: AC 1 `Slips` ignores the share (every due named truck slips) -> `Slip:TestTheDayStepSlipsTheNamedTrucksOfSuppliersUnderTheThreshold` red.
  - mutation: AC 1 `<` becomes `<=` in `Slips` -> `WorldRule:TestANamedTruckSlipsOnlyWhenItsSupplierIsUnderTheThreshold` red.
  - mutation: AC 2 `Due` ignores an existing `updatedEta` -> `Slip:TestTheDayStep...` and `Slip:TestAResetPutsTheSlippedTrucksBack` red.
  - mutation: AC 2 `InWindow` reads `estimatedTimeOfArrival` only -> `Slip:TestTheDayStep...` red.
  - mutation: AC 2 the new time is the ETA's date + `days` -> `WorldRule:TestANamedTruckSlipsOnlyWhenItsSupplierIsUnderTheThreshold` red (overdue case).
  - mutation: AC 2 `Arrivals` takes `estimatedTimeOfArrival` instead of `Eta` -> `WorldRule:TestASlippedTruckLandsOnItsUpdatedEta` red.
  - mutation: AC 2 `Build` lands the slipped trucks too (`Without` bypassed) -> `WorldRule:TestANamedTruckSlipsOnlyWhenItsSupplierIsUnderTheThreshold` red.
  - mutation: AC 3 the slip date from `$Horolog` -> `Clock:TestNoClassReadsTheClockOutsideTheAllowedUses` red.
  - mutation: AC 4 `REVOKE UPDATE (updatedEta)` from the engine role -> `SupplierOnTimeGame:TestAGameOverHttpMovesEachSuppliersFiguresAndANewGameBringsDayZeroBack` red; `EnsureEngineAccess` then reported changed 1 and the role was whole again.
  - mutation: AC 4 / U-47 `GRANT SELECT (hoursDelayed) ON SC_Data.SupplyShipment` to the engine role (one extra column) -> `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` red; after the `REVOKE` it is green.
  - mutation: AC 4 / U-47 `GRANT SELECT ON SC_Data.Supplier` to the engine role (one privilege on another `SC_Data` table) -> `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` red; after the `REVOKE` it is green.
  - mutation: AC 5 `updatedEta` removed from the registry's shipment columns, then `ActivateSeason` retakes the snapshot -> `Slip:TestAResetPutsTheSlippedTrucksBack` red.
  - mutation: AC 6 `SlipShipment` without its `updatedEta` check and without `AND updatedEta IS NULL` in the update (the two guards back each other) -> `World:TestASlipIsWrittenOnceAndOnlyToATruckInTransit` red.
  - mutation: AC 6 `Apply` writes the slips before its `TStart` -> `World:TestAFailedWriteLeavesNoSlip` red.
  - mutation: AC 6 `SlipShipment` renamed -> `ProductMemberMap:TestEveryMovedMemberLivesInItsConcernClass` red.
  - mutation: AC 7 the generator's in-transit check replaced by `if False` -> `Generator:TestRefusesALateTruckNotInTransit` red.
  - mutation: AC 7 the loader's duplicate check removed -> `ContentLoader:TestTheSlipRuleAndTheLateTrucksAreChecked` red.
  - mutation: matrix rows "Nothing named due" the `Plan` guard made unconditional -> `World:TestASlipIsWrittenOnceAndOnlyToATruckInTransit` red.
  - mutation: matrix row "No share" a blank share value no longer skipped -> `WorldRule:TestANamedTruckSlipsOnlyWhenItsSupplierIsUnderTheThreshold` red.
  - mutation: `KeyByUid` accepts a label with no supplier (`tCount < 1`) -> `SupplierOnTime:TestTheSharesByIdNameEverySupplier` red.
- Manual checks: the diff touches no spine, no `epics.md`, no `docs/api.md` and no `ci/` script; no non-ASCII character was added.
- Deviation from the spec's test list: `Test/PlayThroughRun.cls` also changed (152 lots and 8 trucks in transit in its row assertions), because its expected rows were a shared surface of the fixture's counts.

**QA pass (2026-12-05, `bmad-qa-generate-e2e-tests`, throwaway `ocr-3-1b-qa`, removed):**
- Added three `Test*` methods, so the declared count is 450 + 3 = 453:
  - (QA) `src/OcuRush/Test/Slip.cls` `TestAFailedKpiReadFailsTheDayAndWritesNothing` (Matrix "KPI read fails"; the deferred gap, closed through the stored KPI definition as the seam), and `TestASeasonWithNoSlipRuleLandsEveryTruckAsBefore` (Matrix "No slip rule": the active season's copy without `rules.slip` and `design.lateTrucks` reads four tables on day 1 and lands 89/8/6, 21/13/7 in transit, 1756/1764/1770).
  - (QA) `src/OcuRush/Test/SupplierOnTimeGame.cls` `TestTheSlipTableHoldsOverHttpInEachOfTwoGames`: the Design Notes table over real HTTP in a game and again after a new game (landed 89/7/6, in transit 21/14/8, which named truck lands or is held back each day, `822ba292...` 24 h after its requested time, no `updatedEta` after the new game).
- Shared surface: the unit gate's declared count (450 to 453); `Slip` and `SupplierOnTimeGame` both restore the KPI definition after each test.
- mutation: `World.Plan` treats a failed KPI read as "no shares" (`OnTimeById` error swallowed, shares `{}`) -> `Slip:TestAFailedKpiReadFailsTheDayAndWritesNothing` red (the other `Slip` tests stayed green).
- mutation: `World.Plan` guards on the rule and on a named truck being due removed (`If 1`) -> `Slip:TestASeasonWithNoSlipRuleLandsEveryTruckAsBefore` red.
- mutation: `World.Build` lands the slipped trucks too (`Without` bypassed) -> `SupplierOnTimeGame:TestTheSlipTableHoldsOverHttpInEachOfTwoGames` red (with `TestAGameOverHttp...` and `TestTwoGamesInARow...`).
- Each mutant was loaded from a scratchpad copy; the repository `Engine/World.cls` was never edited, was loaded again after each, and `git status --short` and `git diff --stat` matched their state before the mutations.
- Runs on `ocr-3-1b-qa`: `Slip` 4/4, `SupplierOnTimeGame` 4/4, `Boundary` 15/15, `Clock` 3/3 passed; each new method alone passed with `Unclean()` empty.

**Code review pass (2026-12-05/06, throwaway `ocr-3-1b-dev`, `-cg`, `-cg2`, `-cold`, `-f1`, all removed; nothing named `ocr-3-1b-*` is left in Docker):**
- Added one `Test*` method (`Slip:TestAnOverdueNamedTruckSlipsOnDayOne`): the declared count is 454.
- Unit gate on fresh `ocr-3-1b-f1`, one call per batch: 90, 32, 54, 46, 21, 42, 53, 13 in the eight batches (`Boundary` and `Clock` in the first), and alone `Reset` 22, `World` 16, `Choice` 12, `ChoiceApplied` 7, `SceneResponse` 5, `ChoiceConfirmed` 4, `ChoiceRepaired` 4, `ChoiceAgain` 5, `ChoiceStale` 2, `PlayThroughRun` 1, `SceneFinal` 8, `AdvanceRepair` 4, `SupplierOnTime` 4, `SupplierOnTimeGame` 4, `Slip` 5: 454 passed, 0 failed, 454 declared. Alone on that stack, `Unclean()` empty after each: `Slip:TestAnOverdue...`, `World:TestTheSameDays...`, `World:TestDayOneLands...`, `SupplierOnTimeGame:TestAGameOverHttp...`.
- Content gate twice, each on a fresh stack: `PASS fixture-3day`, hash `6fffb135...`, rows unchanged (152 lots, 8 trucks). Run 1: `clickToApplied` max 0.509 s (9 samples), `reset` max 0.636 s (3), `advanceToReady` max 1.297 s (9). Run 2: 0.556 s (9), 0.663 s (3), 1.179 s (9). Both runs changed only the three timing maxima against the committed report, which was restored byte for byte. `bash ci/gate.sh content`: `PASS content`. `bash ci/gate.sh shell` with no `ocr-*` project up: `PASS shell` (33 passed).
- The reset is under its 1 s target in both runs (NFR1). `clickToApplied` is over its 0.5 s target, under the 1 s limit. Where the time goes, measured on the throwaway stacks (click to `applied` read by polling `Turn.State` every 20 ms; message times from `Ens.MessageHeader`):
  - Warm (12 clicks right after ready, plus 3 more): 81 to 172 ms in all. `Turn.Choose` 6 to 17 ms; `OcuRush Entry` sends the `ChoiceRequest` 7 to 114 ms after the click (its 0.1 s poll); `OcuRush Choice` takes it at once; the workflow `TaskResponse` reaches `OcuRush Scene` 5 to 7 ms later and is taken within 1 ms; `OnResponse` through `Choice.Apply` to `applied`, about 50 to 75 ms. The play-through run again on the warm stack: `clickToApplied` max 0.131 s (9 samples).
  - Cold (the first choice on a fresh stack): 487 ms. `Turn.Choose` 88 ms; `ChoiceRequest` sent at 146 ms; `TaskResponse` created at 201 ms and taken by `OcuRush Scene` at 232 ms; `applied` seen at 487 ms (`OnResponse` and `Choice.Apply`, about 255 ms).
  - The excess over 0.5 s is therefore the cold first click: `Choice.Apply`'s first run in the scene job, `Turn.Choose`, the product's workflow completion and the scene queue. These are Epic 2's choice path, and no file of it changed since the baseline; this story's code runs only on an advance. Recorded as a DW-85 occurrence; the choice path, the 0.5 s target and the gate's limit are unchanged.
- mutation: (review) `Plan`'s day-1 gate uses `tAfter` instead of no lower bound -> `Slip:TestAnOverdueNamedTruckSlipsOnDayOne` red (the other four `Slip` tests green).
- mutation: (review) `Plan` calls `Due` with no window (`""`, `9999-12-31`) -> `World:TestASlipIsWrittenOnceAndOnlyToATruckInTransit` red.
- mutation: (review) the share guard back to `value = ""` -> `WorldRule:TestANamedTruckSlipsOnlyWhenItsSupplierIsUnderTheThreshold` red (the non-numeric case).
- mutation: (review) the test's cube sync before day 2 removed -> `World:TestDayOneLandsEveryTruckDueByMonday` red.
- mutation: (review, DW-122) `KeyByUid` skips a label that names no supplier (`If +tCount = 0 Continue`), so an empty supplier list passes -> `SupplierOnTime:TestTheSharesByIdNameEverySupplier` red.
- mutation: AC 7 (byte-identical) the generator appends a demand-plan row per late truck -> `Generator:TestLateTrucksChangeNoFile` red.
- mutation: AC 8 `Build` lands the slipped trucks too (`Without` bypassed) -> `PlayThroughRun:TestAPassingPlayThroughCoversEveryOptionAndWritesItsReport` red on its eight-trucks row.
- mutation: AC 6 `updatedEta` removed from the registry's shipment columns -> `ResetRegistry:TestEveryWorldWriteIsInTheRegistry` red.
- mutation: AC 3 the same registry mutation, snapshot retaken by `ActivateSeason` -> `SupplierOnTimeGame:TestTwoGamesInARowLandTheSameTrucksAndGiveTheSameFigures` red on its cross-game comparison.
- Each mutant was loaded from a scratchpad copy on `ocr-3-1b-dev`; the repository was never edited for a mutation, and `git status --short` and `git diff --stat` were the same before and after them. The registry mutant was not restored: that stack was removed.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** Trucks the season's design names in `design.lateTrucks` now slip when their supplier's task-1 KPI value, read in `Plan` before the world lock, is under `rules.slip.threshold`. A slip writes the product's `updatedEta` (due day's date + `days`, at the ETA's time of day) through the new (e) method `Product.World.SlipShipment`; the existing window rule lands the truck on its new day, and a truck slips at most once. On `fixture-3day` (89, 1 day; four named trucks) day 2 slips `822ba292...` and day 3 slips `deb80f67...`; landed 89/7/6, in transit 21/14/8, delivered 1756/1763/1769. DW-8 and the U-47/U-48 rulings are built as written; the engine role gains exactly the two `updatedEta` column privileges.

**Files changed.**
- `src/OcuRush/Content/Slip.cls`, `LateTruck.cls` (new), `Rules.cls`, `Design.cls`, `Loader.cls`: the schema and the semantic checks.
- `src/OcuRush/Season/Generator.cls`: refuses a late truck that is not a `Shipped` kit row; writes no row for it.
- `src/OcuRush/Engine/Suppliers.cls`: `OnTimeById` and `KeyByUid`.
- `src/OcuRush/Engine/World.cls`: `Plan`, `Build`, `Apply`, `Due`, `Slips`, `Without`, `Eta`, docs.
- `src/OcuRush/Product/World.cls`: `SlipShipment`. `src/OcuRush/Engine/ResetRegistry.cls`: the `updatedEta` column. `src/OcuRush/Product/Security.cls`: the two column grants.
- `content/fixture-3day/season.json` (slip rule, late trucks) and `playthrough.json` (new hash, rows 152 and 8, new timings).
- `docs/handoff/platform-facts.md`: the measured facts and a dated note on the earlier reset-timing bullet.
- Tests: new `Test/Slip.cls` (2) and 8 new methods in `WorldRule`, `World`, `SupplierOnTime`, `Generator` and `ContentLoader`; shared-surface updates in `SupplierOnTime`, `SupplierOnTimeGame`, `World`, `Reset`, `ProductMemberMap`, `WebApps`, `ContentLoader`, `PlayThroughRun`.

**Review.** 27 findings from three layers (the fourth, intent alignment, reported no defect): patched 13 rows over 6 root causes (blank share value, `KeyByUid` error paths, the no-read-when-nothing-is-due check, the live-state Generator test, stale doc comments, the stale reset-timing note; `playthrough.json` was rewritten by the gate), deferred 1 (a failed KPI read in `Plan` has no test; in the frontmatter list), rejected 13 with reasons in the Review Triage Log. Patched by entry: medium 3 (`KeyByUid`, the no-read check, the Generator test), low 3.

**Follow-up review recommended: true.** Three medium entries were patched. The unverified risk: the `KeyByUid` split, the blank-value guard and the new no-read assertions in `World:TestASlipIsWrittenOnceAndOnlyToATruckInTransit` were reviewed only through their own tests and mutations, not by a second review layer.

**Verification.** See Results above: 450/450 unit tests passed on a fresh stack, hermeticity checks, `PASS fixture-3day`, `PASS content`, `PASS shell`, 19 mutations each red and reverted. Reset max 0.777 s (target 1 s).

**Residual risks.** `clickToApplied` max read 0.575 s on the content gate's run (target 0.5 s, limit 1 s), up from 0.495 s; this story does not touch the choice path (inference: machine load). The Story 6.1 bullet is not part of this story.
