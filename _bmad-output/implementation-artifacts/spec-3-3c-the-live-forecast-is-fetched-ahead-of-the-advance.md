---
title: 'Story 3.3c: The live forecast is fetched ahead of the advance'
type: 'feature'
created: '2026-12-06'
status: 'done'
baseline_revision: 'd0bda05bed05c8331c732338e86c209a1cbe522b'
baseline_commit: 'd0bda05bed05c8331c732338e86c209a1cbe522b'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
warnings: [oversized]
deferred:
  - summary: >-
      The error paths of Prefetch and Ahead have no test of their own: the second Stale check under the world lock alone, the WorldLock.Take error branch, the Catch that frees both locks, and Ahead's Catch (a failing arm must not fail the advance).
    evidence: |-
      Verification-gap review: the recorded mutation skips both Stale checks together and goes red through the first one. A test for each guard needs a double that throws or a game marked resetting after the fetch, and the spec fixes the declared count at 504.
    location: >-
      src/OcuRush/Engine/Weather.cls (Prefetch, Ahead)
    severity: medium
  - summary: >-
      ActivateSeason's last-day clamp (no fetch is armed when the game's next day is not a season day) is pinned only on the Advance side.
    evidence: |-
      Verification-gap review: no test activates a season while the game is on its last day. Dropping the clamp would arm one wasted live request per re-activation on the last day.
    location: >-
      src/OcuRush/Install/Installer.cls (ActivateSeason)
    severity: low
---

<intent-contract>

## Intent

**Problem:** In Story 3.3, a live-mode advance fetches the forecast itself while the turn is held. A slow forecast service adds up to 3 s to the day, and 6 s when the item does not answer, so the player waits on the weather service. U-54's condition and the amended AD-14 move the live fetch off the advance's path. DW-132: the installer's `Weather:` line can also print a reason that is not true.

**Approach:** `OcuRush Weather` gets a second kind of request, a forecast fetch. The engine arms one when a new game starts, when a season is activated with a game present, and at most once per game day after a day is played, only when no kept series covers the next day. `OcuRush Entry`'s existing adapter hands the request to the item, as it does for the reading. The item fetches the full hourly series (3 s bound) in its own job, outside the advance and the world lock, and keeps it on the call's store row. The advance's existing call is unchanged. In live mode, `Take` now writes the day's reading from the newest kept series that covers the day, with no request. If none covers it, `Take` uses the day's recorded sample and says why. `OcuRush Weather` gets two jobs, and a fetch lock lets only one job fetch at a time, so a reading is never queued behind a fetch. The installer's two untrue reasons become U-55's texts.

## Boundaries & Constraints

**Always:**
- AD-14 as amended (U-56): in live mode the item fetches in the background, never on the advance's path, and keeps the series. The day step still calls the item once per advance, before phase 1, outside the world lock. The reading comes from the kept series, or from the recorded sample when no kept series covers the day. Every request has the `User-Agent` `OcuRush` and `Accept: application/geo+json`, goes only to the stored hourly address, and stops at the hard 3 s bound. Python uses the standard library only.
- AD-15: `OcuRush Weather` has no adapter and no polling. Its requests come only through `OcuRush Entry`'s adapter (U-26's pattern, as in 3.3). AD-1 gets no letter. AD-13: no grant, role or web application changes; `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` is unchanged. `OcuRush_Store` is already granted at the schema level.
- AD-5: every forecast request carries its run. Under the world lock, the item refuses (and logs) a fetch whose run is not current or that ends during a reset. A reset clears the kept series with the store. A series is read only for its own run.
- AD-19: no new clock read. `fetchedAt` is `Store.CallLog.Stamp()` cut to seconds, `fetchMs` uses `Advance.Now()`, and `Test.Clock`'s `Allowed` list is unchanged. Recorded mode, the play-through and every gating test behave exactly as in 3.3: no forecast row is armed, and the reading and its payload are unchanged. A live-mode test calls only `Test.WeatherStub` on 127.0.0.1.
- Extend 3.3's weather path. Do not copy it (Design Notes, Extend).
- Stored data, the production setting, the lock, the external requests and the interpretations below are built as written under Design Notes and are marked for the lead's ruling. Assertion messages carry only codes, uids and counts.

**Never:**
- A request to the forecast service from the advance's process, or while the world lock is held. A second polling host. A new production item. A new AD-1 letter or grant. A third-party Python package.
- Any humidity KPI, slot, verb, scene, detector or fixture threshold, or DW-123. Those belong to 3.3b.
- A change to `docs/api.md`, `tests/contract/`, the `POST /day/advance` reply, `ResetRegistry`, the custom objects, `Product/Security.cls`, `content/` (beyond a real `playthrough.json` change, none expected), `ASSETS.md`, the spine or `epics.md`.
- A request to `api.weather.gov` from a unit test, a shell test or the content gate. Printed credential, engine-log, capture, assertion or product error text.
- A change to a number the PRD or epics state as a target (3 s bound, AD-17 targets).

## I/O & Edge-Case Matrix

