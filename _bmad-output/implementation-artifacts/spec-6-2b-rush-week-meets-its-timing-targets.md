---
title: "Story 6.2b: Rush Week meets its timing targets (the choice path and the pools)"
type: 'feature'
created: '2026-12-11'
status: 'draft'
review_loop_iteration: 0
followup_review_recommended: false
context: []
warnings: ['oversized']
owned_ledger: ['DW-85', 'DW-124', 'DW-204', 'DW-205', 'DW-209']
deferred: []
---

<intent-contract>

## Intent

**Problem:** A choice holds its `OcuRush Scene` job 5 to 10 s and its `OcuRush Choice` job about 5.5 s, and both holds are measured waits: the product's completion handler sleeps about 5.0 s before it answers, and `WorkflowActionStatus`, called inside the scene process's `OnResponse`, sleeps until that answer comes (Design Notes, "Measured at plan"). Rush Week's `maxScenesPerDay` is 6 only to get 12 jobs per item (U-136 interim). With the committed code at 6 jobs, the Rush Week gate failed: `clickToApplied` reached 1.286 s. No gate run records where a slow click's time went (DW-205), and the cold first click has no warm step (U-50).

**Approach:** [AMENDED 2026-12-11, lead ruling at the spec gate, re-plan; was: the scene process applies the choice and ends, `OcuRush Choice` reports the action status, Rush Week's cap goes back to 3.] The report stays where AD-1 (f), AD-2 and AD-3 put it: moving `WorkflowActionStatus` from the scene process to `OcuRush Choice` (the plan's V1) amends three ADs that merged code relies on, which is a re-architecture the unattended run may not rule (doctrine U7). It goes to the owner as a recommendation in a veto item, together with the measured evidence (M1, M5, M6). This story therefore keeps the committed choice path and Rush Week's cap of 6 (12 jobs per item), and writes the measured reason to keep 6 as the AD-15 proposal the owner asked for (U-136: "If 6.2 finds a reason to keep cap 6, that reason is written into the AD and comes to me too"; the reason is M5). U-50's first bullet is met by the measurement (the holds are waiting, AC1 records it); its "shorten" half moves, unchanged, to Story 8.2, to be done only if the owner approves V1 (then the cap returns to 3 there, before 8.2 ships). What stays here: DW-85 (every choice `applied` within 0.5 s on the busiest day at 12 jobs, on a 2-CPU stack, with the slow clicks of the amd64 run, 0.603 s, explained and fixed within the committed design or attributed with numbers), U-50's warm step for a game's first click, DW-205's probe on every gate run, and DW-204/U-136 closed by the keep-6 proposal text. The advance and reset work moves to the sibling `6-2c` (Design Notes, "Split"). The spec does not amend the spine; the lead writes the AD-15 text at the story commit.

## Boundaries & Constraints

**Always:**
- Every AD-17 number stays: 2 s advance target and 4 s limit; 0.5 s click target and 1 s limit; 1 s reset target and 2 s limit; 30 s activation; 180 s install. AD-3's 0.5 s confirmation poll and 20 s limit stay, as do the 15 s pending expiry and AD-15's pool formula `max(3, 2 × maxScenesPerDay)`.
- `WorkflowActionStatus` is called only through `OcuRush.Product.Analysis.ReportAction`, letter (f). It is called only when the issue's last list read said `workflow action triggered`. The measured product blocks 25 s on an issue in any other status. It is called at most once per completion by `OcuRush Choice`, and the advance's repair still calls it as before.
- The week's shape, the scenes, `design`, `rules` (except `maxScenesPerDay`) and the weather are unchanged (U-135). `PlayThrough.ThreeKindFault` stays.
- Each number in this spec is labeled as measured (with its stack) or as (inference).
- Writing work runs only on throwaway `ocr-6-2b-*` stacks this run starts and removes, at most two at once. The dev slot `c50-rush-a` (`ocurush-slot-a`, `SC`) is read-only.

