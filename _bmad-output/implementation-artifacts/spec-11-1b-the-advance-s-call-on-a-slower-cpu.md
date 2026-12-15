---
title: "Story 11.1b: The advance's call on a slower CPU"
type: 'chore'
created: '2026-12-14'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** On a slower CPU the advance's call (`call` in the play-through's advance probe: the seconds of `OcuRush.Engine.Turn.Advance`) grows 1.3 to 3 times: 0.579 to 0.777 s on the hosted runner, 1.017 to 2.653 s on the demo host (platform-facts, Story 8.2c M1 to M3). The product's analysis queue (`queue`) stays about 2 s. Nobody has measured how much of the call is OcuRush's own work and how much is the product's calls, so nobody knows whether OcuRush can shorten it (DW-271). Rush Week's slowest advance in Story 11.1 was 2.404 s (call 0.273 s, queue 1.995 s), over the 2 s target and inside the 4 s limit.

**Approach:** On one throwaway `local`-profile stack with Rush Week, capped with `OCR_STACK_CPUS` and recapped with `docker update --cpus` (Story 8.2b's M1 method), time each step of the advance's call at 2 CPUs and at 0.5 CPU. Use scratch probe copies of the classes, loaded into that stack only and never committed. Record each step's side (OcuRush or the product) and seconds in a new section of `docs/handoff/platform-facts.md`, and pin the section with `tests/ci/platform-facts.test.sh`. Make at most one small cut, and only of work the call discards or repeats (D3). With no such cut, nothing under `src/OcuRush` changes, and the measurement is the deliverable.

## Boundaries & Constraints

**Always:**
- Every measured game plays recorded weather. `OcuRush.Engine.PlayThrough.Run` sets the override itself. A scratch routine that does not go through `Run` calls `OcuRush.Engine.Weather.Recorded(1)` first and `Recorded(0)` last.
- Measure only on throwaway stacks named `ocr-11-1b-<purpose>` (AD-12), at most two at once. Each stack is removed with `bash ci/stack.sh down <literal name>` by the agent that started it. Before each measurement, confirm that the cap is in place by reading the container's `cpu.max`. Every `docker` command names its container or compose project explicitly (Rule 13).
- Scratch probe copies, scratch routines and their outputs stay in the session scratchpad. They reach the stack by `docker cp` and `$System.OBJ.Load`, and they never enter the tree.
- The doc says which numbers are measured, the cap, the stack's profile and the host (`architecture`, CPU model and count, as Story 9.0's section prints them). Anything not measured is labeled (inference).
- The doc and the test are public text (US English). They hold no host IP address, no secret, no home-directory path and no other contest entry's name. Classes are cited by name. No InterSystems source is pasted.
- If a cut lands, both shipped seasons' `playthrough.json` are regenerated after the last source change and pass `bash ci/gate.sh content` (AD-7).
- Comments state the contract only (Rule 14). Code is ASCII.

**Never:**
- No change to any limit, target, pool size, poll interval, queue, scene time, retry count or pause, or `maxScenesPerDay` (AD-15, AD-17). No change to what an advance writes, raises, builds, reads from the product or returns.
- No run on the demo host, no hosted CI run and no dev-slot measurement. Slot A (`ocurush-slot-a`, namespace `SC`) is only for loading and compiling, if it is used at all.
- No committed probe, timer or debug output in `src/OcuRush`. No change to `content/`, apart from the two regenerated reports after a cut.
- No cut larger than D3 allows. A larger saving is recorded with its seconds as a candidate, and this story stops at the measurement.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Step table, both caps (DW-271) | Probed recorded Rush Week play-throughs at `OCR_STACK_CPUS` 2 and at 0.5 on `ocr-11-1b-m1` | The doc's table lists each step of the call with its side and its mean and max seconds at each cap. An `unattributed` row is the call less the timed steps, so each cap's step means add up to that cap's mean call | If a cap's play-through fails, the doc records what failed and the numbers that were read. Nothing is rerun to get a pass |
| The phase-2 cube probe (8.2c occurrence) | Same runs | `LastCubeEventId` and `LockRows` inside phase 2's `SyncCubes` each have their own row. Their result is discarded on that path | No error expected |
| Probe overhead | Unprobed `ci/content-gate.sh` at each cap on the same stack | The report's `call` values are given next to the probed means, so the reader can see what the probes add | After each unprobed run, `git checkout -- content/rush-week/playthrough.json` restores the tree |
| No cut qualifies | No OcuRush step meets D3 | Nothing under `src/OcuRush` changes. The doc says "No cut" and names the largest OcuRush step with its seconds | No error expected |
| A cut qualifies | One step meets D3 | The cut lands with a test. At 0.5 CPU the re-measured step is at most half of its mean before the cut, or the cut is reverted. Both reports are regenerated and pass | Revert, and record the cut as a candidate that was tried |

