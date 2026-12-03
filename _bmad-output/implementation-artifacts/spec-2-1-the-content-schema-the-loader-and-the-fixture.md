---
title: 'Story 2.1: The content schema, the loader and the fixture'
type: 'feature'
created: '2026-12-03'
status: 'ready-for-dev'
review_loop_iteration: 0
followup_review_recommended: false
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

**Acceptance Criteria:**
- AC 1: Given the story's tree on `ocr-2-1-dev`, when `Load(Root() _ "content/", "fixture-3day", .s, .f)` runs, then it returns `$$$OK`, `f` is empty and `s` is the loaded copy of the Fixture row (days, dayZero, design, rules with `maxScenesPerDay`, scenes in declared order, each with 2 or 3 options).
- AC 2: Given the faulty season of `TestEveryFaultIsReportedWithFileAndPath`, when the loader runs, then it returns an error, accepts nothing, and reports exactly the planted faults, each with its file and JSON path.
- AC 3: Given `content/art-ids.json` and the vocabulary, when `OcuRush.Test.ContentVocabulary` runs, then every test passes. And when a verb is removed from the vocabulary, or an `OcuRush.Engine.Effect.*` class is added without a vocabulary verb, then `TestVerbsMatchEffectClasses` fails.
- AC 4: Given the whole tree, when `OcuRush.Test.ContentReaders` runs, then it passes. And when another class gains a `%FromJSONFile` call, then `TestOnlyTheLoaderReadsContentFiles` fails and names that class and method.
- AC 5: Given the story's tree, when the gate suites `shell`, `unit` and `install` run, then each prints `PASS`. The unit total equals the declared count, which rises by this story's `Test*` methods, and `OcuRush.Test.Boundary` still reports no finding.

## Spec Change Log

## Review Triage Log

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

Status: ready-for-dev
Blocking condition: none

Summary: Planned only (halt after planning). The spec defines the content schema (`OcuRush.Content.*`), the vocabulary, the loader's ten groups of checks with file-and-path faults, `content/art-ids.json`, the fixture season `fixture-3day` (two expiry scenes, both verbs), the verb classes `OcuRush.Engine.Effect.{SellLot,WriteOffLot}` with base `OcuRush.Engine.EffectVerb`, and three test classes with their planned mutations. Ledger inbox: none (owned_ledger none). Two items are marked for the lead's ruling (veto window): the content file format and first vocabulary (stored-data format), and the minimal player-facing fixture text. One spine Conventions/Seed edit is proposed for the lead (Rule 20). No AD conflict and no NFR tripwire.
