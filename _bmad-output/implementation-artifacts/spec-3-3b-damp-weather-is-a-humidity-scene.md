---
title: 'Story 3.3b: Damp weather is a humidity scene'
type: 'feature'
created: '2026-12-06'
status: 'done'
baseline_revision: '3a19db458f0153a9aec6307e00c0b4da42f14dc2'
baseline_commit: '3a19db458f0153a9aec6307e00c0b4da42f14dc2'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
warnings: [oversized]
deferred:
  - summary: >-
      A season that lists rules.humidity but no humidity scene makes every damp advance fail with "matches no scene"; the loader checks only the opposite direction.
    evidence: |-
      Advance.Events refuses a candidate with no scene; Content.Loader faults a humidity scene with no rule but not a rule with no scene. The fix needs a new loader fault text (public text beyond the ruled ones). The fixture lists the scene, so nothing is reachable today.
    location: >-
      src/OcuRush/Content/Loader.cls CheckSeason; src/OcuRush/Engine/Advance.cls Events
    severity: medium
  - summary: >-
      When maxScenesPerDay drops the humidity candidate, the reading has no scene while the humidity KPI may still raise an issue on it at a later raise (unverified).
    evidence: |-
      Humidity ranks last among candidates, so the cap drops it first. Whether a later phase 2 raises the dropped day's issue (the KPI is asked only for the kinds of the day's kept scenes) was not measured. Settle by a damp day with a cap of 1 and a second damp day.
    location: >-
      src/OcuRush/Engine/Advance.cls Events, Raise
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** Each advance writes the day's `HumidityReading`, but nothing turns a damp reading into a scene. Task 3 is half built: there is no humidity KPI, no slot, no verb and no scene, and a dry day says nothing. Two ledger items also land here. DW-123: `CustomCubes`' test readings could be raised once a humidity KPI exists. DW-135 (U-57's condition): every live new game fetches the forecast again.

**Approach:** The season's new damp-air rule (`rules.humidity`: threshold 88 on the fixture, and the parts that damp air spoils) builds the condition of a new issue-raising KPI, `OcuRushHumidity`, over `OcuRushHumidityCube`. The KPI raises the issue on the reading itself in phase 2. A pure detector turns a damp reading into a `humidity` event. The event names the reading and the lot at stake: the good lot of the rule's parts with the most units. The scene shows the reading's fetch time, source and mode through slots, and says so when a recorded sample stood in. Two new verbs act on that lot. On a dry day, `GET /state` carries a plain line. A new game copies the newest kept forecast that is under an hour old into the new run, so it makes no request.

## Boundaries & Constraints

**Always:**
- AD-2 and AD-16: the humidity event is the day's `HumidityReading` row, and its uid is the scene id (`OCR-<run>-D<day>-humidity-1`). The engine inserts no `RushEvent` row for it. The KPI raises the issue, never the engine. The day step picks the scene with `Scenes.Choose`.
- AD-4: the threshold and the damp-sensitive parts are game rules in `season.json`. No class holds them.
- AD-8: every figure fills a slot with a source. The humidity scene's `real` block carries the weather mode and fetch time.
- AD-1: product reads go through `Dataset`, and verb writes go through the existing (e) methods. There is no new letter and no new gateway member.
- AD-13: no engine-role grant changes, and `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` stays unchanged. Ledger and lot writes run in the scene process, as 3.1c's do.
- AD-5: a new forecast series of the new run is made only by a deliberate copy. A fetch of an earlier run is still refused under the world lock.
- AD-19: no new clock read, and `Test.Clock` is unchanged. Gating tests and the play-through run in recorded mode.
- Extend, don't copy (Design Notes, "Extend"). Every stored-data change, grant, text and contract change below is built as written and marked for the lead's ruling. Assertion messages carry only codes, uids and counts.

**Never:**
- A `RushEvent` row for a humidity event, a new event kind, or a change to `ResetRegistry`, the custom objects or `Product/Security.cls`'s `ENGINEGRANTS`.
- A request to `api.weather.gov` from any test, shell test, content gate or probe. A live test uses `Test.WeatherStub` only.
- A change to an AD-17 target, the 3 s bound, the one-hour reuse window, or the fixture threshold 88.
- Consequences on later days (3.4), the board or the result (3.4b).
- A printed credential, engine-log row, capture, failed assertion text or product error text.

## I/O & Edge-Case Matrix

`fixture-3day`, recorded mode, threshold 88, parts `PART001` (Candy Canes) and `PART002` (Peppermint Bark). Day 1's reading peaks at 93 and days 2 and 3 at 82. *Run* is the current run.

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Damp day | Day 1 over HTTP | One issue, KPI `OcuRushHumidity`, `impactedObjectId` `OCR-<run>-D1-humidity-1`. `GET /state` lists a `humidity` scene with that id beside the expiry scene; it is `ready` within the 4 s gate. `text` is filled with `peak` `93%`, `threshold` `88%`, `forecast` "a recorded forecast", `fetchedAt` "December 6, 2026 at 10:57 UTC", `source` `api.weather.gov`, and the lead lot's `item`, `lot`, `units`, `value`. `real.weather` is `{mode: "recorded", fetchedAt: "2026-12-06T10:57:29Z", source, peakAt, fallback: null}`. `state.weather.damp` is true and `text` is null | none |
| Dry day | Days 2 and 3 | No humidity issue for `D2`/`D3`, and no humidity scene. `state.weather` is `{date, peakHumidity: 82, threshold: 88, damp: false, mode, source, fetchedAt, peakAt, fallback: null, text}`. `text` is "No damp-air issue today: a recorded forecast peaks at 82% humidity, under the 88% line this season treats as damp." | none |
| At the line | A reading of exactly 88 | Damp: event, issue, scene. 87: none (`HumidityRule`) | none |
| Verb `dry-lot` | Day 1, option `damp-air-dry` (fee 2) | `applied`. One ledger line `fees` of minus 2% of the lot's worth at cost, with units null. No product row moves | none |
| Verb `sell-damp-lot` | Day 1, option `damp-air-sell` (share 50, price 70) | `applied`. `stock` (minus half the units, at cost) and `sales` (70% of their cost). The lead lot's quantity drops by half. Compared with the state just before the choice, only `ProductInventory` and `RushLedger` differ (`ExpiryScene`'s check) | none |
| Wait | Option `damp-air-wait` | `applied`, with no ledger line and no product write | none |
| Sample stands in | Live mode, no kept series (or a failed fetch) | Reading `mode` `recorded` with `payload.fallback`. `forecast` reads "a recorded forecast standing in for the live one", and `real.weather.fallback` is the code | none |
| Live series | Live, a kept stub series covering the day | `forecast` reads "the live forecast". `fetchedAt` and `source` are the series' | none |
| No good lot | Damp reading, and no good lot of the rule's parts | The event has no `lot`, so the compose fails and the scene fails by the final-state rules (U-44 message) | Logged; the day goes on |
| Bad rule | `threshold` outside 77..100, `items` empty, or a humidity scene with no `rules.humidity` | The loader refuses it with a file and JSON path | Refused |
| Reuse (DW-135) | Live, stub `ok` Body48. `POST /game`, its series kept, then `POST /game` again within 60 min, same URL and point | The new run gets one `forecast` row, day 0, `kept`, holding the first series verbatim (same `fetchedAt`). No second request (the stub has exited), and no `forecast-failed` row. Day 1 reads `live` from it | none |
| No reuse | The kept series is 60 min old or more, its `source`/`coordinates` differ from the stored URL/point, it has fewer than 24 hours, or the mode is `recorded` | Nothing is copied. A live new game arms its own fetch, as in 3.3c | none |
| Earlier run | A fetch of the old run still running when the new game copies | Its keep is refused (`stale-run`), as in 3.3c; the copy is the new run's own row | Refused under the lock |
| Test readings (DW-123) | `CustomCubes` rows | Their peaks are 64 and 76, below the lowest threshold a season may set (77), so no KPI can raise them | none |

</intent-contract>

## Code Map

Paths under `src/OcuRush/`. Line numbers are at HEAD `cdc8a7ae898eb85bc61706a49232131b6630f993`.

- `Engine/Advance.cls`:
  - l.116-120: the candidate pushes. Add `Humidity.Detect(tWeather, tSeason.rules.humidity, tStock, tPlan.date)` after the supplier push (`tWeather` comes from l.111-114).
  - `Events` l.141-177 builds the uid `OCR-<run>-D<d>-humidity-1` (l.168), which equals `Weather.Uid`. It needs no change.
  - `Commit` l.189-226: at l.207, skip `InsertEvent` for kind `humidity` (the reading is the event row). At l.208-211, also set the new `Store.Scene.Facts` = `tEvent.facts.%ToJSON()` for every event.
  - `Raise` l.245-317 maps a kind to its KPI through `KpiDefinitions.ForKind` (l.282) and finds the issue by `impactedObjectId` (l.300). It needs no change.
- `Store/Scene.cls`: add `Property Facts As %String(MAXLEN = 32000);` after `View` (l.44). The compiler writes `Storage`. Update the doc.
- **New** `Engine/Humidity.cls`, pure except where noted:
  - `Detect(reading, rule, stock, date)`, modeled on `Engine/Expiry.cls` `Detect` and using `Lots.Good`.
  - `Phrase(mode, fallback)`, with parameters `LIVETEXT`, `RECORDEDTEXT`, `STANDINTEXT`.
  - `Figures(reading, threshold, readingPath, Output by)`: `peak`, `threshold`, `forecast`, `fetchedAt`, `source`.
  - `Weather(reading)`, giving `{mode, fetchedAt, source, peakAt, fallback}`.
  - `Condition(threshold)`, the KPI condition, with `CONDITIONMAX` 512.
  - `DRYTEXT` parameter, and `Day(reading, rule, .weather)` for the state. With no `rules.humidity`, `threshold` is `null`, `damp` false and `text` `null`.
