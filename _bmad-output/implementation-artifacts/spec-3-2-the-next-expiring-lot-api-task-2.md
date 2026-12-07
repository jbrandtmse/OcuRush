---
title: 'Story 3.2: The next-expiring-lot API (task 2)'
type: 'feature'
created: '2026-12-05'
status: 'done'
baseline_revision: '1a3b098571ef33d76cf103a172b871b2777aa9cd'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/docs/api.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** Task 2 asks for an API that takes an item and returns the in-stock lot that expires next, skipping expired lots and lots that expire too soon to ship. The engine already has the rule (`OcuRush.Engine.Lots.Good`, which packing uses), but no route serves it, so a judge cannot call it.

**Approach:** Add the public route `GET /ocurush/api/lots/next/<itemId>?asOf=<date>&minDays=<days>` to `OcuRush.Api.Game`. The route checks its input, then calls a new `Turn` action. That action holds the engine role for the one call and takes no turn lock. It calls a new `Lots.NextInStock`, which resolves the default `asOf`, reads the stock through the gateway and takes the first lot of `Lots.Good` through a new pure `Lots.Next`. The answer is `200` with the lot, or `404` with a plain message. A real-HTTP test compares every item at day 0 with the reference computed from the kit's file, and checks the answers again after the first and second advances.

## Boundaries & Constraints

**Always:**
- AD-14: one rule. `Lots.Next` is the head of `Lots.Good` and has no rule of its own. Packing keeps `Lots.Good`. 3.2b's expiry scene will call `Lots.Next`.
- AD-9: the route is public and needs no seat. Errors are `{"error":{"code","message"}}` with the status `RefusalStatus` gives.
- AD-1: the stock is read through `Product.Dataset.ListRecords("productinventories", …, 1000, {run, day})`, the documented data API. There is no new gateway method or letter.
- AD-13: the engine role is held for the one call, and the roles after the call equal the roles before. `OcuRushPlayer` is unchanged. There is no new grant.
- AD-19: the default `asOf` is `Engine.Clock.Today()`, else the active season's `dayZero`. Nothing reads the real clock.
- Input is checked before any engine or product call. A refused input writes nothing.
- Assertion messages carry codes, uids and counts only. Credentials are checked only through `Gateway.SecretIn`.
- Extend the siblings named under Design Notes; do not copy them.

**Never:**
- A product write, a game-state write, a store row other than the gateway's call-log row, or an engine-log row for a refusal.
- The turn lock or the world lock on this route. A REST call under the world lock.
- A change to packing, `Lots.Good`, the expiry detector, the composer, scenes, verbs or content (3.2b). DW-126's text (3.2b).
- A new web application, role, grant, gateway method, letter, registry entry, KPI or stored field.
- A change to `tests/contract/state-shape.json`, to the state, or to any number the PRD or epics state as a target.

## I/O & Edge-Case Matrix

All requests are unauthenticated `GET`s under `/ocurush/api` on `fixture-3day`. Day 0 is 2026-12-11.

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Default | Day 0, `/lots/next/PART010` | `200 {"itemId":"PART010","asOf":"2026-12-11","minDays":21,"lot":{"uid":"6742eed0-28ce-41d8-9e13-4f691b079fe2","productId":"PART010","siteLocationId":"LOC-WARE-001","quantity":1804,"expirationDate":"2027-01-03T11:24:00Z","daysLeft":23}}` | none |
| Explicit | `?asOf=2026-12-11&minDays=21` | The same body | none |
| minDays 0 | `?asOf=2026-12-11&minDays=0` | The lot the kit reference gives for 2026-11-20 at 21 days (the same rule): `PART010` → `a57fa712…`, 1 day left | none |
| Empty values | `?asOf=&minDays=` | Same as left out | none |
| After an advance | Day 1 or day 2, no `asOf` | `asOf` = that day's game date. The lot is the next good lot of the stock now. | none |
| Old asOf after an advance | Day 1, `?asOf=2026-12-11` | The rule at 2026-12-11 over the stock now | none |
| No good lot | `?asOf=2099-12-31` (any item) | `404 not-found` "No lot of this item in stock expires more than minDays days after the asOf date." | One call-log row; nothing logged |
| Unknown item | `/lots/next/NOSUCH`, `/lots/next/part010` | The same 404 (ids match exactly) | as above |
| Bad item id | 51 characters; `PART%20001` | `400 bad-request` "The item id must be 1 to 50 letters, digits, dots, hyphens or underscores." | No engine call; no row |
| Bad asOf | `2026-02-30`, `2026-12-1`, `20261211`, `1999-12-31`, `2100-01-01`, `abc` | `400 bad-request` "The asOf date must be a real date written YYYY-MM-DD, from 2000-01-01 to 2099-12-31." | No engine call; no row |
| asOf at the bounds | `2000-01-01`, `2099-12-31` | Accepted: `200` or `404` | none |
| Bad minDays | `-1`, `366`, `1.5`, `21x`, `abc` | `400 bad-request` "The minDays value must be a whole number of days from 0 to 365." | No engine call; no row |
| minDays at the bounds | `0`, `365` | Accepted | none |
| Several faults | A bad item id and a bad asOf | The item-id message (checked first, then asOf, then minDays) | as above |
| Reset in progress | The game row is `resetting` | `409 reset-in-progress` with the existing words | No stock read |
| No game, no season | No game row, no active season, no `asOf` | `409 no-game` "There is no game yet." | No stock read |
| Turn held | Another process holds the turn lock | `200` with no wait for the lock | none |
| Unexpected failure | The answer throws | `500 server-error`, plain words. One `failure` row from `Turn:failed` with subject `GET /lots/next/:itemId`. | as the other routes |
| Wrong path or method | `GET /lots/next`, `GET /lots/next/PART010/x`; `POST` or `DELETE /lots/next/PART010` | `404` "There is no such route."; `405` `method-not-allowed` | as today |

</intent-contract>

## Code Map

- `src/OcuRush/Engine/Lots.cls` (52 lines). `Good` (l.18-50) and `MINDAYS` stay as they are. Add:
  - `Next(lots, item, asOf, minDays = {..#MINDAYS}) As %DynamicObject`, pure: `Good(lots, item, asOf, minDays).%Get(0)`, or "" when there is none (no location filter).
  - `NextInStock(itemId, asOf, minDays, Output answer As %DynamicObject, Output code As %String, Output text As %String) As %Status`:
    1. A `minDays` of "" means `MINDAYS`. If `asOf` is "", use `Clock.Today()`. If that is "", use `Season.Active.Copy(.s)` → `s.dayZero`. With no active season, `code` = `no-game` and `text` = "There is no game yet.", and nothing is read.
    2. Read the stock with `Product.Dataset.ListRecords("productinventories", .tStock, 1000, tContext)`. `tContext` is `{"run": Reset.Run()}`, plus `"day"` from the game row when there is one (`World.Plan` l.64 is the model).
    3. Call `Next`. With no lot, `code` = `not-found` and `text` is the `NOLOTTEXT` parameter.
    4. Otherwise `answer` = `{itemId, asOf, minDays (number), lot: {uid, productId, siteLocationId, quantity (+), expirationDate (as the product gives it), daysLeft}}`. `daysLeft` = `$ZDateH` of the expiry's first 10 characters − `$ZDateH(asOf, 3)`.

    A read failure is an error status.
  - Rewrite the class doc. `Good` and `Next` are pure. `NextInStock` reads the stock through the gateway, and is the one function the route serves.
- `src/OcuRush/Engine/Turn.cls`:
  - New `NextLot(itemId, asOf, minDays, Output reply)` → `Serve("nextlot", .reply, {itemId, asOf, minDays})`.
  - `Serve` l.80-147:
    - `nextlot` takes no turn: extend the `failed` guard at l.89 and l.93, so `tTaken` stays 0.
    - The reset check at l.96 applies to it.
    - It calls `Lots.NextInStock`. A non-empty code becomes `reply.refusal`/`message`, with an error status as `state` does at l.105-107. Otherwise `reply.nextLot` = the answer.
  - The reply gains the key `nextLot` (""). Update the class doc l.1-17 and the `Serve` doc l.70-79: a public read that takes no turn.
