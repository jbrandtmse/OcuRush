---
title: 'Story 2.1: The content schema, the loader and the fixture'
type: 'feature'
created: '2026-12-03'
status: 'done'
baseline_revision: 'a1990841f4d2d9ce56ca12273ef0fdb3c201ccaf'
baseline_commit: 'a1990841f4d2d9ce56ca12273ef0fdb3c201ccaf'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-OcuRush-2026-12-03/ARCHITECTURE-SPINE.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** A season (days, design, rules, scenes, choices, effects, text, art names) must be data the engine interprets, and nothing yet defines its shape or checks it. Every later story of Epic 2 is tested through the fixture season, and a content mistake must never reach the engine (AD-6).

**Approach:** Add the schema classes `OcuRush.Content.*` (each extends `%JSON.Adaptor`, unknown fields refused), the engine-owned `OcuRush.Content.Vocabulary`, and `OcuRush.Content.Loader`, which walks a season folder itself, collects every fault with its file and JSON path, and returns the loaded copy only when there are none. Add `content/art-ids.json`, the season `content/fixture-3day/`, one class per effect verb under `OcuRush.Engine.Effect`, and the tests that pin all of it.

## Boundaries & Constraints

**Always:**
- `OcuRush.Content.Loader.Load(contentDir, seasonId, Output season, Output faults) As %Status` is the one reader of content files. `contentDir` is the folder that holds `art-ids.json` and the season folders, and the caller passes it. Content depends on nothing of ours (spine paradigm), so the loader never calls `OcuRush.Engine.Config`.
- On any fault the loader returns an error status, `season` is not an object, and `faults` lists every fault as `{"file", "path", "message"}`. `file` is relative to `contentDir` with `/` separators (`fixture-3day/scenes/expiry-whole-lot.json`, `art-ids.json`). `path` is a JSON path from `$` with 0-based indexes (`$.options[1].effects[0].verb`). `message` is plain words. With no fault it returns `$$$OK`, `season` is the loaded copy, and `faults` is an empty array.
- The loader checks everything listed under "Loader checks" in Design Notes. Each fault is reported once, and the loader keeps checking after the first one. Its order is deterministic.
- The loader reads no clock, writes no global and nothing to the current device, and changes no file.
- Every schema class keeps `%JSONIGNOREINVALIDFIELD = 0`. The loader's own walk refuses unknown fields too, because `%JSONImport` stops at the first error and gives no path.
- No class holds a day count, a date or a season fact (AD-4): these live in `season.json`. The vocabulary is the only list of kinds, moods, conditions, slots, verbs and parameter types.
- Each effect verb is one class `OcuRush.Engine.Effect.<PascalCase of the verb>` whose `VERB` parameter is the verb, and it extends `OcuRush.Engine.EffectVerb`.
- Content text is original, US English and plain words. Narrative text holds no ASCII digit outside a `{slot}` unless its object says `"literal": true`.

**Never:**
- No change to the installer, `OcuRush.Product.*`, `OcuRush.Api.*`, `ci/`, the `Dockerfile`, `.dockerignore` or `docker-compose.yml`. `LoadClasses` already compiles every new file (AD-15), and the image already holds `content/` at `/opt/ocurush/content/`.
- No season activation, generator, trigger evaluation, slot filling or effect application. Those are Stories 2.2 to 2.6. The verb classes declare their verb and contract only.
- No supplier or humidity scene in the fixture. Until Epic 3 adds their detectors, such a scene could never occur, and 2.7's play-through would report it unreachable.
- No edit to `irislib/`, `irissys/`, `_bmad/`, `.claude/`, `CLAUDE.md` or the spine. Spine edits are the lead's (Design Notes).
- No use of the dev slot for anything that creates state, and no other IRIS instance. Tests run on `ocr-2-1-*` throwaway stacks.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Fixture | `Load(<root>content/, "fixture-3day")` on an installed stack | `$$$OK`; `season.id` = `fixture-3day`; 3 days (2026-12-14, -15, -16) after `dayZero` 2026-12-11; `rules.maxScenesPerDay` = 3; `design.seed` = 1214 and `design.idPrefix` = `FX`; `sceneObjects` = `expiry-whole-lot`, `expiry-short-dated`, in the declared order, which is not alphabetical | No error expected |
| Faulty season | A scratch `contentDir` whose season `bad` plants one of each fault listed in Tasks (ContentLoader) | Error status; `season` is not an object; the set of `(file, path)` pairs in `faults` equals the planted set exactly, so each fault is reported once and the near misses add none | Every fault collected, none stops the walk |
| Literal | An object with `"literal": true` whose narrative text holds a digit | No fault for that text; its slots are still checked | — |
| Unreadable | A scene file that is not valid JSON | One fault at that file, path `$`, with the parser's message; the other files are still checked | — |
| Missing season | `seasonId` with no folder, or a folder without `season.json` | One fault at `<id>/season.json`, path `$` | — |

</intent-contract>

## Code Map