- `Engine/Composer.cls`:
  - `Figures` l.69-98: add a `humidity` branch to `HumidityFigures`.
  - Extract l.110-134's product, lot and cost reads and the `item`, `lot`, `units`, `expiresOn`, `value` figures (l.134-137, l.144-145) of `ExpiryFigures` (l.107) into a private `LotFigures(item, lot, context, Output by)`. `ExpiryFigures` keeps its event read, `daysLeft` and the `next*` figures. Its output must stay byte-identical (`ExpiryScene` pins it).
  - New `HumidityFigures(scene, context, .by)`: facts from `scene.Facts`, the reading through `Dataset.GetRecord("humidityreadings", scene.SceneId, …)`, `Humidity.Figures`, `LotFigures`. `Compose` passes `{weather: Humidity.Weather(reading)}` in `Fill`'s `head` for a humidity scene, so the stored view carries `weather`.
  - Add `FormatTime(iso)` ("December 6, 2026 at 10:57 UTC") and `FormatPercent(n)` ("93%"). Make `Filled` l.268 callable from `State` (public, behavior unchanged). Update the class doc l.11-13.
- `Engine/Choice.cls`:
  - `Facts` l.386-403: add a `humidity` branch. The error text names the three kinds.
  - Extract `ExpiryFacts` l.414-419 (after the `rushevents` read) into a private `LotFacts(lot, item, context, sceneId, .facts)`.
  - New `HumidityFacts`: read `Store.Scene.Facts` by `SceneId`, then call `LotFacts`.
  - Update the docs at l.293-294 and l.382-385.
- `Engine/EffectVerb.cls` `Payload` l.101-111: for lot facts, add `share` only when the effect has one and `fee` when it has one. Existing payloads stay byte-identical. Update the class doc l.8-11.
- **New** `Engine/Effect/DryLot.cls` (verb `dry-lot`, param `fee`): `Lines` writes one `fees` line of `-Dollars(facts.quantity, facts, effect.fee)` with units "", and none when the amount is 0. It takes no units and makes no `Writes`.
- **New** `Engine/Effect/SellDampLot.cls` (verb `sell-damp-lot`): `Extends OcuRush.Engine.Effect.SellLot` with only its `VERB`, as `DonateLot` extends `WriteOffLot`.
- `Content/Vocabulary.cls` XData l.53-81:
  - `slots.humidity`: `["peak","threshold","forecast","fetchedAt","source","item","lot","units","value","expiresOn"]`;
  - verbs `"dry-lot": {"kinds":["humidity"],"params":{"fee":"percent"}}` and `"sell-damp-lot": {"kinds":["humidity"],"params":{"share":"percent","price":"percent"}}`.
- **New** `Content/Humidity.cls`, modeled on `Content/Slip.cls`: `threshold As %Integer(MINVAL = 77, MAXVAL = 100) [ Required ]`, and `items As list Of %String(MAXLEN = 32) [ Required ]`. `Content/Rules.cls` gets `Property humidity As OcuRush.Content.Humidity;`.
- `Content/Loader.cls`: near l.625-628 (the `lateTrucks` needs `slip` check), refuse an empty `$.rules.humidity.items`. In the scene checks (around `CheckScene` l.768), refuse a `humidity` scene when `$.rules.humidity` is absent.
- `Install/KpiDefinitions.cls`:
  - Add a `humidity` entry: `OcuRushHumidity`, `baseObject` `HumidityReading`, cube `OcuRushHumidityCube`, `%COUNT`, `raw`, `watchingThreshold` 0, `warningThreshold` 1, `analysisService` `OcuRush Scene`, and `kpiConditions` `[]` in the XData.
  - `ForKind(kind, rules = "")` l.98: when `rules` is given and the entry's kind is `humidity`, it sets `kpiConditions` to `[Humidity.Condition(rules.humidity.threshold)]`, and it is an error when `rules.humidity` is absent.
  - Update the doc l.1-14.
- `Install/Installer.cls` `EnsureKpis` l.461-491: call `ForKind(tKind, season.rules)`. `EnsureKpiListingAccess` (l.480) then grants the humidity cube's listing on its own.
- `Engine/State.cls`:
  - `Read` l.52: add top-level `weather`, built by `Humidity.Day` from the day's reading (`Dataset.GetRecord`, context `{run}`; a 404 or day 0 gives `null`).
  - `Scene` l.157: `real.weather` = the view's `weather`, or `null`.
  - Update the class doc l.1-17.
- `Engine/PlayThrough.cls` `PlayScene` l.270-276: read `Facts` with `ContentId` from the `OcuRush_Store.Scene` row instead of `GET rushevents/<id>`, for every kind. It is the same JSON `Commit` wrote to both.
- DW-135:
  - `Engine/Reset.cls`: `Execute` l.107 calls `Finish(newGame)`. In `Finish` l.325-346 (under the world lock), before `ClearStore()` (l.333), call `Weather.Reusable()` when `newGame` is set. After it, call `WeatherCall.Carry(Run(), series)` when a series came back.
  - `Engine/Weather.cls`:
    - add `REUSESECONDS` 3600;
    - add `Reusable()`, which returns the newest `kept` forecast series in the store, or "", in live mode only;
    - add the pure `Fresh(series, now, url, point)`: `hours` at least 24, `source` = `url`, `coordinates` = `point`, and age = `now` minus `fetchedAt` from 0 to under `REUSESECONDS`;
    - add the pure `Seconds(iso)` (`$ZDateTimeH(…, 3)`, as `Test.Weather.UtcOf` does);
    - `now` is `Store.CallLog.Stamp()`.
  - `Store/WeatherCall.cls`:
    - add `Carry(run, series)`, which inserts `Run`, `Day` 0, `Kind` `forecast`, `Mode` `live`, `Sent` 1, `Outcome` `kept` and `Series`, unless the run already has a day-0 `forecast` row;
    - add `Newest()`: the newest `kept` forecast row of any run (`ORDER BY ID DESC`).
- Content: `content/fixture-3day/season.json` (`rules.humidity`, scene order). New `content/fixture-3day/scenes/humidity-damp-air.json` (Design Notes 5). `playthrough.json` gets rerun and its real change kept.
- Docs and contract:
  - `docs/api.md` "The state" l.78-83 (add `weather`) and "The `real` block" l.110 (add `weather`);
  - `tests/contract/state-shape.json` (top-level `weather`, nullable object; `real.weather`, nullable);
  - `docs/handoff/platform-facts.md`: Design Notes, "Measured".
- Tests: read-only helpers.
  - `Test/SupplierSceneCase.cls`: `ChooseDay` l.73 picks option 0 for any kind but `supplier` and `expiry`; add a 5th argument, `humidityOption = 0`. Also `Signature`, `AssertDayZero`, `SourceText`, `Lead`, `Play`, `Keys`.
  - `Test/ExpiryScene.cls` is the pattern: each verb in its own game, plus `Snapshot.Differences`.
  - `Test/WeatherAhead.cls`: `StartLive` l.57, `ForecastCount` l.65, `WaitRows` l.81-92, `AssertKept` l.97; `TestASeriesOfAnEarlierRunIsNeverUsed` (b) l.328-344, which stays valid because its second game changes the URL.
  - `Test/WeatherStub.cls` serves one request, then exits.
  - `Test/Weather.cls`: `UtcOf` l.21-27.

## Tasks & Acceptance

**Execution** (in order):
1. Measure first on `ocr-3-3b-dev` and record the results under Design Notes "Measured". Each item is an inference until measured.
   - (a) The fixture's lead lot on day 1 (uid, part, units) under the rule. Record that days 1 to 3 each still hold a good lot of `PART001`/`PART002`.
   - (b) The day-1 phase 2 raises exactly one `OcuRushHumidity` issue on the reading, and the scene process composes it.
   - (c) Day 1 advance-to-ready with two scenes stays within the 4 s gate limit.
   - If (a) finds no good lot, stop `blocked` with the figures.
2. `Content/Humidity.cls`, `Content/Rules.cls`, `Content/Vocabulary.cls`, `Content/Loader.cls` (AC 5).
3. `Engine/Humidity.cls`; `Store/Scene.cls` `Facts`; `Engine/Advance.cls` (AC 1, 2).
4. `Install/KpiDefinitions.cls`, `Install/Installer.cls` `EnsureKpis` (AC 1, 5).
5. `Engine/Composer.cls` (`LotFigures`, `HumidityFigures`, formats); `Engine/State.cls` (`weather`, `real.weather`); `docs/api.md`; `tests/contract/state-shape.json` (AC 1, 2, 4).
6. `Engine/Choice.cls` (`LotFacts`, `HumidityFacts`); `Engine/EffectVerb.cls` `Payload`; `Effect/DryLot.cls`, `Effect/SellDampLot.cls`; `Engine/PlayThrough.cls` (AC 3).
7. DW-135: `Store/WeatherCall.cls`, `Engine/Weather.cls`, `Engine/Reset.cls` (AC 7).
8. Content: `season.json`, `scenes/humidity-damp-air.json` (AC 1-3, 8).
9. Shared-surface pins. Search `src/OcuRush/Test` and `tests/` first, for day-1 scene or event counts, `rushevents`, `humidity`, `KpiRoleState`, `privileges`, `ForKind`, `Finish`, `ChooseDay` and `NewGame`.
   - `Test/Issues.cls` `TestTheSecondKindNeedsItsOwnDefinition` l.395-446: every vocabulary kind now has a definition. Pin the missing-definition error with an in-memory season whose scene's kind is `unraised` (the loader would refuse that kind).
   - `Test/ChoiceRule.cls` l.99-112: the no-facts error now holds for `unraised` only, and names three kinds.
   - `Test/CustomCubes.cls` l.63-64 and l.164-168 (DW-123): peaks 64 and 76, max 76, levels 64 and 76. Add an assertion that both are below `Content.Humidity`'s `threshold` `MINVAL`, read from the dictionary.
   - `Test/ServiceUser.cls` l.78-91: the KPI role's privileges are the event and humidity listing `SELECT`s, compared as a sorted list.
   - `Test/Boundary.cls` l.717: scan `OcuRush.Engine.Humidity`, `Effect.DryLot` and `Effect.SellDampLot` too.
   - Every test that asserts day 1 has one scene or event. Day 1 now has two: expiry, then humidity, by vocabulary kind order.
10. New and changed tests (Verification, "Tests"); then the hermeticity check, the gates and the mutations.