</intent-contract>

## Code Map

- `src/OcuRush/Engine/Turn.cls:156-261` -- `Serve`, the turn's wrapper around `Advance.Advance`: role check, `TurnLock.Take`, `Reset.InProgress`, `Game.Current`, `Log.Flush`, `TurnLock.Release`. The probe's outermost step.
- `src/OcuRush/Engine/Advance.cls:96-155` -- `Advance`: `Raise` (only on a day that is still raising), `Settle(1)`, `Repair`, `Refusal`, `WORLD.Plan`, `Season.Active.Copy`, `WEATHER.SampleFor`/`Call`, `Later.Work`, the three detectors, `Decision.Chosen`, `Events`, `Commit` (phase 1), `Weather.Ahead`, `Raise` (phase 2). These are the step boundaries.
- `src/OcuRush/Engine/Advance.cls:285-360` -- `Raise`/`Find` (`:302`): `Reset.SyncCubes()` (its probe is discarded), `KpiDefinitions.ForKind`, `Issues.RaiseKpiIssues` (REST) for each kind, `Dataset.ListRecords("issues")` (REST) for each scene, `Analyze` (`GetRecord` and `StartAnalysis`, both REST), `MarkOpen`.
- `src/OcuRush/Engine/Advance.cls:404` `Settle` and `:498` `Repair` -- on an open day, `Settle` runs `Analysis.StampAnalyses` (an in-process product task) and reads each scene's issue over REST.
- `src/OcuRush/Engine/World.cls:50-80` -- `Plan`: `Season.Active.Copy` again, then REST lists of `supplyshipments`, `demandplans`, `billofmaterials` and `productinventories`, plus the supplier KPI on some days.
- `src/OcuRush/Engine/Reset.cls:419-429` -- `SyncCubes(cubes, Output probe)`: `Cubes.LastCubeEventId`, `SynchProductCubes` (product task), `BuildOwnCubes` (all three own cubes: `OcuRushEventCube`, `OcuRushLedgerCube`, `OcuRushHumidityCube`), `Cubes.LockRows(mark)`. Callers: `Advance.Find` (probe discarded), `Reset` at `:139` (probe discarded), `Board.Close` at `Board.cls:134` (reads the probe into the click's `synchAttempts`/`buildAttempts`/`lockRows`).
- `src/OcuRush/Product/Cubes.cls:151-173` -- `LastCubeEventId` (one SQL MAX) and `LockRows` (opens every cube event row after the mark).
- `src/OcuRush/Product/Gateway.cls:103` -- `Rest`, the one REST client (each call signs in: PBKDF2, about 3 ms of one core, Story 3.5). It writes one `OcuRush.Store.CallLog` row per request (`Ms`, `Run`, `Day`, `EventUid`). The call log has no process column, and scene processes write rows at the same time. A per-process accumulator in a scratch copy of `Rest` is what separates the advance's own REST time.
- `src/OcuRush/Engine/PlayThrough.cls:515-526,602-622,650` -- `TimeDay` times `call` around `Turn.Advance`. `Ready` builds the probe `{call, queue, scenes, reraised}`, and `QueueSeconds` reads the queue. `:43,124,145` -- `Run`'s recorded-weather override.
- `ci/stack.sh:17-20,163-200` -- `OCR_STACK_CPUS` and the `cpus=... cpu.max=...` line. `ci/content-gate.sh` -- an unprobed gate run on a named stack. Its probe lines print `call` and `queue`.
- `docs/handoff/platform-facts.md:446-478` (Story 8.2b, the format and method to follow), `:480-533` (8.2c M1 to M4, the numbers DW-271 quotes), `:534-554` (Story 9.0, the latest section; the new one goes after it and before `## Public tracker facts (Story 4.0b)` at `:556`).
- `tests/ci/platform-facts.test.sh` -- checks one section's structure with `section`, `check` and the class-file and home-path checks. Extend it here (Rule 2).
- Tests near `SyncCubes` (they matter only if a cut changes it): `src/OcuRush/Test/CubeBuild.cls`, `Advance.cls`, `Reset.cls`, `BoardBound.cls`, `BoardScene.cls`, `PlayThroughRun.cls`.

## Tasks & Acceptance

**Execution:**
1. Scratchpad only: write the probe copies and the session script. Copy `Advance.cls`, `Turn.cls`, `Reset.cls` and `Gateway.cls`. Each probe adds the elapsed seconds of one step (`OcuRush.Engine.Advance.Now`, `Advance.cls:597`) to a process-private node keyed by run, day and step, only while an advance's call runs. Also time phase 2's `LastCubeEventId`, `SynchProductCubes`, `BuildOwnCubes` and `LockRows`, and keep the REST seconds and count inside each step. Contract: probed results equal unprobed results. -- the instrument (D2).
2. Measure on `ocr-11-1b-m1` (`OCR_STACK_PROFILE=local OCR_STACK_CPUS=2 bash ci/stack.sh up 11-1b m1`):
   - (a) An unprobed `bash ci/content-gate.sh ocr-11-1b-m1 rush-week` at 2 CPUs. Save the output, then run `git checkout -- content/rush-week/playthrough.json`.
   - (b) Load the probe copies and run `OcuRush.Engine.PlayThrough.Run("rush-week", .r)` in one iris session. Print each advance's step seconds, its REST seconds and count, and the report's `call`, `queue` and `scenes`. Load the tree's originals back.
   - (c) `docker update --cpus 0.5` on the stack's `iris` container. Read `cpu.max` (`50000 100000`), then repeat (a) and (b).
   - Keep every output in the scratchpad. -- DW-271.
3. `docs/handoff/platform-facts.md` -- add the section `## The advance's call on a slower CPU (measured, Story 11.1b)` after Story 9.0's section. It holds:
   - the method and host;
   - a step table (`Step`, `Side`, then mean and max at 2 CPUs and at 0.5 CPU) whose step means add up to the mean call at each cap, with an `unattributed` row;
   - a line for each cap: `OcuRush's own share: <s> s of a <s> s call` (the sum of the `OcuRush` rows);
   - the unprobed `call` and `queue` next to the probed values;
   - the advance less `call` and `queue` (the take-up to ready);
   - a `Reading` bullet in which every unmeasured statement is labeled (inference);
   - a `Result` bullet that starts `Cut:` (the method changed and its seconds before and after) or `No cut:` (the reason, and the largest OcuRush step with its seconds).
   -- DW-271, the AC's surface.
4. `tests/ci/platform-facts.test.sh` -- add checks for the new section:
   - the heading appears exactly once, after Story 9.0's heading and before `## Public tracker facts (Story 4.0b)`;
   - it names `OCR_STACK_CPUS` and a `cpu.max` reading for both caps;
   - the step table has a `Side` column whose values are only `OcuRush`, `product` or `unattributed`, and has a row for `LastCubeEventId` and a row for `LockRows`;
   - there is one `OcuRush's own share:` line for each cap;
   - the `Result` bullet starts `Cut:` or `No cut:`;
   - each `OcuRush.*` class named in backticks has its source file;
   - the section holds no home-directory path and no IPv4 address.
   Add one break case: a scratch copy of the doc without the share lines fails, naming them (`fails_with`). -- pins AC1.
5. Only if D3 qualifies a cut: change the one method under `src/OcuRush` and add or extend a unit test that pins the cut's contract (for example, a caller that does not ask for the probe gets none, and `Board.Close`'s probe still counts). Re-measure step 2(b) at 0.5 CPU on a stack built from the cut tree. Then regenerate both reports (Verification). Otherwise skip this task. -- DW-271's cut, AD-7.

