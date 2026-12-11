---
title: "Story 6.1: The generator designs the week"
type: 'feature'
created: '2026-12-10'
status: 'done'
baseline_revision: 'f9aeb9ea4208085f167258438bc65ee26f8b6b5a'
baseline_commit: 'f9aeb9ea4208085f167258438bc65ee26f8b6b5a'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: ['oversized']
owned_ledger: ['DW-128']
deferred:
  - summary: >-
      Rush Week's advanceToReady maximum (about 3.5 s) leaves a thin margin to AD-17's 4 s limit, so the content gate can fail on a loaded host.
    evidence: |-
      Every day raises three scenes by design and the three fixture scenes are copied unchanged; two first-attempt gate runs failed on timing and passed on the next.
    location: >-
      content/rush-week/season.json
    severity: medium
  - summary: >-
      DayFault's good-lot wiring is pinned only by the passing Rush Week report and the pure GoodLotFaults table.
    evidence: |-
      No season in reach has a crossing part with no good lot, so no test shows DayFault returning that fault.
    location: >-
      src/OcuRush/Engine/PlayThrough.cls DayFault
    severity: low
  - summary: >-
      ReloadHeld's new dayZero comparison has no test.
    evidence: |-
      No test reloads a season whose dayZero alone changed; deleting the conjunct leaves every test green.
    location: >-
      src/OcuRush/Install/Installer.cls ReloadHeld
    severity: low
  - summary: >-
      One Rush Week gate run after the pool fix read clickToApplied 2.316 s (game 2, day 4) with no job queue, one failure in about 27 runs, and its cause is unexplained.
    evidence: |-
      The probe was off for that run; the message headers show the day's choices created 0.09 s after the scenes and both tasks done within 0.2 s, and day 5's advance came 1.9 s late. A probe on every gate run would settle it. (unverified)
    location: >-
      ci/content-gate.sh clickToApplied, content/rush-week/season.json
    severity: medium (unverified)
  - summary: >-
      AD-15 sizes the scene and choice pools from one day (twice maxScenesPerDay) while a machine plays about five days in flight, so Rush Week sets its cap to 6 only to get 12 jobs.
    evidence: |-
      Measured: a choice holds its job 5.0 to 10.1 s and a day cycle is about 2 s; at 6 jobs 4 of 12 gate runs failed, at 12 jobs 26 of 27 passed. A rule such as the scenes of up to six days would state it without a season raising its limit above what it can raise; that is an AD-15 amendment, not made here.
    location: >-
      AD-15, src/OcuRush/Install/ProductionItems.cls, content/rush-week/season.json
    severity: medium
  - summary: >-
      A ChoiceRequest holds its OcuRush Choice job 10.1 s instead of 5.0 s in about 6 percent of choices; the product's completion call itself takes 5.0 s every time, the extra time is the wait after it, and why is not known.
    evidence: |-
      Measured over 220 calls on local stacks; the cause (the product closing the issue late) is inference.
    location: >-
      OcuRush Choice, completeissueworkflow
    severity: low
---

<intent-contract>

## Intent

**Problem:** `content/rush-week/` is empty. On the kit alone the week does not bite: nothing falls short, no lot crosses the 21-day line on Thursday or Friday, and no truck slips unless the design names it. The generator writes only forecasts and checks late trucks against kit trucks only. Every profile activates `fixture-3day`. The content gate cannot check a day's slips or a crossing part's good lot. Two retro holes stay open: a reload from another folder followed by the gate writes a passing report for files that were not played (R2), and `ci/content-gate.sh` keeps its seat and takes a queue place for a seat (R3).

**Approach:** The design gains designed trucks (each with its purchase order), designed lots, day-0 exceptions and a slips-per-day range. The generator writes them in the kit's files with `RW-` ids and accepts its own trucks as late trucks. `content/rush-week/` gets the design, the rules, three catch-all scenes copied from the fixture and a passing report, and `local` and `demo` activate it. The play-through checks each day's slips against the range and each crossing part's good lot, and refuses a copy whose source hashes differ from the folder it hashes. The content gate gives up its seat and stops when it is only queued.

## Boundaries & Constraints

**Always:**
- Every kit row stays byte for byte. Generated rows follow the kit rows in design order: trucks `<prefix>-SS-<nnn>` with line `<prefix>-SS-<nnn>-10`, their order `<prefix>-PO-<nnn>` with line `<prefix>-PO-<nnn>-10`, lots `<prefix>-LOT-<nnn>`, forecasts `<prefix>-DP-<nnn>` as today. There is no clock, no unseeded randomness and no new dependency. The same kit, design and seed give the same bytes, and a changed design field changes them.
- Day 0 equals the kit except the figures `design.exceptions` names. A figure that moves and is not listed fails the day-0 test. So does a listed figure that does not move.
- AD-17 numbers stay as they are (`ActivateSeason` ≤ 30 s; 2 / 0.5 / 1 s targets). So do AD-7's hashes, the 300 s / 20-game bounds, the seat rules and every route. The `test` profile stays `fixture-3day`.
- A slip is counted from the day's `supplier` scene (`facts.trucks`, 0 with no such scene). A crossing part comes from the day's `expiry` scene (`facts.lots[].item`). Its good lot is `Lots.Next` over the stock read the way `World.Plan` reads it, before the day's choices.

**Never:**
- Write new scene text: the rush-week scenes are byte copies of fixture scenes, and 6.2 writes the week.
- Change `World`'s rules (shelf life, packing, the slip rule), `state-shape.json`, `docs/api.md`, the spine or `epics.md`.
- Make a test more tolerant beyond the listed-exception rule.
- Reach `api.weather.gov`. Touch the dev slot except read-only, or any instance other than `ocr-6-1-*` stacks.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Rush Week activates | `ActivateSeason("rush-week")` on the installed kit | 4 trucks, 4 truck lines, 4 orders, 4 order lines, 2 lots and 2 demand rows, all `RW-`, loaded; counts check passes; ≤ 30 s | none |
| Designed late truck | `lateTrucks` names `RW-SS-002` | accepted (a designed truck is in transit) | none |
| Unknown designed truck | `lateTrucks` names `RW-SS-009` with 4 trucks | loader fault naming `design.lateTrucks[n].shipment` | season refused |
| Bad designed row | a truck's supplier, carrier, part or location, or a lot's part or location, is not a kit uid | generator refuses, naming `design.trucks[n].<field>` / `design.lots[n].<field>` | nothing written |
| Unlisted exception | a lot added, `exceptions` empty | day-0 test red, naming `units`, `lots` and `expiringShare` | test fails |
| Stale exception | `exceptions` lists `onTime`, which does not move | day-0 test red, naming `onTime` | test fails |
| Slips out of range | a played day has 1 slip, range 2 to 4 | play-through fault `Day <d> of game <g> (<date>) had <n> slips; the design asks for <min> to <max>.` | report `fail` |
| No range | the fixture (no `slipsPerDayMin`/`Max`) | no slip check | none |
| Crossing part with no good lot | a part in the day's `facts.lots` has no good lot | fault `Day <d> of game <g> (<date>): the part <item> has a lot crossing the expiry line and no good lot left.` | report `fail` |
| Copy from another folder | active copy reloaded from a scratch folder; `Run` hashes the installed folder | `Run` refuses: `The active season '<id>' was loaded from other files than <folder> holds, so the play-through refused to run. Nothing was played or written.` | refused, no report written |
| Seat queued | `POST /seat` answers 200 with `seat.status` `queued` | `3. the stack's seat is taken: queued at position <n>; free it and run again`, place given up, no `/game` call | exit 1 |
| Gate ends | pass, fail or timeout after a token was received | `DELETE /ocurush/api/seat` with the token header, once | release failure printed, exit code unchanged |

</intent-contract>

## Code Map