- `src/OcuRush/Api/Game.cls`:
  - UrlMap l.35-42: add `<Route Url="/lots/next/:itemId" Method="GET" Call="NextLot"/>` before `/(.*)`.
  - New `NextLot(itemId)`, shaped like `State` l.80-89:
    1. Read `%request.Get("asOf")` and `%request.Get("minDays")`.
    2. If `..LotQuery(itemId, .tAsOf, .tMinDays, .tText)` fails, `Return ..Fail(..#HTTP400BADREQUEST, "bad-request", tText)`.
    3. Otherwise `Turn.NextLot` → `..Answer(tSC, tReply, tReply.nextLot)`.
    4. The `Catch` calls `Turn.Failed("GET /lots/next/:itemId", …)`.
  - New pure `LotQuery(itemId, ByRef asOf, ByRef minDays, Output message) As %Boolean`. It checks, in this order:
    - the item id: `?1.50(1AN,1"-",1"_",1".")`;
    - `asOf`, unless it is "": `?4N1"-"2N1"-"2N`, `$ZDateH(asOf, 3, , , , , , , "")` is not "", the date round-trips through `$ZDate(…, 3)`, and it lies between the `ASOFFIRST` and `ASOFLAST` parameters;
    - `minDays`: "" becomes `Lots.#MINDAYS`; otherwise `?1.3N` with `+minDays` ≤ the `MINDAYSMOST` parameter (365), canonicalized with `+`.

    The three messages are parameters: `ITEMTEXT`, `ASOFTEXT`, `MINDAYSTEXT`.
  - Update the class doc's route list and refusal list (l.1-19).
- `docs/api.md`: the text under Design Notes.
- `src/OcuRush/Test/FailingGame.cls` UrlMap: add the lots route.
- `src/OcuRush/Test/PlayerProbe.cls`: add `GET /engine/lots/:itemId` → `EngineCall("NextLot", .tReply, itemId, "", "")`, plus `uid` (the `nextLot.lot.uid`, or ""), shaped like `EngineState` l.120-127. Add it to the class doc's route list.
- `src/OcuRush/Test/Routes.cls`:
  - `TestAThrowingRouteIsLoggedWithItsRoute` l.304-322: a fifth route, `GET /lots/next/:itemId` at location `/lots/next/PART010`.
  - `TestRoutesWaitTheirTurn` l.117-147: while the turn is held, `GET /lots/next/PART010` answers 200 in under 4500 ms.
  - l.433 pairs: add `GET /lots/next|404`, `GET /lots/next/PART010/x|404`, `POST /lots/next/PART010|405`, `DELETE /lots/next/PART010|405`.
  - Update the docs of all three.
