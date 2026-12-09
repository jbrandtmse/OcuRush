---
title: 'Story 4.0b: Product guards, the handoff facts and repo-relative paths'
type: 'chore'
created: '2026-12-07'
status: 'done'
baseline_revision: '3082b2c66305f87086e1e55214fff86bd17a4c9d'
baseline_commit: '3082b2c66305f87086e1e55214fff86bd17a4c9d'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
  - '{project-root}/docs/handoff/platform-facts.md'
warnings: [oversized, multiple-goals]
deferred:
  - summary: >-
      The listing branches of IssueKpiProblems ("has no listing", "its listing does not open") have no negative fixture, so a mutation that removes either check keeps CustomCubes:TestEveryIssueKpiNamesACubeWithAListing green.
    evidence: |-
      All 8 product cubes have a listing, so no live cube without one exists (Design Notes decision 3). A negative fixture needs a scratch cube class compiled in the test and removed in its cleanup, which is larger than a fix-pack item and touches shared instance state.
    location: >-
      src/OcuRush/Test/CustomCubes.cls IssueKpiProblems
    severity: medium
  - summary: >-
      SeasonActivation failed once in its fresh-stack gate batch 3 (Production, ResetRegistry, SeasonActivation, ServiceUser): SeasonActivation reported 0 season rows where the generator wrote 1, and the cascade left another season active on that stack. Three reruns of the same order on a new fresh stack passed (46 of 46).
    evidence: |-
      The first f1 stack was removed after the failure, so the cause was not isolated. SeasonActivation alone passed on a fresh stack and after each of the earlier batches. No file it reads changed in this story. It may depend on a timing-sensitive step (the minute task or a cube sync) in the first run of a new stack (inference).
    location: >-
      src/OcuRush/Test/SeasonActivation.cls
    severity: medium (unverified)
---

<intent-contract>

## Intent

**Problem:** Six small findings from Epic 3 are still open (ledger DW-139 to DW-144):
- the test class `SupplierOnTimeGame` takes about 151 s, over the 140 s per-class budget;
- no test checks that every issue KPI names a cube that exists and has a listing. A bad issue KPI silently stops the product's minute task (public tracker issue 39);
- no test refuses a custom object named like a built-in object (tracker issue 47);
- `docs/handoff/platform-facts.md` lacks five public tracker facts;
- `docs/api.md`'s `result` bullet counts the board's `today` among the result's figures, but the result has no `today`;
- 29 committed specs carry the owner's local home-directory path, and nothing stops the next one.

**Approach:**
- Split the test class three ways, keeping every method and assertion byte for byte.
- Add two read-only guard tests by extending the existing validators.
- Write the five facts, each labeled as measured or taken from the tracker.
- Reword one public sentence (lead's ruling R-1).
- Add `ci/local-paths.sh`, run by a new `ci/gate.sh paths` suite and pinned by a shell test. Rewrite the 29 specs forward. Only the path goes; history is not rewritten.

## Boundaries & Constraints

**Always:**
- Only tests, docs, `ci/` and the 29 specs change. No non-test source under `src/OcuRush/` changes, so `engineHash` holds and the committed `content/fixture-3day/playthrough.json` is kept as it is.
- Every moved test method and helper keeps its body byte for byte. Only class doc comments may be rewritten.
- The new tests are read-only on the product and reach it only through `OcuRush.Product.Gateway` (AD-1). They run on recorded weather (`GameCase`/`ScratchCase` as today).
- `ci/local-paths.sh` never prints the text it matched, only `<file>:<line>`, because a CI log is public.
- Every committed file is public: US spelling, no other contest entry or entrant, no reference source pasted, and no real home-directory path anywhere, this spec and the new test fixtures included. Fixture paths are built at run time.
- Comments state the contract (Rule 14).

**Never:**
- No change to `src/OcuRush/` outside `src/OcuRush/Test/`. No change to the spine, `epics.md`, `_bmad/`, `.claude/` or any agent instruction file.
- Four lead-owned files are not edited by this story: `_bmad-output/implementation-artifacts/cycle-log-epic-3.md`, `deferred-work.md`, `unattended-inbox-snapshot.md` and `_bmad-output/planning-artifacts/epics.md`.
- No history rewrite, force-push or `git filter-*`.
- No new grant, no stored data, no AD amendment. No change to NFR1's targets or the gate's limits.
- No public text beyond R-1's sentence.
- No page work (4.1 to 4.5).
- No `rm` of a computed path (Rule 22).

## I/O & Edge-Case Matrix

`ci/local-paths.sh [<rev>]`, run on the tracked files of the repository that holds the script.

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| A real macOS path | A tracked file line holds `/Users/` + a name segment + `/`, for example a working directory | `local-paths: <file>:<line>` for each, then `local-paths: <n> absolute home-directory path(s) in tracked files`. The name is never printed. | Exit 1 |
| A real Linux path | `/home/` + a name segment + `/` | As above | Exit 1 |
| Clean tree | No match | `local-paths: no absolute home-directory path in tracked files` | Exit 0 |
| Pattern text | Bare `/Users/`, `` `/Users/` ``, `/Users/<name>/`, `/Users/_paths;...` | Not matched: the segment must be one or more of `A-Z a-z 0-9 . _ -` followed by `/` | Exit 0 |
| The image's account | `/home/irisowner/...` (the container's own service account) | Let through, exactly this one segment | Exit 0 |
| Other let-throughs | Lower-case `/users/x/` (URL paths), `/Users/name` with no trailing `/`, `C:\Users\...`, `~/...`, `$HOME/...`, `/private/tmp/...`, binary files (`git grep -I`) | Not matched (stated in the script header) | Exit 0 |
| Untracked or uncommitted | An untracked file with a path; a tracked file edited in the working tree to add one | The untracked file is ignored. The edited file is reported in the default mode. With `<rev>` only that commit's tree is read. | — |
| Bad input | `<rev>` unknown, or not a git repository | `local-paths: git grep failed (exit <n>)` | Exit 2 |
| Gate | `bash ci/gate.sh paths` | `PASS paths` / `FAIL paths`, with the script's lines | Gate exit status |

</intent-contract>

## Code Map

Paths are repo-relative. Lines are at HEAD `903001f70b2803647025b5cbabba422e9a0f2323`.

**DW-139: the split**
- `src/OcuRush/Test/SupplierOnTimeGame.cls` (353 lines; extends `ApiCase`):
  - parameters `DAYS` (l.17) and `LANDED` (l.20);
  - helpers `OnAfterOneTest` (l.24), `Settle` (l.31), `ShippedMap` (l.43), `PlayDay` (l.58), `SceneTexts` (l.96), `PlayGame` (l.120), `Figures` (l.158) and `AssertTable` (l.280);
  - tests:
    - T1 `TestAGameOverHttpMovesEachSuppliersFiguresAndANewGameBringsDayZeroBack` (l.175): one game, a new game, day 1 and the probe's day 2;
    - T2 `TestTwoGamesInARowLandTheSameTrucksAndGiveTheSameFigures` (l.246): two games;
    - T3 `TestTheSlipTableHoldsOverHttpInEachOfTwoGames` (l.313): two games;
    - T4 `TestAnAnswerNotBySupplierOrRefusedByTheProductIsAnErrorWithNoShares` (l.327): no game.
  - About 151 s for about 5.6 games, so about 27 s per game (inference).
- Precedent: `Test/SupplierSceneCase.cls` (`[ Abstract ]`, l.5) with `SupplierScene` and `SupplierSceneGames`. The test manager runs inherited `Test*` methods, so the shared parts go in an abstract base, never in a concrete parent.
- `Settle` callers stay as they are, since the class method is inherited: `Test/BoardRoles.cls` l.43, `Test/SupplierScene.cls` l.131, `Test/LaterScene.cls` l.313 and l.332.
- `ci/unit-test.sh` l.68 declares the count as `^Method Test*` lines in the files, so an abstract base with no test adds nothing.

**DW-140: issue KPIs and their cubes**
- `src/OcuRush/Install/KpiDefinitions.cls`: `List().kpis` holds 3 issue KPIs (`OcuRushExpiry` and `OcuRushSupplierLate` over `OcuRushEventCube`, `OcuRushHumidity` over `OcuRushHumidityCube`), each with `issueKpi` true and `deepseeKpiSpec.cube`. `ForKind` changes only `kpiConditions` (l.159).
- `src/OcuRush/Test/CustomCubes.cls`:
  - `Query` (l.88-95);
  - `ListingUids` (l.142-155) runs `DRILLTHROUGH SELECT FROM [<cube>] %FILTER ...` and `%GetListingResultSet`, asserting inline;
  - `OnBeforeAllTests` (l.16-25) needs the cubes built.
- `src/OcuRush/Product/Security.cls` `EnsureKpiListingAccess` (l.284-303) is the install-time guard: it errors on "no cube" or "no listing class" before `Installer.EnsureKpis` (l.496-525) sends a definition.
- `%DeepSee.Utils`: `%CubeExists`, `%GetCubeClass` and `%GetCubeListings(cube, .list)` (irislib `%DeepSee/Utils.cls` l.3230, 3270, 6235).
- Planning probe, read-only on the dev slot: every one of the product's 8 cubes has a compiled `<cubeClass>.Listing` class and exactly 1 listing. So no real cube without a listing exists for a fixture.