**Acceptance Criteria:**
- AC 1 (Story AC; AD-2, AD-8, AD-14; Rule 3; the Integration AC). Given `fixture-3day` in recorded mode, when day 1 is advanced over HTTP, then `OcuRushHumidity` raises exactly one issue on `OCR-<run>-D1-humidity-1` in phase 2. `GET /state` then shows that humidity scene `ready`, with text that states the reading's fetch time, source and mode through slots. Its figures equal an independent read of the reading and the lot, and `real.weather` and `real.kpi` (`OcuRushHumidity`) are filled. (`HumidityScene:TestADampDayRaisesTheHumidityScene`)
- AC 2 (Story AC). Given days 2 and 3 (peak 82 under 88), when each is advanced over HTTP, then no humidity issue and no humidity scene exist, and `state.weather.text` is the filled dry line. A reading at the threshold is damp and one below it is not. (`HumidityScene:TestADryDaySaysSoPlainly`, `HumidityRule:TestTheLineIsReachedAtTheThreshold`)
- AC 3 (Story AC; Rule 3). Given the day-1 humidity scene, when `damp-air-dry` or `damp-air-sell` is chosen over HTTP (each in its own game), then the decision reads `applied`, its ledger lines are as the Matrix says, and `Snapshot.Differences` shows only registry tables moving (`RushLedger`; and `ProductInventory` for the sale). `damp-air-wait` writes nothing. (`HumidityScene:TestEachHumidityVerbWritesItsLedgerLines`, `EffectRule`)
- AC 4 (Story AC: mode stated truthfully). Given a reading from the live series, the recorded sample in recorded mode, or the sample standing in for a failed or missing live forecast, when the scene is composed, then `forecast` is the matching phrase and `real.weather` carries the reading's own mode, fetch time, source and fallback. A recorded sample is never called live. (`HumidityScene:TestTheSceneSaysWhichForecastItUsed`, `HumidityRule:TestEachForecastHasItsPhrase`)
- AC 5 (AD-4, AD-6). Given a season, when it is loaded and activated, then the KPI condition is built from `rules.humidity.threshold`, and the listing access of `OcuRushHumidityCube` is granted. A changed threshold updates the definition. The loader refuses a threshold outside 77..100, empty `items`, and a humidity scene with no rule. (`HumidityRule:TestTheConditionNamesEveryPeakFromTheThreshold`, `ContentLoader` +2, `Issues` rewritten)
- AC 6 (DW-123). Given `CustomCubes`' test readings, when any season's humidity KPI raises issues, then none is raised for them. (`CustomCubes`, changed)
- AC 7 (DW-135, U-57). Given live mode and a kept forecast under 60 minutes old with the stored URL and point, when a new game starts, then the new run gets that series as its own kept row, and no request is sent. Two new games inside the window make one request in all. Otherwise a fetch is armed as in 3.3c, and an earlier run's fetch is still refused. (`WeatherAhead:TestTwoNewGamesInsideTheHourMakeOneRequest`, `TestAnOldForecastIsNotReused`, `WeatherRule:TestAKeptForecastIsReusedOnlyWithinTheHour`)
- AC 8 (gates). Given fresh `ocr-3-3b-*` stacks, when the unit gate, the shell suite and `ci/content-gate.sh <stack> fixture-3day` run, then all pass with the declared count run. The play-through takes all three humidity options, and its real change to `playthrough.json` is kept.

### Review Findings

Code review 2026-12-07 (layers: blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor; none failed). 29 findings normalized, 12 entries kept after grouping (0 high, 6 medium, 6 low), 14 findings rejected (13 lines below). Each kept entry: severity / fix-risk / footprint / spec-status.

