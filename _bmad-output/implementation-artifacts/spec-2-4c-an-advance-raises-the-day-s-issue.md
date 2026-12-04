---
title: "Story 2.4c: An advance raises the day's issue"
type: 'feature'
created: '2026-12-04'
status: 'done'
baseline_revision: '7c5d8983b69d901aba5e302d085100b328f9e227'
baseline_commit: '7c5d8983b69d901aba5e302d085100b328f9e227'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** The world step (2.4b), the product raise (2.4) and reset (2.3) exist, but nothing moves a game from one day to the next, writes the day's events, chooses their scenes or makes the product raise their issues. Without the advance, no scene can exist (2.5) and no route can play a day (2.4d). DW-67 adds a hazard: `Engine.World.Apply` would write while a reset is restoring the tables outside the world lock.

**Approach:** Add `OcuRush.Engine.Advance`, the two-phase advance of AD-2. Before the lock it runs `Engine.World.Plan`, an expiry detector built on `Engine.Lots.Good` and the trigger evaluator (AD-16). Phase 1 runs under the world lock in one transaction. It refuses while a reset is in progress, applies the world step, inserts the day's `RushEvent` rows through a new (e) write, writes `Store.Scene` rows and commits with the day `raising`. Any error rolls the whole transaction back. Phase 2 runs outside the lock and is idempotent. It syncs the cubes, raises each kind's KPI issues through the documented `kpiissues` call, finds each scene's issue, starts analysis where the kind names an analysis service, and opens the day. A settle step marks a scene `failed` when its issue has not reached `workflow` 10 s after phase 2, so the day is not blocked. The world lock gets one shared accessor (settles DW-59).

## Boundaries & Constraints

**Always:**
- **Day order.** `Store.Game.Status` takes the values `resetting`, `ready` (day 0), `raising` and `open`. An advance moves the game from day `d` to `d + 1`. It refuses with a code and a plain message, and writes nothing:
  - `reset-in-progress` while `Engine.Reset.InProgress()` (DW-67);
  - `no-game` when there is no game row;
  - `season-over` when `d` is the season's last day;
  - `day-in-play` while a scene of day `d` (this run) is neither `failed` nor (from 2.6) applied;
  - `game-moved-on` when, under the lock, the game is no longer at the planned day `- 1` or the run changed.

  The same refusal helper runs before planning and again under the lock. The check under the lock is the authoritative one.
- **Order of `Advance(Output summary) As %Status`:**
  1. If the day is `raising`, rerun phase 2 first (AD-2). An error is returned.
  2. `Settle()`.
  3. The early refusal check.
  4. `Plan(d + 1, .plan, .stock)`, with no lock held.
  5. Detect and choose (pure).
  6. `Commit` (phase 1).
  7. `Raise` (phase 2).

  `summary` is `{refusal, run, day, date, world: <the plan>, events: [{uid, kind, scene, facts}]}`, and `refusal` is "" unless refused. A stale plan (a lot changed since planning) fails `Apply`, rolls everything back and is returned; there is no retry.