**DW-141: built-in object names**
- `src/OcuRush/Test/CustomObjects.cls`:
  - `OnBeforeAllTests` (l.32-47) reads `Gateway.Rest("GET", DataModel.#MODELPATH _ "objects")`;
  - `ListProblems(list)` (l.100-133) is the validator;
  - `TestListIsValid` (l.210-229) has the fixture pattern.
- `docs/handoff/platform-facts.md` l.57 (measured, Story 1.6): `GET /objects` lists every object, each with `isCustom`. The API path is the lower-case name plus `s`.
- Our names (`Install/CustomObjects.cls`): `RushEvent`, `RushLedger`, `HumidityReading`. The product's classes are named differently from its objects (for example `SC.Data.BOM`), so built-in names are read from the live answer, not from the class list.

**DW-142**
- `docs/handoff/platform-facts.md`:
  - the new section goes before `## Leads not yet verified on our own instance` (l.313);
  - related measured lines: l.172 (the minute task's steps, Story 2.7), l.68-75 (listing grant, Story 2.4), l.182 (in-transit categories, Story 3.1), l.228 and the spine's Product defects row (the KPI values call is read by expanding one dimension, Story 3.4b plan).
- `src/OcuRush/Test/WeatherStub.cls` l.84 runs `bin/irispython` with a standard-library script (no `import iris`).
- Python methods run in-process: `Install/Kit.cls`, `Season/Generator.cls`, `Engine/Weather.cls`.
- `git grep kpiFilter -- src` and `git grep Inactive -- src` find nothing.

**DW-143**
- `docs/api.md` l.90, the `result` bullet; the board bullet is l.83-89.
- `src/OcuRush/Test/BoardScene.cls` l.126 asserts the result's slots: `days,first,last,start,score,sales,stock,fees,purchases,share,onTime,delivered`.
- `tests/ci/api-docs.test.sh` already reads class and test files against `docs/api.md` (`DOC`, l.16).

**DW-144**
- `ci/gate.sh`:
  - the header (l.1-17);
  - `SUITES="shell unit install content"` (l.23);
  - the `suite_*` functions (l.25-80).
- `tests/ci/repo.test.sh` l.80-93 pins the suite list (`gate_lists_four_suites`) and the suite functions.
- `tests/ci/gate.test.sh`: the scratch-tree pattern (`make_tree`, `mktemp -d`, `trap cleanup`).
- `tests/ci/lib.sh`: `check`, `out_has` and `finish`.
- Measured by this plan:
  - the pattern `/(Users|home)/[A-Za-z0-9._-]+/` matches 30 tracked files;
  - 29 specs each hold exactly one `` `/Users/<name>/git/contests/contest-50/OcuRush` `` (in Verification, after the intent block): the specs of 2.0, 2.1, 2.2, 2.3, 2.4, 2.4b, 2.4c, 2.4d, 2.5, 2.5b, 2.6, 2.6b, 2.6c, 2.6d, 2.7, 3.0, 3.0b, 3.0c, 3.1, 3.1b, 3.1c, 3.2, 3.2b, 3.3, 3.3b, 3.3c, 3.4, 3.4b and 3.5;
  - `spec-1-1-...md` l.235 holds `/home/irisowner/` (a container path, let through);
  - the four lead-owned files hold only pattern text (`/Users/`, `/Users/<name>/`, `/Users/_paths;...`), which the check lets through. The check therefore passes once the 29 are rewritten, whether or not the lead edits those four.

## Tasks & Acceptance

**Execution** (in order):
1. `src/OcuRush/Test/SupplierOnTimeGameCase.cls` (new, `Extends OcuRush.Test.ApiCase [ Abstract ]`):
   - move into it `DAYS`, `LANDED` and the eight helpers, unchanged;
   - write a class doc after `SupplierSceneCase`'s, naming the three classes.

   `src/OcuRush/Test/SupplierOnTimeGame.cls` extends it and keeps T1 and T4. `src/OcuRush/Test/SupplierOnTimeGames.cls` (new) holds T2, and `src/OcuRush/Test/SupplierOnTimeSlips.cls` (new) holds T3. Each test class has its own class doc. -- AC 1.
2. `src/OcuRush/Test/CustomCubes.cls`:
   - a quiet `OpenListing(cube, filter, Output list) As %Status`, which `ListingUids` then uses (Rule 2);
   - `IssueKpiProblems(kpis As %DynamicArray) As %DynamicArray`, plain-words problems per entry:
     - "is not issue-raising" unless `issueKpi` is true;
     - "names no cube" when the cube is empty or `'%CubeExists`;
     - "has no listing" when `%GetCubeListings` gives none or no compiled `<cubeClass>.Listing` exists;
     - "its listing does not open" when the unfiltered drillthrough or `%GetListingResultSet` fails;
   - `TestEveryIssueKpiNamesACubeWithAListing`. -- AC 2.
3. `src/OcuRush/Test/CustomObjects.cls`:
   - `ListProblems(list, builtIn As %DynamicArray = "")` adds "object <name> takes the name of the product's built-in object <builtIn>" when the lower-cased names are equal;
   - `TestNoObjectTakesTheNameOfABuiltInObject`. -- AC 3.
4. `docs/handoff/platform-facts.md`: the section in Design Notes, word for word. -- AC 4.
5. `docs/api.md` l.90: R-1's sentence. `tests/ci/api-docs.test.sh`: the check and a header line. -- AC 5.
6. `ci/local-paths.sh` (new, executable), per the Matrix and its header. In `ci/gate.sh`:
   - `SUITES="shell unit install content paths"`;
   - `suite_paths() { bash "$REPO/ci/local-paths.sh"; }`;
   - a header line.

   `tests/ci/repo.test.sh`: the five suites, and the `paths` suite runs `ci/local-paths.sh`. `tests/ci/local-paths.test.sh` (new). -- AC 6.
7. The 29 specs: run this exactly once, with no other edit:

   ```
   git grep -l -E '`/Users/[A-Za-z0-9._-]+/git/contests/contest-50/OcuRush`' -- '_bmad-output/implementation-artifacts/spec-*.md' | xargs perl -pi -e 's#`/Users/[A-Za-z0-9._-]+/git/contests/contest-50/OcuRush`#the repository root#g'
   ```

   -- AC 7.
8. Gates (Verification). -- AC 8.

**Acceptance Criteria:**
- **AC 1 (DW-139).** Given the split, when each block of HEAD's `SupplierOnTimeGame.cls` that starts `Parameter ` or `Method `/`ClassMethod ` and ends at its `;` or column-1 `}` is compared with the four new files, then:
  - all 14 blocks appear byte for byte, each exactly once, and no other block exists;
  - `SupplierOnTimeGameCase` is `[ Abstract ]` and declares no `Test*` method.

  Given a fresh, uncapped gate stack, when `SupplierOnTimeGame` (2 methods), `SupplierOnTimeGames` (1) and `SupplierOnTimeSlips` (1) each run alone, then each passes, with its declared count run, and each call ends within 140 s, recorded. `BoardRoles`, `SupplierScene` and `LaterScene`, which call `Settle`, still pass. (the block compare; `ci/unit-test.sh` with `OCR_UNIT_CLASSES` set to each name)
- **AC 2 (DW-140).** Given an installed instance, when `IssueKpiProblems(KpiDefinitions.List().kpis)` runs, then:
  - it checks 3 KPIs and finds 0 problems;
  - every `deepseeKpiSpec.cube` it names is in `CustomObjects.List().cubes`.

  Given fixtures, when it checks them, then it reports each:
  - one cube `OcuRushNoSuchCube`;
  - one with no `deepseeKpiSpec`;
  - one with `issueKpi` false, whose problem text names its KPI.

  (`CustomCubes:TestEveryIssueKpiNamesACubeWithAListing`)
- **AC 3 (DW-141).** Given the product's `GET objects` answer through the gateway, when its built-in names are taken (entries whose `isCustom` is not true), then:
  - every entry carries `isCustom`;
  - there is at least one built-in name;
  - `ListProblems(CustomObjects.List(), builtIn)` reports no problem.

  Given a fixture list whose objects are named the live built-in name `B` and `$ZConvert(B, "L")`, when it is checked against the live list, then both are reported. (`CustomObjects:TestNoObjectTakesTheNameOfABuiltInObject`)
- **AC 4 (DW-142).** Given `docs/handoff/platform-facts.md`, when it is read, then:
  - it holds the section `## Public tracker facts (Story 4.0b)` word for word as Design Notes gives it;
  - it names tracker issues 49, 39, 46, 48 and 41;
  - every fact is marked "(tracker)" and/or "measured" as written there;
  - no other line of the file changed (`git diff` shows only added lines).
- **AC 5 (DW-143; R-1).** Given `docs/api.md`, when `tests/ci/api-docs.test.sh` runs, then:
  - the `result` bullet's figure names, `today` aside, equal as a set the slots `BoardScene.cls` l.126 asserts;
  - the bullet says ``without `today` ``;
  - that slot list holds no `today`.

  `git diff docs/api.md` changes that one sentence only. (`tests/ci/api-docs.test.sh`)
- **AC 6 (DW-144 check; Rule 1 integration).** Given scratch git trees holding copies of `ci/local-paths.sh` and `ci/gate.sh`, when `tests/ci/local-paths.test.sh` runs, then every Matrix row holds:
  - exit codes 1, 0 and 2 as listed;
  - the reported `<file>:<line>`;
  - the output never holds the fixture's name segment;
  - every let-through form exits 0;
  - default mode against `<rev>` mode;
  - the consumer `ci/gate.sh paths` prints `FAIL paths` on a tree with a real path and `PASS paths` on a clean one.

  `ci/gate.sh nosuch` lists `suites: shell unit install content paths`. (`tests/ci/local-paths.test.sh`, `tests/ci/repo.test.sh`)
- **AC 7 (DW-144 repo).** Given the rewrite, when each changed spec is compared with `git show HEAD:<spec>` passed through the same `perl` substitution, then all 29 are byte-identical to it. `git diff --numstat` shows exactly those 29 files, each `1	1`. `bash ci/gate.sh paths` prints `PASS paths` on the final tree. The four lead-owned files are untouched.
- **AC 8 (gates).** Given fresh stacks, when the unit gate and the shell suites run, then:
  - all pass, with 592 tests declared and run (590 + 2) in 79 test classes;
  - `git diff --name-only -- src/OcuRush` lists only `src/OcuRush/Test/` files;
  - `bash ci/gate.sh content` passes with the committed report unchanged;
  - `WebApps` passes unchanged.

### Review Findings

Code review, 2026-12-08: four layers (blind, edge, verification-gap, acceptance), full mode, on the diff from the baseline to the working tree, QA's changes included. 6 patch, 0 decision-needed, 0 defer, 16 rejected.

- [x] [Review][Patch] `ci/local-paths.sh` prints `<file>:<line>:<column>` when the git configuration sets `grep.column` (reproduced), and `tests/ci/local-paths.test.sh` then goes red with no code defect. Pin the format with `--no-column` and a check that sets `grep.column` [ci/local-paths.sh:49]
- [x] [Review][Patch] `CustomCubes`' doc comments claim more than the code does: the class "leave[s] nothing behind", a crashed run "leaves nothing behind", and `IssueKpiProblems` "writes nothing" (its drillthrough writes IRIS BI's query cache) [src/OcuRush/Test/CustomCubes.cls:1]
- [x] [Review][Patch] AC 3's fixture would lose its case check if the product's first built-in name were all lower case, and it matches problems by suffix only. Assert that the name has an upper-case letter, and match each problem's full text [src/OcuRush/Test/CustomObjects.cls:259]
- [x] [Review][Patch] `platform-facts.test.sh`'s header claims a "test method it cites" that the section does not cite, and the classes it checks are hard-coded. Take the class names from the section [tests/ci/platform-facts.test.sh:5]
- [x] [Review][Patch] `ci/local-paths.sh`'s header lets through "a lower-case URL path", but a URL path with `/home/<segment>/` matches. Say `/users/` [ci/local-paths.sh:9]
- [x] [Review][Patch] QA's two new tests are not in the both-orders hermeticity runs. Add them to the review's fresh-stack runs [## Verification]

Rejected:
- (false) The scratch cubes break "read-only on the product". They write `OcuRush.Test.*` classes and IRIS BI cubes, not the product: AD-1 governs `SC.*`, `Ens*` and `Security.*`, and this spec classes `%DeepSee` as IRIS BI. The lead's DW-164 trailer names a scratch-cube fixture as the fix, and `Boundary` makes and deletes a run-time `OcuRush.Test.Scratch*` class the same way.
- (false) The bad-listing fixture fails only because its cube is never built. Measured on `ocr-4-0b-dev`: a never-built scratch cube with a valid listing (`fieldList` `Amt`) opens, and `ScratchBadListing` fails with code 5540, its error naming the column.
- (low, wontfix-theoretical) One IRIS BI results-cache node, `^DeepSee.Cache.Results("ScratchBadListing", <query key>)`, outlives the test. `%KillCube`, `%ClearCache` and the class delete all leave it (measured). There is one key after two runs, and nothing reads it. Removing it would mean writing an IRIS BI internal global. It becomes real if a test or a product step reads that cache, or a cube named `ScratchBadListing` ships.
- (low, wontfix-theoretical) `IssueKpiProblems`' `%GetCubeListings` error and its missing-`.Listing`-class condition never decide in a test. The compiler generates `<cubeClass>.Listing` for every cube, including a cube with no listing. It becomes real if an issue KPI names a subject area, or a cube whose listing class is missing.
- (by-design, R-2) 29 commits on the pushed epic branch still hold the path, because R-2 rewrites forward only (veto U-80 is open). Whether `main`'s history carries them depends on the merge method, which is the lead's call at the merge.
- (low, spec-bound, carried) The default mode reads the working tree, and `<rev>` reads one commit. Nothing runs the check by itself. Segments with no closing slash, Windows paths and segments with a space, `@` or non-ASCII characters pass. "git grep failed" also covers a failed top-level check. All of this is the Matrix, R-2 and Decided-in-stage 5.
- (low, carried) An empty attribute, cube or built-in name, or a `GET objects` answer that is not an array, raises an error in `ListProblems` or in the test. It fails loudly, the answer's shape is measured, and our names are final.
- (low) The "listed twice" rule is case-sensitive. The three names are final and differ (Conventions, Custom objects).
- (false) There is no SELECT-grant check. `ServiceUser` (l.91, l.93) and `Issues` pin the listing grant.
- (low, spec-bound) The facts section names no tracker address, and its heading summarizes issue 39. The section is word for word from Design Notes.
- (low, theoretical) A tracked symlink's target is not scanned. The repository tracks no symlink.
- (low) The script, installed as a symlinked hook, resolves to `.git`. That is not a supported use, and it exits 2 loudly.
- (maybe-false, theoretical) A listing whose SQL fails at execute or fetch would count as opening. No such listing exists, and the guard would cover a state nobody has shown.
- (false) `TestEveryIssueKpiNamesACubeWithAListing`'s chained `definition.deepseeKpiSpec.cube` read errors when a KPI has no spec. The test still fails, loudly. No KPI names a subject area.
- (low, spec-bound) AC 1's 140 s and AC 8 have no automated check, and AC 8 says 592. The review's gate records the seconds and the total, 594 (592 plus QA's 2). A `Test*` method in the abstract base would run three times, which hides no failure.
- (low, carried) `local-paths.test.sh`'s checks share scratch trees within the file. The file makes and removes its own scratch folder, in a fixed order.

## Spec Change Log

- 2026-12-08 (lead, re-dispatch after a TOOLING block): the implement stage returned `blocked` because the host could not start a fresh stack (Docker engine stuck, host overloaded). The engine is back (load 7). The built work is in the tree, uncommitted, on baseline `3082b2c`, so the story re-enters at review (`status: in-review`) per the re-dispatch protocol: review the whole diff from `baseline_revision`, then run every `(once)` line that did not run (the full unit gate on a fresh `ocr-4-0b-*` stack, the three `SupplierOnTime*` classes alone for AC 1's 140 s bound, the hermeticity runs in both orders, `CustomObjects` after the empty-name guard, the `stack` and `stack-cap` shell suites), then finalize. No scope, AC or ruling changed.
- 2026-12-08 (lead, spec validation): added `### Lead rulings` (R-1 U-79, R-2 U-80 kept as written).

## Review Triage Log

### 2026-12-08 - Review pass
- verdicts: 32 findings (rows; duplicates across layers share a row where noted) - high 0, medium 2, low 30, false 0, maybe-false 0. Routed: patch 3, defer 1, reject 28.
- findings:
  - intent-alignment, issue-KPI guard reads the source definitions, not the stored KPIs: `[low]` `[reject]` Decided-in-stage 3 sets the scope to OcuRush's own definitions, which are what the install makes. Spec-bound.
  - intent-alignment, built-in-name guard tests the validator, not the product's refusal: `[low]` `[reject]` AC 3 states exactly this; read-only. Spec-bound.
  - intent-alignment, nothing wired to run the path check automatically: `[low]` `[reject]` R-2 (veto U-80) says the lead wires `ci/local-paths.sh <sha>` in its own tooling. Spec-bound.
  - intent-alignment, split time and the platform facts' "measured" clauses are not shown by the diff: `[low]` `[reject]` the timing is a gate run (not a diff matter), and the facts are word for word from the spec.
  - blind, a home path with no closing slash or with a name outside A-Z a-z 0-9 . _ - is not caught: `[low]` `[reject]` the Matrix names both as let-throughs and R-2 fixes the segment class.
  - blind and verification-gap, no left boundary so a relative path with a home folder name in it matches: `[low]` `[reject]` R-2 fixes the pattern; a false positive fails loudly and is fixed by renaming. No such path is tracked.
  - blind, verification-gap and edge-case, nothing but `ci/gate.sh` runs the check: `[low]` `[reject]` R-2, as above.
  - blind, IssueKpiProblems listing branches untested: `[medium]` `[defer]` see `deferred:`; verification-gap files the same root cause and a negative fixture is bigger than a fix pack.
  - blind, no check of the service user's SELECT or of Active status: `[low]` `[reject]` AC 2 defines the check; the facts text is spec-given.
  - blind, issue 47 absent from the facts section: `[low]` `[reject]` the section is word for word, five facts.
  - blind, facts' OcuRush-side claims have no guard: `[low]` `[reject]` no AC asks for one.
  - blind, twelve classes still call SupplierOnTimeGame.Settle: `[low]` `[reject]` Decided-in-stage 2 keeps them.
  - blind, api-docs second check redundant and the sed depends on one message: `[low]` `[reject]` AC 5 lists the second check; the message is unique today.
  - edge, default mode reads the working tree, not the index: `[low]` `[reject]` the Matrix says working tree.
  - edge, names with a space or non-ASCII: `[low]` `[reject]` as the blind finding.
  - edge, empty <rev> scans the working tree and a leading dash is read as an option: `[low]` `[patch]` `ci/local-paths.sh` now exits 2 with its own line for either; `local-paths.test.sh` gains a check (21 checks).
  - edge, binary attributes and submodules: `[low]` `[reject]` theoretical for this repository.
  - edge, GET objects answers a non-array: `[low]` `[reject]` wontfix-theoretical; the answer shape is measured (platform-facts).
  - edge, empty objectName raises a SUBSCRIPT error in the new line: `[low]` `[patch]` `If (tName '= "") && $Data(...)` in `ListProblems`; the empty name is still reported by the existing name rule. Not yet run on a stack (see Auto Run Result).
  - edge, a null KPI entry: `[low]` `[reject]` wontfix-theoretical.
  - edge, the test user's privilege on a cube: `[low]` `[reject]` wontfix-theoretical; the tests run as the install's own user.
  - edge, the doc comment says the table the service user reads: `[low]` `[reject]` it names what the class is, and the code checks the class.
  - edge, OpenListing has a fourth Output and a default: `[low]` `[reject]` the result must stay alive for the listing; recorded in Auto Run Result.
  - edge, claim that the check stops the next path: `[low]` `[reject]` as above (R-2).
  - verification-gap, SupplierOnTime classes and the gate have no clean evidence: `[medium]` `[reject]` not a code finding; it is the (once) gate, which this run could not finish (host).
  - verification-gap, four let-through inputs cannot fail: `[low]` `[reject]` each is a Matrix row, and a widened pattern (for example both slash kinds) turns the Windows row red.
  - verification-gap, AC 4 and AC 8 have no mutation: `[low]` `[reject]` the spec marks both n/a (document, gate runs).
  - verification-gap, a `today` listed after "without `today`:" passes: `[low]` `[patch]` `bullet_slots` now strips only the phrase, so a listed `today` changes the set; mutation: `today` added to the bullet's list -> `tests/ci/api-docs.test.sh` red (1 check).
  - verification-gap, one-off compares not committed: `[low]` `[reject]` the spec accepts them.
  - verification-gap, left boundary: duplicate of the blind finding above: `[low]` `[reject]`.
  - verification-gap, workflow wiring: duplicate: `[low]` `[reject]`.
  - verification-gap, api-docs weak check: duplicate of the patched row above.

### 2026-12-08 - Review pass 2 (re-dispatch at review, whole diff from the baseline)
- verdicts: 36 findings (rows; the intent-alignment layer reported readings and divergences, not defects, and added none) - high 0, medium 0, low 36, false 0, maybe-false 0. Routed: patch 0, defer 0, reject 36, of which 31 carried.
- findings:
  - blind, edge and verification-gap, no automatic trigger for the check; blind, edge and verification-gap, no left boundary and a name segment with no trailing slash, a space or non-ASCII is let through: `[low]` `[reject]` `carried` from pass 1 (R-2 fixes the pattern and the wiring).
  - blind, edge and verification-gap, listing branches of IssueKpiProblems have no fixture, and its doc comment and the facts claim more than the code checks (service user, status, stored KPIs): `[medium]` `[defer]` `carried` (see `deferred:` item 1); the claims are word for word from the spec.
  - blind, edge, a staged line differs from the working tree; a pushed rev is read at its tip only: `[low]` `[reject]` `carried`, the Matrix states working tree and "only that commit's tree".
  - edge, empty or missing objectName in the built-in list raises SUBSCRIPT: `[low]` `[reject]` wontfix-theoretical; the answer shape is measured, and a failure is loud.
  - edge, issueKpi as number or string passes the truthiness test: `[low]` `[reject]` wontfix-theoretical; the definitions are the install's own JSON booleans.
  - edge, a resource-protected listing is omitted by the listing call: `[low]` `[reject]` wontfix-theoretical; the 8 product cubes each show 1 listing (Design Notes 3).
  - blind and edge, ListingUids' two assertions became one message: `[low]` `[reject]` the status text still carries the step that failed; the class is not in the byte-for-byte move.
  - blind, a line with two paths prints its file:line twice and the count counts matches: `[low]` `[reject]` the output is a count of matches, which the closing line says ("n absolute home-directory path(s)").
  - blind, rewritten specs still say to pass "the working directory": `[low]` `[reject]` spec-bound (R-2: the 29 specs read "the repository root", byte-checked); the lead passes the path at dispatch.
  - blind, claims about kpiFilter and `import iris` have no guard; tags in the facts are mixed within a bullet: `[low]` `[reject]` the section is word for word, and no AC asks for a guard.
  - blind, other classes still call `SupplierOnTimeGame.Settle` and old specs name the moved methods: `[low]` `[reject]` Decided-in-stage 2; history is not rewritten.
  - blind, api-docs depends on one assertion message and uses `test -a`: `[low]` `[reject]` carried (AC 5 lists the second check; the message is unique).
  - verification-gap, AC 4 and AC 8 have no mutation; the AC 1 compare is manual: `[low]` `[reject]` `carried`, spec-bound.
  - verification-gap, a fixture order in `local-paths.test.sh` (`git init` of the scratch repository after earlier calls): `[low]` `[reject]` the script resolves its own top level, and the test is hermetic in a scratch folder it creates.
  - intent-alignment, readings: the diff implements the tests-and-script reading; the install or commit surfaces are untouched, as the Boundaries require: `[low]` `[reject]` `carried`, spec-bound.

## Design Notes

### For the lead's ruling (veto window; planned in full, built as written unless vetoed)

**R-1. DW-143: the reworded `result` sentence (public text; owner decision U-65 kept the rewording).**
- In `docs/api.md` l.90, replace exactly this sentence:
  > `figures` are the board's ledger, score and supplier figures, with `days`, `first`, `last` and `start` added, each `{"slot", "value", "text", "source"}`.
- With this one:
  > `figures` are the board's figures without `today`: `score`, `sales`, `stock`, `fees`, `purchases`, `share`, `onTime` and `delivered`, with `days`, `first`, `last` and `start` added, each `{"slot", "value", "text", "source"}`.
- Why: it says only what the product sends (`Board.Result`, l.258-269), it holds no digit, and it names every slot so a shell check can pin it. The rest of `docs/api.md` stays word for word. The shape is unchanged (no change to `tests/contract/`).

**R-2. DW-144: what the check matches (the lead's brief, recorded for confirmation).**
- It matches `/Users/` or `/home/`, then a name segment (one or more of `A-Z a-z 0-9 . _ -`), then `/`. It is case-sensitive, so URL paths such as `/users/<x>/` pass.
- `/home/irisowner/` is the one exception: the image's service account inside the container, written in `spec-1-1` as a container path.
- It lets through everything in the Matrix's let-through rows.
- It runs as the gate suite `paths` (`bash ci/gate.sh paths`). The lead's pre-push scan calls `bash ci/local-paths.sh <pushed sha>` or `bash ci/gate.sh paths`; the lead wires that in its own tooling, which this story does not edit.
- epics.md's wording "any `/Users/` path" is read as the brief defines it, a real path. The bare pattern text in the lead's files is not a path.

### Decided in-stage (each reversible inside this story)
1. **Three classes, not two.** T2 and T3 each play two games (about 54 s each, inference from 151 s for about 5.6 games). Together they would be about 108 s, so separate classes keep a wide margin as later stories add work per day. T1 and T4 stay in `SupplierOnTimeGame` (about 45 s). All three run alone in the gate.
2. **`Settle`'s callers are unchanged.** `##class(OcuRush.Test.SupplierOnTimeGame).Settle()` resolves to the inherited class method.
3. **DW-140's scope is OcuRush's own issue KPIs** (`KpiDefinitions.List().kpis`), because those are what the install makes.
   - "A listing" means three things: `%GetCubeListings` gives at least one, the compiled `<cubeClass>.Listing` class exists (the table `EnsureKpiListingAccess` grants), and the unfiltered drillthrough's listing opens (what the product's raise runs).
   - The probe found no product cube without a listing, so the "no listing" branch has no live fixture. The AC's mutation pins the cube check, and the listing branch is exercised positively on the real cubes.
   - The test lives in `CustomCubes`, the class that reads the cubes and their listings.
4. **DW-141 compares lower-cased names**, since the data API's path is the lower-cased name plus `s`. The built-in names are read live, and every entry must carry `isCustom`, so a changed answer fails loudly. Test-only: `EnsureCustomObjects` is not changed (no non-test source).
5. **The check reads tracked files only.** In default mode it reads the working tree, so a pre-commit run sees edits. With `<rev>` it reads that commit (pre-push). It never prints matched text. Exit 2 on a git error.
6. **The specs' replacement text is "the repository root"**, matching how Story 4.0's spec says it. Each sentence still reads the same way, for example "Run from the repository root, and check `git rev-parse --show-toplevel`".
7. **The facts' section sits before "Leads not yet verified"** and uses the file's own labels. The text is given below, word for word.
8. **No new unit batch.** `CustomCubes`, `CustomObjects` and `Gateway` (batch 2 took 100 s in Story 4.0) run alone this time.
9. **Planning probes.** One read-only command on the dev slot (`server` `ocurush-slot-a`, namespace `SC`, identity 2026.1 Build 234U): each product cube's listing count and listing class. No stack was started, nothing was written, and the forecast service was not reached.
10. **The working tree at spawn** held one uncommitted line in the lead's own `cycle-log-epic-4.md`, written after this spawn. This stage writes only this spec.

### `docs/handoff/platform-facts.md`, the new section (word for word)

```markdown
## Public tracker facts (Story 4.0b)

Five reports from the public bug tracker, as the tracker states them (summarized in the Contest Planner's brief of December 7). "(tracker)" marks what the project takes from the tracker and has not measured on its own instance; "measured" marks what it has.

- **An inactive issue KPI still runs (tracker issue 49).** A KPI whose status is `Inactive` still raises issues; to pause an issue-raising KPI, set `issueKpi` to `false` (tracker). OcuRush's issue KPIs are always `Active`, and it never pauses one.
- **A bad issue KPI stops the minute task (tracker issue 39).** When one issue-raising KPI fails, `SC_MasterTask` raises no issue for any KPI after it (tracker). Measured: the task runs `SynchCube`, then `UpdateKPIIssue`, then `CleanUpIssues` each minute (Story 2.7), and a raise over one of OcuRush's cubes needs `SELECT` on that cube's listing table (Story 2.4). `OcuRush.Test.CustomCubes` checks that every issue KPI OcuRush defines names a cube that exists and has a listing that opens (Story 4.0b).
- **`SupplyShipmentCube` keeps an in-transit shipment's on-time category until the cube is synced (tracker issue 46).** (tracker) Measured: for a shipment still in transit the cube computes the arrival categories from the real clock, so task 1's KPI counts delivered shipments only (Story 3.1).
- **`kpiFilter` cuts a value at a comma or a parenthesis (tracker issue 48).** Never use it (tracker). OcuRush sends no `kpiFilter`; it reads a KPI by expanding one dimension (measured, Story 3.4b).
- **`import iris` works only in-process; never use it through `bin/irispython` on arm64 (tracker issue 41).** (tracker) Measured: Embedded Python methods run in-process on arm64 (every install of this repository on an arm64 Mac) and on amd64 (the amd64 install workflow, Epic 3), and `bin/irispython` runs a standard-library script on arm64 (`OcuRush.Test.WeatherStub`). OcuRush's Python imports `iris` nowhere outside the instance's own process.
```

### Governing ADs (Rule 6)
- AD-1: tests reach the product only through `Gateway.Rest`. `%DeepSee.*` reads are IRIS BI, not product calls (`Issues` and `CustomCubes` already use them).
- AD-2: one issue KPI per event kind (DW-140's list).
- AD-7: `engineHash` is unchanged because no non-test source changes, and the report is kept.
- AD-12: `ci/gate.sh` gains a static suite and stays the local gate. Tests run on `ocr-4-0b-*` stacks.
- AD-13: no grant (`WebApps` is unchanged).
- AD-14: task 1's KPI tests (the split).
- AD-17: targets and limits unchanged.
- AD-19: recorded weather.
- Conventions:
  - Custom objects: the names are final; DW-141 guards them;
  - Product defects (the context of DW-142);
  - Public text (R-1);
  - the dependency paragraph: tests may read the Install lists.

### Integration (Rules 1-2)
- **Integration AC:** the consumer `ci/gate.sh paths` runs `ci/local-paths.sh`. It prints `FAIL paths` with `<file>:<line>` on a tree that holds a real path and `PASS paths` on a clean one (AC 6, in scratch trees).
- **Consumed-by:**
  - the lead's pre-push scan (`bash ci/local-paths.sh <sha>`);
  - every later story's gate (`ci/gate.sh` runs every suite);
  - every later plan stage: specs and logs keep repo-relative paths, or the gate fails.

  `SupplierOnTimeGameCase` is consumed by its three classes in this story.
- **Consumes:**
  - `Gateway.Rest` (the object list);
  - `KpiDefinitions.List`;
  - `CustomObjects.List`;
  - `%DeepSee.Utils`;
  - `tests/ci/lib.sh`.
- Rule 3: no user-facing behavior changes (tests, docs, a ci check). Exempt.

### Extend, don't copy (Rule 2)
- `ListProblems` gains `builtIn`.
- `ListingUids` and `IssueKpiProblems` share `OpenListing`.
- `SupplierOnTimeGameCase` is a move, on `SupplierSceneCase`'s pattern.
- `local-paths.test.sh` follows `gate.test.sh`'s scratch trees and uses `lib.sh`.
- `ci/local-paths.sh` has no sibling to extend: no `ci/` script greps the tracked tree.

### Ledger (Rule 17)
- DW-139: Task 1, AC 1.
- DW-140: Task 2, AC 2.
- DW-141: Task 3, AC 3.
- DW-142: Task 4, AC 4.
- DW-143: Task 5, AC 5, R-1.
- DW-144: Tasks 6 and 7, AC 6 and AC 7, R-2.

None is declined.

### Lead rulings (2026-12-08, unattended; policy d15df50a7e7d856bb74b4e7cd24283e21c1450b1)
- **R-1 kept as written** (veto U-79): the `docs/api.md` result sentence exactly as planned; nothing else in `docs/api.md` changes.
- **R-2 kept as written** (veto U-80): `ci/local-paths.sh` matches `/Users/` or `/home/`, a name segment and `/`, case-sensitive, with the `/home/irisowner/` exception and the let-through rows of the Matrix; it prints only `<file>:<line>`. The 29 specs are rewritten forward to "the repository root" (no history rewrite). The lead's four files hold only pattern text and need no edit; the lead calls `bash ci/local-paths.sh <sha>` before every push once this story lands.
- **No non-test source changes:** if the build finds it must change anything under `src/OcuRush/` outside `Test/`, it reruns the content gate on the final tree and commits the regenerated report (AD-7, `engineHash`).
- No grant, no stored data, no AD amendment, no target or limit change.

## Verification

Run from the repository root (the lead passes its absolute path), and check `git rev-parse --show-toplevel` first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`.
- Never read or write `_bmad-output/unattended`, and never run `_bmad/scripts/unattended-inbox.sh`.
- Never `rm` a computed path (Rule 22): restore with `git checkout -- <file>` or `cp`.
- Read each document once (Rule 13).
- Pass all of this and the working directory to every subagent.
- Every command runs in the foreground with `timeout: 600000`, one class, batch, suite or gate per call, and each finishes under 150 s. Never use `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once.
- State-changing work runs only on `ocr-4-0b-*` stacks this run starts and removes, at most two at once, on 127.0.0.1.
- The dev slot `c50-rush-a` (`server` `ocurush-slot-a`, `namespace` `SC` on every MCP call) is for read-only probing. Touch no other instance.
- 🔒 Never print a credential value, an engine-log row's text, a capture's text, a failed assertion's text, a product error text, or any query result that could hold the service password. Print counts, booleans, codes and seconds, or text that `OcuRush.Product.Gateway.SecretIn` has cleared.
- When a test, gate or probe fails, send its output to a file under the session scratchpad in a folder named `impl-4-0b/` (QA: `qa-4-0b/`, review: `cr-4-0b/`). Print only names, line numbers and codes, for example `grep -oE '^FAIL [A-Za-z.]+'`. Pass this paragraph to any subagent.
- Never print a matched home-directory path. Every DW-144 command prints `<file>:<line>`, counts or exit codes only.
- No unit test, shell test or probe reaches `api.weather.gov` (`GameCase` starts every test in recorded mode). Unit tests assert timing only against the gate's limits, never the targets. A test that steps days in-process syncs the cubes after each day (unchanged here).
- **Shared surfaces:**
  - the gate's suite list (`repo.test.sh`);
  - the test class set and declared count (590 → 592, 77 → 79 classes);
  - `SupplierOnTimeGame`'s members (callers of `Settle`);
  - `ListProblems`' signature (`TestListIsValid`);
  - `ListingUids` (`TestCubesReadTheirRows`);
  - `docs/api.md`'s `result` bullet (`api-docs.test.sh`).
- Every test added or changed passes on a fresh environment, in either order.

**Tests** (590 → 592 declared; +2):
- `CustomCubes:TestEveryIssueKpiNamesACubeWithAListing` (AC 2).
- `CustomObjects:TestNoObjectTakesTheNameOfABuiltInObject` (AC 3).
- Moved, with no count change: T1 and T4 stay in `SupplierOnTimeGame`, T2 moves to `SupplierOnTimeGames`, and T3 to `SupplierOnTimeSlips` (AC 1).
- Shell:
  - `tests/ci/local-paths.test.sh` (new; AC 6). Fixture paths are built at run time, for example `printf '/%s/%s/x\n' Users sample.name`, so that the file itself passes the check;
  - `tests/ci/repo.test.sh`: suites and `suite_paths`;
  - `tests/ci/api-docs.test.sh`: the `result` check (AC 5).

**Commands:**
- (once) `bash ci/stack.sh up 4-0b dev`. Iterate by copying a test class in with `docker compose -f docker-compose.yml -p ocr-4-0b-dev cp <file> iris:/opt/ocurush/<path>`, then `Do $SYSTEM.OBJ.Load("<path>","ck")` in `iris session IRIS -U SC`, and check `$System.Status.IsOK(sc)`.
- (loop) One class per call while iterating:

  ```
  OCR_UNIT_STACK=ocr-4-0b-dev OCR_UNIT_CLASSES='<class>' bash ci/unit-test.sh > <scratch>/impl-4-0b/<class>.txt 2>&1; echo rc=$?
  ```

  Print the exit code and the `unit:` counts line only.
- (once) AC 1's block compare:

  ```
  git show HEAD:src/OcuRush/Test/SupplierOnTimeGame.cls > <scratch>/impl-4-0b/old.cls && python3 -I -c 'import re,sys
  b=lambda t: re.findall(r"^(?:Parameter .*?;$|(?:Class)?Method .*?^\}$)", t, re.M|re.S)
  o=b(open(sys.argv[1]).read()); n=[x for f in sys.argv[2:] for x in b(open(f).read())]
  print("old",len(o),"missing",sum(n.count(x)!=1 for x in o),"new",len(n))' <scratch>/impl-4-0b/old.cls src/OcuRush/Test/SupplierOnTimeGameCase.cls src/OcuRush/Test/SupplierOnTimeGame.cls src/OcuRush/Test/SupplierOnTimeGames.cls src/OcuRush/Test/SupplierOnTimeSlips.cls
  ```

  Expected: `old 14 missing 0 new 14`.
- (once) AC 7's compare (prints file names and counts only):

  ```
  n=0; for f in $(git diff --name-only -- '_bmad-output/implementation-artifacts/spec-*.md'); do n=$((n+1)); git show "HEAD:$f" | perl -pe 's#`/Users/[A-Za-z0-9._-]+/git/contests/contest-50/OcuRush`#the repository root#g' | cmp -s - "$f" || echo "DIFF $f"; done; echo changed=$n; git diff --numstat -- '_bmad-output/implementation-artifacts/spec-*.md' | awk '$1!=1||$2!=1' | wc -l
  ```

  Expected: no `DIFF` line, `changed=29`, and `0`. Then `bash ci/gate.sh paths; echo rc=$?` gives `PASS paths` and rc 0. `git diff --name-only` lists none of the four lead-owned files.
- (once) The unit gate on a fresh `ocr-4-0b-f1` (`bash ci/stack.sh up 4-0b f1`, no cap). One call per batch, output to the scratchpad, printing the exit code, the counts and the seconds only. Record each call's seconds.
  - Batches:
    1. `AdvanceRule Boundary Clock ComposerRule ContentLoader ContentReaders ContentVocabulary CubeBuild WeatherRule HumidityRule LaterRule BoardRule BoardContract`
    2. `Generator Issues Kit ProductMemberMap`
    3. `Production ResetRegistry SeasonActivation ServiceUser`
    4. `WebApps WorldLock WorldPlan WorldRule`
    5. `ChoiceHosts ChoiceRule EffectRule KpiRead PlayThroughRule State StateRule`
    6. `BoardRoles PlayThroughBoardFault`
    7. `ChoiceApplied AdvanceRepair SupplierOnTime`
  - Each class alone:
    - this story's: `CustomCubes`, `CustomObjects`, `Gateway`, `SupplierOnTimeGame`, `SupplierOnTimeGames`, `SupplierOnTimeSlips`;
    - `Scene`, `SceneFinal`, `SceneResponse`, `ChoiceConfirmed`, `ChoiceRepaired`;
    - `PlayThrough`, `PlayThroughFault`, `PlayThroughRun`;
    - `HumidityScene`, `HumidityCap`, `WeatherAhead`, `WeatherGuard`, `Weather`;
    - `Advance`, `Routes`, `NextLot`, `ExpiryScene`, `Reset`, `World`;
    - `Choice`, `ChoiceAgain`, `ChoiceStale`, `Slip`, `SupplierScene`, `SupplierSceneGames`;
    - `BusiestDay`, `WarmUp`, `Installer`, `EngineLog`;
    - `BoardBound`, `LaterBound`, `BoardClose`, `LaterNotCarried`, `LaterRoles`.
  - Per method, `LaterScene` (4) and `BoardScene` (2):

    ```
    printf 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"\nDo ##class(%%UnitTest.Manager).RunTest("Test:OcuRush.Test.<Class>:<Method>","/noload/nodelete/run")\nHalt\n' | docker compose -f docker-compose.yml -p ocr-4-0b-f1 exec -T iris iris session IRIS -U SC > <scratch>/impl-4-0b/<Class>-<Method>.txt 2>&1
    ```

    Then print `grep -c 'All PASSED'` of the file.
  - Expected: every call passes; 592 declared and run. The three `SupplierOnTime*` calls are each 140 s or less (AC 1); a class past 140 s is recorded, and the implement stage stops `blocked` with its seconds.
- (once) Hermeticity on `f1`, before it is removed. Run these alone in this order, then in reverse:
  - `SupplierOnTimeSlips`, `SupplierOnTimeGames`, `SupplierOnTimeGame`;
  - `CustomCubes:TestEveryIssueKpiNamesACubeWithAListing`;
  - `CustomObjects:TestNoObjectTakesTheNameOfABuiltInObject`.

  Expected: pass, `Unclean()` "", weather mode `recorded`. Then `bash ci/stack.sh down ocr-4-0b-f1`, and `bash ci/stack.sh down ocr-4-0b-dev`.
- (once) Shell suites with no `ocr-*` project up. One file per call: `bash tests/ci/<name>.test.sh > <scratch>/impl-4-0b/shell-<name>.txt 2>&1; echo rc=$?`, for `api-docs`, `build`, `content-gate`, `gate`, `local-paths`, `repo`, `unit-test`, `workflow`, `stack-cap` and `stack`. Expected: exit 0 each.
  - `ci/stack.sh` is unchanged, so `stack` (152-157 s in Story 4.0) is regression only. It runs alone and finishes under the harness's 180 s.
  - If it passes 150 s, record it and do not re-submit.
- (once) `bash ci/gate.sh content paths; echo rc=$?`. Expected: `PASS content` (the committed report kept; `engineHash` equals `bash ci/season-hash.sh src/OcuRush Test`) and `PASS paths`. No content-gate run: no non-test source changes (AC 8).
- (once) Mutations (Rule 19). Back each file up to the scratchpad, mutate, observe red, restore with `cp`, then confirm `git status --short` and `git diff --stat` match what they were before. Unit mutations are loaded on `ocr-4-0b-dev` from a scratchpad copy, and the repository file is reloaded afterwards. Record each as `mutation: <change> -> <test red>`:
  - AC 1: change one assertion's description in `SupplierOnTimeSlips.cls` → the block compare reports `missing 1`.
  - AC 2: a scratch `KpiDefinitions` whose expiry KPI names `OcuRushNoSuchCube` → `CustomCubes:TestEveryIssueKpiNamesACubeWithAListing` red.
  - AC 3: `ListProblems` compares names without lower-casing → `CustomObjects:TestNoObjectTakesTheNameOfABuiltInObject` red.
  - AC 4: Rule 19 n/a (a document; manual check).
  - AC 5: `docs/api.md`'s old sentence put back → `tests/ci/api-docs.test.sh` red.
  - AC 6: the name segment in `ci/local-paths.sh` widened to `[^/]+` → `tests/ci/local-paths.test.sh` red (the `/Users/<name>/` let-through).
  - AC 7: one spec restored with `git show HEAD:<spec> > <spec>` → `bash ci/gate.sh paths` prints `FAIL paths` with that spec's `<file>:<line>`.
  - AC 8: Rule 19 n/a (gate runs).

**Manual checks:**
- `git diff --name-only` holds only these:
  - six files under `src/OcuRush/Test/`: `SupplierOnTimeGame`, `CustomCubes` and `CustomObjects` changed; `SupplierOnTimeGameCase`, `SupplierOnTimeGames` and `SupplierOnTimeSlips` new;
  - `docs/api.md`, `docs/handoff/platform-facts.md`;
  - `ci/gate.sh`, `ci/local-paths.sh`;
  - `tests/ci/api-docs.test.sh`, `tests/ci/repo.test.sh`, `tests/ci/local-paths.test.sh`;
  - `tests/ci/platform-facts.test.sh` (QA, new);
  - the 29 specs.

  It holds none of the spine, `epics.md`, `_bmad/`, `.claude/`, `tests/contract/`, `content/` or the four lead-owned files.
- `docs/api.md` differs by R-1's sentence only, and `platform-facts.md` by the added section only.
- No non-ASCII character in code. No home-directory path in any changed file (`bash ci/local-paths.sh` exit 0).
- At the end, `ci/stack.sh names` lists no `ocr-4-0b-*` project, and `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-4-0b-*`.

**Implementation record (implement stage):**
- Built as written: no non-test source changed; the committed `content/fixture-3day/playthrough.json` is unchanged. The block compare printed `old 14 missing 0 new 14`. `git diff --numstat` of the 29 specs shows `1 1` each, and the AC 7 compare gives no `DIFF` for them (the spec file itself, already modified at spawn, is the only other changed spec). `bash ci/gate.sh paths` prints `PASS paths`.
- Passed on the dev-purpose stack `ocr-4-0b-dev` (one class per call; seconds are the call's, on a busy host): `SupplierOnTimeGame` 2 declared, 2 passed (57 s); `SupplierOnTimeGames` 1 of 1 (27 s); `SupplierOnTimeSlips` 1 of 1 (32 s); `CustomCubes` 2 of 2; `CustomObjects` 15 of 15 (41 s); `Gateway` 17 of 17 (61 s); `BoardRoles` 2 of 2; `SupplierScene` 3 of 3 (74 s); `LaterScene:TestAResetRemovesEveryScheduledConsequence` passed (53 s); `Boundary` and `ProductMemberMap` 19 of 19. Shell: `api-docs` 27, `local-paths` 20, `repo` 46, `gate` 8, `content-gate` 49, `build` 19, `unit-test` 13, `workflow` 33, all passed.
- mutation: AC 1 one assertion description in `SupplierOnTimeSlips.cls` changed -> the block compare reports `missing 1`.
- mutation: AC 2 a scratch `KpiDefinitions` whose expiry KPI names `OcuRushNoSuchCube` -> `CustomCubes:TestEveryIssueKpiNamesACubeWithAListing` red (the no-problem and own-cube assertions).
- mutation: AC 3 `ListProblems` compares names without lower-casing -> `CustomObjects:TestNoObjectTakesTheNameOfABuiltInObject` red.
- mutation: AC 5 `docs/api.md`'s old sentence put back -> `tests/ci/api-docs.test.sh` red (two checks).
- mutation: AC 6 the name segment in `ci/local-paths.sh` widened to `[^/]+` -> `tests/ci/local-paths.test.sh` red (the `/Users/<name>/` let-through).
- mutation: AC 7 one spec restored from HEAD -> `bash ci/gate.sh paths` prints `FAIL paths` with that spec's `<file>:<line>`.
- Not completed by the implement stage: the fresh-stack gate (the seven batches and the other alone classes), the hermeticity runs in both orders, and the shell suites `stack-cap` and `stack`. The host load average rose past 150 (other projects' stacks), so on the fresh stacks `ocr-4-0b-f1` and `ocr-4-0b-f2` the three `SupplierOnTime*` classes timed out in some calls on REST answers and passed in others (fresh `f1`: `SupplierOnTimeSlips` 60 s, `SupplierOnTimeGames` 36 s; `f2`: `SupplierOnTimeSlips` 46 s); no class ran past 140 s except the calls that timed out under load. The lead re-runs the gate on a quiet host.

**QA stage (Story 4.0b):**
- Added (QA): `tests/ci/platform-facts.test.sh` (new, 7 checks, AC 4); one check in `tests/ci/local-paths.test.sh` (22 checks: `~/` and `$HOME/` with a segment and a closing slash are let through); `CustomCubes:TestAnIssueKpiWithNoListingOrOneThatDoesNotOpenIsReported` with the helpers `DropScratchCubes`, `MakeScratchCube`, `MakeScratchCubes` and a clean-up in `OnAfterOneTest` (DW-164: two scratch cubes, never built, removed again); `CustomObjects:TestAnObjectWithNoNameIsReportedWithoutARuntimeError`, and in `ListProblems` an empty name no longer raises `<SUBSCRIPT>` at the "listed twice" rule (the first review patch guarded only the new line, so the empty name still raised there). Declared tests: 592 + 2 = 594 in 79 classes.
- mutation: the "has no listing" check of `IssueKpiProblems` replaced by `If 0` -> `CustomCubes:TestAnIssueKpiWithNoListingOrOneThatDoesNotOpenIsReported` red (QA)
- mutation: the "listing does not open" check replaced by `If 0` -> `CustomCubes:TestAnIssueKpiWithNoListingOrOneThatDoesNotOpenIsReported` red (QA)
- mutation: the empty-listings test (`$Order(tListings(""))`) dropped from the "no listing" condition -> `CustomCubes:TestAnIssueKpiWithNoListingOrOneThatDoesNotOpenIsReported` red (QA)
- mutation: the issue-raising check of `IssueKpiProblems` replaced by `If 0` -> `CustomCubes:TestEveryIssueKpiNamesACubeWithAListing` red (QA)
- mutation: the cube-exists test dropped from the "names no cube" condition -> `CustomCubes:TestEveryIssueKpiNamesACubeWithAListing` red (QA)
- mutation: the `(tName '= "")` guard of `ListProblems`' built-in line removed -> `CustomObjects:TestAnObjectWithNoNameIsReportedWithoutARuntimeError` red (QA)
- mutation: the empty-name guard of `ListProblems`' "listed twice" rule removed -> `CustomObjects:TestAnObjectWithNoNameIsReportedWithoutARuntimeError` red (QA)
- mutation: `ListProblems` looks a name up without lower-casing it -> `CustomObjects:TestNoObjectTakesTheNameOfABuiltInObject` red (QA)
- mutation: `ci/local-paths.sh` pattern widened to `(/(Users|home)|~|\$HOME)/` + segment + `/` -> `tests/ci/local-paths.test.sh` red (the new `~/` and `$HOME/` check; the 21 earlier checks stayed green) (QA)
- mutation: pattern segment widened to `[^/]+` -> `tests/ci/local-paths.test.sh` red (pattern text row) (QA)
- mutation: pattern made `(home)` only -> `tests/ci/local-paths.test.sh` red (macOS row) (QA)
- mutation: pattern made `(Users)` only -> `tests/ci/local-paths.test.sh` red (Linux row) (QA)
- mutation: the closing slash dropped from the pattern -> `tests/ci/local-paths.test.sh` red (pattern text, let-through and account rows) (QA)
- mutation: pattern made case-insensitive (`-i`) -> `tests/ci/local-paths.test.sh` red (lower-case URL path row) (QA)
- mutation: pattern made `[/\\](Users|home)[/\\]...[/\\]` -> `tests/ci/local-paths.test.sh` red (Windows path row) (QA)
- mutation: pattern made to match `/private/` too -> `tests/ci/local-paths.test.sh` red (`/private/tmp/` row) (QA)
- mutation: `-I` dropped from `git grep` -> `tests/ci/local-paths.test.sh` red (binary file row) (QA)
- mutation: the `/home/irisowner/` exception removed -> `tests/ci/local-paths.test.sh` red (account row) (QA)
- mutation: the exception widened to a prefix match (`irisowner2` let through) -> `tests/ci/local-paths.test.sh` red (one-segment row) (QA)
- mutation: the hit's matched text printed after `<file>:<line>` -> `tests/ci/local-paths.test.sh` red (name never printed) (QA)
- mutation: exit status 1 on a hit changed to 0 -> `tests/ci/local-paths.test.sh` red (QA)
- mutation: `<rev>` ignored (the working tree always read) -> `tests/ci/local-paths.test.sh` red (rev rows, unknown rev) (QA)
- mutation: default mode reads the index (`git grep --cached`) -> `tests/ci/local-paths.test.sh` red (edited-in-tree row) (QA)
- mutation: the empty-`<rev>` guard removed -> `tests/ci/local-paths.test.sh` red (QA)
- mutation: the dash-led `<rev>` guard removed -> `tests/ci/local-paths.test.sh` red (QA)
- mutation: the `git grep` exit-status check (`-gt 1`) disabled -> `tests/ci/local-paths.test.sh` red (unknown rev row) (QA)
- mutation: the top-level check of the script's own directory disabled -> `tests/ci/local-paths.test.sh` red (nested directory row) (QA)
- mutation: `paths` dropped from `SUITES` -> `tests/ci/repo.test.sh` red (QA)
- mutation: `paths` dropped from `SUITES` -> `tests/ci/local-paths.test.sh` red (gate rows, `nosuch` list) (QA)
- mutation: `suite_paths` made `true` -> `tests/ci/local-paths.test.sh` red (`FAIL paths` row) (QA)
- mutation: `suite_paths` made `true` -> `tests/ci/repo.test.sh` red (QA)
- mutation: a `today` listed in the `result` bullet after the phrase -> `tests/ci/api-docs.test.sh` red (QA)
- mutation: "without `today`" removed from the `result` bullet -> `tests/ci/api-docs.test.sh` red (QA)
- mutation: `purchases` dropped from the `result` bullet -> `tests/ci/api-docs.test.sh` red (QA)
- mutation: an extra slot added to the `result` bullet -> `tests/ci/api-docs.test.sh` red (QA)
- mutation: `today` added to the slot list `BoardScene.cls` asserts (scratch copy, restored) -> `tests/ci/api-docs.test.sh` red (QA)
- mutation: `delivered` dropped from the slot list `BoardScene.cls` asserts (scratch copy, restored) -> `tests/ci/api-docs.test.sh` red (QA)
- mutation: "(tracker)" removed from the first fact -> `tests/ci/platform-facts.test.sh` red (QA)
- mutation: the fifth fact removed -> `tests/ci/platform-facts.test.sh` red (QA)
- mutation: tracker issue 46 renamed 47 -> `tests/ci/platform-facts.test.sh` red (QA)
- mutation: the section heading renamed -> `tests/ci/platform-facts.test.sh` red (QA)
- mutation: the leads heading renamed -> `tests/ci/platform-facts.test.sh` red (the order check) (QA)
- mutation: a home-directory path added to a fact -> `tests/ci/platform-facts.test.sh` red (QA)
- mutation: one assertion description in `SupplierOnTimeSlips.cls` changed (scratch copy) -> the block compare reports `missing 1` (QA)
- mutation: one spec restored from the baseline -> `bash ci/gate.sh paths` prints `FAIL paths` with that spec's `<file>:<line>` (QA)
- Survivor, not counted: dropping `(tCube = "") ||` from `IssueKpiProblems` stays green, because `%CubeExists("")` is false, so the check is redundant.
- Run on a fresh `ocr-4-0b-dev` stack (one class per call): `SupplierOnTimeGame` 2 of 2 (61 s), `SupplierOnTimeGames` 1 of 1 (32 s), `SupplierOnTimeSlips` 1 of 1 (49 s), `CustomCubes` 3 of 3 (twice), `CustomObjects` 16 of 16 (41 s), `Boundary` and `Clock` 20 of 20. Both new unit tests also pass alone. After the runs no `Scratch*` cube or class remains and the instance has its 11 cubes.

**Code review (Story 4.0b):**
- Patched (see `### Review Findings`): `ci/local-paths.sh` passes `--no-column` to both `git grep` calls, and its header names the lower-case `/users/` let-through; `tests/ci/local-paths.test.sh` gains a check that sets `grep.column` (23 checks); `CustomObjects:TestNoObjectTakesTheNameOfABuiltInObject` asserts that the first built-in name has an upper-case letter and matches each problem's full text; `tests/ci/platform-facts.test.sh` takes the class names from the section; `CustomCubes`' doc comments say what the class leaves behind. No non-test source changed.
- mutation: `--no-column` dropped from both `git grep` calls of `ci/local-paths.sh` -> `tests/ci/local-paths.test.sh` red (the `grep.column` check; 22 of 23) (review)
- mutation: `ListProblems` looks a name up without lower-casing it -> `CustomObjects:TestNoObjectTakesTheNameOfABuiltInObject` red, again after the review's change to it (review)
- mutation: the built-in-name problem names the built-in name in place of the object's own name -> `CustomObjects:TestNoObjectTakesTheNameOfABuiltInObject` red (the suffix-only match of QA's version stayed green on this) (review)
- mutation: the scratch bad listing's `fieldList` set to the valid column `Amt` -> `CustomCubes:TestAnIssueKpiWithNoListingOrOneThatDoesNotOpenIsReported` red, so the fixture fails on its listing and not on its cube being unbuilt (review)
- mutation: `OcuRush.Test.WeatherStub` renamed in the facts section -> `tests/ci/platform-facts.test.sh` red (the class check; 6 of 7) (review)
- Scratch-cube probes (`ocr-4-0b-dev`, then `ocr-4-0b-f1` after the gate): no `OcuRush.Test.Scratch*` class but the base `ScratchCase`, no SQL table, 11 cubes and none named `Scratch*`, no `^DeepSee.Cubes` entry, 0 `%DeepSee_CubeManager.CubeEvent` rows for a scratch cube. One `^DeepSee.Cache.Results("ScratchBadListing", <query key>)` node remains (one key after every run). A never-built scratch cube with a valid listing opens; `ScratchBadListing` fails with code 5540, its error naming the column.
- Unit gate on a fresh, uncapped `ocr-4-0b-f1` built from the final tree (one call each): 594 declared, 594 run, 594 passed, 79 classes. Batches 1 to 7: 99 (70 s), 49 (22 s), 46 (12 s), 32 (17 s), 50 (54 s), 4 (39 s), 15 (38 s). Alone: `CustomCubes` 3 (1 s), `CustomObjects` 16 (39 s), `Gateway` 17 (60 s), `SupplierOnTimeGame` 2 (57 s), `SupplierOnTimeGames` 1 (27 s), `SupplierOnTimeSlips` 1 (29 s), and the other 34 alone classes green, the longest `PlayThroughFault` 123 s and `ChoiceRepaired` 121 s; `LaterScene` (4) and `BoardScene` (2) green per method. AC 1: each split class under 140 s.
- Hermeticity on `ocr-4-0b-f1`: `SupplierOnTimeSlips`, `SupplierOnTimeGames`, `SupplierOnTimeGame`, `CustomCubes:TestEveryIssueKpiNamesACubeWithAListing`, `CustomCubes:TestAnIssueKpiWithNoListingOrOneThatDoesNotOpenIsReported`, `CustomObjects:TestNoObjectTakesTheNameOfABuiltInObject` and `CustomObjects:TestAnObjectWithNoNameIsReportedWithoutARuntimeError` alone in that order, then in reverse: 14 of 14 pass, `Unclean()` "" and weather mode `recorded` after each.
- Shell suites, one file per call with no `ocr-*` project up, each exit 0: `api-docs` 27, `build` 19, `content-gate` 49, `gate` 8, `local-paths` 23, `platform-facts` 7, `repo` 46, `stack-cap` 14, `stack` 64 (150 s), `unit-test` 13, `workflow` 33. `bash ci/gate.sh paths`: `PASS paths`. `bash ci/gate.sh content`: `PASS content`, the committed report unchanged and its `engineHash` equal to `ci/season-hash.sh src/OcuRush Test`.
- AC 7 against the baseline: no `DIFF`, 29 specs, 0 numstat outliers. R-1's sentence and the facts section match the spec byte for byte. Both stacks removed; nothing named `ocr-4-0b-*` remains.

## Auto Run Result

Status: done
Blocking condition: none

Summary: the story is built as specified and reviewed. No non-test source under `src/OcuRush/` changed, so the committed `content/fixture-3day/playthrough.json` is unchanged and no content-gate run was needed. The split classes `SupplierOnTimeGameCase` (abstract), `SupplierOnTimeGame` (2 tests), `SupplierOnTimeGames` (1) and `SupplierOnTimeSlips` (1) are in place (block compare `old 14 missing 0 new 14`). `CustomCubes.IssueKpiProblems` and its test, `CustomObjects.ListProblems(list, builtIn)` and its test, the `platform-facts.md` section, R-1's `docs/api.md` sentence, `ci/local-paths.sh` with the `paths` suite and `tests/ci/local-paths.test.sh` (21 checks), and the 29 specs rewritten (byte-identical to HEAD through the same `perl` substitution, each `1 1`) are done.

Files changed:
- `src/OcuRush/Test/SupplierOnTimeGameCase.cls`, `SupplierOnTimeGame.cls`, `SupplierOnTimeGames.cls`, `SupplierOnTimeSlips.cls`: the split (DW-139).
- `src/OcuRush/Test/CustomCubes.cls`: `OpenListing`, `IssueKpiProblems`, `TestEveryIssueKpiNamesACubeWithAListing` (DW-140).
- `src/OcuRush/Test/CustomObjects.cls`: `ListProblems` takes `builtIn`; `TestNoObjectTakesTheNameOfABuiltInObject` (DW-141).
- `docs/handoff/platform-facts.md`: the five tracker facts (DW-142). `docs/api.md` and `tests/ci/api-docs.test.sh`: R-1's sentence and its pin (DW-143).
- `ci/local-paths.sh`, `ci/gate.sh`, `tests/ci/local-paths.test.sh`, `tests/ci/repo.test.sh`: the path check and the `paths` suite (DW-144).
- 29 specs under `_bmad-output/implementation-artifacts/`: one line each, the working path now reads "the repository root".

Review: two passes. Pass 1 (four layers): 3 patches (an empty or dash `<rev>` exits 2; `bullet_slots` keeps a listed `today`; an empty `objectName` guard in `ListProblems`), 1 deferred, the rest rejected. Pass 2 (whole diff on re-dispatch): 36 rows, all low or carried, no patch, no new defer except one unreproduced fresh-stack failure of `SeasonActivation` (see `deferred:`). Every rejected finding and its reason is in the triage log. Implement-stage decision: `OpenListing` has a fourth `Output result` (the drillthrough result must stay alive while its listing is read) and a default for `filter`.

Verification performed on fresh stacks (`ocr-4-0b-f1`, one stack at a time, removed afterwards; no `ocr-4-0b-*` container, volume, network or image remains):
- Unit gate: 592 declared, 592 run, 592 passed, 79 classes. Batches: 1 (99 tests, 70 s), 2 (49, 20 s), 3 (46, 12 s), 4 (32, 17 s), 5 (50, 52 s), 6 (4, 40 s), 7 (15, 39 s), each green; every alone class green, with `Boundary` and `Clock` inside batch 1.
- Batch 3 note: the first run of batch 3 on the first fresh stack had 6 failures, all in `SeasonActivation` (0 season rows, generator wrote 1). On a new fresh stack the batches in the same order passed (batch 3: 46 of 46), and `SeasonActivation` alone passed on a fresh stack and after each earlier batch. Not reproduced; recorded in `deferred:`.
- Each split class alone on a fresh stack (AC 1, bound 140 s): `SupplierOnTimeGame` 57 s (2 of 2), `SupplierOnTimeGames` 26 s (1 of 1), `SupplierOnTimeSlips` 29 s (1 of 1). A second and third run: 61 s, 35 s, 32 s, then 58 s, 27 s, 30 s. `BoardRoles`, `SupplierScene` (73 s) and `LaterScene` (4 methods, 8 to 53 s) pass. The longest class in the gate was `ChoiceRepaired`, 123 s.
- Hermeticity on the fresh stack: `SupplierOnTimeSlips`, `SupplierOnTimeGames`, `SupplierOnTimeGame`, `CustomCubes:TestEveryIssueKpiNamesACubeWithAListing`, `CustomObjects:TestNoObjectTakesTheNameOfABuiltInObject` in that order, then in reverse order: all pass. The tests that assert `Unclean()` pass. `CustomObjects` as a whole passed 15 of 15 (40 s) after the empty-name guard.
- Shell suites, each exit 0: `api-docs` 27, `build` 19, `content-gate` 49, `gate` 8, `local-paths` 21, `repo` 46, `unit-test` 13, `workflow` 33, `stack-cap` 14, `stack` 64 (no `ocr-*` project up).
- `bash ci/gate.sh content paths`: `PASS content` (report kept, `engineHash` equal to the source's) and `PASS paths`. AC 7 compare: no `DIFF`, `changed=29`, `0` numstat outliers. `git diff --name-only` lists none of the lead-owned files except the lead's own `cycle-log-epic-4.md`, which this commit leaves out. No non-ASCII character in the changed code.
- Mutation lines for AC 1, 2, 3, 5, 6, 7 and the api-docs patch: in the implementation record above.

Residual risks: the `SeasonActivation` failure of the first batch-3 run is not understood (deferred, medium unverified). The "no listing" and "listing does not open" branches of `IssueKpiProblems` have no negative fixture (deferred, medium).

Follow-up review recommended: false.