**Acceptance Criteria:**
- AC1 (DW-271): Given a throwaway `local`-profile stack with Rush Week in recorded weather, capped with `OCR_STACK_CPUS`, when the advance's call is measured at 2 CPUs and at 0.5 CPU, then `docs/handoff/platform-facts.md` records each step's side and seconds at both caps, including phase 2's `LastCubeEventId` and `LockRows`, and OcuRush's own share against the product's calls. Each unmeasured statement is labeled (inference), and `bash tests/ci/platform-facts.test.sh` passes with the new checks.
- AC2: Given the final tree, when `bash ci/gate.sh content` runs, then it passes. If no cut landed, `git diff --stat <the story's baseline revision> -- src/OcuRush content` is empty. If a cut landed, both reports are regenerated, each timing is within AD-17's limits, and no limit, pool, poll or queue differs from the baseline.
- AC3 (only if a cut lands): Given the cut, when the step is re-measured at 0.5 CPU, then its mean is at most half its mean before the cut, the unit classes in Verification pass, and the advance's summary, the click's probe and the reset's results are unchanged.

## Spec Change Log

## Review Triage Log

## Design Notes

**Governing decisions:** AD-1: the gateway boundary defines "the product's calls". AD-2: the steps of phases 1 and 2. AD-7: a cut changes `engineHash`, so both reports are regenerated. AD-12: throwaway stacks only. AD-15 and AD-17: no pool, poll, limit or target changes. AD-19: recorded weather. No AC contradicts an AD's Rule.