`fixture-3day`, game days 1 to 3 = 2026-12-14 to 16, samples `nws-2026-12-07` (day 1, peak 93) and `nws-2026-12-08` (days 2 and 3, peak 82). Live cases use the stub. *Body48* is one forecast whose 48 periods are `nws-2026-12-07`'s 24 followed by `nws-2026-12-08`'s 24, which are consecutive hours.

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Recorded (as 3.3) | Recorded mode; new game; days 1 to 3 | Readings exactly as 3.3's "Recorded day" row. No `forecast` row is ever armed, and the store is empty after `POST /game` | none |
| Prefetch at new game | Live, stub `ok` Body48; `POST /game` | One `forecast` row (new run, day 0) ends `kept` within 5 s. Its series: `source` the stub URL, `fetchedAt` between the stamps around the new game, `fetchMs` < 3000, `coordinates` the stored point, 48 `hours`. The stub saw one request: `/forecast/hourly`, `OcuRush`, `application/geo+json` | none |
| Prefetch at activation | Live, stub `ok` Body48, a game at day 0; `ActivateSeason("fixture-3day")` | One `forecast` row (current run, day 0) `kept`, as above | none |
| Live day from the series | Day 1, then day 2, advanced over HTTP after the prefetch was kept | Mode `live`, source the stub URL, `fetchedAt` and `payload.fetchMs` the series'. Day 1: hours 0-23 of the series, peak `93`/`2026-12-07T05:00:00Z`. Day 2: hours 24-47, `82`/`2026-12-09T03:00:00Z`. Payload keys `requested,coordinates,fetchMs,hours`. No request on the advance (the stub has exited), no engine-log row | none |
| Refresh | After day *d* commits in live mode | One `forecast` row (run, *d*) is armed only when day *d*+1 is a season day, no `kept` series covers it and no `forecast` row of the run is pending. Never a second row for one game day. Body48 after day 1: none; after day 2: one (day 3 is not covered); after day 3: none | none |
| No series covers | Live; no kept series covers day *d* | `Take` writes the sample reading: `mode` `recorded`, the sample's source, fetch time and hours. Payload `requested,coordinates,sample,fallback,hours` (no `fetchMs`). `fallback` is the error code of the run's newest finished `forecast` row when that row `failed` (`http-<n>`, `timeout`, `not-reached`, `no-url`, `bad-answer`), else `no-series`. One `weather-fallback` failure from `…Weather:Take`, subject the reading's uid | Logged; the day goes on |
| Failed prefetch | Stub fails, is slow, has no URL, or gives a bad answer | The row ends `failed`, series `{error, fetchMs}` (no `fetchMs` for `no-url`). One `forecast-failed` failure from `OcuRush.Engine.Weather:Prefetch`, subject `OCR-<run>-D<day>-forecast` | Logged |
| Stalled service | Live, stub `slow 10`; `POST /game`, then day 1 at once over HTTP | Advance to every scene ready ≤ 4 s (`PlayThrough` `ADVANCETARGET` × `LIMITFACTOR`). The reading is `no-series` and is written while the day-0 fetch still has no outcome. That row then ends `failed` `timeout`, `fetchMs` 2900 to 3500. No refresh is armed at day 1 (a fetch was pending) | Logged |
| Two fetches requested | Live, stub `slow 10`; two `forecast` rows armed; a reading taken at once | Only one job fetches at a time; the other request goes back unsent and is sent again. The reading is answered while both rows still have no outcome. The second fetch ends ≥ 2 s after the first | none |
| Stale fetch | A `forecast` row of run - 1, or a fetch ending during a reset | Outcome `refused`, no series, no request (stale before the fetch). One `stale-run` or `resetting` refusal from `…Weather:Prefetch` | Refused under the lock |
| Reset during a fetch | Live, stub `slow 10`, a fetch in flight (the fetch lock is held); `Reset.Reset()` | The reset is OK within its gate limit (2 s, `RESETTARGET` × `LIMITFACTOR`), so it does not wait for the fetch. The fetch then finds its row gone: no `forecast` row is left, no `forecast-failed` row is written (any refusal is `resetting`), and the lock is free within 4 s | none |
| Earlier run's series | A `kept` series of run - 1 in the store; or a new game after a kept series | Never used: the day's reading falls back (`no-series`, or the new run's own failed code) | none |
| Installer (DW-132) | The locations read fails, or the check throws | `Weather: recorded (the product's warehouse list could not be read)` / `Weather: recorded (the forecast check stopped with an error)` | The install goes on |

</intent-contract>

## Code Map

- `src/OcuRush/Engine/Weather.cls` (426 lines; 3.3's contract in its spec, Design Notes 4). Add:
  - parameters `SERIESHOURS` 168, `PREFETCHSOURCE` `OcuRush.Engine.Weather:Prefetch`, `AHEADSOURCE` `OcuRush.Engine.Weather:Ahead`, `FETCHLOCK` `^OcuRush.Lock("forecast")`;
  - `Ahead`, `Prefetch`, the pure `Needs`, `Choose`, `Covers`, `Slice`, and `Series` (Design Notes 1).
  - `Parse` l.278 takes a third argument, `most`. It needs at least `count` periods and returns the first min(len, `most`). `Hours` passes `HOURS, HOURS`, so its behavior is unchanged; `Series` passes `HOURS, SERIESHOURS`.
  - `Make` l.204-254: its live branch (l.207-227, `Fetch`) is replaced by the kept-series lookup. The recorded and fallback half stays.
  - `Warehouse` l.382-397 and `Check`'s `Catch` l.421-423 get DW-132's texts.
  - Update the class doc (l.1-13), `Take`'s doc (l.122-133) and `Make`'s doc.
- `src/OcuRush/Store/WeatherCall.cls` (146 lines). Add:
  - `Property Kind As %String(MAXLEN = 16) [ InitialExpression = "reading" ]` (`reading` or `forecast`);
  - `Property Series As %String(MAXLEN = 32000)`;
  - `Index RunDayIdx On (Run, Day, Kind) [ Unique ]` (l.34);
  - `Arm` l.37-50 and its `SELECT` add `AND Kind = 'reading'`;
  - `Claim` l.84-99 also reads `Kind` into `row.kind`;
  - new methods: `Ahead(run, day) As %Boolean` (inserts a `forecast` row with `Mode` `live` unless one exists for the run and day), `Unclaim(id)` (`Sent = 0` where the row has no outcome), `Keep(id, run, outcome, series) As %Integer` (`UPDATE … SET Outcome, Series WHERE ID = ? AND Run = ?`, returns the row count), and `Forecasts(run) As %DynamicArray` (the run's `forecast` rows as `{id, day, outcome, series}`, `series` parsed or "", ordered `Day DESC, ID DESC`).
  - Plain SQL, no lock, no transaction (Boundary scans the class). Update the doc. The compiler writes `Storage`.
- `src/OcuRush/Production/WeatherRequest.cls`: `Property Kind As %String(MAXLEN = 16);`. Update the doc.
- `src/OcuRush/Production/DecisionAdapter.cls` l.38-39: also set `tRequest.Kind = tRow.kind`. Update the doc (it hands over weather calls of both kinds).
- `src/OcuRush/Production/WeatherOperation.cls` `Take` l.20-30: when `pRequest.Kind = "forecast"`, `$ClassMethod(..#ENGINE, "Prefetch", CallId, Run, Day, .tOutcome)` (it records its own outcome); otherwise as today. Update the doc.
- `src/OcuRush/Install/ProductionItems.cls` XData l.55: `OcuRush Weather` `poolSize` 2. Update the doc (l.9-10: two jobs, one fetches at a time).
- `src/OcuRush/Engine/Advance.cls` `Advance` l.79-127: right after `summary.day …` (l.122), before `Raise` (l.123): `Do $ClassMethod(..#WEATHER, "Ahead", tPlan.run, tDay, $Select(tDay < tSeason.days.Count(): tDay + 1, 1: ""))`. Update the class doc (l.1-27) and `Advance`'s doc (l.69-78).
- `src/OcuRush/Engine/Reset.cls` `NewGame` l.68-71: after a successful `Execute`, `Do ##class(OcuRush.Engine.Weather).Ahead(run, 0, 1)`. Plain `Reset` arms nothing. Add one doc sentence.
- `src/OcuRush/Install/Installer.cls` `ActivateSeason` before l.444's `Return $$$OK`: when `Store.Game.Current()` is an object, `Weather.Ahead(Reset.Run(), game.Day, next)`, where `next` is `game.Day + 1` when that is a day of `tSeason`, else "". Add one doc step to the list (l.308-343).
- Tests (Tasks 6 to 8). Read-only:
  - `Test/Weather.cls` helpers `UtcOf`, `SampleHours`, `SampleText`, `Reading`, `Keys`, `Readings`, which are class methods and are called, not copied;
  - `Test/WeatherStub.cls` (modes `ok`, `fail`, `slow`, `points`; one request, then exit);
  - `Test/GameCase.cls` l.85-86 (recorded before each test) and `Unclean` l.225 (counts every `WeatherCall` row);
  - `Test/ScratchCase.cls` `KeepWeather` and `CallText` l.147;
  - `Test/Production.cls` l.132 and l.268;
  - `Test/Installer.cls` l.149-210;
  - `Engine/PlayThrough.cls` `ADVANCETARGET`, `LIMITFACTOR` l.56;
  - `Product/Analysis.cls` `ClearSceneWork` l.112 (queue purge, no wait on a running job);
  - `Engine/Reset.cls` `ClearStore` l.346 (`DELETE`, so ids are never reused);
  - `Engine/WorldLock.cls`;
  - `docs/handoff/spike-findings.md` l.48 (measured: a pool's jobs work in parallel).

## Tasks & Acceptance

**Execution** (in order):
1. Measure first on `ocr-3-3c-dev` and record the results under Design Notes "Measured". Each item is an inference until it is measured. If one is false, adapt as stated and log it in the Spec Change Log.
   - (a) With pool 2, a reading is answered while the other job runs a fetch against stub `slow 10`. Fallback: stop `blocked` with the figures.
   - (b) `Lock +^OcuRush.Lock("forecast"):0` fails at once in the second job while the first holds the lock.
   - (c) Recorded mode: `Weather.Call`'s time is unchanged from 3.3 (about 0.1 s).
2. `Store/WeatherCall.cls`, `Production/WeatherRequest.cls`, `DecisionAdapter.cls`, `WeatherOperation.cls`, `Install/ProductionItems.cls` (AC 1, 4).
3. `Engine/Weather.cls`: `Parse`/`Series`, `Covers`, `Slice`, `Needs`, `Choose`, `Ahead`, `Prefetch`, then `Make`'s live branch (AC 1-5).
4. `Engine/Advance.cls`, `Engine/Reset.cls` `NewGame`, `Install/Installer.cls` `ActivateSeason` (AC 1, 3).
5. `Engine/Weather.cls` `Warehouse` and `Check` (AC 8).
6. Shared-surface pins:
   - `Production` l.132 (pool 2, with its message) and l.268 (`AliveJobs("OcuRush Weather", 2)`, 2);
   - `Weather`: remove `TestALiveForecastIsUsedWhenItAnswers`, `TestAFailedLiveFetchFallsBackToTheSample`, `TestASlowLiveFetchFallsBackWithinThreeSeconds` and `AssertFallback` (moved, Task 7), and update the class doc. Move `Play` (instance) to `Test/SupplierSceneCase.cls`, unchanged.
   - `PlayThroughRun:TestThePlayThroughPlaysRecordedWhateverTheStoredModeIs`: add "the engine log holds no `forecast-failed` row" (the stored live mode has a closed address, so any prefetch would fail and log).
   - Search `src/OcuRush/Test` for `WeatherCall`, `poolSize`, `AliveJobs`, `Kind` and `weather-fallback` before changing anything.
7. New tests (504 declared = 495 - 3 + 12):
   - `Test/WeatherRule.cls` (pure, +4):
     - `TestTheSeriesKeepsEveryHourUpToItsCap`: 48 periods give 48 hours; 200 give `SERIESHOURS`; 23 give `bad-answer`; `Hours` still gives the first 24.
     - `TestADayReadsItsOwnHoursOfASeries`: `Slice`/`Covers` with anchor 0 give hours 0-23 for day 1 and 24-47 for day 2; 48 hours do not cover day 3; anchor 1 does not cover day 1 and covers day 2 from offset 0.
     - `TestTheNewestCoveringSeriesIsChosen`: `Choose` takes the newest kept series that covers the day, else an older one. With none: the newest finished row's error code when it `failed`, `no-series` when it was kept or `refused`, and `no-series` when every row is pending.
     - `TestARefreshIsAskedOnlyWhenNothingCoversTheNextDay`: `Needs` is 1 for no rows, 0 with a pending row, 0 with a covering kept series, 1 for a kept series that does not cover, 1 for a failed row, and 0 for `next` "".
   - **New** `Test/WeatherAhead.cls` extends `Test.SupplierSceneCase` (real HTTP and in-process, live with stubs only, +7). Each test waits (bounded, ≤ 8 s) until every `forecast` row it armed has an outcome before it ends.
     - `TestANewGameKeepsTheForecastAndTheAdvanceReadsIt` (AC 1-3; Rule 3; the Integration AC): the Matrix rows "Prefetch at new game", "Live day from the series" (days 1 and 2) and "Refresh". After day 2 the day-2 row ends `failed` `not-reached`, because the stub has exited; the test waits for that outcome before it advances day 3. Day 3's reading then falls back with `not-reached`. The run has exactly 2 `forecast` rows (days 0 and 2).
     - `TestActivatingASeasonKeepsTheForecast` (AC 1): the Matrix row "Prefetch at activation" (`CallText` around `ActivateSeason`).
     - `TestAStalledForecastDoesNotHoldTheAdvance` (AC 4; Rule 3): the Matrix row "Stalled service".
     - `TestOneForecastIsFetchedAtATime` (AC 4): the Matrix row "Two fetches requested", in-process (`WeatherCall.Ahead` twice, then `Weather.Call` live for day 1). Each row's outcome time is read with `Advance.Now()`.
     - `TestAFailedForecastIsNamedInTheFallback` (AC 2): in-process for `http-503` (stub `fail 503`), `no-url`, `bad-answer` (stub `ok` `{}`) and `not-reached` (`PlayThroughRun.#CLOSED`). Each case runs `Weather.Ahead(run, 0, 1)`, waits for `failed`, then `Weather.Take(run, 1, "2026-12-14", "live", "nws-2026-12-07", .o)`. The reading and the log are as the Matrix rows "No series covers" and "Failed prefetch". `Reset.Reset()` runs between cases.
     - `TestASeriesOfAnEarlierRunIsNeverUsed` (AC 5; Rule 3). (a) A `kept` Body48 series of run - 1 is put in the store (`WeatherCall.Ahead` and `Keep`), live with no URL: day 1 over HTTP falls back `no-series`; the row is deleted after. Choose day 1 and settle (`SupplierOnTimeGame.Settle()`, as `Weather:TestEachAdvance…` does before its `POST /game`). (b) Stub `ok` Body48, `POST /game` (kept), then live with the closed address and `POST /game`: no row of the earlier run is left, the new row is `failed` `not-reached`, and day 1 over HTTP falls back `not-reached`.
     - `TestAForecastOfAnEarlierRunIsRefused` (AC 4, AC 5): the Matrix rows "Stale fetch" and "Reset during a fetch". (a) The stale row of run - 1 is armed with a stub `ok` whose `Seen().path` stays "". (b) `Prefetch` is called directly with the game marked `resetting` (put back after). (c) A fetch against stub `slow 10` is in flight (wait until `^$LOCK` shows the fetch lock), then `Reset.Reset()` in-process, timed with `Advance.Now()`.
   - `Test/Installer.cls` +1: `TestTheWeatherLineStatesOnlyTrueReasons` (AC 8). It uses **new** `Test/WeatherListDouble.cls` (`Extends OcuRush.Engine.Weather`, `Parameter LOCATIONS` set to a data API name the product does not have) and **new** `Test/WeatherThrowDouble.cls` (`Resolve` throws). The first double's `Warehouse` and `Check` give the first reason, and the second's `Check` gives the second, with mode `recorded` and an empty URL and point. `Installer.WeatherLine("recorded", "", <reason>)` equals each ruled line exactly.
8. Hermeticity, the gates, the mutations and the one live measurement (Verification).

**Acceptance Criteria:**
- AC 1 (Story AC; AD-14; Rule 3; the Integration AC). Given live mode with a local stub as the stored hourly URL, when a new game starts over HTTP or a season is activated with a game present, then `OcuRush Weather` fetches the forecast in its own job and keeps the series on a `forecast` row, outside the advance and the world lock, with one request carrying the generic headers. The advance (`POST /day/advance`) then reads that series into the day's `HumidityReading`. (`WeatherAhead:TestANewGame…`, `TestActivating…`)
- AC 2 (Story AC). Given a kept series, when a day is advanced over HTTP, then its reading has that day's 24 hours of the newest covering series, mode `live`, the series' source and fetch time, and no request on the advance's path. When no kept series covers the day, the reading is the day's sample, with `fallback` saying why. The reading's `mode`, `source`, `fetchedAt` and `payload.sample`/`fallback` say which one was used. (`TestANewGame…`, `TestAFailedForecast…`, `WeatherRule`)
- AC 3 (Story AC, at most once per game day). Given live mode, when days are played, then a fetch is armed at most once per run and game day, only when the next day is a season day, no kept series covers it and no fetch is pending. (`TestANewGame…`, `TestAStalled…`, `WeatherRule:TestARefresh…`)
- AC 4 (Story AC, never blocks; AD-17). Given a stub that stalls past 3 s, when the game starts and day 1 is advanced over HTTP at once, then the advance reaches every scene within the content gate's limit (4 s), with the sample, while the fetch is still running. The fetch gives up at 3 s. Only one fetch runs at a time, and a reading is never queued behind one. A reset is not held up (the fetch takes the world lock only for its keep). (`TestAStalled…`, `TestOneForecast…`)
- AC 5 (AD-5). Given a series or a fetch of an earlier run, or a fetch that ends during or after a reset, when the item takes the fetch or a day is advanced, then it is refused or ignored, logged where AD-5 says, and never used by the current game. (`TestASeriesOfAnEarlierRun…`, `TestAForecastOfAnEarlierRun…`)
- AC 6 (Story AC; AD-19). Given recorded mode, the play-through or any gating test, when games are played, then no forecast row is armed and readings are exactly 3.3's. No test reaches the real service. (`Weather:TestEachAdvance…` (store empty after `POST /game`), `PlayThroughRun`, `PlayThroughFault`, the content gate)
- AC 7 (Story AC). Given a throwaway stack in live mode, when one new game and days 1 to 3 are played against the real forecast service, then exactly one request is sent. The prefetch's `fetchMs`, each advance's answer time and advance-to-ready, and each reading's mode are recorded under Verification beside the content gate's timings. (Verification (once), not a test)
- AC 8 (DW-132, U-55). Given the installer's weather check, when the locations read fails or the check stops with an error, then the `Weather:` line is exactly "Weather: recorded (the product's warehouse list could not be read)" or "Weather: recorded (the forecast check stopped with an error)". (`Installer:TestTheWeatherLine…`)
- AC 9 (gates). Given the story's tree on fresh `ocr-3-3c-*` stacks, when the unit gate (with `Boundary`, `Clock`, `WebApps`, `Production`), the shell suite and `ci/content-gate.sh <stack> fixture-3day` run, then all pass, with 504 declared and run. `playthrough.json` is unchanged apart from its timings, which are restored byte for byte.

### Review Findings

Code review, 2026-12-06 (full; four layers, full-opus: blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor). 32 findings: high 0, medium 1, low 29, false 2; 28 entries after grouping. 8 patched (1 medium, 7 low), 20 rejected, 0 deferred, 0 decision-needed. Every patch is in tests except one deleted local.

- [x] [Review][Patch] (medium, verification-gap A) `TestAFetchThatEndsAfterAResetOrANewRunIsRefusedUnderTheLock` did not pin that the refusing check runs under the world lock: moving it above `WorldLock.Take` left the test green. `WeatherGuardDouble.Stale` now records `WorldLock.Held()` for each call (`Checks`), and the test asserts `01` [src/OcuRush/Test/WeatherGuard.cls:83]
- [x] [Review][Patch] (low, verification-gap B) The `throw-late` double threw on the second `Stale` call by count, so one extra check before the lock would have let `TestAnErrorUnderTheWorldLockLetsGoOfIt` stay green while it no longer tested the lock's release. The double now throws on the first `Stale` made under the world lock, and the test asserts `ThrewLate` is 1 [src/OcuRush/Test/WeatherGuardDouble.cls:45]
- [x] [Review][Patch] (low, verification-gap) The in-process advance of `TestAFailingArmDoesNotFailTheAdvance` now calls `Reset.SyncCubes()` after the day (the cube-sync convention) [src/OcuRush/Test/WeatherGuard.cls:153]
- [x] [Review][Patch] (low, blind-hunter + acceptance-auditor) The Matrix's "kept within 5 s" had no test (only the 8 s wait). `KEPTSECONDS` 5 is now asserted in `TestANewGameKeepsTheForecastAndTheAdvanceReadsIt` and `TestActivatingASeasonKeepsTheForecast` [src/OcuRush/Test/WeatherAhead.cls:15]
- [x] [Review][Patch] (low, blind-hunter) Wrong doc comments. The docs of `AssertFromSeries` and `AssertSample` named a `day` argument the methods do not take, and `WeatherGuard`'s class doc said every call is armed as sent [src/OcuRush/Test/WeatherAhead.cls:115, src/OcuRush/Test/WeatherGuard.cls:6]
- [x] [Review][Patch] (low, blind-hunter) `Boundary`'s test docs said the weather item takes the world lock only in `Take`, and they listed four `WeatherCall` methods. They now name `Prefetch`'s keep, the forecast lock and every `WeatherCall` method [src/OcuRush/Test/Boundary.cls:733]
- [x] [Review][Patch] (low, blind-hunter) `SupplierSceneCase.Play` called its own subclass's `Test.Weather.Keys`. `Keys` moved to `SupplierSceneCase`, and `Weather` and `WeatherAhead` inherit it [src/OcuRush/Test/SupplierSceneCase.cls:50]
- [x] [Review][Patch] (low, reviewer) `Prefetch` set a local, `tFinished`, that it never used [src/OcuRush/Engine/Weather.cls:312]

Rejected (each with its Rule 15 disposition):
- verification-gap C (low): `AssertEnded`'s `WorldLock.Held() = 0` cannot fail in `TestAWorldLockThatIsNotTakenEndsTheCallFailed` (another job holds the lock), and the last assertion of `TestAFetchThatEnds…` only re-reads the test's own cleanup. Wontfix-accepted: these are helper checks, and each test's pinning assertions can fail. reopen_if=a WeatherGuard pinning assertion is shown unable to fail.
- verification-gap E (low): the frontmatter `deferred:` and AC 9's "504" are stale. The fix edits the spec; this review's gate ran 510 of 510.
- verification-gap F (false): the QA files are untracked. The lead commits them with the story; this is not a defect.
- edge 1 (low): nothing guards `Make` against `Forecasts` or `Choose` throwing. Wontfix-theoretical: only `Keep` writes `Series` (from `%ToJSON`), and every kept series has hours. It would become real if anything else wrote `Series`.
- edge 2 (low): a forecast row that stays pending blocks refreshes. This repeats the implement triage's Blind 1 with no new evidence. reopen_if=a live game stays on the sample after a send failure or a production restart.
- edge 3 + blind 2 (low): `Prefetch` checks neither its row nor the stored mode again before it fetches, so a request taken just after a plain reset fetches once. Wontfix-theoretical: a reset marks the game `resetting` and purges the item's queue (AD-5), and the late keep is refused. In tests the stored address is a stub, the closed port or "". A failing `WeatherAhead` test can return before `WaitRows`, but only on a red run and against the stub.
- edge 4 + blind 1 + auditor 3 (low): live mode arms a fetch even for a season or day that names no sample. By-design: the Code Map prescribes the three `Ahead` calls, and AD-14 fetches at a new game. Both shipped seasons name a sample for every day. It reopens through a spec amendment if Rush Week leaves a day without a sample.
- edge 5 (low): an activation arms a fetch over a game left `resetting`. Wontfix-theoretical: `Prefetch` refuses it and logs the refusal.
- edge 6 (low): a reinstall arms the activation's fetch, then the new game's. By-design: U-57 rules "a reinstall adds one for the activation".
- edges 7, 8, 9 and 11 (low): `Ahead`'s race, rows from before `Kind`, the busy re-send and the `Copy` throw repeat the implement triage's Blind 8, 7, 2 and 4, with no new evidence.
- edge 10 (low): a kept series serves on after a long pause or an address change. By-design: interpretation (i) (U-57), and the reading carries the series' real fetch time.
- edge 12 (low): the stalled test's pending check needs the advance to answer within the 3 s fetch. By-design: that is AC 4's observable ("while the fetch is still running").
- blind 3 (low): `WeatherOperation.Take` drops `Prefetch`'s status. Wontfix-theoretical: `Prefetch` records its outcome and logs every error itself. It would become real only if a store write failed inside `Prefetch`'s `Catch`.
- blind 4, static part (low): no static scan pins where the forecast lock is taken. Wontfix-theoretical: the lock order is pinned by the mutation "`Prefetch` takes the world lock around its fetch" and by `WeatherGuard`.
- blind 5 (false): `PlayThroughRun`'s check that no forecast was armed depends on timing. `Unclean()`, asserted last, counts every `WeatherCall` row, so a row the final game armed fails it (mutation 9b was red).
- blind 7, the rest (low): `WeatherAhead` uses `Test.Weather`'s class methods, and `WeatherGuard` uses `WeatherAhead`'s. By-design: the spec has them called, not copied (Rule 2).
- auditor 1 (low): AC 9's evidence counted 504 while 510 are declared. Closed by this review's gate: 510 of 510 on a fresh `ocr-3-3c-f2`.
- auditor 4 (low): the engine-log refusal text now says "weather work". Engine-log text is internal and no route serves it, so it is not public text.
- auditor 5 (low): the `stale-run` double moves `^OcuRush.Run` forward and back. Wontfix-accepted: test-only, put back in the same loop, and no row is made under the bumped run. reopen_if=a test after WeatherGuard sees a run lower than one it used.

## Spec Change Log

## Review Triage Log

### 2026-12-06 - Review pass
- verdicts: 32 findings - high 0, medium 2, low 29, false 1, maybe-false 0
- findings:
  - `[low]` `[reject]` Blind 1: a forecast row that never gets an outcome (job died after the claim) stops every refresh - reachable only when the production stops mid-fetch inside a game of at most five days, and a reset or new game clears it; the fix needs an age rule (more than a direct correction). reopen_if=a live game is seen to stay on the sample after a production restart.
  - `[low]` `[reject]` Blind 2: a busy request is claimed, sent and put back again every poll for up to 3 s - the ruling (Decided in-stage 2, Matrix "Two fetches requested") is "sent again later"; only rapid new games reach it, and the cost is a few message rows.
  - `[low]` `[reject]` Blind 3: a failed or slow first fetch is not retried before the next day - the Matrix row "Stalled service" says no refresh is armed at day 1 while a fetch is pending; spec-bound.
  - `[low]` `[reject]` Blind 4: `PlayThrough.Run` leaves the recorded override set if `Season.Active.Copy` throws - `Copy` returns a status and does not throw for a missing season; the override is process-local.
  - `[low]` `[reject]` Blind 5: `Check`'s Catch gives no detail - U-55 fixes the line; the reason is the ruled text.
  - `[low]` `[reject]` Blind 6: the next game day is computed in three places - three short `$Select` expressions with different inputs; no caller diverges today.
  - `[low]` `[reject]` Blind 7: rows from before this change have no `Kind` - the store is cleared by every reset and the install ends with a new game; no upgrade path keeps rows.
  - `[low]` `[reject]` Blind 8: `Ahead` is not atomic - one player at a time; the unique index already stops a second row and `Ahead` logs the clash as `weather-error` and returns 0.
  - `[low]` `[reject]` Blind 9: doc comments - "holds no lock" says the operation's own code holds none, and "never on the advance's path" is about the request, which `Ahead` does not make.
  - `[low]` `[reject]` Blind 10: margin of `TestOneForecastIsFetchedAtATime` and removed HTTP fallback tests - passed on 6 runs; the fallback codes are pinned in process by the spec's plan (Decided in-stage 3).
  - `[false]` `[reject]` Blind 11: `Slice` ignores the series' timestamps - interpretation (i) of U-57 ("covers" by position from the armed day) is ruled; the Matrix expects day 2 to read hours 24 to 47.
  - `[low]` `[reject]` Edge 1: pending row blocks `Needs` - same as Blind 1.
  - `[low]` `[reject]` Edge 2: busy flood - same as Blind 2.
  - `[low]` `[reject]` Edge 3: one bad later period makes the whole series `bad-answer` - the service gives a number for every period; the whole answer is refused as 3.3's `Hours` did.
  - `[low]` `[reject]` Edge 4: a row with invalid `Series` text makes `Forecasts` throw - only `Keep` writes it, with JSON from `%ToJSON()`.
  - `[low]` `[reject]` Edge 5: `NewGame` arms for day 1 without checking the season has a day 1 - a season has at least one day (the loader refuses none).
  - `[low]` `[reject]` Edge 6: `Log.Failure` inside `Ahead`'s Catch could throw - the log writes through a plain insert that does not throw in normal use.
  - `[low]` `[reject]` Edge 7: duplicate arm gives a `weather-error` row - same as Blind 8.
  - `[low]` `[reject]` Edge 8: a reset between commit and `Ahead` arms a row of the old run - `Forecasts` reads only the run's own rows, so the row is never used, and the item refuses it with a `stale-run` row.
  - `[low]` `[reject]` Edge 9: `Arm` misses rows with a NULL `Kind` - same as Blind 7.
  - `[low]` `[reject]` Edge 10: override leak in `PlayThrough` - same as Blind 4.
  - `[low]` `[reject]` Edge 11 (claim): `NewGame` does not check the season's days - same as Edge 5.
  - `[low]` `[reject]` Edge 12 (claim): `Ahead` can throw from its Catch - same as Edge 6.
  - `[medium]` `[patch]` Verification-gap 1: part (c) of `TestAForecastOfAnEarlierRunIsRefused` read the log right after the lock was free, before the job's keep, refusal and log - patched: a 0.5 s settle before the assertions; mutation 9a (log a refusal as `forecast-failed`) is red.
  - `[medium]` `[defer]` Verification-gap 2: the error paths of `Prefetch` and `Ahead` have no test of their own - adding tests moves the declared count off 504; deferred.
  - `[low]` `[patch]` Verification-gap 3: no test arms a second row for one run and day, and the `ActivateSeason` last-day clamp has none - patched the first (`TestOneForecastIsFetchedAtATime` asserts a second `Ahead` for days 0 and 1 arms nothing); the clamp is deferred.
  - `[low]` `[patch]` Verification-gap 4: the `PlayThrough` change had no mutation line - patched: mutation 9b is recorded and red; the added `forecast-failed` assertion stays because Task 6 names it.
  - `[low]` `[patch]` Verification-gap 5: four edits without a mutation line - recorded 9c (`Advance` does not call `Ahead`) and 9d (the item ignores `Kind`), both red; the `Arm` filter and the adapter's `Kind` are covered by `TestOneForecastIsFetchedAtATime` and `TestANewGame...` through the same path.
  - `[low]` `[reject]` Verification-gap 6: `Installer`'s throw double relies on the installed warehouse - the same pattern as `TestTheWarehousePointIsTheKitsCoordinates`.
  - `[low]` `[reject]` Verification-gap 7: `TestAStalledForecastDoesNotHoldTheAdvance` asserts a real-time bound - the bound is the gate's own, as the spec says.
  - `[low]` `[reject]` Verification-gap 8: part (c) ends while the slow stub may still run - the stub serves one request and exits; `GameCase` resets before each test.
  - `[low]` `[reject]` Intent-alignment: descriptive report, no defect named. It notes that installer lines and stale refusals are tested at store and method level and that the "no request on the advance" is inferred from the reading's own fetch figures; the spec's Task 7 plans exactly those tests.

## Design Notes

### For the lead's ruling (veto window; planned in full, built as written unless vetoed)

**1. `OcuRush.Engine.Weather`, the new members:**
- `Ahead(run, day, next = "") As %Boolean`. It never throws.
  - When `Mode()` is `live`, `next` is not "" and `Needs(WeatherCall.Forecasts(run), next)`, it arms `WeatherCall.Ahead(run, day)` and returns 1 when a row was made.
  - In recorded mode it does nothing.
  - An error is logged as a `weather-error` failure from `AHEADSOURCE` (subject `OCR-<run>-D<day>-forecast`) and returns 0.
  - Callers: `Reset.NewGame` with `(run, 0, 1)`; `ActivateSeason` with the current game day, only when a game row exists; `Advance` after phase 1 with `(run, d, d+1 or "")`.
- `Prefetch(id, run, day, Output outcome)`, in the item's job. It never throws and never holds a lock across the fetch. The subject is `OCR-<run>-D<day>-forecast` (a log subject only; no row has it).
  1. If `Stale(run)` is not "": `refused`, a `stale-run`/`resetting` refusal, `Finish(id, "refused")`, and no request.
  2. `Lock +` `FETCHLOCK` `:0`. If it fails, `WeatherCall.Unclaim(id)` and outcome `busy`, with no log. The adapter sends the row again on a later pass.
  3. With no `WeatherUrl()`, the code is `no-url`. Otherwise `Fetch(url, FETCHSECONDS, USERAGENT)` runs, timed with `Advance.Now()`. An error code, or `Series` failing (`bad-answer`), is the code.
  4. `Lock -` `FETCHLOCK`.
  5. Under `WorldLock`, `Stale(run)` is checked again (as step 1). Then `Keep(id, run, "kept"|"failed", <series JSON>)`, then the release.
  6. A keep that changed no row (a reset cleared it) is `refused`, with no log. A kept `failed` row adds one `forecast-failed` failure: "<code>: <detail>".
- Series JSON:
  - kept: `{source, fetchedAt, fetchMs, coordinates, hours}`, with `fetchedAt` = `$Extract(Stamp(), 1, 19) _ "Z"`, `coordinates` = `WeatherPoint()`, and `hours` the first `SERIESHOURS` at most;
  - failed: `{error, fetchMs}`, with no `fetchMs` for `no-url`.
- Pure:
  - `Covers(count, anchor, day)`: `day > anchor` and `(day - anchor) * HOURS <= count`.
  - `Slice(hours, anchor, day)`: the 24 hours from `(day - anchor - 1) * HOURS`, or "".
  - `Needs(forecasts, next)`.
  - `Choose(forecasts, day, Output code)`: `{hours, source, fetchedAt, fetchMs, coordinates}` or "" (rules in Task 7's `WeatherRule` items and the Matrix).
- `Make` (live): `Choose(WeatherCall.Forecasts(run), day, .code)`.
  - A pick gives a `live` reading with the pick's source, `fetchedAt`, `coordinates` and `fetchMs`.
  - Otherwise the fallback code is `code`, with the detail "no kept forecast covers day <d>" or "the forecast fetched ahead of day <d> failed", and 3.3's sample path and `weather-fallback` row follow.

**2. Stored data:**
- (a) `OcuRush_Store.WeatherCall`:
  - `Kind` (`reading`, default, or `forecast`) and `Series` (a), with the unique index on `(Run, Day, Kind)`;
  - a `forecast` row: `Run`, `Day` = the game day it was armed on, `Mode` `live`, `Sent`, `Outcome` (`kept`, `failed` or `refused`; "" while pending), `Series`;
  - a reset clears it with the store; there is no registry entry and no grant.
- (b) `WeatherRequest.Kind`.
- (c) Reading payload: the new `fallback` code `no-series`; the codes `http-<n>`, `timeout`, `not-reached`, `no-url` and `bad-answer` now come from the newest failed fetch. A live reading's `fetchedAt` and `fetchMs` are the series' own. The keys are unchanged.
- (d) Engine log:
  - the new code `forecast-failed` (failure);
  - `stale-run`, `resetting` and `weather-error` from the new sources `…Weather:Prefetch` and `…Weather:Ahead`;
  - the subject `OCR-<run>-D<day>-forecast`.

**3. Production setting:** `OcuRush Weather` goes from pool 1 (U-54) to 2, so that a reading is answered while the other job fetches (spike-findings l.48 measured a pool's jobs working in parallel). Without polling (AD-15), the fetch is started by a store row that `OcuRush Entry`'s existing adapter sends, as the reading's call is. There is no new item, no adapter and no AD-1 letter.

**4. A new lock, a spine Conventions row (Rule 20, the lead's).** `^OcuRush.Lock("forecast")`, taken with timeout 0 by `Prefetch` around its fetch only, never under or around the world lock, so at most one fetch runs, also across rapid new games whose store rows a reset cleared. Proposed Concurrency sentence: "A third lock, `^OcuRush.Lock("forecast")`, taken with no wait by `OcuRush Weather` around a background forecast fetch only, lets one fetch run at a time; a request that finds it held is sent again later, so a reading never waits on a fetch (Story 3.3c)." Alternative if vetoed: no lock, with a rare wait of up to 3 s on a reading after rapid new games. That weakens AC 4.

**5. External requests.**
- One hourly `GET` per live new game.
- One per activation that finds a game, which at a fresh install is none.
- At most one refresh per game day, and only when needed.
- None on an advance.
- A fresh `local`/`demo` install makes the points request plus one hourly request (the new game step). A reinstall adds one for the activation.
- With the 156-hour NWS answer (3.3 measured), a game of up to 5 days needs no refresh.
- The measurement (AC 7) makes exactly 1.
- The `User-Agent` stays `OcuRush`.

**6. Interpretations the lead may reverse:**
- (i) *"Covers"*: a series kept on game day *a* serves day *d* > *a* with its hours from `(d - a - 1) × 24`, as 3.3's live reading took the next 24 hours from its fetch. The newest covering series wins.
- (ii) *"At most once per game day"*: at most one fetch per run and day, armed only when needed (fewer real requests).
- (iii) *Activation*: it fetches only when a game row exists, because a series is run-scoped and at a fresh install the next step's new game would discard it.
- (iv) *"The reading's source says which"*: the reading's provenance (`mode`, `source`, `fetchedAt`, `payload.sample`/`fallback`). 3.3's live and recorded `source` are the same NWS address, and AC "recorded mode as in 3.3" fixes the recorded `source`. `fetchedAt` and `mode` tell them apart.

**7. Public text:** only U-55's two lines (AC 8), word for word. There is no other new installer, loader or scene text. `ASSETS.md` is unchanged: its "in live mode when the live forecast fails or takes longer than 3 seconds" stays true, since each of those cases still uses the sample. The lead may want it widened to "or no forecast fetched ahead covers the day".

No owner-only item. No AD amendment (AD-14 is read as amended, U-56). No number stated as a product target changes. No AC contradicts an AD's Rule, and no NFR is unmeasurable (Rule 5).

### Decided in-stage (each reversible inside this story)
1. *Extend `WeatherCall` with `Kind`* rather than add a third store table that copies `Unsent`/`Claim`/`Finish` (Rule 2). One adapter loop, one request class, one host.
2. *Busy means unsent again.* A request that finds the fetch lock held goes back to `Sent` 0. It is not dropped and does not wait, so no job blocks.
3. *Live tests move* from `Weather` (near 115 s) to the new `WeatherAhead`. The fallback codes are pinned in-process (fast). Real HTTP covers Rule 3's three cases.
4. *`Warehouse` treats an error status or a throw from the locations read* as "could not be read", so the text holds whatever `ListRecords` does with an unknown name.
5. *The measurement clears the stored URL once the series is kept* (`SetWeather("live", "", <point>)`), so a refresh cannot reach the service and exactly one request is sent.
6. *No split.* About 280 source lines in 10 files and 550 test lines in 8 files, about 0.6× 3.3 (1,400 lines, 35 files, done in one pass). The goals share one seam (the kept series), and DW-132 is 10 lines.
7. *Planning probes.* The tree was clean (HEAD `70b34b06981f181d3914404a21934e7b8930e4b9`, `OCR-epic3`). No stack was started, the dev slot was not called, and nothing was fetched.

### Governing ADs (Rule 6)
- AD-1: no `Ens*` in the engine; reads through `Dataset`; no letter.
- AD-2: one reading row per day, unchanged.
- AD-4: samples per day stay in the season.
- AD-5: run on every request, refusal under the lock, the store cleared at reset, the queue purge through the item list.
- AD-7: the play-through is rerun.
- AD-8: the reading is read back with run, day and uid.
- AD-12: `ocr-3-3c-*` stacks only.
- AD-13: no grant.
- AD-14 (amended): the background fetch and the kept series.
- AD-15: no polling, the item list.
- AD-17: the 4 s gate limit, the 3 s bound.
- AD-18: the profile sets the mode.
- AD-19: no clock read, gating in recorded mode.
- Conventions: Concurrency (item 4), Engine state, External requests, Output, Product defects.

### Integration (Rules 1-2)
- This story extends a service (`OcuRush Weather`) with the kept series.
- Integration AC: AC 1/AC 2. The consumer is `POST /day/advance` over real HTTP, whose `HumidityReading`, read through the data API, carries the kept series' hours, source and fetch time.
- Consumed-by:
  - 3.3b (the scene shows `fetchedAt`, `source`, `mode` and `fallback`, `no-series` included);
  - 7.1/7.2 (current humidity, mode, fetch time);
  - 8.2 (each player's new game fetches once);
  - the AD-18 health route (a later story).
- Consumes: 3.3's `Engine.Weather`, `Store.WeatherCall`, `OcuRush Entry`'s adapter, `WorldLock`, `Reset.Run`/`InProgress`/`NewGame`, `Store.CallLog.Stamp`, `Advance.Now`, `Engine.Log`, `Config`.

### Extend, don't copy (Rule 2)
- The fetch rides 3.3's store row, adapter, request, host and `Fetch`.
- `Series` is `Parse` with a cap.
- The fallback is `Make`'s sample path.
- The refusal is `Stale`/`Stopped`'s rule.
- The keep follows `Take`'s locked insert.
- `Play` moves to `SupplierSceneCase`, and `Weather`'s class-method helpers are called, not copied.

### Ledger (Rule 17)
- DW-132 (routed here): addressed by AC 8 with U-55's texts word for word.

### Lead rulings (U-57, veto window; decided 2026-12-06)

- **Accepted as planned:** Design Notes "For the lead's ruling" items 1 to 7: the new `Engine.Weather` members, the stored data (`WeatherCall.Kind` and `Series` with the unique index on `(Run, Day, Kind)`, `WeatherRequest.Kind`, the fallback code `no-series`, the engine-log code `forecast-failed`, the new sources and the subject `OCR-<run>-D<day>-forecast`), `OcuRush Weather` at pool 2 with no polling, the lock `^OcuRush.Lock("forecast")` (the spine's Concurrency row now carries the proposed sentence), the external requests exactly as listed, interpretations (i) to (iv), and the public text: only U-55's two lines, word for word. `ASSETS.md` stays unchanged.
- **No network in tests:** no unit test, shell test or content-gate run reaches the real forecast service; live tests use the local stub only, and `GameCase` keeps starting every test in recorded mode. The AC 7 measurement is the only real request: run it once, on a throwaway test-profile stack, send exactly one request with the `User-Agent` `OcuRush`, and record the exact URL host, the UTC time and the figures in `## Verification`. If anything would send a second request, stop and report instead.
- **Python:** standard library only.
- Measure the labelled unknowns first and record them in `## Design Notes`; if a measurement contradicts the plan, take the spec's fallback or stop with `blocked` and the figures.
- The engine role gains no grant: `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` holds its list unchanged (owner condition U-47). `Test.Clock` and `Test.Boundary` stay green. AD-1 keeps its letters.
- Failing test output goes to a scratch file under `/private/tmp/claude-501/s/409686680537/scratchpad/impl-3-3c/`; print only the test name, line and status codes, never assertion text, engine-log text or product error text.

### Measured

Task 1, on `ocr-3-3c-dev` (2026-12-06, stub only, no request to the real service). All three held, so no fallback was taken.
- (a) With `OcuRush Weather` at pool 2 (two alive jobs) and stub `slow 10`: after a live `NewGame` the fetch lock was held 311 ms later; a reading (`Weather.Call`, day 1) was answered in 89 ms (164 ms in a first run) while the `forecast` row still had no outcome and the lock was still held; the reading was the sample's with `fallback` `no-series`. The fetch then ended `failed` `timeout` with `fetchMs` 3010, 2971 ms after the reading.
- (b) `Lock +^OcuRush.Lock("forecast"):0` in a second job while the first held it: `$Test` 0 after 0 ms.
- (c) Recorded mode, `Weather.Call` for days 1 to 3: 146, 115 and 110 ms after the change (275, 26 and 101 ms before it, first call cold): about 0.1 s, as in 3.3.

## Verification

Run from `/Users/jbrandt/git/contests/contest-50/OcuRush`, and check `git rev-parse --show-toplevel` first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`. Never read or write `_bmad-output/unattended`, and never run `_bmad/scripts/unattended-inbox.sh`. Never `rm` a computed path (Rule 22): restore with `git checkout -- <file>` or `cp`. Pass all of this, the working directory and Rule 13's read-once rule to every subagent.
- Every command runs in the foreground with `timeout: 600000`, one class or batch per call, and each finishes under 150 s. Never use `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once.
- State-changing work runs only on `ocr-3-3c-*` stacks this run starts and removes, at most two at once, on 127.0.0.1. The dev slot `c50-rush-a` (`server` `ocurush-slot-a` on every MCP call) is for read-only probing. Touch no other instance.
- 🔒 Never print a credential value, an engine-log row's text, a capture's text, a failed assertion's text, a product error text, or any query result that could hold the service password. Print counts, booleans and codes, or text that `OcuRush.Product.Gateway.SecretIn` has cleared. When a test or probe fails, send its output to a file under `/private/tmp/claude-501/s/409686680537/scratchpad/<stage>-3-3c/` (for example `impl-3-3c/`), and print only names, line numbers and codes. Pass this paragraph to any subagent.
- No unit test, shell test or content gate reaches `api.weather.gov`. A live test uses `Test.WeatherStub` only. The one real request is AC 7's (once) step.
- Unit tests assert timing only against the gate's bounds (4 s advance-to-ready, AD-14's 3 s as `fetchMs` 2900 to 3500), never the targets. A test that steps days in-process calls `Reset.SyncCubes()` after each day.
- **Shared surfaces:**
  - `Install.ProductionItems` (`OcuRush Weather` pool 2: `Production` l.132, l.268; `CheckListedConfiguration`);
  - `OcuRush.Store.WeatherCall`'s columns and index (`GameCase.Unclean`, `Advance`'s and `Weather`'s row counts, `Boundary`'s scans);
  - `WeatherRequest` (`ChoiceHosts` l.95);
  - the engine-log codes and sources;
  - `Installer`'s `Weather:` lines (l.170-196);
  - `Test.Weather`'s methods (three move out);
  - `SupplierSceneCase` (gains `Play`);
  - `Reset.NewGame` and `ActivateSeason` (arm only in live mode);
  - the declared count, 495 → 504.
- Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (loop) `bash ci/stack.sh up 3-3c dev`. Expected: `project=ocr-3-3c-dev` and `web=127.0.0.1:<port>`.
  - Copy each changed file in with `docker compose -f docker-compose.yml -p ocr-3-3c-dev cp <file> iris:/opt/ocurush/<path>`, then `Do $SYSTEM.OBJ.Load("<path>","ck")` in `iris session IRIS -U SC`.
  - After `ProductionItems` or a host changes, run `Do ##class(OcuRush.Install.Installer).StepProduction("/opt/ocurush/","test")` and restart the production.
  - After the `WeatherCall` index change, `Do ##class(OcuRush.Engine.Reset).Reset()`.
  - Expected: compiled and loaded.
- (once) Task 1 (a) to (c) on `ocr-3-3c-dev`, printing only booleans, codes and ms.
- (loop) One class per call among `WeatherRule`, `WeatherAhead`, `Weather`, `Installer`, `Production`, `PlayThroughRun`, `Advance`, `ChoiceHosts`, `Boundary` and `Clock`: `OCR_UNIT_STACK=ocr-3-3c-dev OCR_UNIT_CLASSES='<class>' bash ci/unit-test.sh > <scratchpad file> 2>&1`. Print the exit code and the `unit:` counts line. On a failure, `grep -nE '^ {4,6}(OcuRush|Test).*failed'` for names only. Expected: no failed method; record each class's time.
- (once) Unit gate on a fresh `ocr-3-3c-f1`, one call per batch, printing the exit code and counts only. The batches:
  - `AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild WeatherRule`
  - `CustomCubes CustomObjects Gateway`
  - `Generator Installer Issues Kit ProductMemberMap`
  - `Production ResetRegistry SeasonActivation ServiceUser`
  - `Scene WebApps WorldLock WorldPlan WorldRule`
  - `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule EngineLog`
  - `PlayThrough`
  - `PlayThroughFault`
  - each alone: `WeatherAhead`, `Weather`, `Advance`, `Routes`, `NextLot`, `ExpiryScene`, `Reset`, `World`, `Choice`, `ChoiceApplied`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`, `ChoiceAgain`, `ChoiceStale`, `PlayThroughRun`, `SceneFinal`, `AdvanceRepair`, `SupplierOnTime`, `SupplierOnTimeGame`, `Slip`, `SupplierScene`, `SupplierSceneGames`.

  Any class that no batch names runs alone. A batch past 140 s is split. Expected: every batch passes, with 504 declared and run.
- (once) Hermeticity on `ocr-3-3c-f1` before it is removed: each `WeatherAhead` method alone in reverse order, then `Installer:TestTheWeatherLineStatesOnlyTrueReasons` and `WeatherRule`. Expected: pass; `Unclean()` ""; `WeatherMode()` `recorded`; `WeatherUrl()` ""; no `forecast` row; `^$LOCK` holds no `^OcuRush.Lock("forecast")`. Then `bash ci/stack.sh down ocr-3-3c-f1`.
- (once) Content gate on a fresh `ocr-3-3c-cg`:
  - `OCR_CONTENT_GATE_TIMEOUT=140 bash ci/content-gate.sh ocr-3-3c-cg fixture-3day > <scratchpad file> 2>&1`, then `bash ci/gate.sh content`. Expected: `PASS fixture-3day`, `PASS content`.
  - With `jq`: the same eight option ids `taken`; `unreachable`, `literal` and `faults` empty; rows 155/5/6/3/8; hash `c47827bb…` unchanged. Print the booleans, counts and `timings.*.max` only.
  - Only timings change (recorded mode is unchanged), so restore `content/fixture-3day/playthrough.json` byte for byte (`git checkout -- content/fixture-3day/playthrough.json`).
  - Keep the stack for the next step.
- (once) **The live measurement (AC 7), the only real request**, on the content gate's stack or a fresh `ocr-3-3c-live` (`test` profile, so the install made no request):
  - (1) In `iris session`: `Do ##class(OcuRush.Engine.Config).SetWeather("live","https://api.weather.gov/gridpoints/CTP/109,38/forecast/hourly","40.2641,-76.7954")` (3.3's resolved address; no points request).
  - (2) `curl -s -o /dev/null -w '%{http_code} %{time_total}' -X POST http://127.0.0.1:<port>/ocurush/api/game`. This is the one request, sent by the prefetch.
  - (3) Poll (≤ 10 s, in `iris session`) the `forecast` row of `OcuRush_Store.WeatherCall`: print its outcome, `fetchMs` and hour count. Then `SetWeather("live", "", "40.2641,-76.7954")`, so that no refresh can make a second request.
  - (4) For days 1 to 3: time `POST /ocurush/api/day/advance` and the `GET /ocurush/api/state` polls until phase `scenes` (advance-to-ready). Choose each scene's first option (`POST /scenes/<id>/choice` `{"option": …}`, as `Test.ApiCase.Choose` does) and poll until each decision is `applied`. Print per day: the HTTP code, the advance ms and the advance-to-ready ms. Then read the day's reading in `iris session` with `Dataset.GetRecord("humidityreadings", "OCR-<run>-D<d>-humidity-1", .r)` and print only its `mode`, and whether its payload has `fallback` (1/0).
  - (5) `SetWeather("recorded")`.
  - Record the figures under `## Verification` beside the gate's maxima. Expected: 1 request; every day `live`; advance-to-ready within the gate's limit. A failed fetch is reported as it is, never retried.
  - Then `bash ci/stack.sh down` for the stack.
- (once) `bash ci/gate.sh shell` with no `ocr-*` project up. Expected: `PASS shell`.
- (once) Mutations (Rule 19), each loaded from a scratchpad copy on `ocr-3-3c-dev` and never by editing the repository. Afterwards, reload the repository file and confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC 1: `Reset.NewGame` does not call `Ahead` → `WeatherAhead:TestANewGameKeeps…` red. `ActivateSeason` does not call `Ahead` → `TestActivatingASeason…` red.
  - AC 2: `Make` ignores the kept series → `TestANewGameKeeps…` red. `Slice` ignores the offset → `TestANewGameKeeps…` red (day 2). `Choose` returns `no-series` for a failed row → `TestAFailedForecast…` red.
  - AC 3: `Ahead` arms whatever `Needs` says → `TestANewGameKeeps…` (a day-1 row) and `TestAStalled…` red.
  - AC 4: `OcuRush Weather` pool 1 → `TestAStalled…` and `TestOneForecast…` red. No `FETCHLOCK` → `TestOneForecast…` red. `Fetch` joins for 10 s (join and socket) → `TestAStalled…` red. `Prefetch` takes the world lock before its fetch instead of after → `TestAForecastOfAnEarlierRun…` red (the reset waits for the fetch).
  - AC 5: `WeatherCall.Forecasts` ignores the run → `TestASeriesOfAnEarlierRun…` red. `Prefetch` skips `Stale` → `TestAForecastOfAnEarlierRun…` red.
  - AC 6: `Ahead` ignores the mode → `Weather:TestEachAdvanceWritesTheDaysRecordedReading` red (a row is left after `POST /game`).
  - AC 8: `Warehouse` counts a failed read as 0 warehouses → `Installer:TestTheWeatherLine…` red. `Check`'s `Catch` keeps the old text → red.
  - AC 7 is a measurement, not a test, and has no mutation.

**Manual checks:**
- `git diff` touches no spine, `epics.md`, `docs/api.md`, `tests/contract/`, `ci/`, `ASSETS.md`, `content/`, `Product/Security.cls`, `Engine/ResetRegistry.cls`, `Install/CustomObjects.cls` or `Api/*`.
- U-55's two lines match word for word. No non-ASCII character in code. No doc comment claims more than the code does.
- At the end, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-3-3c-*`.

### Results (implement pass, 2026-12-06)

Mutations (Rule 19), each loaded from a scratchpad copy on `ocr-3-3c-dev`, run, then the repository file reloaded (`git status --short` and `git diff --stat` unchanged afterwards, 17 files, 531 insertions, 187 deletions):
- mutation: AC 1: `Reset.NewGame` does not call `Ahead` -> `WeatherAhead:TestANewGameKeepsTheForecastAndTheAdvanceReadsIt` red.
- mutation: AC 1: `ActivateSeason` does not call `Ahead` -> `WeatherAhead:TestActivatingASeasonKeepsTheForecast` red.
- mutation: AC 2: `Make` ignores the kept series -> `TestANewGameKeepsTheForecastAndTheAdvanceReadsIt` red.
- mutation: AC 2: `Slice` ignores the offset -> `TestANewGameKeepsTheForecastAndTheAdvanceReadsIt` red.
- mutation: AC 2: `Choose` gives `no-series` for a failed row -> `TestAFailedForecastIsNamedInTheFallback` red.
- mutation: AC 3: `Ahead` arms whatever `Needs` says (`Needs` replaced by 1) -> `TestANewGameKeepsTheForecastAndTheAdvanceReadsIt` and `TestAStalledForecastDoesNotHoldTheAdvance` red.
- mutation: AC 4: `OcuRush Weather` pool 1 -> `TestAStalledForecastDoesNotHoldTheAdvance` and `TestOneForecastIsFetchedAtATime` red.
- mutation: AC 4: no `FETCHLOCK` test (`If '$Test` becomes `If 0`) -> `TestOneForecastIsFetchedAtATime` red.
- mutation: AC 4: `Fetch` joins for 10 s (`seconds = 10.0`) -> `TestAStalledForecastDoesNotHoldTheAdvance` red.
- mutation: AC 4: `Prefetch` takes the world lock around its fetch -> `TestAForecastOfAnEarlierRunIsRefused` red.
- mutation: AC 5: `WeatherCall.Forecasts` ignores the run -> `TestASeriesOfAnEarlierRunIsNeverUsed` red.
- mutation: AC 5: `Prefetch` skips both `Stale` checks -> `TestAForecastOfAnEarlierRunIsRefused` red.
- mutation: AC 6: `Ahead` ignores the mode -> `Weather:TestEachAdvanceWritesTheDaysRecordedReading` red.
- mutation: AC 8: `Warehouse` counts a failed read as 0 warehouses -> `Installer:TestTheWeatherLineStatesOnlyTrueReasons` red.
- mutation: AC 8: `Check`'s `Catch` keeps the old reason text -> `Installer:TestTheWeatherLineStatesOnlyTrueReasons` red.
- AC 7 is a measurement and has no mutation. After the mutations, `WeatherAhead`, `Production`, `Installer` and `Weather` ran green on the same stack (34 of 34).

Unit gate on a fresh `ocr-3-3c-f1` (before review): every batch passed, 504 declared and 504 run (batches 68, 32, 59, 46, 44, 56, 5, 9, then each class alone). Hermeticity on the same stack: each `WeatherAhead` method alone in reverse order, `Installer:TestTheWeatherLineStatesOnlyTrueReasons` and `WeatherRule` passed; `Unclean()` empty, `WeatherMode()` `recorded`, `WeatherUrl()` empty, no `forecast` row, no `forecast` lock held.

Content gate on a fresh `ocr-3-3c-cg`: `PASS fixture-3day` and `PASS content`; faults, unreachable and literal empty; rows 155/5/6/3/8; hash `c47827bb...` unchanged; timing maxima: reset 0.718 s, click-to-applied 0.571 s, advance-to-ready 2.278 s. `content/fixture-3day/playthrough.json` changed in its three timing maxima only and was restored byte for byte with `git checkout`.

Review-pass additions: mutation: `Prefetch` logs a refusal as `forecast-failed` -> `TestAForecastOfAnEarlierRunIsRefused` red. mutation: `PlayThrough.Run` removes the recorded override before the final new game -> `PlayThroughRun:TestThePlayThroughPlaysRecordedWhateverTheStoredModeIs` red. mutation: `Advance` does not call `Ahead` -> `TestANewGameKeepsTheForecastAndTheAdvanceReadsIt` red. mutation: the item ignores `Kind` (forecast requests handled as readings) -> `TestANewGameKeepsTheForecastAndTheAdvanceReadsIt` red. After the review patch (tests only), `WeatherAhead` (7), `Boundary`, `Clock`, `WebApps`, `WeatherRule` and `Weather` ran green on a fresh `ocr-3-3c-f2` (55 s for `WeatherAhead`), and the hermeticity run (each `WeatherAhead` method alone in reverse order) passed with `Unclean()` empty, mode `recorded`, no URL, no `forecast` row and no fetch lock held. `ci/gate.sh shell`: `PASS shell` with no `ocr-*` project up.

AC 7, the one real request (host `api.weather.gov`, `User-Agent` `OcuRush`, `ocr-3-3c-cg`, `test` profile; the content gate stack, built from the same tree): `SetWeather("live", ...)` at 2026-12-06T18:48:39Z, then `POST /game` (200, 0.241 s). One `forecast` row was made and ended `kept` with `fetchMs` 456 and 156 hours; the stored address was cleared at once, and the run ended with exactly 1 `forecast` row, so one request was sent. Days 1 to 3, over HTTP: advance 299, 281 and 238 ms (all 200); advance-to-ready 1002, 1516 and 1494 ms (the gate's limit is 4 s); every reading `live` with no `fallback` and `fetchMs` 456 (the series'). The mode was set back to `recorded`. For comparison the content gate's maxima (recorded mode) were: reset 0.718 s, click-to-applied 0.571 s, advance-to-ready 2.278 s.

### QA pass (2026-12-06)

New test files (QA): `src/OcuRush/Test/WeatherGuard.cls` (6 tests, 14 s), `src/OcuRush/Test/WeatherGuardDouble.cls` and `src/OcuRush/Test/AdvanceGuardDouble.cls` (doubles; no request to any service). Declared total 504 -> 510. DW-133 and DW-134 are pinned by these tests.
- mutation: `Prefetch`'s second `Stale` check removed (`tCode = ""` under the world lock) -> `WeatherGuard:TestAFetchThatEndsAfterAResetOrANewRunIsRefusedUnderTheLock` red (and `TestAnErrorUnderTheWorldLockLetsGoOfIt`, whose double throws in that second check).
- mutation: `WorldLock.Take` error branch disabled (`If 0 && $$$ISERR(tSC)`) -> `TestAWorldLockThatIsNotTakenEndsTheCallFailed` red; the branch without its `Finish(id, "failed")` -> same test red.
- mutation: `Prefetch`'s `Catch` no longer lets go of the fetch lock -> `TestAnErrorDuringTheFetchLetsGoOfTheFetchLock` red.
- mutation: `Prefetch`'s `Catch` no longer releases the world lock -> `TestAnErrorUnderTheWorldLockLetsGoOfIt` red.
- mutation: `Ahead`'s `Catch` rethrows -> `TestAFailingArmDoesNotFailTheAdvance` red; rethrowing only for day > 0 (the advance's call) -> the same test red.
- mutation: `ActivateSeason`'s last-day clamp removed (`next` = `game.Day + 1`) -> `TestActivatingASeasonOnTheLastDayArmsNoFetch` red.
- Each mutation was loaded from a scratchpad copy on `ocr-3-3c-qa` and the repository file reloaded afterwards; `git status --short` showed only the three new files. `WeatherGuard` 6 of 6, `Boundary` 15, `Clock` 3, `Weather` 6 (70 s, recorded-mode end to end: one reading per advance, no `forecast` row) and `WeatherAhead` 7 (52 s) pass; each `WeatherGuard` method alone in reverse order passes with `Unclean()` empty, mode `recorded`, no URL, no `forecast` row, and the fetch and world locks free.

### Code review (2026-12-06)

Mutations (Rule 19), each loaded from a scratchpad copy on `ocr-3-3c-f1`, which was then removed. The repository was never edited for a mutation:
- mutation: `Prefetch`'s second `Stale` check moved above `WorldLock.Take` (the run is checked after the fetch, with no world lock) -> `WeatherGuard:TestAFetchThatEndsAfterAResetOrANewRunIsRefusedUnderTheLock` red, through its `Checks` assertion `01`. Before the review's patch every assertion stayed green. `TestAnErrorUnderTheWorldLockLetsGoOfIt` also red.
- mutation: an extra `Stale` call before `WorldLock.Take`, plus a `Catch` that no longer releases the world lock -> `TestAnErrorUnderTheWorldLockLetsGoOfIt` red. Before the patch the double threw on the extra call, outside the lock, and the test stayed green.
- mutation: `Prefetch` waits 6 s before its keep (`Hang 6` after it lets go of the fetch lock) -> `WeatherAhead:TestANewGameKeepsTheForecastAndTheAdvanceReadsIt` and `TestActivatingASeasonKeepsTheForecast` red, through their 5 s assertion.
- QA's mutation "`Prefetch`'s second `Stale` removed" was re-run: red, as recorded.

Gates, all on stacks built from the final tree:
- **Unit gate**, fresh `ocr-3-3c-f2`: 510 declared, 510 passed, 0 failed, in 32 calls: the eight spec batches; then alone each of `WeatherAhead` (53 s), `WeatherGuard`, `Weather`, `Advance`, `Routes`, `NextLot`, `ExpiryScene`, `Reset`, `World`, `Choice`, `ChoiceApplied`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`, `ChoiceAgain`, `ChoiceStale`, `PlayThroughRun`, `SceneFinal`, `AdvanceRepair`, `SupplierOnTime`, `SupplierOnTimeGame` (119 s), `Slip`, `SupplierScene` and `SupplierSceneGames`. Afterwards `Unclean()` was empty, the mode `recorded` with no URL, no `forecast` row was left and the fetch lock was free.
- **Content gate**, fresh `ocr-3-3c-cg`: `PASS fixture-3day`. Faults, unreachable and literal empty; rows 155/5/6/3/8; 8 option ids taken; hash `c47827bb` unchanged. Maxima: advanceToReady 2.365 s (9 samples, limit 4), clickToApplied 0.485 s (15, limit 1), reset 0.694 s (3, limit 2). Only those three maxima changed, so `playthrough.json` was restored to `30f804c` byte for byte. `ci/gate.sh content`: `PASS content`.
- **Shell suites**: `ci/gate.sh shell`: `PASS shell`, with no `ocr-*` project up (173 s).
- **Not run**: `ci/install-test.sh` installs with the `local` profile, which sends real requests to the forecast service; it runs at the epic's amd64 proof. Judged by reading the code: its pinned lines still hold. The `Production:` line names the added items without pool sizes, the second run's steps report `unchanged`, and `Ahead` writes no output. It pins no `Weather:` line.

## Auto Run Result

Status: done
Blocking condition: none

Implementation pass, 2026-12-06 (the planning result is in `## Design Notes`, "Lead rulings").

**Summary.** `OcuRush Weather` (pool 2) now has a second kind of request. `Engine.Weather` gets `Ahead`, `Prefetch`, `Needs`, `Choose`, `Covers`, `Slice` and `Series`. A forecast row (`WeatherCall.Kind`, `Series`) is armed at a new game, at an activation with a game, and at most once per game day after a day is played, only in live mode and only when no kept series covers the next day. The item fetches under `^OcuRush.Lock("forecast")` (no wait), keeps the series under the world lock, and a busy request goes back unsent. `Take` in live mode reads the newest kept series that covers the day, else the day's sample with `fallback` (`no-series` or the newest failed fetch's code). The installer's two untrue reasons are U-55's texts. The AC 7 measurement sent one request.

**Files changed.** `src/OcuRush/Engine/Weather.cls` (the members above, `Parse` cap, `Make`, `Warehouse`, `Check`), `Store/WeatherCall.cls` (`Kind`, `Series`, index, `Ahead`, `Unclaim`, `Keep`, `Forecasts`), `Production/WeatherRequest.cls`, `DecisionAdapter.cls`, `WeatherOperation.cls` (the kind), `Install/ProductionItems.cls` (pool 2), `Engine/Advance.cls`, `Engine/Reset.cls`, `Install/Installer.cls` (the `Ahead` calls), `Engine/PlayThrough.cls` (not in the Code Map: the recorded override now lasts through the final new game, or that game would arm a fetch in a stored live mode), and tests: `WeatherRule` +4, new `WeatherAhead` (7), `Installer` +1 with new `WeatherListDouble` and `WeatherThrowDouble`, `Weather` (three live tests and `AssertFallback` moved out), `SupplierSceneCase` (`Play`), `Production`, `PlayThroughRun`. 504 declared and run.

**Review.** 32 findings: patches applied 4 (one medium, three low), deferred 2 (frontmatter `deferred:`), every other finding rejected with its reason in the triage log.

**Deviations.** `Play` calls `Test.Weather.Keys` by name. Day 2 of `TestANewGameKeepsTheForecastAndTheAdvanceReadsIt` asserts no `Take`-source log row, because the refresh fetch of day 2 fails (the stub has exited) and logs `forecast-failed` during that advance. Two tests insert their earlier-run rows with SQL to avoid the adapter claiming them. `WeatherAhead` reads `Advance.Now` by name through a parameter (`Test.Clock`).

**Follow-up review recommended:** false (no high patched; one medium patched).

**Verification.** See `## Verification`, "Results": all 504 tests pass in the batches, hermeticity, content gate (`PASS fixture-3day`, `PASS content`), `PASS shell`, 19 mutations red, AC 7 measured. `content/fixture-3day/playthrough.json` was restored byte for byte. No `ocr-3-3c-*` stack remains.

**Residual risks.** A forecast row whose job dies after the claim blocks refreshes for that run (a reset clears it). `TestAStalledForecastDoesNotHoldTheAdvance` asserts that the fetch is still pending when the advance answers, so a host slower than about 2.5 s on that advance would fail it.
