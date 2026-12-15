---
title: 'Story 11.1d: The season writer''s guide'
type: 'feature'
created: '2026-12-15'
status: 'done'
baseline_revision: 'cc7be27dd944e86b56a36893d76da31fae1ae0a0'
baseline_commit: 'cc7be27dd944e86b56a36893d76da31fae1ae0a0'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/docs/content-guide.md'
  - '{project-root}/tests/ci/content-guide.test.sh'
warnings: ['oversized']
deferred:
  - summary: >-
      The doc comment of OcuRush.Content.Design.slipsPerDayMin does not mention the humidity coverage check (a slip range with the humidity rule needs a humidity scene with only day conditions on every day), the same gap as the guide's slipsPerDayMin row had.
    evidence: |-
      Design.cls:36-37 names the range and its pairing with slipsPerDayMax only; Loader.CheckDays' tDesigned line applies check 10 to a design with both ends and the humidity rule. Fixing it edits src/OcuRush, which changes engineHash and forces all three committed playthrough.json reports to be made again (spec D12, ruling R1).
    location: >-
      src/OcuRush/Content/Design.cls:36
    severity: low

---

<intent-contract>

## Intent

**Problem:** `docs/content-guide.md` tells a season writer the fields, the vocabularies and the loader's checks. It leaves out the rest (DW-187): what each slot shows, an example `season.json` with JSON types, the weather sample's format, which scene an event becomes, what fails a play-through, how to start the gate's stack, and every way to load a season. Two of its lines are also incomplete or too strict: the `slipsPerDayMin` row and the "dry sample on a crossing day" advice.

**Approach:** Add those parts to the guide in plain US English, using only what the code does today. Extend `tests/ci/content-guide.test.sh` so each new statement is read from the code, the scripts, the committed content or `docs/handoff/platform-facts.md`, and give each one a break case that fails on a wrong scratch copy. Change nothing under `src/OcuRush` or `content/`.

## Boundaries & Constraints

**Always:**
- Only `docs/content-guide.md` and `tests/ci/content-guide.test.sh` change, apart from this spec. All 101 existing checks and break cases stay, and every existing guide sentence stays unless this spec names it as changed (D8, D2).
- Every new statement is checked against its source by a new or extended check. Each check gets at least one break case on a scratch copy: a wrong guide copy, and a changed code copy where a code value is read. Each break case fails and names its part, in the file's existing `check … fails_with` style.
- A timing claim cites a measurement that `docs/handoff/platform-facts.md` records. Anything that was not measured is marked "(inference)".
- The text is public: plain US English. It names no real company or person, no other contest entry, no host address and no secret. It does not paste InterSystems source; cite class and method names only.
- The test reads code through the parsers the file already has (`table`, `vocab_json`-style XData extraction, `literal_text`, `same`) and extends them (Rule 2).

**Never:**
- No edit under `src/OcuRush` (it would change `engineHash` and force all three reports to be made again), under `content/`, or in `README.md`, `ASSETS.md` or `ci/`.
- No promise the code does not keep. If the guide would need to say something the code does not do, record it under `deferred:` in the frontmatter and leave the code alone (R1).
- No check that only repeats another check (R7). No stack, no instance and no unit suite: the test needs only bash, awk, sed and jq, as it does today.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| 1 Slot labels | Guide table `### What each slot shows` (`Event kind \| Slot \| Label`); `Composer.cls` XData `Texts` `.labels` (`all` read as `*`) | The two sets of kind, slot and label are equal | A changed guide label, or a scratch Composer copy with one label renamed, fails with "slot labels" |
| 2 JSON types | A `JSON type` column, last, in every field table; each schema class's `Property` type | `%String` is `string`, `%Integer` is `integer`, `%Boolean` is `boolean`, a schema class is `object`, `list Of` a schema class is `array of objects`, and `list Of %String` is `array of strings`. Each must match | A changed type cell, or a scratch class whose `%Integer` became `%String`, fails with "JSON type" |
| 3 Example season | Guide json block under `### An example season`; `content/gingerbread-week/season.json` | The two are equal as JSON (`jq -S`), and the guide names the file | A one-value scratch change fails with "example season" |
| 4 Weather sample | Field tables for `WeatherSample`, `WeatherProperties`, `WeatherPeriod` and `WeatherValue`; a json block under `### An example sample`; Weather.cls `HOURS`; Loader.cls `WEATHERUNIT` | The tables pass `fields_agree`/`objects_listed` (`NOTDOCUMENTED` is now empty). The block equals `jq '.properties.periods \|= .[:1]' content/weather/nws-2026-12-07.json`. The guide's "first <n> periods" is `HOURS`, and it gives the unit `wmoUnit:percent` | A deleted weather row fails "fields of WeatherPeriod". A changed `HOURS` copy fails "weather hours". A changed sample block fails "example sample" |
| 5 Event to scene | Guide section `## Which scene an event becomes`; Composer XData `.rules` texts `good-stock`, `expiring-lot`, `largest-truck`, `damp-lot`; Lots.cls `MINDAYS` | The four texts are quoted word for word, and the guide's good-stock days equal `MINDAYS` (21) | A scratch Composer text change, or a guide copy that lost a quote, fails with "event to scene" |
| 6 What fails | Guide section `## What fails a play-through`; PlayThrough.cls | It quotes, using `literal_text`, the `was never taken`, `is unreachable`, `reached … past its limit of` and `failed:` sentences and both `StopNote` sentences. Its table of timing, target and limit equals `ADVANCETARGET`/`CLICKTARGET`/`RESETTARGET`, each times `LIMITFACTOR` | A scratch class sentence change or a changed target fails with "play-through faults" |
| 7 Queue wait (R3) | A sentence in `## What fails a play-through` saying that a three-scene day waits 2 s or more in the product's queue | Every `<a> to <b> s` range and every single `<n> s` figure it gives appears word for word in `docs/handoff/platform-facts.md`, and the heading it cites exists there | A changed range (`2.05` to `2.5`) fails with "queue wait" |
| 8 No-range exemption (R3) | Guide sentence "A season with no range … is not held to it"; `PlayThrough.ThreeKindFault`'s first statement | The sentence is present, and the method's first line returns "" when `slipsPerDayMin` or `slipsPerDayMax` is unset | A scratch class without that line, or a guide without the sentence, fails with "no slip range" |
| 9 slipsPerDayMin row (DW-187 a) | The `slipsPerDayMin` row's Holds cell; `Loader.CheckDays`'s `tDesigned` line | The row says that a slip range together with the `humidity` rule needs a humidity scene with only day conditions on every day (check 10). The loader's condition reads both ends and `humidity` | A scratch loader line without `humidity`, or a row without the sentence, fails with "slipsPerDayMin" |
| 10 Damp crossing day (DW-187 b) | The replaced sentence in `### The design`; `content/gingerbread-week`; `GingerbreadWeek.cls` `tWantSlips(1)`/`tWantKinds(1)` | The guide asks for a dry sample only on a day that has both a crossing lot and a listed truck due. It gives Gingerbread Week's Monday as the legal damp crossing: day 1's sample peak (the highest of its first 24 `value`s) is at least `rules.humidity.threshold`, `tWantKinds(1)` is `expiry,humidity` and `tWantSlips(1)` is empty | A guide copy that names Tuesday, or that keeps the old unqualified sentence, fails with "damp crossing" |
| 11 Gate's stack | `## Before you save`; `ci/stack.sh` usage, `MAX_STACKS`, `PROFILES`, `OCR_STACK_PROFILE`, `OCR_STACK_CPUS`; `ci/content-gate.sh` usage | The guide gives `OCR_STACK_PROFILE=local OCR_STACK_CPUS=2 bash ci/stack.sh up <story-key> <purpose>`, the reload on `ocr-<story-key>-<purpose>`, the gate, and `bash ci/stack.sh down ocr-<story-key>-<purpose>`. The names and usage lines match the scripts, and "at most two" equals `MAX_STACKS` | A scratch `stack.sh` whose usage changed, or a guide that says "three", fails with "gate's stack" |
| 12 Reload paths | `### Every way to load a season`; README's fenced reload line; `Installer.cls` `ActivateSeason`/`ReloadSeason` signatures and `SEASONS` | The README line appears word for word. The argument names are `id, contentDir, replace` and `id, contentDir, report`, as the signatures have them. The `SEASONS` value is quoted word for word | A scratch README with another line, or a scratch Installer with a renamed argument, fails with "reload paths" |

