# What the spike measured

A summary of the spike's final report, 2026-12-03. The spike ran a three-day slice of the game on a clean instance of the contest image (Supply Chain Orchestrator Community Edition 2026.1-1.7.3, IRIS 2026.1 Build 234U, arm64). Its code is throwaway and is not in this repository. Every number below was measured on that instance.

## The answer

One game day plays end to end on the product's own features, and three days were played. An "advance" writes the day's records into the product; an issue-raising KPI raises the day's issue; the product runs our analysis process, which writes the scene (situation, stakes, three options) into the issue's analysis and waits on a workflow task; the player's choice goes back through `completeissueworkflow` and changes the product's data, so the next day starts from it.

The platform is not the risk. The story is: on the supplied data a late supplier costs nothing in the first days, and expiry is where the money is. A good season needs designed data.

## Timings

| Measure | As shipped | Tuned |
| --- | --- | --- |
| "Advance" to the scene on the page | 30.1 s and 54.6 s | 0.5 to 1.7 s (server part 0.12 to 0.63 s); 2.47 s on the first, cold day; 4.12 s with a scene process pool of 2 (fixed with 3) |
| Click to the choice carried out in the product | 0.10 to 0.11 s | 0.11 to 0.18 s |
| `completeissueworkflow` returns | 5.0 s, every time | 5.0 s |
| Issue `closed` | 5.2 s | 5.2 s, sometimes 10.1 s |
| A whole day as the player feels it | 35 to 60 s | under 2 s if the page waits only for the result |
| Three days at machine speed | | 2.5 to 3.0 s |
| Reset to day 0 after a full game | | 0.09 to 0.28 s (0.17 s over HTTP) |
| Full reload of the kit's data, cubes included | | 11 s |
| Clean install to a playable day 1 | | 17 s (the container starts in 6 s) |

Tuning: the `Queue Issue Analysis` poll interval set to 1 s (a setting on a shipped production item), and the product's minute-task steps (`SynchCube`, `UpdateKPIIssue`, `AnalyzeAllNewIssues`, `CheckIssueAnalysisStatus`) called on demand.

## Documented REST calls against in-process calls

Every documented call did its job over HTTP inside the container in 5 to 32 ms, except `completeissueworkflow` (5.0 s either way).

| Job | Documented REST call | Over HTTP |
| --- | --- | --- |
| Create or delete a KPI definition | `POST` / `DELETE /api/SC/scbi/v1/kpi/definitions` | 0.005 s |
| Raise issues for one KPI | `POST /api/SC/scbi/v1/kpiissues` | 0.007 s |
| KPI value | `GET /api/SC/scbi/v1/kpi/values/{name}` | 0.016 s |
| One issue with its analysis | `GET /api/SC/scdata/v1/issues/{uid}` | 0.007 s |
| Complete the workflow | `POST /api/SC/scbi/v1/completeissueworkflow/{uid}` | 5.007 s |
| A custom-object record | `POST /api/SC/scdata/v1/<objects>` (generated path) | 0.006 s |
| List custom objects | `GET /api/SC/scmodel/v1/objects` | 0.032 s (creating one is permanent, so it was not timed) |

Two jobs have no documented call: stamping an analysis's status on demand, and synchronizing the cubes on demand. Without them the game waits for the product's minute task, or calls those task classes from its own server code. Writing a scene into an analysis can only be done by the analysis process.

## The choice can be accepted at once

`completeissueworkflow` completes the workflow task at the start of its 5-second call: the waiting process resumed 2 ms after the call began, and the choice's effects were in the product's data 0.11 s after the click. The call's return and the issue's close follow in the background. Risks, each seen or measured:

- A data-API read of that issue waits while the call runs (4.4 s measured in-process). Use the last copy read.
- `SC.Core.Util.IssueUtil.WorkflowActionStatus` blocks the process job for 5 or 10 s. A pool of 1 delayed the next scene by 4.1 s; a pool of 3 removed the wait.
- If the status call fails after the player has moved on, the issue lands in `workflow action error` and the game must show and repair it. Not seen in the spike.
- The product records neither who decided nor when, so the game's ledger is the record.

## Replays