- [x] [Review][Patch] DW-136 (ruling U-59): a damp-air rule with no humidity scene made every damp advance fail; the loader now refuses it with exactly "A damp-air rule in $.rules.humidity needs at least one humidity scene." [src/OcuRush/Content/Loader.cls `CheckDampScenes`; test `ContentLoader:TestADampAirRuleNeedsAHumidityScene`] — med / low / in-story / clear (edge-case-hunter + ledger)
- [x] [Review][Patch] The handoff doc held none of this story's measured facts, though the Code Map lists it [docs/handoff/platform-facts.md, new section "Damp air (measured, Story 3.3b)"] — med / low / in-story / clear (blind-hunter + acceptance-auditor)
- [x] [Review][Patch] `WeatherAhead:TestAnOldForecastIsNotReused` could pass by luck: its old row was made unsent (`Ahead` + `Keep`), so the entry poller could claim it and overwrite its outcome before the new game read it [src/OcuRush/Test/WeatherAhead.cls `TestAnOldForecastIsNotReused`, `PutKept`] — med / low / in-story / clear (verification-gap)
- [x] [Review][Patch] `HumidityCap` left the `OcuRush Scene` and `OcuRush Choice` pools sized for its edited cap (`ApiCase`'s teardown re-applied the items before `GameCase` restored the season record); `Production:TestADriftedItemIsReconciled` went red when run after it (reproduced) [src/OcuRush/Test/HumidityCap.cls `OnAfterOneTest`] — med / low / in-story / clear (verification-gap)
- [x] [Review][Patch] `HumidityCap`'s "a dropped damp reading has no issue" assertions depended on timing: the product's master task raises every issue-raising KPI's issues each minute (handoff, Story 2.7), and the first test went red on the dev stack. The issue assertions before a humidity raise are removed; the test (renamed `TestACapDropsTheDampDaysScene`) now pins from the call log that the day's phase 2 asks the expiry KPI only [src/OcuRush/Test/HumidityCap.cls] — med / low / in-story / clear (lead, measured)
- [x] [Review][Patch] Contract docs: the example said "once its scene is ready" beside a damp day of two scenes; `weather.text` is also null when the season has no rule; `real.weather` is null until a humidity scene's view is composed; the shape's `weather` description missed the reset [docs/api.md; tests/contract/state-shape.json] — low / low / in-story / clear (blind-hunter + acceptance-auditor)
- [x] [Review][Patch] `Advance.Commit`'s doc still said one event row per event and did not name `Facts` [src/OcuRush/Engine/Advance.cls `Commit` doc] — low / low / in-story / clear (blind-hunter)
- [x] [Review][Patch] `HumidityRule:TestTheDryDayLineIsFilled` checked a `%Status` with `AssertEquals(…, 1)` [src/OcuRush/Test/HumidityRule.cls:192] — low / low / in-story / clear (blind-hunter)
- [x] [Review][Patch] `Advance:TestAnIssueNotAtWorkflowAfterTenSecondsFailsItsScene` lost the settle rows' kind, run and day checks when day 1 gained a second scene [src/OcuRush/Test/Advance.cls:347-351] — low / low / in-story / clear (edge-case-hunter)
- [x] [Review][Patch] `SubjectsOf` and `LastSubjects` raised `<SUBSCRIPT>` on an empty subject instead of failing an assertion [src/OcuRush/Test/Advance.cls `SubjectsOf`; src/OcuRush/Test/Scene.cls `LastSubjects`] — low / low / in-story / clear (edge-case-hunter)
- [x] [Review][Patch] AC 8 had no executed mutation (Rule 19) — closed in-pass, see `## Verification`, "Code review" [spec] — low / low / in-story / clear (verification-gap)
- [x] [Review][Defer] Two figure-source rule texts of the humidity scene ("the season's damp-air line: the peak humidity at which a day is damp"; "which forecast the reading came from, by the reading's mode and fallback") are public text Design Notes 4 did not list (3.2b ruled its own) [src/OcuRush/Engine/Humidity.cls `Figures`] — escalated: DW-138, owner=burndown (veto window: public text beyond the ruled texts); kept as built — med / low / in-story / clear (acceptance-auditor)

Ledger entries owned by this story:
- DW-136: patched now as ruled (U-59); resolved by this story (`ContentLoader:TestADampAirRuleNeedsAHumidityScene`, mutation recorded).
- DW-137: `wontfix-theoretical`. The loader refuses any season whose day can produce more scene kinds than `maxScenesPerDay` (`CheckDays`, now pinned for humidity by `ContentLoader:TestAHumiditySceneCountsTowardTheDailyLimit`), and each detector proposes at most one candidate per kind, so the cap never drops the humidity event of an accepted season; `HumidityCap` reaches it only by writing the season record past the loader. When forced, a reset removes the orphan issue (an impacted object that starts `OCR-`; measured: `Unclean()` empty after the DW-137 test's reset, and the starting fingerprint counts every issue), so the next game's start check holds, and no scene or day-gate count reads issues. Would become real if a story relaxes the loader's daily limit or lets a detector propose two candidates of one kind a day. `HumidityCap` keeps pinning what the engine does with such a record.
- DW-123: resolved in the final tree: `CustomCubes`' readings peak at 64 and 76, below the floor 77 read from `Content.Humidity`'s dictionary (`CustomCubes:TestCubesReadTheirRows`; mutation recorded).
- DW-135: resolved in the final tree (`WeatherAhead:TestTwoNewGamesInsideTheHourMakeOneRequest`, `TestAnOldForecastIsNotReused` (made deterministic here), `TestOnlyALiveNewGameCopiesTheForecast`; `WeatherRule:TestAKeptForecastIsReusedOnlyWithinTheHour`; mutations recorded).

Rejected:
- `false`: acceptance-auditor, "a test REVOKEs the KPI role's privilege outside the gateway (AD-1, HIGH)". AD-1's Rule covers calls into `SC.*`, `Ens*` and `Security.*` and, as `Boundary` enforces it, SQL on `SC_`/`Ens` tables; this statement is SQL on our own BI listing table and our own role, so it is outside the Rule. The alternative, a test-support gateway member, is barred by this spec ("no new gateway member"), and `Issues`' teardown grants the privilege again.
- `false`: blind-hunter, "`Humidity.Day` fails `GET /state` on a malformed `fetchedAt`". Every reading's `fetchedAt` is a loader-checked sample time (`CheckSample`, `YYYY-MM-DDTHH:MM:SSZ`) or a series time the engine writes in that format.
- `false`: edge-case-hunter, "`Humidity.Host` misreads a URL with userinfo or an IPv6 literal". Sources are only `api.weather.gov` addresses (the loader checks recorded samples; the installer sets the live URL from the forecast service).
- `false`: blind-hunter, "the scene and reading link is implicit". `Events` and `Weather.Uid` build the same uid by construction and a day has one humidity candidate (as the implement triage found).
- `low`: blind-hunter, "`Carry` and `Reusable` fail silently". No realistic trigger (an SQL or `%Save` failure on our own store), and a failure falls back to 3.3c's fetch; `wontfix-theoretical`, real if a stack run shows a second request inside the hour.
- `low`: verification-gap, "the failure-tolerant copy has no test". Same theoretical failure; a pin needs a new seam (a class parameter and a double); `wontfix-theoretical` on the same probe.
- `low`: blind-hunter, "`DryLot` ignores `left`". Spec-bound (Code Map: the fee is on `facts.quantity`); `by-design`.
- `low`: blind-hunter + edge-case-hunter, "the play-through no longer reads `rushevents`; empty `Facts` becomes `{}`". The Code Map orders the change and `Commit` writes `Facts` for every event (implement triage).
- `low`: blind-hunter, "`HumidityFacts` reports a missing scene row as 'names no lot'". A choice always has its scene row; theoretical.
- `low`: blind-hunter, "no test of `HumidityFacts`' error paths". The same theoretical path; the spec moved `ChoiceRule`'s case to the `unraised` kind.
- `low`: blind-hunter, "timing tests named 'WithinTwoSeconds' assert 4 s; `advanceToReady` over the 2 s target". The spec fixes the 4 s gate bound for tests; the target is DW-124's (6.2).
- `low`: edge-case-hunter, "`State.Weather` fails `GET /state` on a non-404 read error". Every other product read of `State.Read` fails the read the same way, and the page polls again (implement triage).
- `false`: verification-gap and blind-hunter, "a damp day whose humidity scene the cap dropped shows damp with no line". Unreachable for an accepted season (DW-137 above).

## Spec Change Log

## Review Triage Log

### 2026-12-06 — Review pass
- verdicts: 25 findings — high 0, medium 9, low 13, false 2, maybe-false 1 (grouped below; the intent auditor's descriptive report gave no finding)
- findings:
  - `[medium]` `[patch]` blind: a failed `Carry` aborts the new game (also edge-case 3 and verification-gap "other") — real: `Carry` throws inside `Finish`'s Try after `ClearStore`; patched by wrapping only `Carry` in its own Try/Catch that goes on (`Test.Reset`, `WeatherAhead` green).
  - `[medium]` `[patch]` verification-gap: `Reusable`'s live-only check and `Finish`'s `newGame` check unpinned, and the "Earlier run" copy half — patched with `WeatherAhead:TestOnlyALiveNewGameCopiesTheForecast` and the earlier-run half added to `TestTwoNewGamesInsideTheHourMakeOneRequest`; two mutations recorded.
  - `[medium]` `[patch]` verification-gap: `State.Weather` 404-to-null unpinned — patched in `State:TestTheStateOfAReadySceneMatchesTheContract` (reading deleted, state 200 with `weather` null).
  - `[medium]` `[patch]` verification-gap: dry-day per-day assertions cannot see the condition and nothing asserts the cube lists the readings — patched with the `%COUNT` 3 assertion in `HumidityScene:TestADryDaySaysSoPlainly`.
  - `[medium]` `[patch]` verification-gap (AC 5 activation, disposition filed `defer`; Rule 19 makes an AC with no pinning test a MED patch) and edge-case 9 — patched with `Issues:TestActivationKeepsTheHumidityKpiAtTheSeasonsLine` (changed threshold updates the definition; activation grants the listing); mutation lines added for the AC 5 loader checks and `EnsureKpis`.
  - `[medium]` `[defer]` edge-case 4: a rule with no humidity scene fails damp advances — real but the fix is a new loader fault text (public text beyond the ruled ones) and the fixture is unaffected; deferred to the spec's `deferred:` list.
  - `[maybe-false]` `[defer]` edge-case 5: a candidate dropped by the cap may leave a raised issue with no scene — not measured; deferred (unverified medium).
  - `[medium]` `[patch]` blind: class runs near or over the 140 s class gate (`SupplierOnTimeGame` 132-153 s) — handled at the unit gate: measured there and split by methods if over 140 s.
  - `[low]` `[reject]` blind 1 / edge-case 1, 2: `/state` fails whole on a failed reading read or a malformed `fetchedAt` — every other `State.Read` product read already fails the whole read the same way; `fetchedAt` is engine-written in one format; the fix adds a guard that hides a product error.
  - `[low]` `[reject]` blind: AD-17 2 s target loosened and tests keep the "WithinTwoSeconds" names — the spec fixes the 4 s gate bound for tests and the names pre-date this story (`ChoiceApplied`, `Scene`, `State`); the measured times are recorded.
  - `[false]` `[reject]` blind / edge-case 6: a damp day with no good lot fails its scene — the Matrix's "No good lot" row says exactly that (U-44 message, the day goes on).
  - `[low]` `[reject]` blind: scene id and reading uid linked by coincidence (edge-case 8 too) — `Weather.Uid` and `Events` build the same uid by the spec's Code Map and only one humidity candidate exists per day; a second candidate cannot occur.
  - `[low]` `[reject]` blind: options have no game consequence — consequences are Story 3.4 (spec Boundaries "Never").
  - `[low]` `[reject]` blind / edge-case 10: the play-through no longer reads `rushevents` — the Code Map orders the change (the store copy is the same JSON `Commit` wrote to both).
  - `[low]` `[reject]` edge-case 6: `Facts` for every kind may exceed 32000 characters — spec-ruled item 1(c) and Decided in-stage 3; the largest facts are far under it.
  - `[low]` `[reject]` edge-case 7: a fractional peak makes a scene without an issue — `peakHumidity` is a whole percent in the reading's schema; `Detect` and the KPI member set agree on integers.
  - `[low]` `[reject]` edge-case 9: `ForKind` without rules returns an empty condition — spec-ruled shape (XData holds `[]`, only `ForKind(kind, rules)` fills it); no caller without rules sends the definition.
  - `[false]` `[reject]` edge-case 11: the loader does not refuse a threshold outside 77..100 — `Content.Humidity`'s MINVAL/MAXVAL do, and `ContentLoader:TestTheDampAirRuleIsChecked` pins 76 and 101 (its mutation is recorded).
  - Intent auditor: descriptive report, no divergence from the ruled intent; its observations (mode carried in the `forecast` phrase and `real.weather`; facts in `Store.Scene.Facts`; the KPI condition mirrors the detector's line) restate ruled design items 1(c), 4 and Decided in-stage 1-5. No row to act on.

## Design Notes

### For the lead's ruling (veto window; planned in full, built as written unless vetoed)

**1. Stored data and product definitions.**
- (a) Season field `rules.humidity` `{threshold, items}` (`Content.Humidity`). The threshold is an integer, 77 to 100. The floor is measured: the product refuses a KPI condition over 512 characters, and the member set from 77 to 100 is 506 characters. `items` are part ids, in the season's own words "the parts damp air spoils". The fixture gets `{"threshold": 88, "items": ["PART001", "PART002"]}`: Candy Canes and Peppermint Bark, the kit's `Candy` category.
- (b) The KPI definition `OcuRushHumidity`:
  - label "OcuRush damp-air readings";
  - description "Raises one issue per daily humidity reading of an OcuRush game that reaches the season's damp-air line." (103 characters; `Issues:TestEveryIssueKpiDescriptionFitsTheIssueField` pins it at 128 or fewer);
  - condition `{[PeakHumidity].&[88],[PeakHumidity].&[89],…,[PeakHumidity].&[100]}`, rebuilt at every `ActivateSeason` from the season's threshold. The XData holds `[]`, and only `ForKind(kind, rules)` fills it.
- (c) `OcuRush_Store.Scene.Facts`: the event's facts as JSON. It is written for every event and read for humidity (`Composer`, `Choice`) and by the play-through. A reset clears it with the store. There is no registry entry and no grant, since the schema is already granted. Alternative if vetoed: an extra `RushEvent` row per humidity event. That is rejected here, because AD-2 makes the reading the event, and the row would be a second event record.
- (d) State contract:
  - top-level `weather`: `null`, or `{date, peakHumidity, threshold, damp, mode, source, fetchedAt, peakAt, fallback, text}`, where `text` is the dry line and is `null` on a damp day;
  - `real.weather`: `{mode, fetchedAt, source, peakAt, fallback}` for a humidity scene and `null` otherwise;
  - `docs/api.md` and `tests/contract/state-shape.json` change together. Keys are only added.
- (e) Ledger: verbs `dry-lot` and `sell-damp-lot`. Their payloads are `{lot, item, fee}` and `{lot, item, share, price}`.
- (f) The engine log gains no new code.

**2. Grant (not the engine role).** At activation, the role `OcuRushKpiRead` gains `SELECT` on `OcuRush_BI_Late_HumidityCube.Listing`, through the existing `EnsureKpiListingAccess`. This is the same grant as the event cube's (platform-facts, Story 2.4). Without it, `kpiissues` answers 500. `OcuRushPlayer` and `OcuRushEngine` do not change.

**3. DW-135, the reuse.**
- `Reset.Finish` runs under the world lock it already holds, for a new game in live mode only. It reads the store's newest `kept` forecast before `ClearStore`. At that point the store holds only the ending run's rows.
- When `Fresh` holds, it copies the series verbatim into the new run as a `kept` day-0 `forecast` row after `ClearStore`.
- `NewGame`'s `Ahead(run, 0, 1)` then finds that day 1 is covered and arms nothing.
- The copy keeps the original `fetchedAt`, so the window never extends itself: at most one request per hour per install while the URL and point stay the same.
- AD-5's refusal stands: an old fetch still running fails `Stale`, and its `Keep` (`WHERE ID AND Run`) cannot touch the new row.
- *Interpretations the lead may reverse:*
  - (i) The age uses `Store.CallLog.Stamp()`, the provenance clock. Comparing a provenance stamp with the forecast's own provenance stamp is a provenance use, so `Test.Clock` is unchanged. The alternative is a new Allowed use, "forecast age".
  - (ii) AD-5's "nothing is kept across games" means nothing of a player's. A public forecast copied under the owner's U-57 condition is not a player's state.
  - (iii) Rapid new games while the first fetch is still pending each arm their own fetch, and the forecast lock spaces them out (3.3c). "About one an hour" holds once a series is kept.

**4. Public text** (US English, digit-free; every figure through a slot). Each item is for the lead's ruling.
- Scene `humidity-damp-air` (`on: {kind: humidity}`, art `damp-dock-door`, mood `tense`):
  - situation: "Damp air is on the way. This reading comes from {forecast}, fetched on {fetchedAt} from {source}: humidity peaks at {peak}, at or above the {threshold} line this season treats as damp."
  - stakes: "{units} units of {item} in lot {lot} are in stock, worth {value} at cost. Damp air makes soft goods sticky or stale."
  - recommendation: "Protect the {item} before the damp gets in."
  - options, in this order (wait first, so tests choosing option A keep their figures):
    - `damp-air-wait`: "Leave the lot where it is" / "Lot {lot} stays where it is, and nothing is spent today." / no effects;
    - `damp-air-dry`: "Run the dehumidifiers" / "The dehumidifiers run all day to keep lot {lot} dry. Running them costs a fee." / `dry-lot` fee 2;
    - `damp-air-sell`: "Sell half of the lot at a markdown" / "Half of lot {lot} is sold today at a lower price, before the damp gets to it. The rest stays in stock." / `sell-damp-lot` share 50, price 70.
- `forecast` phrases (`Humidity` parameters):
  - live: "the live forecast";
  - recorded mode: "a recorded forecast";
  - a sample standing in (live mode, `fallback` set): "a recorded forecast standing in for the live one".
- Figure texts:
  - `peak` and `threshold`: "93%";
  - `fetchedAt`: "December 6, 2026 at 10:57 UTC";
  - `source`: the URL's host (`api.weather.gov`). The figure's `value` and `real.weather.source` keep the full URL.
- Dry line (`Humidity` `DRYTEXT`, filled with the same figures): "No damp-air issue today: {forecast} peaks at {peak} humidity, under the {threshold} line this season treats as damp."
- Loader faults (content authors):
  - "Humidity scenes need a damp-air rule in $.rules.humidity."
  - "The damp-air rule needs at least one part in $.rules.humidity.items."
- KPI label and description: item 1(b).
- `docs/api.md` sentences for `weather` and `real.weather`. They say only what the keys hold.

**5. Truthfulness.**
- A recorded sample is always "a recorded forecast…" and shows its real fetch time (December 6). It is never presented as today's live forecast.
- "the live forecast" is used only for a reading taken from a kept series, with that series' own fetch time.
- The scene claims nothing the product does not do: "near the dock door" was dropped, since the data holds only the warehouse.

**6. Spine (Rule 20, the lead's).** Proposed additions to "Product defects" (measured, Story 3.3b plan):
- a KPI condition over 512 characters is refused;
- a member range (`&[a]:&[b]`) as a condition fails the raise;
- members a set names that the cube does not hold are ignored;
- several `kpiConditions` are ANDed.

No AD text changes; interpretations (i) and (ii) of item 3 are recorded here. `epics.md` has no DW-135 bullet under Story 3.3b yet (Rule 17 1b, the lead's).

No owner-only item. No number stated as a product target changes. No AC contradicts an AD's Rule, and no NFR is unmeasurable (Rule 5).

### Decided in-stage (each reversible inside this story)

1. *The lot at stake* is the good lot (`Lots.Good`) of the rule's parts with the most units, then the earliest expiry, then the lowest uid. This is LateTrucks' and Expiry's lead rule, and it is stable within a day: the expiry verbs touch only a crossing lot, and supplier verbs add lots but never lower one.
2. *The detector always proposes a damp reading's event, even with no good lot*, because the KPI raises the reading's issue anyway. A scene absorbs it and fails by the final-state rules, rather than leaving an issue no scene shows.
3. *`Facts` is written for every kind*, so `Commit` has no branch for it, and the play-through reads one place.
4. *Wait comes first among the options.* `ChooseDay` keeps option 0 for humidity by default, so existing day-1 tests write nothing new.
5. *Slots*: `peakAt` is not a slot, because a recorded peak time from another date would confuse a reader. It is in `real.weather` and `state.weather`.
6. *No split.* The estimate is about 520 source lines in 22 files and 750 test lines in 12 files, about 0.9 of 3.3 (1,400 lines, done in one pass). DW-135 is about 80 source and 150 test lines on 3.3c's path, so it is small and needs no sibling story.
7. *Planning probes:*
   - Throwaway `ocr-3-3b-plan` (`test` profile), started and removed by this stage. Nothing remains: no container, volume, network or image.
   - The dev slot was not called, and the forecast service was not contacted.
   - The tree was clean (HEAD `cdc8a7ae898eb85bc61706a49232131b6630f993`, `OCR-epic3`).

### Measured (plan stage, 2026-12-06, `ocr-3-3b-plan`, readings inserted as `OCRPROBE-*`, peaks 93, 82 and 88)

- A KPI over `OcuRushHumidityCube` with `baseObject` `HumidityReading` and the condition `{[PeakHumidity].&[88],…,[PeakHumidity].&[100]}` (13 members, most absent from the cube; 275 characters):
  - accepted;
  - `kpiissues` OK in 130 ms (8 ms warm);
  - one issue each for 93 and 88, none for 82;
  - KPI value 2.
- The same set for 83..100 (380 characters) also worked, and read back unchanged.
- A condition of 512 characters was accepted; 513, 535, 1,073 and 2,093 were refused at the definition.
- The ranges `&[88]:&[100]`, bare or in braces, were accepted as definitions, but the raise failed (an error status) and raised nothing.
- Two `kpiConditions` (`&[93]` and `&[88]`) raised nothing, so they are ANDed.

### Measured (implement stage, 2026-12-06, `ocr-3-3b-dev`; the content gate on `ocr-3-3b-cg`)

- Task 1 (a), the fixture's lead lot on day 1 under the rule (threshold 88, `PART001` and `PART002`): `OCR-<run>-D1-lot-2`, `PART002` (Peppermint Bark (8 oz)), 2,860 units, $17,160.00 at cost, expiring 2027-01-30. It is a lot the day's world step lands, so it exists before the event. The next largest is `OCR-<run>-D1-lot-1`, `PART001`, 2,156 units.
  - Good lots of the two parts on each game day, with the first option of every scene chosen: day 1, `PART001` 1 lot (2,156 units) and `PART002` 3 lots (5,099); day 2, 1 (2,096) and 3 (5,030); day 3, 2 (2,286) and 3 (4,999). Every day has a good lot, so nothing was blocked.
- Task 1 (b): the day-1 phase 2 raises exactly one `OcuRushHumidity` issue, on `OCR-<run>-D1-humidity-1` (`HumidityScene:TestADampDayRaisesTheHumidityScene` asserts one issue on the reading and one raised by the KPI in all), and the scene process composes it: the scene is `ready` with `real.kpi` `OcuRushHumidity`, value 1.
- Task 1 (c), advance to every scene ready on day 1 with two scenes, over HTTP, polled every 50 ms: 1.63 s, 1.65 s and 2.43 s. The content gate's play-through: `advanceToReady` max 2.461 s (limit 4), `clickToApplied` max 0.555 s (limit 1), `reset` max 0.764 s (limit 2). Day 1's second scene is ready about a second after the first (the product starts one analysis for each 1 s poll), so the 2 s target is met only when the poll lines up; the gate limit holds.
- The engine raises the KPIs of the kinds the day's scenes have, so on a dry day the humidity KPI is not asked at all. Only an explicit raise after the dry readings are in the cube shows what the condition does with them: `HumidityScene:TestADryDaySaysSoPlainly` makes that call after day 3, and the readings of 82 raise nothing.
- Class times on the dev stack (the gate's limit is 140 s a class): `SupplierOnTimeGame` 132 to 153 s (about 116 s before this story: day 1's humidity scene adds a choice and a confirmation to each game), `PlayThroughFault` 125 s, `ChoiceRepaired` 123 s, `SceneFinal` 102 to 134 s, `HumidityScene` 67 to 90 s, `WeatherAhead` 62 to 74 s.

### Governing ADs (Rule 6)
- AD-1: reads through `Dataset`; writes through `Product.World`; no letter.
- AD-2: the reading is the event; the KPI raises.
- AD-4: the threshold and parts are rules.
- AD-5: run-scoped copy and refusal; the store is cleared.
- AD-6: vocabulary, schema, one class per verb.
- AD-7: the play-through is rerun.
- AD-8: slots, sources, `real.weather`.
- AD-12: `ocr-3-3b-*` stacks only.
- AD-13: no engine grant.
- AD-14: task 3's KPI at the season's threshold.
- AD-15: no new item.
- AD-16: `Choose`, the cap, final states.
- AD-17: the gate limits.
- AD-19: no new clock read.
- Conventions: Custom objects (`HumidityReading` unchanged), Concurrency, Content files, Public text, Product defects.

### Integration (Rules 1-2)
- Integration AC: AC 1. The consumer is `GET /state` over real HTTP, whose humidity scene, `real.kpi` and `real.weather` come from the product's issue (raised by the new KPI) and the reading record.
- Consumes: 3.3/3.3c's `HumidityReading` and the kept series (`Weather.Call`'s reading, `WeatherCall.Forecasts`), `Lots.Good`, `Composer`, `Choice`, `EffectVerb`, `SellLot`, `Reset`, `KpiDefinitions`, `EnsureKpiListingAccess`.
- Consumed-by:
  - 3.4 (consequences after a humidity choice; `Store.Scene.Facts` names the lot);
  - 3.4b (the `fees`, `stock` and `sales` lines);
  - 4.1 (`state.weather`, `real.weather`);
  - 6.x (Rush Week's `rules.humidity` and humidity scenes);
  - 7.1/7.2 (the KPI and the weather provenance);
  - 8.2 (DW-135 caps the demo's requests).

### Extend, don't copy (Rule 2)
- `LotFigures` and `LotFacts` are extracted from `ExpiryFigures` and `ExpiryFacts` and shared, not copied.
- `SellDampLot` extends `SellLot`, and `DryLot` uses `EffectVerb.Dollars`/`Line`.
- `Humidity.Detect` uses `Lots.Good`.
- The KPI entry extends `KpiDefinitions` and `EnsureKpis`.
- `State` fills the dry line with the composer's `Filled`.
- DW-135 extends `Reset.Finish`, `WeatherCall` and `Weather` on 3.3c's path.

### Ledger (Rule 17)
- DW-123 (routed here): addressed by AC 6 (test peaks below the schema floor, pinned by the dictionary).
- DW-135 (routed here): addressed by AC 7.

### Lead rulings (U-58, veto window; decided 2026-12-06)

Accepted as planned: Design Notes "For the lead's ruling" items 1 to 6, built exactly as written.
- Item 1 (stored data): `rules.humidity` (threshold 77..100, `items`), the KPI `OcuRushHumidity` with its label and 103-character description and the member-set condition rebuilt at activation, `Store.Scene.Facts`, the state keys `weather` and `real.weather` (keys only added; `docs/api.md` and `tests/contract/state-shape.json` change together), and the two ledger verbs and payloads.
- Item 2 (grant): `OcuRushKpiRead` gains `SELECT` on `OcuRush_BI_Late_HumidityCube.Listing` through `EnsureKpiListingAccess`, nothing else. `OcuRushEngine` and `OcuRushPlayer` are unchanged; `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` stays green with its list unchanged (owner condition U-47).
- Item 3 (DW-135): interpretations (i), (ii) and (iii) are accepted. The age of a kept forecast is a real-time quantity, so the provenance stamp is the right clock (AD-19 keeps the game date on the game clock). The copy reduces requests and never adds one; the earlier-run refusal stands.
- Items 4 and 5 (public text): every text exactly as written in item 4. **The text is public and ruled: keep it word for word; any wording change the implementation needs goes back to the lead as `## Clarification Needed`.** No digit in text; every figure is a slot.
- Item 6 (spine): the lead added the four measured facts to the spine's "Product defects" row (lint 0 findings). `epics.md` now carries the DW-135 bullet under Story 3.3b.

**No network in tests:** no unit test, shell test, content-gate run or probe may reach the real forecast service; live-mode tests use `OcuRush.Test.WeatherStub` or the test doubles only. No real request is planned or allowed in this story.

**Print rule (every stage):** when a test or probe fails, send its output to a file under `/private/tmp/claude-501/s/409686680537/scratchpad/impl-3-3b/` (QA: `qa-3-3b/`; review: `cr-3-3b/`) and print only the failing test's name, the assertion's line number and codes.

## Verification

Run from `/Users/jbrandt/git/contests/contest-50/OcuRush`, and check `git rev-parse --show-toplevel` first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`. Never read or write `_bmad-output/unattended`, and never run `_bmad/scripts/unattended-inbox.sh`. Never `rm` a computed path (Rule 22): restore with `git checkout -- <file>` or `cp`. Pass all of this, the working directory and Rule 13's read-once rule to every subagent.
- Every command runs in the foreground with `timeout: 600000`, one class or batch per call, and each finishes under 150 s. Never use `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once.
- State-changing work runs only on `ocr-3-3b-*` stacks this run starts and removes, at most two at once, on 127.0.0.1. The dev slot `c50-rush-a` (`server` `ocurush-slot-a` on every MCP call) is for read-only probing. Touch no other instance.
- 🔒 Never print a credential value, an engine-log row's text, a capture's text, a failed assertion's text, a product error text, or any query result that could hold the service password. Print counts, booleans and codes, or text that `OcuRush.Product.Gateway.SecretIn` has cleared. When a test or probe fails, send its output to a file under `/private/tmp/claude-501/s/409686680537/scratchpad/<stage>-3-3b/` (for example `impl-3-3b/`), and print only names, line numbers and codes. Pass this paragraph to any subagent.
- No unit test, shell test, content gate or probe reaches `api.weather.gov`. Live tests use `Test.WeatherStub`, and `GameCase` keeps starting every test in recorded mode. This story plans no real request.
- Unit tests assert timing only against the gate's bounds (4 s advance-to-ready), never the targets. A test that steps days in-process calls `Reset.SyncCubes()` after each day. Any test that plays day 1 to its end must choose the humidity scene too.
- **Shared surfaces:**
  - the day-1 scene and event count (1 → 2, expiry then humidity);
  - `state` keys (`weather`, `real.weather`) and `tests/contract/state-shape.json`;
  - `Content.Vocabulary` (slots, verbs) and `ContentVocabulary`'s verb↔class test;
  - `KpiDefinitions.kpis` (three entries: `Issues`, `Reset.KpiNames`, `IsGameIssue`);
  - `OcuRushKpiRead`'s privileges (`ServiceUser`);
  - `Store.Scene` columns (`Unclean`);
  - `Choice.Facts`' error text (`ChoiceRule`);
  - `CustomCubes`' rows;
  - `Reset.Finish`/`NewGame` in live mode (`WeatherAhead`, `WeatherGuard`);
  - the play-through report (rows, options, hash);
  - `Boundary`'s scan list;
  - the declared count, 510 → 528.
- Every test added or changed passes on a fresh environment, in either order.

**Tests** (510 → 528 declared; +16):
- **New** `Test/HumidityRule.cls` (pure, +5):
  - `TestTheLineIsReachedAtTheThreshold`: `Detect` with 88 and 87, no rule, no reading;
  - `TestTheLotAtStakeIsTheLargestGoodLot`: ordering, parts filter, no good lot gives no `lot`;
  - `TestEachForecastHasItsPhrase`: three phrases, and a recorded reading is never "live";
  - `TestTheConditionNamesEveryPeakFromTheThreshold`: 88 gives 13 members; 77 fits in 512; 76 is an error; `ForKind("humidity", rules)` carries it; without `rules.humidity` it is an error;
  - `TestTheDryDayLineIsFilled`: the Matrix's exact text; `Day` gives `damp` false, `text` filled; at 93 `damp` true, `text` null.
- **New** `Test/HumidityScene.cls` (`Extends OcuRush.Test.SupplierSceneCase`, real HTTP, +4):
  - `TestADampDayRaisesTheHumidityScene` (AC 1);
  - `TestADryDaySaysSoPlainly` (AC 2; plays days 1 to 3, choosing every scene);
  - `TestEachHumidityVerbWritesItsLedgerLines` (AC 3; `dry-lot` and `sell-damp-lot` each in its own game, plus wait; `Snapshot.Differences`);
  - `TestTheSceneSaysWhichForecastItUsed` (AC 4; in-process compose for live mode with no URL, giving the standing-in phrase and `fallback` `no-url`, and for a kept Body48 stub series, giving "the live forecast", with each `real.weather`; stubs only).
- `Test/EffectRule.cls` +2: `TestDryLotChargesAFeeOnTheLotsWorth`, `TestSellDampLotIsSellLotUnderItsOwnVerb`.
- `Test/ContentLoader.cls` +2: `TestTheDampAirRuleIsChecked` (threshold 76 and 101, empty items), `TestAHumiditySceneNeedsTheRule`.
- `Test/WeatherRule.cls` +1: `TestAKeptForecastIsReusedOnlyWithinTheHour` (`Fresh` at 3599 s yes; at 3600 s no; at -1 s no; another source no; another point no; 23 hours no; `Seconds`).
- `Test/WeatherAhead.cls` +2:
  - `TestTwoNewGamesInsideTheHourMakeOneRequest` (AC 7; the Matrix's "Reuse" row, then day 1 over HTTP reads `live`);
  - `TestAnOldForecastIsNotReused`: a kept series whose `fetchedAt` is 61 minutes before `Stamp()`, put in with `WeatherCall.Ahead`/`Keep`, and the closed address. `POST /game` gives a new-run row that ends `failed` `not-reached`, which proves the fetch was armed.
- Changed, with no count change: `Issues` (rewritten second-kind test), `ChoiceRule`, `CustomCubes`, `ServiceUser`, day-1 count pins, `Boundary`, `SupplierSceneCase.ChooseDay`.

**Commands:**
- (loop) `bash ci/stack.sh up 3-3b dev`. Expected: `project=ocr-3-3b-dev` and `web=127.0.0.1:<port>`.
  - Copy each changed file in with `docker compose -f docker-compose.yml -p ocr-3-3b-dev cp <file> iris:/opt/ocurush/<path>`, then `Do $SYSTEM.OBJ.Load("<path>","ck")` in `iris session IRIS -U SC`. In a session, use `$System.Status.IsOK(sc)`, since `$$$` macros do not expand there.
  - After content or the KPI list changes: `Do ##class(OcuRush.Install.Installer).ActivateSeason("fixture-3day")`, then `Reset`.
  - After a host changes, restart the production.
- (once) Task 1 (a) to (c) on `ocr-3-3b-dev`, printing only uids, counts, booleans and ms.
- (loop) One class per call among `HumidityRule`, `HumidityScene`, `EffectRule`, `ContentLoader`, `ContentVocabulary`, `WeatherRule`, `WeatherAhead`, `Issues`, `ChoiceRule`, `CustomCubes`, `ServiceUser`, `Boundary`, `Clock`, `WebApps` and `State`: `OCR_UNIT_STACK=ocr-3-3b-dev OCR_UNIT_CLASSES='<class>' bash ci/unit-test.sh > <scratchpad file> 2>&1`. Print the exit code and the `unit:` counts line. On a failure, `grep -nE '^ {4,6}(OcuRush|Test).*failed'` for names only. Expected: no failed method; record each class's time.
- (once) Unit gate on a fresh `ocr-3-3b-f1`, one call per batch, printing the exit code and counts only. The batches:
  - `AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild WeatherRule HumidityRule`
  - `CustomCubes CustomObjects Gateway`
  - `Generator Installer Issues Kit ProductMemberMap`
  - `Production ResetRegistry SeasonActivation ServiceUser`
  - `Scene WebApps WorldLock WorldPlan WorldRule`
  - `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule EngineLog`
  - `ChoiceConfirmed`, `ChoiceRepaired`, `PlayThrough` and `PlayThroughFault`, each its own call;
  - each alone: `HumidityScene`, `WeatherAhead`, `WeatherGuard`, `Weather`, `Advance`, `Routes`, `NextLot`, `ExpiryScene`, `Reset`, `World`, `Choice`, `ChoiceApplied`, `SceneResponse`, `ChoiceAgain`, `ChoiceStale`, `PlayThroughRun`, `SceneFinal`, `AdvanceRepair`, `SupplierOnTime`, `SupplierOnTimeGame`, `Slip`, `SupplierScene`, `SupplierSceneGames`.

  Any class that no batch names runs alone. A batch or class past 140 s is split; a class is split by methods. Expected: every batch passes, with 528 declared and run.
- (once) Hermeticity on `ocr-3-3b-f1` before it is removed: each `HumidityScene` method and each new `WeatherAhead` method alone in reverse order, then `HumidityRule`, `CustomCubes` and `ServiceUser`. Expected: pass; `Unclean()` ""; mode `recorded`; no URL; no `forecast` row; no `OcuRushHumidity` issue left. Then `bash ci/stack.sh down ocr-3-3b-f1`.
- (once) Content gate on a fresh `ocr-3-3b-cg`:
  - `OCR_CONTENT_GATE_TIMEOUT=140 bash ci/content-gate.sh ocr-3-3b-cg fixture-3day > <scratchpad file> 2>&1`, then `bash ci/gate.sh content`. Expected: `PASS fixture-3day`, `PASS content`.
  - With `jq`: 11 option ids taken (the eight before, plus `damp-air-wait`, `damp-air-dry`, `damp-air-sell`); `unreachable`, `literal` and `faults` empty; `HumidityReading` 3 and `RushEvent` 5 (no humidity event row). Print the booleans, counts and `timings.*.max` only.
  - **Keep** the regenerated `content/fixture-3day/playthrough.json`. It is a real change: a new scene, the season hash, rows and coverage.
  - Then `bash ci/stack.sh down ocr-3-3b-cg`.
- (once) `bash ci/gate.sh shell` with no `ocr-*` project up. Expected: `PASS shell`, including the contract test for `state-shape.json`.
- (once) Mutations (Rule 19), each loaded from a scratchpad copy on `ocr-3-3b-dev` and never by editing the repository. Afterwards, reload the repository file and confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC 1: `Detect` returns "" always → `HumidityScene:TestADampDay…` red. `Commit` inserts a `RushEvent` for humidity → `TestADampDay…` red (the event row exists, or the insert fails).
  - AC 2: `Condition` starts at threshold - 6 (that is 82) → `TestADryDay…` red. `Detect` compares with `>` → `HumidityRule:TestTheLine…` red.
  - AC 3: `DryLot` drops its fee line → `TestEachHumidityVerb…` and `EffectRule` red. `SellDampLot` writes `sell-lot` as its verb → `EffectRule:TestSellDampLot…` red.
  - AC 4: `Phrase` ignores `fallback` → `TestTheSceneSaysWhich…` and `HumidityRule:TestEachForecast…` red.
  - AC 5: `ForKind` ignores `rules` → `HumidityRule:TestTheCondition…` red. `Content.Humidity` `MINVAL` 1 → `ContentLoader:TestTheDampAirRule…` red.
  - AC 6: `CustomCubes` peak 81 → its `MINVAL` assertion red.
  - AC 7: `Finish` skips the copy → `WeatherAhead:TestTwoNewGames…` red. `Fresh` ignores the age → `WeatherRule:TestAKeptForecast…` and `TestAnOldForecast…` red. `Carry` writes the old run → `TestTwoNewGames…` red.

**Mutations run by the implement stage** (each loaded from a scratchpad copy on `ocr-3-3b-dev`, then the repository file reloaded; `git status --short` was the same before and after):
- mutation: `Humidity.Detect` returns "" always -> `HumidityScene:TestADampDayRaisesTheHumidityScene` red (and the other three `HumidityScene` tests).
- mutation: `Advance.Commit` inserts a `RushEvent` for humidity -> `TestADampDayRaisesTheHumidityScene` red (the event row exists).
- mutation: `Humidity.Condition` starts at threshold - 6 (activation re-run) -> `HumidityScene:TestADryDaySaysSoPlainly` red. The first version of that test stayed green, since the engine never asks the humidity KPI on a dry day; the test now makes the KPI raise after day 3.
- mutation: `Detect` compares with `>` -> `HumidityRule:TestTheLineIsReachedAtTheThreshold` red.
- mutation: `DryLot` drops its fee line -> `HumidityScene:TestEachHumidityVerbWritesItsLedgerLines` red and `EffectRule:TestDryLotChargesAFeeOnTheLotsWorth` red.
- mutation: `SellDampLot` has the verb `sell-lot` -> `EffectRule:TestSellDampLotIsSellLotUnderItsOwnVerb` red.
- mutation: `Phrase` ignores `fallback` -> `HumidityScene:TestTheSceneSaysWhichForecastItUsed` red and `HumidityRule:TestEachForecastHasItsPhrase` red.
- mutation: `KpiDefinitions.ForKind` ignores `rules` -> `HumidityRule:TestTheConditionNamesEveryPeakFromTheThreshold` red.
- mutation: `Content.Humidity` `MINVAL` 1 -> `ContentLoader:TestTheDampAirRuleIsChecked` red.
- mutation: `CustomCubes` humidity peak 81 -> `CustomCubes:TestCubesReadTheirRows` red, its `MINVAL` assertion among three.
- mutation: `Reset.Finish` skips the copy -> `WeatherAhead:TestTwoNewGamesInsideTheHourMakeOneRequest` red.
- mutation: `Weather.Fresh` ignores the age -> `WeatherRule:TestAKeptForecastIsReusedOnlyWithinTheHour` red and `WeatherAhead:TestAnOldForecastIsNotReused` red.
- mutation: `WeatherCall.Carry` writes the old run -> `TestTwoNewGamesInsideTheHourMakeOneRequest` red.
- mutation: `Weather.Reusable` ignores the live-only check -> `WeatherAhead:TestOnlyALiveNewGameCopiesTheForecast` red.
- mutation: `Reset.Finish` copies on a plain reset (the `newGame` condition dropped) -> `WeatherAhead:TestOnlyALiveNewGameCopiesTheForecast` red.
- mutation: `Installer.EnsureKpis` calls `ForKind(tKind)` without the season's rules -> `Issues:TestActivationKeepsTheHumidityKpiAtTheSeasonsLine` red (and `TestActivationDefinesTheKpiOfEachSceneKind`).
- mutation: `Content.Loader` empty-items fault removed -> `ContentLoader:TestTheDampAirRuleIsChecked` red.
- mutation: `Content.Loader` humidity-scene-needs-rule fault removed -> `ContentLoader:TestAHumiditySceneNeedsTheRule` red.
- mutation: n/a for AC 8 (the gate itself is the pinning check; `PlayThroughRun` asserts the four scenes and that every option was taken, and the 11 option ids are read from the report by the content gate's `jq` check).

**QA stage (2026-12-06, `ocr-3-3b-dev`; declared 528 -> 531, +3):**
- New file (QA): `src/OcuRush/Test/HumidityCap.cls` (+2 tests, real HTTP, recorded mode): `TestACapDropsTheDampDaysSceneAndRaisesNoIssueForIt` (cap 1 on both days played: the humidity event is dropped, the reading is written, has no issue, scene or event row, the humidity KPI is not asked) and `TestALaterRaiseAlsoRaisesAnIssueOnADroppedDampReading` (DW-137: cap 1 on day 1, cap 2 on day 2; the later raise gives the dropped day-1 reading an issue; pins today's behavior, which is not wanted; the 1 for day 1's issues becomes 0 when DW-137 is fixed).
- Changed (QA): `Test/HumidityRule.cls` (+1: `TestTheKpiCarriesItsRuledWords`, the KPI's label and description word for word); `Test/HumidityScene.cls` (no count change: the options' labels, the scene's art and mood, and each option's outcome sentence as the decision shows it); `Test/ContentLoader.cls` (no count change: the empty-items fault's ruled words).
- DW-137 measured (counts only): constant cap 1 over 3 damp days: the humidity KPI raised 0 issues in all, day 1 to 3. Cap 1 on day 1 then cap 2 on day 2: after day 1, issues on the day-1 reading 0, KPI issues 0, scenes `expiry`; after day 2, issues on the day-1 reading 1 (no scene row, no event row), on the day-2 reading 1, KPI issues 2, scenes `expiry,humidity`. Verdict: real.
- mutation: `Advance.Events` ignores the cap -> `HumidityCap:TestACapDropsTheDampDaysScene` red and `TestALaterRaiseAlsoRaisesAnIssueOnADroppedDampReading` red (re-run by the code review after it renamed the first test).
- mutation: `Advance.Find` always asks the humidity KPI -> `HumidityCap:TestACapDropsTheDampDaysScene` red, on its count of the day's KPI raise calls (re-run by the code review, which replaced the timing-dependent issue assertions; `TestALaterRaiseAlsoRaisesAnIssueOnADroppedDampReading` no longer asserts day 1's issues before day 2 and stays green).
- mutation: `Humidity.Detect` returns "" always -> `HumidityCap:TestALaterRaiseAlsoRaisesAnIssueOnADroppedDampReading` red.
- mutation: the KPI description gains a word -> `HumidityRule:TestTheKpiCarriesItsRuledWords` red; the KPI label changed -> the same test red.
- mutation: the loader's empty-items fault text changed -> `ContentLoader:TestTheDampAirRuleIsChecked` red.
- mutation: the stored scene's option label, art and dry outcome text changed -> `HumidityScene:TestADampDayRaisesTheHumidityScene` red (label and art) and `TestEachHumidityVerbWritesItsLedgerLines` red (outcome).
- Runs: `HumidityCap` 2/2, `HumidityRule` 6/6, `HumidityScene` 4/4 (70 s), `ContentLoader` 13/13, `Boundary` and `Clock` 18/18 with the new class loaded. Each new test alone: pass, `Unclean()` empty, mode `recorded`, no URL, the season record's cap and late trucks back as found.

**Code review (2026-12-07, `ocr-3-3b-dev`; declared 531 -> 533, +2):**
- Added (review): `ContentLoader:TestADampAirRuleNeedsAHumidityScene` (DW-136, U-59: the ruled fault at `$.rules.humidity`; the same season with no rule is accepted) and `ContentLoader:TestAHumiditySceneCountsTowardTheDailyLimit` (an expiry and a humidity scene: refused at a limit of 1, naming day 1; accepted at 2). `TestAHumiditySceneNeedsTheRule` no longer asserts that a rule with no humidity scene is accepted.
- Changed (review): `HumidityCap` (season record put back before the items; timing-dependent issue assertions replaced; first test renamed `TestACapDropsTheDampDaysScene`), `WeatherAhead:TestAnOldForecastIsNotReused` (old row put in already sent; it is the newest kept series and not reusable before the new game), `Advance:TestAnIssueNotAtWorkflowAfterTenSecondsFailsItsScene` (kind, run and day of both settle rows), `HumidityRule:TestTheDryDayLineIsFilled` (`AssertStatusOK`).
- mutation: `Content.Loader.Run` no longer calls `CheckDampScenes` -> `ContentLoader:TestADampAirRuleNeedsAHumidityScene` red.
- mutation: `Content.Loader.CheckDays` skips the kind `humidity` when it counts a day's kinds -> `ContentLoader:TestAHumiditySceneCountsTowardTheDailyLimit` red.
- mutation: `Composer.FormatPercent` drops the percent sign (U-58 condition) -> `HumidityRule:TestEachForecastHasItsPhrase` red and `TestTheDryDayLineIsFilled` red. (`HumidityScene:TestADampDayRaisesTheHumidityScene` also asserts "93%" and "88%" in the situation over HTTP.)
- mutation: `Weather.Fresh` ignores the age -> `WeatherAhead:TestAnOldForecastIsNotReused` red, at both its `Reusable` check and the new run's own failed fetch (the row can no longer be claimed by the poller, so the red does not depend on a race).
- mutation (hermeticity): `HumidityCap` without its `OnAfterOneTest` -> `Production:TestADriftedItemIsReconciled` red in one batch after `HumidityCap` (reproduced before the fix: 10 passed, 2 failed; after it, 12 of 12 passed).
- mutation: `PlayThrough.PlayScene` always takes option 0 of a humidity scene (AC 8) -> `PlayThroughRun:TestAPassingPlayThroughCoversEveryOptionAndWritesItsReport` red (and `TestThePlayThroughPlaysRecordedWhateverTheStoredModeIs`, whose run must pass).
- Each mutation was loaded from a scratchpad copy and the repository file loaded again after it; `git status --short` and `git diff --stat` of the source were the same before and after.
- Measured: after the DW-137 test's reset, `Unclean()` is empty (the starting fingerprint counts every issue), so a reset removes the dropped reading's issue.
- Unit gate on a fresh `ocr-3-3b-f1` built from the final tree, 34 calls, every batch green: 533 declared and 533 run, 0 failed. Batches of 79, 32, 60, 46, 44 and 58; then alone `ChoiceConfirmed` 4, `ChoiceRepaired` 4 (122 s), `PlayThrough` 5, `PlayThroughFault` 9 (121 s), `HumidityScene` 4 (69 s), `HumidityCap` 2, `WeatherAhead` 10, `WeatherGuard` 6, `Weather` 6, `Advance` 35, `Routes` 21, `NextLot` 4, `ExpiryScene` 3, `Reset` 22, `World` 17, `Choice` 12, `ChoiceApplied` 7, `SceneResponse` 5, `ChoiceAgain` 5, `ChoiceStale` 2, `PlayThroughRun` 2, `SceneFinal` 8 (100 s), `AdvanceRepair` 4, `SupplierOnTime` 4, `SupplierOnTimeGame` 4 (135 s, the longest), `Slip` 5, `SupplierScene` 3, `SupplierSceneGames` 1. Then on the same stack, alone and in reverse order: the two `HumidityCap` tests, `WeatherAhead:TestAnOldForecastIsNotReused` and the two new `ContentLoader` tests passed; `Unclean()` empty, mode `recorded`, no URL.
- Content gate on a fresh `ocr-3-3b-cg`, twice: `PASS fixture-3day` both times, 3 games, 11 option ids taken (the three humidity options among them), `unreachable`, `literal` and `faults` empty, `HumidityReading` 3, `RushEvent` 5, fingerprint `starting`. Maxima, first (fresh) run then second: `advanceToReady` 2.484 s and 2.361 s (target 2, limit 4), `clickToApplied` 0.569 s and 0.203 s (target 0.5, limit 1), `reset` 0.802 s and 0.704 s (target 1, limit 2); the first reset on a fresh stack was under 1 s this time. The report changed in its timings only, so `content/fixture-3day/playthrough.json` was restored byte for byte to `472d409`; `bash ci/gate.sh content`: `PASS content`.
- Shell gate with no `ocr-*` project up: `PASS shell` (53, 13 and 33 passed, 0 failed).
- Every `ocr-3-3b-*` stack this review started (`dev`, `f1`, `cg`) was removed.

**Manual checks:**
- `git diff` touches no spine, `epics.md`, `ci/`, `ASSETS.md`, `Product/Security.cls`, `Engine/ResetRegistry.cls`, `Install/CustomObjects.cls`, `Install/ProductionItems.cls` or `BI/`.
- Every public text matches Design Notes 4 word for word. No ASCII digit appears in scene narrative. No non-ASCII character appears in code.
- At the end, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-3-3b-*`.

## Auto Run Result

Status: done
Blocking condition: none

**Implement and review pass, 2026-12-06.**

Summary: damp air is now a humidity scene. The season rule `rules.humidity` (fixture: threshold 88, parts `PART001` and `PART002`) builds the condition of the new KPI `OcuRushHumidity` at every activation. A pure detector (`Engine.Humidity`) turns a damp reading into a `humidity` event with no `RushEvent` row (the reading is the event), the scene states the forecast, fetch time, source and mode through slots, and `GET /state` carries `weather` (a plain dry-day line) and `real.weather`. The verbs `dry-lot` and `sell-damp-lot` act on the lead lot. DW-135: a new game in live mode copies the newest kept forecast under 60 minutes old into the new run. DW-123: the test readings of `CustomCubes` stay below the schema floor 77.

Files changed (one line each):
- Content: `Content/Humidity.cls` (the rule), `Rules.cls`, `Vocabulary.cls` (slots, two verbs), `Loader.cls` (empty items, scene needs the rule); `content/fixture-3day/season.json`, `scenes/humidity-damp-air.json`, `playthrough.json` (regenerated: new scene, 11 option ids, new hash).
- Engine: `Humidity.cls` (new), `Advance.cls`, `Composer.cls` (`LotFigures`, `HumidityFigures`, formats), `Choice.cls` (`LotFacts`, `HumidityFacts`), `EffectVerb.cls`, `Effect/DryLot.cls`, `Effect/SellDampLot.cls`, `State.cls`, `PlayThrough.cls`, `Weather.cls` (`Reusable`, `Fresh`, `Seconds`), `Reset.cls` (the copy, failure-tolerant).
- Store and install: `Store/Scene.cls` (`Facts`), `Store/WeatherCall.cls` (`Carry`, `Newest`), `Install/KpiDefinitions.cls`, `Install/Installer.cls`.
- Docs and contract: `docs/api.md`, `tests/contract/state-shape.json`.
- Tests: `HumidityRule`, `HumidityScene` (new); `EffectRule`, `ContentLoader`, `WeatherRule`, `WeatherAhead`, `Issues` (+1), `State`, and shared-surface pins in about twenty existing classes.

Review: 25 findings from the three layers (the intent auditor gave a descriptive report only). Patches applied: 5 (the failure-tolerant `Carry`, the DW-135 gate pins, the `/state` 404 pin, the cube-lists-readings assertion, the activation pin), each with its mutation line. Deferred: 2 (a rule with no humidity scene; the cap dropping a humidity candidate, unverified). Rejected: the rest, each with its reason in `## Review Triage Log`. Follow-up review recommended: false (no HIGH patched; 5 MEDs patched, all test pins or a guard).

Verification (fresh `ocr-3-3b-f1`, `ocr-3-3b-cg`; every stack removed, and nothing named `ocr-3-3b-*` remains in containers, volumes, networks or images):
- Unit gate, every batch green, 528 declared and 528 run: batches of 76, 32, 60, 46, 44, 58; `ChoiceConfirmed` 4, `ChoiceRepaired` 4 (124 s), `PlayThrough` 5, `PlayThroughFault` 9 (134 s); and each class alone, the longest `SupplierOnTimeGame` 4 (125 s). All runs are under 140 s.
- Hermeticity: each `HumidityScene` method and each new or changed `WeatherAhead` method alone in reverse order pass; then `HumidityRule`, `CustomCubes`, `ServiceUser` pass. Afterwards `Unclean()` is empty, mode `recorded`, no URL, no `forecast` row.
- Content gate: `PASS fixture-3day`, `PASS content` (twice). 11 option ids taken, `unreachable`, `literal` and `faults` empty, `HumidityReading` 3, `RushEvent` 5. Timings (max, target/limit): advanceToReady 2.357 s and 2.493 s (limit 4), clickToApplied 0.544 s and 0.245 s (target 0.5, limit 1), reset 1.35 s and 0.954 s (target 1, limit 2) over 3 samples; the baseline had reset 0.709 s. The first run's reset was above the 1 s target on a fresh stack and the second was under it, so the reset target is met on a warm instance by the second run only; it is within the gate limit both times. The report is kept (a real change, `hash` 856b02e8...).
- Shell gate: `PASS shell` (33 passed, 0 failed, including the state-shape contract).
- Manual: no spine, `epics.md`, `ci/`, `ASSETS.md`, `Product/Security.cls`, `ResetRegistry`, `CustomObjects`, `ProductionItems` or `BI/` file is touched; the public text equals Design Notes 4; no ASCII digit in the scene narrative; no non-ASCII byte in code.

Residual risks: the advance-to-ready target (2 s) is exceeded with two scenes on day 1 (2.4 s measured, limit 4 s), as the tests assert only the gate's bound; the engine does not ask the humidity KPI on a dry day, so the dry-day KPI condition is pinned by an explicit raise in `TestADryDaySaysSoPlainly`; the two deferred items above.
