---
title: 'Story 3.3: Humidity readings from the weather service (task 3)'
type: 'feature'
created: '2026-12-06'
status: 'done'
baseline_revision: '32ed10f371bc742ca048e8bf37515b4515d57108'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
warnings: [oversized]
deferred:
  - summary: >-
      The "insert failed but the product holds the row" branch of Engine.Weather.Take has no test.
    evidence: |-
      No test arms a call whose reading already exists with no outcome; deleting the branch keeps every test green.
    location: >-
      src/OcuRush/Engine/Weather.cls:Take
    severity: low
  - summary: >-
      No test checks that a refused advance leaves no WeatherCall or HumidityReading row.
    evidence: |-
      The refusal tests assert codes and no lot, event or scene, not the weather rows; the call comes after the refusal check.
    location: >-
      src/OcuRush/Test/Advance.cls
    severity: low
  - summary: >-
      DecisionAdapter.OnTask skips the weather loop of a pass whose decision loop failed.
    evidence: |-
      A persistent error from a choice send stops weather calls every pass; each advance then waits 6 s and fails with the existing server-error.
    location: >-
      src/OcuRush/Production/DecisionAdapter.cls:OnTask
    severity: low
---

<intent-contract>

## Intent

**Problem:** Task 3 needs the warehouse's real humidity, but nothing fetches a forecast or writes a `HumidityReading` row yet. There is no `OcuRush Weather` item, no weather mode, no recorded sample and no installer check. DW-3 is also open: the day step must get the reading without any holder of the world lock waiting on the production.

**Approach:** Each advance makes one call to a new production item, `OcuRush Weather`, before phase 1 and outside the world lock. The item is a business operation with no polling. It reads the National Weather Service hourly forecast with Embedded Python, or takes the day's recorded sample. On any error, or after 3 s, it uses the sample instead. It writes the day's one `HumidityReading` row through a new (e) method. The advance waits for that row and reads it back through the gateway, so that 3.3b's humidity detector can use it in phase 1. The call goes into the production through `OcuRush Entry`'s existing polling adapter, the pattern the lead ruled in Story 2.6 (U-26): AD-1 gets no letter (k). The installer resolves the warehouse's coordinates at the forecast service and sets the weather mode. The fixture names a sample for each day. Two real NWS forecasts (one wet, one dry) are committed and listed in a new `ASSETS.md`.

## Boundaries & Constraints

**Always:**
- AD-1: the engine makes no `Ens*` call. The reading is written only by the new (e) method `Product.World.InsertReading` (`Inserts SC_Data.HumidityReading`), and the registry already lists that table as insert-only. Every read of the product goes through `Product.Dataset`.
- AD-14 and DW-3: one weather call per advance, made after the refusal check and the plan and before phase 1. The world lock is not held while the advance waits. Every request carries its run. `OcuRush Weather` has no adapter and no polling. The live fetch sends one `GET` of the stored hourly-forecast URL with the `User-Agent` `OcuRush` and stops at 3 s. Coordinates are rounded to 4 places. Python uses the standard library only.
- AD-5: the reading's uid is `OCR-<run>-D<day>-humidity-1`. Under the world lock, the item refuses a request whose run is not current or that arrives during a reset. A new game removes the readings (the registry already covers them) and the store's weather calls.
- AD-6: `Content.Loader` is the only reader of the sample files. The engine reads samples only from the accepted copy (`Season.Active`).
- AD-13: no role, grant, web application or authentication changes. `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` passes unchanged.
- AD-19: business logic reads no clock. A live `fetchedAt` is `Store.CallLog.Stamp()` cut to whole seconds, and the fetch time is measured with `Advance.Now()`. `Test.Clock`'s `Allowed` list does not change.
- Gating tests run in recorded mode: stacks use the `test` profile, and the play-through forces recorded mode. A live-mode test only ever calls a local stub on 127.0.0.1.
- Public text, stored data and new names are exactly as written under Design Notes and are marked for the lead's ruling. Assertion messages carry only codes, uids and counts. Credentials are checked only through `Gateway.SecretIn`.
- Extend the siblings named under Design Notes; do not copy them.

**Never:**
- A humidity KPI, slot, verb, scene, trigger condition or detector. Those are 3.3b's, and so is DW-123.
- A change to `docs/api.md`, `tests/contract/state-shape.json`, the `POST /day/advance` reply, `GET /health`, `Product.Security`, `ResetRegistry`, the custom objects, the spine or `epics.md`.
- An `Ens*`, `SC.*` or `Security.*` call outside `OcuRush.Product.*`. A new gateway letter. A Python package outside the standard library.
- A request to `api.weather.gov` from a unit test or the content gate. A credential, engine-log text or product error text in output.
- A change to a number the PRD or epics state as a product target.

## I/O & Edge-Case Matrix

`fixture-3day` on a `test`-profile stack, so the mode is recorded. Its samples come from the fetch recorded under Design Notes 1. Day 1 uses `nws-2026-12-07` (peak 93, the wet sample); days 2 and 3 use `nws-2026-12-08` (peak 82, the dry sample).

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Recorded day | Advance day *d* over HTTP | One row `OCR-<run>-D<d>-humidity-1`: `run`, `day`, `gameDate` = the game date, `mode` `recorded`, `source` = the sample's URL, `fetchedAt` `2026-12-06T10:57:29Z`. `peakHumidity`/`peakAt`: day 1 `93`/`2026-12-07T05:00:00Z`; days 2 and 3 `82`/`2026-12-09T03:00:00Z`. Payload: `requested` `recorded`, `sample`, `coordinates` `40.2641,-76.7954`, and 24 `hours` (UTC `at`, `humidity`) equal to the sample's periods. No `fallback`. | none |
| Live answers | Live mode, URL = a stub that serves a sample-shaped forecast | `mode` `live`; `source` = the stub URL; `fetchedAt` = the real time of the fetch, to the second; payload `requested` `live`, `fetchMs` < 3000, `hours` = the hours served; no `sample` or `fallback` | none |
| Live fails | The stub answers 503 | `mode` `recorded`, with the day's sample's source, fetch time and hours; payload `requested` `live`, `fallback` `http-503`, `fetchMs`; one engine-log `Failure`, code `weather-fallback`, subject the uid | Logged; the day goes on |
| Live too slow | The stub waits 10 s before it answers | The same as "Live fails", with `fallback` `timeout` and `fetchMs` from 2900 to 3500 | Logged; the day goes on |
| Live, no URL / bad answer | No `weatherUrl` stored; the answer is not a forecast with 24 hours | Recorded fallback with `no-url` / `bad-answer` | Logged |
| Stale request | A queued request of run − 1 | `Outcome` `refused`; no reading row; engine-log `Refusal` `stale-run` (`resetting` during a reset) | Refused under the lock |
| No answer | The item does not answer within `WAITSECONDS` (6 s) | The advance returns an error before phase 1 and writes nothing of the day; the reply is the existing `500 server-error`. A retried advance re-arms the call. | `Turn.Serve` logs `server-error` |
| Retried day | The day's reading is already written (an earlier advance failed after the call) | No new request and no second row; the advance reads the existing reading | none |
| No samples | A season whose design has no `weather` | No weather call, no reading, `summary.weather` "" | none |
| Install check | Profile `test` / `local` or `demo` resolves / does not resolve | `recorded`, no request / `live`, with the hourly URL and the point stored / `recorded`, with the reason printed. The install never stops on it. | Plain `Weather:` line |
| New game | After days with readings, `POST /game` | No reading of the old run is left; `Snapshot.Differences` against the start is empty | none |

</intent-contract>

## Code Map