</intent-contract>

## Code Map

- `docs/content-guide.md` -- the deliverable (530 lines). `:83-84` is the `slipsPerDayMin`/`Max` rows (DW-187 a). `:93-96` is the slip-range paragraph; its last sentence, "Set the weather and the lots' expiry dates so that a day with a lot crossing the expiry line has a sample under the humidity threshold.", is the one DW-187 b qualifies. `:256-277` is `### An example scene`, the model for the two new examples. `:339-349` is `### Slots`. `:450` is check 10. `:452` is check 12, the sample rules. `:454-485` is `## Reloading a season`, with its exit table at `:469-473`. `:498-525` is `## Before you save`. `:517` has "A season with no range, such as a small test season, is not held to it.", the R3 statement that the test does not check yet.
- `tests/ci/content-guide.test.sh` -- 101 checks. `table` (`:51`) prints every `|` row under a heading until the next heading line, and skips only the first two. A second table under one heading therefore breaks it, so every new table needs its own `###` heading. The section readers (`gate_agrees`, `three_kind_agrees`, `reraised_agrees`, `later_gate_agrees`: `awk '/^#/ { on = ($0 == "## Before you save") … }'`) stop at **any** heading line, so no new heading may go inside `## Before you save`. `fields_agree` (`:182`) reads columns 1, 3 and 4, so a fifth column is safe. `example_agrees` (`:246`) hard-codes its heading; extend it with an optional heading argument (Rule 2). `OBJECTS` is at `:133` and `NOTDOCUMENTED` at `:197`. `literal_text` (`:359`) rebuilds a class sentence with placeholders. Number greps run over the whole guide, so new text must not add another match with a different value to: `[0-9]+ or [0-9]+ options`, `overnight line is at most N characters`, `at least N hourly periods`, `N slowest steps`, `prefix … is N to M capital letters`, `(default N)` on an `OCR_CONTENT_RELOAD_TIMEOUT` line, or `took N seconds`.
- `src/OcuRush/Content/*.cls` -- the schema `Property` lines, which give the JSON types. `Weather{Sample,Properties,Period,Value}.cls` give the sample's fields: `source` 128, `fetchedAt` 20, `coordinates` 32, `properties`; `updateTime`/`generatedAt` 32, `periods`; `number` min 1, `startTime`/`endTime` 25, `relativeHumidity`; `unitCode` 32, `value` 0 to 100. Every class has `%JSONIGNOREINVALIDFIELD = 0`, so a raw forecast answer with extra fields is refused. `Design.cls:36-37` is the `slipsPerDayMin` doc, which has the same gap as DW-187 a; it stays unchanged, see D12.
- `src/OcuRush/Content/Loader.cls` -- `WalkValue` `:639-670` gives the type faults "The value must be an integer." / "a string." / "true or false." / "a JSON object." / "a JSON array." (`WalkField`). `CheckSample` `:905-943` gives the time formats `YYYY-MM-DDTHH:MM:SSZ` and `YYYY-MM-DDTHH:MM:SS+HH:MM`, coordinates `lat,lon` with at most 4 decimals, and `WEATHERUNIT` `:67` `wmoUnit:percent`. `CheckDays` `:1208` is the `tDesigned` line: both slip ends are numbers and `rules.humidity` is an object.
- `src/OcuRush/Engine/Weather.cls` -- `HOURS = 24` (`:41`). `Hours` (`:521`) is `Parse(text, ..#HOURS, ..#HOURS)`: a recorded day reads the sample's first 24 periods, whatever their dates. `Peak` (`:507`) takes the highest humidity.
- `src/OcuRush/Engine/Composer.cls` -- XData `Texts`: `.labels` (`all`, `expiry`, `supplier`, `humidity`) and `.rules[]` (`id`, `text`). `:347` describes `amount` with the rule text "what the later effect cost".
- `src/OcuRush/Engine/Lots.cls:12` -- `MINDAYS = 21`. `Expiry.Detect`, `LateTrucks.Detect` and `Humidity.Detect` give one event per kind per day, with the lead lot or truck first. `Scenes.Choose` applies the first match in the declared order. `Advance` class doc: an event that matches no scene stops the advance.
- `src/OcuRush/Engine/PlayThrough.cls` -- `ADVANCETARGET 2`, `CLICKTARGET 0.5`, `RESETTARGET 1`, `LIMITFACTOR 2`, `MAXGAMES 20`, `SEARCHSECONDS 300` (`:84-93`, `:78-81`). Fault sentences: `:155` unreachable, `:162` timing, `:380-381` `StopNote`, `:793` scene failed, `:1061` never taken. `ThreeKindFault` `:736-746` has the no-range return `:738`, and `SlipFault` `:728` has the same.
- `src/OcuRush/Install/Installer.cls:22` -- `SEASONS = "local:rush-week,demo:rush-week,test:fixture-3day"`. `:674` is `ActivateSeason(id As %String, contentDir As %String = "", replace As %Boolean = 0)` and `:924` is `ReloadSeason(id As %String, contentDir As %String = "", Output report As %DynamicObject)`. `ReloadContent` (`:848-858`) keeps the dataset when only scenes and rules changed, and otherwise activates with replace 1.
- `src/OcuRush/Test/GingerbreadWeek.cls:113-114` -- `tWantSlips(1) = ""`, `tWantKinds(1) = "expiry,humidity"`. These are the instance test's pins for Monday. Read only.
- `ci/stack.sh:5-20,30,33,36` -- the usage lines, `MAX_STACKS=2`, `PROFILES="local demo test"`, `OCR_STACK_PROFILE`, `OCR_STACK_CPUS`; ports are bound to 127.0.0.1. `ci/content-gate.sh:64` has the usage `ci/content-gate.sh <stack> <season>`; it refuses any stack name that is not `ocr-…`, including the dev slots. `ci/content-reload.sh` is covered by the existing checks.
- `README.md:106` -- `bash ci/content-reload.sh "$(docker compose ps -q iris)" gingerbread-week`. For a throwaway stack, use `docker compose -p ocr-<key>-<purpose> ps -q iris`; the compose service is `iris`.
- `docs/handoff/platform-facts.md` -- the queue-wait measurements. `## The advance and the reset (measured, Story 6.2c)` `:329` gives dispatches 1.00 s apart and a three-kind day of 2.79 s; `:348` gives the three-kind day's `queue` as 2.19 to 2.37 s. `## Timings on slower CPUs (measured, Story 8.2b)` `:472` gives the three-scene live trials' queue wait as 2.05 to 3.01 s and the amd64 figure of 4.118 s. `## The hosted runner and the demo host (measured, Story 8.2c)` `:531-532` gives three-scene `queue` 2.404 to 3.013 s.
- `content/gingerbread-week/season.json` (49 lines, the example season) and `content/weather/nws-2026-12-07.json` (peak 93, the example sample). Read only.

