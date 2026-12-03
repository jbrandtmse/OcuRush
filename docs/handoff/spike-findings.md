# What the spike measured

From the spike's interim note, 2026-12-03, on a clean instance of the contest image. The spike's code is throwaway and is not in this repository. Its final report replaces this file.

## The day loop works on the product's own features

Three game days were played end to end through a REST API (no page yet).

| Measure | Result |
| --- | --- |
| Advance a day until the scene can be read | 1.0, 0.95 and 1.7 seconds for days 1 to 3, after tuning (the server's part is 0.16 to 0.63 seconds; the rest is the analysis queue's poll) |
| The same, untuned | 30 to 90 seconds on the product's own timing |
| Completing an issue's workflow | 5.0 seconds on every call (5.005 to 5.07 over five calls); the issue is closed 0 to 0.3 seconds later |
| A whole day as the player feels it | 6.0 to 6.9 seconds |
| Reset after a full three-day game | 0.16 seconds, back to the kit's exact figures (122,783 units in 120 lots, 110 in transit; no issues, analyses, tasks or waiting processes) |
| Full data reload with the product's loader | 2.3 seconds, plus 1 second for the cubes |

Tuning: the analysis queue's poll interval set to 1 second, and the product's own task steps called on demand instead of once a minute.

## What carried each step

- **Data:** the kit loaded with the product's own loader class (`SC.Core.Util.DataLoader`: `LoadData`, and `LoadBOM` after fixing `BOM.csv`).
- **Advance:** the spike's code writes the day's records into the product's tables (shipments arrive, new lots, packing uses the oldest good stock first), plus one event record per event in a custom data object. Three custom objects were created through the data model API: a humidity reading, an event and a ledger.
- **Issue:** cubes over those objects, then issue-raising KPIs created through the product's KPI API. The product's task steps (synchronize the cube, update KPI issues, analyze new issues, check analysis status) are called on demand. The product raises the issue and runs the analysis process.
- **Scene:** a plain ObjectScript business process in the product's production writes the situation, stakes, recommendation and three options into the product's issue analysis and action scenario records, then waits on an `EnsLib.Workflow` task. The page reads the scene through the data API.
- **Choice:** the product's "complete workflow" call. The process carries out the option on product data (cancels a shipment, creates a purchase order with lines and a supply shipment, moves or writes down lots, spoils soft goods), writes ledger rows, then reports the action's status.
- **Next day:** a day 2 choice ("ship anyway") came back on day 3 as store returns. The product's own supplier-late KPI moved from 286 of 1,667 to 330 of 1,765 as trucks arrived.
- **Humidity:** the hourly forecast of the United States National Weather Service (no key, public domain, United States locations only), fetched with Embedded Python inside IRIS in 0.37 seconds and stored as a humidity reading. The KPI fires at a peak of 95% or more. A recorded sample covers offline play.
- **Score:** four KPIs over the ledger's cube, plus the product's supplier-late KPI.

The spike called the product's API implementation classes in-process. Whether the documented REST calls do the same jobs in acceptable time is still to be reported.

## Findings to build on

1. A second free weather service timed out from the host and answered from inside the container; its data license is not one the run policy allows, so the public-domain forecast was used.
2. The product's KPI value call, used in-process, writes a dump of the request to the current device on every call. Inside a REST handler that output has to be captured and dropped, or it corrupts the reply. Not yet checked over the product's own HTTP endpoint.
3. `recordCreatedTime` and `lastUpdatedTime` are read-only in SQL inserts on the product's data tables (SQLCODE -138).
4. The product's minute task competes for cube locks: one cube build during a reload failed with ERROR #20005 and passed on a retry.
5. On the supplied data there is no real shortage in the first three game days: firm demand is small and more than 30,000 units arrive on day 1, so the honest advice in a late-truck scene is "wait". Expiry is where the money is (one cookie product alone has 17,204 short-dated units, about $73,000 at cost). A season where lateness hurts needs designed data.
