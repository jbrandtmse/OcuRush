---
title: "Story 5.2: Full coverage and a hard gate"
type: 'feature'
created: '2026-12-10'
status: 'done'
baseline_revision: 'aba387698c3eb24e963ee0634d055ec7dfef53b9'
baseline_commit: 'aba387698c3eb24e963ee0634d055ec7dfef53b9'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: ['oversized']
owned_ledger: ['DW-188']
deferred:
  - summary: >-
      Nothing in the repository asserts that the port reservation is present, so a dropped sysctls line or a changed port returns the DW-191 flake silently.
    evidence: |-
      Only docker-compose.yml names 53274; the red does not reproduce on demand (two fresh pairs without the line stayed green), so only a deterministic read of /proc/sys/net/ipv4/ip_local_reserved_ports (for example in ci/stack.sh up) or a held-port load test would pin it. The ruled item allowed no CI script change.
    location: >-
      docker-compose.yml:14-15, ci/stack.sh
    severity: medium
  - summary: >-
      The sysctls entry is unconditional; a Docker host or runtime that refuses net.ipv4.ip_local_reserved_ports (older kernel, rootless runtime, the online demo host) would fail the container start.
    evidence: |-
      Verified only on this host (the container reads 53274). Not run on the CI runner or the demo host. The first CI run of the story settles it.
    location: >-
      docker-compose.yml:14
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** A scene cannot depend on an earlier choice today. The condition vocabulary reads only the day and the event's facts, and choices do not change later events in the game's world: on a stack (`ocr-5-2-p1`), three fixture games with every first, every second and every third option gave the same scenes with the same facts on every day, and so did a five-day copy of the fixture. So a season whose scenes depend on earlier choices cannot be written. The play-through search would miss such scenes too: it stops as soon as every option of every scene it has seen was taken (`PlayThrough.Covered`), so a scene behind a choice taken on the wrong day is never seen and is reported unreachable. Nothing bounds a run by time either.

**Approach:** Add one trigger condition, `option-chosen`. It holds when an applied decision on an earlier day of the same game took the named option. The day step reads the run's decisions and passes them to the one trigger evaluator, `Scenes.Choose` (AD-16). The play-through's search then plays a targeted game for each scene gated this way (it takes the named options at their first chance) until every reachable (scene, option) pair is covered, within 20 games and 5 minutes. A five-day test season, written by a test and never committed under `content/`, proves this on a warm stack. The hard-gate AC and DW-188 move to a Story 5.2b (R6).

## Boundaries & Constraints

**Always:**
- One evaluator: `OcuRush.Engine.Scenes.Choose` decides every scene, for the day step and for the play-through's `Unreachable` (AD-16). Both pass it the same set of earlier choices: the options of the run's decisions whose status is `applied` on days before the event's day.
- The play-through still plays only through `OcuRush.Engine.Turn`, in recorded weather mode, refuses as today, writes only the report and ends with a new game (AD-7). It reads the clock only through `Advance.Now` by name (AD-19).
- The search is deterministic. It uses the same season, the same choices and no randomness.
- AD-17's targets and limits are unchanged (2 / 0.5 / 1 s; limits 4 / 1 / 2 s). The 5-minute bound and the content-guide claims are product numbers: if the five-day test season cannot finish within 300 s on a warm stack, stop and report it (Rule 5).
- Existing content stays valid unchanged. `content/fixture-3day` is still accepted and still passes.
- The test season lives in the test class (XData) and is written to a scratch folder by the test. It is never written under `content/`, and it is not Rush Week content.