**Never:**
- Raise a limit, widen a pool beyond AD-15's formula, or set a season's cap for pool size. Rerun a red gate to green: a red or a target miss is evidence, recorded with its probe.
- Edit the spine, `epics.md`, `.claude/`, `_bmad/` or `deferred-work.md`. The AD text goes to the lead as proposals (Design Notes, "Veto items").
- Read `Ens.*` queues or headers from committed engine code for the probe, because AD-1 lists no letter for it. The probe reads only OcuRush's store.
- Change the advance, the product's analysis queue or its 1 s poll, the reset's settle wait or the play-through's reset timing (that work is `6-2c`'s), or any scene's text.
- Touch `irislib/` or `irissys/` beyond reading, or paste their source.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Choice applied, completion returns (Integration) | click; `OnResponse` applies; the completion answers 200 at about 5.0 s | the scene process ends right after `Apply` (no job held). `OcuRush Choice`'s first confirmation read gives `workflow action triggered`, so it reports OK once, notes `closed` in the issue cache, reads again at once and records `confirmed`. The Choice job is held about 5.0 s. | none |
| Decision applied after the completion returned | the scene job is late; the decision reads `pending` at the first rounds | no report while it is `pending`; the report goes in the first round that reads it `applied` with the issue `triggered` | at 20 s with no final status: `actionError` (AD-3, as today) |
| Apply refused or failed | the decision ends `pending`/`failed` | no report; the issue stays `triggered`; `actionError` at 20 s; the advance's repair as today | as today |
| Issue not `triggered` | the read gives `workflow`, `closed` or other | no report in that round; `closed` gives `confirmed`, `workflow action error` gives `actionError` (`ProductStatusOf`) | a report error leaves the round non-final; no second report for that decision |
| Re-choice (`Reanalyze`) | 400 "not in workflow status", then a second completion | the same confirmation loop reports after the second completion | as today |
| Reset during the confirmation | `Refuses` holds | stops, writes nothing, no report (AD-5) | refusal row, as today |
| Warm at new game (Integration) | `Turn.NewGame` / `Reset.Reset` / end of `ActivateSeason` | `Choice.Warm` runs its reads. It writes nothing but the call-log row of its one product list read. The fingerprint and options stay the starting ones. | an error in the warm is ignored and logged once (engine log `warm-error`); the reset still succeeds |
| Probe on a gate run (Integration) | any `ci/content-gate.sh` run | each click sample keeps `sent` and `completing`: seconds after the click when the decision row first read `Sent` 1 and `Completing` 1. The report's `clickToApplied.slowest` entries carry them as `probe`, and `clickToApplied.first` lists each game's first click. | a field never seen reads `""` |

</intent-contract>

## Code Map