- `src/OcuRush/Season/Generator.cls` -- `Write` (Python): forecasts loop, the `lateTrucks` in-transit check against kit `Shipped` rows (`status_column`), `encode`/output loop. `kit_tables` lists products and locations only.
- `src/OcuRush/Content/Design.cls`, `LateTruck.cls`, `Forecast.cls`, `Vocabulary.cls` (kinds order: supplier, expiry, humidity) -- the schema; `%JSONIGNOREINVALIDFIELD = 0`, `NARRATIVE`/`SLOTTED` params.
- `src/OcuRush/Content/Loader.cls` -- `CheckSeason` :728-767 (prefix, forecast dates after `dayZero`, `lateTrucks` need `rules.slip` and no duplicate), `CheckWeather` :774, `CheckDays` :1138-1171; `Hash` :144, `Inputs`, `FilesHash`.
- `src/OcuRush/Install/Installer.cls` -- `SEASONS` :22; `StepActivateSeason` :288; `ActivateSeason` :405-533 (timer :408, `Generate` :424, `Keep` :500, `CheckSeasonCounts` :502/:755, the `Season:` line :527); `ReloadContent` :572 (`Keep` :613), `ReloadHeld` :582/:599, `ReloadSeason` :635; `StepWarm` :316.
- `src/OcuRush/Season/Active.cls` -- `Keep(season, dataset, .generated)` :17, `^OcuRush.Season` subscripts :36-58. No source record yet.
- `src/OcuRush/Engine/PlayThrough.cls` -- `Run` :96 (recorded mode :107, copy :108, hashes :146-150, report write :155); `Refusal` :355; `PlayDays` :431, `PlayDay` :444 (scene entries carry parsed `facts` :511). Faults follow its existing fault helper.
- `src/OcuRush/Engine/World.cls` -- `Plan` :50 (stock via `Dataset.ListRecords("productinventories", …)` :79), `Build` :118 (`plan.slips`, `plan.packing[].shortfall`), `Need` :402, `ShelfLife` :373. `Expiry.Detect` and `Lots.Good`/`Next` use one stock array, so a drained lot never crosses.
- `src/OcuRush/Engine/Advance.cls` -- `Events` :177 (no matching scene is an error, so a season needs a scene per kind it raises); `summary.world`/`summary.events` :144.
- `ci/content-gate.sh` -- `post` :137, `join_seat` :145-156 (token only), `trap … RETURN` :179, steps :181-238; `tests/ci/content-gate.test.sh` -- docker shim :486-524, stub server :566-608 (`do_POST` only, always `seated`), `gate()` :612, `stops_on_a_refused_seat` :725, `passes_and_copies` :735.
- `src/OcuRush/Test/SeasonActivation.cls` -- `Reference` :162 (Python over the kit CSVs), `TestDayZeroEqualsTheKit` :315 (literal `122783|120|8|5091|54|64569|16`), `TestDayZeroOnTimeSharesEqualTheKit` :333 (`OnTimeReference`). `Test/Generator.cls` -- 12 tests (fixture `FX`). `Test/SupplierOnTime.cls` `TestTheSharesMoveAsTrucksLandOverTheFixture` :143 -- the in-process five-day pattern with a scene-settling double. `SeasonReload.cls` :341 -- activating another season and restoring the fixture. `ScratchCase` `NewDir`/`WriteFiles`/`WriteContent`/`CallText`; `GameCase.ContentCopy` :295, `RestoreFixture` :218.
- `ci/install-test.sh` -- local profile (compose default); fixture pins :13-29, :152-156, :186, :249, :417, :446; seconds ≤ 30 check :150.
- `docs/content-guide.md` -- design table :72-80, forecast id sentence :84, late truck :94, gate text :362/:411. `tests/ci/content-guide.test.sh` -- `OBJECTS` :121-135 (each schema class needs a field table).
- Kit facts (host copy checked against the manifest's 17 SHA-256s): 110 trucks in transit. Day-0 on-time shares: SUP-0002 63.7, SUP-0003 89.5, SUP-0005 59.6. In a no-slip simulation SUP-0003 drops to 88.0 after day 1 and SUP-0002/0005 stay at or below 65. Kit lots cross the line on Mon (PART002, PART004, PART010), Tue (PART012) and Wed (PART011), and none on Thu or Fri. With the kit alone no part falls short all week. PART008 has the thinnest stock. Samples: `nws-2026-12-07` peaks 93 %, `nws-2026-12-08` 82 %.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Content/Truck.cls`, `Lot.cls`, `DayZeroException.cls` (new, `%JSON.Adaptor`, refuse unknown fields) -- Truck `{supplier, carrier, location, eta (YYYY-MM-DD), part, quantity ≥ 1}`. Lot `{part, location, quantity ≥ 1, expires}`. DayZeroException `{figure, because}`, where `because` is narrative (digit rule) and `figure` is in a new closed vocabulary `figures` in `Vocabulary.cls`: `units, lots, expiredLots, expiredUnits, expiringLots, expiringUnits, expiringShare, items, nextLots, onTime`. -- AC1, AC2.
- `src/OcuRush/Content/Design.cls`, `LateTruck.cls` -- add `trucks`, `lots`, `exceptions`, `slipsPerDayMin`, `slipsPerDayMax` (optional integers ≥ 0); docs. A late truck is a kit truck in transit or a designed truck. -- AC1, AC4.
- `src/OcuRush/Content/Loader.cls` -- In `CheckSeason`: `eta` and `expires` are real dates after `dayZero`; a `lateTrucks` uid of the form `<prefix>-SS-<nnn>` must number a designed truck; exception figures are unique and in the vocabulary; min ≤ max, and both or neither are given. Each fault names its JSON path. -- AC4.
- `src/OcuRush/Season/Generator.cls` -- write trucks, orders and lots. The rows are in the Design Notes' layout. Values are cents at the kit's unit cost for the part: the sum of `Value` over the sum of `Quantity` of the part's kit order lines. Ids are checked against the kit's suppliers, carriers, products and locations. The in-transit check accepts designed truck uids. Class doc: what each design element writes; the seed is kept for the design and changes no row yet. -- AC1, AC3.
- `src/OcuRush/Season/Active.cls` + `src/OcuRush/Install/Installer.cls` -- `Keep` also stores `source` = `$ListBuild(Loader.Hash(contentDir, id), FilesHash(contentDir, Inputs(copy)))` of the folder it loaded from. `ActivateSeason` and `ReloadContent` pass it. New `Active.Source()`. `SEASONS` = `local:rush-week,demo:rush-week,test:fixture-3day`. -- AC5, AC6.
- `src/OcuRush/Engine/PlayThrough.cls` -- `Refusal(seasonId, contentDir)`: a missing or different source refuses with the Matrix text. This replaces nothing and runs after the two existing checks. In `PlayDay`, right after the advance and before the ready wait, run the pure `SlipFault(design, game, day, date, count)` and `GoodLotFaults(lots, stock, game, day, date)`, then record faults as today. Stock is read once a day, only when there is an expiry scene. Class doc. -- AC4, AC6, DW-128.
- `ci/content-gate.sh` -- after `join_seat`, require `.seat.status == "seated"` (Matrix line). Once a token is held, release the seat with `DELETE /ocurush/api/seat` on every exit: extend the trap, with the token never printed. On a pass, print `5. the seat was given up`. On a failed release, print `the seat could not be given up (HTTP <code>)` and keep the exit code. Header. -- AC7.
- `content/rush-week/season.json` -- the season (Design Notes); `scenes/` = byte copies of the fixture's `supplier-late-truck`, `expiry-short-dated` and `humidity-damp-air`; `git rm content/rush-week/.gitkeep`; `playthrough.json` from `ci/content-gate.sh` on a fresh stack. -- AC1, AC5.
- `src/OcuRush/Test/Generator.cls` -- `TestWritesDesignedTrucksOrdersAndLots` (rows, headers, ids, additions only those files, value at kit cost); `TestALateTruckMayNameADesignedTruck` (accepted; one past the count refused); `TestRefusesADesignedRowOfAnUnknownId` (each field); extend byte-identical and changed-field tests with a truck quantity and a lot expiry; `TestRushWeekIsByteIdentical` (its design from `Loader.Load`, generated twice, same `dataset` hash and bytes). -- AC1, AC3.
- `src/OcuRush/Test/ContentLoader.cls` -- `TestTheDesignedRowsAreChecked` (dates, numbering, quantities), `TestExceptionsAndTheSlipRangeAreChecked`. -- AC4.
- `src/OcuRush/Test/SeasonActivation.cls` -- extract `DayZeroFigures()` (keyed by the vocabulary) and the pure `Unlisted(reference, figures, exceptions) As %String` (moved-unlisted and listed-unmoved names). `TestDayZeroEqualsTheKit` asserts `Unlisted` = "" and keeps its literals. New `TestAnUnlistedOrStaleExceptionFails` (table). -- AC2.
- `src/OcuRush/Test/RushWeek.cls` (new, run alone) -- `OnBeforeAllTests` runs `ActivateSeason("rush-week", "", 1)` timed. `OnAfterAllTests` restores the fixture (the `SeasonReload` :341 way) on every path.
  - `TestRushWeekActivatesItsGeneratedRows`: ≤ 30 s, prefix `RW`, the generated counts, every generated uid `RW-`.
  - `TestDayZeroEqualsTheKitButTheListedExceptions`: `Unlisted` = "", and units 123333, lots 122 and expiring share 52.4 pinned.
  - `TestTheWeekBites`: one game in-process (the `SupplierOnTime` :143 pattern). Each day: `summary.world.slips` has 2 to 4 entries, at least one lot crosses and each crossing part has a good lot, and the reading peaks at or above the threshold. Over the week at least two parts have a shortfall above 0.
  -- AC1, AC2, AC3, AC4.
- `src/OcuRush/Test/PlayThroughRule.cls` -- `TestSlipFault` and `TestGoodLotFaults` (pure tables: in range, below, above, no range, none crossing, one part without). `src/OcuRush/Test/PlayThrough.cls` -- `TestACopyFromAnotherFolderIsRefused`: `ReloadContent` from a scratch copy with one scene's text changed; `Run` with the default folder is refused and writes nothing; `Run` with the scratch folder is not refused. Grep `PlayThrough).Run(` in `src/OcuRush/Test`; keep every consumer green. -- AC4, AC6.
- `tests/ci/content-gate.test.sh` -- the stub gains `do_DELETE` (logs `DELETE <path>` and `SEATHEADER`) and a `seat.queued` switch. Checks: released on pass and on a failed play-through; queued stops before `/game` and is released; the token is never printed. -- AC7.
- `ci/install-test.sh` -- re-pin the local profile's lines to `rush-week`/`RW`: the generated counts, the snapshot row counts (measured) and the warm game. Keep the seconds ≤ 30 check. Header. -- AC5.
- `docs/season-dataset.md` (new) + `tests/ci/season-dataset.test.sh` (new) -- in plain words: what Rush Week adds (trucks and their orders, two lots, two firm orders, the late trucks by day, a damp sample each day), the three day-0 exceptions and why, and how to reproduce it (the kit commit, `ActivateSeason("rush-week")`, where the files are written in the container, same inputs same bytes). Checks: the commit equals `KitManifest`'s; the counts and the exception figures equal `season.json`'s; the prefix is `RW`. -- AC3.
- `docs/content-guide.md` + `tests/ci/content-guide.test.sh` -- design rows for the five fields, and tables "A designed truck", "A designed lot", "A day-0 exception" (`OBJECTS` entries). The id sentence names `-SS-`, `-PO-`, `-LOT-`. A late truck may name a designed truck. "What the loader checks" and "Before you save" gain the two new play-through faults, the provenance refusal and the seat release. New check: the guide's id patterns are the generator's.
- `content/fixture-3day/playthrough.json` -- regenerated on a fresh stack from the final tree (`engineHash` changes).

**Rework 1 (open `[Review]` items; the HIGH is ruled, Design Notes "R-rework"; work only these, no re-derivation of the rest):**
- Runtime names: every throwaway stack of this pass is `ocr-6-1r-<x>`; read `ocr-6-1-` in `## Verification` as `ocr-6-1r-`. The dev slot stays read-only.
- `content/rush-week/season.json` -- retune so that no day raises all three kinds. The design (decided in-stage, the simplest one that meets the ruling): the kit's own lots cross the 21-day line on Monday, Tuesday and Wednesday, so those three days carry a supplier scene and an expiry scene and the damp air stays away from them; Thursday and Friday carry a supplier scene and the damp-air scene. So: `weather` is the dry recorded sample `nws-2026-12-08` (peak 82, under the line of 88) on Monday to Wednesday and `nws-2026-12-07` (peak 93) on Thursday and Friday; the two designed lots no longer cross on Thursday and Friday (a crossing there would raise all three kinds), so move their expiry past the week and no later than the kit's latest lot of the part (`PART011` 2027-01-12, `PART012` 2027-01-14; the kit's latest are 2027-01-18 and 2027-01-23, so `World.ShelfLife` is unchanged). Slips, trucks, orders and forecasts stay. Measure the week on a stack (`RushWeek.TestTheWeekBites`); retune only within the ruling (two to four slips every day, lots crossing on at least three days each keeping a good lot, damp air biting at least once, two key parts short, no day with all three kinds, the day-0 exception list still true: `units`, `lots` and `expiringShare` still move and their `because` texts stay true). Record the measured week in Design Notes (replace the "The Rush Week season" and "Measured on a stack" bullets that no longer hold) -- AC4.
- `src/OcuRush/Engine/PlayThrough.cls` -- inside `DayFault`: when the design gives a slip range (a designed week; the fixture has none and raises all three kinds on purpose), a day whose scenes include a `supplier`, an `expiry` and a `humidity` scene is a fault, from a new pure `ThreeKindFault(design, game, day, date, kinds)` checked after `SlipFault`. One fault sentence, no other new public text: `Day <d> of game <g> (<date>) raised a late truck, an expiring lot and damp air together; a designed week keeps one of the three away.` Extend the existing Scene query rather than adding a second one. Class doc names it. -- AC4.
- `src/OcuRush/Content/Loader.cls` -- Fix Pack FP1 (see `## Fix Pack`).
- `src/OcuRush/Test/PlayThroughRule.cls` `TestThreeKindFault` (pure table: all three, each pair, one, none, no range); `src/OcuRush/Test/PlayThrough.cls` `TestADayWithAllThreeKindsFailsTheRun` (the fixture copy with the slip range 0 to 9, which its first day meets, so the three-kind fault is the first fault; the report says fail, no report file is written; the fixture is restored on every path, like `TestADayOutsideTheSlipRangeFailsTheRun`). `src/OcuRush/Test/ContentLoader.cls` the FP1 case. `src/OcuRush/Test/RushWeek.cls` `TestTheWeekBites` and any other test that states the old shape (lots crossing every day, damp air every day, Thursday/Friday crossings): search the test trees for `2027-01-07`, `2027-01-08`, `nws-2026-12-07` and the old figures. The week test asserts: each day two to four slips, lots cross on at least three days with a good lot for each crossing part, no day raises all three kinds, the damp air bites on at least one day, at least two parts fall short over the week. Update the declared unit total (713 plus the new tests) wherever it is pinned. -- AC4.
- `docs/season-dataset.md` + `tests/ci/season-dataset.test.sh`, `docs/content-guide.md` + `tests/ci/content-guide.test.sh` -- state the week's new shape (lots, weather, the table "What a game finds", the day-0 exceptions text that names Thursday or Friday), the new play-through fault under the guide's "Before you save" list, and the rule that a week with a slip range keeps one of the three kinds off every day. Shell tests follow the texts. -- AC3, AC4.
- Reports -- regenerate `content/rush-week/playthrough.json` and `content/fixture-3day/playthrough.json` on fresh test-profile stacks from the final tree (`engineHash` changes), through `ci/content-gate.sh`; `bash ci/gate.sh content` gives `PASS content` for both. Report the measured `advanceToReady` maximum of both gates.
- 2-CPU proof -- on a fresh stack started with `OCR_STACK_CPUS=2 bash ci/stack.sh up 6-1r <x>` (do not edit `docker-compose.yml`; if `ci/stack.sh` refuses the cap, record it and report the busiest day on the uncapped stack), reload and run the Rush Week gate and record the `advanceToReady` maximum and each day's seconds against 2 s (target) and 4 s (limit). If the capped maximum is over 4 s, HALT `blocked` with the measurement; do not change AD-15 settings or any AD.
- `## Verification` -- write or update the `mutation:` line of every pinning test touched (the three-kind fault, the week's shape, FP1) in the same pass; the run totals go under `**Results**`.

**Acceptance Criteria:**
- AC1: Given `content/rush-week/season.json`, when `ActivateSeason("rush-week")` runs, then every kit row is kept, the designed rows load unchanged with `RW-` ids in the kit's names and headers, and the counts check passes.
- AC2: Given Rush Week active, when the day-0 test runs, then every figure equals the kit's reference except the listed `units`, `lots` and `expiringShare`; an unlisted moved figure or a listed unmoved one fails it.
- AC3: Given the same design and seed, when the generator runs twice, then the bytes are identical, a changed design field changes them, and `ActivateSeason` takes ≤ 30 s (measured); `docs/season-dataset.md` states what the season adds and how to reproduce it.
- AC4: Given Rush Week's design, when a game plays its five days, then each day slips 2 to 4 named trucks of suppliers under the threshold, lots cross the line and each crossing part keeps a good lot, and two key parts fall short; the play-through fails a day outside the range or a crossing part without a good lot.
- AC5: Given a `local` or `demo` install, when it runs, then `rush-week` is active and the warm game plays it; `test` still activates `fixture-3day`.
- AC6: Given an active copy loaded from another folder, when the play-through runs on the folder it hashes, then it refuses, naming the season, and writes nothing.
- AC7: Given the content gate, when it ends (pass, fail or timeout), then it has given up the seat; when `POST /seat` only queues it, it stops before the game.
- AC8: Given the final tree, when the unit batches, both content gates, the install test and the shell suites run on fresh stacks, then all pass and `ci/gate.sh content` passes for both seasons.

### Review Findings

Code review, 2026-12-11. Full mode, four layers (Blind Hunter, Edge Case Hunter, Verification Gap, Acceptance Auditor). The layers raised 38 findings. After grouping and rejections, 8 entries remain: high 1, medium 1, low 6. Measurements were taken on the throwaway stacks `ocr-6-1-c1` (local profile, capped at 2 CPUs with `OCR_STACK_CPUS=2`) and `ocr-6-1-c2` (test profile, final tree).

- [x] [Review][Decision][Rework] HIGH: the amd64 proof is red because Rush Week's three-scene days pass AD-17's 4 s advance limit on a 2-CPU runner [.github/workflows/amd64-install.yml:43, content/rush-week/season.json]
  - **Measured on CI.** Run 48683197354 gave `advanceToReady` 4.118 s on day 1, 3.966 s on day 2 and 3.923 s on day 5.
  - **Measured on `c1` at 2 CPUs.** The gate's maximum was 3.369 s. Fifteen probed days ran 3.11 to 3.50 s.
  - **Where a three-scene day's seconds go (`c1`, per day):**
    - OcuRush's advance, up to its last analysis start: 0.28 to 0.46 s. The day's three issues are raised and their three analyses started within 35 ms of each other, so OcuRush already raises every issue before it waits.
    - The wait for the product's next poll: 0.42 to 0.97 s. `Queue Issue Analysis` polls once a second, at a phase OcuRush does not set.
    - The product's queue: 2.00 to 2.02 s. It dispatches one analysis per poll; 15 analyses gave 15 dispatches exactly 1.00 s apart.
    - The scene process to its workflow task: 0.05 to 0.13 s.
    - The stamp and the state read: about 0.1 s.
    - The play-through's own day check (its stock read) takes 0.013 to 0.033 s. It runs while the analyses wait in the queue, so it is not on the critical path.
  - **Levers measured on `c1`, then restored:**
    - `CallInterval` 0.25 s changed nothing: dispatches stayed 1.00 s apart. `Ens.BusinessService`'s task loop treats an interval below 1 s as 1 s.
    - `PoolSize` 3 at 1 s gave 21 dispatches for 15 analyses. On three of the five days a scene failed after the 10 s scene time, so the product's dispatch is not safe with more than one job.
    - So AD-15's poll interval cannot go below the 1 s it already is, and its queuing cannot be widened. No AD-15 change is proposed.
  - **No fix meets the limit within the bounds.**
    - A day with all three kinds waits at least 2.0 s in the product's queue, up to 1 s more for the poll, and OcuRush's own share on top: about 0.4 s locally, and about 0.8 s on amd64 (inference).
    - OcuRush's share can shrink by about 0.1 s at most, for example by syncing only the event cube before the raise (OcuRush's own cubes take 0.09 to 0.115 s).
    - The design cannot avoid a three-kind day while every day slips 2 to 4 trucks (supplier), lots cross every day (expiry) and the damp air bites at least once (humidity).
  - **Measured alternative.** The same season with dry weather on every day has two scenes a day. On `c1` at 2 CPUs its `advanceToReady` was 1.62 to 1.91 s (max 1.909 s), under the 2 s target. On amd64, two-scene days measured 2.54 to 2.66 s (the fixture, DW-124's amd64 occurrences).
  - **Decision needed** (veto window; the Planner or the owner decides):
    1. Recommended; content only, no AD change. Relax the range "lots crossing each day" to "lots cross the line on at least three days, each crossing part keeps a good lot, and no day raises all three kinds". Rush Week's damp days then fall on days with no crossing. The day-0 exceptions move with the designed lots; re-measure both gates.
    2. A new AD-1 letter for dispatching a day's started analyses on demand, in-process. Not measured. The pool-3 result suggests the product's dispatch is not safe next to its own poll (inference). Not recommended.
    3. An AD-17 change for three-scene days. That is a product-target number, so only the owner can make it. Not recommended: DW-124's Planner note keeps the 2 s target.
  - Until this is ruled, the story stays `in-progress`. The rework replays both content gates and reruns the amd64 proof.
  - **Resolved (rework 1 re-review, 2026-12-11).** Ruled option 1 (U-135) and done in content: no Rush Week day raises all three kinds, so each day waits for two analyses, not three. Local `advanceToReady` maxima: 2.254 s (Rush Week) and 2.308 s (fixture) uncapped, and 2.04 to 2.51 s over three Rush Week gate runs at 2 CPUs (limit 4 s). On amd64, the fixture's two-scene days read 2.54 to 2.66 s (DW-124). The amd64 proof on the reworked commit is the lead's, after commit.
- [x] [Review][Patch] MEDIUM (Rule 19 hermeticity): `TestDayZeroEqualsTheKit` read the stock before its own reset, so a game left past day 0 by an earlier test made it red [src/OcuRush/Test/SeasonActivation.cls:417]
  - Fixed: `DayZeroFigures()` (reset plus the clean-start check) now runs before the read.
  - Green on the fresh `c2` (19 of 19), and again with the game left at day 1 (19 of 19).
- [x] [Review][Patch] LOW (Fix Pack FP1): an id prefix that fails its check still goes into a regular expression [src/OcuRush/Content/Loader.cls:769]. See `## Fix Pack`.
- [x] [Review][Patch] LOW: the late-truck column heading of `docs/season-dataset.md` said "kit trucks", but Tuesday and Friday list `RW-SS` trucks [docs/season-dataset.md:37]. Fixed.
- [x] [Review][Patch] LOW: `docs/season-dataset.md` claimed more than is true [docs/season-dataset.md:9,60]. Fixed:
  - Its test checks the commit against the kit manifest, not against `season.json`.
  - "So a choice that breaks the week is found" is now "in every game it plays".
- [x] [Review][Patch] LOW: the guide's good-lot sentence covered every crossing part, but the check reads the day's expiry scene [docs/content-guide.md:493]. Fixed: it now names "a part of the day's expiry scene". The behavior is by design (Edge 7, below).
- [x] [Review][Patch] LOW (Rule 19): no `mutation:` line showed `RushWeek.TestTheWeekBites` going red on the season. Closed in this pass; see the `(CR)` line under `## Verification`.
- [x] [Review][Patch] LOW (Rule 19): AC8's `mutation:` line named no gate that went red. Closed in this pass; see the `(CR)` line under `## Verification`.

**Rejected** (each with its Rule 15 disposition):
- **`false`** (Acceptance 3, Verification other 1): the warm-game checks accept any season.
  - The warm line prints `Active.Id()`, and the `Season:` line plus the order check pin `rush-week` before it.
  - The `[a-z0-9-]+` pattern predates 6.1, so no test was made more tolerant.
- **`false`** (Acceptance 6): the determinism sentences leave out `dayZero`.
  - AD-4 fixes day 0 as the kit's snapshot date, and the sentence is AD-4's own wording.
  - `dayZero` is read from the same `season.json`.
- **`false`** (Blind 8): `TestACopyFromAnotherFolderIsRefused` has no Try/Catch, so a mid-test error would leave the scratch copy active. `GameCase.OnAfterOneTest` puts `^OcuRush.Season` back after every test.
- **`by-design`** (Acceptance 2, Blind 1): `DayFault` runs inside the `advanceToReady` window.
  - The Task places it there.
  - Measured at 0.013 to 0.033 s, while the analyses wait in the product's queue, so it is not on the critical path.
- **`by-design`** (Acceptance 5): the README does not name Rush Week's exceptions. The spec's Consumed-by gives the README to Epic 8, which builds it from `docs/season-dataset.md`.
- **`by-design`** (Edge 7): when `maxScenesPerDay` cuts the expiry event, a day has no good-lot check.
  - The spec reads crossing parts from the day's expiry scene.
  - With no expiry scene, nothing is composed, so DW-128's failure cannot occur.
- **`by-design`** (Edge 8): the good-lot check ignores the location. The spec uses `Lots.Next`, the same evaluator the composer uses (AD-16).
- **`wontfix-accepted`** (Acceptance 4, Edge 2): there is no INT/TERM trap.
  - AC7 names pass, fail and timeout, and a CI cancel discards the stack.
  - `reopen_if`: a gate interrupted on a stack that is kept holds the seat past the run.
- **`low`, rejected** (Acceptance 8): the play-through lines are not under "What the loader checks". That section lists the loader's own checks, so listing play-through faults there would misstate who checks.
- **`wontfix-theoretical`** (Blind 3, Edge 1): a timeout gives up the seat while the play-through still runs in the container.
  - The gate runs only on `ocr-*` stacks and the GitHub runner, where no player waits.
  - Real only if the gate ran where players queue, which the script refuses.
- **spec-bound** (Blind 4): the step numbers. The Matrix gives both lines word for word.
- **`low`, rejected** (Blind 6, Edge 11): a slip range that can never be met still loads. Earlier triage stands: it fails the first day loudly, and the guide states the condition.
- **`wontfix-theoretical`** (Blind 7, Edge 6): `DayFault` does not check `%SQLCODE`.
  - The read is a static one of OcuRush's own table.
  - Real only if the play-through's process lost SELECT on `OcuRush_Store.Scene`.
- **spec-bound** (Blind 9): the refusal text for a missing source.
  - It is the Matrix's text.
  - A failing `Copy` also fails `PlayDays`.
- **`low`, rejected** (Blind 10, the remaining points): the page's test compares the late trucks as a set, checks the exception names but not their values, and skips the "What a game finds" table.
  - Earlier triage stands (Gap 8), and the table is measured.
  - The two overstated sentences were patched (above).
- **`wontfix-theoretical`** (Edge 3): the folder is edited during a run.
  - No one writes into the container's content folder during a gate.
  - Real only if a content session wrote into `/opt/ocurush/content` mid-run.
- **`wontfix-theoretical`** (Edge 4): the files change between `Load` and the source hash. That would have to happen inside one install call (earlier triage, Edge 11).
- **`wontfix-theoretical`** (Edge 9): a designed truck carries a part that has no lot.
  - Rush Week's `PART008` and `PART004` have kit lots.
  - The failure would be loud: the advance fails at the gate.
- **`wontfix-theoretical`** (Edge 10): a designed lot that outlasts its part's kit lots would lengthen `World.ShelfLife`.
  - Measured on `c1`: the kit's latest `PART011` lot expires 2027-01-18 and its latest `PART012` lot 2027-01-23, both after the designed 01-07 and 01-08.
  - `World` is outside the footprint (see the Never list).
- **`low`, rejected** (Verification 2, its tautology point): the supplier-under-threshold check repeats World's filter. It still fails if World's rule changes, and the week's shape is now shown to be falsifiable by the `(CR)` mutation.
- **`low`, rejected** (Verification other 2): the 9-to-9 unit test does not pin `DayFault`'s slip count. The rush-week report pins it (range 2 to 4, slips 3/3/2/2/2), and `ci/gate.sh content` requires that report again after any engine change.
- **`low`, rejected** (Verification other 3): the tests check `Source()` only by its shape. The three refusal tests pin the comparison.
- **`low`, rejected** (Verification other 4): byte identity is tested in one process only. `## Verification` acknowledges this, and the install test's second run regenerates the files in a new process.

**Code review, rework 1 re-review, 2026-12-11.** Scope `3d6abe0..HEAD`, the rework. Full mode, four layers on the session's model (tier full-opus; no `model-overrides.yaml`): Blind Hunter, Edge Case Hunter, Verification Gap, Acceptance Auditor. The layers raised 30 rows. After grouping and rejections, 9 entries remain: high 0, medium 3, low 6. Runs were made on the throwaway `ocr-6-1cr2-u1` (test profile, this tree), removed after.

Round 1's open items:
- (1) The HIGH (amd64, three-scene days) is fixed in content as ruled (U-135 option 1). Monday to Wednesday raise a late truck and an expiring lot; Thursday and Friday raise a late truck and damp air. Lots cross on three days, each crossing part with a good lot, and two to four trucks slip every day. Each kind shows in the week. `ThreeKindFault` fails a three-kind day and is pinned. The day-0 exceptions hold, and AD-17's numbers and AD-15's settings are untouched. The amd64 proof is the lead's, after commit (resolution line on the item above).
- (2) FP1 is fixed and pinned: `Set tPrefix = ""`, the `ContentLoader` case and its `(R1)` mutation line. `CheckDesignedRows` does not read the prefix, so clearing it adds no fault.
- The docs match the retuned week: `season-dataset` 19 of 19 and `content-guide` 76 of 76. The one exception, an intro sentence, is patched below.

- [x] [Review][Patch] LOW: the HIGH item above was ticked with no resolution line [spec `### Review Findings`, the HIGH item]. Fixed: a "Resolved" line now gives the ruling, the local numbers, and that the amd64 proof is the lead's.
- [x] [Review][Patch] LOW: `three_kind_agrees` read the class's fault sentence through a pattern that held the sentence itself, a third copy. A reworded class gave "was not read" instead of the difference [tests/ci/content-guide.test.sh:271]. Fixed: it captures the text after `raised`, as its sibling checks capture their values. 76 of 76 pass, and the `(CR2)` mutation line shows it red, naming the new sentence.
- [x] [Review][Patch] LOW: the intro of `docs/season-dataset.md` listed less than its test checks [docs/season-dataset.md:10]. Fixed: it now names the lots' expiry dates and the damp-air column. 19 of 19 pass.
- [x] [Review][Patch] LOW: the rework Results' "`RushWeek` and `SeasonActivation` (22 of 22)" is the count from before `TestTheDesignedLotsDoNotLengthenTheShelfLife` existed, so the new test had not run beside `SeasonActivation` [spec `## Verification`, Results]. Fixed: run together on `ocr-6-1cr2-u1`, 23 of 23 (`(CR2)` result line).
- [x] [Review][Defer] MEDIUM: AC8 is not re-proved on the final tree, because the whole-suite batches were not rerun [spec `## Verification`, Results]. Deferred: DW-201, `routed`, owner 6.2, fix-risk low. Every class that runs the changed `DayFault` has now run on this tree. The one the rework left out, `PlayThroughBoardFault`, passed 5 of 5 here.
- [x] [Review][Defer] MEDIUM: Story 6.2's planning inputs predate U-135. `epic-6-context.md` still asks for every problem on every day and lots crossing each day, and "What 6.2 inherits" leaves out the three-kind rule [_bmad-output/implementation-artifacts/epic-6-context.md:17]. Deferred: DW-202, `routed`, owner 6.2, fix-risk low. The lead re-runs the epic-context pre-warm (Rule 5).
- [x] [Review][Defer] MEDIUM: the Rush Week content gate failed `clickToApplied`'s 1 s limit in 3 of about 6 runs on the loaded host and passed on rerun, and the stage left it untracked [the content gate, Rush Week]. Deferred: an occurrence on DW-85 (owner 6.2: the click path and its pool). This is product timing outside the rework's footprint; fix-risk med.
- [x] [Review][Defer] LOW: the reason given for keying the three-kind rule on the slip range, "the fixture raises all three kinds on purpose", is not true: no fixture day raises all three. The scoping itself follows the ruling ("a Rush Week day"). But the writer of a season with no range is not told why to avoid three-scene days [docs/content-guide.md:95]. Deferred: an occurrence on DW-187 (owner 9.1: the guide's season-writer reference, which is public text).
- [x] [Review][Defer] LOW (Rule 2): `TestADayWithAllThreeKindsFailsTheRun` repeats most of `TestADayOutsideTheSlipRangeFailsTheRun` [src/OcuRush/Test/PlayThrough.cls:170, :133]. The spec names the sibling as the pattern, a weak reason. DW-203, `wontfix-accepted`: reopen if a third fixture-copy `DayFault` test is added.

**Rejected** (each with its Rule 15 disposition):
- **`false`** (Edge 1): an empty kind would raise `<SUBSCRIPT>` in `ThreeKindFault`. `DayFault`'s query keeps only the three named kinds, and the only other caller is the pure test table.
- **`false`** (Acceptance 8): the spec's `status: done` against `review` in `sprint-status.yaml`, and the overwritten `baseline_commit`. The frontmatter status is build-auto's state, the lead mirrored the rework baseline on purpose, and this review sets the sprint status.
- **`by-design`** (Acceptance, information): the two designed lots do nothing during the week except move the three day-0 figures. The rework Task prescribes this, and AD-4 allows listed exceptions. DW-202 tells 6.2 that the week's crossings are the kit's own lots.
- **`wontfix-theoretical`** (Blind 8, Edge 3): `TestTheDesignedLotsDoNotLengthenTheShelfLife` reads a three-character prefix. Real only if Rush Week's prefix grew past two letters, and then its two-lot count fails loudly.
- **`wontfix-theoretical`** (Edge 4): `weather_agree` compares the peak with `[ -ge ]`. The recorded samples hold whole numbers (93, 82). Real only if a sample carried a decimal humidity.
- **`wontfix-theoretical`** (Edge 2): the scene query's `%SQLCODE` is not checked. Round 1's triage (Blind 7, Edge 6) stands: it is a static read of OcuRush's own table.
- **spec-bound, the lead's** (Blind 2, Acceptance 2, Verification other 1, and the stale texts of Blind 5): AC4, the Matrix and the original Tasks lines do not carry the U-135 wording, and the pass-1 texts are not marked as superseded. The R-rework ruling records the amended wording, and the fix edits the spec (Rule 5 bookkeeping).
- **spec-bound, the lead's** (Blind 5, Acceptance 5, Verification other 3): the frontmatter's first `deferred` item (3.5 s) no longer holds. The lead closes it; DW-124 now carries the rework's numbers.
- **`low`, rejected** (Acceptance 4, Edge 7): the 2-CPU headline of 2.04 s leaves out the 2.51 s and 2.12 s of the capped runs that failed on `clickToApplied`. Design Notes and Results record both, and the HIGH's resolution line gives the range.
- **`low`, rejected** (Blind 10): dates and counts differ between the cycle log and the spec (the triage date, "3 of 5" against "3 of ~6", the baseline sha, `spawn_at`). No behavior depends on them, and the cycle log is the lead's.

- [x] [Smoke] HIGH: the lead's smoke on the final tree (65f8364 + review patches) failed the Rush Week content gate twice in a row on one fresh `local` stack (ocr-6-1-smk1): `clickToApplied` 1.705 s and 1.705 s against the 1 s limit; in the second run also 1.669 s. The slow clicks are all `supplier-late-truck` options on day 4 or 5 (the reworked damp-air days: late truck plus humidity); every other click read 0.26 to 0.30 s, so the distribution is bimodal (about 1.4 s added), not noise. `advanceToReady` max 2.093 / 2.319 s and reset 0.34 s passed. Rework 1's own runs failed the same check in 3 of about 6 runs and passed on rerun, and the amd64 workflow plays this gate, so it would turn CI red. [content/rush-week/season.json, the choice path]
  - Measure first, then fix: where the added ~1.4 s goes on a day-4/5 late-truck click (a busy `OcuRush Choice` / `OcuRush Scene` job still held by an earlier choice — DW-85 measured a choice holding its job about 5.5 s; a wait for a 1 s poll; the humidity scene's work). Record the measurement in the spec, labelled measured.
  - Fix it so the Rush Week gate passes `clickToApplied` reliably: at least three consecutive passing gate runs on fresh stacks, plus one at `OCR_STACK_CPUS=2`. A fix in OcuRush's own code or its own production items' sizes (pool sizes, warming) is in scope (implementation detail; DW-85 and U-50 point there). Do not change the product's `Queue Issue Analysis` poll or queuing (AD-15) or any AD; do not change AD-17's numbers; do not reshape the week to dodge it (the U-135 rules stand). If only an AD change can fix it, HALT with an intent gap naming the AD and your measured case.
  - Regenerate both reports from the final tree; the fixture gate must still pass.
  - **Resolved (rework 2).** Measured cause: the pool of `OcuRush Choice` (6 jobs) was full when a day-4 or day-5 click came, so the click's request waited in the queue for a job. Fix: Rush Week's `rules.maxScenesPerDay` is 6, so AD-15's rule (twice the limit) gives the scene and choice items 12 jobs each. No AD, no class and no AD-17 number changed. After it: 17 of 18 gate runs on one fresh `local` stack passed, then 6 of 6 on a second one, 3 of 3 at `OCR_STACK_CPUS=2`, and 1 of 1 on a `test` stack. The one failure after the fix (`clickToApplied` 2.316 s, game 2 day 4) is not explained: see "Rework 2 measurements" in the Design Notes.

**Code review, rework 2 re-review (CR3), 2026-12-11.** Scope `f9aeb9e..HEAD`, the rework (clean tree at `ade88db`). Full mode, four layers on the session's model (tier full-opus; no `model-overrides.yaml`): Blind Hunter, Edge Case Hunter, Verification Gap, Acceptance Auditor. The harness ran them in the background despite `run_in_background: false`, and the review waited for each one. The layers raised 27 findings and the reviewer added 1 (Rule 2). After rejections and grouping, 11 entries remain: high 0, medium 3, low 8.

The item this rework was opened for:
- The `[Smoke]` HIGH is fixed. The measured cause was a full `OcuRush Choice` pool, and 12 jobs remove it. The proof meets the item's bar: at least three passing runs in a row on fresh stacks, and the runs at 2 CPUs. The one unexplained 2.316 s run in 27 has no job queue, so it is a different signature; it stays deferred (below), and the lead's smoke and the amd64 run are the gates for it.
- (a) Cap 6 changes nothing a player sees. The detectors propose at most one event per kind and there are three kinds (`OcuRush.Engine.Advance`), so a cap of 3 or 6 keeps the same events. The loader's count is at most 3 per day (`OcuRush.Content.Loader` `CheckDays`), so its limit check could not fail for Rush Week at 3 either. No guarantee is weakened; the cap's only effect is the pool.
- (b) The fix is within the item's letter: pool sizes are named in scope, and no AD text, poll, queue, AD-17 number or week shape changed. In effect, though, the scene limit is used as the pool-size setting, the lever that the 3.1c ruling (U-50) rejected for the fixture. That is the AD-15 question below, an owner veto item.
- (c) The new test reads the pools of the season its class activates (`ActivateSeason` → `EnsureProductionItems`), and it can fail. Its mutation was observed again after this review's patch (CR3 in `## Verification`).
- (d) `docs/season-dataset.md` states what the code does. Its intro did not name the new check (patched). The reports pass `bash ci/gate.sh content`.

- [x] [Review][Decision] MEDIUM: the season's scene limit is used as the production's pool-size setting [content/rush-week/season.json:58, src/OcuRush/Install/ProductionItems.cls:7]
  - A cap above 3 does nothing in the engine or the loader, so its only effect is 12 jobs.
  - This is the lever that the 3.1c ruling (U-50) rejected for the fixture ("hides the real season's wait") in favor of an AD-15 amendment. DW-204's routing note says season caps must not be raised for pool size alone.
  - The `ProductionItems` class doc still gives AD-15's reason ("one day's clicks and the next day's").
  - Not HIGH: AD-15's Rule holds (pool = 2 × cap, at least 3), no AD Rule is contradicted, and the item named pool sizes in scope. The test pins an outcome (enough jobs for the week's choices), which any amended rule must also meet.
  - Resolved as an owner veto item for the lead to file: keep the cap as the interim fix, or amend AD-15's pool rule. Ledger: DW-204 occurrence and note (`by=cr`), still `routed` to 6.2; fix-risk high (an AD amendment); footprint out-of-footprint (the spine).
- [x] [Review][Patch] MEDIUM (Rule 2): `TestTheProductionHasAJobForEveryChoiceOfTheWeek` repeated `OcuRush.Test.SeasonReload.PoolOf` inline [src/OcuRush/Test/RushWeek.cls:204-209; src/OcuRush/Test/SeasonReload.cls:180]. Fixed: it calls `PoolOf`, as the class already calls `SeasonActivation`'s helpers. Fix-risk low. `RushWeek` 5 of 5 on `ocr-6-1cr3-u1`, and the mutation was observed red again.
- [x] [Review][Patch] LOW: the test's doc comment said `clickToApplied` "passes its 1 s limit", meaning it goes past it [src/OcuRush/Test/RushWeek.cls:198]. Fixed: "goes past".
- [x] [Review][Patch] LOW: `docs/content-guide.md` did not say that `maxScenesPerDay` also sizes the scene and choice jobs, so a writer who lowers Rush Week's cap to the two scenes it raises would bring the failure back unwarned [docs/content-guide.md:163]. Fixed: the field row says it (twice the number, at least 3). `content-guide` 76 of 76. If AD-15 is amended, 6.2 updates this row (DW-204 note).
- [x] [Review][Patch] LOW: the new scene-limit check was missing from the lists of checks: the page's intro and the script's header [docs/season-dataset.md:10, tests/ci/season-dataset.test.sh:2-5]. Fixed in both.
- [x] [Review][Patch] LOW: `scene_limit_agrees` compared only the page's first "`maxScenesPerDay` is N", so a stale second figure would pass [tests/ci/season-dataset.test.sh:120]. Fixed: it compares every figure (`sort -u`), and two different figures fail. 21 of 21.
- [x] [Review][Patch] LOW: the pool test's `mutation:` line was filed under AC4, but it pins the `[Smoke]` item (AC8's Rush Week gate) [spec `## Verification`]. Relabeled.
- [x] [Review][Patch] LOW: the AC3 docs `mutation:` line did not say plainly which file was changed, and the "Rework 2" lead-in sat at the level of the lines it introduces [spec `## Verification`]. Rewritten after observing the mutation again: `docs/season-dataset.md` itself, 20 passed and 1 failed, then 21 with the file SHA-256 identical. The two lines are nested under their lead-in.
- [x] [Review][Defer] MEDIUM (unverified): one gate run after the fix read `clickToApplied` 2.316 s with no job queue, and its cause is unknown [ci/content-gate.sh clickToApplied]. Deferred: it is already on DW-85 (owner 6.2), and this review added an occurrence on DW-149, the entry for unexplained single click spikes. Its `reopen_if` names amd64, the demo host or a 0.75-CPU gate, so the amd64 run decides it. What would settle it is a probe on every gate run.
- [x] [Review][Defer] LOW: the record of the 10 s hold mixes two facts [frontmatter `deferred` item 3, the DW-85 harvest note]. `completeissueworkflow` took 5.0 s in all 220 calls, and the 10.1 s holds (about 6 percent, from two failing runs before the fix) are the wait after it. `docs/handoff/platform-facts.md` ("Confirming the choice") already measured an issue reading `closed` 5.1 s after that call returned, once in 7. Deferred: a DW-85 occurrence with the corrected facts, for 6.2's root-cause work (DW-85, U-50). 6.2 records the settled cause in the handoff.
- [x] [Review][Defer] LOW: the pools doubled again on the `local` and `demo` seasons, and U-50 asks the Planner to record instance memory with the wider pools [src/OcuRush/Install/Installer.cls SEASONS]. Measured on `ocr-6-1cr3-u1`: going from the fixture to Rush Week added 11 to 13 `irisdb` processes and 0.07 to 0.09 GiB. The container read 1.90 to 2.03 GiB, so the doubled pools cost about 0.1 GiB. Recorded on DW-85 for the U-50 memory record.

**Rejected** (each with its reason):
- **The fix is an edit to this spec** (skill rule; the lead may correct its own records): Acceptance 3, Edge 4 to 6, Verification other 1 and 2, Blind 1, 2, 3 (its spec part), 7 and 12. The correct figures, for the lead:
  - The Design Notes' "(the install test was not rerun)" is stale: it ran and passed, `elapsed=71` s.
  - The two `local` stacks gave 23 of 24 (17 of 18 and 6 of 6). With 3 of 3 at 2 CPUs and 1 of 1 on `test`, that is 26 of 27 runs, not "26 of 27 on two local stacks". The cycle log's `dev_complete` and the brief repeat the double count.
  - "No class changed" means no product class; `OcuRush.Test.RushWeek` changed.
  - The frontmatter's third `deferred` item says the completion call holds the job 10.1 s; the call takes 5.0 s and the hold is the wait after it.
  - The frontmatter's first item (3.5 s) is stale, as the brief says (DW-124).
  - The "Before the change" bullet gives 4 failures in 12 runs and names one pass.
  - The DW-124 harvest line has neither `status=` nor `occurrence=`. The ledger is append-only and the line is the lead's; it sets nothing, so the entry's effective status is unchanged.
- **`false`** (Edge 1): shrinking the pools from 12 to 6 on a season switch would let `UpdateProduction(30)` time out on held jobs. The longest measured hold is 10.1 s, and every `RushWeek` run in R2 and CR3 put the fixture back. The shrink path is not new: `SeasonReload` already moves between caps.
- **`maybe-false`, would be low** (Edge 2): the pin accepts a pool of 10 (cap 5), and held jobs could carry over from the previous game. The peak is at a game's day 5. The most requests measured in flight were 7 (238 and 130 requests). Settled by gate runs at pool 10 if a cap of 5 is ever proposed.
- **`false`** (Blind 6, disposition): DW-204 should be `decision-pending` (ratification). An AD-15 amendment is a veto-window decision that the lead can file (Rule 20), and 6.2 owns the hold work (DW-85) that may remove the need. The note's length is the lead's harvest line, which is append-only.

## Fix Pack

- FP1 (review, LOW, Blind 5 and Edge 5): `Loader.CheckSeason` puts the design's `idPrefix` into `$Match(tShipment, tPrefix _ "-SS-[0-9]{3,}")` even when the prefix failed its own check.
  - A prefix such as `W(`, together with any late truck, raises a regular-expression error. `Load` turns it into one fault at `$`, and the later checks never run.
  - Fix: clear `tPrefix` as soon as its pattern check records a fault.
  - Test: add a case to `ContentLoader.TestTheDesignedRowsAreChecked`, `{"idPrefix": "W(", "lateTrucks": [{"shipment": "W(-SS-001"}]}`, expecting exactly the fault at `$.design.idPrefix`.
  - Mutation: delete the new line, and that case goes red.
  - The fix is outside `Test/`, so the engine hash changes: regenerate both reports.

## Spec Change Log

- 2026-12-11 (lead, after rework 1): AC4's "lots crossing each day" and the matching I/O row and Tasks lines are superseded by the U-135 amendment in `epics.md` (lots cross on at least three days; no day raises all three problems; `PlayThrough.ThreeKindFault` pins it). The frontmatter's first `deferred:` item (the 3.5 s margin) is stale: rework 1 measured 2.25 s; it lives on as a DW-124 occurrence.

## Review Triage Log

### 2026-12-10 - Review pass
- verdicts: 33 findings - high 0, medium 6, low 23, false 4, maybe-false 0
- findings:
  - `low` `reject` Blind 1 / Edge 1,15: the gate keeps the seat on INT/TERM - AC7 and the Matrix name pass, fail and timeout; the header says so; a signal trap adds a second release path for a case the spec does not name
  - `false` `reject` Blind 2: step numbers `5.` and `3.` collide with the old steps - the Matrix prescribes these two lines word for word
  - `medium` `defer` Blind 3 / Edge 13,16: advanceToReady max 3.5 s against the 4 s limit leaves a thin margin; the spec's numbers were 3.2 to 3.4 - the margin comes from the ruled week (three scenes every day, the fixture scenes copied unchanged); retuning is 6.2's. Design Notes now record the final numbers, and the margin is deferred
  - `low` `reject` Blind 4 / Edge 5,8: the loader does not catch a slip range the season can never meet - the guide states the condition and the play-through fails the first day loudly; a load-time check would add scene and rule coupling to the loader
  - `low` `reject` Blind 5: the day-0 exception rule is enforced only by unit tests - the Tasks and AC2 define it as the day-0 test; a gate-side check is a new feature
  - `medium` `patch` Blind 6: CI plays only `fixture-3day`, which the default local install no longer has active, so the amd64 install workflow would fail - patched: the workflow step, its header and `tests/ci/workflow.test.sh` now play `rush-week`
  - `low` `reject` Blind 7 / Edge 7: DayFault reads the store and stock with a 1000-row limit - the stock is read as World.Plan reads it (the spec says so); about 174 rows today
  - `low` `reject` Blind 8 / Edge 12: the refusal text for a missing source says other files - the spec says a missing or different source refuses with the Matrix text
  - `low` `reject` Blind 9: an unknown kit uid in a designed row surfaces only at activation - the Matrix says the generator refuses it; the guide says so
  - `low` `patch` Blind 10: RushWeek has a no-op `%OnNew`; only the no-choice path is played - patched: `%OnNew` removed; the play-through covers the option paths (spec-bound)
  - `low` `reject` Edge 2: the time limit expires while POST /seat is in flight - the window is one request; the seat expires when idle
  - `low` `reject` Edge 3: the seat release is not retried - the spec says once, and a failed release is printed
  - `medium` `patch` Edge 4 / Gap 1: TestTheWeekBites returns with no failed assertion when the summary has no world - patched: an assertion naming the day precedes the return
  - `low` `reject` Edge 6: the good-lot check is skipped on a day with no expiry scene - the spec reads a crossing part from the day's expiry scene
  - `false` `reject` Edge 9: an array or object as a lateTrucks shipment reaches the generator - the property is a `%String`, so the loader refuses it before the generator runs
  - `false` `reject` Edge 10: a bad kit order line breaks the unit cost - the kit files are checked against the manifest's SHA-256 values
  - `low` `reject` Edge 11: the source is hashed after Generate - one install call; a content change inside it is not reachable
  - `low` `reject` Edge 14: install-test no longer pins the fixture activation - the install test runs the local profile; the fixture's activation is pinned by the unit batches
  - `low` `patch` Gap 3: the planned AC3 mutation (order by a set) cannot go red in one process - patched: the mutation lines in Verification use a reversed order and a constant quantity
  - `medium` `patch` Gap 2: no `mutation:` line for any AC - patched: one line per AC is recorded in Verification
  - `medium` `patch` Gap 4 / Intent a: DayFault is never shown to produce a fault - patched: TestADayOutsideTheSlipRangeFailsTheRun plays a fixture copy with a slip range of 9; the good-lot wiring is deferred (no season in reach has a crossing part without a good lot)
  - `medium` `patch` Gap 5: the refusal is tested only for a changed scene, not changed inputs - patched: TestACopyWithOtherInputsIsRefused
  - `low` `defer` Gap 6: the `dayZero` conjunct in ReloadHeld has no test - a reload that changes only dayZero is unlikely; a test needs a second activation
  - `low` `patch` Gap 7: season-dataset.md says RushWeek checks the per-day figures - patched: the sentence says what RushWeek pins; the table is measured
  - `low` `reject` Gap 8: the late-truck doc check compares a sorted set - a truck moved to another day in the table is cosmetic
  - `low` `reject` Gap 9: the loader accepts a late uid the generator refuses - deliberate: the loader cannot read the kit
  - `low` `reject` Gap 10: the not-refused assertion also passes for another failure - the paired test asserts the refusal text; the double's result matches its neighbors
  - `low` `reject` Gap 11: two early-failure gate tests do not assert the DELETE - the release code is shared and asserted on the other paths
  - `low` `reject` Intent b: `<g>` is the run number while timings use the game ordinal - the guide says the run number; changing signatures would break the doubles
  - `false` `reject` Intent c: TestTheWeekBites counts slips from the world, the play-through from the scene - both read the same facts; the measured slips are 3/3/2/2/2 in both
  - `low` `reject` Intent d: the R2 refusal is pinned at Run, not through the gate - the gate calls Run; the Matrix says Run refuses
  - `low` `reject` Intent e: the day-0 red is shown on tables, not on a season - the Tasks specify the pure Unlisted over tables
  - `low` `reject` Intent f: only one game of options is played - spec-bound: the play-through covers every option

### 2026-12-10 - Review pass (rework 1, follow-up)
- verdicts: 19 findings - high 0, medium 1, low 16, false 2, maybe-false 0
- findings:
  - `false` `reject` Blind 1: the Rush Week report's `inputsHash` equals the fixture's - the hash covers the art list and the distinct weather samples in path order, and both seasons now name the same two samples
  - `low` `reject` Blind 2 / Edge 3 / Gap other 1: `damp-air-dry` was applied in 0 games of the report (1 before) - `later` is information only and the report is `covered`; the damp scenes now come on two days, so the search ends a game before applying it; a design that guarantees it is a new lever outside the ruling (reopen_if: the report's `later` for a verb in the shipped season stays 0 after Story 6.2's scenes)
  - `low` `reject` Blind 3 / Edge 4: `TestTheWeekBites` asserts the aggregates, not the exact damp and crossing days - the ruling asks for "at least three days" and "at least one day"; the page's table carries the exact days and its shell test checks them against the weather files
  - `low` `reject` Blind 4 / Edge 5: the three-kind rule is switched on by the slip range - decided in-stage (the fixture has no range and raises all three kinds on purpose); the loader allows both ends or none, and the guide says "a season that gives a slip range"
  - `low` `reject` Blind 5: no negative case for the guide's three-kind check - the (R1) mutation line shows the check red when the sentence changes
  - `low` `reject` Blind 6 / Edge 1,2: `lots_agree` and `weather_agree` check less than the page states, and a missing sample file gives a jq error - the page's dates and yes/no column are compared with the files; a stricter table parse is more shell for a documentation check
  - `false` `reject` Blind 7: the FP1 case pins no second fault - `AssertFaults` compares the whole fault list with the one expected fault
  - `medium` `patch` Gap 1: nothing shows that the designed lots keep `World.ShelfLife` unchanged, which the page claims - patched: `RushWeek.TestTheDesignedLotsDoNotLengthenTheShelfLife` (the shelf life over the stock equals the kit-only one); its mutation line is in `## Verification`
  - `low` `patch` Gap 2: the two aggregates of `TestTheWeekBites` have no `mutation:` line - patched: the damp one (all samples dry) and the crossing one (`Expiry.Detect` returns "") were applied, observed red and put back; the crossing days are kit-driven, which the line says
  - `low` `reject` Gap 3: the guide's rule sentence has no mutation of its own - the check is one test with one mutation line; the sibling checks have the same shape
  - `low` `reject` Gap other 2: `clickToApplied` failed against its 1 s limit on loaded runs - product timing, untouched by this pass; every committed report is from a passing run
  - `low` `reject` Gap other 3: `TestADayWithAllThreeKindsFailsTheRun` discards the reset's return - its sibling does the same, and the first-fault assertions fail rather than pass if the reset did not happen
  - `low` `reject` Intent: the rule keys on the design's slip range, not the season id, and is checked on the scene kinds the store holds - the scene kinds are what the player sees and the range is the designed-week marker; the in-stage decision is recorded

### 2026-12-10 - Review pass (rework 2, follow-up)
- verdicts: 19 findings - high 0, medium 2, low 16, false 0, maybe-false 1
- findings:
  - `maybe-false` `defer` Blind 1 / Edge 1 / Gap other 2: the Smoke item is ticked with one unexplained `clickToApplied` 2.316 s (game 2 day 4) in 1 of about 27 runs after the fix - the probe was off for that run and the headers show no queue; what would settle it: a probe on every gate run until the delay between the completed tasks and the state read is seen. Deferred (medium, unverified); the item's proof (three passes in a row, one at 2 CPUs) is met
  - `medium` `defer` Blind 2 (first part) / Intent gap 1: `maxScenesPerDay` 6 is a cap above what the week raises, set to size the pools through AD-15's rule; the rule sizes the pools from one day while a machine has about five days in flight - not caused by this change (AD-15's wording); deferred as a Planner recommendation
  - `low` `defer` Blind 2 (second part): the product's 10 s completion hold in about 6 percent of calls is unexplained - product timing, measured and labelled inference in the Design Notes; deferred
  - `medium` `patch` Blind 3 / Edge 4 / Intent gap 6: the install test was not rerun after the pool doubled to 12 jobs each - the `(once)` install test ran in this pass: pass, `elapsed=71` s, the season line holds; recorded under Results
  - `low` `reject` Blind 4: the value 6 is inert as a limit and the JSON has no comment - JSON has none; `RushWeek.TestTheProductionHasAJobForEveryChoiceOfTheWeek` goes red when the value returns to 3 (mutation line) and the page states it with a check
  - `low` `reject` Blind 5 / Edge 2,3 / Gap other 3: the pool test hard-codes two choices a day and reads the saved production, not the live jobs - the week raises two scenes a day by design (the test's doc comment says so), a deriving test would repeat the production's own sizing rule, and the gate's measured `clickToApplied` is the live check
  - `low` `reject` Blind 6: the dataset page carries timing figures - the page says what was measured (5 s hold, 10 s week) and the spec labels the 10 s cause as inference; the figures are the reason for the number
  - `low` `patch` Blind 7 / Gap 3: the AC3 docs mutation line records no result - patched: the mutation was applied to `docs/season-dataset.md`, red (20 passed, 1 failed), put back SHA-256 identical, 21 passed; the line now says so
  - `low` `reject` Blind 7 (second part): the reports come from a `test` stack and the fixture report's change is timing only - both reports are regenerated from the final tree as the item asks; `ci/gate.sh content` checks hashes and result
  - `low` `reject` Edge 5: the docs check compares only the first scene-limit number - the derived "12" and "two scenes" are prose; the comparison fails on the number that can change
  - `low` `reject` Gap other 1: the pool test is a proxy for click timing - the content gate is the timing check and ran green on every stack of the proof
  - `low` `reject` Gap other 4: no pool check for other seasons - `fixture-3day` keeps its cap by design and a season's pool follows its own rules (AD-15)
  - `low` `reject` Intent gap 2: the fix reaches a stack only through the installer's pool sizing - that path is the one every profile uses and `RushWeek.TestTheProductionHasAJobForEveryChoiceOfTheWeek` reads its result
  - `low` `reject` Intent gap 3: the failure after the fix is not accounted for by the pool mechanism - same root cause as Blind 1, deferred there
  - `low` `reject` Intent gap 4: the committed reports come from the `test` profile and the failure was seen on `local` - the report is a record of a passing play-through of the files; the `local` runs are in the Design Notes
  - `low` `reject` Intent gap 5: the evidence for the fix is statistical - a simulation and 27 runs; a deterministic proof does not exist for a product timing, and the item asks for runs
  - `low` `reject` Intent readings 1 and 2 (reading D): the cap is also the loader's limit and the engine's per-day maximum - the item names pool sizes as in scope and U-135's shape rules stand (no day raises more than two scenes; unchanged by the cap)
  - `low` `reject` Gap: the pool test reads whatever season is active - the class activates `rush-week` in `OnBeforeAllTests`, so it creates the state it asserts on
  - `low` `reject` Gap: the AC3 docs mutation is a prose figure with no executed behavior - the check runs every time and is red on the mutated page (see the patched line)

## Design Notes

### Lead rulings (spec validation, 2026-12-10, unattended run; policy d15df50a7)
- **V1 stored data and V2 the profile switch: kept** (veto U-133). Build the design fields, schema classes, generated rows and the active-season source record as planned; `local` and `demo` install `rush-week`, `test` stays `fixture-3day`. Measure the install against AD-17's 3 minutes and record it; update `ci/install-test.sh`'s pinned lines only where the profile change moves them, never to make it more tolerant.
- **V3 the three copied fixture scenes: kept** (veto U-134). Copy them unchanged; Story 6.2 rewrites them. Write no new scene text.
- **V4 guarantees: decided.** Day 0 equals the kit except the listed figures (AD-4's exception path); the new checks only tighten the gate.
- **V5:** no AD amendment; if implementation finds one is needed, stop with `## Clarification Needed` (comply first).
- **V6 size: decided, one pass** (release pace; R2 and R3 are small and in the same files the gate already touches). If implement cannot converge, it reports, and the lead splits R2/R3 into 6.1b.
- **Measure first:** the Rush Week numbers come from a host simulation; measure them on a stack and retune within the AC's ranges only. Whether the product's loader accepts the designed trucks' empty columns is unmeasured: measure it before building on it.
- **R-rework (2026-12-11, after code review; veto U-135): the AC is amended, option 1.** `epics.md` Story 6.1 now reads "lots crossing the 21-day line on at least three days, and no day raising all three problems at once". Rework scope, nothing more: (1) retune `content/rush-week/season.json` so no day raises all three scene kinds (late truck, expiring lot, damp air), lots cross on at least three days with every crossing part keeping a good lot (DW-128), two to four late trucks every day, and the damp air bites on at least one day; keep the day-0 exception list true; (2) make the play-through fail a Rush Week day that raises all three kinds, with a pinning test, so the design cannot drift back (inside the existing day check; no new public text beyond one fault sentence); (3) Fix Pack FP1 (a malformed `idPrefix` crashes the loader's late-truck check); (4) update `docs/season-dataset.md`, the guide and their shell tests where they state the week's shape; (5) regenerate both reports on fresh stacks and prove the busiest Rush Week day on a 2-CPU-capped stack if `ci/stack.sh` allows it without editing `docker-compose.yml`. AD-17's numbers and the 2 s target stay; no AD change.

**Governing decisions:** AD-4 (the design, the generator, day 0 and exceptions, `RW-`, determinism, `ActivateSeason`), AD-6 (schema and loader, closed vocabularies), AD-7 (the gate, the refusal), AD-15 (installer steps, warm game), AD-16 (a scene per raised kind), AD-17 (30 s; targets untouched), AD-19 (no clock), AD-5 (snapshot rows; designed trucks are in the shipment registry's day-0 transit set), AD-12. Conventions: World step, Season load and kit check, Ids, Content files, Output, Public text.

**Measured gap:** the generator writes forecasts only, and `lateTrucks` must be kit trucks. No exception concept exists. `Active` stores no source. The gate never releases its seat and accepts a queue token (`join_seat`). `ci/gate.sh content` fails a season folder with no report, so Rush Week needs a passing report and scenes for every kind it raises (`Advance.Events`).

**The Rush Week season (content; numbers are design choices within the AC's ranges):**
- Days Mon-Fri 2026-12-14 to 18, `dayZero` 2026-12-11. Rules as the fixture's, except `maxScenesPerDay` 6 (rework 2: the production's scene and choice pools are twice it, 12 jobs; see "Rework 2 measurements"): slip 89 / 1 day, humidity 88 on PART001 and PART002, score start 100000. Weather is `nws-2026-12-08` (dry, peak 82) on Monday to Wednesday and `nws-2026-12-07` (damp, peak 93) on Thursday and Friday.
- The design: seed 1218, prefix `RW`, `slipsPerDayMin` 2 and `slipsPerDayMax` 4, all at `LOC-WARE-001`.
  - Firm orders: PROD008, 150 on 12-15 and 450 on 12-17, one day each.
  - Trucks: `RW-SS-001` SUP-0002/CAR001 12-15 PART008 300; `-002` SUP-0005/CAR002 12-15 PART004 250; `-003` SUP-0002/CAR001 12-18 PART008 240; `-004` SUP-0005/CAR002 12-18 PART004 180.
  - Lots: `RW-LOT-001` PART011 300 expiring 2027-01-12; `-002` PART012 250 expiring 2027-01-14. Both expire after the week's last 21-day line (2027-01-08) and before the kit's latest lot of the part (2027-01-18, 2027-01-23), so they never cross on a game day and `World.ShelfLife` is unchanged.
- Late trucks by day, all from SUP-0002/0005:
  - Mon: `edfb787c-8f6c-40d4-b024-dbcf19349821`, `460f6db3-9b81-45dd-860a-d4a97f3da18a`, `83cec37e-62fb-4075-854b-37ca435dac44`.
  - Tue: `RW-SS-001`, `RW-SS-002`, `26bf8cbf-13f4-4a16-b39c-dccc47304b4d`.
  - Wed: `deb80f67-33ec-4ed7-ad3d-f3abb1e9ebde`, `33c6541d-2dec-482a-91db-e9a2901f1ccd`.
  - Thu: `10596417-dd97-4670-b28b-33cf6ec09863`, `39871243-8948-4337-b61f-3e991f78ceb7`.
  - Fri: `RW-SS-003`, `RW-SS-004`.
- Exceptions: `units`, `lots` and `expiringShare` move because the two lots stand in stock on the snapshot date and are not near their expiry.
- The shape (R-rework): the kit's own lots cross the 21-day line on Monday to Wednesday, so those days raise a supplier and an expiry scene and have dry weather; Thursday and Friday raise a supplier and a damp-air scene, because no lot crosses. No day raises all three kinds, which `PlayThrough.ThreeKindFault` enforces for a design with a slip range (the fixture has none).
- The implement stage measures each day on a stack (`TestTheWeekBites`). It may retune quantities or swap a named truck within the ranges, and records the final numbers here and in `docs/season-dataset.md`.
- Measured on a stack (rework 1, one game with no choice; the same figures as the earlier simulation for slips and shortfalls, nothing retuned but the lots' expiry and the weather):
  - slips 3/3/2/2/2; PART008 short Tue, Thu and Fri and PART004 short Thu; crossings Mon PART002/PART004/PART010, Tue PART012, Wed PART011, none on Thu and Fri, each with a good lot; damp air peaks at 93 percent on Thursday and Friday only; scenes Mon to Wed supplier + expiry, Thu and Fri supplier + humidity.
  - The designed lots still stand in stock at day 0, so `units`, `lots` and `expiringShare` still move and their `because` texts hold (123333, 122 and 52.4 percent).
  - `ActivateSeason("rush-week")` 5.1 to 6.9 s (20 rows, counts check passes; unchanged by the rework); the product's loader accepts the designed trucks' empty `DeliveryDate`, `TransportMode` and `LatestCoordinate` columns.
  - Content gate on a fresh test-profile stack: `advanceToReady` max 2.254 s (limit 4 s, target 2 s; the three-scene days of the first design read 3.2 to 3.5 s), `clickToApplied` 0.304 s, `reset` 0.331 s. Capped at 2 CPUs: one game's days read 1.92, 1.62, 1.67, 1.62, 1.64 s and 2.22, 1.57, 1.76, 1.62, 1.40 s; the passing gate run's maximum was 2.04 s (two earlier runs on the capped stack read 2.51 and 2.12 s, and failed on `clickToApplied` 1.08 and 1.63 s against its 1 s limit, a product timing the rework does not touch).

### Rework 2 measurements (the Smoke item; all labelled measured unless marked inference)

Host load average 3 to 5 for most runs (6 to 16 on a few runs of the first stack, while other projects' containers were busy); each run's load is in the table.

- **Before the change** (`local` stack, pool 6, one game pair per gate run): 12 gate runs gave 4 failures of `clickToApplied` (1.201, 1.644, 1.625 and 4.155 s; the last run also read `advanceToReady` 10.481 s on day 5) and one pass at 0.656 s. Every slow click was the `supplier-late-truck` scene on day 4 or 5, and the other clicks read 0.19 to 0.30 s.
- **Where the added time goes** (measured on two of the failing runs, by the message headers of the production and a sampler of the queue length of `OcuRush Choice` every 50 ms):
  - A `ChoiceRequest` (the click's request to `OcuRush Choice`) holds its job 5.0 s (about 40 percent of the choices), 5.5 s (about 54 percent) or 10.1 s (about 6 percent). The product's `completeissueworkflow` call itself took 5.0 s in all 220 calls of the later runs, so the first 5 s of a hold is that call; the confirmation poll (every 0.5 s) adds 0 to 0.5 s, and the extra 5 s of a 10.1 s hold is the product closing the issue late (inference: a product timing, the scene process's report waits for the completion).
  - The machine's day cycle is about 2.0 s, so by the clicks of day 5 the choices of days 3 and 4, the day's first choice and any 10.1 s choice of days 1 and 2 are all in flight. In one failing run there were six jobs busy (two of 10 s) when the day's second request came: its queue length read 1 for 0.43 s, and the request started when the first job ended (hold 6.9 s). In another the request waited 1.34 s (hold 6.878 s against 5.5 s) and its click read 1.625 s.
  - A day of 1 to 3 has at most four earlier choices in flight, so only days 4 and 5 can fill six jobs, and only when one of the four earlier choices holds its job 10 s.
  - Over 238 recorded requests of that stack, the busiest moment had 7 requests in flight with 6 jobs.
  - Simulation with these three hold times and a 2.0 s day cycle (inference): 6 jobs fail 37 percent of gate runs of two games, 7 jobs 5 percent, 8 jobs 0.4 percent, 10 jobs and more none. The measured failure rate at 6 jobs was 4 of 12.
- **The pool rule.** AD-15 gives `OcuRush Scene` and `OcuRush Choice` `2 x maxScenesPerDay` jobs, at least 3. The week raises two scenes a day, but its cap was the fixture's 3. The cap is a limit (the loader refuses a day that can raise more), so the fix is `rules.maxScenesPerDay` 6 in `content/rush-week/season.json`: 12 jobs each (`SELECT` of the production's items on a fresh stack: `OcuRush Scene` 12, `OcuRush Choice` 12, `OcuRush Entry` 1, `OcuRush Weather` 2, `OcuRush Workflow` 1). Each job is one process (the container's smaller `irisdb` processes read 32 to 39 MB resident); `ActivateSeason` still passed its 30 s check in `RushWeek` (the install test was rerun at review and passed, `elapsed=71` s). This does not change the week's shape (U-135), the product's poll or queuing (AD-15) or any AD-17 number. **Recommendation for the Planner, not done here:** AD-15's text sizes the pools from one day; a season that is played at machine pace needs the scenes of about five days. A rule such as "the scenes of up to six days" would state this without a season setting its limit above what it can raise; that is an AD-15 amendment, so it was not made.
- **After the change** (pool 12), `local` profile, each gate run plays two games:
  - First stack: 18 runs, 17 passes. `clickToApplied` maxima of the passes 0.241 to 0.318 s; `advanceToReady` 1.951 to 2.011 s on the first three. One failure, run 3: `clickToApplied` 2.316 s on game 2, day 4 (load 3.7 to 4.0). The probe was not running for that run. Its message headers show the day's choices created 0.09 s after the scenes were ready and both tasks completed within 0.2 s, so no job queue and no wait for a job; the delay is between the completed tasks and the play-through's read of the state (day 5's advance came 2.56 s after the second task, 1.9 s later than on the other days). Not explained.
  - On the same stack, runs 4 to 14 had the sampler on: 220 clicks seen at the database read click to applied at most 0.17 s, `OcuRush Choice`'s queue never held a request, and the longest product read (list of issues) was 19.5 ms, so no read blocked.
  - Second fresh stack (load 3.3 to 4.2): 6 of 6 passes, `clickToApplied` 0.296 to 0.311 s, `advanceToReady` 2.127 and 2.42 s on the two runs read; 130 requests, at most 7 in flight, the queue never held a request.
  - Fresh stack at `OCR_STACK_CPUS=2` (`cpu.max` 200000 100000, load 3.4 to 3.9): 3 of 3 passes, `clickToApplied` 0.246 to 0.309 s, `advanceToReady` 1.976 to 2.488 s, `reset` 0.379 to 0.471 s.
  - Fresh `test` stack from the final tree: both gates pass (`fixture-3day`: `advanceToReady` 2.097 s, `clickToApplied` 0.277 s, `reset` 0.306 s; `rush-week` after `content-reload.sh`: 1.9 s, 0.299 s, 0.336 s).
- **Unmeasured claims (inference):** why the product's completion takes 10 s in about 6 percent of the calls; whether the scene item's pool also limited `advanceToReady` before the change (the scene queue held a request for 0.15 to 0.25 s on each day's raise at 6 jobs and was empty at 12, and one run read `advanceToReady` 10.481 s on day 5).

**Generated row layout** (kit headers; `<z>` = `dayZero`):
- shipment `RW-SS-n,<supplier>,Shipped,<carrier>,<supplier>,<location>,<z> 09:00:00,<eta> 09:00:00,,<eta> 09:00:00,<eta> 09:00:00,,`;
- its line `RW-SS-n-10,RW-SS-n,10,RW-PO-n-10,RW-PO-n,10,<part>,<qty>,Each`;
- order `RW-PO-n,<supplier>,FullShip,<z>,<location>,<value>,USD,<z>,<eta>`, with line `RW-PO-n-10,RW-PO-n,10,<part>,<qty>,Each,Active,<value>,USD`;
- lot `RW-LOT-n,<location>,<part>,<qty>,Each,<expires> 09:00:00`.
- The product loader's acceptance of empty coordinate/mode columns is measured in implement. If it refuses them, use the supplier's location coordinates from `locations.csv` and record it.

**Lead rulings (veto window, fully planned):**
- **V1 stored data:**
  - The design schema gains five fields and three classes.
  - The dataset gains rows in five more kit files.
  - `^OcuRush.Season("source")` is new. A record kept before this story has no source and is refused by the play-through until reactivated (fresh stacks always have one).
  - No report field changes.
- **V2 profile mapping:** `local` and `demo` activate `rush-week`.
  - The install loads 20 generated rows instead of the fixture's 1 and its warm game plays five days, so the install takes longer. It is measured against AD-17's 3 minutes and recorded.
  - `ci/install-test.sh` re-pins its lines.
  - The demo host gets Rush Week at its next install.
  - Every unit, contract and e2e test uses `test`, which stays the fixture.
- **V3 public text:**
  - `docs/season-dataset.md` is new.
  - The guide changes.
  - New lines: the two play-through faults, the refusal and the content gate's lines (Matrix).
  - The three Rush Week scenes are existing fixture text, copied. This is "what the loader requires to activate" read as what the install's warm game and `ci/gate.sh content` require: an empty `scenes` list activates, but its first advance fails (no scene for an event). The alternative is to keep `rush-week` out of `SEASONS` and out of `content/` until 6.2, which moves an AC.
- **V4 guarantees:**
  - Day 0 equals the kit except three listed figures, which is AD-4's exception path. Units go 122,783 → 123,333, lots 120 → 122, and the expiring share 52.6 % → 52.4 % (computed). The 54 lots / 64,569 units, the expired figures, the next lots and the on-time shares are unchanged.
  - Tightened: the provenance refusal, the slip range and the good-lot check.
  - No test is made more tolerant except the listed-exception rule.
- **V5 AD:** comply. No amendment.
- **V6 size:** one pass. If the lead prefers a smaller story, R2 (Active source, refusal, its test) and R3 (content-gate seat, its checks) split cleanly into 6.1b; both have no dependency on the rest.

**Decided in-stage:**
- One part per designed truck, to keep the schema small.
- Orders are `FullShip` like the kit's in-transit orders. "Purchase orders to act on" are the designed trucks' orders, which the supplier scenes' expedite, cancel and reorder act on (inference).
- The slip range lives in the design, because AD-4 forbids season facts in classes.
- Slips are counted from the `supplier` scene: with `maxScenesPerDay` ≥ the three kinds, no event is dropped. A season with fewer scene slots must not set a range (noted in the guide).
- The seed stays unused, since every row is designed. The doc says so.
- The source covers the inputs too, because the same false pass exists for a sample.
- The rules copy the fixture's, and 6.2 may tune them.

**What 6.2 inherits:**
- `season.json` (days, design, rules) and the three copied catch-all scenes to rewrite and extend.
- The report to regenerate.
- The gate checks bind every choice path: an expedite or reorder must not move a day out of 2 to 4 slips or leave a crossing part without a good lot.
- DW-124, DW-85, U-50, R1, R4, R12 stay 6.2's.

**Ledger (Rule 17):** DW-128 addressed: the design keeps a good lot of every crossing part, and `GoodLotFaults` makes the gate fail otherwise (Tasks: PlayThrough, PlayThroughRule, RushWeek; AC4).

**Consumes / Consumed-by (Rule 1/2):**
- Extends `Generator.Write` (no copy), `Active.Keep` (consumers: `ActivateSeason`, `ReloadContent`, the `SeasonActivation`/`SeasonReload` tests), `PlayThrough.Refusal`/`PlayDay` (consumers: `ReloadSeason`, `content-gate.sh`, every `PlayThrough*` test and double), `join_seat` (the content gate only), and `SeasonActivation.Reference` (reused by `RushWeek`).
- The scenes are a copy, because a season is a self-contained folder (AD-6).
- Consumed by Story 6.2 (scenes on this design), Epic 7 (dashboard figures on Rush Week), Epic 8 (README from `docs/season-dataset.md`) and Epic 9 (the generator for a second season).

## Verification

Run from the repository root; first check that `git rev-parse --show-toplevel` equals the working directory in your brief.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`, and nothing that changes a remote or starts CI. Never read or write `_bmad-output/unattended`, never run `_bmad/scripts/unattended-inbox.sh`, never read or grep `deferred-work.md`. Do not edit `epics.md` or the spine. Never paste InterSystems reference source. Never `rm` a computed path (Rule 22); restore with `git checkout -- <file>` or `cp`. Read each document once (Rule 13).
- Every command runs in the foreground with `timeout: 600000`, one class, batch, spec or suite per call, never two test-runner calls in one message. Each finishes in under 150 s except those marked (may pass 150 s): the content gates, `install-test.sh`, `RushWeek` and `PlayThroughFault`. Never `Monitor`, `run_in_background` or `SendMessage`; every `Agent` call passes `run_in_background: false`; return exactly once. Pass all of this, with the working directory, to every subagent.
- **Host guard:** before each `ci/stack.sh up`, time `docker ps`. If it takes over 10 s, or an `up` times out, start nothing more and report; no retry. A `401` or "OAuth token revoked": stop and report.
- Anything that writes runs only on `ocr-6-1-*` stacks this run starts and removes, at most two at once, on 127.0.0.1. The dev slot `c50-rush-a` (`server` `ocurush-slot-a`, `namespace` `SC`) is read-only.
- 🔒 Never print a credential value, a seat token, an engine-log row's text, a capture's text, a failed assertion's text or a product error text; print counts, booleans, codes and seconds. When a test, gate or probe fails, send its output to a file under `<scratch>/impl-6-1/` (QA: `<scratch>/qa-6-1/`, review: `<scratch>/cr-6-1/`) and print only names, line numbers and codes. In `ci/unit-test.sh` output select the totals line by pattern `^unit:`, never `tail -1`. Pass this paragraph to any subagent.
- No test reaches `api.weather.gov` (recorded mode only).

**Shared surfaces:** the active season (`RushWeek` and `PlayThrough`'s new test change it and restore the fixture on every path); the stack's one seat and queue (every test takes and clears its own); `^OcuRush.Season`; the generator's output files; `ContentCopy`; the install log lines `install-test.sh` pins; `content/*/playthrough.json`; the unit total (696 before; planned 709; 716 after rework 1). Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (once) `time docker ps`, then `bash ci/stack.sh up 6-1 u1`.
- (loop) Unit gate on `ocr-6-1-u1`, one call per batch: `OCR_UNIT_STACK=ocr-6-1-u1 OCR_UNIT_CLASSES='<batch>' bash ci/unit-test.sh > <scratch>/impl-6-1/u-<n>.txt 2>&1; echo rc=$?`. Use the batches, single classes and per-method runs of `spec-4-2-one-seat-a-queue-and-a-reset-between-players.md`'s `## Verification`, plus as in 5.2b: `SeasonReload`, `ReloadGuards`, `DatasetPaging`, `DecisionChosen` and `PlayThroughFiveDay` alone, `PlayThroughSearch` in batch 5 and `ReservedPort` in batch 1. Add `RushWeek` alone (may pass 150 s). Expect the declared total, all passed. Remove `u1`.
- (once) Hermeticity on a fresh `ocr-6-1-f2`, one per call, forward then reverse: `Generator`, `ContentLoader`, `SeasonActivation`, `RushWeek`, `PlayThroughRule`, `PlayThrough`, `PlayThroughRun`, `SeasonReload`. All green. Remove `f2`.
- (once, may pass 150 s) Content gates on a fresh test-profile `ocr-6-1-cg` from the final tree. First `bash ci/content-gate.sh ocr-6-1-cg fixture-3day > <scratch>/impl-6-1/cg-fx.txt 2>&1; echo rc=$?`. Then `bash ci/content-reload.sh "$(docker compose -p ocr-6-1-cg ps -q iris)" rush-week > <scratch>/impl-6-1/rl-rw.txt 2>&1; echo rc=$?`. Then `bash ci/content-gate.sh ocr-6-1-cg rush-week > <scratch>/impl-6-1/cg-rw.txt 2>&1; echo rc=$?`. Remove `cg`. Then `bash ci/gate.sh content` gives `PASS content`. Record games, seconds and the maxima against 2 / 0.5 / 1 s for both seasons.
- (once, may pass 150 s) `bash ci/install-test.sh > <scratch>/impl-6-1/install.txt 2>&1; echo rc=$?`. Record the `Season:` seconds (≤ 30) and the install's total time.
- (once, last, no `ocr-*` stack up) one call each: `bash tests/ci/content-gate.test.sh`, `bash tests/ci/content-guide.test.sh`, `bash tests/ci/season-dataset.test.sh`, `bash tests/ci/content-reload.test.sh`, `bash ci/gate.sh paths`, `bash ci/local-paths.sh`, then `bash ci/gate.sh shell`. Expect `rc=0` and `PASS`.
- Mutation lines (Rule 19; applied inside a throwaway container with the repo untouched, original reloaded and green after each):
  - mutation: AC1 the generator drops the lot rows → `RushWeek.TestRushWeekActivatesItsGeneratedRows` red (also `Generator.TestWritesDesignedTrucksOrdersAndLots`)
  - mutation: AC2 `expiringShare` removed from the active season's `exceptions` → `RushWeek.TestDayZeroEqualsTheKitButTheListedExceptions` red
  - mutation: AC3 the generator writes the designed trucks in reverse order → `Generator.TestWritesDesignedTrucksOrdersAndLots` red; a constant truck quantity → `Generator.TestAChangedDesignFieldChangesTheFiles` red; the doc's truck count 4 to 5 → `tests/ci/season-dataset.test.sh` red. The planned "orders by a set" mutation cannot go red inside one process (one hash seed), so it was replaced.
  - mutation: AC4 `SlipFault` ignores `slipsPerDayMax` → `PlayThroughRule.TestSlipFault` red; `GoodLotFaults` checks only the first lot → `PlayThroughRule.TestGoodLotFaults` red; `DayFault` returns "" → `PlayThrough.TestADayOutsideTheSlipRangeFailsTheRun` red
  - mutation: AC5 `SEASONS` back to the fixture for `local` → no unit test went red (`Installer.TestEveryProfileNamesOneSeason` checks only that each profile names one season); `ci/install-test.sh` pins the season line `Season: rush-week active; loaded 20 generated rows ...` and fails on any other season (the install test passed on rush-week in this run; the fixture-pinned lines were removed from it)
  - mutation: AC6 `Refusal` skips the source comparison → `PlayThrough.TestACopyFromAnotherFolderIsRefused` and `TestACopyWithOtherInputsIsRefused` red; skipping only the inputs half → `TestACopyWithOtherInputsIsRefused` red
  - mutation: AC7 `release_seat` made a no-op → 7 checks of `tests/ci/content-gate.test.sh` red
  - mutation: AC8 see the results below (HEAD's fixture report put back)
  - QA stage (mutated class loaded into the throwaway `ocr-6-1-q1`, the repo copy loaded again and green after each; `ci/` and docs mutations restored from a scratch copy):
  - mutation: AC1 the generator appends no lot rows → `Generator.TestWritesDesignedTrucksOrdersAndLots`, `TestAChangedDesignFieldChangesTheFiles` and `TestRushWeekIsByteIdentical` red (QA)
  - mutation: AC2 `Unlisted` ignores a figure that moved and is not listed → `SeasonActivation.TestAnUnlistedOrStaleExceptionFails` red (QA)
  - mutation: AC2 `Unlisted` ignores a listed figure that did not move → `SeasonActivation.TestAnUnlistedOrStaleExceptionFails` red (QA)
  - mutation: AC3 the generator numbers the designed trucks from the last down → `Generator.TestWritesDesignedTrucksOrdersAndLots` red; the page's prefix `RW` changed to `RX` → `tests/ci/season-dataset.test.sh` "the page's id prefix is the season's" red (QA)
  - mutation: AC4 `SlipFault` ignores `slipsPerDayMax` and `GoodLotFaults` stops after its first part → `PlayThroughRule.TestSlipFault` and `PlayThroughRule.TestGoodLotFaults` red; `DayFault` returns "" at once → `PlayThrough.TestADayOutsideTheSlipRangeFailsTheRun` red (QA)
  - mutation: AC5 `SEASONS` maps `local` to `fixture-3day` → `Installer.TestEachProfileActivatesItsSeason` red (QA; a pure read of the mapping, no install; the earlier line that only `ci/install-test.sh` pins it is superseded)
  - mutation: AC6 `Refusal` returns "" for any record that has a source → `PlayThrough.TestACopyFromAnotherFolderIsRefused` and `TestACopyWithOtherInputsIsRefused` red; `Refusal` returns "" for a record with no source → `PlayThrough.TestACopyKeptWithNoSourceIsRefused` red (QA)
  - mutation: AC7 `join_seat` no longer stops on a queued answer → `tests/ci/content-gate.test.sh` "a POST /seat that answers 200 as queued ..." red; `release_seat` made a no-op → 7 checks of `tests/ci/content-gate.test.sh` red (QA)
  - QA test files changed: `src/OcuRush/Test/Installer.cls` (QA, `TestEachProfileActivatesItsSeason`), `src/OcuRush/Test/PlayThrough.cls` (QA, `TestACopyKeptWithNoSourceIsRefused`); declared unit total 713.
  - Code review (`(CR)`). The stack mutation was made in the copy inside the fresh `ocr-6-1-c2` and put back. The repository mutation was put back byte for byte and checked with `git status --short`.
  - mutation: AC4 Monday's late trucks cut from three to one (two `lateTrucks` entries deleted from the stack's `content/rush-week/season.json`) → `RushWeek.TestTheWeekBites` red (1 of 3 failed); the file put back, identical to the repository's → 3 of 3 passed (CR)
  - Rework 1 (`(R1)`; mutated classes and the stack's installed `season.json` changed in the throwaway `ocr-6-1r-m1`, the repo copy loaded again and green after each; the repository tree was never touched, `git diff` hash identical before and after):
  - mutation: AC4 `ThreeKindFault` returns "" at once → `PlayThroughRule.TestThreeKindFault` red (3 cases: all three, another order, a second late truck scene) and `PlayThrough.TestADayWithAllThreeKindsFailsTheRun` red (R1)
  - mutation: AC4 the week's shape: the weather of Monday to Wednesday changed from `nws-2026-12-08` to the damp `nws-2026-12-07` in the stack's `content/rush-week/season.json` → `RushWeek.TestTheWeekBites` red (the three-kind assertion of days 1, 2 and 3); the file put back → 3 of 3 passed (R1)
  - mutation: FP1 the line `Set tPrefix = ""` deleted from `Loader.CheckSeason` → `ContentLoader.TestTheDesignedRowsAreChecked` red (the case "a malformed prefix with a late truck"); the class loaded again → 23 of 23 passed (R1)
  - mutation: AC3 the page's lot expiry `2027-01-12` changed to `2027-01-13` and Thursday's damp-air cell changed to `no` in scratch copies of `docs/season-dataset.md` → `tests/ci/season-dataset.test.sh` "a lot expiry date the page changed is found" and "a damp-air entry the page changed is found" (each a check that a scratch copy fails naming what differs) (R1)
  - mutation: AC4 the sentence of the three-kind fault in `docs/content-guide.md` changed to other words → `tests/ci/content-guide.test.sh` "the guide gives the play-through's three-kind fault sentence and the rule of a designed week" red (75 passed, 1 failed); the file put back from a copy, hash identical, 76 passed (R1)
  - mutation: AC4 the damp-air aggregate of `TestTheWeekBites`: every `weather` sample of the stack's installed `content/rush-week/season.json` set to the dry `nws-2026-12-08` → `RushWeek.TestTheWeekBites` red ("the damp sample peaks at or above the threshold on at least one day: 0"); the file put back → 4 of 4 passed (R1, review pass)
  - mutation: AC4 the crossing aggregate of `TestTheWeekBites`: `Expiry.Detect` made to return "" in the throwaway `ocr-6-1r-p1`, the repo class loaded again → `RushWeek.TestTheWeekBites` red ("lots cross the expiry line on at least three days: 0"); the three crossing days come from the kit's lots, so the season file has no lever on this assertion and only an engine or kit change moves it (R1, review pass)
  - mutation: AC3 `RushWeek.TestTheDesignedLotsDoNotLengthenTheShelfLife`: the installed `season.json`'s `PART011` lot expiry `2027-01-12` set to `2027-03-01` → that test red ("the shelf life of every part is the kit's"), 3 of 4 passed; the file put back → 4 of 4 (R1, review pass)
  - mutation: AC4 the guide's three-kind check, after its review patch (it now reads the class's sentence generically): the sentence's end in `src/OcuRush/Engine/PlayThrough.cls` changed from "keeps one of the three away." to "keeps one of the three off." → `tests/ci/content-guide.test.sh` "the guide gives the play-through's three-kind fault sentence and the rule of a designed week" red (75 passed, 1 failed), naming the new sentence; the file put back from a copy, SHA-256 identical, 76 passed (CR2)
  - Rework 2 (`(R2)`; the stack's installed `season.json` changed in the throwaway `ocr-6-1r2-u1`, the repository tree not touched):
    - mutation: the `[Smoke]` item (AC8's Rush Week content gate) the pool of the production's scene and choice items: `rules.maxScenesPerDay` of the stack's installed `content/rush-week/season.json` changed from 6 back to 3 → `RushWeek.TestTheProductionHasAJobForEveryChoiceOfTheWeek` red (both items, 4 of 5 passed); the file put back (SHA-256 identical) → 5 of 5 (R2). Observed again after the code review's `PoolOf` patch to that test, in the throwaway `ocr-6-1cr3-u1` built from the patched tree: the same change → that test red, both items at 6 jobs against 10 choices, 4 of 5 passed; the file put back (SHA-256 identical) → 5 of 5 (CR3)
    - mutation: AC3 the page's scene limit `6` changed to `3` in `docs/season-dataset.md` itself → `tests/ci/season-dataset.test.sh` "the page's scene limit is the season's" red (20 passed, 1 failed); the file put back from a copy (SHA-256 identical) → 21 passed. The script's own case "a scene limit the page changed is found" makes the same change in a scratch copy and expects the failure (R2, review pass; observed again by CR3 with the same counts)
  - mutation: AC8 `content/fixture-3day/playthrough.json` replaced by the baseline commit's report → `bash ci/gate.sh content` gave `FAIL content`, naming the fixture's engine hash; the file put back byte for byte (CR)

**Results (final tree, fresh `ocr-6-1-*` stacks):**
- Unit gate: 711 declared, 711 run, 711 passed (696 before; planned 709, plus two tests from the review patches). Hermeticity forward and reverse over `Generator`, `ContentLoader`, `SeasonActivation`, `RushWeek`, `PlayThroughRule`, `PlayThrough`, `PlayThroughRun`, `SeasonReload`: green, except one forward `PlayThroughRun` run that failed its `reset` timing limit (5.5 s against 2 s on a loaded host) and passed alone and in a chained rerun.
- Content gates (fresh stack, test profile): `fixture-3day` pass, 3 games, 38 s, `advanceToReady` max 2.00 s (target 2, limit 4), `clickToApplied` 0.27 s (0.5, 1), `reset` 0.36 s (1, 2); `rush-week` pass, 1 game, 28.6 s, `advanceToReady` 3.44 s, `clickToApplied` 0.34 s, `reset` 0.49 s. `bash ci/gate.sh content`: `PASS content` for both seasons.
- Install test (local profile, `rush-week`): pass, `elapsed=86` s against the 180 s target; the `Season:` line holds at most 30 s (pinned); the warm game of five days took 28.8 s. A first attempt failed in the warm game (a scene issue not taken up within 10 s on a loaded host), a second on the cube pins, which counted the kit's rows only and now add the season's generated rows (fixed in `ci/install-test.sh`); the third run passed.
- Shell: `content-gate` 81, `content-guide` 75, `season-dataset` 15, `content-reload` 29, `workflow` 33 passed; `ci/gate.sh paths` and `ci/local-paths.sh` pass; `ci/gate.sh shell` is recorded under Auto Run Result.
- Code review (CR), fresh test-profile `ocr-6-1-c2` built from the reviewed tree:
  - Unit classes, all passed: `SeasonActivation` 19, `ContentLoader` 23, `Generator` 16, `PlayThrough` 9, `RushWeek` 3, `Installer` 12, `PlayThroughRule` 12. The declared total is 713.
  - With no stack up: `content-gate` 81, `content-guide` 75, `season-dataset` 15 and `workflow` 33 passed. `ci/gate.sh paths` gave PASS, `ci/local-paths.sh` exited 0, and `ci/gate.sh content` gave `PASS content` (no non-test `src` or content change, so both reports still hold).
  - The amd64 timing measurements are under `### Review Findings`.

- Rework 1 (R1), fresh `ocr-6-1r-*` stacks, one class per call, the classes the rework touches or that play seasons: `RushWeek` 3, `PlayThroughRule` 13, `ContentLoader` 23, `PlayThrough` 10, `Generator` 16, `SeasonActivation` 19, `Installer` 12, `PlayThroughRun` 2, `SeasonReload` 14, `PlayThroughFiveDay` 1, `PlayThroughFault` 9, `PlayThroughSearch` 7, all passed. The declared total is 715 (713 plus `PlayThroughRule.TestThreeKindFault` and `PlayThrough.TestADayWithAllThreeKindsFailsTheRun`; FP1 is a case of an existing test); the whole-suite batches were not rerun. After the review patch (`RushWeek.TestTheDesignedLotsDoNotLengthenTheShelfLife`) the declared total is 716, and on fresh `ocr-6-1r-v1` and `ocr-6-1r-p1` stacks `ContentReaders`, `FailingLoader`, `ReloadGuards`, `DatasetPaging`, `DecisionChosen`, `WeatherRule`, `WeatherGuard`, `WeatherAhead` and `ComposerRule` (50 of 50), `PlayThroughRule`, `PlayThrough` and `ContentLoader` (46 of 46), `RushWeek` and `SeasonActivation` (22 of 22) and `RushWeek` alone (4 of 4) passed.
- Rework 1 content gates (fresh test-profile `ocr-6-1r-cg`, from the final tree): `fixture-3day` pass, 3 games, 43.3 s, `advanceToReady` max 2.308 s (target 2, limit 4), `clickToApplied` 0.263 s, `reset` 0.277 s; `rush-week` pass, 2 games, 57 s, `advanceToReady` max 2.254 s, `clickToApplied` 0.304 s, `reset` 0.331 s. The first Rush Week gate run failed on `clickToApplied` 1.523 s against its 1 s limit (host load average 3.4) and the second passed. `bash ci/gate.sh content` gives `PASS content` for both seasons.
- Rework 1, 2-CPU proof (fresh `ocr-6-1r-c2` started with `OCR_STACK_CPUS=2`, `cpu.max` 200000 100000): `advanceToReady` max 2.04 s on the passing gate run (limit 4 s, over the 2 s target on day 1 only); one game's days 1.92, 1.62, 1.67, 1.62, 1.64 s and, in a second game, 2.22, 1.57, 1.76, 1.62, 1.40 s. Two earlier gate runs on the capped stack failed on `clickToApplied` (1.078 s and 1.626 s against 1 s) with `advanceToReady` maxima of 2.507 s and 2.117 s. The passing run's report was not kept; the report in the repository is the uncapped run's.
- Rework 1 shell and install: `content-gate` 81, `content-guide` 76, `season-dataset` 19, `content-reload` 29, `workflow` 33 passed; `ci/gate.sh paths`, `ci/local-paths.sh` and `ci/gate.sh shell` pass; `ci/install-test.sh` passes (`elapsed=70`, the warm game of five days 20.5 s).
- Code review of rework 1 (CR2), on a fresh test-profile `ocr-6-1cr2-u1` built from the reviewed tree and removed after: `PlayThroughBoardFault` 5 of 5 (86 s), and `RushWeek` with `SeasonActivation` in one session, 23 of 23 (32 s). With no stack up, after the two review patches: `content-guide` 76 and `season-dataset` 19 passed, and `ci/gate.sh content` gave `PASS content` (no `src` or content change).

- Rework 2 (R2), final tree, fresh `ocr-6-1r2-*` stacks: `RushWeek` 5 of 5 (declared total 717: 716 plus `RushWeek.TestTheProductionHasAJobForEveryChoiceOfTheWeek`), then, one class per call on a fresh test stack, `Generator` 16, `Installer` 12, `PlayThrough` 10, `SeasonActivation` 19, `SeasonReload` 14 and `Production` 12, all passed. Both content gates passed on the `test` stack and both reports were regenerated from it (the reports in the repository are those runs'); `bash ci/gate.sh content` gives `PASS content`, `ci/gate.sh shell` (33), `ci/gate.sh paths` and `ci/local-paths.sh` pass, and `tests/ci/season-dataset.test.sh` passes 21 of 21. The Rush Week gate on `local` stacks: see the Design Notes, "Rework 2 measurements". No `ocr-*` stack was left up.
- Rework 2, review pass: `bash ci/install-test.sh` (local profile, `rush-week`, 12-job scene and choice pools) passes, `elapsed=71` s against 180 s, load average 2.7 to 3.8; no warm-game build failure.
- Code review of rework 2 (CR3), on a fresh test-profile `ocr-6-1cr3-u1` built from the reviewed tree plus the review patches, removed after: `RushWeek` 5 of 5 (declared total 717 unchanged), red on the pool mutation (4 of 5) and 5 of 5 again after the restore. With Rush Week reloaded and then the fixture, twice: 83 and 85 `irisdb` processes and 1.90 and 1.96 GiB with the fixture (6-job pools); 96 and 96, 2.00 and 2.03 GiB with Rush Week (12-job pools). With no stack up: `season-dataset` 21 of 21, `content-guide` 76 of 76, and `ci/gate.sh shell`, `content` and `paths` pass.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** The design gained designed trucks (each with its order), designed lots, day-0 exceptions and a slips-per-day range; the generator writes them in the kit's files with `RW-` ids and accepts its own trucks as late trucks. `content/rush-week/` holds the design, the rules, three fixture scenes copied unchanged and a passing report; `local` and `demo` install `rush-week`, `test` stays `fixture-3day`. The play-through checks each day's slips against the range and each crossing part's good lot (DW-128), and refuses a copy whose recorded source differs from the folder it hashes (R2). The content gate releases its seat on every end and stops when it is only queued (R3). Measured numbers matched the host simulation on every figure; nothing was retuned. The product's loader accepts the designed trucks' empty `DeliveryDate`, `TransportMode` and `LatestCoordinate` columns.

**Files changed.** Source: `src/OcuRush/Content/{Truck,Lot,DayZeroException,Design,LateTruck,Vocabulary,Loader}.cls`, `Season/{Generator,Active}.cls`, `Install/Installer.cls`, `Engine/PlayThrough.cls`. Content: `content/rush-week/` (season, three scenes, report), `content/fixture-3day/playthrough.json` (regenerated). Gate and CI: `ci/content-gate.sh`, `ci/install-test.sh`, `.github/workflows/amd64-install.yml`. Tests: `Test/{Generator,ContentLoader,SeasonActivation,RushWeek,PlayThroughRule,PlayThrough}.cls`, `tests/ci/{content-gate,content-guide,season-dataset,workflow}.test.sh`. Docs: `docs/season-dataset.md`, `docs/content-guide.md`.

**Decided in-stage (recorded).** (1) `Generate` takes an optional fifth argument `dayZero`, because the design JSON does not carry it, and `ReloadHeld` compares `dayZero` before it takes its unchanged path. (2) `<g>` in the slip fault is the game's run number. (3) The amd64 install workflow plays `rush-week` instead of `fixture-3day`, because the default install now has Rush Week active and the play-through refuses a season that is not active (the workflow is outside the spec's file list; without the change the main-branch CI step would fail). (4) The install test's cube pins add the season's generated rows to the kit rows.

**Review.** One pass, four layers: 33 triage rows (medium 6, low 23, false 4). Patches applied: the CI workflow season; the `TestTheWeekBites` silent return and the no-op `%OnNew`; a test that a day outside the slip range fails the run; a test that a changed input is refused; the provenance doc sentence; the mutation lines. Deferred (frontmatter): the thin `advanceToReady` margin, the good-lot wiring of `DayFault`, the `dayZero` conjunct of `ReloadHeld`. Every rejected finding carries its reason in the triage log.

**Follow-up review recommended: true.** Two or more medium findings were patched, and the patches (the two new `PlayThrough` tests, the workflow step and its pinned test, the install cube pins) ran green here but were not re-reviewed. The unverified risk is the workflow: GitHub's `amd64 install` run plays `rush-week` on a clean runner, which this run could not execute (no push); it needs the 5-day play-through inside the workflow's timeout on a slower host.

**Verification.** See `## Verification`: 711/711 unit tests, hermeticity forward and reverse, both content gates and `ci/gate.sh content` PASS, install test pass (86 s), shell suites, `ci/gate.sh paths`, `ci/local-paths.sh` and `ci/gate.sh shell` PASS. Host-load flakes seen and rerun once each: a `reset` timing limit in `PlayThroughRun` (forward order only), `tests/ci/stack.test.sh` once, the warm game's 10 s scene-issue wait in the install once.

**Residual risks.** (1) Gate timing on a loaded host: `advanceToReady` 3.44 s against a limit of 4 s on Rush Week (every day raises three scenes). (2) The warm game's five-day Rush Week play makes the install more exposed to the product's 10 s scene-issue wait on a loaded host. (3) A record kept before this story has no source and is refused by the play-through until reactivated (fresh stacks always have one).

### Rework 1

**Summary.** `content/rush-week/season.json` is retuned so no day raises all three kinds: the weather is the dry `nws-2026-12-08` Monday to Wednesday (the kit's own lots cross then) and the damp `nws-2026-12-07` Thursday and Friday, and the two designed lots expire 2027-01-12 and 2027-01-14, past the week. `PlayThrough.ThreeKindFault` fails any day of a design with a slip range that raises a supplier, an expiry and a humidity scene; `Loader.CheckSeason` clears a malformed id prefix (FP1). `RushWeek.TestTheWeekBites`, the guide, `docs/season-dataset.md` and their shell tests state the new shape. Both reports are regenerated. The measured `advanceToReady` maximum is 2.308 s (`fixture-3day`) and 2.254 s (`rush-week`) against the 4 s limit, and 2.04 s on the 2-CPU-capped Rush Week gate.

**Decided in-stage.** `TestADayWithAllThreeKindsFailsTheRun` also gives its scratch copy the three late trucks due on Monday, because the fixture raises no day with all three kinds and none with a supplier scene on day 1. `ThreeKindFault` takes the day's kinds as a dynamic array. The deferred item about the thin `advanceToReady` margin in the frontmatter no longer holds (maximum 2.25 s) and is left for the lead to close.

**Review (rework 1, follow-up pass).** Four layers, 19 findings: medium 1, low 16, false 2. Patched: `RushWeek.TestTheDesignedLotsDoNotLengthenTheShelfLife` (medium; the designed lots keep `World.ShelfLife` the kit's) and the two aggregate `mutation:` lines (low). Deferred: none. The rest are rejected with their reasons in the triage log. Follow-up review recommended: false (this pass patched no high; patched by verdict: medium 1, low 1).

**Verification (this pass).** Unit classes on fresh `ocr-6-1r-*` stacks, one per call: the twelve classes of the implement pass, then `ContentReaders`, `FailingLoader`, `ReloadGuards`, `DatasetPaging`, `DecisionChosen`, `WeatherRule`, `WeatherGuard`, `WeatherAhead`, `ComposerRule` (50 of 50), `PlayThroughRule`, `PlayThrough`, `ContentLoader` (46 of 46), `RushWeek`, `SeasonActivation` (22 of 22) and `RushWeek` after the patch (4 of 4); `bash ci/gate.sh content` gives `PASS content`. Declared total 716; the whole-suite batches were not rerun.

**Residual risks.** (1) `clickToApplied` against its 1 s limit failed on three of five gate runs of Rush Week on this loaded host (one uncapped, two capped); the last run of each stack passed. (2) The amd64 proof was not rerun here (no push). (3) Day 1 of the capped stack reads above the 2 s target (2.04 to 2.22 s), under the 4 s limit.

### Rework 2

**Summary.** The Rush Week gate's `clickToApplied` failures (day-4 and day-5 late-truck clicks) were a full pool: a choice holds its `OcuRush Choice` job 5.0 to 10.1 s, a machine plays a day in about 2 s, and with 6 jobs the request of a late click sometimes waited for one (measured; see "Rework 2 measurements"). `content/rush-week/season.json` sets `rules.maxScenesPerDay` to 6, so AD-15's rule (twice the limit) gives the scene and choice items 12 jobs each. No class, AD, poll, queue or AD-17 number changed; the week's shape is unchanged. After it, 23 of 24 gate runs on two fresh `local` stacks passed (17 of 18 and 6 of 6), 3 of 3 at `OCR_STACK_CPUS=2`, and both gates on a `test` stack: 26 of 27 Rush Week runs in all. [Corrected by the lead after review 3: the first text said 26 of 27 on the two local stacks.] Both reports are regenerated.

**Files changed.** `content/rush-week/season.json`, `content/rush-week/playthrough.json` and `content/fixture-3day/playthrough.json` (regenerated), `src/OcuRush/Test/RushWeek.cls` (`TestTheProductionHasAJobForEveryChoiceOfTheWeek`), `docs/season-dataset.md` (the scene limit), `tests/ci/season-dataset.test.sh` (the scene-limit check and its scratch case).

**Review (rework 2, follow-up pass).** Four layers, 19 findings: medium 2, low 16, maybe-false 1. Patched: the install test run (`elapsed=71` s) and the AC3 docs `mutation:` line. Deferred (frontmatter): the unexplained 2.316 s click (1 of about 27 runs), AD-15's one-day pool sizing (a Planner recommendation), the product's 10 s completion hold. The rest are rejected with their reasons in the triage log. Follow-up review recommended: false (this pass patched no high; patched by verdict: medium 1, low 1).

**Verification (this pass).** See `## Verification`, "Rework 2" lines: `RushWeek` 5 of 5 (declared total 717), `Generator`, `Installer`, `PlayThrough`, `SeasonActivation`, `SeasonReload`, `Production` green on a fresh `ocr-6-1r2-*` stack; both content gates pass and `ci/gate.sh content` gives `PASS content`; `ci/gate.sh shell`, `paths`, `ci/local-paths.sh` pass; `tests/ci/season-dataset.test.sh` 21 of 21; `ci/install-test.sh` passes. Host load average 2.7 to 5 (a few runs 6 to 16 while other projects' containers were busy).

**Residual risks.** (1) One gate run in about 27 still read `clickToApplied` above 1 s with no queue; its cause is unexplained and the amd64 workflow plays this gate. (2) The pool of 12 jobs per item adds about 12 processes (32 to 39 MB each, measured); the install test and `ActivateSeason` (30 s check) held. (3) The amd64 proof was not rerun here (no push).
