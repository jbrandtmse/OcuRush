---
title: 'Story 4.5: Illustrations for every scene kind and item'
type: 'feature'
created: '2026-12-09'
status: 'done'
baseline_revision: '2b433b02354f7811f59aebff3c706f7ac7f027d0'
baseline_commit: '2b433b02354f7811f59aebff3c706f7ac7f027d0'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/docs/art-direction.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** The catalog draws the five key pictures, but the four products the AC names (candy canes, gingerbread cookies, chocolate Santas, gift baskets) have no picture. Nothing checks that every scene shows a picture or its alt text: the live check in `art.spec.js` skips any scene whose art is missing or unknown, and a scene file may leave `art` empty. The placeholder text is also outside the frame's contrast check (DW-174).

**Approach:** Draw the four products as 96 by 96 item badges in the catalog. Each is a new module built from new kit parts, and its id is added to `content/art-ids.json`, as AD-11's equality rule requires. Add Playwright checks that no scene renders without its picture or its alt text: over the fixture states, over every scene file in `content/`, and over a real stack's season. Add an undrawn-id contrast state (DW-174). Every other product and picture is cut by schedule and listed in Design Notes.

## Boundaries & Constraints

**Always:**
- Item pictures follow `docs/art-direction.md`: one centered object in a round navy badge with a thin lighter ring (`viewBox="0 0 96 96"`), readable at 48 px, flat cut-paper (no outlines, texture or gradients; the candy cane's stripes are separate red sheets), no text, sign or digit. A chocolate Santa is a plain molded figure.
- Paint goes through classes and tokens only. A new tone is a `--color-art-<role>` token with its value taken from the owner's reference item drawings. `web.test.sh` stays green.
- Each picture is drawn through 4.4's path: kit parts, one module per id, the `DRAWINGS` map in `art.js` and the allowlist. There is no second loader and no copied part (Rule 2).
- The 4.1-4.4 guarantees hold: `WORDS`, routes, focus, keyboard play, the opaque slot, 0 mutations on a quiet poll, and play without art. Nothing loads from outside `/ocurush/`.
- Failure output holds only ids, keys and counts, never an alt text or a page text.

**Never:**
- No visual-regression or screenshot comparison, and no art polish beyond the ACs (Contest Planner directive).
- No new page element, `WORDS` entry or layout for products (R-3).
- No change to `GET /state`, `state-shape.json`, `docs/api.md`, any file under `src/OcuRush/`, any season folder under `content/`, or `docs/art-direction.md`.
- No third-party asset, font or package.
- No catalog entry without a drawing.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Item named on a slot | a slot's `data-art` is an item id | `svg[role=img]` with `viewBox="0 0 96 96"`, `aria-label` = the catalog alt, token paint | none |
| Scene, drawn | a non-failed scene whose `art` is a drawn catalog id | its figure holds that svg with the catalog alt | none |
| Scene, undrawn | the drawing module answers `export default null;` | its figure holds a visible `p` with the catalog alt | none |
| Failed scene | `status` `failed` | no slot (4.4), so the check skips it | none |
| Scene file without art | a `content/*/scenes/*.json` whose `art` is not a catalog id | the content check fails and names the file | the test prints the file name only |

</intent-contract>

## Code Map

- `content/art-ids.json` -- the five ids today. `OcuRush.Content.Loader.ReadArtIds` reads it as the art vocabulary, and `Loader` l.817-818 refuses an unlisted id but accepts an empty `art`. The file is outside every season folder, so `ci/season-hash.sh` and the play-through `hash` do not cover it, and no report goes stale. Unit tests write their own art lists (`Test/ContentLoader.cls` l.19, 410, 851).
- `content/fixture-3day/scenes/*.json` -- four scenes, art `short-dated-shelf` (two), `late-truck-bay` and `damp-dock-door`. `content/rush-week/` is empty (Epic 6), and no generator code names an art id.
- Products in the data, measured on throwaway `ocr-4-5-p1` (`SC_Data.Product`, removed): 16 parts and 8 baskets. Among them: `PART001` Candy Canes, `PART004` Gingerbread Cookies and `PART008` Dark Chocolate Santas; `PROD001`-`PROD008` are gift baskets.
- `GET /state` -- a scene names its product only in `real.figures` slot `item` (`Engine/Composer.cls` l.165, the product name), which `view.js` does not render. No page element shows a product.
- `docs/art/reference/reference-style-a-drawing.py` l.438-510 `_item`/`items()` -- the owner's item drawings. Badge `r=41` at 48,48, fill `#1D4165`, ring `#2B5682` 1.5. Candy cane (gradient stripes: draw sheets instead), gingerbread, chocolate figure (browns `#6B3C25`, `#82502F`, `#A06E48`, `#3A2015`), gift basket. Reuse is granted by the art direction. Colors become tokens.
- `web/art/kit.js` -- `node`/`group`/`rect`/`circle`/`ellipse`/`path`/`polygon`, `SHADE`, `picture()` (480x300 root), `basket(x, y, scale, filled)` l.120-133, `box`, `wreath`.
- `web/art/season-result.js` l.5 -- a local `gift(x, y, w, h)` (a wrapped box). Move it to the kit.
- `web/js/art.js` l.7-22 -- static imports and the `DRAWINGS` map. Allowlist l.24-30: no `stroke-linejoin`, `clip-path` or dash attributes.
- `web/theme/frame.css` l.367-447 -- paint classes in the form `#game figure[data-key="art"] .x { fill|stroke: var(--color-*) }`. The stroke classes are `.wire` and `.handle` (l.430, 446-447). Slot rules are at l.451-488.
- `web/theme/tokens.css` l.34-39 -- the `--color-art-*` block. `--color-wall` `#1B3C5B` and `--color-hairline` `#27507A` lie near the badge and ring tones.
- `tests/e2e/art.spec.js`:
  - `IDS`, `ALT`, `open`, `labeled`, `sceneWith` and `sceneKey` (l.12-80);
  - the catalog tests (l.82-118: an exact id set, a module per id, and the five ruled alts);
  - `expectDrawn` (l.121-170), which asserts `viewBox` `0 0 480 300` and more than 20 shapes, and the per-id loop (l.171-177);
  - the placeholder tests (l.190-260);
  - the live season (l.380-435), which `continue`s past a scene whose `art` is not in `ALT`.
- `tests/e2e/frame.spec.js`:
  - `open` (l.6-10);
  - `contrastReport` (l.142-200), which names a role `tag[data-key prefix]`; the placeholder `p` has no `data-key`, so its role is `p[]`;
  - `CONTRAST_STATES` (l.202-214), `TEXT_KINDS` (l.230-260) and the coverage test (l.262-282).
- `tests/e2e/fixtures/state-*.json` -- the states that show scenes (phase `scenes`, `outcome` or `seasonEnd`): `state-scenes`, `state-pending`, `state-not-in-time`, `state-scene-failed`, `state-outcome`, `state-outcome-no-board`, `state-season-end` and `state-season-end-no-result`. Between them they hold 14 non-failed scenes.
- `tests/ci/web.test.sh` l.520-558 `art_is_listed` -- the first `web/art/` row of `ASSETS.md` must name every `web/art/<id>.js` as a whole word. The new modules need no rule change.
- `ASSETS.md` l.14 -- the `web/art/` row.

## Tasks & Acceptance

**Execution:**
1. `content/art-ids.json` -- Append `candy-cane`, `gingerbread-cookie`, `chocolate-santa` and `gift-basket` (R-4).
2. `web/theme/tokens.css` -- In the art block, add only the tones no token serves, each from the reference. Expected: `--color-art-chocolate` `#6B3C25`, `--color-art-chocolate-light` `#A06E48` and `--color-art-chocolate-dark` `#3A2015`. The badge reuses `--color-wall`, its ring `--color-hairline`, the gingerbread `--color-art-rack` and `--color-art-skin`, and the icing `--color-paper` (Decided 3).
3. `web/theme/frame.css` -- Add each new paint class the item parts use in the art-slot form, one token each: `.badge`, `.badge-ring` (`fill: none`, stroke), the chocolate classes and `.icing` (`fill: none`, stroke `--color-paper`).
4. `web/art/kit.js` -- Extend, do not copy:
   - `item(...kids)`: a root svg with `viewBox="0 0 96 96"`, the badge circle and its ring, then the kids;
   - `candyCane(x, y, scale)` and `gingerbread(x, y, scale)`: shared parts used by their own item and by the basket;
   - `gift(x, y, w, h)`: moved from `season-result.js`, which then imports it;
   - `basket(x, y, scale, filled)`: `filled` may also be an array of trees, drawn where the apple, cookie and sprig go. `true` keeps today's contents.
   The `packing-line` and `season-result` trees stay byte-identical.
5. `web/art/candy-cane.js`, `gingerbread-cookie.js`, `chocolate-santa.js`, `gift-basket.js` -- New. Each module's default export is `item(...)` from kit parts, showing:
   - candy cane: a thick white crook with red stripe sheets and an evergreen sprig tied below the crook;
   - gingerbread cookie: a person-shaped cookie with round ends, white icing at its hands and feet, a red and a green candy button, and dot eyes;
   - chocolate Santa: a plain molded figure with a round belly, a belt, a bearded face and a pointed hood with a bobble, in three chocolate tones, with no wrapper or print;
   - gift basket: the kit basket, scaled to the badge, holding the kit candy cane, a gingerbread cookie and a kit gift, under a red bow.
6. `web/art/catalog.json` -- Add four entries `{id, alt, source: "original, this repository", license: "MIT"}`, with the R-1 alts.
7. `web/js/art.js` -- Add the four static imports and `DRAWINGS` entries. No other change.
8. `ASSETS.md` -- In the `web/art/` row, add "and the four item pictures (candy-cane, gingerbread-cookie, chocolate-santa, gift-basket)" after the five key pictures.
9. `tests/e2e/art.spec.js` -- Extend (R-5); update the header comment:
   - (a) The ruled-alt test holds all nine alts byte for byte, under a renamed title.
   - (b) `expectDrawn` takes the expected viewBox and minimum shape count. A const `ITEM_IDS` (the four) maps to `0 0 96 96` and at least 8 shapes; every other id keeps `0 0 480 300` and more than 20. The per-id loop covers all nine ids.
   - (c) New `no scene renders without its picture or its alt text`, three tests sharing one helper `shownWithAlt(page, scope, id)`. The helper is true when the scope's figure holds exactly one `svg[role=img]` with `aria-label` = `ALT[id]`, or a visible `p` whose text = `ALT[id]`:
     - fixtures: for each of the 8 scene states, every non-failed `section[data-key^="scene:"]` has a figure whose `data-art` is its fixture scene's art, and the helper holds. The number checked equals the fixtures' non-failed scene count, at least 14;
     - undrawn: with every `/ocurush/art/<id>.js` routed to `export default null;`, the same holds through placeholders on `state-outcome`;
     - content (Node): every `content/*/scenes/*.json` has a string `art` that is a catalog id; failures list file names only; at least 4 files are checked.
   - (d) The live season (12g): a non-failed real scene must name a catalog id (`expect`, not `continue`), and `shownWithAlt` holds for it. The board and result checks are unchanged. This is the Integration AC.
10. `tests/e2e/frame.spec.js` -- DW-174:
   - `open(page, plan, undrawn = [])` routes each listed `/ocurush/art/<id>.js` to `export default null;` before `goto` and returns a dispose that also unroutes them. `CONTRAST_STATES` gains an optional fifth field `undrawn`, which both loops pass;
   - add the state `['an undrawn art id (the placeholder)', { state: ['state-scenes'] }, '#game figure[data-key="art"] > p', 8, ['short-dated-shelf', 'late-truck-bay']]`;
   - add `'p[]'` to `TEXT_KINDS`, with a comment naming it the art placeholder.

**Acceptance Criteria:**
- AC1 (catalog): Given the final tree, when the `art.spec.js` catalog tests run, then the catalog lists exactly the nine ids of `content/art-ids.json`, each with a module, alt, source and an allowed license, and the four item alts equal R-1.
- AC2 (items drawn): Given an item id on a slot, when the page draws it, then it is an `svg[role=img]` labeled with its catalog alt, `viewBox` `0 0 96 96`, token paint only, no forbidden element, and its tree is wired attribute for attribute (9b).
- AC3 (no scene without picture or alt, fixtures): Given the 8 scene fixture states, drawn and all undrawn, when the page renders them, then every non-failed scene shows its picture or its alt text (9c).
- AC4 (content): Given every scene file under `content/`, when the content check runs, then each names a catalog art id (9c).
- AC5 (integration, live): Given a real `ocr-4-5-*` stack, when the season is played to its result, then every non-failed real scene names a catalog id and shows its picture or its alt text, and each board and the result shows its picture (9d).
- AC6 (DW-174): Given an undrawn id, when the contrast states run, then the placeholder text has a ratio of at least 4.5, and the coverage test sees `p[]` (10).
- AC7 (guards and regression): Given the final tree, when `web.test.sh`, `frame` and `motion`, `phases`, `seat`, `season`, `board-null`, `tablet` and `heartbeat` run, then all pass; no existing assertion changes beyond Tasks 9 and 10. `ASSETS.md` names the four items, and the `packing-line` and `season-result` trees are byte-identical.
- AC8 (cut list): Given this spec, when the story closes, then every product of the data and every picture of the art direction's list that has no drawing appears under "Cut by schedule" (Design Notes).

### Review Findings

Code review, 2026-12-09: full mode, four layers (blind-hunter, edge-case-hunter, verification-gap, acceptance-auditor), 23 raw findings, 12 entries after grouping (0 high, 1 medium, 11 low), 6 rejected.

- [x] [Review][Patch] (med) The live season accepts the placeholder for a drawn id, so a broken drawing passes where 4.4 required the picture (R-5, none weakened) [tests/e2e/art.spec.js:518]
- [x] [Review][Patch] (low) The tree pin's comment states less than it pins: a change to any kit part either picture uses also turns it red [tests/e2e/art.spec.js:343]
- [x] [Review][Patch] (low) The content check can quote a malformed scene file's text in its failure, and a file holding `null` fails without its name [tests/e2e/art.spec.js:336]
- [x] [Review][Patch] (low) `art in ALT` accepts inherited keys such as `constructor`, in the content check and the live check [tests/e2e/art.spec.js:337, 521]
- [x] [Review][Patch] (low) The fixture-state count equals the fixtures' own count by construction, nothing counts the scenes on the page, and the undrawn test has no floor of its own [tests/e2e/art.spec.js:291-323]
- [x] [Review][Patch] (low) `shownWithAlt`'s drawn branch does not check that the picture is visible [tests/e2e/art.spec.js:89]
- [x] [Review][Patch] (low) No test covers `basket()`'s array branch: the gift basket could draw the default apple, cookie and sprig under an alt that names a cane, a cookie and a box [web/art/kit.js:136; tests/e2e/art.spec.js:343]
- [x] [Review][Patch] (low) The `art.spec.js` header omits the kit-part tests and has a 169-character line; the `frame.spec.js` header names Story 4.3 only and not the placeholder state [tests/e2e/art.spec.js:1; tests/e2e/frame.spec.js:1]
- [x] [Review][Patch] (low) The undrawn-module route is written out six times (four from 4.4, two new) instead of one shared helper (Rule 2) [tests/e2e/art.spec.js:215, 235, 247, 320, 461; tests/e2e/frame.spec.js:223]
- [x] [Review][Patch] (low) The content check's failure does not state the rule it binds on Epic 6's scene files or the remedy [tests/e2e/art.spec.js:339]
- [x] [Review][Patch] (low) The content check skips a season folder that is a symlink, which the loader reads [tests/e2e/art.spec.js:328]
- [x] [Review][Patch] (low) The changed AC3 and AC5 pinning tests need fresh `mutation:` lines (Rule 19) [spec `## Verification`]

Rejected:
- `false` Blind: the QA test is not committed - QA may not commit; the lead commits the reviewed tree.
- `low` Blind: `SCENE_STATES` is a hand-kept list - Task 9c names the eight states; a new fixture is test data, and the live season covers real scenes.
- `low` Edge: `basket()` given one tree instead of an array draws the defaults - no caller passes one, and the doc comment says an array.
- `false` Edge: a scene file with no art passes the loader and renders neither picture nor alt - the content check fails every committed scene file without a catalog id and the live check fails a real one (R-5: checked by Playwright, not the loader).
- `false` Gap: `checkStates` depends on run order through the seat token in sessionStorage - every route either path calls is planned, the guard fails the test on any unplanned request, and no assertion reads the seat path.
- `false` Auditor: the content check breaks AD-6's one reader - AD-6 binds the product's content path (Content, Season, Engine, content sessions); AD-11 itself requires a test that reads `content/art-ids.json`, and R-5 (veto U-103) puts this rule in Playwright.

## Spec Change Log

- 2026-12-09 (lead, spec validation): R-1 to R-6 kept (vetoes U-101..U-103). See `### Lead rulings`.

## Review Triage Log

### 2026-12-09 - Review pass
- verdicts: 14 findings - high 0, medium 0, low 11, false 0, maybe-false 3 (the intent-alignment layer is descriptive and filed no findings)
- findings:
  - `[low]` `reject` Blind: the live season passes a placeholder as well as a picture - AC5 and Task 9d say `shownWithAlt` (an svg or the alt text); 4.4's "the game plays when the art fails" guarantee needs a placeholder to count; spec-bound.
  - `[maybe-false]` `reject` Blind: Santa chocolate tones have low contrast against the navy badge - the lead's manual render check read one centered, recognizable object; the tones are the owner's reference browns (Task 2); polish is outside the Contest Planner directive.
  - `[low]` `reject` Blind: the square badge is letterboxed in the 16:10 slot - no page element shows an item (R-3); sizing belongs to the later story that adds one.
  - `[low]` `reject` Blind: no content or UI uses the four ids - R-3, ruled and kept (veto U-102).
  - `[low]` `reject` Blind: the content check is thin and the 14 floor is a magic number - the floor is the spec's own AC3 number, and a reverse check (every id used) contradicts R-3.
  - `[low]` `reject` Blind: the gingerbread head crescent uses the `skin` class - Decided 3 maps the reference's tones to existing tokens; cosmetic.
  - `[low]` `reject` Blind: the undrawn contrast state assumes two ids - the state's own `undrawn` list names them and the test requires at least 8 text nodes.
  - `[low]` `reject` Edge: the Santa bobble reaches 0.9 unit past r=41 - inside the ring's own 1.5 stroke; art polish is outside the directive.
  - `[low]` `reject` Edge: `ITEM_IDS` is hard-coded - Decided 4, a test constant by ruling.
  - `[low]` `reject` Edge: dispose not in `finally` in `checkStates` - each test gets its own page, so the routes die with it; no leak across tests.
  - `[maybe-false]` `patch` Gap: the `packing-line` and `season-result` trees are not pinned byte-identical - resolved by proof, not by a new test: the old (`2b433b0`) and new modules were imported in Node and their JSON trees compared; both are identical (12166 and 13115 bytes). Recorded in `## Verification`.
  - `[low]` `reject` Gap: more mutation lines for AC1, AC3, AC6, AC7 sub-parts - Rule 19 asks one demonstrated mutation per AC, and each of AC1, AC2, AC3, AC4, AC5, AC6 and AC7 has one; AC8 is prose.
  - `[maybe-false]` `reject` Gap: the undrawn fixtures test has no `expected >= 14` guard - `expected` is the same fixture count the drawn test guards at 14 in the same describe; a zero count cannot occur there without the drawn test going red.
  - `[low]` `reject` Gap (other): `art in ALT` accepts prototype names - an `art` of `constructor` is not a catalog id and the loader refuses an unlisted id; unrealistic content.

## Design Notes

### For the lead's ruling (veto window; planned in full, built as written unless vetoed)
- **R-1, public text: four alt texts** (catalog `alt`; read by screen readers). Each says only what is shown, since nothing is wrong with a product (R-6):
  - `candy-cane`: "A red and white striped candy cane with a sprig of evergreen tied below its crook."
  - `gingerbread-cookie`: "A gingerbread cookie shaped like a person, with white icing at its hands and feet and two candy buttons."
  - `chocolate-santa`: "A plain molded dark chocolate Santa figure with a round belly, a belt and a pointed hood."
  - `gift-basket`: "A woven gift basket under a red bow, filled with a candy cane, a gingerbread cookie and a small wrapped box."
  The other new public text is the `ASSETS.md` row (Task 8). `WORDS` is unchanged.
- **R-2, cut by schedule** (recorded here only, with no catalog entry: no page element shows an item, so a placeholder would never be seen, and each entry would add a public alt text):
  - the other products of the data: Peppermint Bark, Butter Sugar Cookies, Gingerbread House Kit, Shortbread Tin, Milk Chocolate Truffles, Hot Cocoa Mix, Roasted Cinnamon Almonds, Honey Roasted Cashews, Mixed Holiday Nuts, Caramel Popcorn Tin, Cranberry Granola Bars, Chocolate Covered Pretzels and Gift Basket & Wrap Set. The eight `PROD` baskets share the `gift-basket` picture;
  - the art direction's other items: butter sugar cookie, nuts, pallet of boxes, delivery truck and the damp-air warning;
  - variation pictures per scene kind and outcome. Every kind (`supplier`, `expiry`, `humidity`) has its key picture, no page slot shows an outcome picture, and `rush-week` names no art id yet. Epic 6 picks from the list.
- **R-3, no page element for products.** The page shows no product. The only product name in `GET /state` is `real.figures[slot=item]`, which the page does not render, and mapping product names to art ids in `view.js` would put knowledge of the data in the page. The four pictures go into the catalog for later use. Rule 1: they have no consumer in this story, and no story in `epics.md` plans one. Alternative if the lead wants them visible: a later story adds an item badge beside a scene, from a new state field (a shape change).
- **R-4, a `content/` change.** AD-11 requires the catalog to list exactly the ids of `content/art-ids.json`, so the four item ids join that list, and content may then name an item as a scene's art (drawn as a centered badge). No season folder changes. Season hashes and `playthrough.json` stay valid (`gate.sh content` confirms it). No `src/` change, so the content gate is not rerun.
- **R-5, changes to 4.1-4.4 tests and guarantees** (none weakened):
  - `art.spec.js`: the ruled-alt test gains four alts; `expectDrawn` takes the viewBox and shape minimum per kind; the live season fails on a scene with no catalog art where it used to skip it.
  - `frame.spec.js`: `open` and the state tuple gain the `undrawn` routes; one state and `p[]` are added.
  - `kit.js`: `basket()` accepts contents; `gift` moves from `season-result.js` (trees byte-identical).
  - New guarantee: every scene file names a catalog art id. This is checked by Playwright, not the loader, and binds Epic 6's scenes.
  - No third-party asset or dependency.
- **R-6, readings of `docs/art-direction.md`:**
  - (a) Item alts drop "what is wrong", which is a scene notion.
  - (b) The cane's gradient stripes in the reference become flat sheets (rule 1).
  - (c) The badge and ring reuse `--color-wall` and `--color-hairline` rather than adding the reference's two near tones.
  - (d) Failed scenes keep no picture (4.4 Task 7), so the "no scene without picture or alt" check reads as "no non-failed scene".

### Lead rulings (spec validation, 2026-12-09, unattended run; policy d15df50a7)
- **R-1 the four item alt texts: kept as written** (veto U-101).
- **R-2 cut by schedule and R-3 no page element for products: kept** (veto U-102). The cut list here is the AC's "listed in the story as cut by schedule".
- **R-4 the four ids added to `content/art-ids.json`, R-5 the widened 4.4 tests and the strict live check (every scene file names a catalog art id, binding Epic 6), R-6 the art-direction readings: kept** (veto U-103).

### Decided in-stage (each reversible inside this story)
1. The epic context is reused: it is valid, and no planning file is newer than `d33dfde`. Continuity is from 4.4 (`done`).
2. Item ids are singular kebab-case names of the product (`candy-cane`), not product uids. A product id is data, and one picture serves the eight baskets.
3. New tokens only where no existing token is near (Task 2); the reference's near tones map to existing tokens.
4. `ITEM_IDS` is a test constant rather than a catalog field: the catalog shape `{id, alt, source, license}` stays 4.4's.
5. The placeholder's contrast role is `p[]`, as `contrastReport` names it. `art.js` gets no new attribute.
6. The product list was measured once on throwaway `ocr-4-5-p1`, which was started and removed in this stage.
7. No split: four kit-based modules, small test extensions and DW-174 fit one story.

### Governing ADs (Rule 6)
- **AD-11:** catalog = `content/art-ids.json`, one module per id, alt/source/license, tokens only, `ASSETS.md`, the placeholder, playable as text. Complied with (R-4).
- **AD-6:** art ids live in `content/art-ids.json` (a list edit, not an engine change).
- **AD-9:** no shape or route change; the page holds no game rule (R-3).
- **AD-12:** `ocr-4-5-*` stacks only; the slot stays read-only.
- **AD-17:** no API request is added.
- **Conventions:** Public text (R-1), Output (ids and counts only), External requests (none).

### Integration (Rules 1-2)
- **Consumes:** 4.4's catalog, kit, `art.js`, placeholder and `art.spec.js` helpers; 4.3's tokens and paint classes; the real `GET /state` scene `art`.
- **Integration AC:** AC5. `view.js` and `art.js` against a real stack show every played scene's picture or alt text.
- **Consumed-by:** Epic 6 (`rush-week` scenes, checked by 9c content and 9d live). The item pictures have no consumer yet (R-3).
- **Extend, don't copy:** `kit.js` (`item` beside `picture`; `basket` contents; `gift` moved, not copied), `art.js` `DRAWINGS`, `expectDrawn`, `frame.spec.js` `open` and `CONTRAST_STATES`. `shownWithAlt` serves 9c and 9d.

### Ledger (Rule 17)
- DW-174 (routed): addressed by Task 10 and AC6.

## Verification

Run from the repository root (the working directory the spawn prompt names), and check that `git rev-parse --show-toplevel` equals it first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`, and nothing that mutates a remote or triggers CI. Never read or write `_bmad-output/unattended`, never run `_bmad/scripts/unattended-inbox.sh`, and never read or grep `deferred-work.md`.
- Never `rm` a computed path (Rule 22); restore with `git checkout -- <file>` or `cp`. Read each document once (Rule 13).
- Every command runs in the foreground with `timeout: 600000`, one spec, suite or class per call. Never send two test-runner calls in one message. Each call finishes under 150 s; if a call passes 150 s, split it by `describe` title with `-g`. Never `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once. Pass all of this, and the working directory, to every subagent.
- **Host guard:** before each `ci/stack.sh up`, time `docker ps`. If it takes more than 10 s, or an `up` times out, start nothing more and report it, with no retry. A `401` or "OAuth token revoked" means stop and report.
- State-changing work runs only on `ocr-4-5-*` stacks this run starts and removes, at most two at once, on 127.0.0.1. The dev slot `c50-rush-a` (`server` `ocurush-slot-a`, `namespace` `SC`) is read-only probing only. No other instance.
- 🔒 Never print a credential value, a seat token, an engine-log row's text, a capture's text, a failed assertion's text or a product error text. Print counts, booleans, codes and seconds. When a test or probe fails, send its output to a file under `/private/tmp/claude-501/s/052536197376/scratchpad/`, in the folder `impl-4-5/` (QA: `qa-4-5/`; review: `cr-4-5/`), and print only names, line numbers and codes:
  - the Playwright summary: `grep -E '^ +[0-9]+ (passed|failed|flaky|skipped)'`;
  - failing titles: `grep -E '^ +[0-9]+\) '`.

**Shared surfaces:**
- the art id list and catalog, which `art.spec.js` enumerates;
- the `ASSETS.md` `web/art/` row;
- `frame.spec.js`'s `CONTRAST_STATES`, `TEXT_KINDS` and coverage test;
- the stack's one seat and queue: every live test clears it before and after, and takes its own.

Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (once) `time docker ps`, then `bash ci/stack.sh up 4-5 e2e`. Iterate on page files with `docker compose -f docker-compose.yml -p ocr-4-5-e2e cp web/<f> iris:/opt/ocurush/web/<f>`. Evidence comes from a stack built from the final tree.
- (loop) `bash tests/ci/web.test.sh > <scratch>/impl-4-5/web.txt 2>&1; echo rc=$?`.
- (loop) `art.spec.js` in three calls, each `OCR_E2E_STACK=ocr-4-5-e2e bash ci/e2e.sh browser e2e/art.spec.js <filter> > <scratch>/impl-4-5/art-<n>.txt 2>&1; echo rc=$?`, with these filters:
  - `--grep-invert "live"`;
  - `-g "the game plays when the art fails"`;
  - `-g "a live season"`.
- (loop) `e2e/frame.spec.js`, run the same way.
- (once, final tree) The regression runs, one call each, the same way: `e2e/motion.spec.js`, `e2e/phases.spec.js` (about 2.1 min), `e2e/seat.spec.js`, `e2e/season.spec.js`, `e2e/board-null.spec.js`, `e2e/tablet.spec.js` and `e2e/heartbeat.spec.js`. The contract specs and the unit classes are not run, because no route, shape or `src/` file changes.
- (once) Hermeticity on a fresh `ocr-4-5-f2` built from the final tree; remove `e2e` first if two stacks are up. Run `art` (the three calls) and `frame` forward, then in reverse, one call each, all green. Then remove `f2`.
- (once) With no `ocr-*` stack up, one call each: `bash ci/local-paths.sh`; `bash ci/gate.sh paths` (`PASS paths`); `bash ci/gate.sh content` (`PASS content`, so no report is stale); last, `bash ci/gate.sh shell` (`PASS shell`; about 150-230 s, once, never re-submitted).
- (once) **Mutations (Rule 19).** For each: back up, mutate, observe red, restore with `cp`, and confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC1: an item alt word changed in `catalog.json` -> 9a red;
  - AC2: `'chocolate-santa': candyCane` in `DRAWINGS` -> 9b wiring red; `item()`'s viewBox set to `0 0 480 300` -> 9b red;
  - AC3: `art.js` leaves a catalog entry with no tree empty instead of the `p` -> 9c undrawn red;
  - AC4: `art` removed from a fixture scene file (restored with `cp`) -> 9c content red;
  - AC5: `view.js` adds no slot to a `supplier` scene -> 9d red;
  - AC6: the placeholder's color set to `--color-wall` -> the new contrast state red;
  - AC7: a literal color (`'#D9483B'`) added to `candy-cane.js` -> `web.test.sh` red (literal-color rule).

**Manual checks:**
- Render each of the four item pictures once to `<scratch>/impl-4-5/` and look at it: one centered object in the badge, readable at 48 px, showing its Task 5 elements. Nothing from this check is committed.
- `git diff --name-only` (with untracked files) holds only the Task 1-10 files, `web/art/season-result.js` and this spec. It holds no `src/`, `docs/`, season folder, spine, `epics.md`, `_bmad/` or `irislib/` file.
- There is no non-ASCII byte in `web/` or the tests (Rule 14).
- At the end, `ci/stack.sh names` lists no `ocr-4-5-*` project.

**Mutations run (Rule 19):**
- mutation: an item alt word changed in `catalog.json` -> `art.spec.js` "holds the nine alt texts" red (9a)
- mutation: `'chocolate-santa': candyCane` in `DRAWINGS` -> "the scene art chocolate-santa" red at the wiring assertion (9b)
- mutation: `item()` viewBox set to `0 0 480 300` -> "the scene art gift-basket" red at the viewBox assertion (9b)
- mutation: `art.js` leaves a catalog entry with no tree empty instead of the `p` -> "every non-failed scene of the fixture states shows its alt text" red (9c undrawn)
- mutation: `art` removed from `supplier-late-truck.json` -> "every scene file of the content names an art id" red (9c content)
- mutation: `view.js` adds no slot to a `supplier` scene -> "a live season" red (9d)
- mutation: the placeholder's color set to `--color-wall` -> the frame contrast state "an undrawn art id (the placeholder)" red (10)
- mutation: a literal color added to `candy-cane.js` -> `web.test.sh` red (literal-color rule)

**Mutations run in QA (Rule 19):**
- `tests/e2e/art.spec.js` (QA): new test "the packing-line and season-result trees are the trees they were before the item pictures" (AC7), which pins the JSON length and sha-256 of both trees as they were at `2b433b0`.
- mutation: the gift ribbon width 4 -> 5 in `web/art/kit.js` -> "the packing-line and season-result trees are the trees they were before the item pictures" red (QA)
- mutation: a scene file's art `late-truck-bay` -> an id not in the catalog -> "every scene file of the content names an art id of the catalog" red (QA)
- mutation: catalog id `damp-dock-door` renamed, so a real scene names an id not in the catalog -> "a live season" red at the strict catalog-id expect, not skipped (QA)
- mutation: a literal near-token color (`#1B3C5C`) on the `.badge` rule of `frame.css`, copied into the stack -> "the scene art candy-cane" red at the token-only paint assertion (QA)
- mutation: `'p[]'` removed from `TEXT_KINDS` -> frame "between them the states show every kind of text" red (QA)
- mutation: the undrawn art id state removed from `CONTRAST_STATES` -> frame "between them the states show every kind of text" red (QA)

**Mutations run in code review (Rule 19; each on `ocr-4-5-cr-e2e`, the page file mutated in the stack's copy only and restored byte for byte, the tree unchanged after each):**
- mutation: `art.js` maps the drawn `late-truck-bay` to no drawing (`'late-truck-bay': null` in `DRAWINGS`), so a real supplier scene shows the placeholder -> "a live season" red at "the scene shows its picture when its id is drawn" (9d, AC5; the version before review passed it)
- mutation: `view.js` gives a failed scene its art slot -> "every non-failed scene of the fixture states shows its picture and its alt text" red at "the scenes shown with a slot" (9c, AC3)
- mutation: `basket()` draws its default contents when given an array -> "the gift basket holds the candy cane, the gingerbread cookie and the wrapped box, not the default contents" red (AC2, the gift basket's contents)

**Byte-identity proof (AC7):** the `packing-line` and `season-result` modules at `2b433b0` and in the final tree were imported in Node and their JSON trees compared: both identical (12166 and 13115 bytes).

## Auto Run Result

Status: done
Blocking condition: none

- Summary: four item badges (candy-cane, gingerbread-cookie, chocolate-santa, gift-basket) drawn from new kit parts, registered in the catalog, `art.js`, `content/art-ids.json` and `ASSETS.md`; Playwright checks that no non-failed scene renders without its picture or alt text (fixtures drawn and undrawn, every scene file, the live season); DW-174 undrawn-id contrast state with `p[]` in `TEXT_KINDS`.
- Files: `content/art-ids.json` (four ids); `web/art/catalog.json` (four entries); `web/art/kit.js` (`item`, `candyCane`, `gingerbread`, `sprig`, `bow`, `gift`; `basket` takes contents); `web/art/season-result.js` (imports `gift`); `web/art/candy-cane.js`, `gingerbread-cookie.js`, `chocolate-santa.js`, `gift-basket.js` (new); `web/js/art.js` (registration); `web/theme/tokens.css` (three chocolate tokens); `web/theme/frame.css` (eight paint classes); `ASSETS.md`; `tests/e2e/art.spec.js`; `tests/e2e/frame.spec.js`.
- Review: 14 findings, 0 high, 0 medium; patches applied 0 (one gap resolved by a byte-identity proof), deferred 0, rejected 13 with reasons in `## Review Triage Log`.
- Follow-up review recommended: false (no patched high, fewer than two patched mediums).
- Verification: `web.test.sh` 23 passed; art.spec.js in three calls (29, 4, 1) and frame.spec.js (29) green on `ocr-4-5-e2e` and on a fresh `ocr-4-5-f2`, forward and reversed; motion 5, phases 94, seat 3, season 1, board-null 1, tablet 1, heartbeat 1; `gate.sh paths`, `content` and `shell` PASS; `local-paths.sh` exit 0; no non-ASCII in `web/` or the two specs; eight mutations observed red and restored; no `ocr-4-5-*` stack remains.
- Residual risks: the item pictures have no consumer yet (R-3); the gift basket is dense at 48 px; the new content check binds Epic 6's scene files to catalog art ids.
