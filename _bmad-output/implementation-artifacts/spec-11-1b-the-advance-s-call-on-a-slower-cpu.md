---
title: "Story 11.1b: The advance's call on a slower CPU"
type: 'chore'
created: '2026-12-14'
status: 'done'
baseline_revision: '4583ade03605bf87f494068d4d3fa4e74aae5047'
baseline_commit: '4583ade03605bf87f494068d4d3fa4e74aae5047'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
warnings: ['oversized']
deferred:
  - summary: >-
      At 0.5 CPU the reset's maximum was over its 2 s limit in all three runs (2.89 s unprobed, 2.964 and 2.523 s probed), where Story 8.2b's M1 read 1.705 s at that cap on an earlier tree, so the unprobed 0.5-CPU gate failed on the reset.
    evidence: |-
      Recorded in the new platform-facts section (probe table and Reading) and in D8; the cause was not looked into and nothing was rerun, raised or excluded. The 2-CPU gate passes. Whether it is a defect to ledger is the Contest Planner's call (timing reds stay ledgered defects).
    location: >-
      docs/handoff/platform-facts.md (Story 11.1b section)
    severity: medium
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

### Review Findings

Code review of 2026-12-15, full mode: the spec and the spine's AD-1, 2, 7, 12, 15, 17 and 19. Layers: blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor, plus the reviewer's own Rule 2 and awk-portability checks. 36 rows; 14 entries after grouping (high 0, medium 3, low 11): 13 patched, 1 deferred to an existing ledger entry (DW-288), 13 rows rejected (below). ADs: no mismatch (no cut; `src/OcuRush` and `content` unchanged since `4583ade`; `ci/gate.sh content` PASS; the sides follow AD-1's `OcuRush.Product` boundary; the measurement ran on a throwaway `ocr-` stack, AD-12). Rule 3: exempt (a handoff document and its CI checks, no user-facing surface). Rule 1: no service introduced.

- [x] [Review][Patch] [med] A pipe into `grep -q` under `set -o pipefail` goes red where awk writes to the pipe unbuffered: under busybox, awk takes SIGPIPE (141), and `step_table` (the `LastCubeEventId` row) and the 4.0b check `every_fact_has_its_source` failed (38 of 40). Each producer is now captured into a variable first, also in `result_bullet`, `names_what_exists` and `overhead_rows` [tests/ci/platform-facts.test.sh:47,110,153,197] — fix-risk low (same checks, same messages; 40 of 40 on macOS awk 20200816, busybox, mawk 1.3.4 and gawk 5.2.1); in-story; spec-clear; edge-case-hunter+reviewer.
- [x] [Review][Patch] [med] The Result stated an unmeasured generalization without the (inference) label ("a CPU quota on this host does not reproduce the demo host's growth, which was not measured here"), and `inference_labels` read only the Reading and the candidates. The sentence now carries the label (only 0.5 CPU was tried; the demo host was not measured here), and the check reads the Result too [docs/handoff/platform-facts.md:625; tests/ci/platform-facts.test.sh:249] — fix-risk low (one sentence, one loop word); in-story; AC1; verification-gap+blind-hunter+acceptance-auditor.
- [x] [Review][Patch] [low] The Reading's spikes "of 0.04 to 0.2 s on rows that take 0.001 s at 2 CPUs" did not match the table: those rows peak at 0.045 to 0.057 s, and 0.2011 s is `World.Plan`'s REST row (0.057 s at 2 CPUs). Now "0.04 to 0.06 s on rows that take 0.002 s or less" [docs/handoff/platform-facts.md:623] — fix-risk low; acceptance-auditor+edge-case-hunter+reviewer.
- [x] [Review][Patch] [low] Two inferences were worded "is an inference" instead of carrying the (inference) label (the weather hand-off, the throttle spikes); relabeled [docs/handoff/platform-facts.md:623] — fix-risk low; blind-hunter+acceptance-auditor.
- [x] [Review][Patch] [low] The ledger-cube candidate said the build "may be needless" and that its readers were not checked. The tree shows the dashboard's score (`OcuRush.BI.ScoreKpi`, task `ledger` over `OcuRushLedgerCube`) reads it at any time and phase 1 writes ledger lines when a later effect falls due (`OcuRush.Product.World`), while the day's board rebuilds it first (`OcuRush.Engine.Board` `Compute`). The sentence now names them, labeled as read from the code [docs/handoff/platform-facts.md:624] — fix-risk low; acceptance-auditor.
- [x] [Review][Patch] [low] "The two probed means at one cap differ by 0.003 s and 0.005 s": the table's means differ by 0.0032 and 0.0055 s; now stated to four decimals [docs/handoff/platform-facts.md:621] — fix-risk low; reviewer.
- [x] [Review][Patch] [low] The Reading's three reset readings did not point to their ledger entry; "(DW-288)" added [docs/handoff/platform-facts.md:623] — fix-risk low; blind-hunter.
- [x] [Review][Patch] [low] The ratio messages read "the mean call grew grew 3.18 times" (public test text); the label is now quoted and not followed by "grew" [tests/ci/platform-facts.test.sh:229] — fix-risk low (the break case still matches "grew 3.18 times"); blind-hunter+edge-case-hunter.
- [x] [Review][Patch] [low] The largest-OcuRush-step check also compared product rows, a false red for a product row over 0.195 s; it now reads `OcuRush` rows only [tests/ci/platform-facts.test.sh:285] — fix-risk low; blind-hunter+edge-case-hunter.
- [x] [Review][Patch] [low] The IPv4 check missed an address that ends a sentence ("10.0.0.1."); a trailing period is now allowed [tests/ci/platform-facts.test.sh:162] — fix-risk low; edge-case-hunter.
- [x] [Review][Patch] [low] `overhead_rows` ended in `[ "$n" -eq 6 ]`, true whenever reached; removed [tests/ci/platform-facts.test.sh:197] — fix-risk low; verification-gap+blind-hunter.
- [x] [Review][Patch] [low] Rule 14: the test header described the first 11 checks only, "(QA)" tags narrated authorship, and `Needs:` left out `mktemp`. The header now states every check's contract, and the tags are gone [tests/ci/platform-facts.test.sh:1-14] — fix-risk low; blind-hunter+acceptance-auditor.
- [x] [Review][Patch] [low] Rule 2: `slow_section`, `slow_classes` and `slow_names_what_exists` repeated `section`, `classes` and `names_what_exists` for a second heading (the stated reason, "extend the pattern", is weak). `section` and `classes` now take a heading, and `have_sources` serves both sections [tests/ci/platform-facts.test.sh:26,58,80,156] — fix-risk low; reviewer.
- [x] [Review][Defer] [med] DW-288's "so not an Epic 11 regression" rests on a base run that was itself disturbed: click 11.017 s and advance 5.775 s, against 0.879 and 3.157 s on this tree at the same cap, with no `cpu.max` or load recorded [_bmad-output/implementation-artifacts/deferred-work.md DW-288; cycle-log-epic-11.md `lead_task`] — deferred: an existing root cause; a status-keeping caveat trailer was appended to DW-288 (escalated, owner burndown, for the decision sheet); the cycle-log line is the lead's — fix-risk med; out-of-footprint; blind-hunter+edge-case-hunter+acceptance-auditor.

Rejected:
- false: the Result gives the wrong reason for keeping the cube builds (acceptance-auditor). The builds' result is the cubes, which are read: the event and humidity cubes by the issue KPIs inside the call, the ledger cube by the dashboard's score. D3's "discards" names a result the call drops, such as `SyncCubes`' probe.
- false: code readings lack the (inference) label (blind-hunter, acceptance-auditor: the 0.02 s poll, "each with its sign-in", the KPI cubes). They are readings of the named classes, checked true in this review (`Weather.POLLSECONDS`, `Gateway.Rest`, `KpiDefinitions`); the label marks claims about time and cause.
- false: the unattributed row makes the sum check hold by construction (edge-case-hunter). The matrix defines the row as the call less the timed steps; the share lines state it and `product_share` pins it.
- low: the Reading's 0.521 to 0.704 s range, the comparison table's other calls, its Result column and the three reset readings are not checked against each other (verification-gap, blind-hunter, edge-case-hunter). A document measured once; a check per prose figure grows the suite out of proportion.
- low: two break cases would also pass on an empty copy (verification-gap). Each copy is one fixed `grep -v` of the real document, whose section other checks pin, and each break case goes red when its check stops failing.
- low: a Cut Result's seconds are unchecked, the largest step at 2 CPUs is unchecked, and a negative unattributed residual would read as a non-numeric cell (edge-case-hunter, blind-hunter). No cut landed (a cut brings AC3's re-measurement), the document is measured once, and each fix adds a branch.
- spec edit: the Auto Run Result's and the Run record's "18" counts, D8's and the `deferred:` item's wording, and `status: done` against `review` in the tracker (blind-hunter, acceptance-auditor, verification-gap, edge-case-hunter). The cycle log's spawn line `story_base=4b7ca9d` against `4583ade` is the lead's file.