- **New** `src/OcuRush/Content/{Season,Day,Design,Rules,Scene,Trigger,Condition,Option,Effect}.cls` -- the schema. Each is `Extends (%RegisteredObject, %JSON.Adaptor)`. Property names are the JSON keys (camelCase), except `Scene.trigger`, which is `%JSONFIELDNAME = "on"`. The shapes are in Design Notes. Two class parameters drive the loader's text checks: `NARRATIVE` (comma list of narrative properties) and `SLOTTED` (1 when `{slot}`s are allowed in them: `Scene` and `Option`).
- **New** `src/OcuRush/Content/Vocabulary.cls` -- XData `Vocabulary` (JSON) with `Get()`, the same pattern as `OcuRush.Install.KitManifest.Get` (read the compiled XData, `%FromJSON`). Also `Conditions(kind)` and `Slots(kind)` (the common `*` entries plus the kind's), which 2.4 and 2.5 use. Its doc says that it is engine-owned and that a new entry is an engine story (AD-6).
- **New** `src/OcuRush/Content/Loader.cls` -- `Load` plus private helpers: read a file (`%Stream.FileCharacter`, UTF-8) and `%DynamicObject.%FromJSON`; a generic walk of a dynamic value against a schema class, driven by `%Dictionary.CompiledProperty` (Type, Collection, Required, `MAXLEN`/`MINVAL`/`MAXVAL`, `%JSONFIELDNAME`, `%JSONINCLUDE`); the semantic checks; and, only when there is no fault, `%JSONImport` of each file into the schema objects. An import error is reported as a fault at `$`.
- **New** `src/OcuRush/Engine/EffectVerb.cls` -- `[ Abstract ]`, `Parameter VERB As STRING;`. It is the base of the verb classes, and 2.6 adds the apply contract to it. It sits outside the `Effect` package, so the verb test sees verbs only.
- **New** `src/OcuRush/Engine/Effect/SellLot.cls` (`VERB = "sell-lot"`) and `src/OcuRush/Engine/Effect/WriteOffLot.cls` (`VERB = "write-off-lot"`) -- each doc comment states the verb's meaning and parameters as in the vocabulary. No method yet.
- **New** `content/art-ids.json` -- a JSON array: `["late-truck-bay", "short-dated-shelf", "damp-dock-door", "packing-line", "season-result"]`. These are the art direction's key scenes (`docs/art-direction.md`, "What to draw"). Epic 4's catalog test reads it (AD-11).
- **New** `content/fixture-3day/season.json`, `content/fixture-3day/scenes/expiry-whole-lot.json`, `content/fixture-3day/scenes/expiry-short-dated.json` -- the fixture, as in Design Notes.
- `git rm content/fixture-3day/.gitkeep` and `git rm src/OcuRush/Content/.gitkeep` -- both folders now hold tracked files, so `tests/ci/repo.test.sh`'s seed check (`seed_tracked`) still passes.
- **New** `src/OcuRush/Test/ContentLoader.cls` -- `Extends OcuRush.Test.ScratchCase` (`NewDir` gives the scratch `contentDir`, removed after each test). The faulty season is an XData `Faulty` JSON map from relative path to file content. A string value is written as is, so a file can be invalid JSON. Any other value is written with `%ToJSON()`. The expected `(file, path)` pairs are in the same XData.
- **New** `src/OcuRush/Test/ContentVocabulary.cls` -- `Extends %UnitTest.TestCase`; it reads the dictionary and the vocabulary only.
- **New** `src/OcuRush/Test/ContentReaders.cls` -- `Extends %UnitTest.TestCase`. It extends Boundary's approach by calling Boundary's class methods: `##class(OcuRush.Test.Boundary).ClassNames()`, `.StripComments()`, `.Text()` and `.OtherMembers()`. It does not copy them, and it does not subclass Boundary, which would run Boundary's tests twice. Its detector fixtures are in its own XData `Fixtures` (a two-line compiled-XData read, as in `Boundary.Fixtures`).
- Read-only context:
  - `src/OcuRush/Engine/Config.cls` (`Root()`; tests build `Root() _ "content/"`).
  - `src/OcuRush/Install/Installer.cls` (`LoadClasses`/`ClassFiles` walk `src/OcuRush/`; the "loaded and compiled N classes" count rises by itself).
  - `Dockerfile` (copies `content/` to `/opt/ocurush/content`).
  - `ci/unit-test.sh` (`declared` counts `^Method Test` lines in `src/OcuRush/Test/*.cls`).
  - `src/OcuRush/Test/Boundary.cls` (the letter scan reads the new classes; none calls the product).

## Tasks & Acceptance

**Execution:**
- `src/OcuRush/Content/Vocabulary.cls` -- write the XData and accessors as in Design Notes -- every other check reads it.
- `src/OcuRush/Content/{Season,Day,Design,Rules,Scene,Trigger,Condition,Option,Effect}.cls` -- write the schema with `NARRATIVE`/`SLOTTED`, `MAXLEN` 64 on ids and 1000 on narrative text, and `Required` as in Design Notes -- the loader walks these definitions.
- `src/OcuRush/Content/Loader.cls` -- implement `Load` and the checks in Design Notes. Collect faults across all files, then import only when there are none -- the one reader of content files.
- `src/OcuRush/Engine/EffectVerb.cls`, `src/OcuRush/Engine/Effect/{SellLot,WriteOffLot}.cls` -- declare the base and the two verbs -- one class per vocabulary verb.
- `content/art-ids.json`, `content/fixture-3day/season.json`, `content/fixture-3day/scenes/*.json` -- write the fixture as in Design Notes, and `git rm` the two `.gitkeep` files -- the season every later story tests through.
- `src/OcuRush/Test/ContentLoader.cls` -- tests:
  - `TestFixtureIsAccepted` (the Fixture row).
  - `TestEveryFaultIsReportedWithFileAndPath` plants exactly one of each:
    - a duplicate option id
    - an unknown field
    - a season scene id with no file (bad reference)
    - a file in `scenes/` the season does not list
    - a scene with one option
    - an unknown verb
    - a verb not allowed for the scene's kind
    - a missing verb parameter
    - an unknown slot
    - an unknown art id
    - an unknown condition
    - an ASCII digit in unmarked narrative text
    - days out of order
    - `maxScenesPerDay` exceeded
    - a kind whose scenes on a day all carry conditions (no catch-all)
    - an invalid JSON file

    It adds near misses that must not fault: a `"literal": true` object with a digit in its text, a digit in a JSON number, and a valid slot. It asserts the error status, a non-object `season`, and set equality of `(file, path)`.
  - `TestAMissingSeasonIsOneFault` (the Missing season row).
- `src/OcuRush/Test/ContentVocabulary.cls` -- tests:
  - `TestVerbsMatchEffectClasses`: the set of vocabulary verbs equals the set of `VERB` values of the compiled `OcuRush.Engine.Effect.*` classes, and each class name is the PascalCase of its verb.
  - `TestEffectSchemaCoversEveryVerbParameter`: every parameter name in the vocabulary is a property of `OcuRush.Content.Effect`, and every parameter type is in `paramTypes`.
  - `TestSchemaClassesRefuseUnknownFields`: every `OcuRush.Content.*` class except `Loader` and `Vocabulary` extends `%JSON.Adaptor`, with compiled `%JSONIGNOREINVALIDFIELD` = 0. And a direct `%JSONImport` of `{"id":"a","label":"b","outcome":"c","shade":"d"}` into `OcuRush.Content.Option` fails.
  - `TestEventKindsAreTheClosedList`: the kinds are exactly `supplier`, `expiry`, `humidity`.
- `src/OcuRush/Test/ContentReaders.cls` -- tests:
  - `TestDetector` (XData fixtures). Flagged: `%FromJSONFile(`, the literal `"season.json"`, the literal `"art-ids.json"`, and Python `json.load(`. Not flagged: `%FromJSON(`, `json.loads(`, a route `"/scenes/:sceneId/choice"`, and a token inside a `//` comment.
  - `TestOnlyTheLoaderReadsContentFiles`: the comment-stripped source of every method, class query, trigger and compute code (Boundary's `OtherMembers`), and every own class parameter's default, of every class in `ClassNames()` except `OcuRush.Content.Loader`, holds no token. It also asserts that the scan saw more than 10 classes and that the loader itself is flagged (so the scan reads it).

**Review patches (pass 1; apply on top of the implemented tree, smallest change each):**
- P1 `src/OcuRush/Content/Loader.cls` -- an empty string in the season's `scenes` is a fault at `$.scenes[<i>]` ("A scene id must not be empty."), reported once (`CheckSeason`'s loop).
- P2 `Loader.CheckFolder` -- a file in `scenes/` whose name has no id before `.json` (for example `.json`) is one fault at that file, path `$`; no `<SUBSCRIPT>` error.
- P3 `Loader.Load` -- wrap the walk and the import in `Try`/`Catch`; an unexpected error becomes one fault at the season file (`$`) with the error text (strip the `ERROR #n:` prefix with the existing `StatusText`), so `Load` always returns a status and the fault list. No `Quit` with a value inside `Try`/`Catch`.
- P4 `Loader.CheckScene`, `Loader.DayBound` -- an `on.when` element that is not an object is skipped by the semantic checks (the shape walk already faults it); `DayBound` returns "" for a value that is not a `%Library.DynamicObject`.
- P5 `src/OcuRush/Test/ContentReaders.cls` -- the header says what is scanned: the compiled members of the classes (methods in either language, class queries, triggers, compute code, parameter defaults), not source files. Split `Findings(class)` so the member scan runs on a class definition (`%Dictionary.ClassDefinition`) the test builds in memory and never saves; add `TestFindingsReadMethodBodiesAndOtherMembers`: such a definition with a token in a method body and another in a class query is flagged by name (`<class>:<member> holds <token>`), and one without tokens is not.
- P6 `src/OcuRush/Test/ContentLoader.cls`:
  - a. `TestFixtureIsAccepted` also asserts scene 1's `trigger.kind`, `trigger.when` (`units-at-least`, 1000), `art`, `mood`, option ids, and each effect's `verb`, `share`, `price` (`sell-lot` 100 and 60, `write-off-lot` 50), and scene 2's empty `when`.
  - b. Add to the `Faulty` season: an unmarked digit in an option `outcome`; an unmarked digit in a day `label`; a `{` in the season `title`; an unbalanced `{` in a scene text; a `"literal": true` option whose text holds an unknown slot (so literal still checks slots); an empty scene id in `scenes`; a file named `.json` in `scenes/`. Keep the near misses.
  - c. New `TestDayWindowsDecideTheLimits` (own XData season or seasons): scenes with `day-at-least` and `day-at-most`. An accepted season where a day-only scene is the catch-all for each day and the per-day kind count stays within `maxScenesPerDay` only because of the windows; a refused one where the limit is exceeded on one day only, and one where a kind has no catch-all on one day only. Assert the `(file, path)` and that the message names the day number.
  - d. New `TestShapeIdAndVocabularyFaultsAreReported` (own XData, set equality of `(file, path)`): required field missing; wrong JSON type; `null`; string over `MAXLEN`; integer under `MINVAL`; `idPrefix` `OCR` and a lowercase one; `season.id` not the folder name; scene `id` not the file name; a bad `dayZero`; an empty `days`; a `mood` and an `on.kind` not in the vocabulary; a condition not allowed for the kind; four options; a percent outside 1 to 100; a parameter the verb does not take; a scene listed twice; a stray file in the season folder; and a bad `art-ids.json` (a duplicate and a non-kebab id).
  - e. `TestAMissingSeasonIsOneFault` also loops over an id that is not kebab-case (`../bad`), with one fault at `<id>/season.json`.
- P7 `## Verification` -- a `mutation:` line for every new or changed pinning test above and for the earlier gaps: AC 3 second clause (add an `OcuRush.Engine.Effect.*` class with no vocabulary verb), `TestEffectSchemaCoversEveryVerbParameter` (remove `price` from `OcuRush.Content.Effect`), `TestEventKindsAreTheClosedList`, `TestDetector`, `TestAMissingSeasonIsOneFault`, and AC 5 (a recorded note that a failing test turns `unit` red). Mutations are loaded into a throwaway `ocr-2-1-*` stack only and restored by copying the repo file back.

**Acceptance Criteria:**
- AC 1: Given the story's tree on `ocr-2-1-dev`, when `Load(Root() _ "content/", "fixture-3day", .s, .f)` runs, then it returns `$$$OK`, `f` is empty and `s` is the loaded copy of the Fixture row (days, dayZero, design, rules with `maxScenesPerDay`, scenes in declared order, each with 2 or 3 options).
- AC 2: Given the faulty season of `TestEveryFaultIsReportedWithFileAndPath`, when the loader runs, then it returns an error, accepts nothing, and reports exactly the planted faults, each with its file and JSON path.
- AC 3: Given `content/art-ids.json` and the vocabulary, when `OcuRush.Test.ContentVocabulary` runs, then every test passes. And when a verb is removed from the vocabulary, or an `OcuRush.Engine.Effect.*` class is added without a vocabulary verb, then `TestVerbsMatchEffectClasses` fails.
- AC 4: Given the whole tree, when `OcuRush.Test.ContentReaders` runs, then it passes. And when another class gains a `%FromJSONFile` call, then `TestOnlyTheLoaderReadsContentFiles` fails and names that class and method.
- AC 5: Given the story's tree, when the gate suites `shell`, `unit` and `install` run, then each prints `PASS`. The unit total equals the declared count, which rises by this story's `Test*` methods, and `OcuRush.Test.Boundary` still reports no finding.

### Review Findings

Code review, 2026-12-03 (review pass 2, after QA). Layers: blind-hunter, edge-case-hunter, verification-gap and acceptance-auditor (tier `full-opus`, no model override). 49 raw findings (10, 17, 12 and 9 from the four layers, plus 1 from the reviewer) were grouped into 30 entries: 5 medium and 8 low patched; 4 low closed in the ledger (DW-47 to DW-50); 13 rejected. There was no high finding and no decision-needed finding. AD check: AD-6, AD-4, AD-16, AD-8, AD-11, AD-7, AD-19, AD-1, AD-15 and AD-12 hold. The fixture matches the planned shapes and ruling U-16. Each option's label and outcome claims only what its effect does. The text is US English, with no digit outside a slot. Rule 3 does not apply: no user-facing surface yet; the loader is exercised on a real IRIS instance. Rule 1: the Integration ACs note names 2.2.

- [x] [Review][Patch] (med) A fractional number passed the integer checks, then failed `%JSONImport` with no path, and only once every other fault was fixed. `$IsValidNum(v, 0)` accepts 1.5. A new private `IsInteger` is used by `WalkValue`, `CheckEffect` and `CheckDays`. [src/OcuRush/Content/Loader.cls:244]
- [x] [Review][Patch] (med) `TestAnUnexpectedErrorBecomesAFaultNeverAThrow` was triggered by a loader defect: a 40000-character id overflowing a subscript. Fixing that defect would have turned the test red. The error is now planted by the new test-support class `OcuRush.Test.FailingLoader` (a division by zero in `CheckDays`). [src/OcuRush/Test/ContentLoader.cls:542]
- [x] [Review][Patch] (med) Loader checks listed in Design Notes had no planted case. These are now planted in `Faulty`/`Shape`:
  - a closed `{slot}` in a day label and a lone `}`;
  - a non-kebab option id and `scenes` entry;
  - an option id duplicated across scenes;
  - an empty required string;
  - a first day not after `dayZero`, and an unreal day date;
  - a scene file holding an array;
  - a folder and a non-JSON file in `scenes/`;
  - an `art-ids.json` that is an object or missing (`LoadFiles`/`WriteFiles` take `null` as "no file");
  - the `playthrough.json` and dot-name exemptions, as near misses;
  - an unreadable scene file listed before readable ones. [src/OcuRush/Test/ContentLoader.cls:109]
- [x] [Review][Patch] (med) Every loader helper was public, though the Code Map says "`Load` plus private helpers". Any class could read a content file through a public `ReadJSON` without the reader scan seeing it (AD-6). Every method but `Load` and `%OnNew` is now `[ Private ]`. [src/OcuRush/Content/Loader.cls:7]
- [x] [Review][Patch] (med) AC 5 had no gate evidence for the tree after QA (122 declared then, 124 now) and no `mutation:` line. The unit gate was run on the reviewed tree (124/124 PASS) and the shell gate (33 PASS), and the AC 5 mutation is cited in `## Verification`. [ci/gate.sh]
- [x] [Review][Patch] (low) A listed scene id that is not kebab-case also got a false "The season file does not list this scene." fault on its file. `Run` now records every listed string before the kebab check. [src/OcuRush/Content/Loader.cls:138]
- [x] [Review][Patch] (low) `scenes/<id>.JSON` passed the folder check while `Run` looks for `<id>.json`, so on Linux it went unread and unreported. The extension is now compared case-sensitively. [src/OcuRush/Content/Loader.cls:661]
- [x] [Review][Patch] (low) The `ContentReaders` header said it scans compiled members. It reads each class definition's own members. [src/OcuRush/Test/ContentReaders.cls:1]
- [x] [Review][Patch] (low) The day-condition meaning (game day 1 is the first day after day 0; bounds included) lived only in `Loader.DayAllowed`. It is now stated in `Vocabulary.Get`'s doc for 2.4's evaluator. [src/OcuRush/Content/Vocabulary.cls:11]
- [x] [Review][Patch] (low) The class doc said "writes no global", but the `%File:FileSet` query keeps its listing in a process-private global. The doc now says "no persistent global". [src/OcuRush/Content/Loader.cls:5]
- [x] [Review][Patch] (low) QA's "equivalent mutant" note was wrong: `Str` reads index 0 of an array, so `CheckScene`'s `on.when` guard matters. The `Entries` array entry now names a condition, and the guard is pinned. [src/OcuRush/Test/ContentLoader.cls:325]
- [x] [Review][Patch] (low) `WriteFiles` said "any other value as JSON", but a scalar would fail. The doc now says an object or array is written as JSON, and `null` writes no file. [src/OcuRush/Test/ContentLoader.cls:429]
- [x] [Review][Patch] (low) The British spelling "ageing" was in a committed test fixture. [src/OcuRush/Test/ContentLoader.cls:68]
- [x] [Review][Defer] (low) `Load` can still throw before or inside its `Catch`. This is theoretical: it needs a season id or content string over 32 KB, or a vocabulary XData that fails to parse. Long ids abort the walk as one fault (P3). — DW-47 wontfix-theoretical.
- [x] [Review][Defer] (low) There is no self-consistency test of the vocabulary XData. — DW-48 wontfix-accepted, `reopen_if` an Epic 3 vocabulary edit that a loader check misreads.
- [x] [Review][Defer] (low) The shape walk knows only Integer, Boolean, String, schema classes and list collections. — DW-49 wontfix-accepted, `reopen_if` such a property is added.
- [x] [Review][Defer] (low) Fixture text "{daysLeft} days left" reads "1 days left". Changing it is public text beyond ruling U-16. — DW-50 wontfix-accepted, `reopen_if` a fixture scene view or play-through shows daysLeft 1.

Rejected:
- `## Auto Run Result` is stale after QA (test counts; P3/P4 "no pinning test"; spine edits "not made"). Rejected: the fix edits the spec's own implement record.
- The implement stage's two-test-runner-calls `protocol_violation`. Rejected: this is process, not code, and the cycle log already records it with its outcome.
- An empty `contentDir` resolves to the process directory. Rejected as low and unlikely: callers pass `Root() _ "content/"`, a missing season is still one fault, and a guard adds a branch.
- `%File:FileSet`'s `Execute` status is discarded. Rejected as theoretical (an unlistable but existing folder in the image); a guard adds a branch.
- A scene that no day allows is accepted. Rejected by-design: AD-7's play-through reports unreachable scenes, and it is not in the spec's loader checks.
- A kind's broken catch-all file adds a derived `$.scenes` fault. Rejected as low: the fault is true for the scenes that parsed, and a flag adds a branch.
- An unknown key holding `.`, a space or nothing gives a path such as `$.a.b`. Rejected as low and unlikely; quoting adds a branch.
- `StatusText` keeps later `ERROR #` prefixes of a multi-error status. Rejected as theoretical: only `%JSONImport` returns one, and import runs only after a clean walk.
- `ContentVocabulary.Sorted` throws `<SUBSCRIPT>` on an empty `VERB`. Rejected as false: the PascalCase assertion fails first and the error also turns the test red.
- The reader detector misses `x/season.json` and `Loader.#SEASONFILE` from another class. Rejected by-design: Decided 7 rules the four-token detector.
- After an unexpected error the walk stops, with one fault at the season file. Rejected by-design: that is P3.
- Hermeticity: the fixture test reads the installed tree, and the dictionary tests read the namespace. Rejected by-design (V9). The scratch-folder tests are self-contained.
- The fixture's "half"/"whole" wording restates effect parameters, and scene 2's stakes mention selling while its options do not. Rejected by-design: ruling U-16 accepted the text; it matches each effect today and claims nothing an option does not do.

## Spec Change Log

## Review Triage Log

### 2026-12-03 — Review pass
- verdicts: 40 findings — high 0, medium 13, low 25, false 2, maybe-false 0
- findings (layers in order: blind-hunter B, edge-case-hunter E, verification-gap V, intent-alignment I):
  - B1 `[medium]` `[patch]` empty scene id in `scenes` passes with no fault (`WalkValue` single=0, `CheckSeason`/`Run` skip it) — patch P1.
  - B2 `[low]` `[reject]` empty `scenes` list accepted — the spec's check list does not require a scene; a season with no scene plays nothing visible and 2.7's play-through reports it.
  - B3 `[false]` `[reject]` reachability only for a kind with a scene on that day — check 10 is worded exactly so ("each kind with a scene allowed that day").
  - B4 `[medium]` `[patch]` day-condition logic has no test — patch P6c (with V1).
  - B5 `[medium]` `[patch]` many documented checks have no planted fault — patch P6d (with V4).
  - B6 `[low]` `[reject]` vocabulary XData re-parsed per use — a few small parses per load, no user-visible cost.
  - B7 `[low]` `[reject]` two faults at one path for one bad `idPrefix` — different messages; the (file, path) set is still exact and each fault is reported once.
  - B8 `[low]` `[reject]` blank slot name in the `{}` message; `literal` can be set to dodge the rule — message cosmetic; `literal` is listed by 2.7 (AD-7).
  - B9 `[low]` `[reject]` reader scan bypassable, `StripPython` gaps — the four-token detector is the ruled design (Decided 7); no Python source exists under `src/OcuRush`.
  - B10 `[false]` `[reject]` option id `whole-lot-donate` is misleading — the id and its effect are fixed by the spec's Fixture text.
  - B11 `[low]` `[reject]` `tChecked >= 9` floor is loose — the class count is 9 today and `TestEffectSchema...` covers the pairing; not worth an exact count that breaks on any helper class.
  - E1 `[low]` `[patch]` a file named `.json` in `scenes/` makes `$Data(listed(""))` throw `<SUBSCRIPT>` — patch P2.
  - E2 `[medium]` `[patch]` no Try/Catch around the walk: an unexpected throw escapes `Load` — patch P3.
  - E3 `[low]` `[patch]` very long keys as subscripts throw — covered by P3 (one fault at the season file).
  - E4 `[medium]` `[patch]` empty scene id (same root cause as B1) — patch P1.
  - E5 `[low]` `[reject]` empty `scenes` list (same as B2).
  - E6 `[low]` `[reject]` dot-named file in `scenes/` is a fault while the season folder tolerates them — check 1 exempts dot names for the season folder only; a stray `.DS_Store` in `scenes/` is not in git or the image.
  - E7 `[low]` `[patch]` an array element in `on.when` reaches `Str`/`DayBound` — patch P4.
  - E8 `[low]` `[reject]` dates before 1841 read as errors — theoretical for this game.
  - E9 `[low]` `[reject]` duplicate JSON keys keep the last — theoretical, the parser's behavior.
  - E10 `[low]` `[reject]` effect shares may add to more than 100 — apply semantics are 2.6's.
  - E11 `[low]` `[reject]` file names built by concatenation evade the reader scan — the four-token detector is the ruled design (Decided 7).
  - E12 `[low]` `[reject]` `StripPython` ignores escaped quotes — same as B9.
  - E13 `[medium]` `[patch]` empty scene id claim (same as B1) — patch P1.
  - E14 `[low]` `[patch]` the readers test header says it scans source files, but it reads compiled class members — patch P5 reword.
  - V1 `[medium]` `[patch]` checks 9 and 10 never run with a day condition — patch P6c.
  - V2 `[medium]` `[patch]` text checks on options, day labels and the season title have no planted fault — patch P6b.
  - V3 `[medium]` `[patch]` "literal: slots still checked" not pinned — patch P6b.
  - V4 `[medium]` `[patch]` most shape, id, date and vocabulary checks have no planted case — patch P6d.
  - V5 `[low]` `[patch]` a non-kebab season id guard is unpinned — patch P6e.
  - V6 `[medium]` `[patch]` the readers test's only positive control is a parameter default, not a method body — patch P5.
  - V7 `[medium]` `[patch]` the fixture test does not assert trigger, effects, art or mood — patch P6a.
  - V8 `[low]` `[patch]` `mutation:` lines missing for AC 3 second clause, AC 5 and the new tests — Rule 19, closed in the patch pass (P7).
  - V9 `[low]` `[reject]` fixture reads the installed tree, whole-instance dictionary scans, no-assertion corner — by design (the spec's Fixture row reads `Root()`); the fresh-stack run is the hermeticity evidence.
  - V10 `[medium]` `[patch]` empty scene id (same as B1) — patch P1.
  - V11 `[low]` `[reject]` empty `scenes: []` (same as B2).
  - V12 `[low]` `[reject]` an unreadable `season.json` ends the walk, so the folder check is skipped — scene files cannot be told from strays without the scene list; the Unreadable row concerns scene files.
  - I1 `[low]` `[reject]` messages and fault order are not asserted — the matrix asserts the (file, path) set; the order is fixed by the code and no later story depends on it yet.
  - I2 `[low]` `[reject]` no test for "no clock, no global, no device output, no file change" — the code does none of it, and `Boundary` plus the reader scan cover the dependency direction; no realistic failure.
  - I3 `[low]` `[reject]` the Fixture row loads from `Root()`, not the image path — the spec fixes that.

## Design Notes

**Governing ADs:**
- AD-6: one schema, one loader, closed vocabularies, verb classes, the digit rule.
- AD-4: `season.json` holds days, design and rules; no class holds a season fact; the generated-id prefix.
- AD-16: the `on` trigger, the declared order, `maxScenesPerDay`, and a no-match found statically.
- AD-8: figures come from slots.
- AD-11: `content/art-ids.json`.
- AD-7: `literal` fields are listed by the play-through.
- AD-19: the loader reads no clock.
- AD-1: Content calls nothing of the product; `Boundary` stays green.
- AD-15: new classes need no installer step.
- AD-12: tests run on throwaway stacks.
- Paradigm: Content depends on nothing of ours.

**Integration ACs (Rule 1):** No consumers in this story; the first consumer will be Story 2.2 (`Installer.ActivateSeason` loads the season through the loader). Consumed-by:
- 2.2: `ActivateSeason` calls `Load(Config.Root() _ "content/", id)`, keeps the accepted copy (where it persists is 2.2's choice), and hands `season.design` to the generator as JSON. 2.2 adds the design fields the generator needs as `Design` properties, with fixture values.
- 2.3: new game and `Clock` take day 0 from `season.dayZero` and the days from `season.days`.
- 2.4: the day step and the one trigger evaluator read `sceneObjects` order, `trigger.kind`, `trigger.when` and `rules.maxScenesPerDay`, and evaluate the conditions. 2.4 decides what an event of a kind with no scene in the season does. DW-9 (2.4) records the weekend rule over the fixture's dates set here.
- 2.5: the composer fills `{slot}`s from `Vocabulary.Slots(kind)` and passes on `art` and `mood`.
- 2.6: adds the apply contract to `EffectVerb` and implements `SellLot` and `WriteOffLot`; the fixture uses both.
- 2.7: the play-through lists `literal` objects from the loaded copy. The season-folder SHA-256 must come from the loader (a method 2.7 adds), since no other class may read content files.
- 4.4: the art catalog test reads `content/art-ids.json`. Epic 3 adds supplier and humidity conditions, slots, verbs and scenes. 5.1 prints `faults` as they are.

Consumes: nothing new; tests use `OcuRush.Engine.Config.Root`.

**Extend, don't copy (Rule 2):**
- `ContentLoader` extends `ScratchCase`.
- `ContentReaders` calls `Boundary`'s scan helpers.
- `Vocabulary.Get` follows `KitManifest.Get`.
- The two-line XData read in `ContentReaders` repeats `Boundary.Fixtures`, because `Fixtures` reads its own class through `$CLASSNAME()`. A shared helper would change Boundary for two lines.

**Schema (JSON keys; R = required):**
- `season.json`, class `Season`: `id` R (equals the folder name), `title` R, `literal`, `dayZero` R (ISO date), `days` R (list of `Day`: `date` R, `label` R, `literal`), `design` R (`Design`: `seed` R integer ≥ 0, `idPrefix` R), `rules` R (`Rules`: `maxScenesPerDay` R integer ≥ 1), `scenes` R (list of scene ids, the declared order). The loaded copy also holds `sceneObjects` (list of `Scene`, `%JSONINCLUDE = "NONE"`) in that order.
- `scenes/<id>.json`, class `Scene`: `id` R, `on` R (`Trigger`: `kind` R, `when` optional list of `Condition`: `condition` R, `value` R integer ≥ 0), `art` R, `mood` R, `situation` R, `stakes` R, `recommendation` R, `literal`, `options` R (list of `Option`: `id` R, `label` R, `outcome` R, `literal`, `effects` optional list of `Effect`: `verb` R plus the parameters `share` and `price`, each optional in the class and required per verb by the vocabulary).

**Vocabulary (XData):**
```json
{"kinds": ["supplier", "expiry", "humidity"],
 "moods": ["calm", "tense", "urgent"],
 "conditions": {"day-at-least": {"kinds": ["*"], "day": "from"}, "day-at-most": {"kinds": ["*"], "day": "to"},
   "units-at-least": {"kinds": ["expiry"]}, "days-left-at-most": {"kinds": ["expiry"]}},
 "slots": {"*": ["date"], "expiry": ["item", "lot", "units", "expiresOn", "daysLeft", "value"], "supplier": [], "humidity": []},
 "verbs": {"sell-lot": {"kinds": ["expiry"], "params": {"share": "percent", "price": "percent"}},
   "write-off-lot": {"kinds": ["expiry"], "params": {"share": "percent"}}},
 "paramTypes": {"percent": {"min": 1, "max": 100}}}
```
The verb contracts, as the class docs state them: `sell-lot` sells `share`% of the event's lot at `price`% of its unit price, and `write-off-lot` removes `share`% of the event's lot from stock. Ledger accounting is 2.6's.

**Loader checks** (each failure is one fault):
1. Files:
   - the season folder and `season.json` exist;
   - each listed scene has `scenes/<id>.json`;
   - every file in `scenes/` is listed and is `.json`;
   - nothing else is in the season folder except `playthrough.json` and names that start with `.`;
   - each file parses to a JSON object (`art-ids.json` to an array of unique kebab-case strings).
2. Shape, from the class definitions: unknown field; missing required field; wrong JSON type; `null`; empty required string; a string over `MAXLEN`; an integer outside `MINVAL`/`MAXVAL`.
3. Ids:
   - ids are lowercase kebab-case, at most 64 characters;
   - `season.id` equals the folder name, and each scene id equals its file name;
   - scene and option ids are unique in the season.
4. Dates are real ISO dates, `days` is not empty, and the days are strictly ascending after `dayZero`.
5. `idPrefix` is 2 to 4 uppercase letters and not `OCR` (game rows own `OCR-`, AD-5).
6. Each scene has 2 or 3 options.
7. Vocabulary:
   - `on.kind`, `mood` and `art` are each in their list;
   - each condition is allowed for the kind;
   - each verb exists and allows the kind;
   - an effect has exactly its verb's parameters, each valid for its type.
8. Text:
   - in `SLOTTED` classes, every `{name}` is a slot of the kind or `*`; elsewhere a `{` is a fault;
   - braces balance;
   - no ASCII digit outside `{}` unless the object has `"literal": true`.
9. For each day d, count the kinds that have a scene whose day conditions allow d. That count must be ≤ `maxScenesPerDay`. Like events are grouped, so a day has at most one event per kind (AD-16). This is one fault for the season, at `season.json` `$.rules.maxScenesPerDay`, and it names the first day over the limit.
10. For each day and each kind with a scene allowed that day, one of those scenes has no condition except day conditions. Otherwise an event could match no scene, which is a loader error where it can be found statically (AD-16). This is one fault per kind, at `season.json` `$.scenes`, and it names the kind and the first such day.

**Fixture** (`FX`, seed 1214, `maxScenesPerDay` 3, days Monday, Tuesday and Wednesday, December 14 to 16, 2026, `dayZero` 2026-12-11; title "The test fixture"):
- `expiry-whole-lot` (first): `when` = `units-at-least` 1000; art `short-dated-shelf`; mood `urgent`. Its options:
  - `whole-lot-markdown`: `sell-lot` share 100, price 60.
  - `whole-lot-donate`: `write-off-lot` share 50.
  - `whole-lot-keep`: no effects.
- `expiry-short-dated` (catch-all): no `when`; mood `tense`. Its options:
  - `short-dated-write-off`: `write-off-lot` share 100.
  - `short-dated-keep`: no effects.

The text example below is the golden one. Every text uses only slots and claims only what the option does:
```json
"situation": "{units} units of {item} in lot {lot} must ship by {expiresOn}.",
"stakes": "That is {value} at cost if it ages out on the shelf.",
"options": [{"id": "whole-lot-keep", "label": "Keep it on the shelf", "outcome": "The lot stays in stock.", "effects": []}]
```

**Decided in-stage:**
1. The declared scene order is the `scenes` list in `season.json`, because a folder listing has no order. An unlisted scene file is a fault, so no file is silently ignored.
2. `literal` is a boolean on the object that holds the text, and it exempts that object's narrative fields from the digit rule only.
3. Slots are written `{name}`, and slot names are camelCase letters, so a slot never trips the digit rule. Season and day text take no slots.
4. Supplier and humidity get the closed kind name now, with no slots or conditions. Epic 3 stories add theirs (an engine change, AD-6). Moods are a closed list too, because the page draws them.
5. Effect parameters are flat, typed properties of `Effect`, and the vocabulary says which ones each verb takes. This keeps `%JSON.Adaptor` typing without a dynamic property.
6. `Design` holds only `seed` and `idPrefix` until 2.2 adds what the generator reads. `Rules` holds only `maxScenesPerDay` until a story needs another rule.
7. The content-reader detector flags four tokens in the ObjectScript and Python source under `src/OcuRush`. Tooling outside it (`ci/`, Epic 4's JavaScript catalog test, `ci/gate.sh` hashing in 2.7) is not ObjectScript, and AD-7 and AD-11 name it. The detector skips XData, so test fixtures may name content files.
8. Text lengths: ids at most 64 characters, matching `RushLedger.optionId`, and narrative text at most 1000.
9. The loader only reads files and returns the copy, and it stores nothing.

**Lead rulings (2026-12-03, unattended, veto window — inbox U-16):** the content file shapes and first vocabulary are accepted as planned; the fixture's player-facing text is accepted as planned (minimal, original, US English, claiming only what each effect does). The Rule 20 Conventions and Seed edits below are made in the spine.

**For the lead's ruling (veto window):**
- Stored-data format: the content file shapes (`season.json`, `scenes/*.json`, `art-ids.json`) and the first vocabulary, both above. Recommended: accept. Every later story builds on them, and each later change is an engine story.
- Player-facing text: the fixture's season title, day labels, and two scenes' situation, stakes, recommendation, labels and outcomes. It is kept minimal and original, in US English, and claims only what each option's effect does. Recommended: accept. The implementer writes the remaining strings in the golden example's style.

**For the lead (Rule 20, Conventions path, not an AD change):** extend the `Content files` row with: "`season.json` lists the scene order; a scene's trigger is `on: {kind, when}`; slots are `{camelCase}`; `"literal": true` on an object exempts its text from the digit rule". Add `EffectVerb` to the Seed's `Engine/` line.

## Verification

All commands run from `/Users/jbrandt/git/contests/contest-50/OcuRush`. Each call passes `timeout: 600000`. At most two `ocr-*` projects exist at once. `S` is the session scratchpad: fixed file names, never removed (Rule 22).

**Commands:**
- (loop) `bash ci/stack.sh up 2-1 dev` -- expected: `project=ocr-2-1-dev`. After a change, either run `bash ci/stack.sh down ocr-2-1-dev` and `up` again, or copy the changed file into that stack only (`docker compose -f docker-compose.yml -p ocr-2-1-dev cp <file> iris:/opt/ocurush/<file>`) and load it there with `$SYSTEM.OBJ.Load(<path>,"ck")`.
- (loop) One class per call, never two in one message. Classes, in turn: `ContentLoader`, `ContentVocabulary`, `ContentReaders`, `Boundary`, each under `OcuRush.Test`.
  - Command: `printf '%s\n' 'Set ^UnitTestRoot="/opt/ocurush/src/OcuRush"' 'Do ##class(%UnitTest.Manager).RunTest("Test:<class>","/noload/nodelete/run")' 'Halt' | docker compose -f docker-compose.yml -p ocr-2-1-dev exec -T iris iris session IRIS -U SC 2>&1 | grep -E '^ {4,6}(OcuRush|Test)'`.
  - Expected: each class and method `passed`.
- (once) Print the fixture's load through the same `iris session`: `Set sc=##class(OcuRush.Content.Loader).Load(##class(OcuRush.Engine.Config).Root()_"content/","fixture-3day",.s,.f) Write $SYSTEM.Status.IsOK(sc)," ",f.%Size()," ",s.days.Count()," ",s.sceneObjects.GetAt(1).id,!` -- expected: `1 0 3 expiry-whole-lot`.
- (once) `bash ci/stack.sh down ocr-2-1-dev`, then the gate suites, each in its own call: `OCR_STORY_KEY=2-1 bash ci/gate.sh shell`, `OCR_STORY_KEY=2-1 bash ci/gate.sh unit` and `OCR_STORY_KEY=2-1 bash ci/gate.sh install` -- expected: each `PASS`, with the unit total equal to the declared count.
- (once) Planned mutations (Rule 19). Apply each, see the named test go red, revert, confirm the tree is byte-identical (`git status --short`, `git diff --stat`), and record each as `mutation:`. A mutation may instead be loaded into the throwaway stack only, as in 2.0.
  - AC 1: load scenes in folder-listing order instead of the `scenes` list → `ContentLoader:TestFixtureIsAccepted` red.
  - AC 2: drop the digit check → `TestEveryFaultIsReportedWithFileAndPath` red (a planted path missing). Ignore `literal` → the same test red (an extra path).
  - AC 3: remove `write-off-lot` from the vocabulary → `ContentVocabulary:TestVerbsMatchEffectClasses` red.
  - AC 4: add `Set x = {}.%FromJSONFile("/tmp/x")` to a method of `OcuRush.Engine.Config` → `ContentReaders:TestOnlyTheLoaderReadsContentFiles` red, naming `OcuRush.Engine.Config`.
  - Schema: `%JSONIGNOREINVALIDFIELD = 1` on `OcuRush.Content.Option` → `TestSchemaClassesRefuseUnknownFields` red.
- (recorded, 2026-12-03, each loaded into `ocr-2-1-dev` only and restored by copying the repo file back; the host tree was never edited, `git status --short` and `git diff --stat` unchanged)
  - mutation: `Load` iterated the folder-sorted scene ids instead of the `scenes` list → `ContentLoader:TestFixtureIsAccepted` red ("the scenes in the declared order").
  - mutation: the digit check disabled (`If 0 && ...`) → `ContentLoader:TestEveryFaultIsReportedWithFileAndPath` red ("every planted fault is reported": the `$.recommendation` path missing).
  - mutation: `literal` ignored (`Set tLiteral = 0`) → `ContentLoader:TestEveryFaultIsReportedWithFileAndPath` red ("nothing else is reported": the literal option's `$.options[0].label` and `$.options[0].outcome` paths extra).
  - mutation: `write-off-lot` removed from the vocabulary XData → `ContentVocabulary:TestVerbsMatchEffectClasses` red.
  - mutation: `Set x = {}.%FromJSONFile("/tmp/x")` added to `OcuRush.Engine.Config.Version` → `ContentReaders:TestOnlyTheLoaderReadsContentFiles` red, naming `OcuRush.Engine.Config:Version holds %FromJSONFile`.
  - mutation: `%JSONIGNOREINVALIDFIELD = 1` on `OcuRush.Content.Option` → `ContentVocabulary:TestSchemaClassesRefuseUnknownFields` red.
- (recorded, 2026-12-03, review pass 1 patches; each loaded into `ocr-2-1-dev` only and restored by copying the repo file back and recompiling; the host tree was never edited)
  - mutation: fixture `expiry-whole-lot.json` price 60 changed to 61 → `ContentLoader:TestFixtureIsAccepted` red ("the markdown effect").
  - mutation: `CheckOption` no longer calls `CheckText` (option text unchecked) → `ContentLoader:TestEveryFaultIsReportedWithFileAndPath` red (the option `outcome` paths missing).
  - mutation: the slot check skipped when the object is literal → `ContentLoader:TestEveryFaultIsReportedWithFileAndPath` red (the literal option's unknown slot, `$.options[1].outcome`, missing).
  - mutation: `CheckSeason` no longer calls `CheckText` for the season (title unchecked) → `ContentLoader:TestEveryFaultIsReportedWithFileAndPath` red (`$.title` missing).
  - mutation: `CheckSeason` no longer calls `CheckText` for a day (label unchecked) → `ContentLoader:TestEveryFaultIsReportedWithFileAndPath` red (`$.days[0].label` missing).
  - mutation: the empty scene id fault removed (P1) → `ContentLoader:TestEveryFaultIsReportedWithFileAndPath` red (`$.scenes[5]` missing).
  - mutation: the nameless scene file branch removed (P2) → `ContentLoader:TestEveryFaultIsReportedWithFileAndPath` red (`bad/scenes/.json` missing; the error the walk then throws is one fault at the season file, which the P3 catch reports).
  - mutation: `DayAllowed` ignores `day-at-least` (`If (tBound = "from") && 0`) → `ContentLoader:TestDayWindowsDecideTheLimits` red (the accepted season is refused with "Day 1 can produce 2 scenes", and the one-day limit fault names day 1 instead of day 3).
  - mutation: the OCR prefix fault removed (`ElseIf 0`) → `ContentLoader:TestShapeIdAndVocabularyFaultsAreReported` red (case `prefix-ocr` accepted).
  - mutation: `Run` without the kebab-case guard on the season id (`If '##class(%File).DirectoryExists ...`) → `ContentLoader:TestAMissingSeasonIsOneFault` red (`../bad` reads the season file beside the content folder and reports eight faults, not one).
  - mutation: `DefinitionFindings` with no class-member scan (`[].%GetIterator()` for `OtherMembers`) → `ContentReaders:TestFindingsReadMethodBodiesAndOtherMembers` red; with no method scan (`For i = 1:1:0`) → the same test red.
  - mutation: the `json.load` token changed to `json.loadx` → `ContentReaders:TestDetector` red (the two Python load fixtures not flagged).
  - mutation: `OcuRush.Engine.Effect.DonateLot` (`VERB = "donate-lot"`, no vocabulary verb) loaded → `ContentVocabulary:TestVerbsMatchEffectClasses` red ("the vocabulary verbs equal the verbs of the classes"); the class was then deleted from the stack.
  - mutation: `Property price` removed from `OcuRush.Content.Effect` → `ContentVocabulary:TestEffectSchemaCoversEveryVerbParameter` red ("sell-lot: price is a property of the effect schema").
  - mutation: `"weather"` added to the vocabulary kinds → `ContentVocabulary:TestEventKindsAreTheClosedList` red ("the event kinds").
  - note (AC 5): `ci/unit-test.sh` counts the `Test... failed` lines of the run and exits 1 when there is one, so each red above, run through `gate.sh unit`, turns `unit` red. The parent runs the gate suites.
- (recorded, 2026-12-03, QA stage; each loaded into the throwaway stack `ocr-2-1-qa` only and restored by copying the repo file back and recompiling, the stack's `Loader.cls` then matched the repo file by md5, the host tree never edited, stack removed)
  - mutation: `Load` without its `Try`/`Catch` (`Run` and `Import` called directly) → `ContentLoader:TestAnUnexpectedErrorBecomesAFaultNeverAThrow` red ("Load threw nothing"). The error is now the division by zero that `OcuRush.Test.FailingLoader.CheckDays` plants; code review re-ran this mutation red on `ocr-2-1-cr`.
  - mutation: `DayBound` without its object guards (`If condition.%GetTypeOf("condition") '= "string" Return ""`) → `ContentLoader:TestNonObjectConditionsAreSkippedByTheSemanticChecks` red (an extra fault at `entries/season.json` `$`: `<INVALID OREF>DayBound+1`).
  - mutation: `If tType '= "object" Continue` removed from `CheckScene`'s `on.when` loop → `ContentLoader:TestNonObjectConditionsAreSkippedByTheSemanticChecks` red (an extra fault at `entries/scenes/sup-odd.json $.on.when[1].condition`). `Str` reads index 0 of an array, so the `Entries` array entry names a condition. Run in code review on `ocr-2-1-cr`.
  - (QA) files: `src/OcuRush/Test/ContentLoader.cls` (two tests and the XData block `Entries` added; no new file).
- (recorded, 2026-12-03, code review)
  - Each mutant was loaded into the throwaway stack `ocr-2-1-cr` only. The repo file was then copied back and recompiled, and the stack's `Loader.cls` matched the repo file by md5. The host tree was never edited, and the stack was removed.
  - The mutations were applied in three mutants of four to six changes each. Each change faults a different (file, path), and the run listed each expected path as missing or extra, so each red belongs to the change named.
  - mutation: `IsInteger` accepts fractions (`Return $IsValidNum(value)`) → `ContentLoader:TestShapeIdAndVocabularyFaultsAreReported` red (`shape/scenes/sc-one.json $.options[0].effects[0].share` missing).
  - mutation: `Run` skips a non-kebab id before recording it as listed → the same test red (an extra fault at `shape/scenes/Sc_Upper.json $`).
  - mutation: the scene folder's extension compared after lower-casing → the same test red (`shape/scenes/sc-four.JSON $` missing).
  - mutation: `Kill i%OptionIds` at the top of `CheckScene` → the same test red (`shape/scenes/sc-four.json $.options[0].id` missing).
  - mutation: `playthrough.json` no longer exempt in `CheckFolder` → the same test red (an extra fault at `shape/playthrough.json $`).
  - mutation: the empty required string branch of `WalkValue` removed → the same test red (`shape/scenes/sc-four.json $.stakes` missing).
  - mutation: the option id kebab check of `CheckOption` removed → the same test red (`shape/scenes/sc-two.json $.options[3].id` missing).
  - mutation: `ReadObject` takes any object → the same test red (case `dates`: `dates/scenes/as-list.json $` missing).
  - mutation: the day dates no longer compared with `dayZero` → the same test red (case `dates`: `dates/season.json $.days[0].date` missing).
  - mutation: `ReadArtIds` takes any object → the same test red (case `art-object`: `art-ids.json $` missing).
  - mutation: no fault for a missing file in `ReadJSON` → the same test red (case `art-missing`: `art-ids.json $` missing).
  - mutation: `Run` quits the scene walk at an unreadable file → `ContentLoader:TestEveryFaultIsReportedWithFileAndPath` red (`bad/scenes/expiry-second.json` `$.art`, `$.recommendation`, `$.options` and `bad/season.json $.scenes[4]` missing).
  - mutation: a closed `{slot}` allowed in text with no slots → the same test red (`bad/season.json $.days[1].label` missing).
  - mutation (AC 5, cited): the unit gate's red on a failing test (45 passed, 1 failed, 46 declared) and on a class that cannot start (34 of 40 declared ran) is recorded in `spec-1-4-ocurush-s-product-objects-and-a-health-page.md`.
  - gate result: on the reviewed tree, `OCR_STORY_KEY=2-1 bash ci/gate.sh unit` printed `unit: 124 passed, 0 failed, 124 declared` and `PASS unit` on a fresh `ocr-2-1-unit`, which the gate removed. `OCR_STORY_KEY=2-1 bash ci/gate.sh shell` printed 33 passed and `PASS shell`. The unit stack's image build ran the installer, which compiled the new class.
  - one class per call on `ocr-2-1-cr` after the patches: `ContentLoader` 7, `ContentVocabulary` 4, `ContentReaders` 3 and `Boundary` 11, each passed.
  - (review) files: `src/OcuRush/Content/Loader.cls`, `src/OcuRush/Content/Vocabulary.cls` (doc), `src/OcuRush/Test/ContentLoader.cls`, `src/OcuRush/Test/ContentReaders.cls` (doc), and the new `src/OcuRush/Test/FailingLoader.cls`.

**Shared surfaces:**
- `content/fixture-3day/` and `content/art-ids.json`, which every later story and Epic 4's catalog test read;
- the declared `Test*` count of `ci/unit-test.sh`;
- the `Install: loaded and compiled N classes` count (no test asserts it);
- `Boundary`'s real-tree scan, which now reads the new classes;
- the seed-folder check, now passing on the new tracked files instead of the `.gitkeep`s.

Every test added or changed passes on a fresh environment, in either order. Each test creates and removes its own scratch folders, and none writes a global.

**Manual checks:**
- Before the stage ends, `docker ps -a`, `docker volume ls`, `docker network ls` and `docker image ls` show nothing named `ocr-2-1-*`.
- `grep -rnE '[0-9]' content/fixture-3day/scenes` finds digits only in JSON numbers, ids and the `when` values, never in narrative text.

## Auto Run Result

Status: done
Blocking condition: none

Summary: Implemented the content schema (`OcuRush.Content.{Season,Day,Design,Rules,Scene,Trigger,Condition,Option,Effect}`), the engine-owned `OcuRush.Content.Vocabulary`, and `OcuRush.Content.Loader` (`Load` collects every fault with file and JSON path, imports only when there is none, and never throws). Added `content/art-ids.json`, the `fixture-3day` season (two expiry scenes), the verb classes `OcuRush.Engine.Effect.{SellLot,WriteOffLot}` on the abstract `OcuRush.Engine.EffectVerb`, and the tests `ContentLoader` (5), `ContentVocabulary` (4) and `ContentReaders` (3). Both `.gitkeep` files were removed with `git rm`.

Files changed:
- `src/OcuRush/Content/*.cls` -- schema classes, vocabulary and loader.
- `src/OcuRush/Engine/EffectVerb.cls`, `src/OcuRush/Engine/Effect/{SellLot,WriteOffLot}.cls` -- the verb base and the two verbs.
- `content/art-ids.json`, `content/fixture-3day/season.json`, `content/fixture-3day/scenes/*.json` -- art ids and the fixture season.
- `src/OcuRush/Test/{ContentLoader,ContentVocabulary,ContentReaders}.cls` -- the pinning tests.
- `_bmad-output/implementation-artifacts/spec-2-1-*.md` -- this spec (triage log, review patches, mutation lines).

Review findings: 40 findings (high 0, medium 13, low 25, false 2). Patched (P1 to P7, 8 medium entries, 4 low entries): an empty scene id fault, a `.json`-only scene file fault, a `Try`/`Catch` in `Load`, non-object `on.when` elements skipped by the semantic checks, a fixture assertion on triggers and effects, planted faults for option, day and title text and for a literal object's slots, a day-window test, a shape/id/vocabulary fault test, a `../bad` season id case, a positive control for the member scan, a reworded readers header, and the missing `mutation:` lines. Deferred: none. Rejected with a recorded reason: 2 false (reachability wording, fixture option id) and 21 low (see the triage log).

Follow-up review recommended: true. Risk: the patch pass added about 380 lines of test and loader code that no second reviewer has read (8 medium entries patched), and P3 (`Try`/`Catch` in `Load`) and P4 (non-object `on.when` elements) have no dedicated pinning test.

Verification performed (throwaway stacks `ocr-2-1-*`, all removed): `ContentLoader`, `ContentVocabulary`, `ContentReaders` and `Boundary` each passed, one class per call, before and after the patches; the fixture load printed `1 0 3 expiry-whole-lot` before the patches; gates `shell` (33 passed), `unit` (122 passed, 0 failed, 122 declared) and `install` each printed PASS after the patches. Matrix rows Fixture, Faulty season, Literal, Unreadable and Missing season are each covered by a passing test. Planned and added mutations are recorded in `## Verification`. The digit grep over `content/fixture-3day/scenes` finds digits only in JSON numbers, ids and `when` values. No non-ASCII bytes in the new files.

Residual risks: the spine's Rule 20 edits (a `Content files` Conventions row extension and `EffectVerb` in the Seed's `Engine/` line) are the lead's and were not made. A JSON parse fault carries the parser's own wording. A dot-named file in `scenes/` is a fault (the exemption is for the season folder only).