- **Expiry detector (a first version of the next-good-lot rule).** `OcuRush.Engine.Expiry.Detect(stock, previous, date) As %DynamicObject` is pure.
  - Over the stock as the world step leaves it, a lot *crosses the line* on day `d` when `Lots.Good` counts it good on `previous` (day `d - 1`'s date, `dayZero` for day 1) and not good on `date`.
  - Every crossing lot of the day makes one grouped event (AD-16). Its facts are `{item, lot, location, units, expiresOn, daysLeft, lots}`, where the top-level facts are those of the lead lot. `lots` lists every crossing lot as `{lot, item, location, units, expiresOn, daysLeft}`, ordered by most `units`, then earliest `expiresOn`, then lowest `lot`. The lead is the first.
  - `daysLeft` is the whole days from `date` to the expiry date. With no crossing lot, the result is "" and there is no event.
- **Trigger evaluator (AD-16).** `OcuRush.Engine.Scenes.Choose(kind, facts, day, scenes) As %String` is pure and is the one evaluator. 2.7's play-through uses it too. It returns the id of the first scene, in declared order, whose `trigger.kind` is `kind` and all of whose `when` conditions hold, or "" when none holds.
  - `day-at-least` and `day-at-most` take their bound from `Content.Vocabulary` (`day` `from`/`to`; inclusive).
  - `units-at-least` holds when `facts.units` ≥ value.
  - `days-left-at-most` holds when `facts.daysLeft` ≤ value.
  - An unknown condition does not hold.
- **The day's events (pure).** `Advance.Events(run, day, candidates, season, Output events) As %Status`:
  - keeps at most `season.rules.maxScenesPerDay` candidates, in the vocabulary's kind order;
  - gives each event the uid `OCR-<run>-D<day>-<kind>-<n>` (`n` from 1 per kind; grouped, so 1);
  - chooses its scene, and a candidate that no scene matches is an error naming the event uid (a play-through error, AD-16).
- **Phase 1: `Commit(plan, events, Output refusal) As %Status`.** It takes the lock through `Engine.WorldLock.Take()`, then `TSTART`. Under the lock, in order:
  1. the refusal check;
  2. `World.Apply(plan)`, called as `$ClassMethod(..#WORLD, "Apply", plan)`;
  3. for each event, `$ClassMethod(..#GATEWAY, "InsertEvent", uid, run, day, date, kind, payload)`, with `payload` the facts as JSON text, and a `Store.Scene` row (`SceneId` = event uid, `ContentId`, `Kind`, `Run`, `Day`, `Status` `raising`);
  4. the game row becomes `Day` `d + 1`, its `Date` and `raising`;
  5. `TCOMMIT`.

  On any error or refusal it runs `TROLLBACK 1` on its own level, which undoes the lots, the event rows, the scenes and the game change. It then releases the lock and returns. It makes no REST, cube or production call.
- **Phase 2: `Raise() As %Status`.** It returns at once, sending nothing, unless the day is `raising`. Otherwise, with no lock, using context `{run, day}` (and `uid` = the scene id on per-scene calls):
  1. `Engine.Reset.SyncCubes()`, the product synch (a) and our cubes rebuilt (d), so the event cube lists the new rows;
  2. for each distinct kind of the day's scenes, `Issues.RaiseKpiIssues(KpiDefinitions.ForKind(kind).name)`;
  3. for each scene still `raising`, the issue through `Dataset.ListRecords("issues", …, {"impactedObjectId": sceneId})`. Exactly one is expected, otherwise an error naming the scene. A raise is judged by the issues held, never by `newIssue`;
  4. when `AnalysisService(kind)` (the kind's definition's `analysisService`, "" today) is not "", and the issue read through `Dataset.GetRecord("issues", uid)` holds no `latestAnalysis`, `Issues.StartAnalysis(uid, service)` sends `POST /api/SC/scbi/v1/runissueanalysis/<uid>` with `{"processName": service}`;
  5. under the lock (`MarkOpen`), if the game is still that run and day and `raising`: each scene gets `IssueId`, `Status` `raised` and `RaisedAt` = `Now()`, and the day becomes `open`.

  An error at any step returns, and the day stays `raising` for the next call.
- **Settle: `Settle() As %Status`.** Only on an `open` day. For each `raised` scene of the run and day with `Now() - RaisedAt` ≥ `SCENESECONDS` (10), or `Now()` < `RaisedAt` (the counter restarted):
  - it reads the issue through `GetRecord`, outside the lock;
  - when the issue's `status` is `open` (it has not reached `workflow`), or the issue is gone, `MarkFailed` sets, under the lock, `Status` `failed` and `Message` "The product did not take up this scene's issue within 10 seconds, so the day goes on without it."

  A failed scene does not block the day (the `day-in-play` gate counts only scenes that are not `failed`).
- **Clock (AD-19).** `Advance.Now()` returns `$ZHorolog`, the instance-wide elapsed-time counter (measured: it is the same in two processes). It is the only clock read, listed in `Test.Clock`'s `Allowed` as `call timing`. No business date comes from it.
- **AD-1.**
  - The only new in-process product access is `Product.World.InsertEvent`, Exception (e), `Inserts SC_Data.RushEvent`. It checks that the uid starts `OCR-`, the kind is not empty, the day is whole and at least 1, the date is ISO and the payload is at most 32000 characters. It writes `gameDate` as the logical date (`$ZDateH(date, 3)`: the ISO text fails validation, SQLCODE -104, measured). It checks `SQLCODE` and that one row was inserted, and opens no transaction.
  - `Dataset.GetRecord` and `Issues.StartAnalysis` are documented REST and need no letter.
- **One world lock (DW-59).** `OcuRush.Engine.WorldLock` holds `^OcuRush.Lock("world")` and its 10 s:
  - `Take() As %Status`;
  - `Release()`;
  - `Held() As %Boolean`, read from `^$LOCK(…, "OWNER")`.

  `Engine.Reset` `Mark` and `Finish`, and `Engine.Advance`, take and release it only through these. `Engine.World` uses `Held()` in place of its own `HoldsLock` and `LOCKNAME`.
- `Store.Scene` and the game row are cleared and reset by `Engine.Reset` as they are today. Every game row is `OCR-<run>-`, so a reset after any advance returns the starting fingerprint (AD-5).
- Destructive work runs only on throwaway `ocr-2-4c-*` stacks, never on the dev slot.

**Never:**
- No route (2.4d), no scene process, slot filling or `analysisService` in the KPI list (2.5), no `Decision`, effects or repair (2.6), no play-through (2.7).
- No REST, cube or production call while the world lock is held, and no engine or gateway code takes the lock outside `Engine.WorldLock` (test classes keep their own lock helpers). No in-process KPI raise (letter (j) stays unused). No change to `irislib/`, `irissys/`, `_bmad/`, `.claude/`, `CLAUDE.md`, the spine or `epics.md`; the lead makes the suggested edits in Design Notes.
- No random number, no new content field, no change to `OcuRushPlayer`.

## I/O & Edge-Case Matrix

The figures were measured on `ocr-2-4c-measure` (see Design Notes).

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Day 1 advance | New game at day 0; `Engine.Advance.Advance()` | 16 new lots, as in 2.4b. One `RushEvent` `OCR-<run>-D1-expiry-1`: day 1, game date 2026-12-14, `expiry`. Its lead is PART010's lot, 1,804 units, expiring 2027-01-03 with 20 days left. Its `lots` are 3 (PART010 1,804, PART002 1,560, PART004 93). One `Store.Scene` with that `SceneId` and `ContentId` `expiry-whole-lot`, `raised`, whose `IssueId` is the product's one issue (`triggerObjectId` `OcuRushExpiry`, `status` `open`). The game is at day 1, 2026-12-14, `open`. No `runissueanalysis` call; 0 analyses. Within 2 s (pieces measured 135 to 425 ms) | No error expected |
| Days 2 and 3 | After day 1 (scenes settled) | Day 2: one lot crosses (PART012, 762 units, 21 days left), so `expiry-short-dated`. Day 3: PART011, 164 units, also `expiry-short-dated` | — |
| Phase 2 stops before opening | The double's `MarkOpen` fails; then `Raise()`; then `Raise()` again | After the failure the day is `raising`, the scene `raising`, 1 issue, and 1 analysis (the double's process name). The rerun: still 1 issue with the same uid, still 1 analysis, no `runissueanalysis` call, the scene `raised`, the day `open`. The second rerun adds no call-log row and changes no row | Day stays `raising` |
| A world step that fails | `AdvanceStepDouble` (`Apply` fails on its first quantity write) | Error returned. The game is at day 0, `ready`; no `OCR-` lot, event row or `Store.Scene`; `$TLEVEL` unchanged; the fingerprint is the starting one | `TROLLBACK 1` |
| Reset in progress (DW-67) | Game left `resetting` by `ResetDouble`; `Advance()`; also `Commit(plan, events)` with a plan made before | Both refused with `reset-in-progress`: no lot, event row or scene. `Advance` sends no call | Refusal |
| Next advance too soon | `Advance()` at once after day 1 (real class) | Refused, `day-in-play` | Refusal |
| Issue not at `workflow` after 10 s | Day 1; 10 s pass; `Settle()`; `Advance()` | Scene `failed` with the plain message; the advance moves to day 2 | — |
| Season over | `AdvanceDouble` through day 3, then `Advance()` | Refused, `season-over`; `Plan` sends no read (the call log holds only the settle's issue read) | Refusal |
| Two games | Day 1; `NewGame`; day 1 | Equal event rows (payload, kind, day, date) and scenes (content id, kind, day), once `OCR-<run>-` is normalized | — |
| Reset after an advance | Day 1 advanced; `Reset()` | Fingerprint = `Starting()` within 1 s (measured 0.30 to 0.47 s) | Status stays `resetting` on error |

</intent-contract>

## Code Map

- **New** `src/OcuRush/Engine/WorldLock.cls`: `Parameter SECONDS = 10`; `Take()`, `Release()`, `Held()`. This is the only code that names `^OcuRush.Lock("world")`, apart from the test classes' own lock helpers in `Test.World`.
- **Changed** `src/OcuRush/Engine/Reset.cls`:
  - `Mark` (≈line 118) and `Finish` (≈line 232) use `WorldLock` and keep their messages; `LOCKSECONDS` goes;
  - `SyncCubes` (≈line 207) loses `[ Private ]`, so phase 2 reuses it.
- **Changed** `src/OcuRush/Engine/World.cls`:
  - `LOCKNAME` (line 29) and `HoldsLock` (line 147) go; `Plan` and `Apply` call `WorldLock.Held()`;
  - `Plan(day, Output plan, Output stock)` gains the third output: the stock as `Apply` will leave it. Existing two-argument callers are unaffected;
  - new pure `After(stock, plan) As %DynamicArray`: a copy of `stock` with each take's `after` set. `Build` (≈line 69) already pushes the new lots into the stock it is given.
- **New** `src/OcuRush/Engine/Expiry.cls`: `Detect`, as in Boundaries, over `Lots.Good` (`Lots.cls`, the one rule).
- **New** `src/OcuRush/Engine/Scenes.cls`: `Choose`, as in Boundaries. It reads day bounds from `Content.Vocabulary.Get().conditions`. Its fact table is `units-at-least` → `units` (at least) and `days-left-at-most` → `daysLeft` (at most).
- **New** `src/OcuRush/Engine/Advance.cls`:
  - `Parameter WORLD = "OcuRush.Engine.World"`, `Parameter GATEWAY = "OcuRush.Product.World"` (the `World.GATEWAY` double pattern) and `Parameter SCENESECONDS = 10`;
  - public `Advance`, `Events`, `Commit`, `Raise`, `Settle`, `AnalysisService(kind)` and `Now()`;
  - private `Refusal(game, plan, Output code) As %String`, `MarkOpen` and `MarkFailed`, each of the last two under `WorldLock`;
  - the run from `Engine.Reset.Run()`, the dates and scenes from `Season.Active.Copy`.
- **New** `src/OcuRush/Store/Scene.cls` (`%Persistent`): `SceneId` (50, unique index `SceneIdIdx`), `ContentId` (64), `Kind` (16), `Run`, `Day`, `IssueId` (64), `Status` (16: `raising`/`raised`/`failed`), `Message` (500), `RaisedAt` (`%Numeric`, scale 6). It has `ForDay(run, day) As %DynamicArray` of IDs in `SceneId` order, SQL on `OcuRush_Store.Scene`. No hand-written `Storage`. `Reset.ClearStore` already clears every `OcuRush.Store.*` class except `Game`.
- **Changed** `src/OcuRush/Store/Game.cls`: the `Status` doc lists the four values.
- **Changed** `src/OcuRush/Product/World.cls`: new `InsertEvent(uid, run, day, gameDate, kind, payload)`, Exception (e), `Inserts SC_Data.RushEvent`, shaped like `InsertLot` (line 21). The class doc now names three writes.
- **Changed** `src/OcuRush/Product/Dataset.cls`: new `GetRecord(apiName, uid, Output record, context = "") As %Status` (REST `GET`), through `RecordPath` (line 152), beside `DeleteRecord` and `PatchRecord`.
- **Changed** `src/OcuRush/Product/Issues.cls`: new `StartAnalysis(issueUid, processName, context = "") As %Status` (REST), beside `RaiseKpiIssues`.
- Tests:
  - **New** `src/OcuRush/Test/AdvanceRule.cls` (extends `%UnitTest.TestCase`, needs no instance; builds `Content.Season`/`Scene` objects in memory).
  - **New** `src/OcuRush/Test/Advance.cls` (extends `GameCase`). It reuses `Test.Issues.IssuesOf`, `ScratchCase.MarkCallLog`/`CallLogRowsSince` and `GameCase.Timed`. It adds a `TimedAdvance` helper (`$ZH`).
  - **New** doubles, which have no tests:
    - `Test/AdvanceDouble.cls` extends `Engine.Advance`: `SCENESECONDS = 0`; `AnalysisService` returns `Test.Issues.#NOPROCESS`; `MarkOpen` fails while `^||OcuRush.Test.AdvanceDouble = "fail-open"` (the `ResetDouble` pattern);
    - `Test/AdvanceStepDouble.cls` extends `Engine.Advance` with `WORLD = "OcuRush.Test.WorldStepDouble"`.
  - **Changed** `Test/Reset.cls:TestNoCallToTheProductRunsUnderTheWorldLock` (lines 415-447): opener and closer also match `##class(OcuRush.Engine.WorldLock).Take(` and `.Release(`; `OcuRush.Engine.WorldLock` itself is skipped; at least 5 regions (Reset `Mark`, `Finish`; Advance `Commit`, `MarkOpen`, `MarkFailed`).
  - **Changed** `Test/World.cls:TestNoProductReadRunsUnderTheLock` (line 537): `Product.World` methods are `InsertEvent,InsertLot,SetLotQuantity`, and `InsertEvent` declares `Inserts SC_Data.RushEvent`.
  - **Changed** `Test/ProductMemberMap.cls`: `World|M|InsertEvent,InsertLot,SetLotQuantity` and `Issues|M|…,StartAnalysis`; total 55 → 57 (line 77) and the doc.
  - **Changed** `Test/Clock.cls` `Allowed` (lines 42-56): `OcuRush.Engine.Advance:Now` and `OcuRush.Test.Advance:TimedAdvance`, both `call timing`.
  - Optional (Rule 2): `Test.Issues.Analyze` calls `Issues.StartAnalysis`.
- `docs/handoff/platform-facts.md`: the measured facts of Design Notes. Cite classes by name only.
- Read-only context: `Engine.Lots.Good`, `Engine.Snapshot` (`GAMEPREFIX`, `Starting`, `Fingerprint`), `Install.KpiDefinitions.ForKind` (returns the definition), `Season.Active.Copy`, `Content.Vocabulary`, `Test.ResetDouble`, `Test.WorldStepDouble`, `Test.Issues` (`NOPROCESS`, `IssuesOf`), `Test.Boundary` (the letter scan and the `SC_<word>.` SQL scan), `Engine.ResetRegistry` (`RushEvent` already listed, insert only).

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Engine/WorldLock.cls`, then `Engine/Reset.cls` and `Engine/World.cls`: the accessor and its callers (DW-59); `Reset.SyncCubes` made public; `Plan` returns the stock afterwards via `After`.
- `src/OcuRush/Product/World.cls`, `Dataset.cls`, `Issues.cls`: `InsertEvent` (e), `GetRecord` and `StartAnalysis` (REST).
- `src/OcuRush/Store/Scene.cls`, `Store/Game.cls`: the scene row; the status doc.
- `src/OcuRush/Engine/Expiry.cls`, `Engine/Scenes.cls`: the detector and the one evaluator.
- `src/OcuRush/Engine/Advance.cls`: the advance, as in Boundaries (DW-67 refusal under the lock).
- `src/OcuRush/Test/AdvanceRule.cls`:
  - `TestTheDetectorGroupsTheLotsThatCrossTheLine`: crossing, expired, short-dated, zero, still-good lots; the lead by units, then expiry, then lot; `daysLeft`; no crossing gives "".
  - `TestTheFirstMatchingSceneInDeclaredOrderIsChosen`: inclusive day bounds, `units-at-least`, `days-left-at-most`, another kind, no match gives "".
  - `TestEveryConditionOfTheVocabularyIsEvaluated`.
  - `TestTheDaysEventsAreCappedAndEachHasAScene`: two candidates with limit 1 keep 1; the uid; no scene is an error naming the uid.
  - `TestTheStockAfterThePlanHoldsTheNewLotsAndTheTakes`.
- `src/OcuRush/Test/Advance.cls`, the matrix rows on a real instance. Each test that takes the world lock releases it on every path.
  - `TestAnAdvanceRaisesTheDaysIssue` (rows 1-2: day 1 in full, `Settle` at once leaves it `raised`, timing ≤ 2 s);
  - `TestRerunningPhaseTwoChangesNothing`;
  - `TestAFailedWorldStepRollsTheWholeAdvanceBack`;
  - `TestTheAdvanceRefusesWhileAResetIsInProgress` (DW-67);
  - `TestPhaseOneRunsUnderTheLockAndCallsNoProductApi`: `Commit` gives no call-log row (`MarkCallLog`/`CallLogRowsSince`), and `WorldLock.Held()` is 0 afterwards;
  - `TestAnIssueNotAtWorkflowAfterTenSecondsFailsItsScene` (the too-soon refusal, then a real wait);
  - `TestTheSeasonEndsAfterItsLastDay` (day 2 and 3 scene ids too);
  - `TestTheSameDayGivesTheSameEventInTwoGames`;
  - `TestAResetAfterAnAdvanceGivesTheStartingFingerprint`.
- `src/OcuRush/Test/AdvanceDouble.cls`, `AdvanceStepDouble.cls`; the changed `Test.Reset`, `Test.World`, `Test.ProductMemberMap`, `Test.Clock`, as in the Code Map.
- `docs/handoff/platform-facts.md`: the measured facts.

**Review patches (2026-12-04 pass; every item is in `src/OcuRush`, test-side unless named):**
- P1 `Test/Advance.cls`: new `TestAnAdvanceFinishesADayLeftRaising`. Day 1 is left `raising` with `AdvanceDouble`'s `MarkOpen` failure on; the failure is switched off; `Advance()` is called once and must finish day 1 first (scene `raised`, day `open`) and then, the scene being `failed` by `SCENESECONDS` 0 in the double or refused `day-in-play`, behave as the next call. Assert what the order of steps promises: the day-1 scene is `raised` or `failed` and the game is not stuck `raising`.
- P2 `Test/Advance.cls`: `Settle` tests. (a) the issue patched to status `workflow` through `Dataset.PatchRecord`: after the elapsed time the scene stays `raised`; (b) the issue deleted through `Dataset.DeleteRecord`: the scene is `failed`; (c) `RaisedAt` stored greater than `Now()` with the issue `open`: the scene is `failed`. If the product refuses the `workflow` patch, say so in the report and drop (a) rather than weaken it.
- P3 `Test/Advance.cls`: `Advance()` with no game row is refused `no-game` and writes nothing; `Commit` with a plan whose `run` differs but whose `day` is the game's day plus 1 is refused `game-moved-on`.
- P4 `Test/Advance.cls`, `TestAFailedWorldStepRollsTheWholeAdvanceBack` part 2: also assert `refusal` is "" and that the error text names the event (`BAD-1` or `InsertEvent`).
- P5 `Test/AdvanceRule.cls`, `TestEveryConditionOfTheVocabularyIsEvaluated`: assert the vocabulary lists 4 conditions before the loop.
- P6 `Product/World.cls`, `InsertEvent`: an ISO-shaped but impossible date returns an error status (no throw); `Test.World:TestTheWorldWritesRefuseWhatTheyShouldNot` asserts it with `2026-13-45`.
- P7 comments: `Engine/Advance.cls` class doc and `Refusal` doc say a scene that is not `failed` blocks the day (2.6 adds applied), not "settled"; the comment of `TestTheStockAfterThePlanHoldsTheNewLotsAndTheTakes` says `Build` appends the new lots to the stock it is given and the quantities of the stock read are kept.
- Each new or changed pinning test gets its `mutation:` line in `## Verification`. The declared `Test*` count rises by the new methods; `gate.sh unit` computes it from the source.

**Acceptance Criteria:**
- AC 1: Given a new game on the fixture at day 0, when `Engine.Advance.Advance()` runs, then phase 1, under the world lock in one transaction, applies the day's world step and writes `RushEvent` `OCR-<run>-D1-expiry-1` with the grouped expiry facts. It chooses `expiry-whole-lot` by trigger, writes the `Store.Scene` row with `SceneId` = the event uid, and commits with the day `raising` (`TestAnAdvanceRaisesTheDaysIssue`, `TestPhaseOneRunsUnderTheLockAndCallsNoProductApi`).
- AC 2: Given phase 1 committed, when phase 2 runs, then it syncs the cubes and raises through `kpiissues`, and the product holds exactly one issue for the event, raised by `OcuRushExpiry`. It starts analysis only where the kind names a process, the day becomes `open`, and rerunning phase 2 changes nothing (`TestAnAdvanceRaisesTheDaysIssue`, `TestRerunningPhaseTwoChangesNothing`).
- AC 3: Given a day whose issue has not reached `workflow` 10 s after phase 2, when `Settle` runs, then the scene is `failed` with the plain message, and the next advance is not blocked by it (`TestAnIssueNotAtWorkflowAfterTenSecondsFailsItsScene`).
- AC 4: Given `Engine.World.Apply` returns an error, when the advance runs, then its whole transaction is rolled back: no lot, event row, scene or game change remains (`TestAFailedWorldStepRollsTheWholeAdvanceBack`).
- AC 5 (DW-67): Given a reset in progress, when the advance or phase 1 runs, then it is refused with `reset-in-progress` under the lock and writes nothing (`TestTheAdvanceRefusesWhileAResetIsInProgress`).
- AC 6 (Integration: `Engine.Reset` consumes the advance's rows; the advance consumes `World`, `Issues`, `Dataset` and `Product.World` on a real instance): Given a day advanced, when `Reset()` runs, then the fingerprint equals the starting one within 1 s, and two games give the same day-1 event and scene (`TestAResetAfterAnAdvanceGivesTheStartingFingerprint`, `TestTheSameDayGivesTheSameEventInTwoGames`).
- AC 7 (AD-1, Concurrency, AD-19): Given the tree, when `Test.Boundary`, `Test.ResetRegistry`, `Test.Reset`, `Test.World`, `Test.Clock` and `Test.ProductMemberMap` run, then:
  - the only new SQL on `SC_` tables is `InsertEvent`, registered;
  - every lock goes through `WorldLock`, and no lock region names a product class or a REST or cube step;
  - the only new clock read outside tests is `Advance:Now`.
- AC 8: Given the tree, when the gate suites `shell`, `unit` and `install` run, then each prints `PASS`, and the unit total equals the declared count (206 + 14).

### Review Findings

Code review 2026-12-04 (full mode; layers Blind Hunter, Edge Case Hunter, Verification Gap, Acceptance Auditor; 42 layer findings and 2 of the reviewer's own, 32 after grouping).

- [x] [Review][Patch] (medium) The matrix facts the pinning tests skip: the event row's `gameDate` (row 1) and the lead lot of days 2 and 3 (row 2) [src/OcuRush/Test/Advance.cls:128,408]
- [x] [Review][Patch] (medium) `Settle`'s read error other than 404 is untested; a mutation counting every error as gone stays green [src/OcuRush/Test/Advance.cls, new test]
- [x] [Review][Patch] (medium) A refusal under the lock never reaches `summary.refusal` in a test; every `Advance()` refusal comes from the early check [src/OcuRush/Test/AdvanceDouble.cls, src/OcuRush/Test/Advance.cls]
- [x] [Review][Patch] (low) The class and `Advance` docs say a refused advance writes nothing, though steps 1 and 2 (phase 2 of a raising day, `Settle`) may write first [src/OcuRush/Engine/Advance.cls:11,33]
- [x] [Review][Patch] (low) `Reset.SyncCubes`, now also phase 2's step, says "The reset could not ..." on a failure during an advance [src/OcuRush/Engine/Reset.cls:206,208]
- [x] [Review][Patch] (low) `TestAnAdvanceFinishesADayLeftRaising` does not assert that the call reached day 2, as its doc promises [src/OcuRush/Test/Advance.cls:296]
- [x] [Review][Patch] (low) `ProductMemberMap` docs: "3 methods" where the map adds 4, and "its two parameters" where `Product.World` has three [src/OcuRush/Test/ProductMemberMap.cls:3,56]
- [x] [Review][Patch] (low) The "only through `WorldLock`" scan misses an unsigned or postconditional `Lock` of the world lock [src/OcuRush/Test/Reset.cls:417]
- [x] [Review][Patch] (low) `day-in-play` has two texts, six for the five ruled refusal messages (U-21) [src/OcuRush/Engine/Advance.cls:297-306]
- [x] [Review][Patch] (low) `Advance` reads the game row twice around the early refusal, so a concurrent change between them is planned unchecked [src/OcuRush/Engine/Advance.cls:46-52]
- [x] [Review][Patch] (low) `summary.day`, `date`, `world` and `events` stay set after a refused or rolled-back phase 1, describing a day that was not written [src/OcuRush/Engine/Advance.cls:53-62]
- [x] [Review][Patch] (low) AC 7 tests with no `mutation:` line: `Test.Boundary`, `Test.ProductMemberMap`, `Test.World:TestNoProductReadRunsUnderTheLock`, the raw-lock assertion [spec ## Verification]
- [x] [Review][Patch] (low) `AdvanceRule`'s "no candidate, no event" passes on the previous call's `[]` and skips the status [src/OcuRush/Test/AdvanceRule.cls:185]
- [x] [Review][Patch] (low) DW-73 says reset deletes issues before analyses; `Reset.ClearIssues` already calls `DeleteGameAnalyses` first (ledger note) [deferred-work.md DW-73]
- [x] [Review][Patch] (low) DW-70 and DW-71 still read `open` after QA's tests closed them (ledger adjudication) [deferred-work.md DW-70, DW-71]
- [x] [Review][Defer] (medium) A reset during phase 2 makes `MarkOpen` a no-op while `Raise` and `Advance` return OK; `MarkFailed` re-checks no run under the lock [src/OcuRush/Engine/Advance.cls:212,326,357] — deferred: DW-69 occurrence (routed `2-4d-the-game-s-routes`: the routes serialize advance, new game and reset)
- [x] [Review][Defer] (maybe-false; medium if true) Three tests reset within about a second of `AdvanceDouble` starting a real analysis, DW-73's risky case [src/OcuRush/Test/Advance.cls:147,287,399] — deferred: DW-73 occurrence (routed `2-5-the-scene-appears`); would settle: an orphan `created` analysis or a blocked Queue Issue Analysis after a full `Test.Advance` run (one run on `ocr-2-4c-cr` left 0 analyses and 0 issues, and `Test.Issues` passed after it)

Rejected:
- (low, by-design) `Expiry.Detect` can count a lot that landed already short-dated as crossing (`Lots.Good` ignores the storage date). The spec defines crossing over the stock the step leaves. reopen_if: a season part's shelf life is at most 21 days.
- (maybe-false, low if true) The KPI raising a new issue for an earlier day's event after `Settle`'s gone branch. This needs an issue deleted mid-game, and in play only reset deletes issues. To settle: an issue deleted through the product UI during a day.
- (low) The spec's bookkeeping is stale after QA (226 against 231 declared, the Auto Run Result's deferred list, `status`). The fix edits the spec under review; the declared count after this review is 233.
- (false) "`WorldLock` names the lock in two forms, so `Held` could silently disagree". `Test.WorldLock:TestTheLockIsHeldFromTakeUntilItsRelease` goes red when they diverge.
- (low, wontfix-theoretical) `Test.WorldLock.StopHolder` may leave a late holder job owning the lock for 60 s. This needs another holder for over 10 s, which a gate run does not have.
- (low, by-design) A stale plan whose day is in play is refused `day-in-play` before `game-moved-on`. The check order follows the spec's list, `TestPhaseOneRunsUnderTheLockAndCallsNoProductApi` pins it, and both codes are 409 with true texts.
- (low) AC 8 has no recorded gate run on the final tree. The lead's pre-push fresh check runs `gate.sh unit`, and every class this story touches passed on `ocr-2-4c-cr`.
- (low, wontfix-theoretical) The world-lock release is deferred when `Advance` runs inside a caller's transaction. No caller opens one. reopen_if: a route or job calls `Advance` with `$TLevel` > 0.
- (low, wontfix-theoretical) `Raise` or `Settle` called by a process holding the lock would send REST under it. No caller holds it.
- (low, wontfix-theoretical) A kind with no KPI definition leaves the day raising. Only `expiry` is detected; `Test.Issues:TestTheSecondKindNeedsItsOwnDefinition` covers new kinds (Epic 3).
- (low, by-design) A second issue on an event from another trigger keeps the day raising. The spec asks for exactly one, else an error, and `TestTwoIssuesForOneSceneAreAnError` pins it.
- (low, by-design) The lock-region text scan cannot see `$ClassMethod(..#PARAM, ...)`. Design Notes 7 checks `Commit`'s no-REST rule through the call log, and resolving the parameter would flag the (e) writes that belong under the lock.
- (low, wontfix-theoretical) `Events` throws on a candidate with no kind. Its only caller's detector always gives `expiry`.
- (low, wontfix-accepted) No test makes a caller of `WorldLock.Take` (`Mark`, `Finish`, `Commit`, `MarkOpen`, `MarkFailed`) meet a timeout; each checks the status today. reopen_if: a caller stops checking `Take`'s status.
- (low, wontfix-accepted, Rule 2) `Issues.StartAnalysis` repeats `Dataset.RecordPath`'s one-line uid check, which is private to another concern class. reopen_if: the uid rule changes in one of them.

## Spec Change Log

## Review Triage Log

### 2026-12-04 — Review pass
- verdicts: 40 findings — high 0, medium 7, low 14, false 4, maybe-false 2 (the rest by-design or descriptive, graded low)
- findings:
  - `[low]` `patch` Blind 1: `InsertEvent` throws on a well-formed but impossible date (2026-13-45) instead of returning a status — `$ZDateH` raises outside a Try; `InsertLot` takes dates as text so has no sibling form. Fix: return an error status, assert it in the existing refusal test (P6).
  - `[low]` `reject` Blind 2 / Edge 6: payload over 32000 chars wedges a day — the fixture's days cross 3, 1 and 1 lots (about 150 chars each); the failure is loud and rolls back. wontfix-theoretical: would be real with a season whose day crosses over about 200 lots.
  - `[maybe-false]` `defer` Blind 3 / Edge 1: `Raise` is not serialized, so two overlapping advances both run phase 2 — today `MarkOpen` re-checks status under the lock and no kind names an analysis service, so the second is harmless; with 2.5's `analysisService` the second `runissueanalysis` answers 400. Would settle it: two jobs calling `Advance` once 2.5 names a process. If true: medium.
  - `[low]` `patch` Blind 4 / Edge 2 / Edge 9 / Intent 1-2: a scene whose issue left `open` stays `raised` and blocks `day-in-play` — by-design (spec: the gate counts scenes that are not `failed`, 2.6 adds applied; Settle fails only an `open` or gone issue). Only the doc wording "nor settled" is wrong: reworded (P7).
  - `[false]` `reject` Blind 5: counter restart — a counter below the stored one is treated as elapsed, and a counter above it still has the issue read decide, so the scene is failed only when its issue is `open` or gone; nothing waits too long.
  - `[low]` `reject` Blind 6: `FAILEDTEXT` fixes "10 seconds" — the message is the ruled text (U-21), verbatim.
  - `[low]` `reject` Blind 7: `PAYLOADMAX` missing from `ProductMemberMap` — the map is a floor for moved members (its doc says later members are not forbidden), and the spec fixes the totals at the two additions it names.
  - `[low]` `reject` Blind 8 / VG other 5: wall-clock assertions (`<= 2 s`, `<= 1 s`, `Hang 11`) — AC-mandated (AD-17, AC 3, matrix), margin measured (cold 1.03 s of 2 s).
  - `[medium]` `patch` Blind 9: untested branches of `Settle`, `Refusal` — see VG 1-4 and 6; the Settle, no-game and run-mismatch branches are patched (P1-P3), the rest are VG's deferred or rejected rows.
  - `[low]` `patch` Blind 10: the test comment for `After` says the stock read is unchanged while `Build` appended the new lots — comment corrected (P7).
  - `[maybe-false]` `defer` Edge 3: `Raise` does not recheck the game before each product call, so a reset beginning during phase 2 can leave old-run issues — a concurrent-reset race, same root as Blind 3; would settle it: a reset job during `Raise`. If true: medium.
  - `[low]` `reject` Edge 4: scene row deleted between `ForDay` and `%OpenId` raises `<INVALID OREF>` — needs a concurrent reset (the root of Edge 3); the error is returned and the day stays as it was.
  - `[false]` `reject` Edge 5: `MarkOpen` with no issue for a scene — every pending scene either sets its issue in the loop or throws before `MarkOpen`.
  - `[low]` `patch` Edge 7: same as Blind 1.
  - `[low]` `reject` Edge 8: a stock lot with an empty `productId` — product lots always carry a part; wontfix-theoretical.
  - `[medium]` `patch` VG 1: `Advance()`'s first step (rerun phase 2 of a `raising` day) has no test; removing it leaves the game blocked and every test green — new test (P1).
  - `[medium]` `patch` VG 2: `Settle`'s workflow, gone-issue and counter-restart branches are untested — new tests (P2).
  - `[medium]` `defer` VG 3: the "exactly one issue per scene" check is unpinned — a second issue for a scene needs a product-side duplicate that the gateway cannot make.
  - `[medium]` `patch` VG 4 (the `no-game` and run-mismatch halves): new tests (P3). The `MarkOpen` moved-on guard needs two processes and is deferred.
  - `[low]` `reject` VG 5: no day without a crossing lot is advanced — the fixture has none; wontfix-accepted, reopen_if=a season day crosses no lot (Epic 3).
  - `[low]` `reject` VG other 1: `Hang 2` then `status = open` cannot tell a failed analysis from none — the analysis count and call-log assertions in the same test show it started; the spec calls it a confirmation only.
  - `[low]` `patch` VG other 2: part 2 of the rollback test does not pin why the commit failed — assertion on the refusal and the error text added (P4).
  - `[low]` `reject` VG other 3: `OnAfterOneTest` releases leaked holds — the static scan in `Test.Reset` covers each release site and `TestPhaseOne...` asserts `Held() = 0`; wontfix-accepted, reopen_if=a leak found in a refusal path.
  - `[low]` `patch` VG other 4: the vocabulary loop passes on zero conditions — a count assertion added (P5).
  - `[low]` `reject` VG other 6, 7: no test for `WorldLock.Take`'s timeout or for `StartAnalysis`'s own refusals — not changed behavior of this story's ACs; unreachable from the advance (a fixed process name, a held lock is 10 s); wontfix-accepted.
  - Intent Alignment (descriptive, 9 divergences): (1) Settle tests only the open branch — the same as VG 2, patched (P2); (2) Settle runs lazily at the next `Advance` — by-design (spec: step 2 of the order; `GET /state` calls it in 2.5), `low` `reject`; (3) DW-67 refused in `Commit`, not `Apply` — by-design (spec), `low` `reject`; (4) analysis start proven only through a double — by-design (no real process until 2.5), `low` `reject`; (5) idempotence shown sequentially — Blind 3's defer; (6) subclass doubles drive several tests while the real class runs the matrix rows — by-design (spec), `low` `reject`; (7) lock accessor enforced by text scan — by-design (spec AC 7 and the project's scan pattern), `low` `reject`; (8) gates and timings are outside the diff — verified by the lead's gate run, `low` `reject`; (9) "settled" wording — P7.

## Design Notes

**Governing ADs:** AD-2 (the two phases, events as product records, the KPI raises), AD-16 (grouped events, the first trigger match, `maxScenesPerDay`, the 10 s failure, the one evaluator), AD-1 (letter (e) for the event insert; REST for the raise, the issue reads and the analysis start; (a) and (d) through `Reset.SyncCubes`; (j) unused), AD-5 (run uids, refusal under the lock, reset to the fingerprint), AD-3 (the next advance needs every live scene settled), AD-14 (`Lots.Good` as the one rule), AD-17 (advance ≤ 2 s), AD-19 (no clock in business logic, determinism). Conventions: World step, Concurrency (one lock, no REST under it), Dates, Product defects, Output.

**Measured while planning** (throwaway `ocr-2-4c-measure`, 2026-12-04 UTC, removed; the dev slot was not used). A scratch class (not committed) ran the advance's pieces:
- **Timings (warm).** `Plan` 59-73 ms (335 ms cold); `Apply` 1.4-2.6 ms; event insert 0.1 ms; `SynchProductCubes` 16-21 ms; event cube rebuild 25-29 ms (one 152 ms); `kpiissues` 6-8 ms (one 67 ms); the issue found by `impactedObjectId` 4-75 ms; `GET issues/<uid>` 4-38 ms. Phase 2 took 60-345 ms, and the whole advance 135-425 ms, without the `Store` writes (inference: a few ms more). The target is ≤ 2 s.
- **Reset.** After 1 or 2 advanced days, `Reset` took 0.30-0.47 s and the fingerprint equalled `Starting()` (event rows and issues gone).
- **`SC_Data.RushEvent` insert.** SQL with `gameDate` as ISO text failed (SQLCODE -104, validation); the logical date (`$ZDateH`) worked. Inside `TSTART`, `TSTART`, `TROLLBACK 1` the row was gone at once and `$TLEVEL` was 1. The data API lists `gameDate` as a `$Horolog` number. `payload` may be omitted.
- **Issues.** `issues?impactedObjectId=<event uid>` returns exactly that issue, and `?` filters accept the value. `kpiissues` over three days answered `newIssue` 1 and `existIssue` = the earlier days. An issue's `status` is `open`, and `latestAnalysis` is empty before an analysis.
- **Analysis start.** `POST runissueanalysis/<uid>` with no process name, when the KPI has no `analysisService`, answered **400** "There is no business process defined in issue with id [...], or provided in the API request." So phase 2 must not call it until a process exists (2.5), or must pass one (the test double).
- **Clock.** `$ZHorolog` in a jobbed process differed by 2 ms from the parent's: one instance-wide counter.
- (Inference, not measured) A failed analysis leaves its issue `open`, so `Settle` fails the double's scenes too. `TestRerunningPhaseTwoChangesNothing` asserts the issue is still `open` after its analysis has failed (2 s; measured in 2.4), which confirms or refutes this.
- **Crossing lots on the fixture.** Day 1 (Dec 12 to 14): PART010 1,804 (Jan 3, 20 days), PART002 1,560 (Jan 2, 19 days), PART004 93 (Jan 4, 21 days). Day 2: PART012 762 (Jan 5, 21 days). Day 3: PART011 164 (Jan 6, 21 days). Every day has exactly one grouped expiry event.

**Decided in-stage (small, reversible, inside this story):**
1. An expiry event is a lot crossing the 21-day line during the day (good on the previous date, not on the game date), over the stock the step leaves. This follows AD-4's "lots crossing the 21-day line" and uses `Lots.Good` twice.
2. Like events are one event per kind per day (AD-16, as 2.1's loader check reads it). The lead lot has the most units (the most at stake), then the earliest expiry, then the lowest uid. The scene's slots and triggers read the lead's facts, and `lots` keeps the rest for 2.5.
3. The day status lives in `Store.Game.Status` (`raising`, `open`), not in a new `Store.Day` class.
4. Phase 2 starts an analysis through the documented `runissueanalysis` (AD-1 lists "starting an analysis" under REST). It does so only when the kind's KPI definition names an `analysisService`, because without one the product answers 400 (measured). It skips an issue that already holds a `latestAnalysis`, so a rerun or the product's own poller does not start a second one. The process name is read through `AnalysisService(kind)`, so a double can start a real (failed) analysis without changing the product's KPI definition (a `PUT` keeps keys it is not sent).
5. The day gate (`day-in-play`) is in this story. AD-3 says the next advance needs every live scene settled, and AD-16 says the gate counts scenes that are not `failed`. 2.6 adds "applied" to it. Before the scene process exists (2.5), every day-1 scene fails after 10 s, which is what lets day 2 begin.
6. A stale plan is not re-planned. In play, AD-3's gate means nothing lowers a lot between `Plan` and `Commit`, and a failed commit changes nothing.
7. Refusals carry a kebab code in `summary.refusal` for 2.4d's error replies. Phase 1 is a public `Commit`, so its no-REST rule is checked through the call log, not only by the text scan.
8. DW-59 is settled with `Engine.WorldLock`, since this story adds the second lock taker (the entry's `reopen_if`).
9. `Settle` treats a counter that went backwards (an instance restart) as elapsed, so a scene can never block the day forever.

**Lead rulings (2026-12-04, unattended, veto window — inbox U-21):** accepted as planned: `Store.Scene`, `Store.Game.Status` gaining `raising` and `open`, the expiry `RushEvent.payload` shape; the failed-scene message and the five refusal messages; the AD-19 reading (the 10 s scene timeout is measured on the elapsed-time counter as call timing; no AD change). The suggested Concurrency and Product defects spine edits are written. DW-59 is settled here by `Engine.WorldLock` (adjudicated at this story's gate).

**For the lead's ruling (veto window; planned in full, recommended as written):**
- **Stored-data format:**
  - the new `OcuRush.Store.Scene` (properties and statuses as in the Code Map);
  - `Store.Game.Status` gains `raising` and `open`;
  - the expiry `RushEvent.payload` shape `{item, lot, location, units, expiresOn, daysLeft, lots[]}`. Its keys are the expiry slot names, so 2.5 fills slots from them.

  Recommended: accept.
- **Public text:** the failed-scene message "The product did not take up this scene's issue within 10 seconds, so the day goes on without it." and the five refusal messages (plain words, reaching the player through 2.4d). Recommended: accept, with wording edits as the lead likes.
- **AD-19 reading (no amendment):** the 10 s scene timeout, which AD-16 sets, is measured on the elapsed-time counter as a `call timing` (time since phase 2's calls). No new clock use and no AD text change. The alternative is a new use, "scene timeout", which would amend AD-19's list. Recommended: accept the reading (comply).

**Suggested spine edits (Rule 20, the lead's):**
- Conventions, Concurrency row: "taken and released only through `OcuRush.Engine.WorldLock`".
- Product defects row: "`SC_Data` Date columns take the logical date in SQL (ISO text fails validation); `runissueanalysis` without a process answers 400".

**Ledger (Rule 17):**
- DW-67: addressed (AC 5; the matrix's reset-in-progress row; the check in `Commit` under the lock).
- DW-59 (terminal `wontfix-accepted`; its `reopen_if` is met here): settled by `Engine.WorldLock`. The lead may append the trailer.
- DW-68 (escalated): unchanged. Refusals are returned with a code, and no `Engine.Log` is written.

**Integration ACs (Rule 1):**
- AC 6: `Engine.Reset` consumes the advance's rows (event rows, scenes, issues, lots) on a real instance and returns the starting fingerprint.
- AC 1 and AC 2: `Engine.Advance` consumes `World.Plan`/`Apply`, `Product.World.InsertEvent`, `Issues.RaiseKpiIssues`, `Dataset.ListRecords`/`GetRecord` and `Reset.SyncCubes` on a real instance; the product's issue is the observable effect.
- No route consumes `Advance` in this story. The first is 2.4d.

**Consumed-by:**
- 2.4d: `POST /day/advance` calls `Advance` and maps `summary.refusal` to `409` (`reset-in-progress` and the rest). Other mutating routes call `Raise` first while the day is `raising` (AD-2).
- 2.5:
  - the scene process finds `Store.Scene` by the issue's `impactedObjectId` (`SceneIdIdx`) and fills slots from the event's payload;
  - adding `analysisService` to the KPI makes phase 2 start the analysis. 2.5 should measure whether the production's `Queue Issue Analysis` poller also starts one (the `latestAnalysis` guard narrows but does not close that race);
  - `GET /state` calls `Settle`; a scene at `workflow` becomes 2.5's ready state.
- 2.6: the `day-in-play` gate also counts applied scenes as settled; repair runs before phase 1.
- 2.7: the play-through uses `Scenes.Choose` and records the advance's time.
- Epic 3: new kinds add a detector beside `Expiry` and a KPI entry; `Advance.Events` already caps by kind.

**Consumes:** `Engine.World` (`Plan`, `Apply`), `Engine.Lots.Good`, `Engine.Reset` (`Run`, `InProgress`, `SyncCubes`), `Product.Issues.RaiseKpiIssues`, `Product.Dataset.ListRecords`, `Install.KpiDefinitions.ForKind`, `Season.Active.Copy`, `Content.Vocabulary`, `Test.GameCase`, `Test.Issues`, `Test.ResetDouble`, `Test.WorldStepDouble`.

**Extend, don't copy (Rule 2):**
- `WorldLock` replaces the three lock spellings (Reset twice, World's `LOCKNAME`).
- Phase 2 calls `Reset.SyncCubes` rather than a copy.
- `Plan` returns the stock afterwards rather than the advance reading it again.
- `InsertEvent` sits beside `InsertLot`, `GetRecord` beside `DeleteRecord`/`PatchRecord` (sharing `RecordPath`), and `StartAnalysis` beside `RaiseKpiIssues`.
- The detector uses `Lots.Good`.
- `Scenes.Choose` is new rather than an extension of the loader's private `DayAllowed`: that helper is private by AD-6's reader contract and reads raw JSON. The evaluator takes the same day bounds from `Content.Vocabulary`, the one source.
- The doubles follow `WorldStepDouble` and `ResetDouble`, and `Test.Advance` extends `GameCase`.

**Size.** One implement pass, about 2.4b's size: four engine classes, one store class, three gateway methods, and two test classes with 14 tests. No further split is proposed.

## Verification

All commands run from `/Users/jbrandt/git/contests/contest-50/OcuRush`, each in the foreground with `timeout: 600000`, one test class per call. At most two `ocr-*` projects exist at once. State-changing work runs only on `ocr-2-4c-dev` and the gates' own stacks, never on the dev slot `c50-rush-a`.

**Commands:**
- (loop) `bash ci/stack.sh up 2-4c dev`. Expected: `project=ocr-2-4c-dev`. After a class change, copy the file into the stack and load it with `$SYSTEM.OBJ.Load(<path>,"ck")`.
- (loop) Run one class per call, with the full class name: `Advance`, `AdvanceRule`, `World`, `WorldRule`, `WorldPlan`, `Reset`, `Issues`, `ProductMemberMap`, `ResetRegistry`, `Boundary`, `Clock`, `ContentReaders`, `Gateway`, each under `OcuRush.Test.`. Use `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:OcuRush.Test.<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-2-4c-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'`. Expected: each method `passed`.
- (once) `bash ci/stack.sh down ocr-2-4c-dev`. Then, each in its own call: `OCR_STORY_KEY=2-4c bash ci/gate.sh shell`, `… unit` and `… install`. Expected: `PASS` each; unit declared 220 (206 + 14 new `Test*`), 226 with the six tests of the review patches.
- (once) Planned mutations (Rule 19). Load each into `ocr-2-4c-dev` from a scratchpad copy, observe red, reload the repo file, confirm `git status --short` and `git diff --stat` are unchanged, and record the line as `mutation:`:
  - AC 1: the event uid without its run, or `Store.Scene.SceneId` set to the content id → `TestAnAdvanceRaisesTheDaysIssue` red;
  - AC 2:
    - `Raise` without `RaiseKpiIssues` → `TestAnAdvanceRaisesTheDaysIssue` red;
    - without the `latestAnalysis` guard → `TestRerunningPhaseTwoChangesNothing` red (two analyses);
  - AC 3:
    - `SCENESECONDS` 100 → `TestAnIssueNotAtWorkflowAfterTenSecondsFailsItsScene` red;
    - the `day-in-play` refusal removed → the same test red;
  - AC 4: `TCommit` in place of `Commit`'s `TRollback 1` → `TestAFailedWorldStepRollsTheWholeAdvanceBack` red;
  - AC 5: `Commit`'s `reset-in-progress` check removed → `TestTheAdvanceRefusesWhileAResetIsInProgress` red;
  - AC 6:
    - `InsertEvent` with an `OCX-` prefix check and uid → `TestAResetAfterAnAdvanceGivesTheStartingFingerprint` red;
    - an event seq from a global counter that survives `NewGame` → `TestTheSameDayGivesTheSameEventInTwoGames` red;
  - AC 7:
    - a `Dataset.GetRecord` call added in `Commit` → `TestPhaseOneRunsUnderTheLockAndCallsNoProductApi` and `Test.Reset:TestNoCallToTheProductRunsUnderTheWorldLock` red;
    - `InsertEvent` declaring `Inserts SC_Data.Location` → `Test.ResetRegistry` red;
    - a `$Horolog` read in `Engine.Expiry` → `Test.Clock` red;
  - pure rules:
    - the lead by earliest expiry → `TestTheDetectorGroupsTheLotsThatCrossTheLine` red;
    - `units-at-least` as `>` → `TestTheFirstMatchingSceneInDeclaredOrderIsChosen` red;
  - AC 8: an `OnBeforeAllTests` error in `Test.Advance` → `gate.sh unit` FAIL (declared count).

**Mutations demonstrated (Rule 19).** Each was loaded into `ocr-2-4c-dev` from a scratchpad copy, observed red, then the repo file was loaded again; `git status --short` and `git diff --stat` were unchanged.
- mutation: AC 1, `Store.Scene.SceneId` set to the content id in `Commit` → `TestAnAdvanceRaisesTheDaysIssue` red (no scene row under the event uid; the other advance tests stop at "the product holds 0 issues for the scene").
- mutation: AC 2, `Raise` without the `RaiseKpiIssues` call → `TestAnAdvanceRaisesTheDaysIssue` red ("the product holds 0 issues for the scene").
- mutation: AC 2, the `latestAnalysis` guard replaced by `If 1` → `TestRerunningPhaseTwoChangesNothing` red (the rerun sends a second `runissueanalysis`, and the product answers 400 "still running").
- mutation: AC 3, `SCENESECONDS` 100 → `TestAnIssueNotAtWorkflowAfterTenSecondsFailsItsScene` red (the scene is not failed after 11 s, so the advance is refused `day-in-play`).
- mutation: AC 3, the `day-in-play` scene check in `Refusal` replaced by `If 0` → `TestAnIssueNotAtWorkflowAfterTenSecondsFailsItsScene` red (the advance at once is not refused).
- mutation: AC 4, `Commit`'s `TRollback 1` replaced by `TCommit` → `TestAFailedWorldStepRollsTheWholeAdvanceBack` red (its second part fails the event write after the world step: the 16 lots stay). The first part (a failing `Apply`) cannot show this, because `Apply` rolls back its own level.
- mutation: AC 5, the `reset-in-progress` check removed from `Refusal` (used before planning and under the lock) → `TestTheAdvanceRefusesWhileAResetIsInProgress` red (the advance and `Commit` write rows and send calls).
- mutation: AC 6, event uid and `InsertEvent` prefix `OCX-` in place of `OCR-` → `TestAResetAfterAnAdvanceGivesTheStartingFingerprint` red (the event row and its issue survive the reset).
- mutation: AC 6, the event number from the global `^OcuRush.TestSeq` (`$Increment`) in place of the per-kind count → `TestTheSameDayGivesTheSameEventInTwoGames` red.
- mutation: AC 7, `Dataset.GetRecord` called in `Commit` after `Take()` → `TestPhaseOneRunsUnderTheLockAndCallsNoProductApi` red (a call log row) and `Test.Reset:TestNoCallToTheProductRunsUnderTheWorldLock` red (a product class under the lock).
- mutation: AC 7, `InsertEvent` declaring `Inserts SC_Data.Location` → `Test.ResetRegistry:TestEveryWorldWriteIsInTheRegistry` red.
- mutation: AC 7, `$Horolog` read in `Engine.Expiry:Detect` → `Test.Clock:TestNoClassReadsTheClockOutsideTheAllowedUses` red.
- mutation: `Detect`'s lead taken as the last crossing lot in place of the first → `TestTheDetectorGroupsTheLotsThatCrossTheLine` red.
- mutation: `units-at-least` as `>` → `TestTheFirstMatchingSceneInDeclaredOrderIsChosen` and `TestEveryConditionOfTheVocabularyIsEvaluated` red.
- mutation: the `days-left-at-most` branch of `Scenes.Holds` removed → `TestEveryConditionOfTheVocabularyIsEvaluated` and `TestTheFirstMatchingSceneInDeclaredOrderIsChosen` red.
- mutation: the cap `If tKept >= maxScenesPerDay` as `>` → `TestTheDaysEventsAreCappedAndEachHasAScene` red.
- mutation: the event number from a global counter → `TestTheDaysEventsAreCappedAndEachHasAScene` red (numbers do not count from 1 in each kind).
- mutation: `World.After` leaving the takes out → `TestTheStockAfterThePlanHoldsTheNewLotsAndTheTakes` red.
- mutation: `game.Day >= days.Count()` as `>` in `Refusal` → `TestTheSeasonEndsAfterItsLastDay` red (`season-over` is not the refusal).
- mutation: the plan check (`game-moved-on`) in `Refusal` replaced by `If 0` → `TestPhaseOneRunsUnderTheLockAndCallsNoProductApi` red.

- mutation: AC 8, an `OnBeforeAllTests` returning an error added to `Test.Advance` (applied to the repo file, restored from a scratchpad copy with `cmp` identical) → `gate.sh unit` FAIL ("only 211 of 220 declared Test* methods ran").

Review patches (2026-12-04 pass), each loaded into `ocr-2-4c-dev` from a scratchpad copy, observed red, then the repo file loaded again; `git status --short`, `git diff --stat` and the md5 of every touched file were unchanged:
- mutation: P1, the rerun of phase 2 of a `raising` day removed from the start of `Advance` → `TestAnAdvanceFinishesADayLeftRaising` red (the next advance is refused `day-in-play`, the scene stays `raising` with no issue).
- mutation: P2 (a), the `status` test in `Settle` replaced by `If 1` → `TestASceneWhoseIssueReachedTheWorkflowStaysRaised` red (the scene is failed).
- mutation: P2 (b), `Settle` counting a 404 as "not gone" → `TestASceneWhoseIssueIsGoneFails` red (`<INVALID OREF>`, no failed scene).
- mutation: P2 (c), `(tElapsed >= 0) &&` removed from `Settle` → `TestACounterThatWasRestartedFailsAnOpenScene` red (a time ahead of the counter leaves the scene `raised`).
- mutation: P3, the `no-game` check in `Refusal` replaced by `If 0` → `TestTheAdvanceRefusesWhenThereIsNoGame` red (no `no-game` code).
- mutation: P3, the run comparison removed from the `game-moved-on` check → `TestPhaseOneRefusesAPlanOfAnotherRun` red (the code is not `game-moved-on`).
- mutation: P4, a failed `InsertEvent` in `Commit` rethrown as "The event write failed." → `TestAFailedWorldStepRollsTheWholeAdvanceBack` red (the error text does not name `BAD-1`).
- mutation: P4, a failed `InsertEvent` in `Commit` setting `refusal` to `game-moved-on` → `TestAFailedWorldStepRollsTheWholeAdvanceBack` red ("the failure is not a refusal").
- mutation: P5, `days-left-at-most` removed from the vocabulary's conditions → `TestEveryConditionOfTheVocabularyIsEvaluated` red (count assertion; the loop alone would pass on three conditions).
- mutation: P6, `InsertEvent`'s `$ZDateH` read without its `Try` → `TestTheWorldWritesRefuseWhatTheyShouldNot` red (`<ILLEGAL VALUE>` on `2026-13-45`).
- P7 changes only comments; no mutation applies.
- Settle test (a) ran green: the product accepts `PATCH status = workflow` on an issue. The three Settle tests move the scene's stored `RaisedAt` by 11 s back or 100,000 s ahead instead of waiting, so they read no clock.

**QA stage (2026-12-04), closing DW-70, DW-71 and one more gap.** Each mutation was loaded into `ocr-2-4c-qa` from a scratchpad copy, observed red, then the repo file loaded again; the repo file's md5 was unchanged (the mutated copy never replaced it).
- New test file `src/OcuRush/Test/WorldLock.cls` (QA): 2 tests, `TestTheLockIsHeldFromTakeUntilItsRelease` and `TestAnotherProcessHoldingTheLockRefusesTake` (a second job holds the lock through the engine). `Test/Clock.cls` `Allowed` gains `OcuRush.Test.WorldLock:Seconds` (`call timing`).
- Changed by QA: `src/OcuRush/Test/Advance.cls` (3 tests: `TestTwoIssuesForOneSceneAreAnError`, `TestNoIssueForOneSceneIsAnError`, `TestOpeningTheDayDoesNothingWhenTheGameMovedOn`, and helpers `CommittedDayOne`, `WriteSecondIssue`) and `src/OcuRush/Test/AdvanceDouble.cls` (`OpenDay`, a public call of `MarkOpen`). The declared `Test*` count rises by 5 (226 to 231).
- mutation: DW-70, the issue count check in `Raise` as `< 1` in place of `'= 1` → `TestTwoIssuesForOneSceneAreAnError` red (the day is opened with the first of two issues).
- mutation: DW-70, the same check as `> 1` → `TestNoIssueForOneSceneIsAnError` red (`<INVALID OREF>` in place of the error that names the scene and 0 issues).
- mutation: DW-71, `(tGame.Status = "raising")` removed from `MarkOpen`'s guard → `TestOpeningTheDayDoesNothingWhenTheGameMovedOn` red (an open day's raising scene is raised).
- mutation: DW-71, `(tGame.Day = day)` removed from the guard → `TestOpeningTheDayDoesNothingWhenTheGameMovedOn` red ("another day: no row changed").
- mutation: DW-71, `(Run() = run)` removed from the guard → `TestOpeningTheDayDoesNothingWhenTheGameMovedOn` red ("another run: no row changed").
- mutation: AC 7 / DW-59, `WorldLock.Held` as "any owner" in place of `$Job` → `TestAnotherProcessHoldingTheLockRefusesTake` red.
- mutation: DW-59, `WorldLock.Take`'s wait `:(..#SECONDS)` as `:1` → `TestAnotherProcessHoldingTheLockRefusesTake` red (waited 1.01 s).
- mutation: DW-59, `WorldLock.Release` as a bare `Lock` (releases every hold) → `TestTheLockIsHeldFromTakeUntilItsRelease` red ("after one release of two it is still held").

**Code review (2026-12-04).** Each mutation was loaded into `ocr-2-4c-cr` from a scratchpad copy and observed red, then the repo file was loaded again. The md5 of every mutated file, `git status --short` and `git diff --stat` were unchanged. The declared `Test*` count rises by 2 (231 to 233): `TestASceneWhoseIssueCannotBeReadStaysRaised` and `TestARefusalUnderTheLockReachesTheSummary`.
- mutation: AC 1, `InsertEvent` writing the logical date minus 1 → `TestAnAdvanceRaisesTheDaysIssue` red (the event row's `gameDate`). `TestTheSameDayGivesTheSameEventInTwoGames` alone cannot show it.
- mutation: matrix row 2, `daysLeft` one too many in `Expiry.Detect` → `TestTheSeasonEndsAfterItsLastDay` red (each day's lead lot).
- mutation: `Settle` without `If tHttp '= 404 $$$ThrowStatus(tSC)` (every read error counts as gone) → `TestASceneWhoseIssueCannotBeReadStaysRaised` red.
- mutation: `Advance` without `Set summary.refusal = tRefusal` → `TestARefusalUnderTheLockReachesTheSummary` red.
- mutation: `Advance` setting `summary.day` before phase 1 → `TestARefusalUnderTheLockReachesTheSummary` red (the summary names a day).
- mutation: `Advance` returning after phase 2 of a raising day → `TestAnAdvanceFinishesADayLeftRaising` red, on its day-2 assertion only.
- mutation: AC 7, an unsigned `Lock ^OcuRush.Lock("world"):1` in a method of `Engine.Scenes` → `Test.Reset:TestNoCallToTheProductRunsUnderTheWorldLock` red (the earlier `[-+]` pattern passed it).
- mutation: AC 7, `Product.World.InsertEvent` renamed `InsertEvents` → `Test.ProductMemberMap:TestEveryMovedMemberLivesInItsConcernClass` red and `Test.World:TestNoProductReadRunsUnderTheLock` red.
- mutation: AC 7, `InsertEvent`'s doc without "Exception (e)" → `Test.Boundary:TestRealTreeHasNoFindings` red.
- mutation: `Events` returning before it makes `events` when there is no candidate → `TestTheDaysEventsAreCappedAndEachHasAScene` red (the sentinel stays).

**Shared surfaces:**
- `Engine.World` (`Plan`'s new output; `LOCKNAME`/`HoldsLock` removed);
- `Engine.Reset` (`SyncCubes` public, `LOCKSECONDS` gone);
- `Product.World`'s member list (`Test.World`);
- `ProductMemberMap`'s map and totals;
- `Test.Reset`'s lock scan (accessor forms, region count);
- `Test.Clock`'s `Allowed`;
- `Test.Boundary`'s real-tree scan (one new (e) method);
- `Test.ResetRegistry`'s (e) count;
- `Test.Gateway`'s no-duplicate-name check (`GetRecord`, `StartAnalysis`);
- the `Store` tables `ClearStore` clears;
- `Store.Game.Status` values;
- the call log;
- the declared `Test*` count.

The implement stage searches `src/OcuRush/Test` and `ci/` for each and updates every assertion of the old shape. Every test added or changed passes on a fresh environment, in either order.

**Manual checks:**
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-4c-*`.
- `git ls-files '*.csv'` lists nothing new.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** `Engine.Advance` (the two-phase advance with the day order, refusals, `Events`, `Commit`, `Raise`, `Settle`), `Engine.Expiry`, `Engine.Scenes`, `Engine.WorldLock` (DW-59), `Store.Scene`, the (e) write `Product.World.InsertEvent`, the REST `Dataset.GetRecord` and `Issues.StartAnalysis`; `World.Plan` returns the stock after, `Reset.SyncCubes` is public; DW-67 is refused under the lock in `Commit`.

**Files changed.**
- New: `src/OcuRush/Engine/{Advance,Expiry,Scenes,WorldLock}.cls`, `src/OcuRush/Store/Scene.cls`, `src/OcuRush/Test/{Advance,AdvanceRule,AdvanceDouble,AdvanceStepDouble}.cls`.
- Changed: `Engine/{Reset,World}.cls`, `Product/{World,Dataset,Issues}.cls`, `Store/Game.cls`, `Test/{Clock,Issues,ProductMemberMap,Reset,World}.cls`, `docs/handoff/platform-facts.md`.

**Review.** 40 findings (Blind Hunter, Edge Case Hunter, Verification Gap, Intent Alignment). Patched: 7 groups P1-P7 (the `Advance()` rerun of a `raising` day, three `Settle` branches, the `no-game` and run-mismatch refusals, the rollback test's second part, the vocabulary count, `InsertEvent` on an impossible date, two doc and comment corrections) — patched counts: medium 4, low 6. Deferred (frontmatter `deferred:`): phase 2 not serialized against a second advance or a reset, the one-issue-per-scene error untested, `MarkOpen`'s moved-on guard unpinned. Rejected with reasons: see `## Review Triage Log`.

**Verification.** All touched test classes passed on `ocr-2-4c-dev` (removed). The lead ran `gate.sh shell` (PASS, 33 checks), `unit` (PASS, 226 passed, 226 declared: 206 + 14 + 6 review-patch tests) and `install` (PASS). The mutation lines of `## Verification` were observed red and restored byte-identical. No `ocr-*` container, volume or network remains. AC 8's "206 + 14" in the intent block is read as the count before the review patches.

**Follow-up review recommended: true.** Four medium findings were patched in one pass; the new `Settle` tests (a product `workflow` patch, a deleted issue, a shifted `RaisedAt`) and `TestAnAdvanceFinishesADayLeftRaising` have only their own mutations as evidence, and the three deferred concurrency items are unverified.

**Residual risks.** Phase 2 is not serialized (deferred, medium unverified); a scene whose issue left `open` stays `raised` and blocks the day until 2.6 adds applied; the lead owns the DW-59 trailer and the two suggested spine edits.