**Ledger inbox (Rule 17):** DW-271: tasks 1 to 5 and AC1 to AC3. Its two occurrences are covered too: 8.2c's phase-2 `LastCubeEventId`/`LockRows` (matrix row 2, AC1) and 11.1's 2.404 s advance (the doc puts it beside the new numbers).

**Integration ACs (Rule 1/2):** This story adds no service, module or shared component. A cut, if any, changes an existing method, and AC3 keeps its consumers green.
- `Consumes:` `ci/stack.sh`'s `OCR_STACK_CPUS` (Stories 3.5 and 8.2b), the play-through's advance probe (Story 6.2c) and the gateway's REST client.
- `Consumed-by:` Story 11.1c, whose first report is made on the tree this story leaves (11.1's D1), and Story 11.1d, whose guide sentence on the queue wait can cite the new section.

**Extend, don't copy (Rule 2):** the section follows Story 8.2b's format, and its method extends 8.2b's M1. The checks extend `platform-facts.test.sh`'s `section`/`check` pattern for a second section. A cut to `SyncCubes` would extend its existing `probe` output rather than add a second sync method.

**Decided in-stage:**
- D1. **The caps are 2 and 0.5 CPU on one stack, recapped with `docker update`.** 2 CPUs is the gate's reference (the reports are made at 2). At 0.5 CPU, Story 8.2b measured a click and reset profile that matches the hosted EPYC runner and the demo host's premium cores. 1 CPU barely differed from 2 (8.2b M1). One stack keeps the two caps comparable. Reversible.
- D2. **Instrument: scratch probe copies, never committed (Story 3.5 and 6.2c precedent).** A per-process REST accumulator in a scratch copy of `Gateway.Rest` is used because the call log has no process column and scene processes write to it at the same time. `%Monitor.System.LineByLine` is an allowed alternative if it gives the same step split. Neither one enters the tree.
- D3. **What counts as measurable, and which cut is allowed.**
  - Sides: anything that runs inside an `OcuRush.Product.*` method is `product` (AD-1). That includes REST round trips with their sign-in, `SynchProductCubes`, `StampAnalyses` and the `SC_Data` writes. Exceptions: `BuildOwnCubes` (OcuRush's own cubes), `LastCubeEventId` and `LockRows` are `OcuRush` rows of their own, because OcuRush chose to run them. Everything else is `OcuRush`.
  - OcuRush's own share is "measurable" when its rows add up to at least 0.05 s of the mean call at 0.5 CPU.
  - A cut qualifies only when all of these hold: its step's mean at 0.5 CPU is at least 0.02 s; the call either discards that work's result (as phase 2 discards `SyncCubes`' probe) or repeats an identical in-process read within the same call; the change is in one class and about 30 lines or fewer; and it changes no write, cube build, product call, output or timing setting.
  - Anything else (for example building fewer cubes, or caching product reads) is recorded with its seconds as a candidate for the Contest Planner, not cut (the time box; tie-breaks 2 and 4).
- D4. **No new committed probe field.** The report's `{call, queue, scenes, reraised}` probe stays as it is. Adding fields would change `src/OcuRush` and every report for a number that this story records once.
- D5. **Public text:** the new section and the test's messages are public. Measurements only, no claim about the product beyond what was measured. The lead files them as a veto item, as for earlier platform-facts sections.

## Verification

**Shared surfaces:**
- `docs/handoff/platform-facts.md`'s sections, read by `tests/ci/platform-facts.test.sh` (the tracker-facts section's place before the leads must hold).
- If a cut lands: the engine hash (both `playthrough.json`), the probe of `Reset.SyncCubes` (read by `Board.Close`, the click probe and `Test.CubeBuild`/`BoardBound`), and the unit total (record the count before, and expect +0 unless a `Test*` method is added).

Every test added or changed passes on a fresh environment, in either order.

Every command runs in the foreground with `timeout: 600000`, with its output in a file under the session scratchpad. Never start a second copy of a command or end the turn while one runs. At most two `ocr-*` stacks are up at once. Each is removed by the agent that started it, and none is left up at the end. After every unprobed gate run, `git checkout -- content/<season>/playthrough.json`. Removals follow Rule 22.

**Commands:**
- (loop) `bash tests/ci/platform-facts.test.sh` -- expected: pass, with the new checks and the break case.
- (once) The measurement in Task 2: each step in its own call (stack up; gate at 2; probed run at 2; recap and read `cpu.max`; gate at 0.5; probed run at 0.5). Expected: every step finishes and is recorded. The probed runs finish without error.
- (loop, only with a cut) `bash ci/stack.sh up 11-1b u1`, then one call per class: `OCR_UNIT_STACK=ocr-11-1b-u1 OCR_UNIT_CLASSES='<c>' bash ci/unit-test.sh` for `CubeBuild`, `Advance`, `Reset`, `BoardBound`, `BoardScene`, `PlayThroughRun`. Expected: all passed.
- (once, only with a cut) Regeneration after the last source change:
  - `OCR_STACK_PROFILE=local OCR_STACK_CPUS=2 bash ci/stack.sh up 11-1b rw`, then `bash ci/content-gate.sh ocr-11-1b-rw rush-week`;
  - `bash ci/stack.sh up 11-1b cg`, then `bash ci/content-gate.sh ocr-11-1b-cg fixture-3day`;
  - remove both stacks.
  - Expected: PASS. Record each season's advance, click and reset maxima.
- (once, only with a cut) The full unit suite on a fresh `ocr-11-1b-f1`, in batches of about 100 tests, one call each. Expected: declared = passed = the new total.
- (once) `bash ci/gate.sh content`, then `bash ci/gate.sh shell`, then `bash ci/gate.sh paths`, with no `ocr-*` stack up -- expected: PASS.
- (once) `bash tests/ci/platform-facts.test.sh` twice in a row -- expected: both green.

**Pinning mutations** (each applied, observed red, reverted, the tree byte-identical, then recorded here as a `mutation:` line):
- AC1: the `OcuRush's own share:` lines removed from a scratch copy of the doc → the break case covers it. The same lines removed from the real doc → `platform-facts.test.sh` red, naming them. Also: the `LockRows` row removed → red.
- AC2: one added newline at the end of a `src/OcuRush` class → `bash ci/gate.sh content` red on both seasons.
- AC3 (only with a cut): the cut reverted in a scratch copy loaded into the unit stack → the cut's pinning test red.

## Auto Run Result

Status: ready-for-dev
Blocking condition: none