## Tasks & Acceptance

**Execution:**
- `docs/content-guide.md` -- In `### The design`, extend the `slipsPerDayMin` Holds cell: with the `humidity` rule, a slip range also needs a humidity scene with only day conditions on every day (check 10). Replace `:95-96`'s last sentence with the qualified rule and the Gingerbread Week Monday example -- DW-187 (a), (b); matrix 9, 10.
- `docs/content-guide.md` -- Add a last column, `JSON type`, to every field table. Add one line after "The season file" intro that says what each type means and quotes the loader's type faults. Add `### An example season`, holding the whole `content/gingerbread-week/season.json` and naming it -- DW-187; matrix 2, 3.
- `docs/content-guide.md` -- Add `### What each slot shows` after `### Slots` (kind, slot, the page's label), plus one line for the later slot `amount` -- DW-187; matrix 1.
- `docs/content-guide.md` -- Add `## A weather sample`, after the scene file: the four field tables (`### A weather sample`, `### The sample's properties`, `### An hourly period`, `### A humidity value`), `### An example sample` (nws-2026-12-07 with its first period only), the time and coordinate formats, the unit, "a recorded day reads the sample's first 24 periods and takes the highest value as its peak", and "name the sample in `ASSETS.md`; `tests/ci/repo.test.sh` fails otherwise" -- DW-187; matrix 4.
- `docs/content-guide.md` -- Add `## Which scene an event becomes`: the three detectors (a listed truck that slips on its due day; a lot that stops being good stock, quoting `good-stock` with `{days}` = 21; a day whose peak is at or above the line). Say that there is one event per kind per day, with like events grouped and the scene about the lead one (quote `expiring-lot`, `largest-truck`, `damp-lot`). Then point to the first-match rule and to check 10 -- DW-187; matrix 5.
- `docs/content-guide.md` -- In `## Before you save`, with no new heading, add the stack commands: up with `OCR_STACK_PROFILE=local OCR_STACK_CPUS=2`, reload with the `-p` form, gate, down. Say that the name is `ocr-<story-key>-<purpose>`, that there are at most two stacks, and that ports are bound to 127.0.0.1 -- DW-187; matrix 11.
- `docs/content-guide.md` -- Add `## What fails a play-through` after `## Before you save`. Give each fault, either quoting the class sentences of matrix 6 or pointing to the five already quoted above. Add the timing table, the queue-wait sentence with its measured ranges and section citation, and the advice to keep a recorded day to two scenes -- DW-187, R3; matrix 6, 7.
- `docs/content-guide.md` -- Add `### Every way to load a season` at the end of `## Reloading a season`, after the exit table. Cover: the README line; the `-p` form for a stack; `ReloadSeason(id, contentDir, report)` in an iris session in `SC`, which is what the script runs; and `ActivateSeason(id, contentDir, replace)`, the one activation path, run by the install step with `SEASONS` and by `ReloadSeason` with replace 1 -- DW-187, R6; matrix 12.
- `tests/ci/content-guide.test.sh` -- Add the checks for matrix 1-12, each with its break cases. Make these changes too: add the four weather classes to `OBJECTS`; set `NOTDOCUMENTED` to empty and drop "but the weather sample's" from the `objects_listed` label; extend `example_agrees` with an optional heading; add a `types_agree` that is run for every object. Update the header comment to list the new comparisons -- matrix 1-12.

**Acceptance Criteria:**
- Given the final tree, when `bash tests/ci/content-guide.test.sh` runs, then it passes. The total is the 101 existing checks plus the new ones, and no existing check or break case was removed.
- Given each new statement, when a scratch copy breaks it on the guide's side, or on the code's side where a code value is read, then its check fails and names its part.
- Given `git diff --stat`, when the story is done, then only `docs/content-guide.md`, `tests/ci/content-guide.test.sh` and this spec changed, and `bash ci/gate.sh content` still passes all three seasons with their committed reports.
- Given the guide, when a season writer reads it, then it says that a season with no slip range is exempt from the three-kind rule, and that a three-scene day waits 2 s or more in the product's queue, with that measurement cited.

### Review Findings

Code review 2026-12-15 (follow-up review, tier full: blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor). Every entry is in-story with fix-risk low (a guide sentence or a test check, and the suite is re-run).

- [x] [Review][Patch] (medium) "'Before you save' quotes the others" is a false completeness claim. `PlayThrough` has faults that neither section quotes: the runtime error, `Turn.Advance … failed`, `… was still at dayStart …`, the decision and confirmation faults, `The season did not end at seasonEnd with a result.` Reword it to "some of them" and drop the unpinned count "four more" [docs/content-guide.md:739]
- [x] [Review][Patch] (medium) The weather-address check cannot fail on the guide's side any more. The new example sample always holds `https://api.weather.gov/`, so `numbers_agree` stays green when check 12 or the `source` row names another host (Rule 19). Compare each "starting"/"starts with" address outside fenced blocks with `WEATHERHOST`, and add a break case that changes check 12 only [tests/ci/content-guide.test.sh:281]
- [x] [Review][Patch] (medium) The break case "an event kind the vocabulary lost is found by the guide's count of kinds" reads another check's scratch file, and it passes even when that file is missing, because an empty count prints the same words (Rule 19, hermeticity). Add an empty-read guard with its own message, and build the break case's own copy [tests/ci/content-guide.test.sh:823,1346]
- [x] [Review][Patch] (low) A stray `"$VOCAB"` operand makes the scratch humidity detector Humidity.cls with Vocabulary.cls appended [tests/ci/content-guide.test.sh:1284]
- [x] [Review][Patch] (low) "and each event becomes one scene" contradicts the section's own "An event that matches no scene stops its advance". Delete the clause [docs/content-guide.md:402]
- [x] [Review][Patch] (low) The `ReloadSeason` bullet does not say that `contentDir` is a folder inside the container (empty means the installed `content/` folder), or that `report` is an output argument passed as `.report`. Say both, and read both from the Installer [docs/content-guide.md:678]
- [x] [Review][Patch] (low) The loopback check reads a comment in `ci/stack.sh`, not the binding. Read the `ports:` entries of `docker-compose.yml`, and add a break case [tests/ci/content-guide.test.sh:717]
- [x] [Review][Patch] (low) No break case shows `load_docs_agree`'s else-branch condition red. Add one that moves the replace-1 call out of the else branch [tests/ci/content-guide.test.sh:868]
- [x] [Review][Patch] (low) `example_types_agree` drops a pair whose type word is not one of its six ("`rules` a map" stays green). Require every backticked field of the sentence to be read [tests/ci/content-guide.test.sh:790]
- [x] [Review][Patch] (low) The guide's "in the namespace `SC`" is not compared with the `-U SC` that `reload_paths_agree` already reads from the script [tests/ci/content-guide.test.sh:741]
- [x] [Review][Patch] (low) The JSON type paragraph says "each table" while it sits under "The season file". The column is on every field table of the guide [docs/content-guide.md:43]
- [x] [Review][Patch] (low) `stack_agrees` repeats the inline "Before you save" reader instead of the new `section()` (Rule 2) [tests/ci/content-guide.test.sh:696]
- [x] [Review][Patch] (low) The test's header comment leaves out QA's comparisons (the detectors' doc comments, the cited check numbers, the load methods' doc comments, the shared samples, the example's types) and still says "season and scene files" [tests/ci/content-guide.test.sh:1-27]
- [x] [Review][Patch] (low) AC1 and AC3 have no `mutation:` line under Verification (Rule 19, closed in this pass) [spec ## Verification]

**Rejected** (verdict, reason, Rule 15 disposition):
- (false) Files outside AC3's set changed: the cycle log, ledger and sprint-status are the lead's bookkeeping (Rule 16). AC3 governs the story's own files. Dismissed.
- (false) "the content gate refuses any other name" overstates because `.` is accepted: `.` is refused unless `GITHUB_ACTIONS=true` (`ci/content-gate.sh` 79-82), and the guide's block is for "a throwaway stack of your own". Dismissed.
- (low) The failed-scene quote omits `ComposeText`'s tail: `<message>` stands for the rest of the line, and the quote is the class literal that matrix 6 prescribes. wontfix-accepted, reopen_if=a writer-facing fault line no longer starts with the quoted literal.
- (low) Some true statements are unpinned ("writes no report", "as its path in backticks", "whatever their dates", "so only your own machine reaches it", the "What it times" column, "in the order the game tries them"). Each is true today, and more prose pins would cut against R7. wontfix-accepted, reopen_if=a diff to `ci/content-gate.sh`'s copy step, `Weather.Hours`, `repo.test.sh`'s `weather_listed` or the compose ports leaves the guide unchanged.
- (low) `numword`/`wordnum` repeat the word mapping inline in `gate_agrees`. The fix would refactor an existing check for no named harm. wontfix-accepted, reopen_if=a third number-word mapping is added to the test.
- (low) Spec and cycle-log counts: QA's paragraph says "+8 checks and 41 break cases". The file has +6 plain checks (41→47) and +43 break cases (141→184), 49 in all and 231 passed. The 182 figures are the implement stage's record. Fixing them would edit the spec's history and the lead's log, so the correct split is recorded here instead.
- (false) The `ReloadSeason` bullet hard-codes `gingerbread-week`: it is the README's line word for word (matrix 12). By design.
- (low) The guide's opening paragraph under-describes what the test now compares: spec Always keeps every existing sentence not named as changed. By design.
- (low) "A recorded day" is undefined, and live-mode fallback is not explained: the guide already distinguishes recorded and live weather in "The design", and adding the explanation is new public text beyond DW-187. wontfix-accepted, reopen_if=the guide gains a live-weather section, or a later story points writers at live play.
- (false) "Keep a recorded day to two scenes" hides two-scene measurements: every cited two-scene gate run passed the 4 s limit (max 3.405 s, 8.2c M4). Nothing stated is false.
- (low) Detector paths are typed out instead of variables: cosmetic, and a move fails loudly. wontfix-accepted, reopen_if=a detector class is renamed or moved.
- (false) The stack block gives no reasons, no closing `ci/gate.sh content` and no warning about edits after `up`: D10 states the commands as instructions, and the same section gives the gate run (line 703) and the build-from-what-you-save warning (line 729, pinned).
- (low) Never-taken and unreachable faults appear only on a run with no other fault (`tClean`): the guide does not say that they appear together, and adding the rule is new text plus a pin. wontfix-accepted, reopen_if=a writer-facing report or issue shows confusion over faults that appear after a fix.
- (false) A writer who edits after `stack.sh up` meets a stale stack: line 729 of the same section says to build from the folder being saved.
- (false) A Docker engine with fewer than 2 CPUs: `stack.sh` refuses loudly ("docker refused OCR_STACK_CPUS=…") and removes the stack.
- (false) A refused reload's report is mistaken for a result: its `result` is `refused`.
- (false) "The install step always runs it" is false on `StepActivateSeason`'s early returns: those returns fail the install, so no install completes without it.
- (false) `queue_wait_agrees` matches figure prefixes: each token keeps its ` s` unit ("1.0 s" does not match "1.00 s"), and the small figures are also pinned by the floor, the limit and `has_all` checks.
- (low) `class_fields` types a `list Of %Boolean` as `boolean`: no schema class has one. wontfix-theoretical; real if a schema class adds a boolean list.
- (low) `damp_crossing_agrees` hard-codes `[:24]`: a changed `HOURS` turns `weather_agrees` red first. wontfix-theoretical.
- (false) An unlabeled vocabulary slot passes `slot_labels_agree`: `Composer.Label` throws for a slot with no label, a loud failure.
- (low) The signature parser and the section reader break on a `ByRef`/quoted default, or a `#` line in a fenced block. Either change turns the test red rather than green. wontfix-theoretical.
- (false) The spec says `done` while review runs: the frontmatter `status` is build-auto's machine state, and review state lives in sprint-status.
- (low) The weather format sentences are not paired with their fields, and the `unitCode` cell is not read: the loader's fault names the path and the format anyway, and the pairing parse is complexity for an unlikely edit. wontfix-accepted, reopen_if=`Loader.CheckSample` changes which field takes which time format.

## Spec Change Log

## Review Triage Log

### 2026-12-15 -- Review pass
- verdicts: 27 findings -- high 0, medium 5, low 18, false 4, maybe-false 0 (the medium rows are three root causes; two are duplicates of earlier rows)
- findings:
  - `[medium]` `[patch]` (blind) "Every way to load a season" says each way ends in `ActivateSeason`; the reload keeps the dataset and does not call it -- verified in `Installer.ReloadHeld` (the keep branch calls `Keep`, `EnsureKpis`, `EnsureProductionItems`). Patched: the opening sentence now says that the install step always runs it and a reload runs it unless the reload keeps the dataset.
  - `[low]` `[patch]` (blind) type-fault paragraph leaves out `The value must not be null.` -- verified in `Loader.WalkField`. Patched: the guide quotes it and `type_faults_agree` reads it, with a break case.
  - `[low]` `[reject]` (blind) the sample section quotes four of six `CheckSample` faults (source address, 24 periods) -- the table row for `source` and the caption already state both rules; nothing the guide says is false.
  - `[low]` `[reject]` (blind) the guide does not say how to make a sample or what `ASSETS.md` records -- outside the intent (DW-187 and the task list ask only that a sample be named in `ASSETS.md`).
  - `[low]` `[reject]` (blind) the guide gives no way to find kit uids -- pre-existing text, not caused by this change.
  - `[low]` `[reject]` (blind) "keep a recorded day to two scenes" has no how-to -- the advice is a task line of the spec (spec-bound).
  - `[low]` `[patch]` (blind) `<story-key>` is undefined for a writer -- patched: the guide says that `<story-key>` and `<purpose>` are names of the writer's own that match the script's pattern, and `stack_agrees` reads the pattern from `ci/stack.sh`, with two break cases. The citation of handoff headings stays: matrix 7 requires it.
  - `[low]` `[reject]` (blind) Monday example says "no listed truck slips", not "none is due" -- the claim is true and pinned (`tWantSlips(1)` empty, D11); the truck dates are not in the repository.
  - `[false]` `[reject]` (blind) two headings "A weather sample" -- both names are fixed by the spec's task list; the test reads the exact heading lines.
  - `[low]` `[reject]` (blind) new checks read source formatting and break on harmless edits -- the same parsers the file already uses (spec Rule 2); a changed line is a signal to look at the guide.
  - `[medium]` `[patch]` (edge) same as the first blind finding (the `ActivateSeason` claim) -- patched with it.
  - `[low]` `[patch]` (edge) same as the second blind finding (null) -- patched with it.
  - `[false]` `[reject]` (edge) a damp day with no good lot has no lot facts in the humidity event -- the guide says what the scene is about when there is a lot; check 10 and the day-only condition rule already keep a designed week clear of the case; nothing it says is false.
  - `[medium]` `[patch]` (edge) `queue_wait_agrees` matches "2 s" inside "12 s" -- verified, the figures were found as substrings. Patched with the verification-gap finding below: figures are matched at a word start.
  - `[low]` `[reject]` (edge) add "take the stack down if a step fails" -- the guide already says to take the stack down when done; added advice is outside the spec.
  - `[low]` `[reject]` (edge) `stack_agrees` ends its section at any heading -- the constraint is recorded in the spec's Code Map and the block is at the end of the section; works today.
  - `[medium]` `[patch]` (verification-gap) the "4 s" limit and the "half" of the queue sentence are matched by substring and cannot fail (Rule 19) -- verified. Patched: the figures match at a word start, the sentence must say "half of the <limit> s limit or more" with the limit read from the guide's timing table (which the timing check ties to `ADVANCETARGET` times `LIMITFACTOR`), and the floor must be at least half of it; two break cases and a mutation line.
  - `[medium]` `[patch]` (verification-gap) "quotes five of them ... four more" is unpinned, and the list is not complete (the runtime-error and the confirmation faults are not in it) -- verified. Patched: the counts and "any of these faults" are gone; the section says what the other section quotes and that these are four more.
  - `[low]` `[reject]` (verification-gap) AC1 and AC3 have no `mutation:` line -- both are process acceptance criteria (a test total, a diff stat and a gate) with no pinning test to mutate; AC2 and AC4 are covered by the twelve lines.
  - `[low]` `[reject]` (verification-gap) a check completeness test of every fault `PlayThrough` can return -- a judgement of which faults a writer must see, not a comparison; the count claim that needed it is removed.
  - `[low]` `[defer]` (verification-gap) `Design.slipsPerDayMin` doc comment has the same gap (D12) -- deferred in the frontmatter for the lead: a `src/OcuRush` edit re-makes the three reports.
  - `[low]` `[reject]` (verification-gap) Monday's "no listed truck slips" is checked by pin strings only -- spec decision D11.
  - `[low]` `[reject]` (intent) claims with no check: the refusal of `"5"` and `1.5`, the three event bullets, fault completeness -- each is read from the loader's fault text or a quoted class sentence; the completeness claim is removed.
  - `[low]` `[reject]` (intent) Monday is pinned by the instance test's pins, not by reading `lateTrucks` -- spec decision D11.
  - `[false]` `[reject]` (intent) the one-analysis-a-second sentence lacks "(inference)" -- `platform-facts.md` records the 1.00 s spacing as measured (Story 6.2c); the guide cites it as measured.
  - `[low]` `[reject]` (intent) the section reader stops at any heading -- same as the edge finding above.
  - `[false]` `[reject]` (intent) the no-range sentence is not new and three existing break-case seds changed -- the spec names both: the sentence is pinned only, and the seds anchor on the new last column; no existing check or break case was removed.

## Design Notes

**Governing decisions:** AD-4 (a season is content, and `ActivateSeason` is the one activation path), AD-6 (one loader and closed vocabularies; the schema refuses unknown fields), AD-7 (the play-through is the gate; its faults and report), AD-12 (`ocr-<key>-<purpose>` stacks, at most two at once, ports on 127.0.0.1), AD-14 and AD-11 (recorded NWS samples listed in `ASSETS.md`), AD-16 (first match in declared order, at most `maxScenesPerDay` events, like events grouped), AD-17 (targets 2 / 0.5 / 1 s, the gate fails past twice the target, `ActivateSeason` 30 s) and AD-19 (gates play recorded weather). No AC contradicts an AD's Rule.

**Lead rulings relied on:** R1 (the deliverable and its test; no `src/OcuRush`, no `content/`; changed statements are named here), R2 (DW-187 in full, including both occurrence notes; the Design class doc stays), R3 (the two statements: the exemption's condition is quoted, the queue wait is cited), R4 (the example is a committed season that the test compares), R5 (public text), R6 (reload and stack paths as the scripts and classes have them), R7 (proportionate: no restating check), R8 (sources, previous stories, verification set).

**Ledger inbox (Rule 17):** DW-187 is addressed by every task above. Item (a) is matrix 9 and item (b) is matrix 10. The summary items are matrix 1-7, 11 and 12.

**Integration ACs (Rule 1/2):** this story adds documentation and its test, not a service. `Consumes:` `OcuRush.Content.*` schema classes, `Loader`, `Composer` XData `Texts`, `Weather`, `Lots`, `PlayThrough`, `Installer`, `Test.GingerbreadWeek` (read only), `ci/stack.sh`, `ci/content-gate.sh`, `ci/content-reload.sh`, `README.md`, `docs/handoff/platform-facts.md`, and `content/gingerbread-week`, `content/weather`. `Consumed-by:` no story. The first and only consumer is a season writer, and `ci/gate.sh shell` runs the test on every gate.

**Extend, don't copy (Rule 2):** the new field-table checks reuse `fields_agree`, `class_fields` and `OBJECTS`. `types_agree` reads the same `Property` lines as `class_fields`, through one shared awk, or `class_fields` gains a type field that `fields_agree` ignores. The two new examples reuse `example_agrees`, extended with an optional heading. The quotes reuse `literal_text` and the `same` set compare. The slot-label and rule-text readers follow `vocab_json`'s XData extraction.

**Decided in-stage** (all new guide text is public text for the lead's veto, R5):
- D1. **JSON types are a new last column** in every field table, so `fields_agree`'s columns 1, 3 and 4 do not move. The values are `string`, `integer`, `boolean`, `object`, `array of objects` and `array of strings`. "integer" means a JSON number with no fraction part; the loader refuses `"5"` and `1.5` with "The value must be an integer."
- D2. **The weather sample gets field tables.** `NOTDOCUMENTED` becomes empty, and the `objects_listed` check label loses "but the weather sample's" (changed check label; that part is false once the tables exist). The header comment's "except the recorded weather sample's classes" is replaced to match.
- D3. **The example season is the whole `gingerbread-week/season.json`** (49 lines), compared as JSON. It is the shortest committed designed week, and every design field it uses is real. An excerpt would need a second filter with no gain.
- D4. **The example sample is `nws-2026-12-07.json` with only its first period**, compared with `jq '.properties.periods |= .[:1]'`. The text says that a real sample holds at least 24 periods.
- D5. **"Each slot's meaning" is the page's label** that Composer gives each slot, compared exactly, plus the rule texts saying which lot or truck a scene is about. A free-text meaning column could not be checked (R2). The later slot `amount` gets one line, checked against the Composer rule text "what the later effect cost".
- D6. **The three-kind exemption's condition lives in `PlayThrough.ThreeKindFault`**, not in the loader. Its first statement returns no fault when `slipsPerDayMin` or `slipsPerDayMax` is unset, and the test checks that line. The loader's companion condition (CheckDays' `tDesigned`: both ends and the `humidity` rule) is checked by matrix 9. R3's "the loader's check" is read as both.
- D7. **The queue wait is measured, not inferred.** Three-scene days waited 2.05 to 3.01 s (Story 8.2b), 2.19 to 2.37 s (Story 6.2c) and 2.404 to 3.013 s (Story 8.2c) in the product's queue. The cause, analyses dispatched 1.00 s apart, is measured too (6.2c M1). The guide cites the platform-facts sections by heading. That a live three-scene day cannot fit under 4 s on any host is the Planner's inference, and if the guide uses it, it is labeled (inference).
- D8. **Changed statement:** the sentence "Set the weather and the lots' expiry dates so that a day with a lot crossing the expiry line has a sample under the humidity threshold." is replaced, because it is false as a requirement (DW-187 b). A dry sample is needed only on a day that has a crossing lot and a listed late truck that is due. Gingerbread Week's Monday is the legal example: damp air and expiry, no slip.
- D9. **Placement rules for the implementer:** a new table always sits under its own `###` heading. No heading goes inside `## Before you save`. The new reload subsection follows the exit table. New text adds no second value to the number greps listed in the Code Map.
- D10. **The stack recipe is the one the committed reports were made with** (11.1c): a `local` profile with 2 CPUs. The reload uses `docker compose -p ocr-<key>-<purpose> ps -q iris`. The guide states these as instructions, not as claims about speed.
- D11. **The guide's Monday claim is checked against the instance test's pins** (`GingerbreadWeek.tWantSlips(1)`/`tWantKinds(1)`, which passed in 11.1c) and the sample's computed peak, because the kit's truck dates are not in the repository.
- D12. **Gap left in code (R2):** the doc comment of `OcuRush.Content.Design.slipsPerDayMin` does not mention the humidity coverage check either. It stays as it is, because any `src/OcuRush` change forces the three reports to be made again. Lead to ledger if wanted.

## Verification

**Shared surfaces:** `docs/content-guide.md`'s headings and tables, which only `tests/ci/content-guide.test.sh` reads (searched in `tests`, `ci`, `src`, `web`, `docs` and `README.md`); the test's `OBJECTS`, `NOTDOCUMENTED` and check count (101 before). Every test added or changed passes on a fresh environment, in either order: the file is self-contained and writes only to its own `mktemp -d` scratch folder.

Every command runs in the foreground with `timeout: 600000`, from the repository root, with its output in a file under the session scratchpad. No stack, slot or instance is used.

**Commands:**
- (loop) `bash tests/ci/content-guide.test.sh` -- expected: `0 failed`, with the passed count above 101 (each new check and each new break case adds one); record the final count here. Final count after review: 182 passed, 0 failed.
- (once) `bash ci/gate.sh shell` -- expected: PASS. If it does not finish in one call, run each `tests/ci/*.test.sh` as its own call.
- (once) `bash ci/gate.sh content` -- expected: PASS for `fixture-3day`, `rush-week` and `gingerbread-week`, with the reports unchanged.
- (once) `bash ci/gate.sh paths` -- expected: PASS.
- (once) `git diff --stat` -- expected: only `docs/content-guide.md`, `tests/ci/content-guide.test.sh` and this spec.

**Pinning mutations** (lead ruling at the spec gate: save a byte copy of the file to the session scratchpad first, apply the mutation, observe red, restore from that byte copy with `cp`, and confirm with `cmp` and `git diff --stat` that the file is exactly as before; never `git checkout`, `git restore` or `git stash` a file that holds this story's uncommitted work; record a `mutation:` line here):
- mutation: Matrix 1: one Composer label in the guide changed ("Was due" to "Due") → the slot-label check red. Applied to docs/content-guide.md after a byte copy: red ("slot labels: ... only in the code: supplier|due|Was due"), 176 passed, 1 failed; restored with `cp`, `cmp` identical.
- mutation: Matrix 2: `seed`'s type cell changed to `string` → the JSON-type check red. Red ("JSON type of Design ... only in the guide: seed|string"), 176 passed, 1 failed; restored, `cmp` identical.
- mutation: Matrix 3: `"seed": 1217` changed to `1218` in the guide's example → the example-season check red. Red ("example: the guide's example season is not content/gingerbread-week/season.json"); the break case "an example season the guide does not name" also reads red, because its scratch copy inherits the mutation; restored, `cmp` identical.
- mutation: Matrix 7: "2.05 to 3.01 s" changed to "2.5 to 3.01 s" → the queue-wait check red. Red ("queue wait: the range '2.5 to 3.01 s' is not in the section '## Timings on slower CPUs (measured, Story 8.2b)'"), 176 passed, 1 failed; restored, `cmp` identical.
- mutation: Matrix 8: the "is not held to it" sentence removed → the no-range check red. Red ("no slip range: the guide does not say that a season with no range is not held to it"), 176 passed, 1 failed; restored, `cmp` identical.
- mutation: Matrix 10: the guide's example day changed to Tuesday → the damp-crossing check red. Red ("damp crossing: the guide does not give Gingerbread Week's Monday (day 1) as a damp crossing day ..."), 176 passed, 1 failed; restored, `cmp` identical.
- mutation: Matrix 12: the guide's README line changed to name `rush-week` → the reload-paths check red. Red ("reload paths: the guide does not give the README's line ..."); the break case "a reload line the README changed" also reads red under it; restored, `cmp` identical.
- mutation: Matrix 4: the guide's `number` row of `### An hourly period` deleted → "fields of WeatherPeriod" and "JSON type" red (175 passed, 2 failed); restored, `cmp` identical.
- mutation: Matrix 5: the guide's quote "The scene is about the late truck with the most units." shortened → "event to scene" red (the rule text largest-truck); restored, `cmp` identical.
- mutation: Matrix 6: the guide's `reset` limit changed from 2 to 3 → "play-through faults (the timing table)" red; restored, `cmp` identical.
- mutation: Matrix 9: the sentence of the `slipsPerDayMin` row on the humidity scene removed → "slipsPerDayMin" red; restored, `cmp` identical.
- mutation: Matrix 11: "At most two such stacks" changed to "At most three such stacks" → "gate's stack" red (175 passed, 2 failed, the second is the break case that reads the same sentence); restored, `cmp` identical.
- mutation: Matrix 7 (review patch, the advance limit and the half): "half of the 4 s limit or more" changed to "half of the 5 s limit or more" in the guide → "queue wait: the guide's sentence does not say 'half of the 4 s limit or more'" red (181 passed, 1 failed); restored from a byte copy, `cmp` identical. Break cases: a changed limit, a floor of 1 s.
- mutation: Matrix 2 (review patch, the null fault): the guide's "A null gives `The value must not be null.`" removed → "JSON type faults: the guide does not quote the loader's 'The value must not be null.'" red (181 passed, 1 failed); restored from a byte copy, `cmp` identical.
- mutation: Matrix 11 (review patch, the name pattern): the guide's "each matches `[a-z0-9][a-z0-9-]*`" changed to "`[a-z]*`" → "gate's stack: ... each name part matches" red (180 passed, 2 failed, the second a break case whose scratch copy was built from the mutated guide); restored from a byte copy, `cmp` identical. Break cases: a changed pattern in the script's usage line, and in the guide.

**QA stage (2026-12-15):** a sweep of the guide's new text (102 sentence and number mutations, then 140 clause mutations, each on a scratch mirror of the tree) found guide statements that no check pinned. `tests/ci/content-guide.test.sh` (QA) gained 8 checks and 41 break cases (182 became 231 passed, 0 failed, both runs): `types_named_agree` (the JSON type paragraph names the tables' types, every table's last column is headed `JSON type`, the loader refuses a non-integer), `example_types_agree` (the sentence after the example season, what its design gives), `weather_use_agrees` (the sample's shape, shared samples, the damp line), `event_detectors_agree` (the three detector bullets, one event of each kind, the lead one, the count of kinds), `check_refs_agree` (check 9 and check 10 as cited), `load_docs_agree` (the two methods' doc comments and calls); and extensions of `stack_agrees` (the prose "install profile and a cap of 2 CPUs"), `queue_wait_agrees` (the advice is one scene fewer than the day that waits, the cited sections record that day, one analysis a second, the file name), `damp_crossing_agrees` (what Monday raises, "damp air is allowed", the reason for a dry sample) and `weather_agrees` (the repo test's name). The test is one sequential script whose scratch copies are made in its own `mktemp -d`; it ran twice in a row with the same result.
- (QA) tests/ci/content-guide.test.sh -- extended; no new test file.
- mutation: (QA) Matrix 2: "`array of strings`" removed from the list of JSON types in the guide's paragraph → "JSON type column: ... only in the guide: array of strings" red (230 passed, 1 failed); restored from a byte copy, `cmp` identical.
- mutation: (QA) Matrix 3: "`dayZero` a string" changed to "`dayZero` an integer" in the sentence after the example season → "example types: the guide says 'dayZero' is integer, and it is string" red; restored, `cmp` identical.
- mutation: (QA) Matrix 4: "and several seasons, may name one" changed in the weather section → "weather sample use" red; "`tests/ci/repo.test.sh`" renamed in the guide → "weather sample: ... does not name tests/ci/repo.test.sh" red; restored, `cmp` identical.
- mutation: (QA) Matrix 5: the humidity bullet's "at or above" changed to "above" → "event detectors (the guide)" red; "(check 9 of" changed to "(check 8 of" → "check references" red; restored, `cmp` identical.
- mutation: (QA) Matrix 7: "Keep a recorded day to two scenes." changed to "three scenes" → "queue wait: the advice ... is not one scene fewer" red; restored, `cmp` identical.
- mutation: (QA) Matrix 10: "so Monday raises `expiry` and `humidity` and no more" changed to `expiry` and `supplier` → "damp crossing" red; restored, `cmp` identical.
- mutation: (QA) Matrix 11: "a cap of 2 CPUs" changed to "4 CPUs" → "gate's stack: ... does not say 'with the `local` install profile and a cap of 2 CPUs'" red; restored, `cmp` identical.
- mutation: (QA) Matrix 12: the "With `replace` 0 it stops ..." sentence changed → "load docs (the guide)" red; restored, `cmp` identical.

**Code review (2026-12-15):** the review's patches bring `bash tests/ci/content-guide.test.sh` to 242 passed, 0 failed (231 plus 11 break cases; the break case "an event kind the vocabulary lost is found by the guide's count of kinds" now builds its own copy). Each mutation below was applied to `docs/content-guide.md` after a byte copy to the session scratchpad, then restored with `cp` and confirmed with `cmp`.
- mutation: (review) Matrix 4: check 12's address alone changed to `https://api.example.gov/` → "numbers: the guide's weather source's address ... is not WEATHERHOST" red (241 passed, 1 failed). Before the review this edit stayed green, because the example sample's block holds the host.
- mutation: (review) Matrix 12: "(empty: the `content/` folder the instance was installed with)" removed → "load docs (the guide)" red (241 passed, 1 failed).
- mutation: (review) Matrix 3: "`rules` an object" changed to "`rules` a map" → "example types: 3 of the 4 fields ..." red (241 passed, 1 failed).
- mutation: (review) Matrix 12: the reload's namespace `SC` changed to `USER` in the guide → "reload paths: the guide does not run ReloadSeason in the namespace that ci/content-reload.sh runs it in ('SC')" red (240 passed, 2 failed). The second failure is the script-side break case, whose check reads the mutated guide.
- mutation: (review) Matrix 11, code side: the break case "a port the compose file publishes beyond 127.0.0.1 is found" runs a copy of `docker-compose.yml` with `0.0.0.0:`. Matrix 12, code side: "a replace-1 activation outside the reload's else branch is found" turns `load_docs_agree`'s else-branch condition red. Both are break cases, so these code-side mutations run in every suite run.
- AC1 (exemption, Rule 19): the suite passing is pinned by every mutation above. Its "no existing check or break case was removed" clause is a property of the diff, not a test. Checked at review: the `check` labels at `cc7be27` and in the tree differ only in the one label D2 renames.
- mutation: (review) AC3: on a scratch copy of `ci/`, `content/` and `src/OcuRush`, a trailing space appended to a `content/fixture-3day` scene → `ci/gate.sh content` FAIL ("content: fixture-3day: hash ... differs from its report's ..."), where the same copy unmutated passed. This is the lead's AD-7 mutation, repeated off the real tree, which is unchanged under `content/` and `src/`.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** `docs/content-guide.md` gained a `JSON type` column in every field table and the type paragraph, the example season, the slot-label table, the weather sample section (four field tables, example sample, formats, peak rule, `ASSETS.md`), "Which scene an event becomes", the throwaway-stack commands in "Before you save", "What fails a play-through" (faults, timing table, measured queue wait) and "Every way to load a season". The `slipsPerDayMin` row and the damp-crossing sentence (DW-187 a, b) were corrected. `tests/ci/content-guide.test.sh` has 14 new checks (matrix 1-12) and their break cases; the existing parsers were extended (`vocab_json`, `class_fields`, `example_agrees`) and `section` was added.

**Files changed.**
- `docs/content-guide.md` -- the deliverable.
- `tests/ci/content-guide.test.sh` -- 101 checks became 182; header comment, `OBJECTS`, `NOTDOCUMENTED` and one check label updated; three existing break-case seds anchor on the new last column.
- This spec -- frontmatter, triage log, `mutation:` lines.

**Review.** 27 findings from four layers. Patched (first pass): the `ActivateSeason` claim (medium), the queue-wait assertion that could not fail (medium), the unpinned count and completeness claim in "What fails a play-through" (medium), the null fault (low), `<story-key>` (low). Deferred: the `Design.slipsPerDayMin` doc comment (low, frontmatter). Every other finding is rejected with its reason in the triage log.

**Follow-up review recommended: true.** Three medium entries were patched, and the patched guide sentences and the new queue and stack assertions were checked by their break cases and mutations only, not by a second review.

**Verification.** `bash tests/ci/content-guide.test.sh`: 182 passed, 0 failed. `bash ci/gate.sh shell`: PASS (every shell test). `bash ci/gate.sh content`: PASS, reports unchanged (no change under `content/`). `bash ci/gate.sh paths`: PASS. Mutations of twelve matrix rows plus three review patches went red and restored byte-identical. No stack, slot, IRIS call or unit suite.

**Residual risks.** The stack and reload commands are checked against the scripts' usage lines, not run. The Monday damp-crossing claim rests on the instance test's pins (D11). The text carries measured queue-wait figures from three platform-facts sections.