Review run: `bash tests/ci/platform-facts.test.sh` 40 passed twice in a row (macOS awk 20200816), and 40 passed under busybox (alpine), mawk 1.3.4 and gawk 5.2.1 (ubuntu:24.04), each in a `--rm` container with the tree mounted read-only; `bash ci/gate.sh content`, `shell` (19 files, no failure) and `paths` PASS; `git diff --stat 4583ade -- src/OcuRush content` empty; no `ocr-*` container left.

## Spec Change Log

## Review Triage Log

### 2026-12-14 — Review pass
- verdicts: 32 findings — high 0, medium 5, low 27, false 0, maybe-false 0
- findings:
  - `[medium]` `[patch]` Blind: the hosted-runner comparison cites 0.511 to 0.706 s, found nowhere in the section — the cited range was replaced by 0.521 to 0.704 s, the slowest advances' `call` of the three 0.5-CPU runs, named as such in the doc.
  - `[low]` `[patch]` Blind: the Result bullet does not state the answer to DW-271 — a sentence was added after the `No cut:` lead (shares 49 and 48 percent, both sides 2.1 to 2.2 times, the demo host's growth not reproduced and not measured).
  - `[medium]` `[defer]` Blind: the reset over its 2 s limit at 0.5 CPU is not ledgered — recorded in the spec `deferred:` list for the lead's harvest.
  - `[low]` `[patch]` Blind: a garbled sentence about the phase-2 probe, and the discard is a code reading — reworded, and labeled (inference).
  - `[low]` `[reject]` Blind: D7 says the first run's means are in the overhead table — the fix edits the spec, and the doc's own tables are correct.
  - `[low]` `[reject]` Blind: Auto Run Result still says ready-for-dev — rewritten at finalize.
  - `[low]` `[reject]` Blind: mutation coverage partial — each AC has its pinning mutations; two more were added for the changed checks.
  - `[low]` `[patch]` Blind: step table shape and tolerance — mean and max cells must now be seconds with four decimals; the 0.0006 s tolerance stays (the table is measured once and sums within 0.0001 s today).
  - `[low]` `[reject]` Blind: machine detail and load average in public text — the spec asks for the host as Story 9.0 prints it; they are measurements.
  - `[low]` `[reject]` Blind: the probe's scope count and micro-benchmark are not reproducible — D2 and D4 keep probes out of the tree, and the doc says the cost is computed.
  - `[low]` `[patch]` Edge: `cap_readings` matches the bare digits anywhere — now requires the Method's "read as" wording for both readings.
  - `[low]` `[patch]` Edge: `slow_public` pipes under pipefail with `grep -q` — the section is captured into a variable first.
  - `[low]` `[patch]` Edge: `adds_up` accepts non-numeric cells and has a flat tolerance — the numeric-cell check is added in `step_table`, the tolerance stays (see above).
  - `[low]` `[reject]` Edge: only one break case — the other checks' reds are recorded as mutation lines; one break case is what the spec asks.
  - `[medium]` `[patch]` Edge: 0.511 to 0.706 s unsourced — the same root cause as the first finding.
  - `[low]` `[patch]` Edge: the unprobed and probed queue are not side by side — the doc now gives the queue of the unprobed gate runs and of probed run 2 for both caps.
  - `[low]` `[reject]` Edge: D7 claim — same as the Blind D7 finding.
  - `[low]` `[reject]` Edge: Auto Run Result status — same as above.
  - `[low]` `[patch]` Verification gap: the 0.0006 s tolerance lets small rows vanish or be relabeled — non-numeric and blank cells are now red; a deleted or relabeled row of 0.0001 s is accepted as rounding-sized.
  - `[low]` `[patch]` Verification gap: the cap-reading check is satisfied by the Reading bullet — same fix as the Edge finding, with a `mutation:` line.
  - `[low]` `[reject]` Verification gap: the break case cannot tell missing share lines from a missing section — the real-doc mutation line covers the intended failure.
  - `[low]` `[reject]` Verification gap: Reading and Result numbers are unpinned prose — a measured document; the arithmetic was checked by hand and by the sum check.
  - `[low]` `[reject]` Verification gap, other: several new checks have no `mutation:` line — one demonstrated mutation per AC is the rule; the reviewer showed each can fail.
  - `[low]` `[reject]` Verification gap, other: spec bookkeeping (status, Run record) — rewritten at finalize.
  - `[low]` `[patch]` Verification gap, other: "at at 2 CPUs" in failure messages — the messages and the mutation line were corrected.
  - `[low]` `[reject]` Intent: the weather wait counts as OcuRush, so the headline share is classification-sensitive — D3 fixes the sides, and the doc labels the reading an inference.
  - `[medium]` `[patch]` Intent: the compared statistic (mean against the slowest three) and the cited range — the cited range was corrected (first finding).
  - `[low]` `[reject]` Intent: the demo host's growth is not reproduced — the intent bars measuring the demo host; the doc says so.
  - `[medium]` `[defer]` Intent: the 0.5-CPU reset failure is outside the test and the question — the same root cause as the deferred reset item.
  - `[low]` `[reject]` Intent: the probe's cost is computed — the doc says so.
  - `[low]` `[reject]` Intent: spec bookkeeping — rewritten at finalize.
  - `[low]` `[reject]` Intent: the cut analysis is narrow — D3 sets the criteria, and the doc applies them.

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
- D6. (implement) **The probe is stack-based, not hand-timed per class.** A scratch timer class holds a process-private stack; each class method of the seven `OcuRush.Product` classes opens a scope at its top (exclusive seconds), and `Advance`, `Weather.Call` and `Turn.Advance` carry step marks. `Reset` was not copied: the four `SyncCubes` calls are timed by the product class's scopes (`LastCubeEventId`, `LockRows`, and `BuildOwnCubes` per cube are `OcuRush` rows by D3's exceptions). The probe's `call` equals the report's `call` of the slowest advances within 0.001 s. Reversible; nothing committed.
- D7. (implement) **Second probed run at each cap.** The first probed run timed the three own cubes as one step; a second run timed each cube, so the candidate (the ledger cube's share) has its own seconds. The doc's table is the second run at each cap; the first run's means are in the doc's overhead table. The 2-CPU second run was made after the 0.5-CPU runs, with a recap back to 2 CPUs and `cpu.max` read as `200000 100000` first.
- D8. (implement) **0.5 CPU failed the gate on the reset in all three runs** (2.89 s unprobed; 2.964 and 2.523 s probed). Recorded in the doc, not rerun, not raised; Story 8.2b's M1 read 1.705 s at that cap on an earlier tree, and the cause is not known. The Contest Planner should decide whether it is a ledgered defect.
- D9. (implement) **Result: No cut.** The largest OcuRush step is the three own-cube builds in phase 2 (0.195 s at 0.5 CPU, 0.084 s at 2), whose result is used. The discarded result, `LastCubeEventId` plus `LockRows`, is 0.008 s at 0.5 CPU (under D3's 0.02 s floor). The ledger cube's build (0.080 s at 0.5 CPU, 0.029 s at 2) is a candidate for the Contest Planner, not cut (D3, last bullet).
- D10. (implement) **The test sums the table.** `tests/ci/platform-facts.test.sh` checks that each cap's mean column adds up to the call its share line states (within 0.0006 s), and that the `OcuRush` rows add up to the share, so the table cannot drift from the share lines.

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

**Mutations (Rule 19):**
- mutation: AC1, the `OcuRush's own share:` lines removed from the real doc -> `tests/ci/platform-facts.test.sh` red on three checks, naming them ("needs one ... line for each cap, and has 0", "no share line at 2 CPUs", "no share line at 0.5 CPU"); the break case (a scratch copy without the lines, `fails_with`) passes in the unmutated run.
- mutation: AC1, the `LockRows` row removed from the real doc's step table -> `platform-facts.test.sh` red: "the step table has no row for LockRows".
- mutation: AC1, one 0.5-CPU mean of the step table raised by 0.01 s (the event cube's 0.0593 to 0.0693) -> `platform-facts.test.sh` red: "the step means at 0.5 CPU add up to 0.6159 s, not to the call of 0.606 s".
- mutation: AC1, the Method's reading of `cpu.max` as `50000 100000` reworded in the real doc (the Reading bullet still holds the digits) -> `platform-facts.test.sh` red: "the section does not say that cpu.max was read as 50000 100000 for 0.5 CPU".
- mutation: AC1, the `Repair` 2-CPU mean replaced by `n/a` in the real doc -> `platform-facts.test.sh` red (one check; the mean and max cells must be seconds with four decimals).
- mutation: AC2, one newline added at the end of `src/OcuRush/Engine/Clock.cls` -> `bash ci/gate.sh content` red on both seasons ("the report's engine hash ... is not the source's"); the file was restored from a copy (same SHA-1 as before) and `git diff --stat` was unchanged.
- mutation: AC1 (QA), the product's calls at 2 CPUs in the real doc's share line raised from 0.141 s to 0.191 s -> `tests/ci/platform-facts.test.sh` red on the product-share check ("the product rows at 2 CPUs add up to 0.1410 s, not to the 0.191 s the share line states") and on the Reading's ratios; restored from a copy, same SHA-1, `git status --short` unchanged.
- mutation: AC1 (QA), the `(inference: ...)` label removed from the Candidates bullet in the real doc -> red: "the 'Candidates, not cut.**' bullet has no (inference) label"; restored, identical.
- mutation: AC1 (QA), the Result's discarded-work cost changed from 0.008 s to 0.018 s in the real doc -> red: "the Result says the discarded work costs 0.018 s at 0.5 CPU, and its rows add up to 0.0083 s"; restored, identical.
- mutation: AC1 (QA), the queue of the slowest unprobed 2-CPU advance changed from 1.606 s to 1.506 s in the real doc -> red: "advance 2.107 s less call 0.355 s less queue 1.506 s is not the take-up 0.146 s"; restored, identical.
- mutation: AC1 (QA), ten more figures changed in scratch copies of the doc (a product total, a row mean over its maximum, a probed mean, a percentage, a growth ratio, the (inference) labels removed, the Result's cube seconds, the cube-synchronization figure, the slowest advance, the host line removed) -> each is a break case in the suite (`fails_with` the named message), all green in the unmutated run.
- mutation: AC2 (QA), one newline added at the end of `src/OcuRush/Engine/Clock.cls` -> `bash ci/gate.sh content` red ("the report's engine hash ... is not the source's", both seasons); restored from a copy, same SHA-1, `git diff --stat -- src content` empty; `bash ci/gate.sh content` PASS again.
- AC3: not applicable, no cut landed.
- mutation: AC1 (review), the `LockRows` row removed from the real doc after the pipefail patch to `step_table` -> red: "the step table has no row for LockRows"; restored from a copy, same SHA-1, `git status --short` and `git diff --stat` unchanged (as for every line below).
- mutation: AC1 (review), "Whether the ledger cube is read before the next click was not checked." added to the Result -> red: "a sentence of the 'Result.**' bullet says something is unmeasured and carries no (inference) label".
- mutation: AC1 (review), `World.Plan`'s OcuRush row raised to 0.2123 s at 0.5 CPU -> red: "a row is larger at 0.5 CPU: `World.Plan`, OcuRush's part"; the same raise on the product's REST row leaves that check green (red only on the sums).
- mutation: AC1 (review), "It ran at 10.0.0.1." appended to the Result -> red: "the section holds an IPv4 address".
- mutation: AC1 (review), `OcuRush.BI.ScoreKpi` renamed `OcuRush.BI.ScoreKpiX` in the candidates -> red: "no source file for OcuRush.BI.ScoreKpiX".

**QA additions (QA):** `tests/ci/platform-facts.test.sh` gained 22 checks (40 in all, was 18): the share lines' product and unattributed seconds against the table (both caps), no row mean over its maximum, the six comparison-table rows, the probed mean of the table's run against the share line's call (both caps), the Reading's growth ratios and the Result's percentages against the share lines, the (inference) labels, the host line, the No-cut Result's seconds and the largest-step claim against the table, the REST and cube-synchronization and world-write seconds against the product rows, and the take-up arithmetic; and ten break cases on scratch copies. The file was already listed above; no new file. `mutations_demonstrated=5` (AC1 four on the real doc, AC2 one), plus the ten in-suite break cases for AC1.

**Run record:** `bash tests/ci/platform-facts.test.sh` 18 passed, twice; `bash ci/gate.sh content`, `shell` (53 passed) and `paths`: PASS, with no `ocr-*` stack up; `git diff --stat 4583ade -- src/OcuRush content` empty. The measurement stack `ocr-11-1b-m1` was removed with `bash ci/stack.sh down ocr-11-1b-m1`.


## Auto Run Result

Status: done
Blocking condition: none

**Summary.** A measurement story with no cut. Probed Rush Week play-throughs on a throwaway `local` stack at 2 CPUs and 0.5 CPU give the advance's call step by step: mean call 0.278 s and 0.606 s; OcuRush's own rows 0.137 s and 0.290 s (49 and 48 percent), the product's rows 0.141 s and 0.315 s. The largest OcuRush step is the three own-cube builds of phase 2 (0.195 s at 0.5 CPU), whose result is used. The discarded `LastCubeEventId` and `LockRows` cost 0.008 s, under D3's floor, so nothing under `src/OcuRush` or `content/` changed.

**Files changed.**
- `docs/handoff/platform-facts.md`: the new section "The advance's call on a slower CPU (measured, Story 11.1b)".
- `tests/ci/platform-facts.test.sh`: 11 new checks and one break case (18 in all).
- This spec.

**Review.** 32 findings from four layers: patch rows 13 (the unsourced hosted-runner range, the Result's answer, a garbled sentence, the cap-reading scope, the SIGPIPE-prone pipe, numeric table cells, the queue values, the message typo), deferred 1 item (the reset over its limit at 0.5 CPU, two findings), rejected 17 with the reasons in the triage log. Follow-up review recommended: false (one patched medium entry, a doc range; no high).

**Verification.** `bash tests/ci/platform-facts.test.sh` 18 passed (run twice after the last patch); `bash ci/gate.sh content`, `shell` and `paths` pass with no `ocr-*` stack up; `git diff --stat 4583ade -- src/OcuRush content` is empty; the measurement stack `ocr-11-1b-m1` was removed. No unit classes were run (no cut).

**Residual risks.** The reset's maximum was over its 2 s limit at 0.5 CPU in all three runs (deferred item). The demo host's call growth is not reproduced by a quota on this host (inference in the doc). The ledger cube's build (0.080 s at 0.5 CPU) is a candidate for the Contest Planner, not cut.