- `src/OcuRush/Test/WorldRule.cls`: add a test beside `TestGoodLotsComeInExpiryOrder` l.36, reusing its `Lot`/`Uids` helpers.
- **New** `src/OcuRush/Test/NextLot.cls`. It extends `Test.ApiCase` (real HTTP, unauthenticated; each test resets).
- Read-only:
  - `Test/SeasonActivation.cls`: `Reference(path, dayZero)` l.122 (Python, the kit file) and `Figures(rows, zero)` l.214 (ObjectScript, product rows). Both are called as they are.
  - `Test/ApiCase.cls`: `CallRows`, `LastCall`, `Get`, `AdvanceDay`, `ReadUntilScenes`, `ReadUntilApplied`, `Choose`.
  - `Engine/World.cls` `Draw` l.480 (packing through `Good`); `Engine/Expiry.cls` (uses `Good`; 3.2b's).
  - `Engine/Clock.cls`; `Season/Active.cls` `Copy`; `Engine/Reset.cls` `InProgress` l.60 and `Run`.
  - `Product/Dataset.cls` `ListRecords` l.84; `Product/Security.cls`; `Test/WebApps.cls` (unchanged privilege list).

## Tasks & Acceptance

**Execution** (in this order):
1. Measure first, on `ocr-3-2-dev`, and record the results under Design Notes. Each item is an inference until it is measured. If one is false, adapt the code and tests, and record it under Spec Change Log.
   - (a) The data API's kit lots carry `expirationDate` as `YYYY-MM-DDTHH:MM:SSZ` and `quantity` as a whole number. The matrix's PART010 example holds.
   - (b) CSP passes `%20` in `:itemId` decoded or raw. Either way it gives 400.
   - (c) The time of a warm `GET /lots/next/PART010` (ms), for the record.
2. `Engine/Lots.cls` -- `Next`, `NextInStock` -- AC 1, 2, 3, 7.
3. `Engine/Turn.cls` -- action `nextlot` -- AC 3, 5.
4. `Api/Game.cls` -- the route, `NextLot`, `LotQuery` -- AC 1, 4, 6.
5. `docs/api.md` -- exactly the ruled text -- AC 8.
6. Tests. 5 new `Test*` methods: 464 → 469.
   - `WorldRule:TestTheNextLotIsTheFirstGoodLot`: on inline lots, `Next` equals `Good(...).%Get(0)` for several dates and `minDays` values (0 and 21). It ignores location. It gives "" for a part with no good lot and for `[]`.
   - `NextLot:TestAtDayZeroEachItemsLotIsTheKitsReference` (AC 1). For each of the 16 items of `SeasonActivation.Reference(Kit.KitDir() _ "productInventory.csv", dayZero).next`:
     - the default answer is 200. `asOf` is "2026-12-11", `minDays` is 21 and `lot.uid` is the reference's.
     - `productId`, `siteLocationId`, `quantity` and `expirationDate` equal the record read through `Dataset.GetRecord`, and `daysLeft` follows from them.
     - `?asOf=2026-12-11&minDays=21` gives the same body text.
     - `?asOf=2026-12-11&minDays=0` gives `Reference(…, "2026-11-20").next`'s uid.

     The call log holds one `GET` row of the run and day 0 per answered request (`CallRows`). The answer count is 48.
   - `NextLot:TestTheAnswerFollowsTheGameDateAcrossAdvances` (AC 2). `AdvanceDay`, then `ReadUntilScenes`. For every item, the default answer's `asOf` is the game date (2026-12-14), and `lot.uid` = `SeasonActivation.Figures(<productinventories read now>, "2026-12-14").next`. `?asOf=2026-12-11` follows `Figures(…, "2026-12-11")`. Then choose option A of each day-1 scene until it is `applied`, advance to day 2 and `ReadUntilScenes`. The same holds at 2026-12-15. The `asOf` field and the independent `Figures` comparison are the pins: the test asserts no lot uid from the kit's planning figures, because packing and landings move the stock.
   - `NextLot:TestBadInputIsRefusedAndNoGoodLotIsNotFound` (AC 3, 4). It covers every Matrix row from "No good lot" to "Several faults", each with its exact status and body. The 400s add no call-log row (`LastCall()` unchanged) and none sets a cookie. Then the game is left `resetting` with `Test.ResetDouble`, as `Routes:TestNewGameRouteRecoversAStoppedReset` does: the route answers `409 reset-in-progress` and reads nothing. Then the "no game" rows (AC 2's fallback and the no-game refusal), in this order:
     1. `DELETE FROM OcuRush_Store.Game`, our own store table, which `Reset` recreates.
     2. The default answer for `PART010` is 200, with `asOf` = the season's `dayZero` (2026-12-11).
     3. `Kill ^OcuRush.Season`, as `Routes:TestAnUnexpectedErrorIsAPlainServerError` does.
     4. With no `asOf`, the answer is `409 no-game` "There is no game yet." with no call-log row. With `asOf=2026-12-11`, it is 200.

     `GameCase.OnAfterOneTest` puts the season record back and resets, which recreates the game row.
   - `NextLot:TestTheRouteReadsThroughTheEngineForThatCallOnly` (AC 5), through the probe app with `PlayerProbe`:
     - `uid` is the reference's for `PART010`;
     - before the call, the request holds the player role and not the engine role;
     - its roles after the call equal its roles before;
     - after the call it can neither write the product's database nor read the credentials;
     - the player role is still exactly `%DB_SC:R`.

     The fingerprint (`Snapshot.Fingerprint`) and `..State()` are equal before and after 5 default requests.
   - The `Routes` extensions of the Code Map (AC 5, 6).
7. Hermeticity, the gates and the mutations (Verification).

**Acceptance Criteria:**
- AC 1 (Story AC; AD-4 day 0; AD-14; Rule 3; the Integration AC). Given day 0 of `fixture-3day`, when `GET /ocurush/api/lots/next/<item>` is called over real HTTP with no credentials for each of the kit's 16 items, then:
  - each answers 200 with `asOf` 2026-12-11 and `minDays` 21;
  - its lot is the one the kit-file reference names;
  - its fields are the product's.

  (`NextLot:TestAtDayZero…`)
- AC 2 (Story AC: `asOf` defaults to the game date; Rule 3 after advances). Given day 1 and day 2, when each item is asked with no `asOf`, then `asOf` is the game date and the lot is the next good lot of the current stock, computed independently. An explicit `asOf` overrides the default. (`NextLot:TestTheAnswerFollows…`)
- AC 3 (Story AC: 404). Given an item with no good lot, or an unknown one, when it is asked, then the answer is `404 not-found` with the ruled message. A reset in progress answers `409`. (`NextLot:TestBadInput…`)
- AC 4 (security posture: input). Given bad input, when it is sent, then it answers `400 bad-request` with the ruled message for the first bad field, before any engine or product call, and writes nothing. The bounds are accepted. (`NextLot:TestBadInput…`)
- AC 5 (AD-13; reads only; no lock). Given the unprivileged web user, when the route is called, then:
  - the roles after the call equal the roles before;
  - no product row, fingerprint figure or game row changes;
  - while another process holds the turn, it answers 200 without waiting.

  `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` passes unchanged. (`NextLot:TestTheRouteReads…`, `Routes:TestRoutesWaitTheirTurn`, `WebApps`)
- AC 6 (route failures). Given the route throws, when it is called, then it answers the plain 500 and one `Turn:failed` row whose subject is `GET /lots/next/:itemId`. The wrong paths and methods answer 404/405. (`Routes`)
- AC 7 (AD-14: one function). Given any lots, when `Lots.Next` is called, then it equals the head of `Lots.Good`. `World.Draw` still packs through `Lots.Good`. (`WorldRule:TestTheNextLot…`, `WorldRule:TestGoodLotsComeInExpiryOrder`)
- AC 8 (AD-1, AD-7, AD-19; docs). Given the story's tree on fresh `ocr-3-2-*` stacks, when the unit gate (`Boundary` and `Clock` included), the shell suite and `ci/content-gate.sh <stack> fixture-3day` run, then all pass. `playthrough.json` is restored byte for byte, because only its timings change. `docs/api.md` holds the ruled section.

### Review Findings

Code review 2026-12-05 (full mode; layers Blind Hunter, Edge Case Hunter, Verification Gap, Acceptance Auditor, all at the session's model; 27 findings, plus one from the review lead). Fields: severity, fix-risk, footprint, spec-status.

- [x] [Review][Patch] `minDays` written in non-ASCII digits (Arabic-Indic, fullwidth) passed `?1.3N` and was answered 200 with `minDays` 0 instead of 400 (AC 4; measured over HTTP on `ocr-3-2-dev`): `LotQuery` now takes ASCII digits only; two rows added to `TestBadInput...` [src/OcuRush/Api/Game.cls:179] -- med, fix-risk low, in-story, clear.
- [x] [Review][Patch] Every public read landed in each scene's `real.dayCalls` of the seated player's state (the read was logged with run and day). That breaks 2.5b's ruled convention "reads do not grow the lists" (the state's own reads carry `{run}` only), and the state answer grew by one row per scene for each public read. This was the Contest Planner's question. `NextInStock` now logs the read with the run alone. That needs no stored field. U-52's "one call-log row per answered request" holds, and so does `docs/api.md` ("recorded in the game's call log, which a new game clears"). The Code Map's "plus `day`" (Task 2, step 2) is superseded by this patch. `NextLot` pins it with `StockReads` (`48|0`, `32|0`, `5|5`) [src/OcuRush/Engine/Lots.cls:92] -- med, fix-risk low, in-story, clear (the lead's brief: build if cheap and in-story).
- [x] [Review][Patch] AC 4 "the bounds are accepted" had no pin for the item id: no accepted id of 50 characters or with `.`, `-` or `_` was ever sent. Rows `P.A-R_T` + 43 digits (50) and `a.b-c_d` now answer 404 with one call-log row [src/OcuRush/Test/NextLot.cls:226] -- med, fix-risk low, in-story, clear.
- [x] [Review][Patch] Shell checks that could not fail: the 500 grep matched 6 copies in `Game.cls`, and the 404/405 words were hard-coded. The grep is now scoped to `NextLot`'s body, the words are read from `Game.cls`, and the stale `test_body_has` comment is fixed [tests/ci/api-docs.test.sh:59] -- low, fix-risk low, in-story, clear.
- [x] [Review][Patch] "no call log row holds a 400" could not fail (the route's product read never carries the input). Removed; `Expect`'s `rows = 0` is the pin [src/OcuRush/Test/NextLot.cls:250] -- low, fix-risk low, in-story, clear.
- [x] [Review][Patch] QA's `StoreCounts` message claimed "added or removed", but at day 0 only additions, and the game row's removal, can be seen. The message and doc now say so. The call-log count is tightened to `5|5` (run, no day, no event uid) [src/OcuRush/Test/NextLot.cls:294] -- low, fix-risk low, in-story, clear.
- [x] [Review][Patch] The `docs/api.md` example was pinned to nothing live. `NextLot.EXAMPLE` now holds it: the day-0 `PART010` answer must equal it over HTTP, and the shell test checks that the document's example equals it [src/OcuRush/Test/NextLot.cls:29] -- low, fix-risk low, in-story, clear.
- [x] [Review][Patch] After an advance only `uid`, `asOf` and `daysLeft` were checked. `AssertAnswers` now compares each 200 answer's product id, location, quantity and expiry with the stock row it read [src/OcuRush/Test/NextLot.cls:136] -- low, fix-risk low, in-story, clear.
- [x] [Review][Patch] `NextInStock` read the game row twice (`Clock.Today()`, then `Store.Game.Current()` for the call day). An advance in between could date an answer to day N and file its row under day N+1. The second read is gone with the run-only context [src/OcuRush/Engine/Lots.cls:92] -- low, fix-risk low, in-story, clear.
- [x] [Review][Patch] `Lots.NOGAMETEXT` copied `State.NOGAMETEXT` (Rule 2). It now uses `##class(OcuRush.Engine.State).#NOGAMETEXT`, as `Choice` does, and the shell test reads the words from `State.cls` [src/OcuRush/Engine/Lots.cls:89] -- low, fix-risk low, in-story, clear.
- [x] [Review][Patch] A failed `nextlot` read was logged with an empty subject. `Serve` now names the item id, which is checked to 1 to 50 safe characters [src/OcuRush/Engine/Turn.cls:165] -- low, fix-risk low, in-story, clear.
- [x] [Review][Patch] Missing `mutation:` lines (Rule 19): QA's AC 5 call-log assertions, AC 8 now that `tests/ci/api-docs.test.sh` exists, and each pin above. Recorded under Verification, "Recorded by the code review" -- low, fix-risk low, in-story, clear.
- [x] [Review][Defer] No cap on parallel public reads: each runs a 1000-row product read with no limit [src/OcuRush/Engine/Turn.cls:101] -- deferred: same root cause as DW-127 (rate limit, call-log cap; routed to `8-2-the-demo-profile-runs-unattended`, ruling U-52); occurrence appended. Residual noted there: `CallLog` has no Run/Day index, so `State.Calls` scans it. An index is stored data, so that call is the lead's -- med, fix-risk low, out-of-footprint (8.2), clear.

Rejected (closed at review time):
- Decision, resolved by best judgment as `wontfix-accepted` (ruled public text, U-52; a wording change is the lead's): the lock-free read can see a step or a reset partway (IRIS SQL reads uncommitted rows; `Serve` checks `InProgress()` once), but the ruled sentence names only "just before or just after" an advance's step (Edge 3, Acceptance 2). Reopen if an answer is observed showing a partly applied step or partly restored stock, or if the lead rewords the sentence. Low.
- Decision, resolved as `wontfix-accepted` (ruled text): the 400 words say "letters" while the check takes ASCII letters only, since the review pass's guard (Blind 3). Reopen if a season's item id holds a non-ASCII letter. Low.
- Decision, resolved as `wontfix-accepted` (ruled text): `docs/api.md` does not say that other or misspelled query parameters (`asof`, `mindays`) are ignored. The implement triage's "Edge 5" rejection rested on a sentence that is in the spec's posture, not in the document (Blind 4). The answer echoes `asOf` and `minDays`. Reopen if a judge reports a misspelled parameter answered with the defaults. Low.
- `false`: under gawk or mawk `index($3, "")` returns 0, so the 405 check would fail on Linux (Edge 6, Verification "other"). Measured `1` on GNU Awk 5.2.1, on mawk and on macOS awk.
- `low`: unguarded `tShort.lot.uid` / `tBody.asOf` reads can raise `<INVALID OREF>` and skip later checks (Edge 5). This happens only after a check has already failed, so the test is red anyway; the fix adds guards.
- `low`, spec-bound (`by-design`): `minDays=0021` is refused, because the Code Map rules `?1.3N` (Edge 7).
- `low`, re-litigation with no new evidence: a fractional product quantity (Edge 8; implement triage measured 120 of 120 whole).
- `low`, spec-bound (`by-design`; AC 7 pins "no location filter"): `Next` takes the head across locations while `World.Draw` packs per location (Edge 9). `wontfix-theoretical` today: the kit has one location. It becomes real with a season whose stock spans 2 or more locations.
- `low`, `wontfix-theoretical`: a reset that clears the call log during a lock-free read leaves one row of the old run (Acceptance 3). `State.Calls` filters by run, and the fingerprint ignores the call log. It becomes real if a check asserts an empty call log after a reset while public reads run.
- `low`: no `mutation:` line for AC 6's 404/405 pairs (Verification). AC 6 already has a recorded mutation on its pinning test (one per AC); the implement triage rejected this too.

## Spec Change Log

- Implement pass: Task 1 (a) measured the example's `expirationDate` (`2027-01-03T11:24:00Z`) and `quantity` (`1804`, a whole number) as written; the example and the ruled public text are unchanged.
- Implement pass: `NextLot` extends `Test.SupplierSceneCase` (itself an `ApiCase`) to reuse its `Advance`, `ChooseDay`, `WaitApplied` and the wait for the product's confirmations before the reset, instead of copying them (Rule 2).

## Review Triage Log

### 2026-12-05 - Review pass
- verdicts: 19 findings - high 0, medium 1, low 17, false 1, maybe-false 0 (rows that name several findings share one claim and one verdict; the intent-alignment layer reported no finding, only a description of the readings)
- findings:
  - `[low]` `reject` Blind 1: the `$ZDate` round-trip clause of `LotQuery` can never decide - the clause is the spec's own Code Map text and the implement pass recorded a replacement mutation that does pin the real-date check; removing it is a spec change.
  - `[low]` `reject` Blind 2: no test makes the product read fail - the failure path is the generic one of `Serve` (error status with no refusal, logged by `Serve`), shared with `state`; no realistic user-reachable difference.
  - `[low]` `reject` Blind 3: one full-stock read and one call-log row per request, 1000-row page - the missing limit is DW-127 (8.2) by ruling U-52; the page is the same size `World.Plan` reads.
  - `[low]` `reject` Blind 4, Edge 1, Edge 2: a reset or advance landing during the lock-free read - ruled posture (no lock, reads only; `docs/api.md` ruled text already says the answer may show the stock just before or after a step); the answer is then at worst a stale read, never a write.
  - `[low]` `reject` Blind 5, Blind 6: `docs/api.md` omissions and wording of the good-lot rule - the text is ruled (U-52) word for word; any change goes to the lead.
  - `[false]` `reject` Blind 7: the test kills the season and the game row with no restore - `GameCase.OnAfterOneTest` puts the season record back and resets (Verification gap layer read it; the spec's Task 6 says so).
  - `[low]` `patch` Blind 8 (second half), Edge 3: the item-id pattern `1AN` accepts non-ASCII letters (probed read-only on the slot: `PART` plus U+00E9 matches, and `$ZCVT(...,"O","UTF8")` is longer) - fixed: `LotQuery` also refuses an id whose UTF-8 length differs from its length; row `/lots/next/PART%C3%A9` added to `NextLot:TestBadInput...`; mutation recorded.
  - `[low]` `reject` Blind 8 (first half): `ByRef asOf` is never changed - the signature is the spec's own Code Map text; harmless.
  - `[low]` `reject` Edge 4: a fractional product quantity is passed on - the product's stock quantities are whole numbers (measured 120 of 120); no reachable case.
  - `[low]` `reject` Edge 5: a repeated `asOf` or `minDays` takes one value - `docs/api.md` says other query parameters are ignored; no harm and no path to a wrong write.
  - `[medium]` `patch` Verification gap 1: `daysLeft` was asserted only at day 0 - fixed: `NextLot.AssertAnswers` checks `daysLeft` of every 200 answer against its own `asOf` and expiry (default and explicit `asOf`, days 1 and 2); mutation recorded.
  - `[low]` `patch` Verification gap 2: the call-log day of a read was asserted only at day 0 - fixed: `TestTheAnswerFollowsTheGameDateAcrossAdvances` asserts at least 32 rows under day 1 and none added under day 0; mutation recorded.
  - `[low]` `patch` Verification gap 3 (AC 3 reset-in-progress): no mutation line for the 409 - recorded below.
  - `[low]` `reject` Verification gap 3 (AC 4 order, AC 5 write, AC 6 pairs, AC 7, AC 8): each AC already carries a recorded mutation on its pinning test; the sub-claims named are covered by those tests, and AC 8 has no test by nature (a gate and a manual check).
  - `[low]` `patch` Verification gap 4: no final engine-log assertion after the no-game stage - fixed: one `LogRows().%Size() = 0` assertion at the end of `TestBadInput...`.
  - `[low]` `reject` Verification gap 5: the round-trip clause cannot be pinned - same root cause as Blind 1.
  - `[low]` `reject` Verification gap 6: `tDiffer > 0` depends on kit content - intended; it proves the game date moves the answer, and the kit is pinned by `KitManifest`.

## Design Notes

### Public text and security posture: for the lead's ruling (veto window; planned in full, and built as written unless vetoed)

**1. The answer.** `200` returns `{"itemId", "asOf", "minDays", "lot": {"uid", "productId", "siteLocationId", "quantity", "expirationDate", "daysLeft"}}`. The lot keys are the product's own names, so a judge can match them against the product's data API.

**2. The messages.** Each is the `message` of `{"error":{"code","message"}}`:
- `400 bad-request`, item id: "The item id must be 1 to 50 letters, digits, dots, hyphens or underscores."
- `400 bad-request`, asOf: "The asOf date must be a real date written YYYY-MM-DD, from 2000-01-01 to 2099-12-31."
- `400 bad-request`, minDays: "The minDays value must be a whole number of days from 0 to 365."
- `404 not-found`: "No lot of this item in stock expires more than minDays days after the asOf date."
- These existing words are reused unchanged: `409 reset-in-progress` "The game is being reset; try again when the reset has finished.", `409 no-game` "There is no game yet.", `500 server-error` "The server could not answer.", and the existing 404/405 route words.

**3. Security posture.**
- *What it exposes.* For one item, it exposes one lot: its uid, item id, location id, units in stock, expiry time and days left. It also gives the `asOf` and `minDays` it used. With no `asOf`, it reveals the current game date. The data is the supplied public kit plus the game's own `OCR-` lots. These are the stock of the seated player's game, which AD-9 and the architecture review intend ("it reads the seated game's world, which is the point of the demo"). There is no seat, no credential, no engine text and no product error text.
- *Validation.* The item id must be 1 to 50 of `[A-Za-z0-9._-]`. `asOf` must be a real calendar date `YYYY-MM-DD` from 2000-01-01 to 2099-12-31, or be absent or empty. `minDays` must be a whole number from 0 to 365, or be absent or empty. Fields are checked in that order, and the first bad one answers `400` before any engine or product call. Other query parameters are ignored. The item id never reaches a product path or a filter: it is compared in memory, exactly.
- *Reads only.* The route changes no product row and no game state. It writes only what every product call writes: one row of the game's call log (AD-8), which every reset and new game clears. An unexpected failure writes one engine-log row (capped at 10,000). A refusal writes nothing.
- *Privileges.* The engine role is held for the one call only, through `Turn.Serve`. The call needs it to read the service credential and write the call-log row. No grant, role, web application or authentication changes. `OcuRushPlayer` keeps `%DB_SC:R`.
- *No lock.* The route takes neither the turn lock nor the world lock. A public read never queues behind the player's turn and never holds it up. An answer given during an advance's millisecond phase 1 may show the stock from just before or just after that day's step. `docs/api.md` says so.
- *Residual, for the lead to route.* There is no rate limit. Each answered request costs one product read of the whole stock (one page; the stock read in `Plan` took 11 to 14 ms in 3.1c's DW-124 measurement). It also adds one call-log row until the next reset or new game. 8.2, which runs the demo unattended behind AD-18's proxy, is the natural owner of a limit or a call-log cap. This is not filed here.

**4. `docs/api.md`, exact changes:**
- **Routes table**, a new row after `GET /state`. Its "What it does" cell: "Finds the lot of the item `<itemId>` to pack next, by the rule in "The next good lot". It needs no seat. Query parameters, both optional: `asOf` and `minDays`." Its "Answer" cell: "`200` `{"itemId", "asOf", "minDays", "lot"}`".
- **The paragraph under the table:** "A `GET` to any path other than `/health`, `/state` and `/lots/next/<itemId>` answers `404` `not-found`, also `GET /game`, `GET /day/advance`, `GET /scenes/<sceneId>/choice` and `GET /lots/next` with no item id." Add `POST /lots/next/<itemId>` to its 405 examples.
- **Errors table:**
  - the four new rows of item 2, with these "When" cells:
    - "The item id of `GET /lots/next/<itemId>` is not 1 to 50 letters, digits, dots, hyphens or underscores."
    - "`asOf` is given and is not a real date written `YYYY-MM-DD` from 2000-01-01 to 2099-12-31."
    - "`minDays` is given and is not a whole number from 0 to 365."
    - "`GET /lots/next/<itemId>` finds no good lot of the item, or the warehouse does not stock it."
  - a new `409 no-game` row: "`GET /lots/next/<itemId>` without `asOf` when there is no game and no season is active.";
  - the `reset-in-progress` row's route list gains `GET /lots/next/<itemId>`;
  - the route-404 row reads "A `GET` to any path other than `/health`, `/state` and `/lots/next/<itemId>`."
- **The paragraph after the errors table:** append "`GET /lots/next/<itemId>` does not wait its turn and is never answered `busy`."
- **A new section before "## The state":**

> ## The next good lot
>
> `GET /lots/next/<itemId>` answers task 2: which lot of this item should be packed next? It needs no seat and no sign-in. It only reads: it changes nothing in the game or in the product. Like every call the game makes to the product, the read is recorded in the game's call log, which a new game clears.
>
> - It reads the warehouse's stock from the product at the moment of the call. The game packs from the same stock.
> - A lot is good when it holds some stock and the date it expires is more than `minDays` days after `asOf`. A lot that has already expired, or that expires on or before that day, is skipped. Of the item's good lots, the answer is the one that expires first. Lots that expire at the same moment are taken in order of their uid. The game packs by the same rule, in the same order.
> - `asOf` is a date written `YYYY-MM-DD`, from 2000-01-01 to 2099-12-31. Without it, the route uses the game date, or the season's day-0 date when there is no game yet. `asOf` moves only the date the rule is applied on: the stock is always the stock as it stands now.
> - `minDays` is a whole number of days from 0 to 365. It is 21 when left out.
> - An empty `asOf=` or `minDays=` counts as left out.
> - The item id is matched exactly, so upper and lower case differ. An item the warehouse does not stock answers `404`, the same as an item with no good lot.
> - The route does not wait for other requests. An answer given while a day is being advanced may show the stock from just before or just after that day's step.
>
> The answer is `{"itemId", "asOf", "minDays", "lot"}`: the item id, and the date and days the rule was applied with. The lot is `{"uid", "productId", "siteLocationId", "quantity", "expirationDate", "daysLeft"}`: its uid, item and location as the product holds them; the units in stock, a whole number; when it expires, as the product gives it (ISO 8601 UTC with `Z`); and the whole days from `asOf` to the date it expires. For example, at day 0 of `fixture-3day`, `GET /ocurush/api/lots/next/PART010?asOf=2026-12-11&minDays=21` answers:
>
> ```json
> {"itemId": "PART010", "asOf": "2026-12-11", "minDays": 21, "lot": {"uid": "6742eed0-28ce-41d8-9e13-4f691b079fe2", "productId": "PART010", "siteLocationId": "LOC-WARE-001", "quantity": 1804, "expirationDate": "2027-01-03T11:24:00Z", "daysLeft": 23}}
> ```

The example's `expirationDate` and `quantity` forms are measured in Task 1 (a). If the product renders them differently, the example takes the measured text and the change is recorded under Spec Change Log. That change is data, not wording.

**5. Rulings the lead must make, item by item:**
- Stored data: none. There is no KPI, product column, registry entry, store or ledger field, or season-file field.
- Roles, web applications, grants and authentication: none change.
- Gateway: no new letter or method.
- Spine: no row changes. *Optional, for the lead to write (Rule 20):* a sentence for the Concurrency row: "`GET /lots/next/<itemId>` takes neither lock: it only reads, so a public read never waits for or holds up the player's turn (Story 3.2)."
- Public text: items 1 to 4.

No owner-only item. No number stated as a product target changes. No AC contradicts an AD's Rule, and no NFR is unmeasurable (Rule 5).

### Decided in-stage (each reversible inside this story)
1. *The one function.* AD-14's one function is the rule `Lots.Good`, which packing already uses. `Lots.Next` is its head, and `NextInStock` adds only the stock read and the default date. Neither holds a rule of its own. 3.2b's detector and scene call `Next` on the stock they already hold.
2. *No turn lock* (posture item 3). `GET /state` takes the turn lock because it settles scenes. This route settles nothing.
3. *Refuse during a reset.* The stock is being restored then. The route reuses the existing code and words.
4. *A 404 for an unknown item.* Telling "unknown" apart from "no good lot" would need a product-list read per request and a second message. One answer is simpler, and it is true for both.
5. *Validation in the Api layer,* as the choice body's check is (`Api.Game.Choose`). The engine function trusts its arguments.
6. *The input ranges* (posture item 3). 2000 to 2099 covers the kit (expiries from 2026-11-21 to 2028-12-05) and every season, and keeps `asOf + minDays` far from `$ZDate`'s limit. 365 days covers any shelf life in the kit (at most about two years from day 0, so `minDays` 365 still finds lots).
7. *The reference.* The tests reuse `SeasonActivation.Reference` (Python over the kit's file) for day 0, and `SeasonActivation.Figures` (independent ObjectScript over the product's rows) after advances. `minDays` 0 at `asOf` X is checked as the 21-day reference at X − 21, the same rule. No reference is copied.
8. *No split.* The story is 3 source files, docs, 3 test files changed and 1 test class added (5 new methods). That is well under 3.1c's size, which finished in one pass, and the route and its function are one goal.
9. *Kit figures, measured at planning.* `productInventory.csv` was read at the pinned commit into the scratchpad only (its SHA-256 prefix `18791bc28acfb60d` matches `KitManifest`). The file holds 120 lots, 16 items, one location `LOC-WARE-001` and one zero-stock lot. Item ids are at most 7 characters and uids 36. Expiries run from 2026-11-21 to 2028-12-05, so `asOf=2099-12-31` gives 404 for every item. Every item has a good lot at 2026-12-11 and at 2026-12-14, both at 21 days.
   - At day 0, `PART010` → `6742eed0…`, 1804 units, expiring 2027-01-03 11:24, 23 days.
   - At `minDays` 0, `PART010` → `a57fa712…`, 410 units, 2026-12-12, 1 day.
   - At 2026-12-14, `PART010` → `b8f4f7f6…`; `PART002`, `PART004` and `PART010` differ from day 0 on the kit's lots alone.
10. The tree was clean at planning (HEAD `25a6723ee43a34a18499fec419989d6e419447f8`, branch `OCR-epic3`). The dev slot was not used: it holds no OcuRush code or data.

### Task 1 measurements (implement, on `ocr-3-2-dev`, day 0 of `fixture-3day`)

- (a) All 120 lots of `productinventories` read through `Dataset.ListRecords`: `quantity` is a JSON number, whole, for 120 of 120 (one lot holds 0); `expirationDate` is `YYYY-MM-DDTHH:MM:SSZ` for 120 of 120. The record of `6742eed0-28ce-41d8-9e13-4f691b079fe2` is `PART010`, `LOC-WARE-001`, 1804, `2027-01-03T11:24:00Z`. The route's answer for `PART010?asOf=2026-12-11&minDays=21` equals the Matrix body (compared with `jq -c`, `cmp`: identical). The matrix example holds as written.
- (b) `GET /lots/next/PART%20001` answers `400` with the item-id words. Either way (decoded or raw) the item id is refused before any engine call.
- (c) A warm `GET /lots/next/PART010?asOf=2026-12-11&minDays=21`: 18.5, 15.4 and 14.5 ms (curl `time_total`, three calls).

### Governing ADs (Rule 6)
- AD-1: documented REST read; no letter.
- AD-4: the day-0 figure "the next-expiring lot per item".
- AD-5: no inserted row; the call log is cleared by reset.
- AD-8: the read is logged with run and day.
- AD-9: the route, public; the error shape; `docs/api.md`.
- AD-10: no seat.
- AD-13: engine role for the one call; `OcuRushPlayer` unchanged.
- AD-14: one function; defaults.
- AD-15: no web application changes.
- AD-17: no target touched; the content gate is rerun.
- AD-18: nothing in config.
- AD-19: `Clock.Today()`.
- Conventions: API JSON, Dates, Money and units, Concurrency, Output (no device writes), Product defects (no date-time searches: the stock is read with no filter), Public text.

### Integration (Rules 1-2)
- Consumes: `Lots.Good`; `Product.Dataset.ListRecords`; `Clock.Today`; `Season.Active.Copy`; `Reset.InProgress` and `Run`; `Turn.Serve`; `Api.Game.Answer`, `Fail` and `RefusalStatus`.
- Integration AC: AC 1. The consumer `GET /ocurush/api/lots/next/<itemId>` (`Api.Game` → `Turn` → `Lots.NextInStock`) answers each item's lot over real HTTP.
- Consumed-by:
  - 3.2b: the expiry detector and scene name the next good lot with `Lots.Next`, and packing keeps `Good`;
  - 8.3: the README's `curl` line passes `asOf`;
  - judges, through `docs/api.md`.

### Extend, don't copy (Rule 2)
- `Lots.Next` is `Good`'s head.
- `NextInStock`'s stock read and context follow `World.Plan` l.64-79.
- The `nextlot` action extends `Serve` (the `failed` path's no-turn guard), not a second `Serve`.
- `Api.Game.NextLot` follows `State`; `LotQuery` follows `Choose`'s pre-engine check.
- The tests reuse `SeasonActivation.Reference` and `Figures`, `ApiCase` helpers, `PlayerProbe.EngineCall`, `FailingGame` and `Test.ResetDouble`.

### Ledger (Rule 17)
None routed: the inbox for `3-2-the-next-expiring-lot-api-task-2` is empty.

### Lead rulings (U-52, veto window; decided 2026-12-06)

- **Accepted as planned:** the public text of Design Notes 1, 2 and 4 word for word (the answer shape, three `400` messages, the `404` message and the exact `docs/api.md` changes), the input limits, and the security posture of Design Notes 3 (no seat, no lock, the engine role for the one call through `Turn.Serve`, reads only, one call-log row per answered request, no new grant, role, web application or authentication change). Text stays exactly as ruled; any wording change the implementation needs goes back to the lead. The example's `expirationDate` and `quantity` forms may take the measured product text (data, not wording), recorded under Spec Change Log.
- **Spine:** the lead wrote the Concurrency sentence ("`GET /lots/next/<itemId>` takes neither lock…").
- **Residual:** the missing rate limit is DW-127, routed to 8.2. Do not add a limit here.
- Measure the two labelled unknowns first (Task 1: the product's `expirationDate` and `quantity` forms; how `%20` in an item id reaches the route) and record them in `## Design Notes` before writing the tests that depend on them. If a measurement contradicts the plan, stop with `blocked` and the figures.
- The engine role gains no grant: `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` holds its list unchanged (owner condition U-47). `Test.Clock` and `Test.Boundary` stay green.
- Failing test output goes to a scratch file under `/private/tmp/claude-501/s/409686680537/scratchpad/impl-3-2/`; print only the test name, line and status codes, never assertion text, engine-log text or product error text.

## Verification

Run from `/Users/jbrandt/git/contests/contest-50/OcuRush`. Check `git rev-parse --show-toplevel` first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`. Never read or write `_bmad-output/unattended`, and never run `_bmad/scripts/unattended-inbox.sh`. Never `rm` a computed path (Rule 22): restore files with `git checkout -- <file>` or `cp`. Pass all of this, with the working directory, to every subagent.
- Every command runs in the foreground with `timeout: 600000`, one class or batch per call, and each finishes under 150 s. Never `Monitor` and never `run_in_background`. Every `Agent` call passes `run_in_background: false`.
- State-changing work runs only on `ocr-3-2-*` stacks this run starts and removes, at most two at once, bound to 127.0.0.1. The dev slot `c50-rush-a` (profile `ocurush-slot-a`, passed as `server` on every MCP call) is read-only probing. Touch no other instance.
- 🔒 Never print a credential value, an engine-log row's text, a capture's text, a failed assertion's text, a product error text, or any query result that could hold the service password. Print counts, booleans and codes, or text that `OcuRush.Product.Gateway.SecretIn` has cleared. When a test or probe fails, send its output to a file under `/private/tmp/claude-501/s/409686680537/scratchpad/plan-3-2/` (or the stage's own scratchpad folder), and print only names, line numbers and codes. Pass this paragraph to any subagent.
- Unit tests assert timing only against the gate's bounds, never the targets. The one timing assertion here (`< 4500` ms while the turn is held) only tells "did not wait for the lock" from the existing 5 s `busy` wait. A test that steps days in-process calls `Reset.SyncCubes()` after each day (the tests here step through HTTP, whose advance syncs).
- **Shared surfaces:**
  - `Api.Game`'s routes (the `Routes` 404/405 pairs, `FailingGame`'s route list, `TestAThrowingRoute…`'s count 4 → 5);
  - `Turn`'s actions and reply keys (`PlayerProbe`);
  - `docs/api.md`'s route and error tables;
  - the call log (each new test resets first, which clears it);
  - the unit gate's declared count (469).
- Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (loop) `bash ci/stack.sh up 3-2 dev` -- expected: `project=ocr-3-2-dev` and `web=127.0.0.1:<port>`; `WEB` below is that `127.0.0.1:<port>` value as printed (also `docker compose -f docker-compose.yml -p ocr-3-2-dev port iris 52773`).
  - After each change, `docker compose -f docker-compose.yml -p ocr-3-2-dev cp <file> iris:/opt/ocurush/<same path>`, then `Do $SYSTEM.OBJ.Load("<path>","ck")` in `iris session IRIS -U SC`.
  - Expected: compiled.
- (once) Task 1: `curl -s -o <scratchpad file> -w '%{http_code} %{time_total}\n' "http://$WEB/ocurush/api/lots/next/PART010?asOf=2026-12-11&minDays=21"`, then compare the file with the Matrix's body (`cmp`/`jq`). Print only the status, `true`/`false` and the measured ms. Repeat with `PART%20001`.
- (loop) One class per call, among `NextLot`, `WorldRule`, `Routes`, `Boundary`, `Clock` and `WebApps`:
  - `OCR_UNIT_STACK=ocr-3-2-dev OCR_UNIT_CLASSES='<class>' bash ci/unit-test.sh > <scratchpad file> 2>&1`;
  - print the exit code and the `unit:` counts line only; on a failure, `grep -nE '^ {4,6}(OcuRush|Test).*failed'` the file for names only;
  - expected: no failed method. Record each class's time.
- (once) The unit gate on a fresh `ocr-3-2-f1`, one call per batch: `OCR_UNIT_STACK=ocr-3-2-f1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh > <scratchpad file> 2>&1`, printing the exit code and counts only. The batches:
  - `Advance AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild`
  - `CustomCubes CustomObjects Gateway`
  - `Generator Installer Issues Kit ProductMemberMap`
  - `Production ResetRegistry SeasonActivation ServiceUser`
  - `Routes`
  - `Scene WebApps WorldLock WorldPlan WorldRule`
  - `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule EngineLog`
  - `PlayThrough`
  - `PlayThroughFault`
  - each alone: `NextLot`, `Reset`, `World`, `Choice`, `ChoiceApplied`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`, `ChoiceAgain`, `ChoiceStale`, `PlayThroughRun`, `SceneFinal`, `AdvanceRepair`, `SupplierOnTime`, `SupplierOnTimeGame`, `Slip`, `SupplierScene`, `SupplierSceneGames`.

  A class `ci/unit-test.sh` lists that no batch names runs alone. Then `bash ci/stack.sh down ocr-3-2-f1`. Expected: every batch passes; 469 declared and run.
- (once) Content gate on a fresh `ocr-3-2-cg`: `OCR_CONTENT_GATE_TIMEOUT=140 bash ci/content-gate.sh ocr-3-2-cg fixture-3day > <scratchpad file> 2>&1`, then `bash ci/gate.sh content`, then `bash ci/stack.sh down ocr-3-2-cg`.
  - Expected: `PASS fixture-3day` and `PASS content`.
  - This story changes no content, packing or scene code, so only the timings of `content/fixture-3day/playthrough.json` may change. Record the `reset`, `advanceToReady` and `clickToApplied` maxima here, then `git checkout -- content/fixture-3day/playthrough.json` and confirm with `git status --short` that it is unchanged.
  - If anything but timings changed, stop with `blocked` and the diff's key names.
- (once) Hermeticity on `ocr-3-2-f1` before it is removed: the 4 `NextLot` methods each alone, in reverse order, then `Routes:TestRoutesWaitTheirTurn` and `Routes:TestAThrowingRouteIsLoggedWithItsRoute` alone. Expected: pass; `Unclean()` "".
- (once) `bash ci/gate.sh shell` with no `ocr-*` project up -- expected: `PASS shell`.
- (once) Mutations (Rule 19), each loaded from a scratchpad copy on `ocr-3-2-dev`, never by editing the repository. Afterwards load the repository's file again and confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC 1: `Lots.Next` returns the last good lot → `NextLot:TestAtDayZero…` red.
  - AC 1: `NextInStock` ignores `minDays` (always 21) → `NextLot:TestAtDayZero…` red (the `minDays=0` part).
  - AC 2: `NextInStock` defaults to the season's `dayZero` even when there is a game row → `NextLot:TestTheAnswerFollows…` red.
  - AC 3: `NextInStock` answers the first lot of the item whether good or not → `NextLot:TestBadInput…` red (the 2099 rows).
  - AC 2 (fallback): `NextInStock` drops the season `dayZero` fallback → `NextLot:TestBadInput…` red (the no-game-row row).
  - AC 4: `LotQuery` accepts `minDays` 366 → `NextLot:TestBadInput…` red.
  - AC 4: `LotQuery` skips the round-trip check (accepts `2026-02-30`) → `NextLot:TestBadInput…` red.
  - AC 5: `Serve` takes the turn lock for `nextlot` → `Routes:TestRoutesWaitTheirTurn` red.
  - AC 5: `Serve` adds no engine role for `nextlot` → `NextLot:TestTheRouteReads…` red.
  - AC 6: `NextLot`'s `Catch` does not call `Turn.Failed` → `Routes:TestAThrowingRouteIsLoggedWithItsRoute` red.
  - AC 7: `Lots.Next` filters on a location → `WorldRule:TestTheNextLotIsTheFirstGoodLot` red.

**Recorded by the implement pass** (on `ocr-3-2-dev` and `ocr-3-2-f1`; each mutation loaded from a scratchpad copy of the file, the repository file loaded again afterwards, `git status --short` and `git diff --stat` identical before and after):
- mutation: `Lots.Next` returns the last good lot -> `NextLot:TestAtDayZeroEachItemsLotIsTheKitsReference` red (also the other three `NextLot` tests and `WorldRule:TestTheNextLotIsTheFirstGoodLot`).
- mutation: `NextInStock` ignores `minDays` (always 21) -> `NextLot:TestAtDayZeroEachItemsLotIsTheKitsReference` red (the other three stay green).
- mutation: `NextInStock` defaults to the season's `dayZero` even with a game row (the `Clock.Today()` line off) -> `NextLot:TestTheAnswerFollowsTheGameDateAcrossAdvances` red (the other three stay green).
- mutation: `NextInStock` answers the first lot of the item whether good or not -> `NextLot:TestBadInputIsRefusedAndNoGoodLotIsNotFound` red (the 2099 rows; all four red).
- mutation: `NextInStock` drops the season `dayZero` fallback (`Set tAsOf = ""`) -> `NextLot:TestBadInputIsRefusedAndNoGoodLotIsNotFound` red (the no-game-row row; the other three stay green).
- mutation: `LotQuery` accepts `minDays` 366 (limit 999) -> `NextLot:TestBadInputIsRefusedAndNoGoodLotIsNotFound` red (the other three stay green).
- mutation: `LotQuery` drops the `$ZDate` round-trip clause alone -> no test red, and none can be: `$ZDateH(asOf, 3, , , , , , , "")` already answers "" for every impossible date (probed on `2026-02-30`, `2026-02-29`, `2026-04-31`, `2026-06-31`, `2026-02-31`, month 00 and 13, day 00 and 32, year 0000), so the clause never decides. It stays as the spec wrote it. The check the pin does hold: `LotQuery` drops the real-date test (`(tDays '= "") && ($ZDate(tDays, 3) = asOf)`) -> `NextLot:TestBadInputIsRefusedAndNoGoodLotIsNotFound` red (the `2026-02-30` row; the other three stay green).
- mutation: `Serve` takes the turn lock for `nextlot` -> `Routes:TestRoutesWaitTheirTurn` red (the only red of 21).
- mutation: `Serve` adds no engine role for `nextlot` -> `NextLot:TestTheRouteReadsThroughTheEngineForThatCallOnly` red (all four `NextLot` tests red: the read fails without the role).
- mutation: `NextLot`'s `Catch` does not call `Turn.Failed` -> `Routes:TestAThrowingRouteIsLoggedWithItsRoute` red (the only red of 21).
- mutation: `Lots.Next` filters on a location (`Good(..., "LOC-A")`) -> `WorldRule:TestTheNextLotIsTheFirstGoodLot` red (the only red of 11).
- mutation (review pass): `NextInStock` computes `daysLeft` from a fixed date instead of `asOf` -> `NextLot:TestTheAnswerFollowsTheGameDateAcrossAdvances` red (the other three stay green).
- mutation (review pass): `LotQuery` drops the ASCII-only check on the item id -> `NextLot:TestBadInputIsRefusedAndNoGoodLotIsNotFound` red (the `PART%C3%A9` row; the other three stay green).
- mutation (review pass): `Serve` leaves `nextlot` out of the reset check (AC 3, the 409) -> `NextLot:TestBadInputIsRefusedAndNoGoodLotIsNotFound` red (the other three stay green).
- mutation (code review, replaces the review pass's day-0 line, since the read now carries the run alone): `NextInStock` puts the game row's day in the call context -> `NextLot:TestAtDayZeroEachItemsLotIsTheKitsReference`, `TestTheAnswerFollowsTheGameDateAcrossAdvances` and `TestTheRouteReadsThroughTheEngineForThatCallOnly` red on their `StockReads`/`CallsAfter` pins (`TestBadInput...` also red, through the mutant's own error with no game row).
- Final gate (after the review patches, fresh `ocr-3-2-f1`, one call per batch, all green, 469 declared and run): batches 91, 32, 55, 46, `Routes` 21 (73 s), 43, 56, `PlayThrough` 5, `PlayThroughFault` 8 (114 s), then alone `NextLot` 4 (50 s), `Reset` 22, `World` 17, `Choice` 12, `ChoiceApplied` 7, `SceneResponse` 5, `ChoiceConfirmed` 4, `ChoiceRepaired` 4 (118 s), `ChoiceAgain` 5, `ChoiceStale` 2, `PlayThroughRun` 1, `SceneFinal` 8, `AdvanceRepair` 4, `SupplierOnTime` 4, `SupplierOnTimeGame` 4 (131 s), `Slip` 5, `SupplierScene` 3, `SupplierSceneGames` 1. `Boundary` and `Clock` are in the first batch (91 passed). The longest batch took 118 s and the longest class 131 s, under 140 s.
- Hermeticity after the review patches (`ocr-3-2-f1`): the four `NextLot` methods each alone in reverse order, then `Routes:TestRoutesWaitTheirTurn` and `Routes:TestAThrowingRouteIsLoggedWithItsRoute` alone: all passed.
- Content gate after the review patches (fresh `ocr-3-2-cg`, 44 s): `PASS fixture-3day`, `PASS content`; only timings moved: `reset` max 0.729 s, `advanceToReady` max 2.186 s, `clickToApplied` max 0.592 s. `playthrough.json` was restored with `git checkout --` and `git status --short content` is empty. `bash ci/gate.sh shell` with no `ocr-*` project up: `PASS shell`. No `ocr-3-2-*` container, volume, network or image remains.
- Run times (fresh `ocr-3-2-f1`, seconds, one class per call): `NextLot` 50 (4 methods), `Routes` 73 (21), `WorldRule` 1 (11), `Boundary` 3 (15), `Clock` 1 (3), `WebApps` 1 (15), `State` 39 (12), `ChoiceRule` 0 (5), `StateRule` 0 (5). All passed. 469 `Test*` methods are declared (464 + 4 in `NextLot` + 1 in `WorldRule`).
- Hermeticity on `ocr-3-2-f1`: the four `NextLot` methods each alone in reverse order, then `Routes:TestRoutesWaitTheirTurn`, `Routes:TestAThrowingRouteIsLoggedWithItsRoute` and `Routes:TestOtherMethodsAndPathsAreRefusedPlainly` alone: all passed, `Unclean()` "" after each.
- Content gate on a fresh `ocr-3-2-cg` (`OCR_CONTENT_GATE_TIMEOUT=140`, 58 s): `PASS fixture-3day`, then `PASS content`; hash unchanged (`f9f33485...`); only timings changed: `reset` max 0.751 s, `advanceToReady` max 2.3 s, `clickToApplied` max 0.484 s (committed: 0.695, 2.347, 0.505). `content/fixture-3day/playthrough.json` restored with `git checkout --`; `git status --short content/` is empty.

**Recorded by the code review** (2026-12-05; mutations on `ocr-3-2-dev`, each loaded from a scratchpad copy and the repository file loaded again after it, `git status --short` and `git diff --stat` identical before and after; shell mutations on a scratchpad mirror of the files the test reads):
- mutation: `LotQuery` goes back to `minDays '? 1.3N` (no ASCII-digit check) -> `NextLot:TestBadInputIsRefusedAndNoGoodLotIsNotFound` red (the Arabic-Indic and fullwidth `minDays` rows; the other three stay green).
- mutation: `LotQuery` accepts item ids of 1 to 49 characters -> `NextLot:TestBadInputIsRefusedAndNoGoodLotIsNotFound` red (the 50-character `P.A-R_T...` row; the other three stay green).
- mutation (AC 5, QA's call-log assertions): `NextInStock` reads the stock twice -> all four `NextLot` tests red (`TestTheRouteReads...` on `5|5`, `TestAtDayZero...` on `48|0`).
- mutation: `NextInStock` answers `quantity` + 1 after day 0 -> `NextLot:TestTheAnswerFollowsTheGameDateAcrossAdvances` red (the new field check of `AssertAnswers`; the other three stay green).
- mutation (AC 8, `tests/ci/api-docs.test.sh`): the `docs/api.md` errors row's `minDays` words changed -> `400 bad-request for minDays` FAIL (23 passed, 1 failed). The docs example's quantity changed -> `the example answer is the one NextLot.cls asserts over HTTP` FAIL. `NextLot`'s own 500 line replaced -> `NextLot answers a failure with 500 server-error` FAIL. `Game.NotFound`'s words changed -> `the route 404 of the document names the lots route` FAIL. Mirror restored: 24 passed.
- Unit gate on a fresh `ocr-3-2-f1` built from the final tree, one call per batch, all green, 469 declared and run: batches 91 (122 s; `Boundary` and `Clock` in it), 32 (101 s), 55, 46, `Routes` 21 (75 s), 43 (`WebApps` in it), 56, `PlayThrough` 5, `PlayThroughFault` 8 (119 s); alone `NextLot` 4 (50 s), `Reset` 22, `World` 17, `Choice` 12, `ChoiceApplied` 7, `SceneResponse` 5, `ChoiceConfirmed` 4, `ChoiceRepaired` 4 (123 s), `ChoiceAgain` 5, `ChoiceStale` 2, `PlayThroughRun` 1, `SceneFinal` 8, `AdvanceRepair` 4, `SupplierOnTime` 4, `SupplierOnTimeGame` 4 (111 s), `Slip` 5, `SupplierScene` 3, `SupplierSceneGames` 1. Longest call 123 s.
- Hermeticity on `ocr-3-2-f1`: the four `NextLot` methods each alone in reverse order, then `Routes:TestRoutesWaitTheirTurn` and `Routes:TestAThrowingRouteIsLoggedWithItsRoute` alone: all passed.
- Content gate on a fresh `ocr-3-2-cg` (`OCR_CONTENT_GATE_TIMEOUT=140`, 44 s): `PASS fixture-3day`, then `PASS content`; only `timings.*.max` changed: `reset` 0.703 s, `advanceToReady` 2.282 s, `clickToApplied` 0.489 s. `playthrough.json` was restored with `git checkout --`, and `git diff HEAD -- content/` is empty. `bash ci/gate.sh shell` with no `ocr-*` project up: `PASS shell` (8 suites; `api-docs` 24 passed). No `ocr-3-2-*` container, volume, network or image remains.

**Manual checks:**
- `git diff` touches no spine, no `epics.md`, no `tests/contract/`, no `ci/` script, no `content/`, no `Engine/World.cls`, `Expiry.cls`, `Composer.cls`, `Choice.cls` or `Advance.cls`.
- `docs/api.md` matches Design Notes item 4 word for word, apart from a measured example value.
- No non-ASCII character in code. No text claims more than the code does.
- At the end, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-3-2-*`.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** `GET /ocurush/api/lots/next/<itemId>?asOf=&minDays=` answers the next good lot of an item: `Lots.Next` (the head of `Lots.Good`) and `Lots.NextInStock` (stock read through `Dataset.ListRecords`, default date from `Clock.Today()` else the season's `dayZero`), served by a new no-turn `nextlot` action of `Turn.Serve` that holds the engine role for the one call, and by `Api.Game.NextLot` with the pure input check `LotQuery`. The ruled text of `docs/api.md` is in word for word; the example needed no change (Task 1 measured it).

**Files.** `src/OcuRush/Engine/Lots.cls` (Next, NextInStock); `src/OcuRush/Engine/Turn.cls` (NextLot, nextlot action, reply key); `src/OcuRush/Api/Game.cls` (route, NextLot, LotQuery, text and limit parameters); `docs/api.md` (ruled text); `src/OcuRush/Test/NextLot.cls` (new, 4 tests); `src/OcuRush/Test/WorldRule.cls`, `Routes.cls`, `PlayerProbe.cls`, `FailingGame.cls` (supporting tests and routes); this spec.

**Review.** 19 findings (high 0, medium 1, low 17, false 1). Patched: `daysLeft` asserted on every 200 answer of days 1 and 2 and for an explicit `asOf` (medium); the call-log day of a read asserted; a final engine-log assertion; the ASCII-only item-id guard and its test row; four review-pass mutation lines. Deferred: none (`deferred: []`). Rejected with reasons: see the Review Triage Log (ruled text, ruled posture and DW-127, spec-bound signatures, theoretical cases).

**Follow-up review recommended:** false. One medium was patched (below the two-medium bar) and no high.

**Verification.** All commands of `## Verification` ran green on throwaway `ocr-3-2-*` stacks (see above): 469 of 469 unit methods, hermeticity, content gate with `playthrough.json` restored, shell gate, every recorded mutation red in its named test.

**Residual risks.** The item-id `AN` pattern is locale-dependent; the ASCII guard covers the Unicode case. A reset or advance landing during the lock-free read can give a stale answer (ruled; documented). One `$ZDate` round-trip clause in `LotQuery` is redundant and unpinnable (spec text kept). The missing rate limit is DW-127 (8.2).