- `src/OcuRush/Engine/Advance.cls` (663 lines). `Advance` l.70-121. After `Plan` (l.97) and `Season.Active.Copy` (l.98), and before detection (l.100), add: when `tSeason.design.weather` has entries, `$ClassMethod(..#WEATHER, "Call", tPlan.run, tDay, tPlan.date, <that day's sample>, .tWeather)`, throwing on error. Add `Parameter WEATHER = "OcuRush.Engine.Weather";` beside `WORLD`/`GATEWAY` (l.28-31). The summary gains `weather` (initial "", set with `day`/`date`/`world`). Update the class doc (l.1-25), which names the step and the key, and `Advance`'s doc (l.61-69). The early return of a retried day (l.84-92) makes no call.
- **New** `src/OcuRush/Engine/Weather.cls`. Its contract is in Design Notes 4. Members: parameters `POINTSURL`, `FORECASTPREFIX`, `FORECASTSUFFIX`, `USERAGENT`, `FETCHSECONDS` 3, `HOURS` 24, `WAITSECONDS` 6, `POLLSECONDS` 0.02, `SOURCE`; methods `Mode`, `Recorded`, `SampleFor`, `Call`, `Take`, `Hours` (Python), `Peak`, `Fetch` (Python), `Resolve` (Python), `Point`, `Warehouse`, `Check`.
- **New** `src/OcuRush/Store/WeatherCall.cls` (Design Notes 5a). Its `Unsent`/`Claim` follow `Store/Decision.cls` l.60-93. A copy is the chosen way (Rule 2): the columns and the row shape differ, it is about 25 lines, and sharing a helper would change the choice path's SQL for no gain. Record this in the commit.
- `src/OcuRush/Production/DecisionAdapter.cls` `OnTask` l.17-38. After the decisions and within the same not-resetting branch, take `Store.WeatherCall.Unsent()`, `Claim` each one, build an `OcuRush.Production.WeatherRequest` and call `ProcessInput`. Update the class doc: the adapter hands over decisions and weather calls.
- `src/OcuRush/Production/EntryService.cls`. `Takes` also accepts a `WeatherRequest`. `OnProcessInput` sends a `ChoiceRequest` to `OcuRush Choice` and a `WeatherRequest` to `OcuRush Weather`, both with `SendRequestAsync`. Update the docs.
- **New** `src/OcuRush/Production/WeatherRequest.cls`. It `Extends Ens.Request`, as `ChoiceRequest.cls` does: `CallId` %Integer, `Run`, `Day` %Integer, `GameDate` %String(MAXLEN=10), `Mode` %String(MAXLEN=16), `Sample` %String(MAXLEN=64).
- **New** `src/OcuRush/Production/WeatherOperation.cls`. It `Extends Ens.BusinessOperation`, with `INVOCATION = "Queue"` and a message map for `WeatherRequest`, as in `ChoiceOperation.cls`. Its one method calls `##class(OcuRush.Engine.Weather).Take(...)`, then `Store.WeatherCall.Finish(CallId, outcome)`, and returns `$$$OK`. It has no lock and no product call of its own.
- `src/OcuRush/Install/ProductionItems.cls` XData l.47-52: add `{"name": "OcuRush Weather", "className": "OcuRush.Production.WeatherOperation", "poolSize": 1}` after `OcuRush Choice`. Update the class doc. Reset's queue purge (`Product.Analysis.ClearSceneWork`, which loops over this list) then covers the item with no other change (AD-5 step 2).
- `src/OcuRush/Product/World.cls`. **New** `InsertReading` (Design Notes 5b) after `InsertLedger` (l.62-112). Move the uid, run, day, game-date and payload checks of `InsertEvent` (l.32-51) into one private helper, used by `InsertEvent`, `InsertLedger` and `InsertReading`. Keep every existing error text word for word, and search `src/OcuRush/Test` for pins first. Update the class doc (l.1-10).
- `src/OcuRush/Engine/Config.cls`: `WeatherMode()` (default `recorded`), `WeatherUrl()`, `WeatherPoint()`, `SetWeather(mode, url, point)`, a parameter `WEATHERMODES = "live,recorded"`, and the keys `weatherMode`, `weatherUrl` and `weatherPoint`. Update the class doc.
- `src/OcuRush/Install/Installer.cls`. In `STEPS` (l.15), add `StepWeather` after `StepProduction`. **New** `StepWeather(root, profile)` after `StepProduction` (l.217-231), per Design Notes 6. Update the STEPS doc.
- `src/OcuRush/Engine/PlayThrough.cls` `Run` l.64-: call `Weather.Recorded(1)` before the first game and `Weather.Recorded(0)` on every way out, the catch included. One doc sentence: the play-through plays in recorded mode (Story 2.7's "Given ... recorded weather mode").
- Content schema (each `Extends (%RegisteredObject, %JSON.Adaptor)`, with `%JSONIGNOREINVALIDFIELD = 0`, `NARRATIVE` empty and `SLOTTED = 0`, as `Content/Forecast.cls` does):
  - **new** `Content/WeatherDay.cls`: `date` %String(MAXLEN=10) Required; `sample` %String(MAXLEN=64) Required.
  - **new** `Content/WeatherSample.cls`: `source` %String(MAXLEN=128) Required; `fetchedAt` %String(MAXLEN=20) Required; `coordinates` %String(MAXLEN=32) Required; `properties` As `WeatherProperties` Required.
  - **new** `Content/WeatherProperties.cls`: `updateTime`, `generatedAt` %String(MAXLEN=32); `periods` list Of `WeatherPeriod` Required.
  - **new** `Content/WeatherPeriod.cls`: `number` %Integer(MINVAL=1); `startTime`, `endTime` %String(MAXLEN=25) Required; `relativeHumidity` As `WeatherValue` Required.
  - **new** `Content/WeatherValue.cls`: `unitCode` %String(MAXLEN=32) Required; `value` %Integer(MINVAL=0, MAXVAL=100) Required.
  - `Content/Design.cls`: add `Property weather As list Of OcuRush.Content.WeatherDay;` with a doc saying it names the recorded sample of each game day (AD-4).
  - `Content/Season.cls` l.41: beside `sceneObjects`, add `Property sampleObjects As array Of OcuRush.Content.WeatherSample(%JSONINCLUDE = "NONE");`, keyed by sample name.
- `src/OcuRush/Content/Loader.cls` (878 lines). In `CheckSeason` (l.519-609), after the late trucks, add the weather checks of Design Notes 7. In `Run` (l.211-247), after the scenes, read each distinct sample `weather/<name>.json` once with `ReadObject`, walk it with `WalkObject(obj, ..#SCHEMA _ "WeatherSample", rel, "$")`, then check its values (`CheckSample`). `Import` (l.250-268) imports each accepted sample into `season.sampleObjects`. Add a check item to the class doc's list (l.10-33): the samples live in `weather/`, outside the season folder, and so outside `Hash`.
- `src/OcuRush/Season/Active.cls`: `Keep` (l.16-44) also stores `^OcuRush.Season("sample", <name>)` (the `%JSONExportToString` of each sample), and `Copy` (l.66-84) rebuilds `sampleObjects`. Add the layout line to the doc (l.1-9).
- Content:
  - `content/fixture-3day/season.json`: `design` gains `"weather": [{"date": "2026-12-14", "sample": "nws-2026-12-07"}, {"date": "2026-12-15", "sample": "nws-2026-12-08"}, {"date": "2026-12-16", "sample": "nws-2026-12-08"}]`, after `lateTrucks`, with the rest byte for byte. The generator ignores the new field (`Season/Generator.cls` reads only `idPrefix`, `forecasts` and `lateTrucks`), so the dataset does not change.
  - **New** `content/weather/nws-2026-12-07.json` and `content/weather/nws-2026-12-08.json`, exactly as Design Notes 1 builds them. `content/weather/.gitkeep` stays.
  - **New** `ASSETS.md` at the root, with the exact text of Design Notes 2.
  - `content/fixture-3day/playthrough.json`: rewritten by the content gate. The hash changes (`season.json` changes) and so does `rows.SC_Data.HumidityReading` (0 → 3). Commit the real change.
- Tests: see Tasks 7 and 8, and the shared surfaces under Verification.
- Read-only:
  - `Engine/Reset.cls` `Run` l.53, `InProgress` l.60, `ClearStore` l.344 (clears every `OcuRush.Store.*` class, so the new table too);
  - `Engine/WorldLock.cls` `Take`/`Release`/`Held`;
  - `Engine/Log.cls` `Refusal`/`Failure` l.104-112;
  - `Store/CallLog.cls` `Stamp` l.35;
  - `Product/Dataset.cls` `ListRecords` l.84 (filters) and `GetRecord` l.129;
  - `Install/Kit.cls` `Download` l.252 (the stdlib `urllib` pattern and the `User-Agent` `OcuRush`);
  - `Engine/ResetRegistry.cls` l.27 (`humidityreadings`, insert-only);
  - `Install/CustomObjects.cls` l.50-63 (the `HumidityReading` attributes: `peakAt` and `fetchedAt` String(20), `mode` String(16), `source` String(128), `payload` String(32000));
  - `Production/ChoiceOperation.cls` `Refuses` l.51 (the same run rule, written once in `Take`);
  - `Test/SupplierSceneCase.cls` `Advance` l.26 and `ChooseDay` l.53;
  - `Test/ApiCase.cls` `AdvanceDay` l.98;
  - `Test/GameCase.cls` `LogRows` l.126.

## Tasks & Acceptance

**Execution** (in this order):
1. Measure first, on `ocr-3-3-dev`, and record the results under Design Notes "Measured". Each item below is an inference until it is measured. If one is false, adapt as stated and record it under Spec Change Log.
   - (a) `Dataset.ListRecords("locations", ..., {"type": "Warehouse"})` returns one row, `LOC-WARE-001`. Record the form of its `coordinates`, `latitude` and `longitude`. If the filter or the API name differs, use what works. If `coordinates` is empty, read `latitude` and `longitude`.
   - (b) `GetRecord("humidityreadings", <uid>)` reads back an inserted reading, with its key names and `gameDate` form.
   - (c) In a production job, `Fetch` with `threading` and `join(3)` returns `timeout` after about 3 s from a stub that waits 10 s. If the thread does not run, fall back to `urlopen(timeout=3)` alone with the `$ZH` check in `Take`: past 3 s is `timeout`. Record this.
   - (d) The stub of Task 8 starts through `$ZF(-100, "/ASYNC", <python>, <script>, ...)` from a test process and answers on 127.0.0.1. Record the Python path (inference: `/usr/irissys/bin/irispython`). If that fails, run the stub in a Python thread inside the test process and show that it answers while the test waits on HTTP.
   - (e) The time a recorded-mode advance adds (ms), and one `Weather.Check` against the real service from the container (one `points` request). Print only the mode and whether the URL has the expected prefix and suffix.
2. Content schema, `Loader`, `Season.Active` and the two sample files (AC 5).
3. `Engine/Config.cls`, `Product/World.cls` `InsertReading` (AC 1, 6).
4. `Engine/Weather.cls`, `Store/WeatherCall.cls`, `Production/WeatherRequest.cls`, `WeatherOperation.cls`, `DecisionAdapter.cls`, `EntryService.cls`, `Install/ProductionItems.cls` (AC 1-3).
5. `Engine/Advance.cls`, `Engine/PlayThrough.cls`, `content/fixture-3day/season.json` (AC 1, 3).
6. `Install/Installer.cls` `StepWeather`, and `ASSETS.md` (AC 4, 5).
7. Pin updates (the shared surfaces): `PlayThroughRun` l.37 (`155|5|0` → `155|5|3`, and its message); `ChoiceHosts:TestTheEntryServiceTakesOnlyAChoiceRequest` l.95-101 (renamed `...TakesAChoiceOrAWeatherRequest`, a `WeatherRequest` is taken); `Installer` l.71-81 (the step order: `StepWeather` right after `StepProduction`); `ContentLoader:TestFixtureIsAccepted` (3 weather days, 2 samples with 24 periods each); `Reset` l.382 and l.664, `Advance` summary keys and any test that counts store classes or gateway members (search first).
8. New tests. 13 new `Test*` methods, so the declared count goes from 474 to 487 (the review pass added 6 more, 493):
   - **New** `Test/WeatherStub.cls` (a helper with no test): `Start(mode, arg, Output url) As %Status`. It writes the Python script from XData `Script` (standard library: `http.server`, `socketserver`, `sys`, `time.sleep` only; no clock read; no `json.load(`) to a temporary folder. It starts the stub as in Task 1 (d), bound to `127.0.0.1` on port 0. It waits up to 5 s for the ready file, which holds the port, and returns `http://127.0.0.1:<port>/forecast/hourly`. The modes are `ok <body file>` (200 with that file), `fail <code>` (that status, body `{}`), `slow <seconds>` (sleep, then 200 `{}`) and `points <body file>`. The stub serves one request and exits, or exits after 30 s with none (`server.timeout`).
   - **New** `Test/WeatherRule.cls` (pure):
     - `TestTheHoursAreTheFirstTwentyFourInUtc`: inline text of 26 periods at `-05:00` gives 24 hours, the first at `...T05:00:00Z`.
     - `TestABadAnswerIsRefused`: `{}`, 23 periods, a period without `relativeHumidity.value`, `value` null, 101 and text that is not JSON each give `bad-answer`.
     - `TestThePeakIsTheFirstHighestHour`: with ties, the earliest hour wins.
     - `TestTheWarehousePointIsRoundedToFourPlaces`: `Point("40.264070, -76.795410")` = `40.2641,-76.7954`; `Point("x")` = "".
   - **New** `Test/Weather.cls` extends `Test.SupplierSceneCase` (real HTTP; each test resets and restores the weather config it changed in `OnAfterOneTest`):
     - `TestEachAdvanceWritesTheDaysRecordedReading` (AC 1, 7; Rule 3; the Integration AC). Days 1 to 3, with `ChooseDay(state, 0)`. After each advance it checks the Matrix "Recorded day" row against the literals there. The 24 `hours` equal the accepted sample's periods (`Season.Active.Copy`), converted by the test's own ObjectScript, not by `Weather.Hours`. `ListRecords("humidityreadings", ..., {"run": <run>})` counts *d* rows. The call log holds one `GET` of the reading's path with the run, the day and the uid. The advance's reply keys stay `run`, `game` and `events`. Then `POST /game`: no reading of the old run is left, and `Snapshot.Differences` with the starting snapshot is empty.
     - `TestALiveForecastIsUsedWhenItAnswers` (AC 2): live mode, stub `ok` with day 1's sample; the Matrix "Live answers" row; `fetchedAt` between `Stamp()` cut to seconds before and after.
     - `TestAFailedLiveFetchFallsBackToTheSample` (AC 2): stub `fail 503`; the Matrix row; one engine-log row (`LogRows`, code `weather-fallback`, count and subject only).
     - `TestASlowLiveFetchFallsBackWithinThreeSeconds` (AC 2): stub `slow 10`; `fallback` `timeout`; `fetchMs` from 2900 to 3500; the advance answers 200.
     - `TestAStaleRequestWritesNoReading` (AC 3): inserts a `WeatherCall` for run − 1 and day 1. Within 6 s its `Outcome` is `refused`; `GetRecord` of `OCR-<run−1>-D1-humidity-1` answers 404; there is one `stale-run` refusal from `OcuRush.Engine.Weather:Take`. The row is deleted after.
     - `TestTheCallComesBeforePhaseOneOutsideTheLock` (AC 3; DW-3). In-process, it uses a **new** `Test/AdvanceWeatherDouble.cls` (`Extends OcuRush.Engine.Advance`, `Parameter WEATHER = "OcuRush.Test.WeatherProbeDouble"`) and a **new** `Test/WeatherProbeDouble.cls`, whose `Call` records `WorldLock.Held()`, the game's status and the count of `Store.Scene` rows of the day, and then calls the real `Engine.Weather.Call`. On day 1: the lock is not held, the game is not `raising`, there are 0 scene rows, and `summary.weather.uid` is the day's reading. `Reset.SyncCubes()` runs after the day.
   - `Test/ContentLoader.cls`: **new** `TestTheWeatherSamplesAreChecked` (AC 5). A temporary content folder holds a season and samples with each fault of Design Notes 7. Each fault is reported once, with its file and path. A season without `weather` loads with no fault.
   - `Test/Installer.cls` (AC 4):
     - **new** `TestTheWeatherCheckSetsTheMode`: `Weather.Check` against stub `points` bodies: a `forecastHourly` with the expected prefix and suffix gives `live`, the URL and the point; `fail 404` gives `recorded` with `http-404`; a `forecastHourly` on another host gives `recorded` with `bad-answer`. `StepWeather(root, "test")` sets `recorded` with no URL. The config is restored after.
     - **new** `TestTheWarehousePointIsTheKitsCoordinates`: `Weather.Warehouse(.point)` is `40.2641,-76.7954` (the kit's `LOC-WARE-001` row at the pinned commit is `40.264070, -76.795410`).
9. Hermeticity, the gates and the mutations (Verification).

**Acceptance Criteria:**
- AC 1 (Story AC, recorded mode; AD-14; Rule 3; the Integration AC). Given `fixture-3day` on a `test`-profile stack, when each of days 1 to 3 is advanced over real HTTP as the unprivileged web user, then `OcuRush Weather` writes that day's one `HumidityReading` row, as the Matrix "Recorded day" row says, and the advance reads it back through the gateway with the run, the day and the uid. (`Weather:TestEachAdvance…`)
- AC 2 (Story AC, live mode and fallback; Rule 3). Given live mode with a local stub as the forecast URL, when a day is advanced over HTTP, then a stub that answers gives a `live` reading with the real fetch time, and a stub that fails or takes longer than 3 s gives the day's recorded reading, with the reason in the payload and in the engine log, within the 3 s bound. (`Weather:TestALive…`, `TestAFailed…`, `TestASlow…`, `WeatherRule`)
- AC 3 (DW-3; AD-5). Given an advance, when it calls the weather, then the call comes after the refusal check and before phase 1, with the world lock not held and the run on the request, and phase 1 has the reading in `summary.weather`. A request of an earlier run writes nothing. (`Weather:TestTheCallComes…`, `TestAStale…`)
- AC 4 (Story AC, the installer check). Given the installer, when `StepWeather` runs, then the `test` profile sets `recorded` with no request. The `local` and `demo` profiles set `live`, with the stored hourly URL and the rounded point, only when the warehouse's coordinates resolve at the forecast service to an `api.weather.gov` hourly-forecast URL, and `recorded` otherwise. (`Installer:TestTheWeather…`, `TestTheWarehousePoint…`)
- AC 5 (Story AC, samples and `ASSETS.md`). Given the two committed samples (wet 93, dry 82), when the season loads, then the loader accepts them and refuses each fault of Design Notes 7 with its file and path. `ASSETS.md` lists each sample with its source, fetch time and public-domain status, word for word as Design Notes 2. (`ContentLoader`, the manual check)
- AC 6 (AD-15, AD-1, AD-13, AD-19; the gates). Given the story's tree on fresh `ocr-3-3-*` stacks, when the unit gate (`Boundary`, `Clock`, `WebApps`, `Production` and `ResetRegistry` included), the shell suite and `ci/content-gate.sh <stack> fixture-3day` run, then all pass, with 493 declared and run. `OcuRush Weather` is in the production and survives its restart. `playthrough.json` records 3 humidity rows and the new hash.
- AC 7 (AD-5). Given a game with readings, when a new game starts, then the readings and the store's weather calls are gone and the starting fingerprint is back. (`Weather:TestEachAdvance…`, the existing `Reset` tests)

### Review Findings

Code review, 2026-12-06 (four layers, `full-opus`: Blind Hunter, Edge Case Hunter, Verification Gap, Acceptance Auditor; diff `32ed10f..` working tree). Kept: high 0, medium 4, low 12; rejected 15. Every patch was applied in this pass. The unit gate was run again after the last patch on a fresh stack: 495 declared and run, 0 failed.

- [x] [Review][Patch] [medium] `Engine.Weather.StatusText` copied `Engine.Log.StatusText`, which was already public (AA; Rule 2). The private copy is gone, and `Take` calls `Engine.Log.StatusText`, which also strips the prefix from every line of a status of several errors. Fix-risk low. [src/OcuRush/Engine/Weather.cls]
- [x] [Review][Patch] [medium] The live-mode test served day 1's own sample, so a live reading built from the recorded hours passed it (VG; Rule 19). The stub now serves the dry sample on day 1, and the test asserts peak `82|2026-12-09T03:00:00Z` and the dry sample's hours. mutation M1 below. [src/OcuRush/Test/Weather.cls]
- [x] [Review][Patch] [medium] AC 4's "the `test` profile makes no request" was not pinned (VG). The test-profile step is now handed a stub's points address, and the test asserts that the stub received no request. mutation M2 below. [src/OcuRush/Test/Installer.cls]
- [x] [Review][Patch] [medium] Recorded-mode tests relied on the mode the stack stored (VG; Rule 19 hermeticity). A stored `live` mode with the real hourly address, left behind by a killed `Installer` run, would have made later advances call api.weather.gov. Changes:
  - `GameCase.OnBeforeOneTest` keeps the weather settings and stores `recorded` with no address; they are put back after the test.
  - `ScratchCase.KeepWeather` keeps only the first call's settings, and `Weather`'s own hook is removed.
  - `Installer` uses a closed local address where it stored the real one.
  [src/OcuRush/Test/GameCase.cls, ScratchCase.cls, Weather.cls, Installer.cls]
- [x] [Review][Patch] [low] The `not-reached` fallback code was never exercised (VG). `TestAFailedLiveFetchFallsBackToTheSample` gains a case for an address on 127.0.0.1 that nothing listens at. mutation M3 below. [src/OcuRush/Test/Weather.cls]
- [x] [Review][Patch] [low] AC 6's "survives its restart" had no test that could fail (VG; Rule 19 mutation line). `Production:TestRestartKeepsConfig` now checks that `OcuRush Weather` runs its one job again, and the pool test checks that it keeps 1 job. mutation M4 below. [src/OcuRush/Test/Production.cls]
- [x] [Review][Patch] [low] The class doc of `Advance` said "phase 1 has the reading in `summary.weather`", and a test label said "phase 1 had the wet day's peak" (AA, EC, BH). In the code, `summary.weather` is set after `Commit`, as the Code Map says ("set with `day`/`date`/`world`"). The docs and the label now say what the code does: the reading is written and read back before detection, and the summary carries it once phase 1 has committed. For 3.3b: the detector takes the reading `Weather.Call` returned before `Events`; `summary.weather` is the advance's output. [src/OcuRush/Engine/Advance.cls, src/OcuRush/Test/Weather.cls]
- [x] [Review][Patch] [low] Some docs were stale (AA, BH, VG):
  - `Advance` method doc: `weather` was missing from the summary keys, and "rolls everything back" was wrong, because the reading written before phase 1 stays;
  - `PlayThroughRun` said "no humidity reading";
  - `Advance:TestAFailedWorldStepRollsTheWholeAdvanceBack`'s doc.
  [src/OcuRush/Engine/Advance.cls, src/OcuRush/Test/PlayThroughRun.cls, src/OcuRush/Test/Advance.cls]
- [x] [Review][Patch] [low] The no-lock and no-transaction pins of the production hosts did not cover the new host and store class (BH). `Boundary:TestTheSceneProcessTakesNoLock` and `TestTheProductionHostsOpenNoTransaction` now scan `Production.WeatherOperation` and `Store.WeatherCall`. [src/OcuRush/Test/Boundary.cls]
- [x] [Review][Patch] [low] `Engine.Weather.HOURS` and `Content.Loader.SAMPLEHOURS` are two sources for the same value (BH). If `HOURS` were raised, the loader would accept samples that the engine then refuses, and every recorded advance would fail. `WeatherRule` now pins that the two are equal. [src/OcuRush/Test/WeatherRule.cls]
- [x] [Review][Patch] [low] Two assertion labels claimed checks the assertions cannot make (VG): `Advance` "and made no second call", where the unique index keeps one row (the call-log count is the real check), and `Weather` "the same call row was armed again". Both labels now state what is checked. [src/OcuRush/Test/Advance.cls, src/OcuRush/Test/Weather.cls]
- [x] [Review][Patch] [low] QA's `Advance:TestARefusedAdvanceMakesNoWeatherCall` played a day in-process without syncing the cubes (AA). It now calls `Reset.SyncCubes()` after the day. [src/OcuRush/Test/Advance.cls]
- [x] [Review][Decision] [low] The installer's `Weather:` line can state an untrue reason (AA and this review). A failed read of the locations prints "Weather: recorded (the product holds 0 warehouses, not one)". A runtime error inside `Check` prints "...: not-reached", and the point may be empty. Both are public text beyond U-54 that a judge reads in the install log. Resolved as `decision-pending` for the lead: **DW-132** (owner burndown).
- [x] [Review][Defer] [low] DW-131: `DecisionAdapter.OnTask` skips the weather loop when the decision loop failed in the same pass. Closed `wontfix-theoretical` (ledger). A claim is never undone, so a failed choice send is never tried again. Each failing pending decision delays the weather loop by one 0.1 s pass. The advance's `day-in-play` check also keeps it from running while decisions are still unsent. It becomes real only if `Decision.Claim` or `Unsent` throws on every pass.
- [x] [Review][Defer] [low] `Weather.Warehouse`'s "not exactly one warehouse" and "no coordinates" branches have no test (VG). Closed `wontfix-accepted`, reopen_if: the product's locations hold other than one `Warehouse` row. The kit has exactly one. A test needs a double of the locations read, and the wording of these branches waits on DW-132.
- [x] [Review][Defer] [low] The advance now waits for `OcuRush Weather` while holding the turn: up to +3 s live, or 6 s when the call goes unanswered. `TurnLock` waits 5 s, so a state read during that time may answer `busy` (EC). This is the same root cause as DW-105 (routed to 4-2), so an occurrence was appended. The live wait itself is 3.3c's (U-54).

Rejected (15):
- `low` A late outcome can land on a re-armed call, and `WAITSECONDS` (6) is shorter than the item's worst case of a 3 s fetch plus a 10 s world-lock wait (EC, BH). Closed `wontfix-theoretical`. Reaching it needs another holder of the world lock during an advance's call. The turn is held then, and every scene of the day is `applied` before the refusal check passes. The suggested `Attempt` column would be stored data beyond U-54. Real if a `WeatherCall` row ends `written` after its advance answered "no answer within 6 seconds".
- `low` A `written` call whose reading was deleted outside a reset (EC). Theoretical: only reset deletes readings, and reset clears the store too.
- `low` `Make`'s live branch throwing gives no fallback (EC). Theoretical: `Fetch` catches every request error inside its thread. A throw needs a thread that cannot start, or an answer over the 3.6 MB string limit (NWS answers about 160 KB). Real if `Take` writes a `weather-error` row for a live call.
- `low` A resolved hourly address longer than 128 characters (EC). The earlier rejection stands; no new evidence.
- `low` A server that trickles bytes could pile up `Fetch` threads (EC). Theoretical: the forecast service sends whole answers. The 3 s bound on the advance holds regardless (`join`).
- `low` Periods out of order or not an hour apart (EC). The earlier rejection stands.
- `false` The `iris` module in `Resolve` breaks "standard library only" (AA). `iris` is IRIS's own Embedded Python host module: nothing is installed and no dependency is added. The Stack row's rule is about packages.
- `false` The reason for the `WeatherCall` copy is missing from the commit (AA). Rule 2 accepts the reason in the spec, and the Code Map states it.
- `low` The spec's counts lag behind (AC 6 says 493; the frontmatter `deferred` list) (AA). The fix would edit the spec under review. The declared count is 495: 474 plus 21.
- `low` `ci/install-test.sh` does not check the `Weather:` line (BH). Spec-bound: the Manual check allows only the one-line ci edit. The edit also could not be run here without a real request. `Installer` pins `StepWeather` in `STEPS`.
- `low` `docs/api.md` does not describe the weather step (BH). Spec-bound: the Never list forbids editing it.
- `low` The `WeatherCall` methods have no direct test (BH). Every behavior the advance relies on is exercised: the claim in every advance, the re-arm in `TestAnUnansweredCall…`, the written row left alone in `Advance`'s retried day, and the reset clearing it in `TestEachAdvance…`. A double claim or a `Finish` on a removed row does no harm: DW-129's test shows that a second `Take` ends `written`.
- `false` `PlayThrough.Run` turns the override off twice (BH). `Recorded(0)` is idempotent, so this does no harm.
- `false` `Advance`'s `WeatherRows() = "0/0"` at the start cannot fail (VG). It checks the test's precondition and does not pin behavior.
- `low` The "No answer" test relies on `ChoiceHosts.PausePoll`'s fixed 0.4 s pause (VG). Closed `wontfix-accepted`, reopen_if: `TestAnUnansweredCallStopsTheAdvanceBeforePhaseOne` goes red with outcome `refused`. The helper is shared with `ChoiceHosts`, and the race has not been seen in any run.

## Spec Change Log

Implement pass, 2026-12-06. No measurement contradicted the plan, so no fallback was taken. Where the code goes beyond the spec's member list or touches a surface the spec did not name:
- `Engine.Weather` has private helpers `Uid`, `Make`, `Stale`, `Stopped`, `StatusText` and the Python `Parse` behind `Hours(text)` (so `Hours` keeps one argument and `HOURS` stays its one source), and the parameters `COUNTER`, `READINGS` and `LOCATIONS`. `Warehouse` returns 1 or 0 (the spec gave Output arguments only). A failed read of the locations counts as no warehouse: the problem text is the ruled "the product holds 0 warehouses, not one" (the ruled texts have no line for a failed read).
- `Product.World.CheckRow` is the one private helper the three inserts share (`Parameter SOURCEMAX` is new). Existing error texts are word for word; the checks of a row with several faults run in the helper's order first (uid, run and day, date shape, payload, date exists), then the caller's own.
- `Production.WeatherOperation` has `Parameter ENGINE` (a test double may name another class); its method is `Take`.
- `Install.Installer.WeatherLine` is a pure helper that `StepWeather` prints through, so the two `local`/`demo` lines are tested with no request.
- Doubles beyond the spec's two: `Test.WeatherSkipDouble` (the weather step of `Test.AdvanceDouble`, which skips the call while `SkipEarlyCheck` is on, so `Advance:TestARefusalUnderTheLockReachesTheSummary` still reaches the check under the lock of a game that is being reset).
- Existing tests changed for the new shape: `Advance:TestAFailedWorldStepRollsTheWholeAdvanceBack` (the failed day leaves its reading, the fingerprint differs in `SC_Data.HumidityReading` only; it also pins the retried day: one call row, no second request), `GameCase.Unclean` (also counts `OcuRush_Store.WeatherCall`), `Issues:TestTheSecondKindNeedsItsOwnDefinition` and `SeasonActivation.WriteContent` (the scratch copy of the active season also writes its samples), `World:TestNoProductReadRunsUnderTheLock` and the refusal asserts for `InsertReading`, `ProductMemberMap` (78 methods).
- `ci/install-test.sh` line 138 pins the install's `Production:` line; it now reads `... added OcuRush Choice; added OcuRush Weather; Queue Issue ...`. The implement pass left it, reading the manual check below as a ban; the lead's stage made this one-line edit (the clean-clone install test would fail without it, and the spec's Never list does not name `ci/`). Not run (it is not in AC 6).

## Review Triage Log

### 2026-12-06 - Review pass
- verdicts: 30 entries (one row per root cause; the four layers' overlapping findings are merged and name their layers) - high 0, medium 6, low 24, false 0, maybe-false 0; routes: patch 10, defer 3, reject 17
- findings:
  - `[medium]` `patch` Matrix row "No answer within 6 s" has no test (VG, IA, BH) - `Weather:TestAnUnansweredCallStopsTheAdvanceBeforePhaseOne` added (a paused poller, a retry that re-arms).
  - `[medium]` `patch` `resetting` refusal of `Weather.Take` unpinned (VG, IA, BH) - `TestAStaleRequestWritesNoReading` extended.
  - `[medium]` `patch` Matrix row "No samples" has no test (VG, IA) - `WeatherRule:TestASampleIsFoundByItsDate` and `Weather:TestASeasonWithNoWeatherMakesNoCall` added.
  - `[medium]` `patch` Installer `local`/`demo` composition (`SetWeather` argument order, stored URL and point, printed line) unpinned (VG, IA, BH) - `StepWeather` takes an optional points URL; `Installer:TestTheLocalAndDemoStepsStoreWhatTheCheckFound` added.
  - `[medium]` `patch` The stub never checks the request path or headers (VG) - `WeatherStub.Seen()`; `TestTheWeatherCheckSetsTheMode` and `TestALiveForecastIsUsedWhenItAnswers` assert the path, `User-Agent` `OcuRush` and `Accept`.
  - `[medium]` `patch` The play-through's forced recorded mode is unpinned (VG, IA) - `PlayThroughRun` and `PlayThroughFault` tests added.
  - `[low]` `patch` `Weather.Parse` raises on NaN, Infinity, 1e999 or a UTC overflow, so a live answer cannot fall back (EC, BH) - the conversions moved into the try; `WeatherRule:TestABadAnswerIsRefused` gained four cases.
  - `[low]` `patch` AC 7's store half and AC 6's restart claim have no `mutation:` line (VG) - recorded in `## Verification`.
  - `[low]` `patch` `WeatherStub` leaves its temp files (BH, VG) - `Clean()` added.
  - `[low]` `patch` `ci/install-test.sh` pins the old `Production:` line (implement report) - the one-line edit is made (Spec Change Log).
  - `[low]` `defer` "Insert failed but the row exists" branch of `Take` untested (VG, BH) - deferred.
  - `[low]` `defer` No test that a refused advance leaves no `WeatherCall` or reading row (VG, EC) - deferred.
  - `[low]` `defer` `DecisionAdapter.OnTask` skips the weather loop for a pass whose decision loop failed (VG) - deferred.
  - `[low]` `reject` The weather samples are outside `Loader.Hash`, so a sample edit does not make `playthrough.json` stale (BH, EC, VG) - by-design: the samples' place and the report's content are the spec's Code Map; `playthrough.json` records counts, not values; an edit to a sample is a reviewed committed change listed in `ASSETS.md`.
  - `[low]` `reject` A reading and its call row stay after a refused or rolled-back advance (BH, EC, IA) - by-design: the spec's "Retried day" row reuses the written reading; `TestAFailedWorldStepRollsTheWholeAdvanceBack` pins that.
  - `[low]` `reject` The loader checks only 24 periods, valid times (not contiguity or the day) (BH, EC) - recorded samples are committed data checked against the spec's values; the guard adds branches for a case no one can reach.
  - `[low]` `reject` Live and recorded windows differ; the live payload drops `updateTime` (BH) - by-design: the ruled payload keys.
  - `[low]` `reject` A stored URL longer than 128 characters or an empty point fails the write with no fallback (BH, EC) - the installer only stores a URL that starts and ends as the ruled address (about 60 characters); no reachable path.
  - `[low]` `reject` `SetWeather` and `Fetch` do not check the URL scheme (BH, EC) - only the installer calls `SetWeather`, after `Check`; no reachable path.
  - `[low]` `reject` `InsertReading` checks `peakAt` and `fetchedAt` by shape (BH) - the engine builds both from a parsed hour and the stamp; theoretical.
  - `[low]` `reject` `ci/install-test.sh` does not assert a `Weather:` line and the build makes one real request (BH) - the request is ruled (Design Notes 11); the line is `live` or `recorded` by network, so no fixed assertion fits.
  - `[low]` `reject` A re-armed row with `Sent` 1 and no outcome allows a second `Take` (EC) - the second `Take` finds the row and ends `written`; no wrong outcome.
  - `[low]` `reject` `WeatherOperation.Take` skips `Finish` if the engine throws (EC) - `Engine.Weather.Take` never throws (its Catch returns).
  - `[low]` `reject` A duplicate uid with other content reported as written (EC) - only this path writes the uid; theoretical.
  - `[low]` `reject` `Point` for a coordinate between -1 and 1 (EC) - the warehouse is in Pennsylvania; theoretical.
  - `[low]` `reject` Outcome `written` while the reading is gone (EC) - reset clears both; theoretical.
  - `[low]` `reject` `ASSETS.md` line 13 claims more than the code reads (EC) - ruled text, word for word (U-54).
  - `[low]` `reject` No user-facing note about the outbound requests (BH) - the README is not in this story; `ASSETS.md` and the installer lines are the ruled text.
  - `[low]` `reject` A timing assertion of 2900 to 3500 ms can flake (BH, VG) - the spec requires that bound.
  - `[low]` `reject` Intent Alignment: no divergence between the intent and the diff beyond the unpinned rows above (IA) - descriptive.

## Design Notes

### Public text and stored data: for the lead's ruling (veto window; planned in full, and built as written unless vetoed)

**1. The recorded samples (owner-fixed value: NWS samples are US government public-domain data).** Fetched during planning from inside this run, with the `User-Agent` `OcuRush`:
- Points: `GET https://api.weather.gov/points/40.2641,-76.7954` at `2026-12-06T10:57:24Z` answered 200 in 0.14 s: `gridId` `CTP`, `gridX` 109, `gridY` 38, `forecastHourly` `https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly`, time zone `America/New_York`.
- Hourly: `GET` of that URL at `2026-12-06T10:57:29Z` answered 200 in 0.35 s (162,856 bytes, 156 periods). `updateTime` `2026-12-06T09:35:58+00:00`, `generatedAt` `2026-12-06T10:57:29+00:00`.
- The warehouse is `LOC-WARE-001` in the kit's `locations.csv` at commit `90f15b90…` (SHA-256 matches the manifest), coordinates `40.264070, -76.795410`, rounded `40.2641,-76.7954`.
- Each sample keeps that forecast's 24 periods of one Eastern-time calendar day. Its file is exactly this (2-space indent, one period per line, a final line feed):
  ```
  {
    "source": "https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly",
    "fetchedAt": "2026-12-06T10:57:29Z",
    "coordinates": "40.2641,-76.7954",
    "properties": {
      "updateTime": "2026-12-06T09:35:58+00:00",
      "generatedAt": "2026-12-06T10:57:29+00:00",
      "periods": [
        {"number": N, "startTime": "D T<hh>:00:00-05:00", "endTime": "<the next hour, -05:00>", "relativeHumidity": {"unitCode": "wmoUnit:percent", "value": V}},
        ...
      ]
    }
  }
  ```
  - `nws-2026-12-07.json`: `number` 20 to 43, start `2026-12-07T00:00:00-05:00` to `2026-12-07T23:00:00-05:00` (the last ends `2026-12-08T00:00:00-05:00`). `value`, in order: 93, 93, 92, 92, 89, 92, 92, 88, 86, 76, 68, 69, 62, 57, 59, 58, 56, 58, 60, 62, 64, 64, 67, 70. Peak 93, first at `2026-12-07T05:00:00Z`.
  - `nws-2026-12-08.json`: `number` 44 to 67, start `2026-12-08T00:00:00-05:00` to `2026-12-08T23:00:00-05:00`. `value`: 67, 69, 72, 72, 75, 81, 81, 81, 78, 75, 73, 67, 62, 60, 58, 58, 60, 62, 70, 75, 79, 78, 82, 82. Peak 82, first at `2026-12-09T03:00:00Z`.
- These are the only fields kept. The rest of the NWS answer (geometry, temperature, wind, text) is dropped. The scratch copy of the full answer is not committed.

**2. `ASSETS.md` (new public file), exactly:**

> # Assets
>
> This file lists every asset in this repository that OcuRush did not make itself, with its source and license.
>
> ## Recorded weather forecasts
>
> The game's recorded humidity samples are hourly forecasts from the United States National Weather Service, fetched from its public API at api.weather.gov for the warehouse in the contest's data, at 40.2641, -76.7954 (its coordinates rounded to 4 decimal places). Each file keeps the 24 hourly periods of one day of one forecast, with only the fields the game reads: each hour's start time, end time and relative humidity, and the forecast's update and generation times. The game uses a sample when it plays in recorded mode, and in live mode when the live forecast fails or takes longer than 3 seconds.
>
> National Weather Service data is a work of the United States government and is in the public domain.
>
> | File | Source | Fetched (UTC) | Hours | Highest humidity | License |
> | --- | --- | --- | --- | --- | --- |
> | `content/weather/nws-2026-12-07.json` | https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly | 2026-12-06 10:57:29 | December 7, 2026, midnight to midnight, Eastern Standard Time | 93% | US government public domain |
> | `content/weather/nws-2026-12-08.json` | https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly | 2026-12-06 10:57:29 | December 8, 2026, midnight to midnight, Eastern Standard Time | 82% | US government public domain |

**3. Installer output (printed at install), exactly:**
- `Weather: recorded (profile test, no forecast request)`
- `Weather: live (the forecast service resolves the warehouse at <point>)`
- `Weather: recorded (<reason>)`. The reason is one of:
  - `the product holds <n> warehouses, not one`
  - `the warehouse has no coordinates in the product's data`
  - `the forecast service did not resolve the warehouse at <point>: <code>`. `<code>` is `http-<status>`, `timeout`, `not-reached` or `bad-answer`.

**4. `OcuRush.Engine.Weather`, the contract:**
- `Mode()` is the process override `^||OcuRush.Weather("mode")` when one is set, else `Config.WeatherMode()`. `Recorded(on)` sets or kills the override; only the play-through uses it.
- `SampleFor(season, date)` is the sample name of `date` in `season.design.weather`, or "".
- `Call(run, day, date, sample, Output reading)` runs in the advance, with no world lock:
  - `WeatherCall.Arm(run, day, date, ..Mode(), sample)`;
  - polls `OutcomeOf` every `POLLSECONDS` until there is an outcome or `WAITSECONDS` have passed (`Advance.Now()`);
  - on `written`, reads `GetRecord("humidityreadings", uid, , {run, day, eventUid: uid})` into `{uid, peakHumidity, peakAt, fetchedAt, mode, source, payload}`, with the payload parsed;
  - otherwise returns the error "The weather reading of day <day> was not written (<outcome, or: no answer within 6 seconds>), so the day was not played."
- `Take(run, day, date, mode, sample, Output outcome)` runs in the item's job:
  1. A reset in progress, or a run that is not `Reset.Run()`, gives `outcome` `refused` and a `Log.Refusal(SOURCE, "resetting"|"stale-run", ...)`, and nothing is fetched.
  2. In `live` mode:
     - with no `WeatherUrl()`, the code is `no-url`;
     - otherwise `Fetch(url, FETCHSECONDS, USERAGENT)`, timed with `Advance.Now()` into `fetchMs`. An error code from it, or `Hours` failing on the text (`bad-answer`), is the fallback code;
     - on success: `source` = the URL, `fetchedAt` = `$Extract(Store.CallLog.Stamp(), 1, 19) _ "Z"`, `coordinates` = `WeatherPoint()`.
  3. Otherwise, and on any fallback, the reading comes from `Hours` of the accepted sample's JSON (`Season.Active.Copy`, `sampleObjects.GetAt(sample)`), with its `source`, `fetchedAt` and `coordinates`.
  4. A fallback adds `Log.Failure(SOURCE, "weather-fallback", "<code>: <detail>", run, day, uid)`.
  5. `Peak(hours, .at)`.
  6. Under `WorldLock`: check the run again (as in step 1), then `Product.World.InsertReading(...)`, then release.
  7. If the insert fails, then after the release: `GetRecord` answers 200 → `written`, else `failed` with `Log.Failure(SOURCE, "weather-error", ...)`.
  8. Otherwise `outcome` is `written`.

  `Take` never throws and never holds the lock across a REST call.
- `Hours(text)` (Python, `json.loads`, `datetime.fromisoformat`, no clock) returns the JSON text `{"hours": [{"at": "<UTC>Z", "humidity": n}, ... the first 24 of properties.periods]}`, or `{"error": "bad-answer", "detail": "..."}` when the text is not JSON, has fewer than 24 periods, or has a time without an offset or a value that is not a whole number from 0 to 100.
- `Peak(hours, Output at)` is the highest humidity; `at` is the first hour that has it.
- `Fetch(url, seconds, agent)` (Python: `urllib.request`, `threading` with `join(seconds)`) returns `{"status", "text"}` or `{"error": "timeout"|"http-<n>"|"not-reached", "detail"}`. Its headers are `User-Agent` and `Accept: application/geo+json`.
- `Resolve(pointsUrl, point, seconds, agent)` (Python) returns `{"forecastHourly": "<url>"}` or `{"error", "detail"}`.
- `Point(text)`: two numbers split by a comma, each rounded to 4 places (`$FNumber(x, "", 4)`, canonical number), joined by `,`. "" when the text is not that.
- `Warehouse(Output point, Output problem)`: the `locations` rows with `type` `Warehouse` (Task 1 (a)). Exactly one, with coordinates, gives its `Point`; otherwise `problem` is the reason text of item 3.
- `Check(Output mode, Output url, Output point, Output reason, pointsUrl = ..#POINTSURL)`:
  - `Warehouse`, then `Resolve`;
  - `live` only when `forecastHourly` starts `FORECASTPREFIX` (`https://api.weather.gov/gridpoints/`) and ends `FORECASTSUFFIX` (`/forecast/hourly`), else `bad-answer`;
  - otherwise `recorded`, with item 3's reason.

  It never returns an error.
- The payload of a reading has these keys:
  - `requested`: `live` or `recorded`;
  - `coordinates`;
  - `sample`, when the sample was used;
  - `fallback`, only on a fallback;
  - `fetchMs`, when a live fetch was tried;
  - `hours`.

**5. Stored data (each new):**
- (a) The store table `OcuRush_Store.WeatherCall` (`OcuRush.Store.WeatherCall`):
  - columns: `Run` %Integer Required, `Day` %Integer Required, `GameDate` %String(10), `Mode` %String(16) (the requested mode), `Sample` %String(64), `Sent` %Boolean (initially 0) and `Outcome` %String(16): "" until the item finishes, then `written`, `refused` or `failed`;
  - `Index RunDayIdx On (Run, Day) [ Unique ]`;
  - `Arm`: inserts, or on an existing row whose `Outcome` is not `written` sets `Sent` 0, `Outcome` "", `Mode`, `Sample` and `GameDate`; it returns the id;
  - also `OutcomeOf`, `Unsent`, `Claim` (row `{id, run, day, gameDate, mode, sample}`) and `Finish(id, outcome)`.

  The engine role's existing `OcuRush_Store` schema grant covers it, so no grant is added. Reset clears it with the store.
- (b) `SC_Data.HumidityReading` rows, written by the new (e) `Product.World.InsertReading(uid, run, day, gameDate, peakHumidity, peakAt, fetchedAt, mode, source, payload)` (`Inserts SC_Data.HumidityReading`):
  - it checks the uid (`OCR-`), the run, the day (at least 1), the ISO game date (written as the logical date), `peakHumidity` (a whole number from 0 to 100), `peakAt` and `fetchedAt` (`YYYY-MM-DDTHH:MM:SSZ`), `mode` (`live` or `recorded`), a non-empty `source` of at most 128 characters, and the payload against `PAYLOADMAX`;
  - it writes no `recordCreatedTime` or `lastUpdatedTime`, checks `SQLCODE` and that 1 row was inserted, and fails on a uid that is already there;
  - one row per run and day, wet or dry (the spine's `HumidityReading` convention). It is written by the production job, never by a player request.
- (c) `^OcuRush.Config`: `weatherMode` (`live`|`recorded`), `weatherUrl` and `weatherPoint` (AD-18: the profile sets the mode).
- (d) `^OcuRush.Season("sample", <name>)`: the accepted copy of each sample.
- (e) The season-file field `design.weather` (a list of `{date, sample}`) and the sample file format: five schema classes (`WeatherDay`, `WeatherSample`, `WeatherProperties`, `WeatherPeriod`, `WeatherValue`).
- (f) Engine-log codes from `OcuRush.Engine.Weather:Take`: `weather-fallback` and `weather-error` (failures); `stale-run` and `resetting` (refusals).
- (g) No KPI, custom-object attribute, registry entry, grant, role or web application.

**6. The new production item and the changed one:**
- `OcuRush Weather` (`OcuRush.Production.WeatherOperation`, pool 1, no adapter, no settings) is added through `Install.ProductionItems`, the installer's item list (AD-15).
- `OcuRush Entry`'s adapter now also claims weather calls and hands them over. `EntryService` sends them to `OcuRush Weather` with no wait.
- `StepWeather` (after `StepProduction`):
  - the `test` profile gives `SetWeather("recorded", "", "")`;
  - the `local` and `demo` profiles give `Weather.Check`, then `SetWeather(mode, url, point)`;
  - it prints item 3's line and always returns `$$$OK`.

**7. The loader's weather checks (content-author messages, exactly):**
- In `season.json`:
  - `$.design.weather[i].date`: "The date <d> is not a day of the season." / "The day <d> has a sample already.";
  - `$.design.weather`, when the list is not empty: "The day <d> has no weather sample.";
  - `$.design.weather[i].sample`: "A sample name must be lowercase kebab-case." / "The sample <s> has no file weather/<s>.json.".
- In `weather/<s>.json`, the schema walk's own messages (unknown field, required field, type, range), then:
  - `$.fetchedAt`: "The time must be written YYYY-MM-DDTHH:MM:SSZ.";
  - `$.source`: "The source must be an api.weather.gov address.";
  - `$.coordinates`: "The coordinates must be two numbers with at most 4 decimal places, written lat,lon.";
  - `$.properties.periods`: "A sample needs at least 24 hourly periods.";
  - `$.properties.periods[i].startTime` and `.endTime`: "The time must be written YYYY-MM-DDTHH:MM:SS+HH:MM.";
  - `$.properties.periods[i].relativeHumidity.unitCode`: "The unit must be wmoUnit:percent.".
- A season without `design.weather` is valid. Its advances make no weather call (Decided 3).

**8. External requests (the spine's "External requests" row: only the kit fetch and the weather fetch):**
- A `local` or `demo` install makes one `points` request. This includes the clean-clone install test (`ci/install-test.sh` runs the README's command, `local` profile) and the amd64 workflow. That is AD-14's check as written.
- Each live-mode advance makes one `GET` of the stored hourly URL.
- Nothing else, and no unit test or content gate. The amd64 workflow's content gate runs in recorded mode, because the play-through forces it.
- The `User-Agent` is `OcuRush` (the kit fetch's), with `Accept: application/geo+json`.
- The planning fetch is recorded in item 1.

**9. How the day step reaches the item (AD-1 with AD-14; the lead's call).**
- *Chosen (comply):* the advance records a `WeatherCall` row, `OcuRush Entry`'s existing polling adapter (0.1 s) claims it and sends it on, and the advance waits for its outcome, at most 6 s. This is U-26's ruling for choices, applied to the same problem. AD-1 needs no letter (k).
  - `OcuRush Weather` itself has no polling.
  - The day step's call is synchronous: it waits for the reading before phase 1.
  - The reading is written by the production job, so the player's request gains no grant.
  - Cost: up to about 0.1 s of extra latency per advance (Task 1 (e) measures it), and the turn lock is held while the advance waits (at most 6 s).
- *Alternative (needs an AD-1 amendment, owner-level by U7, as in 2.6):*
  - a letter (k) gateway method that calls `Ens.Director.CreateBusinessService` and `ProcessInput` in the request's process;
  - plus an `INSERT ON SC_Data.HumidityReading` grant to `OcuRushEngine` (`ENGINEGRANTS` and `Test.WebApps`), since the reading would then be written by the player's request.

  Not chosen.

**10. The fixture's sample per day, and what it means for 3.3b.** Day 1 is wet (peak 93); days 2 and 3 are dry (82). 3.3b's humidity threshold for `fixture-3day` must fall from 83 to 93 to have one wet and two dry days. A recommendation for 3.3b: 90. Day 1 has one scene today, so a humidity scene there makes two, and the busiest day stays at two scenes (DW-124's 1 s per extra scene). The real December forecast peaked at 94 at most, so a spike-style 95% threshold would make every day dry.

**11. Rulings the lead must make, item by item:**
- public text: items 2, 3 and 7;
- stored data: item 5 (a) to (f);
- the new production item and the Entry change: item 6;
- the external requests: item 8;
- the AD-1 path: item 9;
- the fixture mapping: item 10.

Roles, grants, web applications, authentication, gateway letters, the registry, custom objects and the spine: none change. Python: standard library only (`json`, `datetime`, `threading`, `urllib.request`, `urllib.error`, `socket`; the test stub adds `http.server`, `socketserver`, `sys` and `time.sleep`). No owner-only item. No number stated as a product target changes. No AC contradicts an AD's Rule, and no NFR is unmeasurable (Rule 5).

Two spine sentences the lead may want (Rule 20; not changed here):
- Concurrency: "The advance waits for `OcuRush Weather` before phase 1 holding only the turn lock; the item takes the world lock only around its insert."
- Config: the three weather keys.

### Measured (Task 1, `ocr-3-3-dev`, 2026-12-06)

- (a) `Dataset.ListRecords("locations", .rows, 1000, "", {"type": "Warehouse"})` returns 1 row, `LOC-WARE-001`. Its keys are `uid`, `name`, `type`, `status`, `street`, `city`, `stateProvince`, `country`, `postalCode`, `coordinates`, `recordCreatedTime`, `lastUpdatedTime`. `coordinates` is the string `40.264070, -76.795410`; there is no `latitude` or `longitude` key. `Point` of it is `40.2641,-76.7954`.
- (b) `GetRecord("humidityreadings", <uid>)` reads an inserted reading back with `uid`, `run` (number), `day` (number), `gameDate` (`2026-12-14`), `peakHumidity` (number), `peakAt`, `fetchedAt`, `mode`, `source`, `payload` (a JSON string) and the two times the product sets itself (`recordCreatedTime`, `lastUpdatedTime`) although `InsertReading` writes neither.
- (c) `Fetch` with a thread and `join(3)` against a stub that waits 10 s gave `timeout` after 3.03 s from a session process; inside the production job the slow test's `fetchMs` lay in 2900 to 3500. No fallback was needed.
- (d) The stub starts from a test process through `$ZF(-100, "/ASYNC", <install dir>bin/irispython, <script>, ...)` (`/usr/irissys/bin/irispython`, Python 3.12.3), binds 127.0.0.1 on port 0 and answers in each of its four modes.
- (e) `Weather.Call` took 96, 112, 91, 132 and 89 ms (5 calls, recorded mode): about 0.1 s added to an advance. One `points` request against the real service from the container gave mode `live`, the expected `https://api.weather.gov/gridpoints/` prefix, point `40.2641,-76.7954`, in 0.21 s.

### Decided in-stage (each reversible inside this story)
1. *The item is a business operation.* `OcuRush Weather` is `WeatherOperation`, an operation, not the seed's `WeatherService`. A service with no adapter can only be started by an `Ens.Director` call. The seed's class names do not bind.
2. *The engine logic lives in the engine.* `Engine.Weather` holds the logic, and the item is a thin host, as the scene process calls the composer. Tests call `Engine.Weather` and never `%New` a host.
3. *A season without samples makes no call.* `design.weather` is optional, as `lateTrucks` is. A season without it has no weather, no call and no reading. The shipped seasons have it, so the inline test seasons in `ContentLoader` need no change.
4. *One parser for both modes.* A sample keeps the NWS answer's own shape (`properties.periods`), trimmed, so one `Hours` parser reads live answers and samples. The sample is checked by schema classes like any content.
5. *The window.* The reading is the first 24 hourly periods of the forecast: the next 24 hours for a live fetch, and the sample's 24 for a recorded one. The peak's hour is the first that reaches the peak.
6. *Where the reading is read.* The advance reads the reading back through `Dataset.GetRecord` (AD-8: logged with run, day and uid), and passes it to phase 1 in `summary.weather`. 3.3b's detector reads it there. In 3.3 nothing detects humidity.
7. *Recorded `fetchedAt`.* A recorded reading's `fetchedAt` and `source` are the sample's real fetch time and URL, never the time it was used. `mode` and `payload.sample` say it is a sample.
8. *No new clock read.* `fetchedAt` comes from `Store.CallLog.Stamp()`, and the fetch time from `Advance.Now()`. `Test.Clock` is unchanged.
9. *The fallback bound is enforced in Python.* The 3 s bound is `join(3)` on a daemon thread, which needs no clock read. A late thread is abandoned and ends at its socket timeout (3 s).
10. *The installer never stops on the check.* Recorded mode is always a safe answer.
11. *No split.* The change is about 1,400 lines in about 35 files. 18 of them are new and mostly small: 9 source classes, 2 samples, `ASSETS.md`, and 4 test classes with 2 doubles. 3.1c was 1,216 insertions in 41 files and finished in one pass, so this is about 1.15 times its size. The seam, if the implement pass runs short: 3.3c "live mode" (`Fetch`, `Resolve`, `Check`, `StepWeather`'s live branch and the stub tests). The recorded path, the item, the reading and the samples are one goal.
12. *Planning probes.*
    - The tree was clean (HEAD `a8fc4fb37c16f39e2fa0d0d385e84ad6384fea0d`, branch `OCR-epic3`).
    - No stack was started, and the dev slot was not called.
    - External: the kit's `locations.csv` from GitHub at the pinned commit, and the two NWS requests of item 1. Downloaded files stayed in the scratchpad.

### Governing ADs (Rule 6)
- AD-1: no `Ens*` call in the engine; the new (e) `InsertReading`; reads through `Dataset`; no letter (item 9).
- AD-2: the reading is the humidity event record (AD-2's `HumidityReading` rows); phase 1 and phase 2 are unchanged.
- AD-4: the per-day sample is in the season design; no season fact in a class.
- AD-5: run uids, run-stamped requests, the stale-run refusal, the queue purge (the item list) and the registry deletion.
- AD-6: the loader reads the samples; the engine reads the accepted copy.
- AD-7: the play-through is rerun and the report recommitted.
- AD-8: the reading is read through the gateway and logged with run, day and uid.
- AD-12: throwaway stacks only.
- AD-13: no grant.
- AD-14: task 3 as written (item 9).
- AD-15: the item list and the step order.
- AD-17: recorded mode adds about 0.1 s, within the gate's limits. A live advance can add up to 3 s; the gate runs recorded mode.
- AD-18: the profile sets the weather mode.
- AD-19: no clock read; gating tests in recorded mode.
- Conventions: Custom objects (`HumidityReading` shape), Concurrency, Output, Config, Content files, External requests, Product defects (logical date, no created or updated times, `SQLCODE`), Public text.

### Integration (Rules 1-2)
- This story introduces a service: `OcuRush Weather` and `Engine.Weather.Call`.
- Integration AC: AC 1. The consumer is the advance (`POST /day/advance` over real HTTP), which reads the reading `OcuRush Weather` wrote back through the gateway into `summary.weather`. The observable effect is the product's `HumidityReading` row for the day, read through the documented data API.
- Consumed-by:
  - 3.3b: the humidity detector reads `summary.weather` (peak against the season's threshold); the humidity KPI raises the issue over `OcuRushHumidityCube`; the scene shows `fetchedAt`, `source`, `mode` and `payload.fallback`;
  - 7.1/7.2: the dashboard's current humidity and "What is real here" (the weather mode and fetch time);
  - the AD-18 health route (`GET /health` with the weather mode): a later story names it;
  - 6.x: `rush-week` names its days' samples in `design.weather`.
- Consumes: `Product.Dataset.ListRecords`/`GetRecord`; `Store.CallLog.Stamp`; `Advance.Now`; `WorldLock`; `Engine.Log`; `Reset.Run`/`InProgress`; `Season.Active`; `Content.Loader`'s walk; `OcuRush Entry`'s adapter.

### Extend, don't copy (Rule 2)
- The weather call rides `DecisionAdapter.OnTask` and `EntryService` (extended, not a second polling host).
- `InsertReading` shares one private check helper with `InsertEvent` and `InsertLedger`.
- The sample check reuses `ReadObject` and `WalkObject`; `Season.Active` keeps samples as it keeps scenes.
- `Fetch` follows `Kit.Download`'s `urllib` pattern and `User-Agent`.
- The item list and the reset's queue purge are extended by one entry.
- `Weather` extends `SupplierSceneCase` and reuses `ChooseDay`, `LogRows`, `Snapshot.Differences` and the call-log helpers.
- The one copy, `WeatherCall.Unsent`/`Claim` beside `Decision`'s, carries its reason (Code Map).

### Ledger (Rule 17)
- DW-3 (routed to this story): addressed. The call comes after the refusal check and the plan and before phase 1, outside the world lock, with the run on the request and checked under the lock by the item. Phase 1 has the reading. AC 3 pins it (`TestTheCallComesBeforePhaseOneOutsideTheLock`, `TestAStaleRequestWritesNoReading`). Humidity *detection* from the reading is 3.3b's AC.

### Lead rulings (U-54, veto window; decided 2026-12-06)

- **Accepted as planned:** Design Notes items 1 to 11: the samples exactly as recorded, `ASSETS.md` and the installer's `Weather:` lines and loader messages word for word, the store table `WeatherCall`, the (e) method `Product.World.InsertReading` and the `HumidityReading` payload keys, the config keys `weatherMode`, `weatherUrl`, `weatherPoint`, the sample copies under `^OcuRush.Season("sample", name)`, the season field `design.weather` and its schema classes, the four engine-log codes, the item `OcuRush Weather` (pool 1, no polling), `OcuRush Entry` forwarding weather requests (U-26's pattern; no new AD-1 letter, no new grant), the 6 s wait, and the external requests (one points request per `local`/`demo` install, one hourly request per live advance; the `User-Agent` `OcuRush`; a hard 3 s bound). Text stays exactly as ruled; any wording change goes back to the lead.
- **No network in tests:** unit tests, the shell suite and the content gate make no request to the real forecast service; live-mode tests use the local stub only. The installer's request never stops an install.
- **Python:** standard library only. A third-party package is an escalation.
- Measure the labelled unknowns first (Task 1: the product's location filter and coordinate fields, the 3 s bound inside a production job, the stub as a separate process, recorded mode's added advance time) and record them in `## Design Notes`; if a measurement contradicts the plan, take the spec's fallback or stop with `blocked` and the figures. If the advance's added time takes the fixture's `advanceToReady` past the gate's 4 s limit, stop with the figures.
- For 3.3b (noted, not built here): the fixture's humidity threshold must lie between 83 and 93 for day 1 wet and days 2 and 3 dry.
- The engine role gains no grant: `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` holds its list unchanged (owner condition U-47). `Test.Clock` and `Test.Boundary` stay green.
- Failing test output goes to a scratch file under `/private/tmp/claude-501/s/409686680537/scratchpad/impl-3-3/`; print only the test name, line and status codes, never assertion text, engine-log text or product error text.

## Verification

Run from `/Users/jbrandt/git/contests/contest-50/OcuRush`. Check `git rev-parse --show-toplevel` first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`. Never read or write `_bmad-output/unattended`, and never run `_bmad/scripts/unattended-inbox.sh`. Never `rm` a computed path (Rule 22): restore files with `git checkout -- <file>` or `cp`. Pass all of this, with the working directory and Rule 13's read-once rule, to every subagent.
- Every command runs in the foreground with `timeout: 600000`, one class or batch per call, and each finishes under 150 s. Never `Monitor` and never `run_in_background`; never `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once.
- State-changing work runs only on `ocr-3-3-*` stacks this run starts and removes, at most two at once, bound to 127.0.0.1. The dev slot `c50-rush-a` (profile `ocurush-slot-a`, passed as `server` on every MCP call) is for read-only probing. Touch no other instance.
- 🔒 Never print a credential value, an engine-log row's text, a capture's text, a failed assertion's text, a product error text, or any query result that could hold the service password. Print counts, booleans and codes, or text that `OcuRush.Product.Gateway.SecretIn` has cleared. When a test or probe fails, send its output to a file under `/private/tmp/claude-501/s/409686680537/scratchpad/plan-3-3/` (or the stage's own scratchpad folder, such as `.../scratchpad/impl-3-3/`), and print only names, line numbers and codes. Pass this paragraph to any subagent.
- No request to `api.weather.gov` from a test. Task 1 (e) makes the one permitted probe. A live-mode test calls only the local stub.
- Unit tests assert timing only against the gate's bounds, never the targets. The one bound asserted here is AD-14's 3 s fallback (`fetchMs` from 2900 to 3500). A test that steps days in-process calls `Reset.SyncCubes()` after each day.
- **Shared surfaces:**
  - `Install.ProductionItems`' item list (the `Production` tests, `Analysis.ClearSceneWork`);
  - `Installer.STEPS` (`Installer` l.71-81);
  - the gateway's members (`ProductMemberMap`), and the (e) declarations (`ResetRegistry:CheckDeclarations`);
  - `Advance`'s summary keys (`Test.Advance`);
  - the `OcuRush.Store.*` classes (reset's `ClearStore` tests);
  - the `Content.*` schema classes (`ContentVocabulary:TestSchemaClassesRefuseUnknownFields`);
  - `content/fixture-3day/season.json` and `playthrough.json` (`PlayThroughRun` l.37's `155|5|0`, `ContentLoader:TestFixtureIsAccepted`);
  - `EntryService.Takes` (`ChoiceHosts` l.95-101);
  - the `HumidityReading` row counts after a game (`Reset` l.382, l.664);
  - the engine-log codes;
  - every in-process advance, which now waits for the item (search `src/OcuRush/Test` for `Advance(` callers and doubles);
  - the unit gate's declared count (474 → 493).

  Search `src/OcuRush/Test` for each before changing it.
- Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (loop) `bash ci/stack.sh up 3-3 dev`. Expected: `project=ocr-3-3-dev` and `web=127.0.0.1:<port>`.
  - After each change, `docker compose -f docker-compose.yml -p ocr-3-3-dev cp <file> iris:/opt/ocurush/<same path>`, then `Do $SYSTEM.OBJ.Load("<path>","ck")` in `iris session IRIS -U SC`.
  - After a schema, `season.json` or sample change, copy `content/` in and run `Do ##class(OcuRush.Install.Installer).ActivateSeason("fixture-3day")` again.
  - After `ProductionItems` or a host class changes, run `Do ##class(OcuRush.Install.Installer).StepProduction("/opt/ocurush/","test")` and restart the production.

  Expected: compiled and loaded.
- (once) Task 1 (a) to (e) on `ocr-3-3-dev`. Print only counts, codes, booleans and ms; write any failure to the scratchpad.
- (loop) One class per call, among `WeatherRule`, `Weather`, `ContentLoader`, `Installer`, `ChoiceHosts`, `Production`, `PlayThroughRun`, `Advance`, `Reset`, `ResetRegistry`, `ProductMemberMap`, `ContentVocabulary`, `Boundary`, `Clock` and `WebApps`:
  - `OCR_UNIT_STACK=ocr-3-3-dev OCR_UNIT_CLASSES='<class>' bash ci/unit-test.sh > <scratchpad file> 2>&1`;
  - print the exit code and the `unit:` counts line only; on a failure, `grep -nE '^ {4,6}(OcuRush|Test).*failed'` the file for names only;
  - expected: no failed method. Record each class's time.
- (once) The unit gate on a fresh `ocr-3-3-f1`, one call per batch, printing the exit code and counts only: `OCR_UNIT_STACK=ocr-3-3-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh > <scratchpad file> 2>&1`. The batches:
  - `AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild WeatherRule`
  - `CustomCubes CustomObjects Gateway`
  - `Generator Installer Issues Kit ProductMemberMap`
  - `Production ResetRegistry SeasonActivation ServiceUser`
  - `Scene WebApps WorldLock WorldPlan WorldRule`
  - `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule EngineLog`
  - `PlayThrough`
  - `PlayThroughFault`
  - each alone: `Advance`, `Weather`, `Routes`, `NextLot`, `ExpiryScene`, `Reset`, `World`, `Choice`, `ChoiceApplied`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`, `ChoiceAgain`, `ChoiceStale`, `PlayThroughRun`, `SceneFinal`, `AdvanceRepair`, `SupplierOnTime`, `SupplierOnTimeGame`, `Slip`, `SupplierScene`, `SupplierSceneGames`.

  Any class `src/OcuRush/Test` holds that no batch names runs alone. A batch that goes past 140 s is split (`Advance` now waits for the item on every advance). Then `bash ci/stack.sh down ocr-3-3-f1`. Expected: every batch passes, with 493 declared and run.
- (once) Content gate on a fresh `ocr-3-3-cg`: `OCR_CONTENT_GATE_TIMEOUT=140 bash ci/content-gate.sh ocr-3-3-cg fixture-3day > <scratchpad file> 2>&1`, then `bash ci/gate.sh content`, then `bash ci/stack.sh down ocr-3-3-cg`.
  - Expected: `PASS fixture-3day` and `PASS content`.
  - `content/fixture-3day/playthrough.json` changes for real: `season.json` gained `design.weather`, so the hash changes, and `rows.SC_Data.HumidityReading` is 3. Keep it.
  - Check with `jq` that the same eight option ids are each `taken` at least once; that `unreachable`, `literal` and `faults` are empty; and that `rows` is `ProductInventory` 155, `RushEvent` 5, `RushLedger` 6, `HumidityReading` 3 and `SupplyShipment` 8. Print only those booleans and counts, the hash prefix and the `timings.*.max`.
- (once) Hermeticity on `ocr-3-3-f1` before it is removed: each `Weather` method alone in reverse order, then `ContentLoader:TestTheWeatherSamplesAreChecked`, `Installer:TestTheWeatherCheckSetsTheMode` and `WeatherRule` alone. Expected: pass; `Unclean()` ""; `Config.WeatherMode()` `recorded` and `WeatherUrl()` "" after each.
- (once) `bash ci/gate.sh shell` with no `ocr-*` project up. Expected: `PASS shell` (the repo test's seed folder `content/weather` is still tracked).
- (once) Mutations (Rule 19), each loaded from a scratchpad copy on `ocr-3-3-dev`, never by editing the repository. Afterwards load the repository's file again and confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC 1: `Take` takes the peak from the last hour (`Peak` over the reversed hours) → `Weather:TestEachAdvanceWritesTheDaysRecordedReading` red.
  - AC 1: the advance skips the weather call → `Weather:TestEachAdvance…` and `TestTheCallComesBefore…` red.
  - AC 2: `Fetch` joins for 10 s instead of `seconds` → `Weather:TestASlowLiveFetch…` red.
  - AC 2: `Take` falls back without `payload.fallback` → `Weather:TestAFailedLiveFetch…` red.
  - AC 2: `Take` ignores the requested mode and always uses the sample → `Weather:TestALiveForecast…` red.
  - AC 3: the weather call moves after `Commit` → `Weather:TestTheCallComesBefore…` red.
  - AC 3: `Take` skips the run check → `Weather:TestAStaleRequest…` red.
  - AC 4: `Check` sets `live` without the prefix and suffix test → `Installer:TestTheWeatherCheck…` red.
  - AC 5: the loader drops "The day <d> has no weather sample." → `ContentLoader:TestTheWeatherSamplesAreChecked` red.
  - AC 7: reset leaves the `HumidityReading` rows (`humidityreadings` taken out of the registry, scratch copy) → `Weather:TestEachAdvance…` red.

**Manual checks:**
- `git diff` touches no spine, no `epics.md`, no `docs/api.md`, no `tests/contract/`, no `ci/` script other than the one-line `ci/install-test.sh` edit in the Spec Change Log, no `Product/Security.cls`, no `Engine/ResetRegistry.cls`, no `Install/CustomObjects.cls` and no `Api/*`.
- `ASSETS.md`, the installer lines and the loader messages match Design Notes 2, 3 and 7 word for word. The two sample files match Design Notes 1 value for value (compare with `jq '[.properties.periods[].relativeHumidity.value]'`).
- No non-ASCII character in code. No text claims more than the code does.
- At the end, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-3-3-*`.

**Recorded run (implement pass, 2026-12-06):**
- Unit gate on a fresh `ocr-3-3-f1`, the spec's batches, each in one call: 487 declared, 487 run, 0 failed. Longest classes: `ChoiceRepaired` 118 s, `SupplierOnTimeGame` 115 s, `PlayThroughFault` 108 s, `Gateway` batch 102 s; `Weather` 55 s, `Advance` 57 s, `WeatherRule` under 1 s.
- Hermeticity on `ocr-3-3-f1`: each `Weather` method alone in reverse order, then `ContentLoader:TestTheWeatherSamplesAreChecked`, `Installer:TestTheWeatherCheckSetsTheMode` and `WeatherRule`: all passed; `Unclean()` "" and `WeatherMode()` `recorded`, `WeatherUrl()` and `WeatherPoint()` "" after each.
- Content gate on a fresh `ocr-3-3-cg`: `PASS fixture-3day`, `PASS content`. `playthrough.json` changed for real: hash `4a5be366...` to `c47827bb...`, `SC_Data.HumidityReading` 0 to 3; its timing lines changed too, and the file is kept as the gate wrote it. 3 games, all eight option ids taken, `unreachable`, `literal` and `faults` empty, rows `ProductInventory` 155, `RushEvent` 5, `RushLedger` 6, `HumidityReading` 3, `SupplyShipment` 8, fingerprint `starting`. Timing maxima: `advanceToReady` 2.165 s (limit 4), `clickToApplied` 0.709 s (limit 1), `reset` 0.78 s (limit 2; the reset target of 1 s holds).
- Shell suite with no `ocr-*` project up: `PASS shell` (33 passed).
- The `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` lists hold nothing named `ocr-*` after the run.
- mutation: `Take` takes the peak from the last hour (the hours reversed before `Peak`) -> `Weather:TestEachAdvanceWritesTheDaysRecordedReading` red (and the live, fallback and slow tests).
- mutation: the advance skips the weather call (`If 0 && (tSample '= "")`) -> `Weather:TestEachAdvanceWritesTheDaysRecordedReading` and `Weather:TestTheCallComesBeforePhaseOneOutsideTheLock` red.
- mutation: `Fetch` waits 10 s (the join and the socket time-out set to 10 s instead of `seconds`; a join alone is not enough, since the socket time-out ends the thread at 3 s) -> `Weather:TestASlowLiveFetchFallsBackWithinThreeSeconds` red.
- mutation: `Take` falls back without `payload.fallback` -> `Weather:TestAFailedLiveFetchFallsBackToTheSample` red (and the slow test).
- mutation: `Take` ignores the requested mode (`If 0 && (mode = "live")`) -> `Weather:TestALiveForecastIsUsedWhenItAnswers` red (and the failed and slow tests).
- mutation: the weather call moves after `Commit` -> `Weather:TestTheCallComesBeforePhaseOneOutsideTheLock` red.
- mutation: `Take` skips the run check (`Stale` returns "") -> `Weather:TestAStaleRequestWritesNoReading` red.
- mutation: `Check` tests only that the address is not empty, not its prefix and suffix -> `Installer:TestTheWeatherCheckSetsTheMode` red.
- mutation: the loader drops "The day <d> has no weather sample." -> `ContentLoader:TestTheWeatherSamplesAreChecked` red.
- mutation: `humidityreadings` taken out of the reset registry (scratch copy, season activated again, then put back and activated again) -> `Weather:TestEachAdvanceWritesTheDaysRecordedReading` red (the readings of the old run stay after the new game).
- Each mutation was loaded from a scratchpad copy on `ocr-3-3-dev`; after each, the repository's file was loaded again and `git status --short` and `git diff --stat` were unchanged.
- Not run: `ci/install-test.sh` (edited by one line; see Spec Change Log) and any request to the real forecast service beyond Task 1's one `points` probe.

**Recorded run (patch pass after code review, 2026-12-06; one throwaway stack `ocr-3-3-pa`, each class alone):**
- Declared count: 487 + 6 new `Test*` methods = 493. Per class, run on the final tree: `WeatherRule` 5 passed (under 1 s), `Weather` 8 passed (70 s), `Installer` 10 passed (1 s), `PlayThroughRun` 2 passed (78 s; 100 s on an earlier run), `PlayThroughFault` 9 passed (112 s; 125 s on an earlier run), `Advance` 34 passed (57 s), `ContentLoader` 11 passed (under 1 s), `Boundary` 15 passed (3 s), `Clock` 3 passed (2 s). The full unit gate on a fresh stack was not re-run in this pass; the lead's gate run covers it.
- Added tests (6):
  - `WeatherRule:TestASampleIsFoundByItsDate`: `SampleFor` gives the listed sample of a date, and "" for a date not listed and for an empty list (Matrix "No samples", pure half).
  - `Weather:TestAnUnansweredCallStopsTheAdvanceBeforePhaseOne`: with the polling job paused so that nothing claims the call (the probe double's `Quiet`), the advance returns the "no answer within 6 seconds" error before phase 1 with no refusal, no day and no reading in its summary; no event, scene or reading is written, the game stays on day 0, the one call is armed, unsent and without outcome; after a lost claim (`Sent` 1) a retried advance arms the same row again, the item answers and the day is played (Matrix "No answer").
  - `Weather:TestASeasonWithNoWeatherMakesNoCall`: the active season's copy with no `design.weather` makes no weather call (probe count 0), no `WeatherCall` row and no reading, `summary.weather` "" and the day is played (Matrix "No samples", advance half).
  - `Installer:TestTheLocalAndDemoStepsStoreWhatTheCheckFound`: `StepWeather` for `local` against a stub that serves the hourly address stores `live`, the address and the point and prints the live line; for `demo` against a 404 stub it stores `recorded` with no address and no point and prints the line with `http-404`.
  - `PlayThroughRun:TestThePlayThroughPlaysRecordedWhateverTheStoredModeIs`: with the stored mode `live` and the address `http://127.0.0.1:1/forecast/hourly`, a run passes; all 9 readings (3 games) are recorded and were asked for recorded, none has a fallback, the log has no `weather-fallback` row, and `Weather.Mode()` is `live` again.
  - `PlayThroughFault:TestAFaultedRunPlaysRecordedAndGivesTheModeBack`: the same for a run that stops at a refused choice: 1 reading, recorded, no fallback, no `weather-fallback` row, `Weather.Mode()` `live` afterwards.
- Changed tests:
  - `WeatherRule:TestABadAnswerIsRefused` also holds a humidity of NaN, Infinity and 1e999 and a start time whose UTC time overflows (each `bad-answer`).
  - `Weather:TestAStaleRequestWritesNoReading` also calls `Take` for the current run while the game is `resetting`: outcome `refused`, 404 for the reading, no reading of the run, one `Refusal` row `resetting` with the run, day 1 and the reading's uid.
  - `Weather:TestALiveForecastIsUsedWhenItAnswers` asserts the stub saw the path `/forecast/hourly`, `User-Agent` `OcuRush` and `Accept` `application/geo+json`.
  - `Installer:TestTheWeatherCheckSetsTheMode` asserts the stub saw `/points/40.2641,-76.7954`, `User-Agent` `OcuRush` and `Accept` `application/geo+json`.
- Code and helpers: `Engine.Weather:Parse` returns `bad-answer` for a NaN, infinite or too large humidity and for a start time with no UTC time (the humidity normalisation and the UTC conversion are inside a try that returns `bad`); `Install.Installer:StepWeather(root, profile, pointsUrl = "")` passes the points address to `Weather.Check`, which uses `POINTSURL` when it is ""; `Test.WeatherStub` writes the request's path, `User-Agent` and `Accept` to a file (`Seen`) and removes every temporary file it made through `Clean` (`%File.Delete`), which `Test.ScratchCase.OnAfterOneTest` calls; `ScratchCase` also keeps and restores the weather settings (`KeepWeather`), which `Test.Weather` and `Test.Installer` used to do each in its own copy; `Test.WeatherProbeDouble.Quiet`; `Test.PlayThroughWeatherDouble` and `Test.PlayThroughWeatherFaultDouble` (counts of a game's readings before the next reset).
- mutation: the humidity normalisation and the UTC conversion in `Parse` outside any try (the code as it was before this pass) -> `WeatherRule:TestABadAnswerIsRefused` red (a Python error instead of `bad-answer`).
- mutation: the advance does not throw on the weather call's error (`Do` instead of `$$$ThrowOnError`) -> `Weather:TestAnUnansweredCallStopsTheAdvanceBeforePhaseOne` red.
- mutation: `WeatherCall.Arm` does not set `Sent` 0 when it arms an existing row -> `Weather:TestAnUnansweredCallStopsTheAdvanceBeforePhaseOne` red (the retried advance gets no answer).
- mutation: `Weather.Stale` skips the reset-in-progress check -> `Weather:TestAStaleRequestWritesNoReading` red.
- mutation: `SampleFor` returns the first listed sample whatever the date -> `WeatherRule:TestASampleIsFoundByItsDate` red.
- mutation: the advance makes the weather call whatever the sample (`If 1` for `If tSample '= ""`) -> `Weather:TestASeasonWithNoWeatherMakesNoCall` red.
- mutation: `StepWeather` does not store what the check found (no `SetWeather` for `local` and `demo`) -> `Installer:TestTheLocalAndDemoStepsStoreWhatTheCheckFound` red.
- mutation: `Resolve` asks the service for another point than the warehouse's (`pointsUrl + "0,0"`) -> `Installer:TestTheWeatherCheckSetsTheMode` red (the stub's recorded path).
- mutation: `USERAGENT` `python-urllib` for `OcuRush` -> `Installer:TestTheWeatherCheckSetsTheMode` and `Weather:TestALiveForecastIsUsedWhenItAnswers` red.
- mutation: `PlayThrough.Run` sets the recorded override off instead of on before the first game (`Recorded(0)` for `Recorded(1)`) -> `PlayThroughRun:TestThePlayThroughPlaysRecordedWhateverTheStoredModeIs` and `PlayThroughFault:TestAFaultedRunPlaysRecordedAndGivesTheModeBack` red.
- mutation: `PlayThrough.Run` does not remove the override after the games (the `Recorded(0)` on the way out of the loop deleted) -> `PlayThroughRun:TestThePlayThroughPlaysRecordedWhateverTheStoredModeIs` red (`Weather.Mode()` stays `recorded`).
- mutation: `Reset.ClearStore` skips `OcuRush.Store.WeatherCall` (AC 7's store half) -> `Weather:TestEachAdvanceWritesTheDaysRecordedReading` red on `Count(OcuRush_Store.WeatherCall) = 0` (run alone; in the class run the next tests also refuse to start on a store that is not clean).
- AC 6's restart claim: gate-only, with no mutation: `Production:TestRestartKeepsConfig` checks every item of the listed items, `OcuRush Weather` included, after a restart, but it reads the list it checks, so no change to the list can turn it red, and no test makes the item answer after a restart; exemption: the unit gate's `Production` batch and the content gate (which plays three days through the item) are the check.
- Each mutation was loaded from a scratchpad copy on `ocr-3-3-pa`; after each, the repository's file was loaded again and `git status --short` and `git diff --stat` were unchanged (compared by checksum against the state before the mutation; the `Parse` mutation was the first and was compared by `git status` alone, and no mutant ever touched a repository file). No test or probe reached the real forecast service.

**QA pass (2026-12-06; one throwaway stack `ocr-3-3-dev`, each class alone; no request left the host):**
- Every AC and Matrix row already had a pinning test; the two open ledger items are now pinned. Declared count 493 + 2 = 495.
- `src/OcuRush/Test/Advance.cls` (QA): `TestARefusedAdvanceMakesNoWeatherCall` (DW-130). An advance refused before the plan (`no-game`, `reset-in-progress`, `season-over`, `day-in-play`) leaves 0 `WeatherCall` and 0 `HumidityReading` rows (day 1 in play keeps exactly its own 1/1). `game-moved-on` is refused by phase 1 after the call, so it is not a case. Helper `WeatherRows`.
- `src/OcuRush/Test/Weather.cls` (QA): `TestATakeOfADayWhoseReadingIsAlreadyHeldIsWritten` (DW-129). A second `Take` of a held reading gives outcome `written`, OK, one reading, no `weather-error` row; a failed insert of a reading the product does not hold gives `failed`, an error, no row, and one `weather-error` row of that uid.
- Runs: `Advance` 35 passed (about 60 s), `Weather` 9 passed (about 70 s), `Boundary` and `Clock` 18 passed; each green again after the mutations.
- mutation: the weather call is made before the advance's refusal check (scratch copy) -> `Advance:TestARefusedAdvanceMakesNoWeatherCall` red (3 assertions; `TestAFailedWorldStepRollsTheWholeAdvanceBack`, `TestTheAdvanceRefusesWhenThereIsNoGame` and `TestTheSeasonEndsAfterItsLastDay` also red).
- mutation: `Weather.Take` never reads the held reading back after a failed insert (`If tHttp = 200` becomes `If 0`; scratch copy) -> `Weather:TestATakeOfADayWhoseReadingIsAlreadyHeldIsWritten` red (3 assertions).
- Each mutation was loaded from a scratchpad copy; the repository files were loaded again, their checksums were unchanged, and `git status --short` was unchanged.

**Code review (2026-12-06; one stack per purpose: `ocr-3-3-f1` for patches and mutations, then fresh `ocr-3-3-f2` (unit) and `ocr-3-3-cg` (content); no request left the host):**
- mutation M1: in live mode, `Make` gives `Hours` the day's recorded sample text instead of the answer's text, and still labels the reading `live` -> `Weather:TestALiveForecastIsUsedWhenItAnswers` red.
- mutation M2: `StepWeather` calls `Weather.Check` before its `test` branch -> `Installer:TestTheWeatherCheckSetsTheMode` red, because the stub it was handed received a request. Run as that one method, so that no mutant ever used the real address.
- mutation M3: `Fetch` reports every failed connection as `timeout` (`slow = True`) -> `Weather:TestAFailedLiveFetchFallsBackToTheSample` red in its `not-reached` case.
- mutation M4 (AC 6's restart claim; replaces the exemption above): `OcuRush Weather` has pool 0 in the item list, applied with `StepProduction` -> `Production:TestRestartKeepsConfig` red, because the item runs no job after the restart. The list was put back with `StepProduction` and a restart.
- Each mutant was loaded from a scratchpad copy and the repository file was loaded again afterwards. The checksums of `git diff` and `git status --short` were the same before and after.
- Unit gate on a fresh `ocr-3-3-f2` built from the final tree: the spec's batches, with `ChoiceConfirmed`, `ChoiceRepaired`, `ChoiceStale`, `Slip`, `SupplierScene`, `SupplierSceneGames`, `NextLot`, `Routes`, `ExpiryScene` and `Weather` each alone, 30 calls in all. 495 declared, 495 run, 0 failed, every batch passed on its first run. Longest calls: `ChoiceRepaired` 120 s, `SupplierOnTimeGame` 119 s, `Weather` 112 s (it now plays four fallback games), `PlayThroughFault` 111 s.
- Content gate on a fresh `ocr-3-3-cg`: `PASS fixture-3day`. Result: 3 games, all eight options taken; `unreachable`, `literal` and `faults` empty; rows 155/5/6/3/8; fingerprint `starting`; hash `c47827bb227d...`. Maxima: `advanceToReady` 2.255 s (9 samples, limit 4), `clickToApplied` 0.596 s (15 samples, limit 1), `reset` 0.676 s. The report changed in timings only, so it was restored byte for byte to `38d52d2`. `bash ci/gate.sh content`: `PASS content`. `bash ci/gate.sh shell` with no `ocr-*` project up: `PASS shell`.
- Not run: `ci/install-test.sh`. It runs the README's install with the default `local` profile, so `StepWeather` would send the points request to api.weather.gov. Its pinned line was checked against the code instead: `EnsureProductionItems` reports "added <name>" in list order and pushes no setting of a new item. Then come the shipped settings, joined by "; ". The build log line is therefore "Production: added OcuRush Workflow; added OcuRush Scene; added OcuRush Entry; added OcuRush Choice; added OcuRush Weather; Queue Issue Analysis Adapter CallInterval 30 -> 1", which matches line 138.
- No `ocr-3-3-*` container, volume, network or image remains.

## Auto Run Result

Status: done
Blocking condition: none

Planning pass, 2026-12-06. The spec meets the READY FOR DEVELOPMENT standard. Before implementation the lead must rule on Design Notes 11:
- public text: `ASSETS.md`, the installer lines and the loader messages;
- stored data: the `WeatherCall` store table, the `HumidityReading` writes through the new (e) `InsertReading`, three config keys, the accepted sample copy, the `design.weather` field and five schema classes, and the engine-log codes;
- the new production item `OcuRush Weather` and the change to `OcuRush Entry`;
- the external requests;
- the AD-1 path (U-26's polling adapter, with no letter (k));
- the fixture's sample per day, which bounds 3.3b's threshold to 83 to 93.

No owner-only item. No AD amendment. No split (about 1.15 times 3.1c; the seam 3.3c is named). DW-3 is addressed.

Implement and review pass, 2026-12-06.
- Summary: each advance now makes one weather call after the plan and before phase 1, outside the world lock. `OcuRush Entry`'s polling adapter hands it to the new item `OcuRush Weather`, which reads the NWS hourly forecast (live, 3 s bound) or the day's recorded sample and writes the day's one `HumidityReading` row through the new (e) method `Product.World.InsertReading`. The advance reads the row back through the gateway. The installer resolves the warehouse's point and sets the weather mode. `fixture-3day` names a sample per day (`design.weather`); two recorded NWS samples and `ASSETS.md` are committed. DW-3 is addressed. No new AD-1 letter, grant, web application or `docs/api.md` change.
- Files changed: `src/OcuRush/Engine/Weather.cls` (new: the call, the item's logic, the fetch, parse and installer check), `Engine/Advance.cls` (the call), `Engine/Config.cls`, `Engine/PlayThrough.cls` (forces recorded), `Product/World.cls` (`InsertReading`), `Store/WeatherCall.cls`, `Production/WeatherOperation.cls`, `Production/WeatherRequest.cls`, `Production/DecisionAdapter.cls`, `Production/EntryService.cls`, `Install/ProductionItems.cls`, `Install/Installer.cls` (`StepWeather`), `Content/*` and `Season/Active.cls` (the season field and the accepted sample copy), `content/weather/*.json`, `ASSETS.md`, `content/fixture-3day/season.json`, `content/fixture-3day/playthrough.json` (real change: hash `c47827bb...` and `HumidityReading` 3; timing lines restored byte for byte), `ci/install-test.sh` (one line), and the tests under `src/OcuRush/Test` (declared count 474 to 493).
- Review: four layers; 30 entries after merging overlaps. Patches applied: 10 (6 medium: the unpinned "No answer", `resetting`, "No samples", installer `local`/`demo`, request path and headers, forced recorded mode; 4 low: `Parse` on NaN/Infinity/overflow, two missing mutation lines, stub temp files, `ci/install-test.sh`). Deferred: 3 (see frontmatter). Rejected: 17, each with its reason in the triage log.
- Follow-up review recommended: true. Unverified risk: the patch pass (six new tests, the `Parse` change, `StepWeather`'s optional argument, `Test.ScratchCase` refactor) was not reviewed by a second layer pass.
- Verification: final (once) runs on fresh stacks after the last patch. Unit gate: 493 declared and run, every batch passes; on a host with a load average of 300 to 570 seven first runs failed (five on elapsed-time assertions: `Scene`, `State`, `Advance`, `Reset`; and `Weather:TestAFailedLiveFetchFallsBackToTheSample`) and passed when run alone. Hermeticity: all 8 `Weather` methods alone in reverse order, plus the named `ContentLoader`, `Installer`, `WeatherRule` and `PlayThroughRun` tests passed, with `Unclean()` empty and `WeatherMode()` `recorded`. Content gate: `PASS fixture-3day`, `PASS content`; 3 games, all eight options taken, rows 155/5/6/3/8; maxima `advanceToReady` 2.163 s (limit 4), `clickToApplied` 0.557 s (limit 1), `reset` 0.781 s (limit 2; target 1 s met). Shell: `PASS shell`. No `ocr-3-3-*` stack, volume, network or image remains. `ci/install-test.sh` was not run.
- Residual risks: the unit gate's timing assertions (reset 1 s targets and the 2 s and 3 s scene bounds) fail under heavy host load; the stack's first start failed twice under that load. The weather samples are not in the season hash (by design; see the triage log).