Every game run gives its event records new ids, and the reset deletes the game's issues, analyses, options, workflow tasks, waiting processes and custom-object records, deletes the rows the game created (by a uid prefix) and restores the rows it changed from a snapshot taken after the load. Afterwards the data matched the kit exactly: 122,783 units in 120 lots, 110 shipments in transit, 1,777 shipments, 1,510 purchase orders, no issues.

## More than one player

An unauthenticated browser game held 1 to 2 of the 8 license units for its whole length (one of them was the sampling session). Authenticated documented REST calls did not raise the count. Many distinct players at once was not verified. The real limit is the data: the game advances the product's one data set in its one supply chain namespace. The report recommended one seat at a time with a reset per game.

## A season where every problem bites

On the supplied data, firm demand for candy canes is about 37 to 60 units a day, 81 trucks with 35,064 units land on day 1, and no part ran short at packing on any day: the honest advice in a late-truck scene is "wait". Expiry is where the money is: Butter Sugar Cookies alone held 17,204 units ($73,117 at cost) inside the 3-week window on December 15. Humidity bites every December day at the warehouse.

A five-day season that makes all three problems bite needs, in the kit's own CSV headers: the same masters (16 parts, 8 baskets, BOM, 6 suppliers, the warehouse and stores); about 600 sales orders and 1,400 lines due December 14 to 18, with firm demand for two or three key parts above stock on set days; about 120 supply shipments with 250 lines in the week, two to four late trucks a day carrying exactly the short parts, from suppliers whose delivery history makes them flaggable; about 200 purchase orders; about 120 lots with expiry dates placed so that a lot of a key part crosses the 21-day line each day. Humidity is not in any dataset: live, with recorded wet and dry forecasts for offline play. A seeded generator writes it, so the numbers are reproducible.

## Platform facts

1. `completeissueworkflow` completes the workflow task at its start; the call itself takes 5.0 s.
2. `WorkflowActionStatus` blocks the calling process for 5 or 10 s; the scene process needs a pool of 3.
3. A data-API read of an issue waits while `completeissueworkflow` runs on it.
4. `SC.Core.API.KPI.KpiApiImpl.GetKpiValue`, called in-process, writes a dump of `%request` to the current device. Over HTTP the documented call's body is clean JSON.
5. SQL inserts into `SC_Data` tables must omit `recordCreatedTime` and `lastUpdatedTime` (read-only, SQLCODE -138). Check `SQLCODE` after every insert.
6. A cube class over a custom object does not compile until the custom object exists (`ERROR #5373`): create the custom objects first.
7. Called outside a REST request, the custom-object create implementation needs a `%response` object.
8. The product's minute task competes for cube locks: a cube build during a reload failed once with `ERROR #20005` and passed on a retry.
9. A Business KPI can sum a cube measure, and returns 0, not an error, on an empty cube.
10. The National Weather Service API (`api.weather.gov`) needs no key, is public domain, gives hourly relative humidity, covers United States locations only, and asks for a `User-Agent`. It answered in 0.37 s from inside the container, fetched with Embedded Python. Send a generic application name only. Another free service answered only from inside the container, and its data license is not one the run policy allows.
11. The demand plan has a computed `DailyDemand` column: packing need is daily demand times the BOM quantity.
12. The kit's `BOM.csv` needs fixing before `LoadBOM` (a lowercase file name, headers without spaces, YES/NO to 1/0), and the loaders report success even when rows are rejected: check row counts.

## What could seed the real build

| Part of the slice | Verdict |
| --- | --- |
| The analysis process with its workflow task | Seed: it follows the documented workflow pattern and never opens the issue object before reporting the action status |
| The day loop: advance, raise on demand, stamp on demand, cached read during the decision, per-run ids, snapshot reset | Seed, with its product calls moved to the documented REST API |
| The installer steps: kit load with count checks, custom objects before cubes, KPIs, production items | Seed |
| Custom objects for events, a ledger and humidity readings, with cubes and KPIs | Seed; names are final at the first real install, because custom objects cannot be deleted |
| The weather fetch with a recorded fallback | Seed, moved into a production business service for task 3 |
| The world rules and scene texts | Throwaway: the season is designed data and its own writing |
| The page | Throwaway, but its flow holds: overnight summary, scene, instant result, ledger, next day; scenes name their illustration and mood and the page decides how to draw them |

## Not verified

Many players at once from different addresses; the dry-forecast path (no issue raised); a `workflow action error` after the player moved on; the amd64 image on a Linux host.
