---
title: "Story 3.5: Epic 3 fix-forward: the content gate passes on two CPUs"
type: 'bugfix'
created: '2026-12-07'
status: 'done'
baseline_revision: '4c48f0620bee12cdc0d554b9ffd09653b520b731'
baseline_commit: '4c48f0620bee12cdc0d554b9ffd09653b520b731'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/docs/handoff/platform-facts.md'
warnings: [oversized]
deferred:
  - summary: >-
      The warm-up's recorded-weather guard (`Weather.Recorded(1)` in `StepWarm`) has no test that can fail: the unit tests store `recorded` already, and a mutation that removes it would reach the real forecast service.
    evidence: |-
      `WarmUp` compares `Weather.Mode()` before and after the step, which reads `recorded` either way in a `GameCase` test. Demonstrating a red needs a stored `live` mode, which would make the warm-up call the real service (forbidden in tests).
    location: >-
      src/OcuRush/Install/Installer.cls:StepWarm
    severity: medium (unverified)
  - summary: >-
      `Engine.Log.RemoveAfter` resets the log's id counter, and no assertion pins it (the next row's id equals the mark plus one).
    evidence: |-
      `WarmUp` compares `Log.LastId()` (MAX(ID)) before and after, which holds with or without the counter reset. Without it the first player's first log row would leave a gap and `Log.Rows()` would overcount.
    location: >-
      src/OcuRush/Engine/Log.cls:RemoveAfter
    severity: low
  - summary: >-
      `ci/stack.sh`'s removal of a stack whose `docker update --cpus` fails has no test.
    evidence: |-
      `tests/ci/stack.test.sh` covers the five refusals and the live capped up; the failed-update path is `|| return 1` with `STARTED` still set, the same clean-up as the other failed ups, and a test needs a second full stack (the suite already runs about 90 to 150 s).
    location: >-
      ci/stack.sh:cmd_up
    severity: low
  - summary: >-
      At 0.75 CPU one local content gate out of eight failed on one click (clickToApplied 2.485 s on 1 of 18 samples; advance 2.614 s and reset 0.747 s in the same run); the next fresh gates passed.
    evidence: |-
      After the review patches: fail (2.614 / 2.485 / 0.747), then pass 2.570 / 0.399 / 0.664, a pass whose maxima were not read, pass 2.577 / 0.386 / 0.807, pass 2.576 / 0.486 / 0.816. Three earlier runs (implement pass) passed. The plan stage saw one 0.75-CPU game in three about 1 s slower in all timings (the product's minute task, inference); this spike is larger. Cause not isolated.
    location: >-
      content gate, OCR_STACK_CPUS=0.75
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** On the 2-vCPU amd64 runner the content gate fails on timing alone, twice (run 47865473391 on `864d5c0`): clickToApplied max 1.351 and 1.516 s (limit 1 s), reset 1.768 and 2.333 s (limit 2 s), advanceToReady 2.658 and 3.288 s (limit 4 s, passing with a thin margin). The demo host has the same core count. The plan stage measured where the time goes (Design Notes, "Measured"):
- **Reset.** About 190 data API calls follow a full fixture game. Each one signs in, and the sign-in hashes the password (PBKDF2-SHA512, 10,000 iterations).
- **Click.** The highest click is the first click of a fresh container. Every SQL statement on the choice path, the engine's and the product's, is compiled on first use.
- **Advance.** About 2 s of the advance is the product's analysis queue: one analysis per 1 s poll. The rest is CPU.

**Approach:**
- The reset restores the registry's changed columns by SQL, through typed gateway methods, and sends only its deletes to the data API, in parallel (ruling R-1).
- The install plays one warm-up game, so the image carries the compiled statements of a first game (ruling R-2).
- `ci/stack.sh` can cap a stack's CPUs. A fresh stack capped at 0.75 CPU on this Mac is the measured stand-in for the runner: the local proof runs there and on a 2-CPU stack before the lead spends the two amd64 runs.

## Boundaries & Constraints

**Always:**
- NFR1's targets (2 s, 0.5 s, 1 s) and the gate's limits (`LIMITFACTOR` 2) stay as they are. The report records each maximum against both.
- AD-5: the reset's steps, their order and the starting fingerprint are unchanged.
  - Only the transport of step 3's restore changes.
  - A snapshot row that is not SQL-restorable (Design Notes R-1) is patched through the data API as today.
  - Every failure leaves the game `resetting`, with an error that names the table or the row.
- AD-1 is amended only as ruled (R-1). Every new gateway method names its letter and declares `Writes <table>: <columns>`. All columns it writes are already in `OcuRush.Engine.ResetRegistry`.
- AD-13 / U-47: no new grant. `OcuRushEngine`'s list stays exact, and `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` passes unchanged. The SQL restore uses only the existing `UPDATE (quantity)` on `SC_Data.ProductInventory` and `UPDATE (status, actualTimeOfArrival, updatedEta)` on `SC_Data.SupplyShipment`, with their `SELECT` columns.
- AD-7 / U-50: the content gate keeps sampling the first click of a fresh container. Nothing in `ci/` warms the engine before the play-through.
- AD-19: weather runs in recorded mode in the warm-up and in every test. Nothing in this story reaches `api.weather.gov`. A new clock read is a call timing on `Test.Clock`'s allowlist.
- Extend, don't copy (Design Notes). Unit tests assert timing only against the gate's limits.

**Never:**
- Changing any of these:
  - a product target or a gate limit;
  - AD-15's analysis queue: the `Queue Issue Analysis` interval, its queuing, or a pool size (Planner item P-1 only reports);
  - any production item or setting, any role or grant;
  - the reset registry or `Signature()`;
  - the state contract, or any ruled public text.
- Making the reset asynchronous, or measuring it differently. Warming in `ci/content-gate.sh` or the workflow.
- Lowering the service user's password hash work factor: measured, a user created with 1,024 iterations is refused (401) over REST.
- A request to `api.weather.gov` from a test, shell test, content gate or probe.
- Printing a credential, an engine-log row, a capture's text, a failed assertion's text or product error text.

## I/O & Edge-Case Matrix

`fixture-3day`, recorded weather. "Data API calls of the reset" are call-log rows counted through `OcuRush.Test.ResetDouble`, which stops after the restore.

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Reset after day 1 | 89 trucks landed, kit lots lowered by packing, day-1 lots inserted | The landed trucks are back to `Shipped` and the lots to their snapshot quantities, by SQL (no data API `PATCH`). Each `OCR-` row is deleted through the data API, in parallel workers. The fingerprint is the starting one | none |
| Reset after a full game | Played days 1 to 3, about 190 restore calls before this story | Data API calls of the reset = the registry's 5 lists + the game rows deleted (`OCR-` rows) + the issue list + the game's issues. No `PATCH` | none |
| Not SQL-restorable | A snapshot row with a key beyond the registry's columns, or a non-null `actualTimeOfArrival` or `updatedEta` | That row is patched through the data API as today | A refused patch stops the reset and names the table or the uid. The game stays `resetting` |
| SQL restore changes no row | The truck or lot is missing, or the lot no longer holds the listed quantity | The reset stops with the method's error naming the row | The game stays `resetting`. The next reset runs in full |
| A delete fails in a worker | The product refuses a game row's delete | The reset stops with an error naming the table and holding the first failure (as `PatchBack` does today) | The game stays `resetting` |
| Install, every profile | `Installer.Run` | After `StepActivateSeason`: `StepWarm` plays one game in recorded weather, then a new game whose fingerprint is the starting one, and prints the ruled `Warm:` line. Then `StepNewGame` (run 3 on a first install). Weather mode is what `StepWeather` set | A warm-up fault fails the install through `StepError("StepWarm", ...)` with the play-through's fault |
| Fresh container's first click | Image built with the warm-up, stack capped at 0.75 CPU | The first click's statements are already compiled. clickToApplied is within the 1 s limit (proxy goal at most 0.85 s) | none |
| `OCR_STACK_CPUS` | `0.75`, `2`, `1.5` | After the healthy up, `docker update --cpus` runs on the project's `iris` container. A line `cpus=<v> cpu.max=<quota> <period>` is printed | `0`, `-1`, `abc`, `1e3`, `.`: refused with exit 2 before any docker call. A failed update removes the stack (as a failed up does) |

</intent-contract>

## Code Map

Paths are under `src/OcuRush/` unless they start with `ci/`, `tests/`, `docs/` or `.github/`. Lines are at HEAD `945b6a82252ffd12e778ab2d9ed0aa1eaec8fd8b`.

- `Engine/Reset.cls`:
  - `RestoreTables` (l.160-170) and `RestoreTable` (l.175-217): per table, the listed rows are deleted (game rows, `DeleteRecord`, sequential) or patched (`PatchRecord`, sequential). The scoped trucks go through `PatchBack` (l.224-244). `PatchBack` queues `RestoreRow` (l.249-257, REST `PatchRecord`) on `%SYSTEM.WorkMgr` with `WORKERS` = 4 (l.52).
  - The change:
    - each changed column set that is SQL-restorable goes through a gateway method;
    - every remaining data API call of the table (all deletes, plus REST patches of non-restorable rows) goes into the table's one WorkMgr queue.
  - Extend `PatchBack` and `RestoreRow` with an action (`patch` or `delete`); do not copy them. Update the class doc's step 4 (l.13-20) and the docs of `PatchBack` and `RestoreRow`.
- `Product/World.cls`:
  - `SetLotQuantity` (l.186-222) is reused for a lot: `before` is the listed quantity, `after` is the snapshot's.
  - **New** `RestoreShipment(uid, status)`, modeled on `CancelShipment` (l.304-336). It refuses an empty uid or a uid starting `OCR-`. It runs `UPDATE SC_Data.SupplyShipment SET status = ?, actualTimeOfArrival = NULL, updatedEta = NULL WHERE uid = ?`; SQLCODE < 0 or a row count other than 1 is an error naming the uid.
  - Its doc names letter (e) as amended (R-1) and declares `Writes SC_Data.SupplyShipment: status, actualTimeOfArrival, updatedEta`.
  - Update the class doc.
- `Install/Installer.cls`:
  - `STEPS` (l.15) gains `StepWarm` between `StepActivateSeason` and `StepNewGame`.
  - **New** `StepWarm(root, profile)`, modeled on `StepNewGame` (l.295-305):
    - `Weather.Recorded(1)`;
    - `PlayThrough.Game(.coverage, .record)` (l.178);
    - then `PlayThrough.Reset(final)` (l.206): a new game, the starting fingerprint and no option left;
    - `Weather.Recorded(0)` on every path;
    - a fault becomes `StepError("StepWarm", "the warm-up game", ...)`;
    - it prints the R-2 line, with seconds from `$ZHorolog` like `StepNewGame`.
  - Update the class doc's step list.
- `Engine/PlayThrough.cls` (l.33 `POLLSECONDS` 0.05, l.39 `CHOICEPOLL` 0.02): changed only under fallback F3/F4, and only if R-3 is accepted.
- `ci/stack.sh` `cmd_up` (l.140-200): reads `OCR_STACK_CPUS` (regex `^([0-9]+(\.[0-9]+)?)$`, value > 0). It is validated with the other options before `docker info`. After the healthy up and the port read, and before `STARTED=` is cleared (so a failed update removes the stack through `cleanup`), it runs `docker update --cpus <v> <container of service iris>`. Then it prints `cpus=<v> cpu.max=<cat /sys/fs/cgroup/cpu.max>` before `project=` and `web=`. The header comment gains the option.
- `tests/ci/stack.test.sh`:
  - refusals (l.100-121) gain `OCR_STACK_CPUS=0`, `-1`, `abc`, `1e3` and `.`;
  - the existing full live up (`stacktest`) runs with `OCR_STACK_CPUS=1.5` and checks `cpus=1.5 cpu.max=150000 100000`;
  - update the header comment.
- `.github/workflows/amd64-install.yml`: after "Show free disk before the install", a step "Show the runner's CPUs" with `run: nproc && grep -m1 'model name' /proc/cpuinfo`. In `tests/ci/workflow.test.sh`, update `steps_match` (l.112-123) and the header comment (l.8-10).
- `ci/install-test.sh`:
  - the run-number expectations (l.17-26 comment, l.170-178, l.242-245, l.392, l.436-439) become 3, 6 and 9 (each `Run` adds `StepWarm`'s two new games);
  - check the `Warm:` line with the regex in R-2;
  - the install-time limit stays 360 s.
- `docs/handoff/platform-facts.md`: add a section "## Two CPUs (measured, Story 3.5)" with the facts under Design Notes, "Measured (plan stage)", written as the file's other sections are, plus the implement-stage figures.
- Tests and shared surfaces (read before changing):
  - `Test/Reset.cls`:
    - `TestAResetPatchesOnlyTheTrucksTheGameLanded` (l.601-620) counts `PATCH` call-log rows through `ResetDouble` and asserts 89 for trucks. It becomes AC 2's pin: rename it `TestAResetRestoresTheTrucksAndLotsWithoutAPatch` and change the assertions (Verification).
    - `TestAScopedRestoreThatCannotPatchARowStaysResetting` (l.641-669) relies on the REST fallback for a row with an extra key and must pass unchanged.
    - `TestAResetPutsTheLandedTrucksBack` (l.558-582) must pass unchanged.
  - `Test/ResetDouble.cls` extends `Engine.Reset`: keep it compiling and stopping after the restore.
  - `Test/World.cls` `TestTheWorldWritesRefuseWhatTheyShouldNot` (l.620): add `RestoreShipment`'s refusals.
  - `Test/ProductMemberMap.cls` l.36: add `RestoreShipment`, sorted.
  - `Test/Gateway.cls`: the letter test.
  - `Test/ResetRegistry.cls` l.48-50 counts (e) methods dynamically. Check that it still passes.
  - `Test/Installer.cls` `TestStepOrder` (l.69-89): `StepWarm` comes after `StepActivateSeason` and before `StepNewGame`.
  - `Test/Clock.cls` l.47: the allowlist gains `OcuRush.Install.Installer:StepWarm` (call timing).
  - `Test/Boundary.cls`: check that its scan still passes.

## Tasks & Acceptance

**Execution** (in order):
1. Measure the baseline with no change. Record it under "Measured (implement stage)" before Task 3. Each item below is an inference until measured.
   - (a) `ci/stack.sh` from Task 2 works.
   - (b) On fresh stacks of HEAD's code, one content gate each, record the three maxima:
     - `OCR_STACK_CPUS=2` (plan: 2.434-2.461, 0.55-0.581, 0.853-0.975);
     - `OCR_STACK_CPUS=0.75` (plan: 3.098-3.208, 1.381-1.576, 2.815-3.192).
   - (c) In the install log of a fresh build, the production is running before `StepActivateSeason`. The plan saw "running production updated" in the `Production:` line. If it is not running, `StepWarm` starts it through `Product.Production` (letter (h)) and says so.
   - (d) After day 1, on `ocr-3-5-dev`: `Product.World.RestoreShipment` on a landed truck, called as the unprivileged web user through `POST /game`, needs no grant. `Routes` and `BoardRoles` run green, and `WebApps:TestTheEngineRoleHoldsOnlyItsListedAccess` passes.
2. `ci/stack.sh` and `tests/ci/stack.test.sh` (`OCR_STACK_CPUS`). Then `.github/workflows/amd64-install.yml` and `tests/ci/workflow.test.sh` (the CPU line). (AC 6)
3. `Product/World.cls` (`RestoreShipment`) and `Engine/Reset.cls` (the SQL restore and the parallel deletes), per R-1. If R-1 is vetoed, fallback F1 applies. Measure `WORKERS` 2 against 4: on `OCR_STACK_CPUS=2`, a reset after a full game, three times each. Keep the lower maximum, and record both. (AC 2)
4. `Install/Installer.cls` (`StepWarm`), per R-2, and `ci/install-test.sh`. If R-2 is vetoed, fallback F2 applies. (AC 3)
5. Shared-surface pins. First search `src/OcuRush/Test`, `tests/` and `ci/` for `PatchBack`, `RestoreRow`, `WORKERS`, `STEPS`, `StepNewGame`, `new game, run`, `run=1`, `Method = 'PATCH'`, `CancelShipment`, `OCR_STACK_` and `steps_match`. Then update `Reset`, `World`, `ProductMemberMap`, `Gateway`, `Installer`, `Clock`, `install-test.sh`, `stack.test.sh` and `workflow.test.sh`.
6. New and changed tests (Verification, "Tests"). Then the hermeticity check, the unit gate, the shell suites and the mutations.
7. The local proof (AC 4):
   - two fresh `OCR_STACK_CPUS=2` content gates;
   - three fresh `OCR_STACK_CPUS=0.75` content gates;
   - against the proxy goals. A miss takes fallback F3 or F4 (Design Notes), and never an amd64 push.
8. `docs/handoff/platform-facts.md` (the section above, with the implement-stage figures). Then record the maxima against targets and limits in `## Verification`.

**Acceptance Criteria:**
- AC 1 (Story AC 1: measured first). Given a throwaway stack limited to 2 CPUs, when the content gate plays `fixture-3day` before any change, then where the reset, click-to-applied and advance-to-ready spend their time is recorded step by step:
  - in this spec (Design Notes, "Measured (plan stage)");
  - in `docs/handoff/platform-facts.md`;
  - with Task 1's baseline figures.

  (Manual check: the section exists with the step tables; Rule 19 n/a: a record, not behavior.)
- AC 2 (R-1; DW-121; AD-1 as amended, AD-5). Given `fixture-3day` with day 1 played (89 trucks landed, packing lowered kit lots, day-1 lots inserted), when the game is reset through `ResetDouble` (stopped after the restore), then the call log holds:
  - 0 data API `PATCH` rows for `supplyshipments/` and for `productinventories/`;
  - exactly one `DELETE` row for each `OCR-` row the registry tables held.

  After the reset finishes: 110 trucks are `Shipped`, and the fingerprint is the starting one. (`Reset:TestAResetRestoresTheTrucksAndLotsWithoutAPatch`, `World:TestARestoredShipmentIsInTransitAgain`)
- AC 3 (R-2; U-50 in part; AD-15 as amended). Given a fresh build, when `Installer.Run` finishes, then:
  - the log has the `Warm:` line between the `Season:` and `Game:` lines;
  - the game is at day 0 of run 3;
  - the fingerprint is the starting one;
  - weather is in the mode `StepWeather` set.

  On a fresh stack of that image capped at 0.75 CPU, the content gate's first click is within the 1 s limit. (`Installer:TestStepOrder`, `WarmUp:TestTheWarmUpPlaysAGameAndLeavesTheStart`, `ci/install-test.sh`, the proxy gate)
- AC 4 (Story ACs 2-4, local part; AD-17). Given fresh `ocr-3-5-*` stacks, when the content gate plays `fixture-3day`, then:
  - with `OCR_STACK_CPUS=2`, it passes on 2 of 2 runs;
  - with `OCR_STACK_CPUS=0.75` (the runner stand-in), it passes on 3 of 3 runs, and on at least 2 of them clickToApplied ≤ 0.85 s, reset ≤ 1.6 s and advanceToReady ≤ 3.4 s;
  - every maximum is recorded against the targets (2 s, 0.5 s, 1 s) and the limits (4 s, 1 s, 2 s);
  - `PlayThrough`'s `ADVANCETARGET`, `CLICKTARGET`, `RESETTARGET` and `LIMITFACTOR` are unchanged (`git diff`).
- AC 5 (Story AC 4: gates stay green). Given fresh stacks, when the unit gate, every `tests/ci/*.test.sh` and the content gate run, then all pass, with 568 tests declared and run (566 + 2).
- AC 6 (tooling). Given `OCR_STACK_CPUS`, when `ci/stack.sh up` runs, then:
  - a valid value caps the stack's `iris` container and prints `cpus=<v> cpu.max=<quota> <period>`;
  - an invalid value is refused with exit 2 before any docker call.

  Given the workflow file, when `tests/ci/workflow.test.sh` reads it, then its steps include "Show the runner's CPUs" after the disk step. (`tests/ci/stack.test.sh`, `tests/ci/workflow.test.sh`)
- AC 7 (Story AC 2, amd64; the lead's). Given the story's commit pushed to `ci-check/epic3-amd64` by the lead, when the amd64 workflow runs twice in a row, then:
  - both content gates pass (advanceToReady ≤ 4 s, clickToApplied ≤ 1 s, reset ≤ 2 s);
  - each maximum is recorded against the targets (2 s, 0.5 s, 1 s).

  (Verification, last item)

### Review Findings

Code review 2026-12-07, full mode: Blind Hunter, Edge Case Hunter, Verification Gap and Acceptance Auditor, each a subagent at the session's model. 56 raw findings (blind 11, edge 15, acceptance 14, gap 16), grouped by root cause into 13 patched entries and 23 closed ones. None needs a decision, none is high, and no high or medium is left unresolved.

- [x] [Review][Patch] (med) `Reset.RestoreRun`'s refusals (a higher run, a run that is not a whole number, a reset in progress) had no test (U-70) [src/OcuRush/Test/Reset.cls]. Added `Reset:TestTheRunGoesBackOnlyToAnEarlierRunAndNeverDuringAReset`.
- [x] [Review][Patch] (med) U-69 (2) needs each cube figure to be able to fail [src/OcuRush/Test/Reset.cls:TestAResetRestoresTheTrucksAndLotsWithoutAPatch]. The test compared the figures only as one text, played the days with no cube sync between them, and missed a sync mutation inside `SyncCubes`. Each figure now has its own differs and equals assertions, and the cubes are synced after each day.
- [x] [Review][Patch] (med) AC 2's lot clause relied on an unasserted fixture fact: that day 1 lowers kit lots [same test]. `LoweredLots() > 0` is now asserted.
- [x] [Review][Patch] (med) `WarmUp`'s job test never waited for its job [src/OcuRush/Test/WarmUp.cls]. The job also wrote after its timeout, though its doc said it gave up, so a row could land in a later test. The job now writes only inside the window and sets a done flag, and the test waits for it.
- [x] [Review][Patch] (med) AC 1: the section in `platform-facts.md` had no step tables [docs/handoff/platform-facts.md]. Added: per call, the reset's parts, the first click's segments and the advance's steps.
- [x] [Review][Patch] (low) `platform-facts.md` figures corrected:
  - the run counts in the rows from before the story;
  - the missing 3.207 s reset;
  - the click list, which left out the 2.485 s miss;
  - "limit 180 s", which is AD-17's budget, not the script's limit.
- [x] [Review][Patch] (low) Stale doc comments corrected (comments only): the `Engine.Reset` class doc on who changes the run, `Weather.Recorded` ("only the play-through"), the `Engine.Log` class doc ("nothing purges it yet"), and `StepWarm`'s "rows the warm-up wrote", where the code removes every row above its mark.
- [x] [Review][Patch] (low) Two fixes in `ci/install-test.sh`:
  - its store count read 0 for an unreadable table; it now fails closed;
  - its comment claimed it pinned the warm-up's own clean-up, which the new game's reset makes invisible there; the comment now names `WarmUp` and `Reset` as the pins.
- [x] [Review][Patch] (low) AC 6's exit 2 was asserted only as non-zero [tests/ci/stack.test.sh]. Added 5 checks.
- [x] [Review][Patch] (low) `tests/ci/stack-cap.test.sh`: it is now executable, the caller's `OCR_STACK_*` settings are cleared, and the order check goes by line name, not line number.
- [x] [Review][Patch] (low) `ci/stack.sh`'s header did not say that a failed quota read also removes the stack. Now it does.
- [x] [Review][Patch] (low) `GameCase.ClearSwitches` now clears `ResetRowDouble`'s switches [src/OcuRush/Test/GameCase.cls].
- [x] [Review][Patch] (low) QA's mutation lines were missing from the spec, and the implement stage's combined `StepWarm` line held only through the call log. Both are written below (Verification, Code review). This is Rule 19 LOW, closed in this pass.

Closed at review (Rule 15):
- (false) The first player's game reuses the warm-up's run and uids, so the one-issue-per-record rule could suppress events (blind, acceptance).
  - The reset deletes the game's issues.
  - On a fresh stack, `SupplierScene` ran first in run 1, the warm-up's run, and its supplier issue was raised again (3 of 3 passed).
  - The set-back is ruled (U-70; AD-5 as amended, veto U-71).
- (wontfix-theoretical) `RestoreRun` takes no world lock and checks no expected run, and `RemoveAfter` deletes every row in the window (blind, edge, acceptance). Only `StepWarm` calls them, during an install, and the warm-up's own new games would already disrupt any player then. Real if a second caller appears, or a player request is served during `Installer.Run`.
- (wontfix-theoretical) `Engine.Log.RemoveAfter`'s counter rewind can race another writer (blind, edge). It runs after the warm-up's last reset, with the production idle. Real if another process writes an engine log row during the clean-up.
- (wontfix-theoretical) `LastId` reads 0 when its SELECT fails, so `RemoveAfter(0)` would delete every row (blind, edge). The DELETE on the same table would fail the same way and stop the install. Real only if SELECT alone were refused to the installer.
- (wontfix-theoretical) Late work of the warm-up's run could be accepted into the player's (edge). Two resets purge the queues and abort waiting processes, and the build ends with the production stopped. Real if an OcuRush queue holds a message after `StepNewGame`.
- (wontfix-theoretical) `Recorded(0)` drops a prior override (edge, blind). Only `PlayThrough.Run` and `StepWarm` set it, each in its own process, and `PlayThrough.Game` does not toggle it.
- (by-design) A failed warm-up leaves the run advanced (edge). The install fails (`StepError`), and a second `Run` starts at run 2 by design.
- (wontfix-theoretical) A slow builder could fail the install on a warm-up timing (edge). `Game` faults only past 15 s for a day or 16 s for a click; the gate's limits are checked only in `Run`. Real if a `Warm:` line nears 45 s.
- (wontfix-accepted, DW-150) An `OCR_STACK_CPUS` outside Docker's range is refused only after the build (edge).
- (wontfix-theoretical) cgroup v1 hosts, and a live `stack.test.sh` that needs 1.5 CPUs (blind, edge). This host and the runner use cgroup v2 with 2 or more CPUs.
- (by-design) The workflow's CPU step fails without a `model name` line (edge). The step is ruled, and the runner is x86-64.
- (false) `Reset.cls` counts truck PATCHes by uid prefix (edge). Shipment uids are 36 characters, and none of the 1,777 rows is a prefix of another.
- (wontfix-accepted, DW-151) Nothing pins that a reset restores only the rows the game changed (edge).
- (wontfix-accepted, DW-152) `ci/install-test.sh` checks leftovers only after the first install (blind).
- (false) The install test's table list copies `GameCase.Unclean` (blind). `Unclean` flags the first game's own forecast row and reads neither log.
- (by-design) No amd64 evidence yet (blind). AC 7 is the lead's.
- (by-design) The install log's run goes from 2 to 1 (acceptance). The `Warm:` line is ruled text (R-2), and the install log is not player-facing.
- (rejected: its fix edits the spec's ACs) AC 3 still says run 3 and AC 5 still says 568 (acceptance, gap). U-70's deviation is recorded above, and the declared total is now 577 (Verification).
- (false) The fault-path, weather and next-id assertions in `WarmUp` cannot fail (gap). They check the test's own end state; the live test and the job test pin the behaviors.
- (wontfix-theoretical) `StepWarm`'s clean-up error path has no test (gap). Reaching it needs a refusal that cannot happen after the warm-up's own new game, or a failed DELETE. A test would need a seam in product code.
- (false) `CallLog.LastId` and `RemoveAfter` are untested (blind). `WarmUp:TestTheWarmUpPlaysAGameAndLeavesTheStart` goes red without `CallLog.RemoveAfter` (QA's mutation).
- (DW-149) AC 4's 3 of 3 at 0.75 CPU is not shown on the final code (acceptance). This review's two fresh 0.75-CPU gates both passed (Verification). The lead judges AC 4 with AC 7.
- (n/a) `WarmUp` has four tests and runs 40 to 55 s. It runs alone, as here.

## Spec Change Log
- 2026-12-07 (lead, owner conditions): U-69 (sign-in reuse first; cube-derived fingerprint check if SQL restore) and U-70 (nothing of the warm-up visible; run number counted from the player's first game) written into Lead rulings.
- 2026-12-07 (lead): R-1 and R-2 kept (veto window), R-3 allowed for F3/F4, AD-1 (e) and AD-15 amended in the spine, amd64 budget two runs (Lead rulings).

## Review Triage Log

### 2026-12-07 - Review pass
- verdicts: 22 entries (the blind, edge-case and verification-gap findings grouped by root cause, four layers run; the intent-alignment layer gave readings only) - high 0, medium 4, low 17, false 1, maybe-false 0
- findings:
  - `[medium]` `patch` StepWarm discards the status of `RestoreRun` (blind, edge, gap): a refusal would leave the run two too high and the install would pass - fixed: the status is checked and a failure stops the install through `StepError`.
  - `[medium]` `patch` The reset's SQL-restore and delete failure rows of the matrix have no test (blind, gap) - added `Reset:TestAResetStopsWhenARestoreWritesNoRow` (a snapshot truck no row holds stops the reset naming table and uid; `RestoreRow` fails a delete of a missing record and refuses an unknown action).
  - `[medium]` `patch` `RestoreShipment`'s empty-uid and `OCR-` refusals cannot fail (gap): without the guards the UPDATE changes 0 rows and the error also names the uid - the assertions now read the guard's own text ("restored by its uid", "is a game row").
  - `[low]` `patch` `RestoreRow` treats any unknown action as a patch (edge) - an unknown action is refused with an error.
  - `[low]` `patch` `ci/stack.sh` fails silently on a refused update or an unreadable quota (edge, blind) - each failure now prints one line; the duplicate `STARTED=` is removed.
  - `[medium]` `defer` Recorded-weather guard unpinned (gap) - frontmatter `deferred`; a mutation would reach the real service.
  - `[low]` `defer` `Log.RemoveAfter` counter reset unasserted (gap, blind) - frontmatter `deferred`.
  - `[low]` `defer` Failed-update removal of a capped stack untested (gap, edge) - frontmatter `deferred`.
  - `[low]` `reject` Missing `mutation:` lines for the install-test `Warm:` checks and the live `cpus=` check (gap): the live `cpus=` check now has its line (below); the install-test checks are not the pinning tests of an AC (`Installer`, `WarmUp` are) - the recorded mutations cover AC 3.
  - `[low]` `reject` `Weather.Recorded(1)` outside the `Try`, unconditional `Recorded(0)` (edge): `Recorded` cannot raise, and the installer process holds no prior override.
  - `[low]` `reject` `Log.RemoveAfter` and `CallLog.RemoveAfter` race with other writers, the counter rewind is unlocked, `LastId` of a failed SELECT (edge, blind): the install is the only actor in the window and a failed SELECT is theoretical.
  - `[low]` `reject` `CallLog.RemoveAfter` leaves its id counter (edge, blind): ids with a gap break nothing; the log has no span-based count.
  - `[low]` `reject` `RemoveAfter` hides error rows or other writers' rows (blind, edge): only after a passed warm-up, during the install; a failed warm-up keeps its rows.
  - `[low]` `reject` A half-restored reset after an inline SQL failure (edge): by design, the game stays `resetting` and the next reset runs in full (matrix row).
  - `[low]` `reject` Concurrent quantity change, arbitrary status string, narrowing `RestoreShipment` to `Shipped` (edge, blind): the reset runs with the game `resetting`, and the status comes from the snapshot.
  - `[low]` `reject` install-test.sh robustness of the `left=` session (edge): a failed session already reports a failure.
  - `[low]` `reject` cgroup v1 and the cap lost on a container restart (edge, blind): the runner and this host use cgroup v2; the cap is for a stack's short life.
  - `[low]` `reject` The workflow should print more limits (blind): the ruled line is `nproc` and the model name.
  - `[low]` `reject` Install time on the runner unmeasured (blind): `ci/install-test.sh` measures it (68 to 88 s here against 180 s); the lead's amd64 runs show the runner's.
  - `[low]` `reject` AC 3 says run 3 while the diff keeps run 1 (edge): U-70 (binding) over the plan's run numbers; the Warm line prints the warm-up's own run; recorded as a deviation for the spine.
  - `[low]` `reject` The Snapshot line expectation in install-test.sh (edge): a stale check at HEAD, fixed by the implement pass.
  - `[false]` `reject` The remaining reviewer notes that restate a mechanism the diff already has (the warm-up residue of run 1: the registry's reset clears the run-keyed rows and the clean-start check reads the store, call log, engine log and fingerprint after a fresh install), and the intent-alignment readings: no defect.

## Design Notes

### For the lead's ruling (veto window; planned in full, built as written unless vetoed)

**R-1. The reset restores the registry's columns by SQL (AD-1 amendment and a new (e) method; no new grant).**
- *What.* In step 3 of the reset:
  - a kit lot whose quantity differs is set back with the existing `Product.World.SetLotQuantity(uid, listed, snapshot)`;
  - a truck whose snapshot row is SQL-restorable is set back with the new `Product.World.RestoreShipment(uid, snapshot.status)`. That covers both the trucks out of scope (landed or canceled) and the trucks in scope that differ (slipped).
  - Every `OCR-` row is still deleted through the data API, now in the table's WorkMgr queue.
- *SQL-restorable.* The snapshot row holds exactly the registry entry's columns: for trucks, `status` (a string) with `actualTimeOfArrival` and `updatedEta` JSON null; for lots, `quantity` (a number). Any other row goes through the data API `PATCH` as today. The fixture and the kit only have restorable rows (no kit truck in transit has either time; measured in Story 3.1/3.1b).
- *AD-1 text proposed* (Rule 20, the lead's write). (e) becomes: "the day's world writes and the reset's restore of the columns the reset registry lists: SQL on the documented `SC_Data` tables, one typed method per write that declares its table and columns".
- *Grants.* None. `UPDATE (quantity)`, `SELECT (uid, quantity)` on `SC_Data.ProductInventory`, and `UPDATE (status, actualTimeOfArrival, updatedEta)`, `SELECT (uid, status, updatedEta)` on `SC_Data.SupplyShipment` are already in `ENGINEGRANTS` (`Product/Security.cls` l.43). Task 1 (d) measures it.
- *Why.* Measured at 0.75 CPU on one sampled reset of 1.856 s:
  - the 103 truck `PATCH`es took 947 ms (four workers);
  - the 35 deletes and 31 patches of lots took 422 ms (sequential);
  - the other game-row deletes took 120 ms, the cube sync 240 ms and the issues 71 ms.

  At 2 CPUs it was 886 ms (trucks 200, lots 336, sync 176). Each data API call costs a sign-in: PBKDF2-SHA512 with 10,000 iterations is 3.0 ms of one core here. x86 has no SHA-512 instructions, so the runner's share is likely larger (inference).
- *Estimate* (inference until Task 7): 0.65-0.9 s at 0.75 CPU, 0.35-0.5 s at 2 CPUs, about 0.6-0.9 s on the runner. That is about 60 data API calls instead of about 190.
- *Rejected:*
  - SQL deletes too: they need `DELETE` on four `SC_Data` tables, a new grant against U-47's exact list, for about 0.3 s more.
  - A lower password work factor for the service user: measured, a user created with 1,024 iterations gets 401 over REST, and it would also be a security-posture change.
  - An asynchronous restore: it changes AD-5 and what is measured.
- *If vetoed:* fallback F1.

**R-2. A warm-up game at install (an AD-15 step; delivers U-50's warm-up for the install path, moved from Story 6.2).**
- *What.* `Installer.Run` gains `StepWarm` after `StepActivateSeason` and before `StepNewGame`:
  - one game of the active season through `PlayThrough.Game`, in recorded weather mode;
  - then `PlayThrough.Reset`: a new game, the starting fingerprint and no option left;
  - a fault fails the install.

  So the image carries the compiled SQL statements of a first game, the engine's and the product's.
- *Measured.*
  - A fresh container holds no compiled statement of the click path: a new statement compiled in 12-33 ms at 0.75 CPU, against 0.1-1.4 ms for one the install had run.
  - The cold first click at 0.75 CPU took 1.238-1.479 s. Its segments: accept 117-119 ms, entry and operation 213-343, product completion to `OnResponse` 319-387, the decision read 99-192, the SQL writes 289-383.
  - Emulated (one game played, then the container restarted): the first click took 0.309 and 0.177 s, and the product segment took 6-80 ms.
- *Cost.* The game took 15.9-16.8 s here. On CI it will likely take 20-30 s (inference). The CI install step took 84.4 s, so install-to-playable stays inside AD-17's 3 minutes; `ci/install-test.sh` measures it. Activation (16.4 s on CI) is unchanged, because the game is not in `ActivateSeason`.
- *Run numbers.* A first install now ends at run 3, a second `Run` at 6, a third at 9. The run number means nothing to a player, and every player still starts from a clean day 1.
- *AD-15 text proposed* (the lead's write). After "`ActivateSeason` for the profile's season (AD-4);" insert: "a warm-up game: one game of the active season played through the engine in recorded weather mode, then a new game at the starting fingerprint, so a fresh container's first game runs on compiled statements (Story 3.5);".
- *Install output (console, for the ruling).* New line, matching `^Warm: one game of [a-z0-9-]+ played in [0-9]+\.[0-9] s; new game, run [0-9]+, at the starting fingerprint$`. Example: `Warm: one game of fixture-3day played in 16.9 s; new game, run 2, at the starting fingerprint`.
- *U-50 split.* This story warms at install only; it does not warm at `ActivateSeason` or at each new game. 6.2 keeps the 0.5 s first-click target on Rush Week and any warm-up it still needs (a season reload, Story 5.1). The content gate keeps sampling the first click.
- *If vetoed:* fallback F2.

**R-3. Only as a fallback (F3, F4): the play-through polls the state every 0.1 s.**
- *What.* `POLLSECONDS` goes from 0.05 to 0.1 and `CHOICEPOLL` from 0.02 to 0.1.
- *Why.* Each poll is a full state read: 7 data API calls with two scenes, a median 49-57 ms. One game made about 400 such calls (242 KPI reads, 97 issue lists, 59 reading reads). At 20 ms the poller keeps about one core busy on a 2-core host. A real page polls far less often.
- *Measured (cold, 0.75 CPU).* With 0.2 s and 0.1 s polls the advance max fell from 3.1 to 2.65 s. Warmed and at 0.1 s, one run gave 2.80, 0.97 and 2.71 s, with a noise episode in game 2: no clear click gain.
- *Effect on the measure.* A sample can be read up to 0.1 s later. The measure only gets larger, so the limits are no weaker.
- The lead rules now whether F3 and F4 may apply it.

**P-1. For the Contest Planner (information only; AD-15 unchanged; DW-124 stays with 6.2).** The measurements are below, in "Advance". Three conclusions:
- The product's analysis queue sets the advance's floor.
- The 2 s advance target is out of reach on two-scene days while the queue takes one analysis per 1 s poll.
- This story does not change the poll or its queuing.

**Spine (Rule 20, the lead's).** The AD-1 (e) and AD-15 texts above, if they are accepted. Proposed "Product defects" addition (measured, Story 3.5 plan): "Each documented REST call signs in with HTTP Basic, and IRIS hashes the password (PBKDF2-SHA512, 10,000 iterations, 3 ms of one core here) on every call. A user with a lower work factor (1,024) is refused over REST."

**Rule 5.** No AC is unmeasurable or contradicts an AD's Rule. The Story ACs require the gate's limits and record the targets. The advance target's reach is P-1, owned by 6.2. No owner-only item; no number stated as a product target changes.

### Fallbacks (implement stage; never an amd64 push to find out)
- **F1, R-1 vetoed.**
  - Every per-row data API call of the restore (deletes and patches, all tables) goes through the table's WorkMgr queue, with `WORKERS` measured (Task 3).
  - Measure Task 7. If the 0.75-CPU reset maximum is over 1.6 s on 2 of 3 runs, stop `blocked`, with the figures in `## Clarification Needed`.
  - Expected: no gain at 0.75 CPU, which is quota-bound. At 2 CPUs the lots' 336 ms becomes about 120 ms (inference).
- **F2, R-2 vetoed.** Build the rest, measure Task 7, and stop `blocked` with the figures. No other measured lever moves the cold first click under the limit. The estimate for warming only the engine's statements at a new game is 0.6-0.9 s at 0.75 CPU (inference).
- **F3, click over 0.85 s at 0.75 CPU on 2 of 3 runs.** Apply R-3 if accepted, and run three more. If the click is still over, or R-3 was vetoed, stop `blocked` with the figures and the next candidates (each a ruling):
  - `Board.Close` syncing only the supply shipment cube;
  - the supplier choice reusing the truck facts its scene composed.
- **F4, advance over 3.4 s at 0.75 CPU on 2 of 3 runs.** The same as F3, with R-3.
- **F5, the warm-up pushes install-to-playable past 3 minutes** (`ci/install-test.sh` elapsed > 180 s on a fresh build) **or makes the install fail.** Stop `blocked` with the figures.

### Decided in-stage (each reversible inside this story)
1. *The runner stand-in* is a fresh stack capped at 0.75 CPU on this Mac. Calibration, as maxima (advance, click, reset):

   | Stack | advanceToReady | clickToApplied | reset |
   |---|---|---|---|
   | amd64 runner, two runs | 2.658 and 3.288 | 1.351 and 1.516 | 1.768 and 2.333 |
   | 0.75 CPU, fresh (three runs) | 3.098-3.208 | 1.381-1.576 | 2.815-3.192 |
   | 1 CPU, fresh | 2.358 | 0.969 | 2.297 |
   | 2 CPUs, fresh (two runs) | 2.434-2.461 | 0.550-0.581 | 0.853-0.975 |

   0.75 CPU matches the runner on click and advance, and is pessimistic on the reset. 2 CPUs on this Mac is far faster than the runner, so it is the AC's stack, not the predictor.
2. *`OCR_STACK_CPUS` on `ci/stack.sh`* (ci tooling). Capping with `docker update --cpus` holds: four busy loops used 6 CPU-seconds in 3 s at `--cpus 2`, and `cpu.max` read `200000 100000`.
3. *The workflow prints the runner's CPU count and model,* so later calibrations are measured. The repository is private, so the runner is the 2-vCPU class (inference from GitHub's runner classes; the new line will show it).
4. *`WORKERS` is chosen by measurement* (Task 3), not tuned for many cores.
5. *No phase-2 cube narrowing.* Building only the changed cubes saves one 40 ms ledger-cube build at 0.75 CPU on days 1 and 3, which is too little for its risk.
6. *No split.* Estimate: about 120 source lines (`Reset` about 60, `World` about 35, `Installer` about 25) and about 40 lines of `ci/`. About 150 test lines; `install-test.sh` changes only its expectations.
7. *Planning probes.* I started and removed `ocr-3-5-plan` and `ocr-3-5-probe` (a build of an exported copy of HEAD with step probes in six classes, never in the repository). Nothing named `ocr-3-5-*` remains. The dev slot and the forecast service were not used. Only codes, counts, booleans and milliseconds were printed. `content/fixture-3day/playthrough.json` was restored with `git checkout` after each gate.

### Measured (plan stage, 2026-12-07; `ocr-3-5-plan`, `ocr-3-5-probe`)
- **Per call** (0.75 CPU, 30 calls each):

  | Call | ms |
  |---|---|
  | gateway `ListRecords("suppliers")` | 6.9 |
  | raw authenticated GET | 6.3-6.5 |
  | the same GET unauthenticated (401) | 0.5 |
  | a static CSP page | 0.8 |
  | PBKDF2-SHA512, 10,000 iterations | 3.0 |
  | `Season.Active.Copy` | 2.4 |
  | `SynchProductCubes` | 13.5 |
  | `BuildOwnCubes`, all three | 119 |
  | event cube build alone | 43 |
  | `SynchIssueCube` | 2.8 |
  | a statement prepare, new | 12-33 |
  | a statement prepare, already cached | 0.1-1.4 |

  A service-user-like account created with work factor 1,024 is refused (401) over REST; at 10,000 it is answered (200).
- **Reset** (one game's reset; ms; rows in brackets):

  | Part | 0.75 CPU | 2 CPUs |
  |---|---|---|
  | lots (35 deletes, 31 patches, sequential) | 422 | 336 |
  | trucks (103 patches, 4 workers) | 947 | 200 |
  | event, ledger and reading deletes (5, 4-9, 3) | 120 | 98 |
  | cube sync | 240 | 176 |
  | issues | 71 | 41 |
  | rest | 56 | 32 |
  | **total** | **1,856** | **886** |

- **Click** (ms; segments from the accept to the state read that shows `applied`):
  - *Cold first click, 0.75 CPU: 1,238 and 1,479.* Accept 117-119; entry and the choice operation 213-343; product completion to `OnResponse` 319-387; the decision and season read 99-192; facts 30-91; the SQL writes 289-383; the final state read 40-96.
  - *Warm clicks, 0.75 CPU: 41-507.* The day's last click carries `Board.Close`: 93-131, and up to 295 on day 3. The supplier click's facts take 100-402, because they read the truck, the purchase order lines of each part and every lot.
  - *At 2 CPUs: 86-550*, the maximum being the cold first click.
  - *Emulated warm image* (one game, then a container restart), first click: 309 and 177.
- **Advance** (2 CPUs; ms from the advance's start):
  - The advance call itself took 270-429.
  - The first scene's analysis reached `OcuRush Scene` 347-1,314 after the start: the next queue poll.
  - The second reached it 1,000-1,006 after the first, on every two-scene day of 27 measured.
  - Compose took 43-197 per scene. The day was ready 1,467-2,394 after the start.
  - At 0.75 CPU the advance call took 322-1,162, and a supplier compose 44-596.
- **State polling.** One game made about 400 state-read data API calls (at 2 CPUs: 242 KPI reads, 97 issue lists, 59 reading reads). A state read had a median of 49-57 ms and a p90 of 61-180 ms.
- **Noise.** At 0.75 CPU one game in three often ran about 1 s slower in all three timings (the product's minute task, inference). Hence 2-of-3 in AC 4.

### Governing ADs (Rule 6)
- AD-1 ((e) as amended by R-1; (h) if Task 1 (c) needs it);
- AD-5 (steps unchanged; restore transport);
- AD-7 (the gate keeps sampling the first click; U-50);
- AD-12 (`ocr-3-5-*` stacks; the workflow's CPU line);
- AD-13 (no grant);
- AD-15 (as amended by R-2; P-1 reports only);
- AD-17 (targets and limits unchanged; install time measured);
- AD-19 (recorded weather; the clock allowlist);
- AD-2, AD-3 and AD-16 bind the advance and the click, which this story measures but does not change;
- Conventions: Concurrency (the restore runs outside the world lock, as today), Player-request privileges, Product defects (R-1's facts), World step (the restore methods' columns are the world step's).

### Integration (Rules 1-2)
- Integration AC: AC 2 to AC 4.
  - The consumers are `POST /game` (Turn.NewGame → `Reset`), `Installer.Run` and the content gate over the real engine.
  - Their effects: the starting fingerprint after a reset, the install log and the run, and the timings.
- Consumes: `Product.World.SetLotQuantity`, `Product.Dataset.DeleteRecord`/`PatchRecord`/`ListRecords`, `PlayThrough.Game`/`Reset`, `Weather.Recorded`, `%SYSTEM.WorkMgr`.
- Consumed-by:
  - 4.x and 8.2: the demo host's first click and resets;
  - 6.2: U-50's remaining warm-up, DW-85 and DW-124;
  - every later story: `OCR_STACK_CPUS`, and the 0.75-CPU stand-in for timing work.

### Extend, don't copy (Rule 2)
- `RestoreShipment` follows `CancelShipment`. The lot restore reuses `SetLotQuantity`.
- The parallel deletes extend `PatchBack`/`RestoreRow` with an action.
- `StepWarm` reuses `PlayThrough.Game` and `PlayThrough.Reset`, and follows `StepNewGame`.
- `OCR_STACK_CPUS` follows the validation of `OCR_STACK_PROFILE` and `OCR_STACK_BUILD_TIMEOUT`.

### Ledger (Rule 17)
- DW-121 (routed here): addressed by R-1 (or F1) with AC 2 and AC 4, plus the lead's amd64 runs (AC 7). The lead closes it after the two runs: `resolved-by:3-5` when both resets are at most 1 s; otherwise it re-owns it with the figures (the 1 s target is the owner's).
- DW-85 and DW-124 (6.2's; not closed here): the lead appends this story's figures, which this spec's Verification records:
  - the 2-CPU, 0.75-CPU and amd64 clickToApplied and advanceToReady maxima;
  - the first click before and after R-2;
  - P-1.

**No network in tests:** no unit test, shell test, content-gate run or probe may reach the real forecast service. `GameCase` starts every test in recorded mode; `StepWarm` plays in recorded mode.

### Lead rulings (2026-12-07, before implement)
- **R-1 kept as written (veto window, U-69).** The reset restores the registry's truck and lot columns by SQL through `Product.World.RestoreShipment` (new) and `SetLotQuantity`; deletes stay on the data API, queued in parallel. The lead amended AD-1 (e) in the spine ("the day's world writes and the reset's restore of the columns the reset registry lists …", marked `[AMENDED 2026-12-07, Story 3.5, unattended ruling …]`); `lint_spine.py` ok. **No new grant:** if Task 1 (d) shows one is needed, stop `blocked` with the figures.
- **R-2 kept as written (veto window, U-70).** `StepWarm` after `StepActivateSeason`; the install log line exactly as Design Notes R-2 writes it; the lead amended AD-15's install steps in the spine. The install part of U-50's warm-up moves here from Story 6.2; 6.2 keeps the rest. Install-to-playable stays within AD-17's 3 minutes (`ci/install-test.sh`); F5 applies if not.
- **Owner conditions on U-69 (R-1), answer 2026-12-07T17:29:12Z#218 (Planner relay):**
  1. **Try sign-in reuse first.** Before building the SQL restore, measure whether the reset's data API calls can share one authenticated session or token (the PBKDF2 hash running once, not per call) through the product gateway — for example an HTTP keep-alive or a session cookie the documented API honors, without storing or printing any credential and without changing the service user's password settings. If that alone brings the reset inside the gate's 2 s limit at `OCR_STACK_CPUS=0.75` (and AC 4's reset proxy goal of 1.6 s on at least 2 of 3 runs), keep the reset on the product API and **drop the SQL restore** (no `RestoreShipment`; then the AD-1 (e) amendment is reported back as unused). Record the measurement either way. A session-sharing change that touches how the credential is stored or sent is a security-posture item: stop with `## Clarification Needed` instead.
  2. **If the SQL restore is used**, the reset's check must also compare cube-derived figures after the restore with the starting fingerprint, not only table rows: the task-1 on-time share KPI per supplier (already in the fingerprint — keep it), the expiry listing the next-lot route serves, and the humidity KPI's inputs. Pin it in AC 2's test (after a full game and a reset), because direct SQL writes can leave the product's cubes stale (public tracker #40 and #46).
  3. Public texts that say the game drives the product through its API stay as they are; the restore is housekeeping and needs no mention.
- **Owner condition on U-70 (R-2), answer 2026-12-07T17:29:13Z#219:** nothing from the warm-up game is visible to the first player: after a fresh install, no issue, analysis, ledger row, call-log line, engine-log line, board, result or score from the warm-up remains, and no player-facing text, result or API field shows a run number that reveals the warm-up. If the run number is shown anywhere a player or the page can read it (check `GET /state`, `docs/api.md`, `tests/contract/state-shape.json`), show it counted from the player's first game (the first game after install reads as game 1). Test it on a fresh install (a fresh `ocr-3-5-*` build: the state, the call log and the engine log after `Installer.Run` hold nothing of the warm-up).
- **R-3 decided (lead, category decide):** fallbacks F3 and F4 may apply it (poll 0.1 s; a slower poll can only make a recorded time larger, so no limit is weakened). Record the change in `## Verification` if applied.
- **P-1** goes to the Contest Planner as information; AD-15's poll and queuing are unchanged; DW-124 stays with 6.2.
- **Product defects** row: the measured sign-in fact was added to the spine by the lead.
- **amd64 budget (owner's delegation, U-64):** the lead pushes at most two amd64 runs for this story. Never push or read CI from a stage. A local proxy miss stops the story (`blocked` with the figures), never an amd64 run to find out.

## Verification

Run from `/Users/jbrandt/git/contests/contest-50/OcuRush`, and check `git rev-parse --show-toplevel` first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`.
- Never read or write `_bmad-output/unattended`, and never run `_bmad/scripts/unattended-inbox.sh`.
- Never `rm` a computed path (Rule 22): restore with `git checkout -- <file>` or `cp`.
- Pass all of this, the working directory and Rule 13's read-once rule to every subagent.
- Every command runs in the foreground with `timeout: 600000`, one class, batch or gate per call, and each finishes under 150 s. Never use `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once.
- State-changing work runs only on `ocr-3-5-*` stacks this run starts and removes, at most two at once, on 127.0.0.1.
- The dev slot `c50-rush-a` (`server` `ocurush-slot-a` on every MCP call) is for read-only probing. Touch no other instance.
- 🔒 Never print a credential value, an engine-log row's text, a capture's text, a failed assertion's text, a product error text, or any query result that could hold the service password. Print counts, booleans, codes and milliseconds, or text that `OcuRush.Product.Gateway.SecretIn` has cleared.
- When a test, gate or probe fails, send its output to a file under your session's scratchpad in a folder named `impl-3-5/` (QA: `qa-3-5/`, review: `cr-3-5/`). Print only names, line numbers and codes, for example `grep -oE '^FAIL [A-Za-z.]+'`. Pass this paragraph to any subagent.
- No unit test, shell test, content gate or probe reaches `api.weather.gov`. Unit tests assert timing only against the gate's limits, never the targets. A test that steps days in-process calls `Reset.SyncCubes()` after each day.
- **Shared surfaces:**
  - the reset's data API calls (`Reset`'s `PATCH` counts through `ResetDouble`);
  - `Product.World`'s members (`ProductMemberMap`, `Gateway`'s letter test, `ResetRegistry.CheckDeclarations`);
  - `Installer.STEPS` (`TestStepOrder`);
  - the install log's lines and run numbers (`ci/install-test.sh`);
  - `Test.Clock`'s allowlist;
  - `ci/stack.sh`'s options (`stack.test.sh`);
  - the workflow's steps (`workflow.test.sh`);
  - `PlayThrough`'s poll parameters (only under F3/F4);
  - `content/fixture-3day/playthrough.json` (timings only: restore it byte for byte with `git checkout` unless anything outside `.timings` changed, and say why);
  - the declared count, 566 → 568.
- Every test added or changed passes on a fresh environment, in either order.

**Tests** (566 → 568 declared; +2):
- `Test/Reset.cls`: `TestAResetPatchesOnlyTheTrucksTheGameLanded` renamed to `TestAResetRestoresTheTrucksAndLotsWithoutAPatch` (no count change). Through `ResetDouble`, it asserts:
  - at day 0: 0 `PATCH` and 0 `DELETE` rows;
  - after day 1: 0 `PATCH` rows on `supplyshipments/` and `productinventories/`, and `DELETE` rows equal to the `OCR-` rows the registry tables held before the reset (counted through `Dataset.ListRecords`);
  - after `Reset.Reset()`: 110 trucks `Shipped`, and the fingerprint is the starting one.
- `Test/World.cls`, +1, `TestARestoredShipmentIsInTransitAgain`:
  - a truck landed with `LandShipment`, then slipped and canceled in turn, reads `Shipped` after `RestoreShipment`, with no `actualTimeOfArrival` or `updatedEta` key (data API);
  - an empty uid, an `OCR-` uid and a missing uid each fail and write nothing;
  - `TestTheWorldWritesRefuseWhatTheyShouldNot` gains the same refusals (no count change).
- **New** `Test/WarmUp.cls` (extends `OcuRush.Test.GameCase`), +1, `TestTheWarmUpPlaysAGameAndLeavesTheStart`:
  - `Installer.StepWarm` returns OK;
  - the run rose by 2;
  - the game is at day 0, `ready`;
  - the fingerprint is the starting one;
  - `Unclean()` is "";
  - the weather mode afterwards is the one before.

  It takes about 20 s and runs alone.
- Changed, with no count change:
  - `Installer:TestStepOrder`;
  - `Clock` (allowlist);
  - `ProductMemberMap`;
  - any `Reset` or `Gateway` assertion that names `PatchBack`'s behavior;
  - `tests/ci/stack.test.sh` (5 refusals and the live `cpus=` check);
  - `tests/ci/workflow.test.sh` (steps);
  - `ci/install-test.sh` (run numbers and the `Warm:` line).

**Commands:**
- (once) After Task 2: `OCR_STACK_CPUS=2 bash ci/stack.sh up 3-5 dev`. Expected: a `cpus=2 cpu.max=200000 100000` line, then `project=ocr-3-5-dev` and `web=127.0.0.1:<port>`. Before Task 2, use `bash ci/stack.sh up 3-5 dev`, then `docker update --cpus 2 ocr-3-5-dev-iris-1`, then `docker exec ocr-3-5-dev-iris-1 cat /sys/fs/cgroup/cpu.max`.
  - Copy each changed file in with `docker compose -f docker-compose.yml -p ocr-3-5-dev cp <file> iris:/opt/ocurush/<path>`, then run `Do $SYSTEM.OBJ.Load("<path>","ck")` in `iris session IRIS -U SC`. In a session, use `$System.Status.IsOK(sc)`.
- (loop) One class per call among `Reset`, `World`, `WarmUp`, `Installer`, `Clock`, `Boundary`, `ProductMemberMap`, `Gateway`, `ResetRegistry` and `WebApps`:

  ```
  OCR_UNIT_STACK=ocr-3-5-dev OCR_UNIT_CLASSES='<class>' bash ci/unit-test.sh > <scratch>/impl-3-5/<class>.txt 2>&1
  ```

  Print the exit code and the `unit:` counts line only.
- (once) Task 1 (b), and Task 7 (fresh stacks; one gate per call). For each run `<n>`:
  1. `bash ci/stack.sh down ocr-3-5-cg`;
  2. `OCR_STACK_CPUS=<2|0.75> bash ci/stack.sh up 3-5 cg`;
  3. `OCR_CONTENT_GATE_TIMEOUT=140 bash ci/content-gate.sh ocr-3-5-cg fixture-3day > <scratch>/impl-3-5/cg-<cpus>-<n>.txt 2>&1; echo rc=$?`;
  4. print the maxima:
     - on a pass, `jq -c '.timings | [.advanceToReady.max, .clickToApplied.max, .reset.max]' content/fixture-3day/playthrough.json`;
     - on a fail, `grep -oE 'timing [a-zA-Z]+ reached [0-9.]+' <file>`;
  5. if `jq -S 'del(.timings)'` of the file equals that of `git show HEAD:content/fixture-3day/playthrough.json`, run `git checkout -- content/fixture-3day/playthrough.json`.

  Expected: AC 4. After the last run, `bash ci/stack.sh down ocr-3-5-cg`.
- (once) Unit gate on a fresh `ocr-3-5-f1` (`bash ci/stack.sh up 3-5 f1`, no cap). One call per batch, with output to the scratchpad, printing the exit code and counts only. Split any call that passes 140 s.
  - Batches:
    - `AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild WeatherRule HumidityRule LaterRule BoardRule BoardContract`
    - `CustomCubes CustomObjects Gateway`
    - `Generator Installer Issues Kit ProductMemberMap`
    - `Production ResetRegistry SeasonActivation ServiceUser`
    - `WebApps WorldLock WorldPlan WorldRule`
    - `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule EngineLog`
    - `LaterNotCarried LaterRoles`
    - `BoardClose BoardRoles PlayThroughBoardFault`
  - Each class alone: `Scene`, `SceneFinal`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`, `PlayThrough`, `PlayThroughFault`, `HumidityScene`, `HumidityCap`, `WeatherAhead`, `WeatherGuard`, `Weather`, `Advance`, `Routes`, `NextLot`, `ExpiryScene`, `Reset`, `World`, `Choice`, `ChoiceApplied`, `ChoiceAgain`, `ChoiceStale`, `PlayThroughRun`, `AdvanceRepair`, `SupplierOnTime`, `Slip`, `SupplierScene`, `SupplierSceneGames`, `BusiestDay`, `WarmUp`.
  - Per method:
    - `LaterScene` (4), `SupplierOnTimeGame` (4) and `BoardScene` (2), with:

      ```
      printf 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"\nDo ##class(%%UnitTest.Manager).RunTest("Test:OcuRush.Test.<Class>:<Method>","/noload/nodelete/run")\nHalt\n' | docker compose -f docker-compose.yml -p <stack> exec -T iris iris session IRIS -U SC > <scratch>/impl-3-5/<Class>-<Method>.txt 2>&1
      ```

    - Then print `grep -c 'All PASSED'` of the file.
  - Expected: every call passes; 568 declared, and 568 run counting the per-method runs. Record each call's seconds.
- (once) Hermeticity on `f1` before it is removed:
  - run `WarmUp`, `Reset:TestAResetRestoresTheTrucksAndLotsWithoutAPatch`, `World:TestARestoredShipmentIsInTransitAgain` and `Installer:TestStepOrder` alone, in that order and then in reverse;
  - expected: pass, `Unclean()` "", weather mode `recorded`;
  - then `bash ci/stack.sh down ocr-3-5-f1`.
- (once) Shell suites with no `ocr-*` project up. One file per call: `bash tests/ci/<name>.test.sh > <scratch>/impl-3-5/shell-<name>.txt 2>&1; echo rc=$?` for each `tests/ci/*.test.sh`. Expected: exit 0 each. Record the seconds; a file past 150 s is recorded, not re-submitted.
- (once) Install timing: `bash ci/install-test.sh > <scratch>/impl-3-5/install-test.txt 2>&1; echo rc=$?`. Print the `elapsed=` and `season:` lines and the `Warm:` line's seconds. Expected: exit 0, and elapsed recorded against AD-17's 180 s (F5).
- (once) Mutations (Rule 19), loaded on `ocr-3-5-dev` from a scratchpad copy, never by editing the repository. Afterwards reload the repository file, and confirm `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC 2:
    - `RestoreTable` sends trucks through `PatchRecord` again → `Reset:TestAResetRestoresTheTrucksAndLotsWithoutAPatch` red;
    - `RestoreShipment` leaves `updatedEta` → `World:TestARestoredShipmentIsInTransitAgain` red;
    - `RestoreShipment` without its letter line → `Gateway` red.
  - AC 3:
    - `STEPS` without `StepWarm` → `Installer:TestStepOrder` red;
    - `StepWarm` without `PlayThrough.Reset` → `WarmUp` red;
    - an image built without `StepWarm` (a scratch copy of the tree, built as `ocr-3-5-mut`) → the 0.75-CPU gate's first click > 1 s (the plan measured 1.24-1.48 s cold).
  - AC 4: `Reset.Execute` with `Hang 2.1` → the content gate fails, "The timing reset reached".
  - AC 6: `stack.sh` without the `OCR_STACK_CPUS` check → `stack.test.sh` red; the workflow without the CPU step → `workflow.test.sh` red.
- (once, **the lead**, after the story's commit; stages never push) Push `ci-check/epic3-amd64` at the story's commit. Read the run's content-gate lines with `gh run view <id> --log`, printing only the `content-gate:` result lines, the CPU line and `timings.*.max`. Two consecutive runs must pass (AC 7). Record each maximum against the targets (2 s, 0.5 s, 1 s) and the limits (4 s, 1 s, 2 s) in the cycle log and the DW-121, DW-85 and DW-124 trailers.

**Manual checks:**
- `git diff` touches none of these:
  - the spine, `epics.md`;
  - `Product/Security.cls`, `Engine/ResetRegistry.cls`, `Install/ProductionItems.cls`, `Install/KpiDefinitions.cls`;
  - `docs/api.md`, `tests/contract/`;
  - `PlayThrough`'s targets and `LIMITFACTOR`.

  `PlayThrough`'s poll parameters change only under F3/F4.
- No non-ASCII character in code. The `Warm:` line matches R-2 exactly.
- At the end, `ci/stack.sh names` lists no `ocr-3-5-*` project, and `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-3-5-*`.

### Implement stage record (2026-12-07)

Run from the repository root at HEAD `4c48f06`; no commit, push or CI read. Stacks named `ocr-3-5-*` only (`cg`, `dev`, `f1`, `mut`), at most two at once, all removed.

**Measured (implement stage), Task 1.** Maxima as advanceToReady / clickToApplied / reset, in seconds, one fresh gate each, before any change:
- `OCR_STACK_CPUS=2`: 2.119 / 0.605 / 0.944 (plan: 2.434-2.461, 0.550-0.581, 0.853-0.975). Passed.
- `OCR_STACK_CPUS=0.75`: 3.181 / 1.534 / 3.207 (plan: 3.098-3.208, 1.381-1.576, 2.815-3.192). Failed on click and reset, as the runner did. The proxy is calibrated.
- (a) `ci/stack.sh` prints `cpus=2 cpu.max=200000 100000` and `cpus=0.75 cpu.max=75000 100000`.
- (c) The install log of a fresh build: the `Production:` line ends "running production updated", so the production runs before `StepActivateSeason`; `StepWarm` starts nothing.
- (d) After day 1 on `ocr-3-5-dev`, `POST /game` over HTTP as the unprivileged web user answered 200 in 0.19 s with 89 trucks landed. No grant was added: `Product/Security.cls` is unchanged, and `WebApps` (15 of 15), `Routes` (21) and `BoardRoles` (2) pass.

**U-69 condition 1, sign-in reuse, measured first (`ScratchProbe.Probe`, a scratch class loaded on a throwaway stack, never in the repository).** 100 GETs of the suppliers list as the service user, twice:
- a new request each call, Basic each time: 6.2 and 6.8 ms;
- one request object kept, Basic each time (keep-alive): 5.7 and 6.1 ms;
- no credentials: 401 in 0.5 ms;
- the first answer carried no session cookie, and later calls with the credentials removed answered 401 (0 of 100).

The `/api/SC/*` web applications have `UseCookies` 2 and password authentication only. So no session or token is reusable through the gateway, keep-alive saves about 0.6 ms of a 6 ms call (about 0.1 s of 190 calls), and any other scheme changes the application's authentication, which is a security-posture item. Sign-in reuse alone cannot bring the reset inside 1.6 s, so R-1's SQL restore stays and condition 2 applies: AC 2's test also compares the cubes' figures (see Tests). AD-1 (e)'s amendment is used.

**Task 3, `WORKERS`, `OCR_STACK_CPUS=2`, a reset after a full game, maxima per gate (three resets each):** four workers 0.359, 0.338, 0.335; two workers 0.360, 0.354. Four kept (`Reset.WORKERS` unchanged).

**Task 7, local proof (fresh stacks, one gate each).** advanceToReady / clickToApplied / reset maxima, against the targets (2 s, 0.5 s, 1 s) and the limits (4 s, 1 s, 2 s):

| Stack | Run | advanceToReady | clickToApplied | reset |
| --- | --- | --- | --- | --- |
| 2 CPUs | 1 | 2.480 | 0.350 | 0.359 |
| 2 CPUs | 2 | 2.208 | 0.337 | 0.344 |
| 0.75 CPU | 1 | 3.099 | 0.698 | 1.105 |
| 0.75 CPU | 2 | 3.116 | 0.800 | 1.291 |
| 0.75 CPU | 3 | 3.081 | 0.693 | 1.099 |

- AC 4: 2 of 2 and 3 of 3 pass; at 0.75 CPU all three runs are within the proxy goals (click at most 0.85 s, reset at most 1.6 s, advance at most 3.4 s).
- Against the targets: advance misses 2 s everywhere (P-1: the product's analysis queue); click is within 0.5 s only at 2 CPUs; reset is within 1 s at 2 CPUs and over it by 0.1 to 0.29 s at 0.75 CPU. Every maximum is inside its limit.
- Per `OCR_STACK_CPUS`, maxima over the runs: 2 CPUs 2.480 / 0.350 / 0.359; 0.75 CPU 3.116 / 0.800 / 1.291.
- First click before and after R-2 (0.75 CPU, the gate's maximum, which is the first click): 1.534 s before, 0.693 to 0.800 s after.
- No fallback F1 to F5 applied. R-3 was not used: `PlayThrough`'s `POLLSECONDS` and `CHOICEPOLL` are unchanged.
- `git diff` shows `PlayThrough.cls`, `ADVANCETARGET`, `CLICKTARGET`, `RESETTARGET` and `LIMITFACTOR` unchanged. `content/fixture-3day/playthrough.json` was restored with `git checkout` after each pass (only `.timings` differed).

**Install timing (`ci/install-test.sh`, exit 0):** elapsed 88 s against AD-17's 180 s (the script's limit is 360 s); activation 6.5 s; the `Warm:` line read 15.7, 20.3 and 37.1 s over three runs on this Mac; first-install `Game: new game, run 1`.

**Unit gate (fresh `ocr-3-5-f1`, no cap):** 568 declared, 568 run counting the per-method runs, all passed. Seconds per call: batch 1 69; batch 2 101; batch 3 21; batch 4 12; batch 5 16; batch 6 86; batch 7 55; batch 8 44; `Scene` 63; `SceneFinal` 99; `SceneResponse` 65; `ChoiceConfirmed` 62; `ChoiceRepaired` 122; `PlayThrough` 65; `PlayThroughFault` 123; `HumidityScene` 68; `HumidityCap` 18; `WeatherAhead` 71; `WeatherGuard` 15; `Weather` 24; `Advance` 53; `Routes` 77; `NextLot` 51; `ExpiryScene` 48; `Reset` 35; `World` 19; `Choice` 89; `ChoiceApplied` 33; `ChoiceAgain` 82; `ChoiceStale` 68; `PlayThroughRun` 76; `AdvanceRepair` 3; `SupplierOnTime` 5; `Slip` 8; `SupplierScene` 74; `SupplierSceneGames` 49; `BusiestDay` 11; `WarmUp` 13; `LaterScene` per method 45, 45, 8, 53; `SupplierOnTimeGame` per method 58, 32, 27, 1; `BoardScene` per method 15, 12. Hermeticity: `WarmUp`, `Reset:TestAResetRestoresTheTrucksAndLotsWithoutAPatch`, `World:TestARestoredShipmentIsInTransitAgain` and `Installer:TestStepOrder` pass alone, in that order and in reverse; afterwards `Unclean()` is "" and the weather mode is `recorded`.

**Shell suites (no `ocr-*` project up; exit 0 each):** `api-docs` 24 ok (0 s), `build` 19 (30 s), `content-gate` 39 (11 s), `gate` 8 (0 s), `repo` 46 (1 s), `stack` 59 (153 s, past 150 s, recorded), `unit-test` 13 (1 s), `workflow` 33 (1 s).

**Tests.** +2 declared (566 to 568): `Test/WarmUp.cls` (new, one test) and `World:TestARestoredShipmentIsInTransitAgain`. `Reset:TestAResetPatchesOnlyTheTrucksTheGameLanded` is renamed `TestAResetRestoresTheTrucksAndLotsWithoutAPatch` and asserts, through `ResetDouble`: 0 PATCH and 0 DELETE at day 0; after day 1, 0 PATCH on trucks and on lots, DELETE rows equal to the game rows the registry tables held, 110 trucks `Shipped`, the starting fingerprint; and (U-69 condition 2) after three days and a game row in every registry table, the cubes' figures (each supplier's on-time share, the next lot of each part on day zero, the humidity and expiry KPI values, the size of each of our cubes) differ from the start's and equal it after the reset. Changed with no count change: `World:TestTheWorldWritesRefuseWhatTheyShouldNot` (the restore's refusals) and `TestNoProductReadRunsUnderTheLock` (nine writes), `ProductMemberMap` (80 methods), `Installer:TestStepOrder`, `Clock` (allowlist), `GameCase.RemoveEngineLogRows` (now `Engine.Log.RemoveAfter`), `stack.test.sh`, `workflow.test.sh`, `ci/install-test.sh`.

**Mutations (Rule 19).** Each loaded on `ocr-3-5-dev` (or a scratchpad copy of the tree) and reverted; `git status --short` and `git diff --stat` were identical before and after:
- mutation: `RestoreBySQL` leaves a truck to `PatchRecord` (the trucks patched through the data API again) -> `Reset:TestAResetRestoresTheTrucksAndLotsWithoutAPatch` red.
- mutation: `RestoreShipment` without `updatedEta = NULL` -> `World:TestARestoredShipmentIsInTransitAgain` red.
- mutation: `RestoreShipment` without its `Exception (e)` line -> `Boundary:TestRealTreeHasNoFindings` red (the letter test is `Boundary`'s; `Gateway` stays green).
- mutation: `Reset.Execute` syncs only the ledger cube -> `Reset:TestAResetRestoresTheTrucksAndLotsWithoutAPatch` red (cube figures); with no cube sync at all, red too.
- mutation: `STEPS` without `StepWarm` -> `Installer:TestStepOrder` red.
- mutation: `StepWarm` without `PlayThrough.Reset` -> `WarmUp:TestTheWarmUpPlaysAGameAndLeavesTheStart` red.
- mutation: `StepWarm` without `RestoreRun` -> `WarmUp:TestTheWarmUpPlaysAGameAndLeavesTheStart` red.
- mutation: `StepWarm` without removing its call log and engine log rows -> `WarmUp:TestTheWarmUpPlaysAGameAndLeavesTheStart` red.
- mutation: an image built from a scratchpad copy of the tree without `StepWarm` (`ocr-3-5-mut`, 0.75 CPU) -> the content gate fails, "The timing clickToApplied reached 1.929".
- mutation: `Reset.Execute` with `Hang 2.1` -> the content gate fails, "The timing reset reached 2.452".
- mutation: `stack.sh` without the `OCR_STACK_CPUS` check (scratchpad copy) -> `stack.test.sh` red (5 refusals).
- mutation: the workflow without the CPU step (scratchpad copy) -> `workflow.test.sh` red (the steps check).

**Deviations and notes for the lead.**
- *Run numbers (U-70 over the plan's 3, 6, 9).* Owner condition U-70 says the first game after an install reads as game 1, and scene ids and the API's `run` carry the run number. So `StepWarm` sets `^OcuRush.Run` back to its value before the warm-up (`Reset.RestoreRun`, new, refuses a higher number and a reset in progress) and `ci/install-test.sh` keeps run 1, 2 and 3 for the three installs; the `Warm:` line prints the warm-up's own last run (run 2, 3 and 4 on the three installs). AD-5 says nothing else changes `^OcuRush.Run`: the spine needs the sentence (Rule 20, the lead's). `WarmUp`'s test asserts the run is unchanged and the line's run is two above it.
- *Nothing of the warm-up is visible (U-70).* `StepWarm` also deletes the call log rows and engine log rows written after its start (`CallLog.RemoveAfter`, `Engine.Log.RemoveAfter`), only when the warm-up passed. `ci/install-test.sh` reads, after a fresh install, 0 engine log rows, 0 call log rows above run 1 or day 0, an empty store but the first game's forecast row (run 1) and the starting fingerprint. The run number is shown by `POST /game`, `POST /day/advance`, `POST /scenes/.../choice` and in the uids; `docs/api.md` and `tests/contract/state-shape.json` are unchanged and still true.
- *Stale install-test expectation fixed.* `ci/install-test.sh` expected `Snapshot: taken ... (SC_Data.ProductInventory 120 rows)`; since Story 3.1 the line also lists `SC_Data.SupplyShipment 110 rows`, so the script failed at HEAD before my change. Both checks now name both tables.
- *Test-runner discipline slip.* Once, four unit calls (batches 3 to 6) and once two (batch 6 and 7) were sent in one message and ran concurrently; all passed, and every one of them was re-run alone afterwards (the figures above are the re-runs).
- *Empty cap.* `ci/stack.sh` treats an empty `OCR_STACK_CPUS` as unset.


### Review pass additions (2026-12-07)

- Patches: `StepWarm` checks `RestoreRun`'s status; `RestoreRow` refuses an unknown action; `ci/stack.sh` prints a line for each cap failure; `World` test asserts the guards' own text; `Reset:TestAResetStopsWhenARestoreWritesNoRow` added. **Declared tests: 569 (568 + 1)**, and 569 ran in the re-run unit gate on a fresh `ocr-3-5-f1` (batches 94, 32, 60, 46, 32, 58, 4, 6; classes 17, 8, 18, 4, 47, 9, 25, 13, 40, 22, 12, 5, 2, 2, 3; per method 10). Seconds per call: batch 1 about 70; batch 2 101; batch 3 23; batch 4 13; batch 5 16; batch 6 87; batch 7 55; batch 8 42; `Scene SceneResponse` 129; `SceneFinal` 98; `ChoiceConfirmed HumidityCap WeatherGuard Weather` 124; `ChoiceRepaired` 125; `PlayThrough Reset World` 108; `PlayThroughFault` 120; `HumidityScene ChoiceApplied AdvanceRepair SupplierOnTime Slip BusiestDay` 131; `WeatherAhead ExpiryScene` 124; `Advance NextLot WarmUp` 119; `Routes SupplierSceneGames` 118; `Choice` 89; `ChoiceAgain` 88; `ChoiceStale` 67; `PlayThroughRun` 107; `SupplierScene` 73; per-method `LaterScene` and `SupplierOnTimeGame`, `BoardScene` 99, 112 and 84 for the three calls.
- Hermeticity on a fresh `f1`: `WarmUp`, both reset tests, `World:TestARestoredShipmentIsInTransitAgain` and `Installer:TestStepOrder` pass alone forward and in reverse; afterwards `Unclean()` is "" and the weather mode is `recorded`.
- Shell suites (no `ocr-*` project up), exit 0 each: `api-docs`, `build` (30 s), `content-gate`, `gate`, `repo`, `stack` (59 ok, 92 s), `unit-test`, `workflow`. `ci/install-test.sh` exit 0, elapsed 68 s (AD-17: 180 s).
- Content gate after the patches, `OCR_STACK_CPUS=0.75`, five fresh stacks, maxima advanceToReady / clickToApplied / reset: **fail** 2.614 / 2.485 / 0.747 (one click of 18 over the 1 s limit; the only miss in eight local runs at this cap); then 2.570 / 0.399 / 0.664; one pass (maxima not read); 2.577 / 0.386 / 0.807; 2.576 / 0.486 / 0.816. Limits 4 / 1 / 2 s; targets 2 / 0.5 / 1 s. `content/fixture-3day/playthrough.json` restored with `git checkout` each time (timing-only differences).
- mutation: `RestoreShipment` without its two guards -> `World:TestARestoredShipmentIsInTransitAgain` red.
- mutation: `PutBack` drops the SQL restore's status -> `Reset:TestAResetStopsWhenARestoreWritesNoRow` red.
- mutation: `ci/stack.sh` without the `docker update --cpus` call -> `tests/ci/stack.test.sh` red ("the cpus line of the capped up").
- Tree byte-identical after each mutation (the repository file or scratchpad backup copied back).

### Code review (2026-12-07)

**QA's mutation lines.** The review recorded these from QA's return and confirmed each by reading the test. Those marked "re-run" were demonstrated again on `ocr-3-5-cr-dev`.
- mutation: `RestoreBySQL` without the `updatedEta` or the `actualTimeOfArrival` null check -> `Reset:TestARowTheSQLRestoreCannotTakeIsPatchedThroughTheDataAPI` red (QA).
- mutation: `PutBack` ignores the SQL restore's status -> `Reset:TestAResetStopsWhenALotNoLongerHoldsTheListedQuantity` red (QA).
- mutation: a worker's delete reports OK -> `Reset:TestAResetStopsWhenADeleteFailsInAWorker` red (QA).
- mutation: `StepWarm` without its error return, or without `Recorded(0)` on the fault path -> `WarmUp:TestAFaultInTheWarmUpFailsTheStepAndGivesTheModeBack` red (QA).
- mutation: `StepWarm` without `CallLog.RemoveAfter`, `RestoreRun` or the closing `PlayThrough.Reset` -> `WarmUp:TestTheWarmUpPlaysAGameAndLeavesTheStart` red (QA).
- mutation: `StepWarm` without `Engine.Log.RemoveAfter` -> `WarmUp:TestTheWarmUpRemovesTheEngineLogRowsItsWindowHolds` red (QA; re-run after the review's change to the test).
- mutation: the sync at `Reset.Execute`'s call without the humidity cube, the event cube or the product-cube sync -> `Reset:TestAResetRestoresTheTrucksAndLotsWithoutAPatch` red (QA).
- mutation: `Engine.Log.RemoveAfter` without its counter reset -> `EngineLog:TestRemoveAfterGivesTheIdsBack` red (QA; re-run; DW-147).
- mutation: `ci/stack.sh` clears `STARTED` before the cap block -> 4 checks of `tests/ci/stack-cap.test.sh` red (QA; re-run before and after the review's changes; DW-148).
- mutation: `StepWarm` without `Recorded(1)` -> `WarmUp:TestTheWarmUpPlaysRecordedWhateverModeIsStored` red (QA; re-run; DW-146).
  - The stored mode is `live` at `http://127.0.0.1:1/forecast/hourly`.
  - A live fetch reads only the stored address, and only `Installer.StepWeather` reaches `api.weather.gov`. After the run the stored mode read `recorded`, with no address.
- Correction: the implement stage's line "`StepWarm` without removing its call log and engine log rows -> `WarmUp:TestTheWarmUpPlaysAGameAndLeavesTheStart` red" holds for the call log only. A recorded game writes no engine log row, so the engine log's removal is pinned by `TestTheWarmUpRemovesTheEngineLogRowsItsWindowHolds`.

**The review's mutation lines** (`ocr-3-5-cr-dev`; each loaded from a scratchpad copy and reverted, tree unchanged):
- mutation: `RestoreRun` without the check against the current run -> `Reset:TestTheRunGoesBackOnlyToAnEarlierRunAndNeverDuringAReset` red.
- mutation: `RestoreRun` without the reset-in-progress check -> the same test red.
- mutation: `RestoreBySQL` leaves every lot to `PatchRecord` -> `Reset:TestAResetRestoresTheTrucksAndLotsWithoutAPatch` red (AC 2, the lot clause).
- mutation: `RestoreTable` queues no delete -> the same test red (AC 2, the DELETE clause).
- mutation: `SyncCubes` itself skips `OcuRushHumidityCube` -> the same test red (U-69 (2); the site QA's line did not cover).
- AC 5 (the gates stay green) and AC 7 (amd64): Rule 19 n/a. AC 5 is a gate run, and AC 7 is the lead's runs.

**Runs on the final tree.**
- **Unit gate** on a fresh `ocr-3-5-cr-f1`: 577 declared (QA's 576 plus 1) and 577 passed.
  - `SupplierScene` ran first, in run 1, the run the warm-up played: 3 of 3 passed.
  - `SeasonActivation` failed 6 of 15 on its first run. In its reload test, `ActivateSeason` got an HTTP 500 from the product's data API on the season's demand plan row, and the later tests then found the row gone. It passed 15 of 15 when re-run alone right after.
  - Seconds per call: the longest were `PlayThroughFault` 127, `ChoiceRepaired` 121, `B2` 101 and `SceneFinal` 98. `WarmUp` took 40.
- **Shell suites** (`ci/gate.sh shell`, no `ocr-*` project up): PASS, 9 suites in 198 s. Among them `stack-cap` 14 ok and `stack` 64 ok.
- **`ci/install-test.sh`**: exit 0.
  - elapsed 71 s (AD-17: 180 s);
  - activation 6.5 s;
  - `Warm:` 18.1 s, run 2;
  - `Game:` run 1;
  - nothing of the warm-up left.
- **Content gates** on fresh stacks with `OCR_STACK_CPUS=0.75`, one gate each. Maxima are advanceToReady / clickToApplied / reset; the targets are 2 / 0.5 / 1 s and the limits 4 / 1 / 2 s.
  - `ocr-3-5-cr1-dev`: PASS 2.718 / 0.440 / 0.818.
  - `ocr-3-5-cr2-dev`: PASS 2.514 / 0.400 / 0.752.
  - `content/fixture-3day/playthrough.json` was restored with `git checkout` both times; only `.timings` differed.
- **Stacks**: every `ocr-3-5-cr*` stack was removed. Nothing named `ocr-3-5-*` remains.


### AC 7, the amd64 proof (lead, 2026-12-07)

The story's commit `214a3a4` was pushed to `ci-check/epic3-amd64`; the workflow `amd64-install.yml` ran twice in a row on a 2-vCPU GitHub runner (run 47928822231, attempts 1 and 2). Both content gates passed. Maxima advanceToReady / clickToApplied / reset, against the targets (2 s, 0.5 s, 1 s) and the limits (4 s, 1 s, 2 s):

| Attempt | advanceToReady | clickToApplied | reset |
| --- | --- | --- | --- |
| 1 | 2.592 | 0.442 | 0.667 |
| 2 | 2.540 | 0.478 | 0.663 |

Before this story the same workflow read 2.658 / 1.351 / 1.768 and 3.288 / 1.516 / 2.333 (run 47865473391). The click and reset targets are met on the runner; the advance target is not (P-1, Story 6.2).

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** The reset restores the registry's truck and lot columns by SQL (`Product.World.RestoreShipment` new, `SetLotQuantity` reused) and sends only its deletes and any non-restorable patch to the data API, in parallel (`PatchBack` and `RestoreRow` take an action). The install plays one warm-up game in recorded weather (`Installer.StepWarm`), then a new game at the starting fingerprint, and leaves nothing of it: the run number goes back to its pre-warm value (`Reset.RestoreRun`), and the call-log and engine-log rows are removed (`CallLog`, `Log` `LastId`/`RemoveAfter`). `ci/stack.sh` caps CPUs with `OCR_STACK_CPUS`, and the workflow prints the runner's CPUs. Sign-in reuse was measured first (U-69): the API issues no session, keep-alive saves 0.6 ms of 6 ms, so the SQL restore stays. No grant, target or limit changed.

**Files changed.**
- `src/OcuRush/Engine/Reset.cls`: SQL restore (`PutBack`, `RestoreBySQL`), parallel deletes, `RestoreRun`.
- `src/OcuRush/Product/World.cls`: `RestoreShipment`.
- `src/OcuRush/Install/Installer.cls`: `StepWarm`, `STEPS`.
- `src/OcuRush/Engine/Log.cls`, `src/OcuRush/Store/CallLog.cls`: `LastId`, `RemoveAfter`.
- `ci/stack.sh`, `tests/ci/stack.test.sh`, `.github/workflows/amd64-install.yml`, `tests/ci/workflow.test.sh`, `ci/install-test.sh`, `docs/handoff/platform-facts.md`.
- Tests: `Test/Reset.cls`, `Test/World.cls`, `Test/WarmUp.cls` (new), `Test/Installer.cls`, `Test/Clock.cls`, `Test/GameCase.cls`, `Test/ProductMemberMap.cls`.

**Review.** Patches applied: 5 (3 medium, 2 low). Deferred: 4 (in frontmatter). Rejected: 14, with reasons in the triage log. Follow-up review recommended: false.

**Verification.** Unit gate 569 declared and 569 run (568 plus the review pass's one test), all green; every shell suite and `ci/install-test.sh` green; mutations recorded in `## Verification`. At 0.75 CPU, 7 of 8 local gates passed; the miss is one 2.485 s click (deferred, with figures).

**Residual risks and notes for the lead.**
- One of eight 0.75-CPU local gates failed on a single click (2.485 s, limit 1 s); the others stayed within the proxy goals except that run. The amd64 runs may meet the same outlier. Cause not isolated.
- Deviation from the plan, per U-70: the run number is restored after the warm-up, so a fresh install reads run 1, 2, 3 on three installs (the plan said 3, 6, 9); the `Warm:` line prints the warm-up's own last run. AD-5 needs one sentence: the installer's warm-up sets `^OcuRush.Run` back (Rule 20, the lead).
- AD-1 (e) amendment is used (SQL restore), no grant. Declared tests 569, not 568.
- The amd64 runs, the DW-121, DW-85, DW-124 trailers and P-1 are the lead's.