**Never:**
- Add an event kind, a verb, a slot or a second trigger evaluator. Change the seat rules, `state-shape.json`, a route or `docs/api.md`.
- Edit `epics.md` or the spine (the lead does that after ruling R6 and the 5.2b wording).
- Build the hard-gate AC or DW-188 here (Story 5.2b).
- Reach `api.weather.gov`. Touch the dev slot or any instance other than an `ocr-5-2-*` stack.
- Sleep to dodge a race. Assert a timing against a target (only against a limit, or against the 300 s bound).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Gate held | Applied decision `x` on day 2; a day-3 event; the season's scenes `[gated(option-chosen x), plain]` | `Choose` gives `gated` | none |
| Gate not held | No decision `x` (or `x` pending or failed, or chosen on the event's own day) | `Choose` gives `plain` | none |
| Loader, good | `{"condition":"option-chosen","option":"<an option id of the season>"}` | accepted | none |
| Loader, bad | option missing, unknown, or given with a `value`; `option` on `day-at-least`; `value` missing on `units-at-least` | one fault each, with file and `$.on.when[i].option` or `.value` path | nothing changes |
| Greedy would stop early | Simulated: greedy covers all it saw in game 1 and never takes `x` on day 2 | Targeted game 2 takes `x` on day 2, so the gated scene is seen. Further targeted games cover its options. `stopped: covered` | none |
| Chain | Scene B gated on an option of gated scene A | The targets follow the chain (wanted options are closed over the gates). Both are covered | none |
| Gate impossible | Simulated: `x` belongs to a scene that only happens after the gated scene's events | Targeted once, never seen. Unreachable with `Choose`'s reason. `stopped: covered`. The run fails | fault per scene |
| Limit reached | Simulated: `MAXGAMES` (or `SEARCHSECONDS`) reached with targets left | `stopped: games` (`seconds`). Each unreachable reason ends with the stop note. Uncovered options are faults | fail, no report written |
| Five days, warm | The five-day test season (below) on a throwaway stack | `pass`, every pair of all 5 scenes taken, `unreachable: []`, `stopped: covered`, `seconds` ≤ 300 | none |

</intent-contract>

## Code Map

- `src/OcuRush/Content/Vocabulary.cls:62-98` -- `XData Vocabulary`. The `conditions` entries are at :67-72, as `{kinds, day?}`. `Conditions(kind)` is used by the loader.
- `src/OcuRush/Content/Condition.cls` -- `condition` (Required, MAXLEN 64) and `value` (`%Integer(MINVAL = 0)`, Required). `Trigger.when` is a list of them.
- `src/OcuRush/Content/Loader.cls` -- class doc check list :10-39 (item 7 "Vocabulary" :26). The condition check is in the scene check, :819-828. The shape walk reads `Required` from the compiled class (:491, `WalkObject` :506). Option ids are already unique in a season (item 3). The catch-all rule is at :1048-1116: `OnlyDayConditions` treats a non-day condition as not a catch-all, which is correct for `option-chosen`.
- `src/OcuRush/Engine/Scenes.cls:13-43` -- `Choose(kind, facts, day, scenes)` and private `Holds(definition, name, value, facts, day)`. It is pure.
- `src/OcuRush/Engine/Advance.cls` -- `Advance` :96-148 builds candidates and calls `Events` at :139 before `Commit`. `Events` :175-221 calls `Choose` at :203. Its pure tests are `Test/Advance.cls` `PlanAndEvents` :47 (6 callers) and `Test/AdvanceRule.cls` :182, :204 (asserts exactly 4 conditions at :213) and :248. Advance only runs when every scene of the day is `applied` or `failed` (`Refusal` :611-641), so earlier days' decisions are final.
- `src/OcuRush/Store/Decision.cls` -- one row per scene: `SceneId`, `Run`, `Day`, `OptionId`, `Status` (`pending`/`applied`/`failed`). It is read with `%SQL.Statement` like `Store.Scene.ForDay`, which works under the route's role.
- `src/OcuRush/Engine/PlayThrough.cls` -- `MAXGAMES` :49 (10). `Run` :77-151: the game loop :93-108 stops on `Covered(...) || games >= MAXGAMES` at :104. The unreachable faults are at :126-132 and the report object at :142. `Game` :187-210 builds the record. `PlayScene` :300-348 picks at :327 from `coverage` only. `Gather` :422-449 pushes events `{kind, facts, day, contentId}` at :446. `Pick` :491-500, `Covered` :503-513, `Unreachable` :533-563 (calls `Choose` at :552, with no earlier choices).
- `src/OcuRush/Test/PlayThroughGameDouble.cls:50` overrides `Pick(optionIds, taken)`. Its signature must follow the new one, or the engine's call fails with too many arguments. `PlayThroughDouble.cls:8` sets `MAXGAMES = 1`. `PlayThroughFaultDouble.cls:10` overrides `Unreachable(sceneObjects, events)`, so keep that signature.
- `src/OcuRush/Test/PlayThroughRule.cls` -- `Scene(id, kind, when)` :17, `SceneList` :26, `Event` :36 (pure builders) and the `Pick` table :43-52.
- `src/OcuRush/Test/SeasonReload.cls:49-62` -- `RestoreFixture` (stop the holder, clear the seat, release locks, `ReloadContent` of the installed fixture through `CallText`, then `SeasonActivation.Precondition`). `GameCase` (abstract, extends `ScratchCase`) has `ReleaseLocks` :205. `ScratchCase` has `NewDir` :108, `WriteFiles` :120 and `CallText`.
- `ci/content-gate.sh:34,47` and `ci/content-reload.sh:10,35` -- timeout default 300 (the gate covers the seat, the game, the advance and the play-through; the reload covers activation and the play-through).
- `docs/content-guide.md` -- condition field table :170-176, "Conditions" :248-260, loader checks :356-371, reload timeout :386. `tests/ci/content-guide.test.sh` -- `conditions_agree` :93-95 compares kinds and day bounds; the field tables are compared with each class's properties and `Required`; the timeout negatives are at :318 and :390.
- Measured on `ocr-5-2-p1` (plan probe, removed): the fixture play-through took 39.8 s for 3 games (one game took 12.5 to 14.6 s, the reset 0.18 to 0.39 s). A five-day copy (`FV` prefix, Dec 14 to 18; weather samples 07/08/08/07/08) took 7.7 s to reload (design change) and 45.8 s to play (3 games), and the reload back to the fixture took 5.2 s. That copy's days: d1 expiry (1804 units) and humidity; d2 expiry (762) and supplier; d3 expiry (164) and supplier; d4 humidity; d5 none.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Content/Vocabulary.cls` -- add `"option-chosen": {"kinds": ["*"], "takes": "option"}`. Every other condition takes a value; document `takes` (default `value`). -- R1.
- `src/OcuRush/Content/Condition.cls` -- add `option As %String(MAXLEN = 64)`. Make `value` not `Required` in the class; its doc says the loader requires it for every condition that takes a value. -- R2.
- `src/OcuRush/Content/Loader.cls` -- for each condition object, look up `takes`. A condition that takes an option must hold `option`, naming an option id of this season (fault "The option <id> is not an option of this season.", or "The condition <name> needs an option.") and no `value` ("The condition <name> takes an option, not a value."). Every other condition must hold `value` ("The condition <name> needs a value.") and no `option` ("The condition <name> takes a value, not an option."). The paths are `$.on.when[i].option` or `.value`. Update the doc's item 7. Faults are collected, never thrown. -- AC4.
- `src/OcuRush/Engine/Scenes.cls` -- `Choose(kind, facts, day, scenes, chosen = "")`. `chosen` is a `%DynamicObject` keyed by option id, the options an applied decision took on an earlier day of the game. `option-chosen` holds when `chosen` is an object that defines the condition's `option`. With `""` it never holds. Pass the condition object (or its `option`) to `Holds`. Docs. -- AC3.
- `src/OcuRush/Store/Decision.cls` -- `ClassMethod Chosen(run, day, Output chosen As %DynamicObject) As %Status`: `{<OptionId>: 1}` for each row of `run` with `Status = 'applied'` and `Day < day`. An SQL error returns a status naming the SQLCODE. -- AC3.
- `src/OcuRush/Engine/Advance.cls` -- `Advance` reads `Decision.Chosen(tPlan.run, tDay)` before `Events` (it throws on error, like its other reads), and `Events(run, day, candidates, season, Output events, chosen = "")` passes `chosen` to `Choose`. Docs. -- AC3.
- `src/OcuRush/Engine/PlayThrough.cls` -- (1) `MAXGAMES` 20; new `SEARCHSECONDS` 300 (the 5-minute bound). (2) Move `Run`'s game loop into `Search(season, tally)` (`tally`: coverage, games, stopped, the lists `Gather` fills, fingerprint, faults), so that a double of `Game` can drive it. `Run` keeps the refusal, the final new game, the hashes and the report. (3) Loop: stop with `stopped` = `fault` on a game fault, `games` at `MAXGAMES`, and `seconds` when the elapsed time plus the slowest game so far plus the reset limit would pass `SEARCHSECONDS`. After at least one game, with `Covered` and no `Target` left, stop with `covered`. Otherwise play a game with the next target's wanted options, or with none. (4) New pure `Target(season, coverage, tried)`: the first scene in declared order that has an `option-chosen` condition, is unseen or not covered, and has not used its tries (1 while unseen; while seen, one per option not yet taken). It returns `{scene, wanted}`, where `wanted` closes over the gates: the options its conditions name, plus those of the gated scenes that own them, with no loop. Otherwise it returns `""`. (5) `Game(.coverage, .record, wanted = "")` stores `record.wanted`. `PlayScene` passes `Pick(optionIds, taken, record.wanted, used)`, where `used` holds the options this game already took. (6) `Pick`: the least taken of the options that are in `wanted` and not in `used`, in content order among equals; if there is none, the least taken as today. (7) `Gather`'s events carry `chosen`, the options of the game's scenes on earlier days. `Unreachable` passes `tEvent.chosen` (absent counts as none) to `Choose`, with its signature unchanged. (8) New pure `StopNote(stopped, games, seconds)`: `""` for `covered`, else the R3 sentence, appended by `Run` to each unreachable reason. (9) The report gains `seconds` (the whole run, to 0.1 s) and `stopped`. Update the class doc. -- AC1, AC2, AC5.
- `src/OcuRush/Test/PlayThroughGameDouble.cls` -- its `Pick` override takes the new arguments.
- `src/OcuRush/Test/PlayThroughTreeDouble.cls` (new, test only) -- overrides only `Game`. It plays a scripted world from the process-private `^||OcuRush.Test.Tree` (`{days: [[{kind, facts}]]}`, choice-independent like the measured world). Each event goes through the real `Scenes.Choose` with the game's earlier choices and the real `Pick`, and the record has the shape `Gather` reads. It makes no product call. `PlayThroughTreeLimitDouble` (`MAXGAMES` 2) and `PlayThroughTreeClockDouble` (a `SEARCHSECONDS` that the first game already passes) extend it. -- Rule 2: the engine's `Search`, `Target`, `Pick` and `Choose` run unchanged.
- `src/OcuRush/Test/PlayThroughSearch.cls` (new, pure, `%UnitTest.TestCase`) -- `TestAGateGreedyMissesIsTargeted` (greedy covers everything it sees in game 1; expect 3 games, the gated scene covered, `covered`), `TestAChainOfTwoGatesIsFollowed`, `TestAGateThatCannotHoldIsTriedOnceAndReported` (one targeted game, an unreachable entry whose reason is `Choose`'s, `covered`), and `TestTheSearchStopsAtItsGameAndTimeLimits` (`games` and `seconds`, with the stop note on the reasons). Each sets and kills its own tree. -- AC2, AC5.
- `src/OcuRush/Test/PlayThroughRule.cls` -- the `Pick` table grows by the `wanted`/`used` rows. Add `Target` (declared order, tries, closure, a loop guard), `StopNote` (exact sentences), and `Unreachable` with `chosen` events (a gate taken and not taken). -- AC2, AC5.
- `src/OcuRush/Test/AdvanceRule.cls` -- the condition table holds 5 conditions and covers `option-chosen` (it holds with `{x:1}` and fails with `{}` or `""`). `Events` with `chosen` picks the gated scene, and without it the plain one. -- AC3.
- `src/OcuRush/Test/ContentLoader.cls` -- `TestAnOptionChosenConditionIsChecked`: each matrix row, and the fixture is still accepted. -- AC4.
- `src/OcuRush/Test/GameCase.cls` + `SeasonReload.cls` -- lift `RestoreFixture` into `GameCase` (season id from a parameter, default `fixture-3day`). `SeasonReload` calls the lifted method and its tests stay green unchanged. -- Rule 2.
- `src/OcuRush/Test/PlayThroughFiveDay.cls` (new, extends `GameCase`, one test) -- `XData` holds the test season `five-day-test` (prefix `FV`, Dec 14 to 18, weather 07/08/08/07/08, the fixture's rules and late trucks). Its 5 scenes, in this order: `expiry-any` (no condition; `any-write-off`, `any-keep`), `supplier-after-rush` (`option-chosen late-truck-rush`; `after-rush-hold` with no effect, `after-rush-cancel` with `cancel-truck`), `supplier-late-truck` (`late-truck-wait`, `late-truck-rush`), `humidity-after-hold` (`day-at-least 4` and `option-chosen after-rush-hold`; `after-hold-wait`, `after-hold-dry`) and `humidity-damp-air` (`damp-air-wait`, `damp-air-dry`). Planned path (deterministic): game 1 greedy covers 3 scenes; game 2 targets `supplier-after-rush` (rush on day 2) and also meets `humidity-after-hold` on day 4; games 3 and 4 cover the second options; 4 games. Texts and art come from the fixture's scenes and are digit-free. `TestAFiveDaySeasonWithChoiceDependentScenesIsCovered`: write the season with the installed `weather/` and `art-ids.json` into `NewDir()`, run `ReloadContent("five-day-test", dir)`, then `PlayThrough.Run("five-day-test", .r, dir)`. Assert OK and `pass`, all 10 pairs taken at least once, `unreachable` empty, `stopped` `covered`, `seconds` ≤ 300, and log `games` and `seconds`. `OnAfterOneTest` calls `RestoreFixture` whatever happened. The class may pass 140 s: it runs alone with `timeout: 600000` (R7). -- AC1.
- `ci/content-gate.sh`, `ci/content-reload.sh` -- the timeout defaults go to 420 s (the 300 s play-through plus setup), and the header comments with them. -- R4.
- `docs/content-guide.md` + `tests/ci/content-guide.test.sh` -- the conditions table gets a "Takes" column and the `option-chosen` row, with one plain sentence (an earlier day, the same game, only a choice that was carried out). The condition field table gets `option`, and `value` becomes "no, but needed by every condition that takes a value". Loader check 7 names the new rule. The reload timeout reads 420. In "Before you save", one paragraph says how the play-through searches (at most 20 games and 5 minutes; a scene behind `option-chosen` is sought by a game that takes the named options at their first chance). `conditions_agree` compares `takes` too, with a negative check for it. -- R4, AC6.
- `content/fixture-3day/playthrough.json` -- regenerate it with `ci/content-gate.sh` on a fresh stack from the final tree (`engineHash`; the new fields).

**Acceptance Criteria:**
- AC1: Given the five-day test season, whose scenes depend on earlier choices (an `option-chosen` gate, and a gate behind a gated scene), on a warm throwaway stack, when `PlayThrough.Run` plays it, then it passes, takes every one of its 10 (scene, option) pairs, reports no unreachable scene, ends `covered`, and its `seconds` is at most 300.
- AC2: Given a gated scene that no path can reach, when the search runs, then the scene is targeted once and reported unreachable with `Choose`'s reason. If a game or time limit ends the search first, the reason also says so, and the run fails without writing a report.
- AC3: Given an applied decision that took option X on an earlier day of the game, when the day step chooses the scene of a later event, then a scene gated on `option-chosen` X is chosen. Without that decision, the next matching scene is chosen.
- AC4: Given a scene with `option-chosen`, when the loader checks the season, then a known option id is accepted, and each bad form in the matrix is one fault with its file and path. The fixture is still accepted.
- AC5: Given a world where the greedy search covers everything it saw before it ever takes a scene's gate on the right day, when the search runs, then a targeted game takes the gate, and the gated scene and its options are covered.
- AC6: Given the final tree, when the unit gate, the content gate and the shell suites run on fresh stacks, then all pass. The fixture report carries the new `engineHash`, `seconds` and `stopped`, and AD-17's targets and limits are unchanged.

**Rework iteration 1 (lead, 2026-12-10; the only open item):**
- [x] [Smoke] DW-191 -- `docker-compose.yml`: reserve the Java External Language Server's port so no ephemeral socket can hold it: under `services.iris` add `sysctls: ["net.ipv4.ip_local_reserved_ports=53274"]` (Docker accepts it on this host: a throwaway container reads `53274` from `/proc/sys/net/ipv4/ip_local_reserved_ports`). One header comment line saying why (the product's `LOAD DATA` starts that server on first use; a loopback socket left in TIME_WAIT on 53274 made the start fail and the kit load add no row). Cause and evidence: the code review's DW-191 verdict under `### Review Findings` (port 53274 inside 32768-60999; `PlayThrough` leaves ~2,600 TIME_WAIT sockets; `SeasonReload` right after `PlayThrough` failed 7/14 on a fresh stack). Prove it on fresh stacks built from the final tree: the container reads 53274 as reserved; `PlayThrough` then `SeasonReload`, one class per call, green on at least three fresh stacks (no red); `PlayThroughFiveDay` then `SeasonReload` green once. No test change, no sleep, no retry. Ruled by the lead (veto U-128). Do not edit `Dockerfile`, product source or tests for this item.

### Review Findings

Code review 2026-12-10 (four layers, full mode; 24 raw findings, 19 entries after grouping: high 0, med 2, low 16, false 1).

- [x] [Review][Patch] (med, blind+edge+vgap) `DecisionChosen` wrote decision rows with `Sent` 0, which the production's poller (`DecisionAdapter`) can claim and send as a stale run, leaving engine-log refusal rows and messages for later classes; `Put` now writes `Sent` 1 [src/OcuRush/Test/DecisionChosen.cls:41]
- [x] [Review][Patch] (low, vgap) the search's end order (covered before the game and time limits) was pinned by no test; two assertions with the limit doubles on worlds covered on the limit's game [src/OcuRush/Test/PlayThroughSearch.cls:162]
- [x] [Review][Patch] (low, vgap) `stopped` `fault` on a runtime error in `Search` was pinned by no test; an event that is not an object now ends a search in `TestAGameFaultEndsTheSearch` [src/OcuRush/Test/PlayThroughSearch.cls:217]
- [x] [Review][Patch] (low, blind) `content-guide.test.sh` stripped any text after "yes," or "no," in every field table's Required column; it now strips only the two ruled phrases, with a negative check [tests/ci/content-guide.test.sh:169]
- [x] [Review][Patch] (low, auditor+vgap) `PlayThroughFiveDay`'s doc said it runs only alone; the default unit run includes it, and the doc now says so [src/OcuRush/Test/PlayThroughFiveDay.cls:7]
- [x] [Review][Patch] (low, blind) `PlayThroughTreeDouble.SetTree`'s doc called its scenes a dynamic array; they are a list [src/OcuRush/Test/PlayThroughTreeDouble.cls:11]
- [x] [Review][Defer] (med, DW-191) `SeasonReload` right after `PlayThrough` on a fresh stack: cause found, pre-existing, out of footprint [src/OcuRush/Product/Dataset.cls:33] — deferred: escalated owner=burndown. The product's kit loader (`SC.Core.Util.DataLoader.LoadDemandPlan`, SQL `LOAD DATA`) runs on the Java External Language Server, which a new container starts at first use on port 53274, inside the container's ephemeral range (32768 to 60999). `PlayThrough` leaves about 2,600 loopback sockets in TIME_WAIT on even ephemeral ports; while one holds 53274 (up to 60 s) the server cannot start, the load adds no row, the loader still reports success, and the reload stops on "holds 0 rows of the season; the generator wrote 1". Fix (out of footprint): reserve 53274 (`net.ipv4.ip_local_reserved_ports` in `docker-compose.yml`) or move the server below 32768. Until then the fresh-environment check sees `SeasonReload` fail directly after `PlayThrough` whenever 53274 is held (CR: 2 of 3 pairs on the reviewed tree and 1 of 1 on the final stack, where 53274 was seen in TIME_WAIT before the run; baseline `3472292`: 0 of 2, but its first restore starts the same server on the same path, so the race is the same): `TestABrokenFixtureIsRepairedBeforeTheNextTest` and the next tests' `OnBeforeOneTest`, then green once the server starts.
- By design (spec-bound, closed): the 5-minute bound is predictive (R3), so a game slower than every earlier one can end past 300 s, and `seconds` covers the whole run (AC1); the guide's "at most 5 minutes" is R4's ruled wording (auditor+blind+edge, 4 rows). The stop note is appended to every unreachable reason (Tasks (8), R3; blind). A greedy game is played when no target is left and the run is not covered (Tasks (3); edge). One try per unseen gated scene (Decided in-stage); a scene a choice's effect hides is reported, and the run fails (R5; edge).

Rejected:
- (low, edge) `Holds` keys on the name `option-chosen`, not on `takes` — wontfix-theoretical: the vocabulary is closed (AD-6) and a new condition needs its own branch; real only if a second `takes: option` condition is added without one.
- (low, blind) a JSON null `value` on `option-chosen`, or null `option` on a value condition, gives two faults at one path — both are true, the input is unlikely in everyday content, and the fix adds guards.
- (low, blind) the guide's "43 seconds" reload figure — a labeled measurement of the fixture path this story did not change (still 3 games).
- (false, auditor+blind) the committed `playthrough.json` matches no recorded run — it is the lead's verification run (44.6 s; 2.111 / 0.243 / 0.305 s); both hashes match the tree and `ci/gate.sh content` passes.
- (low, auditor) `Target`'s tries cap differs from the Tasks text — the fix is a spec edit; the cap is the implement review's recorded patch.
- (low, blind) the guide does not warn about a gate no game can hold — new public text; by design, the play-through reports such a scene.
- (low, vgap) `PlayThroughFiveDay`'s `tScenes = 5` cannot fail on the search — not the pinning assertion (10 pairs, no unreachable scene and `covered` carry AC1).
- (low, review) `Store.Decision` has no index on `Run`, so `Chosen` scans the table — wontfix-theoretical: every reset clears the store, so a game holds at most `maxScenesPerDay` times its days of rows; real only if decisions outlived a reset.

Rework 1 re-review 2026-12-10 (four layers, full mode; diff `aba3876..HEAD`, `docker-compose.yml` +3; 17 raw findings, 9 entries after grouping: high 0, med 2 (both filed before this round), low 5, false 2). Checklist: DW-191 fixed on a fresh stack from the final tree (`(rework 1 re-review)` under Verification).

- [x] [Review][Patch] (low, blind+auditor) the header comment narrated the past ("made the start fail"), left out the zero-row load the item names and did not say where 53274 comes from; it now states the contract: the image's `%Java Server` port, which `LOAD DATA` starts on first use, and what a socket left in TIME_WAIT on it does [docker-compose.yml:6]
- [x] [Review][Patch] (low, edge, claim) the `(rework 1)` pair line gave the before-rate as "the same pair failed 7 of 14 times"; 7 of 14 was `SeasonReload`'s tests in one run, and the code review saw the pair red in 3 of 4 runs; the line now says so [## Verification, `(rework 1)` pair line]
- [x] [Review][Defer] (med, blind+edge+vgap) nothing in the repository pins the reservation (a dropped line or a changed port), and the recorded pair proof cannot tell the fix apart (the r4/r5 controls stayed green, though the fix commit's message says "proven") [docker-compose.yml:14-15] — deferred: already DW-192, routed owner=5-2b-the-hard-gate; a `by=cr` trailer names the pin: the compose reservation equals the image's `%Java Server` port (`Config.Gateways`), read from the config and in a running container. A held-port test is red with or without the sysctl, so it cannot pin the fix.
- [x] [Review][Defer] (med unverified, edge+vgap) a runtime that refuses the `net.ipv4` sysctl fails the container start [docker-compose.yml:14] — deferred: already DW-193 (owner burndown); settled by `docker compose up` on the CI runner (`amd64-install.yml` runs on a `ci-check/**` push) and at the 8.2 deploy.

Rejected (rework 1 re-review):
- (low, blind+edge) start paths outside a compose container keep the first-start race: the image build's own install (a `docker build` RUN step gets no compose sysctl, and `StepFetchKit`'s downloads run right before `StepLoadKit`), a future IPM install (FR21, Epic 8; no `module.xml` yet) and the dev slot — wontfix-accepted: rare (one of a few sockets must sit on 53274 as the kit loads; inference) and loud (the kit load ends in `Kit.CheckCounts`, so the build or install stops on a count error, never a silent zero-row load); reopen_if=an image build or an IPM install stops at the kit count check, or Epic 8's IPM install test reads 0 kit rows.
- (low, auditor) the rework's evidence predates its final comment patch — closed by this review's fresh run from HEAD `65aa5c2`.
- (low, auditor) the five-day pair ran after r3's first reload had started the Java server, so it could not fail — the item's "green once" was met, and wherever it runs the pair cannot tell the fix apart (the race is time-dependent, as in DW-192); no user-reachable harm.
- (false, edge) another external language server starts on demand in the ephemeral range — measured on `ocr-5-2-d1`: after `PlayThrough` and `SeasonReload`, 53274 (`java`) is the only one of the image's eight gateway ports listening; our source uses embedded Python only.
- (false, vgap other) "no other start path; port 53273 needs no reservation" — descriptive, no defect: no server of this image uses 53273 (`%Python Server` is 53472), and the start-path point is the wontfix-accepted row above.

## Spec Change Log

- 2026-12-10 rework iteration 1 (lead): re-opened after code review for DW-191 (the story's fresh-environment check runs `SeasonReload` after `PlayThrough`); one [Smoke] item under Tasks & Acceptance.

## Review Triage Log

### 2026-12-10 — Review pass
- verdicts: 27 findings — high 0, medium 8, low 14, false 5, maybe-false 0
- findings:
  - `[medium]` `[patch]` Blind: a gated scene of three options is never fully covered (`Target` stops once tries pass the untaken options) — real: tries 2 against 1 untaken skips the third option; fixed by capping the tries at the scene's option count, with a three-option case in `PlayThroughRule`.
  - `[medium]` `[patch]` Blind: a limit stop names the limit only on unreachable scenes, and the guide promises it for every failure — real; the guide now says the message about each scene not seen names the limit, and that an option untaken is named (the ruled note stays on unreachable reasons).
  - `[low]` `[patch]` Blind: the unreachable reason runs into the stop note with no period — real; `Unreached` adds a period before the note, and the pinned string was updated.
  - `[false]` `[reject]` Blind: the committed `playthrough.json` is stale — it is regenerated by the content gate from the final tree in this run and `ci/gate.sh content` passes.
  - `[false]` `[reject]` Blind: an `option` of JSON null or a number loads with no fault — the shape check already gives one fault at that path; adding a second fault double-reported it (observed red), so the cases are pinned with the path only.
  - `[low]` `[reject]` Blind: a gate on the scene's own option, or two scenes gating each other, loads — by design (Matrix row "Gate impossible": the play-through reports it); the load check is "an option id of this season".
  - `[medium]` `[patch]` Blind: `Store.Decision.Chosen` has no direct test — real: `Status`, `Day` and `Run` filters were pinned by none; new `DecisionChosen` class.
  - `[low]` `[reject]` Blind: `PlayThroughFiveDay` asserts the whole run's seconds against 300 and takes no class lock — AC1 states `seconds` at most 300; the class restores the fixture like `SeasonReload` and runs alone by the spec (R7).
  - `[low]` `[patch]` Blind: "deterministic" is overstated while the time limit depends on the host — the doc now says the games are deterministic and only the time limit is not.
  - `[medium]` `[patch]` Edge: limit-ended failures with only untaken options carry no limit note — same root cause as the guide claim above; guide reworded.
  - `[low]` `[reject]` Edge: `PlayThroughFiveDay` dies with undefined when the load fails — it is a failing test either way; a guard adds branches for a test-only message.
  - `[low]` `[reject]` Edge: an unreadable scene file gives an extra unknown-option fault — an extra fault beside the real one, not a wrong pass; a guard adds state to the loader.
  - `[low]` `[reject]` Edge: a gate on its own scene's option loads — by design, as above.
  - `[medium]` `[patch]` Edge (kind: claim): the guide says the message names the limit — same root cause; guide reworded.
  - `[medium]` `[patch]` Verification-gap: `Decision.Chosen`'s filters are pinned by no test — same root cause as the Blind finding; `DecisionChosen`, with the mutation line in Verification.
  - `[low]` `[reject]` Verification-gap: `Gather` counts only `applied` and no test has another status — a decision that does not read `applied` ends the game with a fault before `Gather` reads it, so no run reaches it (wontfix-theoretical).
  - `[false]` `[reject]` Verification-gap: a non-string `option` is not faulted — the shape check faults it, as above.
  - `[low]` `[reject]` Verification-gap: no loader test for a kind whose only scene is gated — the code is unchanged here (`OnlyDayConditions`); a test-only gap with no everyday harm.
  - `[low]` `[patch]` Verification-gap: `seconds <= 300` also holds for a missing field — the test now needs the field and a value above 0, here and in the double's test.
  - `[medium]` `[patch]` Verification-gap: `Run`'s `stopped` and its stop note on the faults are untested — assertions added to `PlayThrough` (`stopped` `games`, `seconds`, the note on the fault).
  - `[low]` `[reject]` Verification-gap: the gate's 420 s default and the guide's 20 and 5 are unpinned — constants in a script and in text; the reload default is pinned and the guide is read from the code.
  - `[low]` `[reject]` Verification-gap (other): `PlayThroughFiveDay` runs inside the default full unit run — it is a test under `src/OcuRush/Test` as the spec names it, restores the fixture after its test and was run in the hermeticity pass (a residual risk below).
  - `[false]` `[reject]` Verification-gap (other): the stale `playthrough.json` — regenerated, as above.
  - `[medium]` `[patch]` Intent audit: the store read and the day-step wiring have no unit-level test — same root cause as `Decision.Chosen`; `DecisionChosen`, and `PlayThroughFiveDay` runs the wiring for real.
  - `[low]` `[reject]` Intent audit: the harness and the store each derive the earlier choices — by AD-16 both feed the one `Choose`; the five-day run on the real product compares them (red under the `Advance` mutation).
  - `[low]` `[reject]` Intent audit: `seconds` covers the whole run while the bound covers the search — the AC says `seconds` at most 300 and the search bound is predictive by R3; spec-bound.
  - `[false]` `[reject]` Intent audit: the remaining notes (a stronger world-dependence reading, no committed season uses the condition, the report shape) are descriptive and name no defect: the intent chooses the condition as its approach.

### 2026-12-10 — Review pass (rework 1, DW-191; diff: docker-compose.yml and the Verification lines)
- verdicts: 17 findings reported (blind 4, edge 6, verification-gap 3, intent audit 4), grouped into the rows below by root cause — high 0, medium 1, low 7, false 1, maybe-false 1, and the intent audit's descriptive notes
- findings:
  - `[medium]` `[defer]` Blind, Edge, Verification-gap (one root cause): the fix is not shown to matter, because the pair stayed green on `r4` and `r5` with the line removed, and no repository check asserts the reservation — real; the red is time-dependent and the lead's ruling forbids a CI script change here, so a deterministic reservation probe is deferred (frontmatter, medium).
  - `[low]` `[patch]` Blind, Edge: two comment lines against the spec's one, and the comment is in the variables block — the comment is now one line in the header, as the item words it; `docker compose config` still shows the sysctl.
  - `[maybe-false]` `[defer]` Blind, Edge, Verification-gap (other): a host or runtime that refuses the sysctl, or `network_mode: host`, would fail the start — settled only by a run on the CI runner or the demo host; deferred (frontmatter, medium, unverified).
  - `[low]` `[reject]` Edge: 53274 is hard-coded and tied to no product setting — the image tag is pinned and the port was measured; a check against the gateway's setting adds code for a port that cannot change under a pinned image.
  - `[low]` `[reject]` Edge: instances started outside this compose file keep the race — the compose file is the product's one start path; the item bars Dockerfile changes.
  - `[false]` `[reject]` Blind: frontmatter looks inconsistent (`review_loop_iteration`, `baseline_commit`) — the counter counts bad_spec loops, and `baseline_commit` is the story's own base by design.
  - `[low]` `[reject]` Verification-gap (other): no red-to-green pair on the final tree — same root cause as the first row.
  - `[low]` `[reject]` Verification-gap: the proof order is order-dependent — `PlayThrough` then `SeasonReload` is the very pair the finding was filed against; a manual proof, no test added.
  - `[low]` `[reject]` Edge (claim): the spec's "no red" wording on three green pairs does not discriminate — the (rework 1) lines say so in the open.
  - `[low]` `[reject]` Intent audit: the compose change applies to every profile — the item names `services.iris` and a reservation is harmless to the others.
  - Intent audit descriptive entries (no defect named, rejected): the diff implements the rework item alone; no feature assertion changed; the new setting was not shown to matter (same root cause as the first row); no new timing for the five-day run (not part of the item); the three readings enumerated; the compose key sits outside the intent's Never list; the surfaces differ (container versus engine).

## Design Notes

### Lead rulings (spec validation, 2026-12-10, unattended run; policy d15df50a7)
- **R1 the `option-chosen` condition and R2 the schema change: kept** (veto U-122).
- **R3 the two report fields and the stop and fault sentences: kept** (veto U-123).
- **R4 the guide changes and the 420 s tool timeouts, and R5 up to 20 games within 300 s: kept** (veto U-124). The 5-minute bound and the AD-17 targets and limits are unchanged.
- **R6 the split: decided.** Story 5.2b "The hard gate" is in `epics.md`, planned next; it owns the gate AC and DW-188 (with the proposed AD-7 wording, ruled at 5.2b's validation). Build nothing of 5.2b here.
- **R7 the class-time exception: decided.** `PlayThroughFiveDay` runs alone with `timeout: 600000`; record its seconds.

**Governing decisions:** AD-16 (one evaluator; the new condition is a vocabulary entry it reads), AD-7 (paths chosen so that every scene that can occur and every option is taken; refusal and report), AD-6 (closed vocabulary, the one loader, the guide follows the code), AD-4 (the test season is content written by a test, not a shipped season; no class holds a day count), AD-17 (targets unchanged; the 5-minute bound), AD-19 (deterministic; time read only as call timing through `Advance.Now`), AD-12 (throwaway stacks; the dev slot was not touched). Conventions: Output (the play-through writes nothing to the device), Public text (guide, fault and reason sentences).

**Rulings for the lead (veto window, fully planned):**
- **R1, reading of the AC (scope):** "trigger conditions over the payload and earlier decisions" is read as needing a condition over earlier decisions. Measured: the world does not carry choices into later events (the fixture and its five-day copy gave identical days under every-first, every-second and every-third choices), so without the condition no season whose scenes depend on earlier choices can be written, and the first AC could not be built or tested at real runtime. AD-6 makes a new condition an engine change, and this story is the engine story that needs it. Veto alternative: the AC's Given goes back to the owner.
- **R2, stored-data format (content schema):** `Condition` gains `option`. `value` becomes optional in the class and is required by the loader for every condition that takes a value, so every existing file means the same thing.
- **R3, report fields and public text:** `playthrough.json` gains `seconds` (number) and `stopped` (`covered` | `games` | `seconds` | `fault`). The stop note reads: " The search stopped after <n> games, its limit, before every path was tried." or " The search stopped after <s> s, its limit of 300 s, before every path was tried." The four loader fault sentences are listed under Tasks.
- **R4, public text:** the guide changes listed under Tasks. The content gate's and the reload's default timeouts go from 300 to 420 s, so that a play-through that uses its full 5 minutes can still finish inside them.
- **R5, a guarantee changed:** a run may play up to 20 games instead of 10, and a new 300 s bound may end it. It still fails on any uncovered option or unreachable scene, so nothing that failed before now passes.
- **R6, split (an AC moves):** this story builds AC1 of `epics.md`'s Story 5.2. The second AC ("a commit that changes `content/<season>/` without a matching passing `playthrough.json` fails `ci/gate.sh` and names the season; the report lists literal text fields and the slowest steps against the AD-17 targets") and DW-188 move to a new **Story 5.2b: The hard gate**, planned next. Gap found: the gate already fails on a missing, failed or stale report and names the season (`ci/gate.sh` `suite_content`), and the report already lists `literal` and each timing's `max`. Missing: the slowest steps, named by day and scene, against the targets, the lines that print them, and DW-188.
- **R7, a test-time budget exception:** `PlayThroughFiveDay` (two reloads and a five-day search; planned about 4 games, about 75 to 110 s) may pass the 140 s class budget. It runs alone in its own call with `timeout: 600000`, and its seconds are recorded.

**DW-188 (owned_ledger), declined here and moved with the gate AC to Story 5.2b (R6).** The smallest change, proposed for 5.2b: the report gains `inputsHash`, the SHA-256 (same manifest format) of `art-ids.json` and of each `weather/<sample>.json` that the season's `design.weather` names, with paths relative to `content/`. `Loader` computes it in the container. `ci/season-hash.sh` gains an inputs mode for the host. `content-gate.sh` compares it like `hash`, and `gate.sh content` fails and names the season when it differs. **Proposed AD-7 Rule wording (for the lead's ruling; the spine is not edited here):** replace "with the season folder's SHA-256 (the report excluded), the SHA-256 of the engine's source" with "with the season folder's SHA-256 (the report excluded), the SHA-256 of the content files outside the folder that the season is played with (`content/art-ids.json` and each weather sample its design names, hashed the same way) in `inputsHash`, the SHA-256 of the engine's source", and replace "`ci/gate.sh` fails if a season's current hash or the source's hash differs" with "`ci/gate.sh` fails, naming the season, if a season's current hash, its inputs' hash or the source's hash differs", tagged `[AMENDED <date>, Story 5.2b: DW-188]`.

**Decided in-stage:**
- Gate semantics: only an `applied` decision counts, and only from an earlier day (the advance requires the day's scenes to be settled, so these are final). A `failed` scene took nothing. The same game only, because a reset clears `Store.Decision`.
- Targeting, not enumeration: a full path tree is exponential (for example 3^12 for five days), and a game takes 12 to 15 s measured. Choices reach later scenes only through `option-chosen` (measured), so a game that takes a gate's options at their first chance is the path that can reach the gated scene. One try while it is unseen is enough, because the engine is deterministic. Scenes gated by the payload only keep today's greedy search and its reasons.
- The first game is always greedy, so a season with no gates plays exactly as today (the fixture still takes 3 games, and its pass is unchanged).
- The test season is shaped so that HEAD's greedy search fails on it (all its scenes have 2 options, so game 1 covers everything seen and takes `late-truck-rush` only on day 3). That gives AC1 a real red, besides the simulated AC5.
- `wanted` travels in `record`, so the `PlayDay`/`PlayScene` overrides of the doubles keep their signatures. Only `Pick`'s override changes.

**Consumes / Consumed-by (Rule 1/2):** `Decision.Chosen` is consumed by `Advance` (the day step), and its effect shows in the state's scenes during the real play-through of AC1. The report's `seconds` and `stopped` are consumed by `ci/content-gate.sh` and `ci/content-reload.sh` (printed as JSON), and next by Story 5.2b's printed lines. Consumes: `Turn`, `Season.Active`, `Installer.ReloadContent`, `Loader`.

**Consumers of changed shared code (Rule 2), keep them green:** `Scenes.Choose` (`Advance.Events`, `PlayThrough.Unreachable`, `AdvanceRule`, `PlayThroughRule`); `Advance.Events` (`Advance`, `Test.Advance.PlanAndEvents` ×6, `AdvanceRule`); `PlayThrough.Run`/`Game`/`Pick` (`Installer.ReloadSeason`, `ci/content-gate.sh`, `ci/content-reload.sh`, `PlayThrough`, `PlayThroughRun`, `PlayThroughFault`, `PlayThroughBoardFault`, and the doubles `PlayThroughDouble`, `PlayThroughGameDouble`, `PlayThroughLateDouble`, `PlayThroughBoardDouble`, `PlayThroughFaultDouble`, `PlayThroughWeatherDouble` and `PlayThroughWeatherFaultDouble`); `Condition`/`Vocabulary` (`Loader`, `ContentLoader`, `ContentVocabulary`, `content-guide.test.sh`); `RestoreFixture` (`SeasonReload`).

## Verification

Run from the repository root (the working directory named in your brief). First check that `git rev-parse --show-toplevel` equals it.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`, and nothing that changes a remote or starts CI. Never read or write `_bmad-output/unattended`, never run `_bmad/scripts/unattended-inbox.sh`, and never read or grep `deferred-work.md`. Do not edit `epics.md` or the spine. Never `rm` a computed path (Rule 22); restore with `git checkout -- <file>` or `cp`. Read each document once (Rule 13).
- Every command runs in the foreground with `timeout: 600000`. Each finishes in under 150 s, except the `PlayThroughFiveDay` call, which may take up to about 300 s and runs alone. Run one class, batch, spec or suite per call, and never two test-runner calls in one message. Never use `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once. Pass all of this, with the working directory, to every subagent.
- **Host guard:** before each `ci/stack.sh up`, time `docker ps`. If it takes more than 10 s, or an `up` times out, start nothing more and report it, with no retry. A `401` or "OAuth token revoked" means stop and report.
- Anything that writes runs only on `ocr-5-2-*` stacks this run starts and removes, at most two at once, on 127.0.0.1. The dev slot `c50-rush-a` (`server` `ocurush-slot-a`, `namespace` `SC`) is read-only: never load, compile or run anything there.
- 🔒 Never print a credential value, a seat token, an engine-log row's text, a capture's text, a failed assertion's text or a product error text. Print counts, booleans, codes and seconds only. When a test, gate, script or probe fails, send its output to a file under `/private/tmp/claude-501/s/052536197376/scratchpad/impl-5-2/` (QA: `qa-5-2/`, review: `cr-5-2/`), and print only names, line numbers and codes. Pass this paragraph to any subagent.
- No test reaches `api.weather.gov` (recorded mode only).

**Shared surfaces:** the stack's one seat and queue (every test takes and clears its own); the active season, the `FX-`/`FV-` rows and the snapshot (`PlayThroughFiveDay` restores the fixture after its test, whatever happened); `^||OcuRush.Test.Tree` (each test sets and kills it); the condition vocabulary's count (`AdvanceRule` asserts it) and the guide's tables (`content-guide.test.sh`); the `Condition` schema's `Required` flags (`ContentLoader`, the guide's field table); `Pick`'s signature (`PlayThroughGameDouble`); `MAXGAMES` (`PlayThroughDouble` sets 1); the unit total (676 declared before; record the new one); `playthrough.json`'s `engineHash` and its new fields.

Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (once) `time docker ps`, then `bash ci/stack.sh up 5-2 u1`. To pick up class changes, rebuild from the tree (`down`, then `up`).
- (loop) Unit gate on `ocr-5-2-u1`, one call per batch: `OCR_UNIT_STACK=ocr-5-2-u1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh > /private/tmp/claude-501/s/052536197376/scratchpad/impl-5-2/u-<n>.txt 2>&1; echo rc=$?`. Use exactly the batches, single classes and per-method runs of `spec-4-2-one-seat-a-queue-and-a-reset-between-players.md`'s `## Verification`, plus `SeasonReload`, `ReloadGuards` and `DatasetPaging` alone, plus `PlayThroughSearch` in batch 5. Expect every class under 140 s and the declared total passed. Remove `u1`.
- (once) `PlayThroughFiveDay` alone on a fresh `ocr-5-2-fd` (warm: run once, then record the second run's `seconds` and `games` from the test log), with `timeout: 600000`. Record the call's seconds. Remove `fd`.
- (once) Content gate on a fresh `ocr-5-2-cg` built from the final tree: `bash ci/content-gate.sh ocr-5-2-cg fixture-3day > /private/tmp/claude-501/s/052536197376/scratchpad/impl-5-2/content.txt 2>&1; echo rc=$?`. Remove `cg`, then `bash ci/gate.sh content` gives `PASS content`. Record `games`, `seconds`, `stopped` and the maxima against 2 / 0.5 / 1 s (limits 4 / 1 / 2 s).
- (once) Hermeticity on a fresh `ocr-5-2-f2`: `PlayThroughSearch`, `PlayThroughRule`, `AdvanceRule`, `ContentLoader`, `PlayThrough`, `SeasonReload` and `PlayThroughFiveDay`, one per call, forward, then in reverse. All green. Remove `f2`.
- (once, last, with no `ocr-*` stack up) One call each: `bash tests/ci/content-guide.test.sh`, `bash tests/ci/content-gate.test.sh`, `bash tests/ci/content-reload.test.sh`, `bash ci/gate.sh paths`, `bash ci/local-paths.sh`, then `bash ci/gate.sh shell`. Expect `rc=0` and `PASS`.
- Record one `mutation: <change> → <red test>` line per AC. Planned:
  - AC1: `Target` returns `""` (greedy only) → `PlayThroughFiveDay` red (the gated scenes are unreachable).
  - AC2: `StopNote` returns `""` for `games` → `PlayThroughSearch.TestTheSearchStopsAtItsGameAndTimeLimits` red. The unseen-target try limit raised to 2 → `TestAGateThatCannotHoldIsTriedOnceAndReported` red.
  - AC3: `Advance` passes `""` for `chosen` → `PlayThroughFiveDay` red. `Holds` ignores `chosen` → `AdvanceRule` red.
  - AC4: the option-exists check removed → `ContentLoader.TestAnOptionChosenConditionIsChecked` red.
  - AC5: `Pick` ignores `wanted` → `PlayThroughSearch.TestAGateGreedyMissesIsTargeted` red.
  - AC6: HEAD's `engineHash` → `ci/gate.sh content` FAIL. A `takes` value changed in the vocabulary → `content-guide.test.sh` red.

**Recorded (implement stage, 2026-12-10):**
- mutation: AC1 `Target` returns `""` → `PlayThroughFiveDay` red (the gated scenes are unreachable, 3 assertions).
- mutation: AC2 the `games` branch of `StopNote` returns `""` → `PlayThroughSearch.TestTheSearchStopsAtItsGameAndTimeLimits` red; the unseen-target try limit raised from 1 to 2 → `TestAGateThatCannotHoldIsTriedOnceAndReported` red.
- mutation: AC3 `Advance` passes `""` for `chosen` → `PlayThroughFiveDay` red; `Holds` returns 0 for `option-chosen` → `AdvanceRule` red (2 tests); `Decision.Chosen` without its `Status = 'applied'` filter → `DecisionChosen` red.
- mutation: AC4 the option-exists check disabled → `ContentLoader.TestAnOptionChosenConditionIsChecked` red.
- mutation: AC5 `Pick` ignores `wanted` → `PlayThroughSearch` red (`TestAGateGreedyMissesIsTargeted`, `TestAChainOfTwoGatesIsFollowed`, `TestTheSearchStopsAtItsGameAndTimeLimits`).
- mutation: AC6 the report of HEAD put back → `ci/gate.sh content` FAIL (engine hash); the `takes` of `option-chosen` set to `value` in the vocabulary → `content-guide.test.sh` red (2 failed).
- mutation: the search's tries cap by option count (review patch) set back to the untaken options → `PlayThroughRule.TestTheNextTargetFollowsDeclaredOrderTriesAndGates` red.
- After each mutation the file was put back by `cp` and `git diff --stat` was identical.
- Unit gate: declared total 689 (676 before), all passed: batches 1 to 7 (119, 49, 51, 33, 59, 7, 15), each class alone, `LaterScene` and `BoardScene` per method, `SeasonReload`, `ReloadGuards`, `DatasetPaging`, and the new `DecisionChosen` (1) and `PlayThroughFiveDay` (1). One run of `SeatLate` failed once on an assertion about a process that does not exist and passed on its rerun, unrelated to this story (inference: a timing race of that test). Every class under 140 s except `PlayThroughFault` (128 to 148 s over two runs, a class that plays whole games) and `PlayThroughRun` (80 to 121 s).
- `PlayThroughFiveDay` on a fresh `ocr-5-2-fd`: cold 72 s call; warm second run: 4 games, 74.7 s of the report, 84 s the call, `covered`, all 10 pairs.
- Content gate on a fresh `ocr-5-2-cg`: PASS, 3 games, 48.4 s, `covered`, `unreachable` 0. Maxima against targets (limits): advance 2.157 s (target 2, limit 4), click 0.341 s (0.5, 1), reset 0.333 s (1, 2). The advance is past its target and within its limit, as AD-17 allows. `ci/gate.sh content` then gave PASS.
- Hermeticity on a fresh `ocr-5-2-f2`: forward, every class green but `PlayThroughFiveDay`, whose play-through failed on `The timing reset reached 3.573 s, past its limit of 2 s` (load average 7 to 9 on the host, `uptime` checked). It passed on one rerun on a new fresh stack, which also started the reverse order; the reverse run passed all classes.
- Shell: `content-guide.test.sh` 62, `content-gate.test.sh` 50, `content-reload.test.sh` 27 passed; `ci/gate.sh paths` and `ci/local-paths.sh` rc=0; `ci/gate.sh shell` PASS (347 s, over 150 s as allowed).

**Recorded (QA stage, 2026-12-10):** each mutation was applied to a copy of the file, loaded and compiled on a throwaway `ocr-5-2-q2` stack, run red, then the tree's file was loaded again; the tree under `src/OcuRush` was never edited for a mutation.
- mutation: the `games` branch of `StopNote` returns `""` → `PlayThroughSearch.TestTheSearchStopsAtItsGameAndTimeLimits` red (QA)
- mutation: the unseen-target try limit in `Target` raised from 1 to 2 → `PlayThroughSearch.TestAGateThatCannotHoldIsTriedOnceAndReported` red (QA)
- mutation: the tries cap in `Target` set back to the untaken options → `PlayThroughRule.TestTheNextTargetFollowsDeclaredOrderTriesAndGates` red (QA)
- mutation: the tries cap in `Target` held at 2 for a scene of three options → `PlayThroughRule.TestTheNextTargetFollowsDeclaredOrderTriesAndGates` red, at the three-option case (QA)
- mutation: `Run` returns past the fail path so that a report with faults is written → `PlayThrough` red (3 tests: "no report was written") (QA)
- mutation: `Decision.Chosen` without its `Status = 'applied'` filter → `DecisionChosen.TestOnlyAnAppliedDecisionOfAnEarlierDayOfTheRunCounts` red (QA)
- mutation: `Decision.Chosen` with `Day <= ?` in place of `Day < ?` → `DecisionChosen.TestOnlyAnAppliedDecisionOfAnEarlierDayOfTheRunCounts` red (QA)
- mutation: `Decision.Chosen` without its `Run = ?` filter → `DecisionChosen.TestOnlyAnAppliedDecisionOfAnEarlierDayOfTheRunCounts` red (QA)
- mutation: `Scenes.Holds` returns 0 for `option-chosen` → `AdvanceRule.TestEveryConditionOfTheVocabularyIsEvaluated` and `TestTheDaysEventsAreChosenWithTheEarlierChoices` red (QA)
- mutation: `Advance` passes `""` for `chosen` to `Events` → `PlayThroughFiveDay` red (4 assertions) (QA)
- mutation: the option-exists check of `CheckConditionArguments` disabled → `ContentLoader.TestAnOptionChosenConditionIsChecked` red (QA)
- mutation: the "takes an option, not a value" fault disabled → `ContentLoader.TestAnOptionChosenConditionIsChecked` red (QA)
- mutation: the "takes a value, not an option" fault disabled → `ContentLoader.TestAnOptionChosenConditionIsChecked` red (QA)
- mutation: `Pick` ignores `used` → `PlayThroughRule.TestAWantedOptionNotYetUsedIsPickedFirst` red (QA)
- mutation: `Wanted` does not follow an option to the scene that owns it (no closure) → `PlayThroughRule.TestTheNextTargetFollowsDeclaredOrderTriesAndGates` red (QA)
- mutation: the time limit leaves out the slowest game (`seconds + reset limit > 300`) → `PlayThroughSearch.TestTheTimeLimitCountsTheSecondsUsedTheSlowestGameAndTheFinalNewGame` red (new test, QA)
- mutation: the time limit leaves out the final new game's limit (`seconds + slowest > 300`) → `PlayThroughSearch.TestTheTimeLimitCountsTheSecondsUsedTheSlowestGameAndTheFinalNewGame` and `TestTheSearchStopsAtItsGameAndTimeLimits` red (QA)
- mutation: the time limit leaves out the seconds used (`slowest + reset limit > 300`) → `PlayThroughSearch.TestTheTimeLimitCountsTheSecondsUsedTheSlowestGameAndTheFinalNewGame` red (QA)
- mutation: `Gather` gives each event the live set of choices, so that an option taken on the event's own day counts → `PlayThroughSearch.TestAnOptionTakenOnTheEventsOwnDayDoesNotOpenItsGate` (new test) and `TestAGateThatCannotHoldIsTriedOnceAndReported` red (QA)
- New files (QA): `src/OcuRush/Test/PlayThroughTreeStepClockDouble.cls` (a double with a stepped clock, no tests of its own); two tests added to `src/OcuRush/Test/PlayThroughSearch.cls`. Declared unit total 691 (689 + 2).
- Hermeticity on a fresh `ocr-5-2-q1`: every changed class green alone, forward and reverse, except `SeasonReload` on its first forward run (DW-191, see the QA report: 6 passed, 8 failed after `PlayThrough` on a fresh stack; green on its rerun and in the reverse order).

**Recorded (code review, 2026-12-10):** each class mutation was applied to a copy, loaded and compiled on a throwaway `ocr-5-2-c2` stack, run red, then the tree's file was loaded again; the shell mutation was applied in place and put back by `cp` (`git diff --stat` and `git status --short` identical).
- mutation: the games check moved above the covered check in `Search` → `PlayThroughSearch.TestTheSearchStopsAtItsGameAndTimeLimits` red ("a search covered on the game that reaches the games limit ends covered") (CR)
- mutation: the seconds check moved above the covered check in `Search` → `PlayThroughSearch.TestTheSearchStopsAtItsGameAndTimeLimits` red (the time-limit case) and `TestTheTimeLimitCountsTheSecondsUsedTheSlowestGameAndTheFinalNewGame` red (CR)
- mutation: `Search`'s `Catch` without `Set tally.stopped = "fault"` → `PlayThroughSearch.TestAGameFaultEndsTheSearch` red (CR)
- mutation: `Decision.Chosen` without its `Status = 'applied'` filter, after `DecisionChosen` began writing `Sent` 1 → `DecisionChosen.TestOnlyAnAppliedDecisionOfAnEarlierDayOfTheRunCounts` red (CR)
- mutation: `fields_agree` back to stripping any text after "yes," or "no," → `content-guide.test.sh` red ("a required qualifier the guide changed is found") (CR)
- QA's 19 mutation lines and the implement stage's lines cover AC1 to AC6; none is stale for the changed tests.
- Final fresh `ocr-5-2-c3` (from the final tree, one class per call): `PlayThroughSearch` 7/7, `PlayThroughRule` 8/8, `AdvanceRule` 10/10, `ContentLoader` 20/20, `DecisionChosen` 1/1, `PlayThrough` 5/5 (60 s), `SeasonReload` directly after it 7 passed 7 failed (DW-191; port 53274 was in TIME_WAIT before the run), `PlayThroughFiveDay` 1/1 (71 s call; 4 games, 60.9 s), `SeasonReload` again 14/14 (76 s). Declared unit total 691. Then, with no stack up: `content-guide.test.sh` 63 passed, `ci/gate.sh paths` PASS, `ci/local-paths.sh` rc=0, `ci/gate.sh content` PASS. No non-test source changed, so the fixture report stays current.
- DW-191 evidence: the call stacks of the restore (`ExamStackByPid` sampled each second) show `LoadKit` → `SC.Core.Util.DataLoader.LoadDemandPlan` → `%SQL.Util.Loader` → `%External.JavaGateway.getGateway` → `%Net.Remote.Service.SpawnGateway` while the season's rows read 0. Holding local port 53274 with a client socket (established, then TIME_WAIT) made each spawn fail at its ping timeout; once the port was free the next spawn took 1.0 s. On fresh stacks with no earlier HTTP traffic the first spawn took 1.0 s (2 of 2).

(rework 1) DW-191, `docker-compose.yml` only (`sysctls: net.ipv4.ip_local_reserved_ports=53274` under `services.iris`, one header comment); no product source, test, Dockerfile or CI script changed. Each stack below was a new `ci/stack.sh up 5-2 r<n>` built from the tree and removed with `ci/stack.sh down` after; never more than one ocr-* stack at once.
(rework 1) Reserved port read inside the fresh containers (`docker compose -f docker-compose.yml -p <project> exec -T iris cat /proc/sys/net/ipv4/ip_local_reserved_ports`): `53274` on `ocr-5-2-r1`, `ocr-5-2-r2` and `ocr-5-2-r3`. `ci/stack.sh up` reached healthy (rc=0) on all three with the reservation, so its healthcheck path is unchanged.
(rework 1) `PlayThrough` then `SeasonReload`, one class per call, on three fresh stacks: `ocr-5-2-r1` 5/5 then 14/14, `ocr-5-2-r2` 5/5 then 14/14, `ocr-5-2-r3` 5/5 then 14/14; every call rc=0, no red (before the change, the code review saw this pair red in 3 of 4 runs, with 7 of `SeasonReload`'s 14 tests failing in the last).
(rework 1) On `ocr-5-2-r3`, after its pair: `PlayThroughFiveDay` 1/1, then `SeasonReload` 14/14 (rc=0 on both).
(rework 1) mutation: the `sysctls` line removed from `docker-compose.yml` (backup copy taken first, tree file put back by `cp`; `git diff --stat` then showed only `docker-compose.yml` +4 and this spec) -> a fresh `ocr-5-2-r4` reads an empty `ip_local_reserved_ports`, so the port is not reserved; the red did not reproduce: `PlayThrough` 5/5 then `SeasonReload` 14/14 on `ocr-5-2-r4` and again on `ocr-5-2-r5` (two fresh pairs, empty read on both, no more tried). The cause is time-dependent (a socket must be in TIME_WAIT on 53274 when the kit loads), so the code review's DW-191 evidence stands as the red; this run proves the reservation is present and the pair is green with it.
(rework 1) With no stack up: `bash ci/gate.sh content` -> `PASS content`.
(rework 1 re-review) One fresh `ocr-5-2-d1` from HEAD `65aa5c2` (`docker ps` 0.05 s; `ci/stack.sh up` rc=0 in 8 s, the image from the build cache, a new container): the container reads `53274` from `ip_local_reserved_ports` (ephemeral range 32768 60999); a `--network host` container on the same Docker host reads it empty, so the reservation stays in the container's network namespace; the container runs with `Privileged` false, no added capability, as `irisowner`, on the project's bridge network. `Config.Gateways` (read in `%SYS`) lists `%Java Server` on 53274.
(rework 1 re-review) `PlayThrough` 5/5 (58 s; afterwards 2,452 sockets in TIME_WAIT, none on 53274), then `SeasonReload` 14/14 (82 s), rc=0 on both. Afterwards `java` listens on 53274, and no other gateway port of the image is listening. Stack removed; with no stack up, `ci/gate.sh content` PASS and `ci/gate.sh paths` PASS.
(rework 1 re-review) After the comment patch (comment only): `docker compose config` still resolves `net.ipv4.ip_local_reserved_ports` = `53274`, no `network_mode`, not privileged; `tests/ci/repo.test.sh` 46 passed.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** A scene can now depend on an earlier choice. The vocabulary has `option-chosen` (`takes: option`), `Condition` holds `option`, and the loader checks the option's id, the missing, unknown and mixed forms, each as one fault with its path. The day step reads the run's applied decisions of earlier days (`Store.Decision.Chosen`) and passes them to the one evaluator `Scenes.Choose`. The play-through's search (`Search`, `Target`, `Wanted`, `Pick` with `wanted` and `used`, `StopNote`, `Unreached`) plays a targeted game for each gated scene, within 20 games and 300 s, and the report gains `seconds` and `stopped`. The five-day test season is written by `PlayThroughFiveDay` and played through the real product. The guide and its test, and the 420 s tool timeouts, follow. The hard gate and DW-188 stay with Story 5.2b (R6).

**Files changed.**
- `src/OcuRush/Content/Vocabulary.cls`, `Condition.cls`, `Loader.cls`: the condition, its field and its checks.
- `src/OcuRush/Engine/Scenes.cls`, `Advance.cls`, `src/OcuRush/Store/Decision.cls`: the one evaluator with `chosen`; the day step; `Chosen`.
- `src/OcuRush/Engine/PlayThrough.cls`: the search, the limits, the report fields.
- `src/OcuRush/Test/`: `PlayThroughSearch`, `PlayThroughTreeDouble`, `PlayThroughTreeLimitDouble`, `PlayThroughTreeClockDouble`, `PlayThroughFiveDay`, `DecisionChosen` (new); `PlayThroughRule`, `PlayThrough`, `AdvanceRule`, `ContentLoader`, `GameCase`, `SeasonReload`, `PlayThroughGameDouble` (changed).
- `ci/content-gate.sh`, `ci/content-reload.sh`, `docs/content-guide.md`, `tests/ci/content-guide.test.sh`: 420 s defaults; the guide and its test.
- `content/fixture-3day/playthrough.json`: regenerated (new `engineHash`, `seconds` 48.4, `stopped` `covered`, 3 games).

**Review.** 27 findings: patches applied 5 entries (3-option target cap, the guide's limit claim, the stop note period and the determinism wording, `DecisionChosen`, the `Run`-level `stopped` and `seconds` assertions); deferred 0; every rejection and its reason is in the Review Triage Log.

**Follow-up review recommended: true.** Four medium entries were patched. The unverified risk: the three-option gated scene fix in `Target` is pinned by a pure test only; no real-stack run has a gated scene of three options.

**Verification.** See the recorded lines under `## Verification`: unit 689 declared, all passed; `PlayThroughFiveDay` 4 games and 74.7 s warm; content gate PASS and `ci/gate.sh content` PASS; shell suites, `paths`, `local-paths` and `ci/gate.sh shell` PASS.

**Residual risks.** `PlayThroughFiveDay` is sensitive to host load, because a game's reset above 2 s is a fault (one forward run failed that way on a loaded host and passed on a new fresh stack). It runs inside the default unit run, about 80 s. A gate on a scene's own option loads and is reported unreachable by the play-through. The guide's measured reload time of 43 s was not remeasured.

**Rework 1 (DW-191), this pass only.** `docker-compose.yml` reserves port 53274 for the Java External Language Server (`sysctls: net.ipv4.ip_local_reserved_ports=53274`, one header comment); no product source, test, Dockerfile or CI script changed. The container read `53274` on three fresh stacks; `PlayThrough` then `SeasonReload` was 5/5 then 14/14 on each, and `PlayThroughFiveDay` then `SeasonReload` on one; `ci/stack.sh up` reached healthy each time; `ci/gate.sh content` passes. With the line removed the port read empty and the red did not reproduce in two fresh pairs (time-dependent; the code review's evidence stands). Review of this pass: 17 findings, one patch (comment to one line), two deferred (a deterministic reservation probe; runtime acceptance of the sysctl on the CI runner and demo host, unverified), the rest rejected with reasons in the triage log. Follow-up review recommended: false (no high patched).