- `src/OcuRush/Production/SceneProcess.cls` -- `OnResponse` :91. Drop the `ReportAction` and `IssueCache.Note` lines :97-101, so it ends after `Choice.Apply`. Rewrite the class doc (:1-8) and the method doc (:81-90), which state today's report. `OnRequest` is unchanged.
- `src/OcuRush/Production/ChoiceOperation.cls` -- `Confirm` :195 is the polling loop (`POLLSECONDS` 0.5, `CONFIRMSECONDS` 20). `ReadIssue` :180 notes each status. `ProductStatusOf` :70. `Complete` :87 runs `Confirm` after each completion, including the `Reanalyze` path. The class doc :1-18 says the operation "waits for the product's confirmation".
- `src/OcuRush/Engine/Advance.cls` -- `RepairOf` :568 (`report` for `triggered`, `mark` for `closed`) and `RepairOne` :532 are the sibling report rule, reused by name.
- `src/OcuRush/Product/Analysis.cls` -- `ReportAction` :43, letter (f). Its doc :35-42 names "called by the scene process": update the callers to `OcuRush Choice` and the repair.
- `src/OcuRush/Store/IssueCache.cls` -- `#TRIGGERED`, `#CLOSED`, `Note`. `src/OcuRush/Store/Decision.cls` -- `StatusOf(scene, run, chosenAt)`, `Sent`, `Completing`, `MarkProduct`.
- `src/OcuRush/Engine/Choice.cls` -- `Look` :148 (the read `Accept` makes), `Seen` :341. The new `Warm` goes here.
- `src/OcuRush/Engine/Reset.cls` -- `Execute` :115 (the warm goes after `Finish`); the class doc's step list :1-45.
- `src/OcuRush/Install/Installer.cls` -- `ActivateSeason` :406 (warm at its end; the doc's step list gains the item). `StepWarm` :316 is unchanged.
- `src/OcuRush/Engine/PlayThrough.cls` -- `PlayScene` :583 (the click wait loop, `CHOICEPOLL` 0.02), `Steps` :181, `Slowest` :195, `Timing` :875, `Gather` :715, and the report shape in the class doc :1-48. Click samples carry `{seconds, game, day, scene, option}` today.
- `src/OcuRush/Install/ProductionItems.cls` -- formula unchanged. Rewrite the reason in the class doc :1-12 to the measured one.
- `content/rush-week/season.json` :58 -- `rules.maxScenesPerDay` 6 becomes 3.
- `docs/season-dataset.md` :47-48 -- the scene-limit bullet and its U-136 interim note. `tests/ci/season-dataset.test.sh` -- `scene_limit_agrees` :117 (reads the JSON), `scene_limit_interim` :126-144 and its scratch cases :158-189.
- `docs/content-guide.md` :163 -- the `maxScenesPerDay` row (formula sentence true as is).
- `docs/handoff/platform-facts.md` -- "The choice path" :125-165 and the pool fact :211. Add this story's measured facts.
- Tests: `src/OcuRush/Test/SceneResponse.cls` (`TestASceneProcessThatClosesTheIssueNotesItSoTheAdvanceOnlyMarksIt` :160 and `TestASceneProcessWhoseReportFailsReturnsTheError` :185 pin today's report). `ChoiceConfirmed.cls` (4 tests; :10 and :126 describe who reports). `ChoiceApplied.cls` (`TestAChoiceIsCarriedOutAndShownAppliedWithinTwoSeconds` :81 is the positive control). `ChoiceRepaired.cls` (unchanged behavior). `RushWeek.cls` `TestTheProductionHasAJobForEveryChoiceOfTheWeek` :195 (pins pools of 10 or more, so it breaks at cap 3). `Production.cls` `SceneJobsWanted` :275 (the formula; stays). `PlayThroughRule.cls` `TestEachTimedStepIsRecordedWithItsGameDayAndScene` :210 and `TestTheSlowestStepsComeFirstAtMostN` :226. `BusiestDay.cls` (limits only). `ProductMemberMap.cls` :40 (the Analysis member list; unchanged).
- Read-only evidence: `irislib/SC/Core/Util/IssueUtil.cls` and `irislib/SC/Core/BP/Service/QueueIssueAnalysis.cls` are deployed stubs with no method bodies. Their behavior here is measured, never read from source. `irislib/Ens/BusinessProcess.cls` `SetTimer` and `irislib/Ens/Util/Time.cls` `TimeoutToSeconds` (a number is seconds) were read for the rejected timer design.

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Production/SceneProcess.cls` -- `OnResponse` has `Choice.Apply` carry the choice out and returns its status. It no longer reports and no longer notes the cache. Rewrite the docs: the process ends after `Apply`, and `OcuRush Choice` reports (AD-3). -- U-50, DW-85.
- `src/OcuRush/Production/ChoiceOperation.cls` -- In `Confirm`, each round after `ReadIssue`: if no report was made for this request yet, the status is one `Advance.RepairOf` answers `report` for (`#TRIGGERED`, any case; reuse that public method, do not copy its rule), and `Decision.StatusOf(scene, run, chosenAt)` is `applied`, then call `Analysis.ReportAction(issue, $$$OK)` once. On OK, `IssueCache.Note` `closed`, then read again at once with no `Hang`. On error, do not report again; the round stays non-final. Everything else is unchanged: the refusals, `replaced`, 0.5 s, 20 s, `ProductStatusOf`. Update the class and method docs. -- U-50, DW-85, AD-3.
- `src/OcuRush/Product/Analysis.cls` -- `ReportAction` doc: its callers are `OcuRush Choice`'s confirmation and the advance's repair, both only at `workflow action triggered`. No code change. -- AD-1 (f).
- `src/OcuRush/Engine/Choice.cls` -- new `ClassMethod Warm() As %Status`. With no lock and no transaction, it runs the choice path's reads once on a scene id no row holds: `Look`, `Seen`, `Decision.StatusOf` and `Decision.Unsent`, and one `Dataset.ListRecords("issues", ..., {"uid": <that id>})` with the current run in the context. It returns OK. Any error is written once to the engine log as `warm-error` and OK is returned. -- U-50.
- `src/OcuRush/Engine/Reset.cls` -- in `Execute`, after `Finish` succeeded, call `Choice.Warm()`. Its status never fails the reset. Add the step to the class doc. -- U-50.
- `src/OcuRush/Install/Installer.cls` -- `ActivateSeason` calls `Choice.Warm()` after its last step, before the `Season:` line. Add the doc item. -- U-50.
- `src/OcuRush/Engine/PlayThrough.cls` -- `PlayScene`'s wait loop reads, per poll, `Sent` and `Completing` of the decision row (`OcuRush_Store.Decision` by `SceneId`, `Run`). It keeps the first seconds at which each read 1, and keeps them with the click sample. The click entries of `timings.clickToApplied.slowest` gain `probe: {sent, completing}`. `timings.clickToApplied` gains `first`: each game's first click seconds, in game order. The first click stays one of the samples. Update the class doc's report shape. -- DW-205, U-50.
- `src/OcuRush/Test/PlayThroughRule.cls` -- `TestTheClickProbeAndEachGamesFirstClickAreReported` (pure, built from hand-made records as the neighbors do). Update the two tests that read click entries. -- DW-205.
- `src/OcuRush/Test/SceneResponse.cls` -- replace the two report tests with `TestTheSceneProcessEndsAfterApplyAndReportsNothing`. With the decision marked sent (nothing sends it), the test completes the task itself. Then: the scene process is gone within `ENDWAIT`, the decision is `applied`, the issue reads `workflow action triggered` (not `closed`), and the cache row is not `closed`. Keep the three refusal tests. -- U-50.
- `src/OcuRush/Test/ChoiceConfirmed.cls` -- `TestTheOperationReportsOnceTheCompletionHasReturned`: a real click ends `confirmed`, the issue `closed`, and the cache `closed`. `TestNoReportUnlessTriggeredAndApplied`: the state is staged so the decision stays `pending` (or the issue is in `workflow action error`), and the test asserts no close and the expected final status. Bring the class doc up to date. -- U-50, AD-3.
- `src/OcuRush/Test/ChoiceApplied.cls` -- `TestTheChoicePathIsWarmedWithNoChange`: `Choice.Warm()` returns OK. Store rows other than one call-log row, the fingerprint and the option count are unchanged. `Reset.NewGame` reaches it (engine log: no `warm-error`). -- U-50.
- `content/rush-week/season.json` -- `"maxScenesPerDay": 3`. -- U-136, DW-204.
- `src/OcuRush/Test/RushWeek.cls` -- replace `TestTheProductionHasAJobForEveryChoiceOfTheWeek` with `TestTheSceneLimitIsTheWeeksDesign`. `rules.maxScenesPerDay` equals the number of event kinds the season's scenes use (3), and each of `OcuRush Scene` and `OcuRush Choice` has `max(3, 2 × cap)` jobs (`SeasonReload.PoolOf`). -- U-136.
- `docs/season-dataset.md` + `tests/ci/season-dataset.test.sh` -- the bullet becomes: `maxScenesPerDay` is 3, because a day raises at most one scene of each of the three kinds and no day of the recorded week raises more than two; the installer gives the scene and choice items twice the limit in jobs (6 each). The interim sentences go. In the shell test, replace `scene_limit_interim` and its two scratch cases with `scene_limit_design` (the page says the limit is one scene per kind) and one scratch case that drops it. `scene_limit_agrees` stays. -- U-136.
- `src/OcuRush/Install/ProductionItems.cls` -- class doc: the reason becomes V2's text (Design Notes). The code is unchanged. -- DW-204.
- `docs/handoff/platform-facts.md` -- add "The choice path's holds (Story 6.2b)" with the measured facts M1 to M7 and the implement stage's numbers, citing classes by name only. -- U-50.
- Reports -- regenerate `content/rush-week/playthrough.json` and `content/fixture-3day/playthrough.json` on a fresh test-profile stack from the final tree (the engine hash changes; Rush Week's folder hash changes). `bash ci/gate.sh content` gives `PASS content`. -- AC6.
- `## Verification` results -- fill in the measured numbers of AC1 to AC5 and V1/V2's final text, with a `mutation:` line per AC.

**Acceptance Criteria:**
- AC1 (U-50, the hold measured and shortened): Given a fresh 2-CPU stack, when one choice is made while every `SC` process's state is sampled every 50 ms, then the results record the following, each labeled measured. The product's completion handler is in `HANG` about 5.0 s. `OcuRush Choice` waits on its HTTP answer, and its job is held at most 5.2 s. No `OcuRush Scene` job is in `WorkflowActionStatus` at any sample. The scene job ends within 0.5 s of the task's completion.
- AC2 (DW-85, Integration): Given Rush Week at cap 3 (6 jobs per item) on one fresh 2-CPU stack, when `ci/content-gate.sh` plays it 8 times in a row, then every run passes and each run's `clickToApplied.max` is at most 0.5 s. Over the 8 runs, every `OcuRush Choice` request is held at most 6 s (Ens headers read in an `iris session` on the throwaway stack). Every slowest click carries its probe.
- AC3 (U-50, the first click): Given a fresh stack whose iris container this run has just restarted (`docker restart`), at 2 CPUs and again at 0.75 CPU, when the content gate plays, then `clickToApplied.first[0]` is at most 0.5 s and is also one of the samples. `Choice.Warm` measures at most 0.05 s once warm, and on the 2-CPU stack `reset.max` is at most 0.5 s (plan, M6, without the warm: at most 0.404 s).
- AC4 (DW-204, U-136): Given the final tree, when Rush Week is installed, then its cap is 3 and both items have 6 jobs. `docs/season-dataset.md` states the limit as the week's design. The results hold V1 and V2's text with the measured numbers of AC1 to AC3. The spine is untouched (`git diff --stat` shows no spine path).
- AC5 (DW-205): Given any gate run, when it ends, then each `clickToApplied.slowest` entry carries `probe.sent` and `probe.completing`, and `first` lists one first click per game. Every click over 0.5 s in AC2 and AC3 is attributed in the results to the entry service (click to sent), the Choice queue (sent to completing) or the completion and scene path (completing to applied). One that cannot be attributed stops the pass `blocked` with its numbers.
- AC6: Given the final tree, when the unit batches, both content gates, the install test and the shell suites run on fresh stacks, then all pass. Both reports are regenerated and `ci/gate.sh content` passes. No AD-17 number, limit or poll changed.

## Spec Change Log

- 2026-12-11, lead at the spec gate: V1 (the report moves to `OcuRush Choice`; AD-1 (f), AD-2, AD-3) is a re-architecture (U7: it reverses what AD-1 (f) and AD-2 require, and done stories cite them), so it is not ruled here: it goes to the owner as a recommendation (inbox veto item). Re-plan on the committed choice path with cap 6 and the M5 keep-6 reason for AD-15 (owner-directed by U-136). U-50's "shorten" moves to Story 8.2, conditional on V1. The split to `6-2c` stands (decide). Status reset to `draft`.

## Review Triage Log

## Design Notes

**Measured at plan** (throwaway `ocr-6-2p-m1`, 2 CPUs, image of HEAD `2293f00`, removed; the plan wrote no repo file but this spec; process states from `%SYS.ProcessQuery` every 50 ms; prototype classes were loaded only into that stack):
- M1, one fixture choice. The product's REST process for `completeissueworkflow` sat in `HANG` at a line of `SC.Core.API.KPI.IssueApiImpl` from 0.13 to 5.19 s after the click. `OcuRush Choice` sat in `READ` (`%Net.HttpRequest`) from 0.13 to 5.14 s, then in `Confirm`'s 0.5 s `Hang` until 5.65 s. `OcuRush Scene` ran `Apply` at 0.13 s, then sat in `HANG` at a line of `SC.Core.Util.IssueUtil` (`WorkflowActionStatus`) from 0.19 to 5.14 s. Click to applied 0.179 s; confirmed 5.659 s. **Both holds are waiting, not work.**
- M2, Rush Week, machine pace with 12 jobs. Days 1 to 3 cycled in about 1.9 to 2.0 s. Up to 6 completions were in flight together, with 6 scene jobs in `WorkflowActionStatus`. Supplier clicks took 0.22 to 0.235 s and expiry clicks 0.08 to 0.12 s.
- M3, the first click after `docker restart`: 0.188 s at 2 CPUs. At 0.75 CPU it was 0.310 s, against 0.225 s for the next game's first click.
- M4, amd64 run 48773544856 (its log). The slowest clicks were 0.603 s (game 3, day 3, `supplier-wednesday`), 0.582 s and 0.578 s, and none was a game's first click. The slowest resets were 1.073, 1.052 and 1.022 s. The warm-up game took 49.8 s.
- M5, the committed code with both pools forced to 6, one Rush Week gate: **FAIL**, `clickToApplied` 1.286 s (game 1, day 5) and 1.017 s. `OcuRush Choice` holds (n 50): p50 5.524 s, p95 6.377 s, max 10.2 s. Scene `OnResponse` held about 5.03 s each.
- M6, prototype A (this spec's design, without the in-loop guard; the report sat after a 5 s wait for `applied`), with 6 jobs. In a 5-day probe, no scene job was in `WorkflowActionStatus`, clicks took at most 0.269 s, and at most 6 completions were in flight. Of 5 gates, 4 passed: `clickToApplied.max` 0.317, 0.299, 0.306 and 0.304 s; `advanceToReady.max` 2.05 to 2.46 s; `reset.max` at most 0.404 s. One failed: in gate 2, six `OcuRush Choice` requests in a row held their job 30.0 s, after two such holds in gate 1. That is 8 of the first 107 completions, and a later decision expired waiting for a job. In the next 150 completions there were none. Instrumented, the completion took 5.005 to 5.017 s, the issue read just before the report was `workflow action triggered` in 50 of 50, the report took 0 to 3 ms, and the holds were p50 5.028 s, max 5.041 s. The 30 s cause was not established. Two mechanisms fit its 5 + 25 s shape (inference): a report on a non-`triggered` issue, which blocks 25 s (platform facts), or a `pending` read of 5 s followed by `Confirm`'s 20 s. The in-loop guard of this spec removes both. AC2's 8 runs and the header check are the test.
- M7, prototype B (the scene process waits on an `Ens.Alarm` timer of 0.5 s and reports itself): the timer fired in steps of about 1 to 1.5 s, the report came 5.0 to 7.9 s after `Apply`, and one click waited 2.097 s for a Choice job. **Rejected.**
- Observed, not on the click path: one background process waited about 5.9 s on a lock during in-flight completions (inference: the product's per-issue lock, held through the 5 s sleep). Queue Issue Analysis started one analysis per 1.0 s (headers). Both are for `6-2c`.

**Why this design.** The 5.0 s sleep is inside the product's documented completion. Waiting for its answer is what tells a 200 from the 400 that AD-3's re-choice relies on, so the `OcuRush Choice` hold stays about 5.0 s. Every wait OcuRush owns goes: the scene job's 5 to 10 s, `Confirm`'s 0.5 s tail, and the 10.1 s race. A wider pool would only hide them (U-50). Rejected: a short HTTP timeout on the completion, which loses the 200/400 answer and AD-3's contract; prototype B, measured slower; and a deferred-response handoff to the scene process, which is spine-literal but adds a message type and a token race and keeps the hold at about 5.5 s (inference).

**Veto items for the lead** (amending an AD is a veto-window item; the lead carries them before the implement stage, and the spec does not touch the spine):
- V1, the report moves (AD-1 (f), AD-2, AD-3). (f): "...`WorkflowActionStatus`, the documented workflow pattern, called by `OcuRush Choice` once the product's completion has returned and the issue reads `workflow action triggered`, and by the advance's repair of an earlier `actionError` (AD-3)". AD-2's last sentence: "After the decision it applies the choice and ends; it never opens the issue object and never waits on the product." AD-3, after "every 0.5 s": "; when it reads `workflow action triggered` and the decision is `applied`, it reports the action status OK once and reads again". Evidence: M1, M5, M6.
- V2, AD-15's pool reason (the formula is kept): "...with pool `2 × maxScenesPerDay`, at least 3 (a choice holds its `OcuRush Choice` job for the product's completion, which sleeps about 5.0 s before it answers; the scene process holds a job only to compose or apply; a machine plays a day in about 2 s, so up to about two days of choices are in flight, at most 6 measured; Story 6.2b; U-50, U-136)". The 6 is the plan's measurement (M2, M6), and AC2's results replace it if they count more. If V1 is vetoed, the reason to keep 6 is M5, and it goes into AD-15 in place of V2: "Rush Week's `maxScenesPerDay` is 6 because the scene process waits 5 to 10 s on the product's completion for every choice, so a machine-paced week needs 12 jobs per item (measured: 6 jobs failed the gate at 1.286 s, Story 6.2b)". In that case the lead re-plans this story before any implement stage.

**Split (decided in-stage, per the brief's size rule; veto window: ACs move to a sibling).** The choice path, its pools, its probe and the first click fill one pass, as measurement-heavy as 6.2's. Sibling **`6-2c-the-advance-and-the-reset-meet-their-timing-targets`** (the lead inserts it after 6.2b) takes these bullets unchanged:
- DW-124: the 2 s advance on the busiest day, including the live three-kind day (U-135's 4.118 s amd64 case; 6.2 lets `humidity-thursday` match days 1 to 4). A fix to the product's 1 s poll or its queuing goes to the Planner as a veto item first. Plan input: M2 and M6's advance numbers, and the 1.0 s analysis spacing and the 5.9 s lock wait observed above.
- DW-209: the warm-up game's 10 s miss on the issue-raise path.
- Epic 5 retro R1: the play-through's reset timing leaves out the settle wait, with a pinning test.
- 6.2b keeps DW-85, both U-50 bullets, DW-204, U-136 and DW-205. No AC is dropped.

**Ledger (Rule 17).** Addressed: DW-85 (AC2, Matrix row 1), DW-204 (AC4, V2), DW-205 (AC5, Matrix row "Probe"). Declined DW-124: moved unchanged to `6-2c` (Split), the advance side. Declined DW-209: moved to `6-2c` (Split), on the same issue-raise path as DW-124.

**Decided in-stage.**
- The report moves to `OcuRush Choice` (V1). It is consistent with AD-2's and AD-3's Rules. AD-1 (f)'s caller list and AD-2's sentence get the wording of V1.
- AD-15's formula is kept, so 3 gives 6 jobs. Its reason is restated (V2). If AC2 fails on a Choice queue, the pass stops `blocked` with the probe: no formula change and no cap above 3.
- The probe reads only `OcuRush_Store.Decision`, because AD-1 has no letter for a read of `Ens` queues. Hold durations from Ens headers are a measurement, not code.
- The warm runs in-process after every reset or new game and at the end of `ActivateSeason`, read-only. Its one product list read writes one call-log row.
- Gate runs: 8 on one fresh 2-CPU stack, plus the two report gates. No rerun to green.
- Plan measurements used `ocr-6-2p-m1` (the brief's Rule 21 name); the implement stage uses `ocr-6-2b-*`.

**Governing ADs:** AD-1 (letter (f); the gateway only; V1), AD-2 (the scene process; V1), AD-3 (the confirmation: 0.5 s, 20 s, `actionError`, repair; V1), AD-5 (run refusals), AD-7 (the gate, reports and hashes), AD-12 (throwaway stacks; the slot read-only), AD-15 (pools; V2), AD-17 (numbers unchanged), AD-19 (`$ZHorolog` only for call timings). Conventions: Concurrency (no lock during product calls).

**Consumes / Consumed-by (Rule 1/2).** No new service. Extended, not copied: `ChoiceOperation.Confirm` (the report joins its loop), `Advance.RepairOf` (the status rule), `Analysis.ReportAction`, `PlayThrough.PlayScene`/`Slowest`/`Timing`, and `Choice.Look`/`Seen` (reused by `Warm`). Consumers tested against a real instance: `ci/content-gate.sh` and `PlayThrough` (AC2, AC5), the install's warm game (`ci/install-test.sh`), `Reset.NewGame` and `Turn.NewGame` (AC3), and the amd64 workflow (the lead's proof). Consumed by `6-2c`, which measures on this tree, Epic 7 and Epic 8.

## Verification

Run from the repository root. First check that `git rev-parse --show-toplevel` equals the working directory the lead passes.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`, and nothing that changes a remote or starts CI. Never read or write `_bmad-output/unattended`, and never run `_bmad/scripts/unattended-inbox.sh`. Never read or grep `deferred-work.md`. Do not edit `epics.md`, the spine, `.claude/` or `_bmad/`. Never paste InterSystems reference source, and never load anything from `irislib/` or `irissys/`. Never `rm` a computed path (Rule 22). Read each document once (Rule 13). Never `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once. Pass all of this, with the working directory, to every subagent.
- Every command runs in the foreground with `timeout: 600000`, one class, batch or gate per call, and never two test-runner calls in one message. A call the harness moves to the background is waited for in the same session. Never use `Monitor`.
- **Host guard:** before each `ci/stack.sh up`, time `docker ps`. If it takes over 10 s, start nothing.
- Writes go only to `ocr-6-2b-*` stacks this run starts and removes, at most two at once. The dev slot is read-only; call `iris_server_info` first if MCP is used.
- 🔒 Never print a credential, a seat token, an engine-log row's text or a product error text. Send output to `<scratch>/impl-6-2b/` and print only names, counts and seconds.

**Shared surfaces:**
- Rush Week's `maxScenesPerDay` and the pools: the `RushWeek` and `Production` tests, `season-dataset.test.sh`, and Rush Week's folder hash.
- The scene process's and the operation's report behavior: `SceneResponse`, `ChoiceConfirmed`, `ChoiceApplied`, `ChoiceRepaired` and `AdvanceRepairDouble`.
- The report's `timings.clickToApplied` shape: `PlayThroughRule`, `ci/playthrough-report.sh` (its output must stay byte-identical) and `tests/ci/content-gate.test.sh`.
- Both `playthrough.json` reports, through the engine hash.
- The unit total: 723 before, 726 planned (`ChoiceConfirmed` +2, `SceneResponse` −1, `ChoiceApplied` +1, `PlayThroughRule` +1, `RushWeek` ±0).

Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (loop) `OCR_UNIT_STACK=ocr-6-2b-u1 OCR_UNIT_CLASSES='PlayThroughRule' bash ci/unit-test.sh`, then `SceneResponse`, `ChoiceConfirmed`, `ChoiceApplied`, `ChoiceRepaired`, `RushWeek` and `Production`, one call each, on a fresh `ocr-6-2b-u1` -- expected: all passed. Remove `u1` when the loop ends.
- (once) AC1: a fresh `OCR_STACK_CPUS=2 bash ci/stack.sh up 6-2b m1`. Load a scratch probe routine (a `.mac` in the scratchpad, never in the repo) through `docker cp` and `$SYSTEM.OBJ.Load`. Make one choice while sampling `%SYS.ProcessQuery` every 50 ms, and record the states. Then reload Rush Week (`ci/content-reload.sh`) and run AC2 on the same stack:
- (once) AC2: `bash ci/content-gate.sh ocr-6-2b-m1 rush-week > <scratch>/impl-6-2b/k<i>.txt 2>&1; echo rc=$?`, 8 times, one per call, with `git checkout -- content/rush-week/playthrough.json` after each. Then, in an `iris session`, list the `OcuRush Choice` request headers' `TimeCreated` and `TimeProcessed` since the first run, and record the count, p50, p95 and max -- expected: 8 of 8 pass, each `clickToApplied.max` at most 0.5 s, every hold at most 6 s. Remove `m1`.
- (once) AC3: fresh `ocr-6-2b-c2` (2 CPUs) and then `ocr-6-2b-c0` (`OCR_STACK_CPUS=0.75`), one at a time. For each: `docker restart` its iris container, wait for healthy, run `docker update --cpus <n>` again, then run `bash ci/content-gate.sh <stack> fixture-3day`. Record `clickToApplied.first`, `reset.max` and the warm's seconds (time `Choice.Warm` twice in an `iris session`), and restore the report. Remove each -- expected: `first[0]` at most 0.5 s, warm at most 0.05 s.
- (once) The full unit gate on a fresh `ocr-6-2b-f1`: the batches, single classes and per-method runs of `spec-6-2-...`'s `## Verification` (which uses `spec-4-2-...`'s). -- expected: 726 declared, 726 passed. Remove `f1`.
- (once) Hermeticity on a fresh `ocr-6-2b-f2`, one class per call, forward and then reverse: `SceneResponse`, `ChoiceConfirmed`, `ChoiceApplied`, `ChoiceRepaired`, `RushWeek`, `PlayThroughRule` -- expected: all green. Remove `f2`.
- (once) Reports on a fresh test-profile `ocr-6-2b-cg`: `bash ci/content-gate.sh ocr-6-2b-cg fixture-3day`, then `ci/content-reload.sh ... rush-week`, then `bash ci/content-gate.sh ocr-6-2b-cg rush-week`. Remove `cg`, then run `bash ci/gate.sh content` -- expected: `PASS content`. Record the timing maxima, `first` and the probes.
- (once) `OCR_STORY_KEY=6-2b bash ci/install-test.sh > <scratch>/impl-6-2b/install.txt 2>&1; echo rc=$?` -- expected: pass; record the install step's seconds (DW-206 is 8.2's; note any change).
- (once, last, no `ocr-*` stack up) one call each: `bash tests/ci/season-dataset.test.sh`, `bash tests/ci/content-guide.test.sh`, `bash tests/ci/content-gate.test.sh`, `bash tests/ci/repo.test.sh`, `bash ci/gate.sh paths`, `bash ci/local-paths.sh` and `bash ci/gate.sh shell` -- expected: `PASS`.
- Mutation lines (Rule 19), each applied to a stack's copy or put back byte for byte (`git status --short` unchanged). Planned:
  - AC1: the `ReportAction` call put back in `SceneProcess.OnResponse` -> `SceneResponse.TestTheSceneProcessEndsAfterApplyAndReportsNothing` red.
  - Guard: the `triggered` test removed from `Confirm` -> `ChoiceConfirmed.TestNoReportUnlessTriggeredAndApplied` red. The report removed from `Confirm` -> `TestTheOperationReportsOnceTheCompletionHasReturned` red.
  - AC3: the `Warm` call removed from `Reset.Execute` -> `ChoiceApplied.TestTheChoicePathIsWarmedWithNoChange` red, because `NewGame` no longer reaches it.
  - AC4: cap 6 in the stack's installed copy -> `RushWeek.TestTheSceneLimitIsTheWeeksDesign` red. The design sentence deleted -> `season-dataset.test.sh` red.
  - AC5: `completing` dropped from the probe -> `PlayThroughRule.TestTheClickProbeAndEachGamesFirstClickAreReported` red.
  - AC6: HEAD's Rush Week report put back -> `ci/gate.sh content` `FAIL`.

**Manual checks:**
- Every doc comment states the contract, not the history (Rule 14). `SceneProcess`, `ChoiceOperation` and `Analysis.ReportAction` agree on who reports.

## Auto Run Result

Status: ready-for-dev
Blocking condition: none
