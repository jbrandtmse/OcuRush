---
title: 'Story 4.4: The art catalog and the key illustrations'
type: 'feature'
created: '2026-12-09'
status: 'done'
baseline_revision: 'd4fa87a130930d63b9eea5bc14cc3ce4fd2c64bc'
baseline_commit: 'd4fa87a130930d63b9eea5bc14cc3ce4fd2c64bc'
review_loop_iteration: 0
followup_review_recommended: true
context:
  - '{project-root}/docs/art-direction.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** Every scene, the day's board and the season's result are text only. `web/art/` is empty, so no art id in `GET /state` draws anything, and the art direction's five key pictures do not exist.

**Approach:** Add `web/art/catalog.json`, which lists the five ids of `content/art-ids.json` with alt text, source and license. Add one drawing module per id, built from a shared kit of cut-paper shapes. Add one art module, loaded on its own, that fills each picture slot the view leaves: with the drawing when one exists, else with the alt text in a framed placeholder. A new picture fades in over `--motion-scene` (DW-172). The game stays fully playable when any part of the art fails.

## Boundaries & Constraints

**Always:**
- Pictures are original inline SVG built in code in the flat cut-paper style of `docs/art-direction.md`: `viewBox="0 0 480 300"`, the ground in the lower third, the focus on a third, three planes, one warm focus, no outlines, texture or gradients, and a few still snowflakes in front.
- Paint goes only through classes and tokens. No literal color, font, duration or easing anywhere in `web/`; `web.test.sh` scans `web/art/` too.
- The drawn picture is `<svg role="img" aria-label="<the catalog alt>">`. A placeholder is a `<p>` holding the alt text inside the framed slot. Both are built with `createElementNS`/`createElement` and `textContent`; no markup is parsed.
- The view stays a renderer. Its art slots are opaque to `patch()`, so a state that does not change changes no DOM node, and the art module does not either.
- The page's words (`WORDS`), routes, focus moves, keyboard play and the 4.1-4.3 guarantees are unchanged. Nothing loads from outside `/ocurush/`.

**Never:**
- No visual-regression or screenshot comparison in tests, and no art polish beyond the ACs (Contest Planner directive).
- No text, `<text>` element, sign or digit inside a picture. No `href`, `style`, `on*`, `<script>`, `<foreignObject>`, `<image>` or `<use>` in a drawing.
- No third-party asset, font or package. No change to `GET /state`, `state-shape.json` or `docs/api.md`. No game rule in JavaScript.
- No item pictures and no art for other scene kinds (Story 4.5).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Drawn scene | a scene with `art` = a catalog id that has a drawing | the scene section shows `figure[data-key="art"][data-art=<id>] > svg[role=img]` whose `aria-label` is the catalog alt | none |
| Board / result | `board` or `result` is an object | the board section shows `packing-line`, the result section `season-result` | none |
| Not drawn | a catalog id whose drawing module exports no tree | the figure shows the framed placeholder `p` with the catalog alt; no svg | none |
| Unknown or no art | `art` is `null`, empty, or not in the catalog | no figure (null or empty), or an empty figure, which is hidden | none |
| Art module fails | `js/art.js`, `catalog.json` or a drawing fails to load or throws | figures stay empty and hidden; scenes, options, choice, outcome, board and Next day all work | the page shows no art error text |
| Quiet poll | the same state is read again | 0 DOM mutations | none |
| Motion | a figure is filled | with motion on, the svg runs `scene-in` over `--motion-scene` (250 ms); under reduced motion, no animation | none |

</intent-contract>

## Code Map

- `content/art-ids.json` -- the five ids: `late-truck-bay`, `short-dated-shelf`, `damp-dock-door`, `packing-line`, `season-result`. The fixture season draws the first three as scene `art`. `packing-line` and `season-result` are named by no scene. `GET /state` carries `art` only on scenes (`docs/api.md` l.131-135, `state-shape.json` l.83/117). `board` and `result` carry no art id (R-2).
- `docs/art-direction.md` -- the rules (1-7), composition, color anchors, motion ("a new scene's picture fades in over 250 ms"), "What to draw" item 1, and "alt text that says what is in it and what is wrong, in one sentence".
- `docs/art/reference/reference-style-a-drawing.py` `scene()` l.166-366 and helpers `rings`, `pine`, `swag`, `lights` (l.43-115) -- the owner's approved scene: sky light box, hills, road, pines, the building with bays, the lit bay with rack and boxes, the warm light pool and the dock. Its shapes and code may be reused (art direction, Notes for Epic 4). Its colors are literal; a drawing uses token classes instead.
- `web/index.html` -- `#frame` holds the filter defs `#soft-blur`, `#pool-blur` and `#shade` (with `feDropShadow.shade`). The frame is always in the page, so the art reuses these by `filter="url(#...)"`. Scripts: `main.js`, then `motion.js` (l.11-12).
- `web/theme/frame.css` l.367-402 -- the paint classes, each `#frame .<name> { fill|stroke: var(--color-*) }`. Extend their selectors to the art slot; do not copy them. `#game section[data-key^="scene:"]` is at l.215.
- `web/theme/tokens.css` -- the colors, `--radius-art: 14px`, `--motion-scene: 250ms` (0 ms under reduced motion), `--motion-ease`.
- `web/theme/motion.css` -- rules only under `:root[data-motion="on"]`. `web/js/motion.js` is the only setter of `data-motion`.
- `web/js/view.js` -- `node()`/`parent()` l.66-67; `sceneNode()` l.97-125 (failed scenes return early); board and result sections in `build()` l.152-169; `sync()` l.196-212 removes unknown attributes and rewrites `textContent`, and `patch()` l.217-232 removes unkeyed children, so a slot that the art module fills must be opaque to both.
- `web/js/main.js` l.80-82 -- `patch(gameEl, build(...))` on every read.
- `src/OcuRush/Api/Page.cls` `Serve` l.37-55 -- the type comes from `%CSP.StreamServer.FileClassify`. Its table (`irislib/%CSP/StreamServer.cls`) has no `json`, so `.json` would be `application/octet-stream`. Measured on the slot (read-only): `^%SYS("CSP","MimeFileClassify","JSON")` is undefined. A JSON module import needs a JSON MIME type (R-3).
- `tests/ci/web.test.sh` -- `scan()` (the forbidden-call, non-ASCII and fetch checks read only `web/js`; the `https?://` rule reads all of `web/`); `scan_theme` reads every file; `art_is_listed` and `rule_art_listing` check ASSETS.md; scratch trees use `make_tree`/`breaks_with`/`passes_with`.
- `tests/e2e/support.js` -- `test` (guard: any GET under `/ocurush/` passes), `serveFixtures`, `fixture`, `openOnScene`. `tests/contract/stack.js` has `clearSeat`. Fixtures `state-scenes` (scene art `short-dated-shelf`, `late-truck-bay`), `state-outcome`, `state-season-end`.
- `tests/e2e/phases.spec.js` l.420-436 -- 0 mutations on a quiet poll; `bodyText` digit checks. `frame.spec.js` l.160 skips `svg` in its text and contrast walk. `motion.spec.js` (a) expects `document.getAnimations().length` 0 under reduced motion on a live scene.
- `ASSETS.md` -- "Art drawn in this repository" table (4.3 rows).

## Tasks & Acceptance

**Execution:**
1. `src/OcuRush/Api/Page.cls` -- In `Serve`, answer a `.json` file (extension in any case) as `application/json`, a text type (UTF-8). Every other type stays `FileClassify`'s. No other change (R-3).
2. `web/theme/tokens.css` -- Add color tokens only if a drawing needs a tone that the anchors lack. Each is named `--color-art-<role>` and takes its value from the owner's reference sample (R-4). Keep the reduced-motion block.
3. `web/art/kit.js` -- New. Pure functions that return picture trees and touch no DOM. A tree node is `{ tag, attrs, children }`. Tags allowed: `svg g rect circle ellipse path polygon`. Attributes allowed: `class x y width height rx ry cx cy r d points transform opacity filter fill-rule stroke-width stroke-linecap viewBox preserveAspectRatio`. `filter` is one of `url(#shade)`, `url(#soft-blur)` and `url(#pool-blur)`. The kit holds the shared cut-paper parts, adapted from the reference: the sky light box (sheets with round holes), stars, hills, pines, snow ground and bank, warehouse wall and roof with a snow cap, bay door (lit or dark), worker, box, pallet, gift basket, delivery truck, warm light pool and still flakes. Each part paints by class.
4. `web/art/late-truck-bay.js`, `short-dated-shelf.js`, `damp-dock-door.js`, `packing-line.js`, `season-result.js` -- New. Each module's default export is its picture tree: root `svg` with `viewBox="0 0 480 300"`, composed from the kit. What each picture must show, so that the problem is visible without the text:
   - late truck: a lit, empty open bay (the warm focus) on untouched snow, with the delivery truck small and far off down the road under the dawn sky;
   - short-dated shelf: inside the storeroom, a nearly bare shelf with one lot of candy boxes left (the warm focus) and a red tag on it;
   - damp weather: an open dock door with pale, low-opacity sheets of damp air drifting in, a fogged window, and boxes of cookies near the door in the lamp's pool (the warm focus);
   - the day's board: the lit packing line with gift baskets, two small workers, a pallet of finished baskets, and one empty place on the line;
   - the season's end: the warehouse under fresh snow at dawn, a loaded truck pulling away from the lit bay (the warm focus), a few wrapped boxes left on the dock, evergreens and a wreath.
5. `web/art/catalog.json` -- New. A JSON array with one entry per id of `content/art-ids.json`: `{ "id", "alt", "source": "original, this repository", "license": "MIT" }`, with the alt texts of R-1.
6. `web/js/art.js` -- New: the art module. It is loaded by its own `<script type="module">`, so that its failure cannot stop `main.js`. It:
   - statically imports `../art/catalog.json` `with { type: 'json' }` and the five drawings;
   - declares `const SVG_NS = 'http://www.w3.org/2000/svg';` once (R-5);
   - watches `#game` with one `MutationObserver` (`childList`, `subtree`, and attribute `data-art`), and scans once at load;
   - fills each `figure[data-key="art"]` whose content does not match its `data-art`. With a valid tree it builds the svg through allowlisted tags and attributes only; it skips any other tag or attribute, and sets `role="img"` and `aria-label` = the alt. With a catalog entry and no tree it builds the placeholder `<p>` with the alt through `textContent`. Otherwise it leaves the figure empty;
   - writes nothing when every figure already matches, so a quiet poll causes 0 mutations;
   - makes no fetch, uses no storage, sets no style and holds no color.
7. `web/js/view.js` -- Add an opaque node kind, such as `{ tag, key, attrs, opaque: true }`: `sync()` sets its attributes but never its children or text, and `patch()` leaves its children alone (extend `node`/`sync`; no copy). Add `figure` key `art` with `data-art`:
   - in `sceneNode` right after the `kind` heading, when `scene.art` is non-empty text and the scene has not failed;
   - in the board section after its heading, with `packing-line`;
   - in the result section after its heading, with `season-result`.
   Hold these two ids as named constants outside `WORDS` (R-2). No other change.
8. `web/index.html` -- Add `<script type="module" src="/ocurush/js/art.js"></script>` after the `motion.js` line. Nothing else changes.
9. `web/theme/frame.css` -- Style `#game figure[data-key="art"]`:
   - margin 0, `aspect-ratio: 16 / 10`, `--radius-art`, `overflow: hidden`, on `--color-deep` with a hairline border;
   - `> svg` as a block at 100% width and height;
   - `> p`, the placeholder: centered, padded, `--color-text-soft-on-navy`;
   - `:empty` as `display: none`.
   Extend the paint-class selectors at l.367-402 so the same classes also paint inside the art slot, for example `#frame .wall, #game figure[data-key="art"] .wall`. Add the new paint classes the kit uses, each set to a token.
10. `web/theme/motion.css` -- DW-172: `:root[data-motion="on"] #game figure[data-key="art"] > svg { animation: scene-in var(--motion-scene) var(--motion-ease) both; }` and `@keyframes scene-in`, opacity 0 to 1 with no movement.
11. `tests/ci/web.test.sh` -- Extend, do not copy (R-6), and update the header comment:
   - (a) `scan()`'s per-file checks (forbidden calls, network APIs, style values, storage, fetch outside `api.js`, non-ASCII) also read `web/art/*.js`, and a `web/art` file other than `.js`, `catalog.json` and `.gitkeep` is a violation;
   - (b) the `https?://` rule lets exactly one line pass: `const SVG_NS = 'http://www.w3.org/2000/svg';` in `js/art.js`. Scratch trees show that the same line in another file is found, that a second URL in `art.js` is found, and that `innerHTML` in `web/art/x.js` is found;
   - (c) `art_is_listed` requires a `web/art/` row from "original, this repository" under MIT that names every `web/art/<id>.js` but `kit.js`, plus one `rule_art_listing` variant with an id dropped from the row.
12. `tests/e2e/art.spec.js` -- New. Failure output holds ids, keys and counts only.
   - (a) The catalog, read in Node: the ids equal the set in `content/art-ids.json`, with no duplicate. Each entry has non-empty `alt`, `source` and `license`, and the license is in `[MIT, BSD-2-Clause, BSD-3-Clause, Apache-2.0, ISC, 0BSD]`. Each alt is one ASCII sentence with no digit (`/^[A-Z][^.!?0-9]*\.$/`). `web/art/<id>.js` exists for each id, and no other drawing module does.
   - (b) Served: `GET /ocurush/art/catalog.json` answers 200, `application/json`, and parses to the same list.
   - (c) Each id drawn, on fixtures through `serveFixtures`: for each of the five ids, `state-scenes` with `scenes[0].art` set to the id. The figure holds one `svg[role=img]` whose `aria-label` equals the catalog alt and whose `viewBox` is `0 0 480 300`, and no placeholder. It has no `text`, `image`, `use`, `foreignObject` or `script` element. Every shape's computed `fill` and `stroke` is `none` or one of the resolved `--color-*` tokens. The board (`state-outcome`) shows `packing-line` and the result (`state-season-end`) shows `season-result`.
   - (d) Placeholder: route `/ocurush/art/late-truck-bay.js` to `export default null;`. A `late-truck-bay` scene then shows a visible `figure > p` with the catalog alt and no svg, inside a frame whose radius is `--radius-art`.
   - (e) Art failing, live: route `/ocurush/js/art.js` to a 404, then play with `openOnScene`, choose an option and see its outcome. There is 0 visible figure, and the options, the outcome and Next day work. A second case routes `catalog.json` to a 500.
   - (f) Fade: with motion on, a newly drawn svg has an animation `scene-in` whose duration is 250 ms. Under `reducedMotion: 'reduce'` it has none. A quiet poll after the drawing causes 0 mutations.
   - (g) Integration, live (Rules 1-3): `clearSeat()` before and after. New game, then click through every day of the fixture season to the result. Read each `GET /state` answer. Every scene section whose real state names an art id shows that drawing (aria-label = the catalog alt), each settled day's board shows `packing-line`, and the result shows `season-result`. At least one key scene picture was seen.
13. `ASSETS.md` -- In "Art drawn in this repository", add the row ``| `web/art/` | The five key scene pictures (late-truck-bay, short-dated-shelf, damp-dock-door, packing-line, season-result), their shared shapes (`kit.js`) and their catalog (`catalog.json`) | original, this repository | MIT (the repository's license) |``, and say that `web/js/art.js` draws them.

**Acceptance Criteria:**
- AC1 (catalog): Given `web/art/catalog.json` and one module per art id, when `art.spec.js` (a) and (b) run, then the catalog lists exactly the ids in `content/art-ids.json`, each with alt text, source and a license from the allowed list, and the page can load it.
- AC2 (placeholder): Given a scene whose art id has no drawing, when the page shows it, then its alt text is shown in a framed placeholder (12d), and an unknown id or `null` shows nothing.
- AC3 (five drawn): Given the art direction's list, when the story closes, then the five key pictures are drawn in code by `web/art/*.js`. They are original, in the token palette, have no text, and are labeled with their alt (12c). Each shows the elements listed in Task 4 (manual check below).
- AC4 (integration): Given a real stack, when the fixture season is played to its result, then each scene, board and result shows its drawing (12g).
- AC5 (playable without art): Given the art module, the catalog or a drawing fails, when a player plays a scene to its outcome, then the game plays fully and shows no art (12e). With no picture drawn, the scene text, options and focus are those of 4.1.
- AC6 (DW-172): Given motion is on, when a new picture appears, then it fades in over `--motion-scene` (250 ms); under reduced motion there is no fade, and `motion.spec.js` (a) stays green (12f).
- AC7 (guards): Given the final tree, when `web.test.sh` runs, then it passes, its new scratch trees go red as Task 11 lists, and `ASSETS.md` lists the new art.
- AC8 (regression): Given the final tree on a stack, when `frame`, `motion`, `phases`, `seat`, `season`, `board-null`, `tablet` and `heartbeat` run, then all pass unchanged. If one asserts the old child list of a section, the implement stage changes only that assertion and lists it under R-6.

### Review Findings

Code review, 2026-12-09: Tier 1, review_mode full, baseline `d4fa87a`; layers blind-hunter, edge-case-hunter, verification-gap and acceptance-auditor (none failed). 29 raw rows, 21 root causes: high 0, medium 7, low 13, false 1. 18 patched, 1 deferred (routed), 2 rejected.

- [x] [Review][Patch] (medium) A picture drawn above the focused control pushes it out of view [web/js/art.js:98] -- blind. Measured on desktop (1280 by 800): a new day's first option at top 874 px and Next day after an outcome at top 2226 px, both off-screen, because `art.js` fills the slot after `main.js` has focused and scrolled. Fix: `scan()` scrolls a focused control that was in view back into view by the least distance when a fill pushed it out; focus never moves. Tests: `the focused control` (two).
- [x] [Review][Patch] (medium) The namespace self-check of `web.test.sh` could not fail [tests/ci/web.test.sh:503] -- edge, gap, blind. `sed -i.bak` left `js/art.js.bak`, with the original URL, in the scanned tree; dropping the allowance's line-content compare left the old suite 23 of 23 green (measured). Fix: the changed file is written with no backup, and the hit must be on `js/art.js` itself.
- [x] [Review][Patch] (medium) `stays the same node` raced the 250 ms poll, and its `count >= 2` could not fail [tests/e2e/art.spec.js:263] -- gap, auditor. Fix: the second state is held (`hold()`) until the svg is marked; the count assertion is removed.
- [x] [Review][Patch] (medium) No test pinned that a failed scene has no picture slot (Task 7) [tests/e2e/art.spec.js:250] -- gap. Fix: a fixture test on `state-scene-failed`.
- [x] [Review][Patch] (medium) The 12c wiring check compared tags and classes only, so an allowlist that dropped `transform`, `opacity`, `d` or `points` left every picture test green [tests/e2e/art.spec.js:151] -- gap. Fix: each element's attributes must equal its tree node's.
- [x] [Review][Patch] (medium) Rule 2: the room (wall, panel lines, ceiling), the floor, the hanging lamp and `SHADE` were copied across the drawings [web/art/kit.js:84] -- auditor, blind. Fix: kit `interior()`, `floor()`, `lamp()` and an exported `SHADE`; the `damp-dock-door` tree is byte-identical, and the other two lamps move by one or two units (looked at).
- [x] [Review][Patch] (low) The packing line showed an empty basket where Task 4 and the R-1 alt have one place still waiting for its basket [web/art/packing-line.js:15] -- auditor, blind. Fix: that place is left empty, a gap in the row (looked at).
- [x] [Review][Patch] (low) `bay()` put the gold light strip over dark bays too, against its own comment and one warm focus [web/art/kit.js:76] -- auditor. Fix: the strip is drawn over a lit bay only (looked at).
- [x] [Review][Patch] (low) The placeholder cut off its alt text on a narrow screen (at 320 px, 163 px of text in a 147 px box) [web/theme/frame.css:482] -- edge, blind. Fix: a slot that holds a placeholder is not clipped, and the placeholder takes at least the 16:10 height, so the slot grows to fit. Test: `holds its whole alt text on a narrow screen`.
- [x] [Review][Patch] (low) 12g would time out on a live scene that failed, since `view.js` gives it no slot [tests/e2e/art.spec.js:418] -- edge. Fix: failed scenes are skipped.
- [x] [Review][Patch] (low) `art_is_listed` matched a drawing id as a substring [tests/ci/web.test.sh:523] -- edge. Fix: a whole-word match, and a `packing-lines` variant in `rule_art_listing`.
- [x] [Review][Patch] (low) `art_is_listed` split the drawing paths on spaces [tests/ci/web.test.sh:523] -- edge. Fix: a `while read` loop.
- [x] [Review][Patch] (low) `catalog.json` was outside the non-ASCII check while the header claimed all of `web/art` [tests/ci/web.test.sh:178] -- edge, blind. Fix: the catalog is checked, with a scratch case, and the header says so.
- [x] [Review][Patch] (low) `expect(boards).toBe(days)` in 12g could not fail [tests/e2e/art.spec.js:384] -- gap. Removed; the board check inside the loop is the pin.
- [x] [Review][Patch] (low) AC8 had no `mutation:` line [this spec, Verification] -- gap. Recorded below.
- [x] [Review][Patch] (low) 12c drew only three ids as scene art, where Task 12c asks for all five [tests/e2e/art.spec.js:171] -- auditor.
- [x] [Review][Patch] (low) A failure could print an alt text or the catalog body, against Task 12 [tests/e2e/art.spec.js:40] -- auditor, blind. Fix: compared in the test, with id-only messages.
- [x] [Review][Patch] (low) The Next day busy retry, the option loop and the mutation counter were copied within `art.spec.js` [tests/e2e/art.spec.js:29] -- auditor. Fix: `advanceDay`, `playScenes` and `countMutations`.
- [x] [Review][Defer] (medium) The placeholder text is outside `frame.spec.js`'s contrast check [tests/e2e/frame.spec.js] -- gap. Deferred: DW-174, routed to `4-5-illustrations-for-every-scene-kind-and-item` (`frame.spec.js` is 4.3's, and no player sees a placeholder until 4.5 lists an undrawn id).

Rejected:
- (low) edge: a `.js` file under `web/` outside `js/` and `art/` escapes the per-file scans. Pre-existing (4.1), no such file exists, and the fix is a new rule; wontfix-theoretical, real once a module lands outside `web/js` and `web/art`.
- (false) edge, claim: one missing drawing blanks every slot. The matrix row "Art module fails" and Decided 2 ask for exactly this (static imports, all or nothing), and the game plays (12e).

## Spec Change Log

- 2026-12-09 (lead, spec validation): R-1, R-3 (with the content-gate condition), R-4, R-5/R-6 kept (vetoes U-97..U-100); R-2 decided. See `### Lead rulings`.

## Review Triage Log

### 2026-12-09 — Review pass
- verdicts: 28 findings — high 0, medium 2, low 26, false 0, maybe-false 0 (7 rows patched, in 5 root causes; 21 rows rejected)
- findings:
  - `[low]` `[reject]` Blind: one bad drawing or the catalog fails and every picture goes — the spec's matrix row "Art module fails" and Task 6 (static imports) ask for exactly this; the figures stay empty and hidden and the game plays (12e, now also with one drawing 404).
  - `[low]` `[reject]` Blind: JSON import attributes need a current browser — the JSON module is the ruled R-3 design (fetch outside `api.js` is forbidden); the game plays without art.
  - `[low]` `[reject]` Blind: the filter ids live in the frame and `SHADE` is repeated — R-4(d) reuses the frame's defs by decision; the repeats are one-line constants, no named harm.
  - `[low]` `[patch]` Blind: no unit test for the `.json` branch of `Page.Serve` — added `WebApps.TestServeAnswersAJsonFileAsJson` (type, charset, body); `WebApps` 16 of 16 pass, and red with the branch removed.
  - `[low]` `[reject]` Blind: a one-time layout jump when the pictures load — cosmetic, first load only, and the spec fixes the `:empty` hidden rule (Task 9).
  - `[low]` `[reject]` Blind: the frame's color rules are listed twice by selector — Task 9 asks for this extension by selector, and a shared selector would touch the frame's rules.
  - `[low]` `[reject]` Blind: ASSETS.md says "key scene pictures" for all five — the row text is Task 13's, word for word.
  - `[low]` `[reject]` Blind: tests do not check that a picture matches its alt text — composition is a manual check by decision 8 and the Contest Planner directive (no screenshot comparison); the wiring finding below covers the machine-checkable part.
  - `[low]` `[reject]` Blind: the board and result ids are constants in `view.js` — R-2, ruled; 12g reads them live.
  - `[low]` `[reject]` Edge: static imports are all-or-nothing — same as the first Blind row.
  - `[low]` `[reject]` Edge: no fallback for a browser without JSON import attributes — same as the second Blind row.
  - `[low]` `[reject]` Edge: pictures need the frame's filter defs — same as the third Blind row.
  - `[low]` `[reject]` Edge: a non-finite number in a tree attribute — a drawing is authored code under test (12c counts shapes); no reachable path.
  - `[low]` `[reject]` Edge: duplicate or empty-alt catalog entries are dropped silently — 12a fails on a duplicate id or an empty alt, so the catalog cannot ship that way.
  - `[low]` `[reject]` Edge: `matches()` does not compare the alt — the catalog is a static module of the page; no path changes it while a figure holds its picture.
  - `[low]` `[patch]` Edge: the `.json` branch has no unit assertion — same as the Blind unit-test row; one patch.
  - `[low]` `[reject]` Edge: the namespace allowance matches on the literal root path — `scan` is always called with the same root form in the script and its scratch trees, and the rule is red-tested.
  - `[low]` `[reject]` Edge: `catalog.json` is not scanned for non-ASCII — `alt` is checked ASCII by 12a, and the other two fields are checked against a list and a non-empty text.
  - `[low]` `[reject]` Edge: 12c checks that a fill is some token, not the class's own token — Task 12c asks for "one of the resolved tokens"; the renamed-class mutation is red.
  - `[low]` `[reject]` Edge (claim): an empty svg tree shows a blank framed box — Decided 4 counts a tree as present; a drawing here is a repository file with 20+ shapes (12c).
  - `[medium]` `[patch]` Gap: nothing pins an art id to its own drawing — 12c now imports the id's module in the page and compares its tree (tags and classes, in order) with the svg on the slot; swapping two drawings in `DRAWINGS` goes red.
  - `[medium]` `[patch]` Gap: the allowlist of `art.js` is never exercised — new test `a drawing is built through the allowlist` routes a drawing with a script, foreignObject, image, `onload`, `onclick`, `style`, `href`, a foreign filter and a nesting of 14; only the allowed parts are drawn.
  - `[low]` `[patch]` Gap: the unknown-id assertion can pass before `art.js` has run — the test now awaits `import('/ocurush/js/art.js')` and a tick before the negative checks.
  - `[low]` `[patch]` Gap: `Page.Serve` `.json` has no `WebApps` case — same as the unit-test patch; an upper-case file name cannot be served without a file of that name, so the `$ZConvert` half is carried by reading only (reopen_if: a `.JSON` file ever lands under `web/`).
  - `[low]` `[patch]` Gap: no case for one failing drawing — added to the 12e table (`damp-dock-door.js` answers 404: no visible figure, the game plays); the `data-art`-attribute path is left unexercised because no game state changes a figure's art in place (reject, negligible).
  - `[low]` `[reject]` Gap, Rule 19: the quiet-poll half of AC6 and AC8 have no mutation line — mutation lines are recorded in `## Verification`; the first showed that the planned quiet-poll mutation (`opaque` guard) is green on the svg and red only on the placeholder, so a placeholder quiet-poll test was added (`a quiet poll leaves the placeholder as it is`).
  - `[low]` `[reject]` Gap, other: the content gate must regenerate `playthrough.json` — done as the ruled R-3 condition (see Auto Run Result).
  - `[low]` `[reject]` Gap, other: the token palette regex of 12c would miss a non-color token — all 37 `--color-*` tokens are colors today.

## Design Notes

### For the lead's ruling (veto window; planned in full, built as written unless vetoed)
- **R-1, public text: the five alt texts** (catalog `alt`; read by screen readers, shown in placeholders):
  - `late-truck-bay`: "A loading bay stands lit and empty at dawn while the truck it waits for is still far off down the snowy road."
  - `short-dated-shelf`: "A storeroom shelf is nearly bare, and the one lot of candy left on it carries a red tag because it expires soon."
  - `damp-dock-door`: "Damp air drifts in through an open dock door and fogs the window, right next to boxes of cookies that spoil in the damp."
  - `packing-line`: "Workers pack holiday gift baskets along a lit packing line at the end of the day, with one place on the line still waiting for its basket."
  - `season-result`: "The warehouse rests under fresh snow at the end of the week, with a loaded truck pulling away from the lit bay and a few wrapped boxes left on the dock."
  Each describes the fixed picture and makes no claim about the player's game. There is no other new public text: `WORDS` is unchanged. In `ASSETS.md` there is one new row (Task 13).
- **R-2, art for the board and the result.** `GET /state` carries an art id only on scenes; `board` and `result` carry none. The plan maps them in the page: the board section shows `packing-line` and the result section shows `season-result`, as fixed constants in `view.js`. This is presentation, not a game rule, and there is no server, shape or `docs/api.md` change. The alternative, `board.art` and `result.art` sent by the server, would be a server and shape change; it is not planned.
- **R-3, a non-test `src/` change:** `OcuRush.Api.Page.Serve` answers `.json` as `application/json`. The page loads the catalog as a JSON module, a static page file like the `.js` modules, so AD-9's "calls only `/ocurush/api`" holds. Browsers refuse a JSON module served as `application/octet-stream`, `FileClassify`'s answer for `json` (source read; the slot's override global is undefined, measured). Fallback if vetoed: `api.js` fetches the catalog (no `src/` change, but a page `fetch` outside `/ocurush/api`). The regression for this change is the `WebApps` unit class, plus 12b over real HTTP.
- **R-4, readings of `docs/art-direction.md`:**
  - (a) No signs or text inside pictures (rule 4 allows signs, it does not require them). Pictures then add no digit to the page and no text to its contrast walk.
  - (b) The page's falling snow stays behind the panels (4.3 R-4(a)), so each picture draws a few still flakes in front of its three planes.
  - (c) Tones that the anchors lack are added to `tokens.css` as `--color-art-*`, with values from the owner's sample ("All colors come from `tokens.css`").
  - (d) Art fills reuse the frame's filter defs and paint classes.
  - (e) The fade applies to the drawn svg only, not to the placeholder.
- **R-5, the SVG delivery and a `web.test.sh` rule change.** The drawings are JS modules that return trees, and `art.js` builds the SVG DOM with `createElementNS`. That call needs the SVG namespace string, which the `https?://` rule rejects. The rule therefore lets that one exact line pass in `js/art.js`, and stays red for any other URL or place (Task 11b). The namespace is a name, not a request. Fallback if vetoed: read the namespace from the frame, `document.querySelector('#frame svg').namespaceURI`, which needs no rule change but makes the art depend on the frame.
- **R-6, changes to 4.1-4.3 tests and guarantees:**
  - `web.test.sh` gains scope (11a), the one allowance (11b) and the listing (11c). No rule is removed.
  - The `view.js` `patch()` guarantee "an unchanged state changes no DOM node" is kept, and now includes the opaque art slots.
  - No other existing test is planned to change (AC8). `phases.spec.js`'s page-file filter already passes `/ocurush/art/` and `/ocurush/js/art.js`.
  - Third-party assets or dependencies: none.

### Lead rulings (spec validation, 2026-12-09, unattended run; policy d15df50a7)
- **R-1 the five alt texts: kept as written** (veto U-97).
- **R-2 board/result art mapped in the page: kept** (decide; presentation, no shape change).
- **R-3 `Page.Serve` answers `.json` as `application/json`: kept** (veto U-98), **with a condition:** this is a non-test `src/OcuRush/` change, so the play-through report's `engineHash` goes stale. After the last `src/` change, run `bash ci/content-gate.sh <a fresh ocr-4-4-* stack built from the final tree, no seat held> fixture-3day` once, then `bash ci/gate.sh content` (PASS), and leave the regenerated `content/fixture-3day/playthrough.json` in the commit; also run every unit class that exercises `OcuRush.Api.Page` (find them with a search of `src/OcuRush/Test/`), one class per call, besides `WebApps`.
- **R-4 art-direction readings (a)-(e): kept** (veto U-99).
- **R-5 and R-6, the one-line namespace allowance in `web.test.sh` and the widened scan/listing: kept** (veto U-100). No rule removed.

### Decided in-stage (each reversible inside this story)
1. **The epic context is reused.** It is valid: no planning file is newer, and it was recompiled at `8305dce`. Continuity is from 4.3 (`done`).
2. **The art module loads as its own `<script type="module">`**, like `motion.js`. A static import from `view.js` would let one broken drawing stop the page, and the scan forbids dynamic `import()`.
3. **Drawings are data (trees), and one module builds DOM.** Only `art.js` touches the DOM, under a tag and attribute allowlist. The drawings stay testable and cannot inject markup.
4. **The catalog is a JSON array** of `{id, alt, source, license}`. A drawing counts as present when its module's default export is a tree. Story 4.5 can list an id with no module, which then shows the placeholder.
5. **An unknown id or `null` art shows nothing.** No alt text exists for it, and the loader and the catalog test keep that case out of reach.
6. **The figure sits after the heading** in the scene, board and result sections.
7. **No split.** The five pictures share one kit and each is a variation (the direction's "new pictures are cheap"), and the catalog and wiring are small. This fits one story.
8. **Tests check structure, labels and token paint, not pixels.** Composition is checked once by eye: the manual check, with images kept only in the scratchpad (Contest Planner directive).
9. **`web/art/.gitkeep` stays** (4.3 precedent).
10. **Each built picture node carries `data-for="<id>"`**, which `art.js` reads to know that a slot holds the right picture (`matches()`); the attribute is the module's own, not a drawing attribute.
11. **`art.spec.js` has a local `playADay` helper** (about 10 lines of `openOnScene`'s loop plus the busy retry) because `support.js` is not in this story's file list; reason for the copy: the story's file list.
12. **Five tones were added to `tokens.css`** (`--color-art-road`, `-skin`, `-snow-shade`, `-steel`, `-rack`), values from the owner's sample (R-4c).
13. **Review additions:** `WebApps.TestServeAnswersAJsonFileAsJson` (`src/OcuRush/Test/WebApps.cls`), the wiring check in 12c, the allowlist test, the placeholder quiet-poll test and a drawing-404 row in 12e. They change no product file.

### Governing ADs (Rule 6)
- **AD-11:** tokens only; original SVG in code, one module per art id, registered in `web/art/catalog.json` with alt, source and license; a test that the catalog equals `content/art-ids.json`; the framed placeholder; playable as text; motion through the one module; `ASSETS.md`. Complied with.
- **AD-9:** the page still calls only `/ocurush/api` and holds no rule; there is no shape change (R-2, R-3).
- **AD-12:** only `ocr-4-4-*` stacks; the slot is read-only.
- **AD-17:** no added API request; the art loads with the page.
- **Conventions:** Public text (R-1), Output (tests print counts and ids), External requests (none).

### Integration (Rules 1-2)
- **Consumes:** 4.3's tokens, paint classes and filter defs, `motion.css`, and `data-motion`; 4.1's `view.js` `patch`/`build` and `#game`; the real `GET /state` scene `art`.
- **Integration AC:** AC4, `art.spec.js` (g): `view.js` and `art.js` against a real stack show each real scene's drawing.
- **Consumed-by:** Story 4.5 (the catalog, the kit, `art.js` and the placeholder, for the other art ids and the item pictures); Epic 6 `rush-week` (its scenes' art ids).

### Extend, don't copy (Rule 2)
- `view.js` `node`/`sync`/`patch` are extended.
- `frame.css` paint classes are extended by selector.
- `web.test.sh`'s `scan()`, `art_is_listed` and scratch-tree helpers are extended.
- The kit adapts the owner's reference shapes; this copy is granted by the art direction.
- `art.spec.js` reuses `test`, `serveFixtures`, `fixture`, `openOnScene` and `clearSeat`. The live season loop (12g) is written with clicks: `season.spec.js`'s loop is inline, keyboard-only test code with timing records, not a helper.

### Ledger (Rule 17)
- DW-172 (routed): addressed by Task 10 and AC6.

## Verification

Run from the repository root (the working directory the spawn prompt names), and check that `git rev-parse --show-toplevel` equals it first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`, and nothing that mutates a remote or triggers CI. Never read or write `_bmad-output/unattended`, never run `_bmad/scripts/unattended-inbox.sh`, and never read or grep `deferred-work.md`.
- Never `rm` a computed path (Rule 22); restore with `git checkout -- <file>` or `cp`. Read each document once (Rule 13).
- Every command runs in the foreground with `timeout: 600000`, one spec, suite or class per call. Never send two test-runner calls in one message. Each call finishes under 150 s; `ci/gate.sh shell` is the one exception (about 150-230 s, once, last, never re-submitted). Never `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once. Pass all of this, and the working directory, to every subagent.
- **Host guard:** before each `ci/stack.sh up`, time `docker ps`. If it takes more than 10 s, or an `up` times out, start nothing more and report it, with no retry. A `401` or "OAuth token revoked" means stop and report.
- State-changing work runs only on `ocr-4-4-*` stacks this run starts and removes, at most two at once, on 127.0.0.1. The dev slot `c50-rush-a` (`server` `ocurush-slot-a`, `namespace` `SC`) is read-only probing only. No other instance.
- 🔒 Never print a credential value, a seat token, an engine-log row's text, a capture's text, a failed assertion's text or a product error text. Print counts, booleans, codes and seconds. When a test or probe fails, send its output to a file under `/private/tmp/claude-501/s/052536197376/scratchpad/` in a folder named `impl-4-4/` (QA: `qa-4-4/`, review: `cr-4-4/`), and print only names, line numbers and codes:
  - the Playwright summary: `grep -E '^ +[0-9]+ (passed|failed|flaky|skipped)'`;
  - failing titles: `grep -E '^ +[0-9]+\) '`.

**Shared surfaces:**
- the stack's one seat and queue: every live test clears it before and after and takes its own;
- the child list of the scene, board and result sections (a new `figure`);
- `index.html`'s scripts;
- `web.test.sh`'s clean-tree scan and `ASSETS.md` listing.

Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (once) `time docker ps`, then `bash ci/stack.sh up 4-4 e2e`. Iterate on page files with `docker compose -f docker-compose.yml -p ocr-4-4-e2e cp web/<f> iris:/opt/ocurush/web/<f>`. `Page.cls` needs a rebuilt stack. Evidence comes from a stack built from the final tree.
- (loop) `bash tests/ci/web.test.sh > <scratch>/impl-4-4/web.txt 2>&1; echo rc=$?`.
- (loop) `OCR_E2E_STACK=ocr-4-4-e2e bash ci/e2e.sh browser e2e/art.spec.js > <scratch>/impl-4-4/art.txt 2>&1; echo rc=$?`.
- (once, final tree) The regression runs, one call each, the same way: `e2e/frame.spec.js`, `e2e/motion.spec.js`, `e2e/phases.spec.js` (about 2.1 min), `e2e/seat.spec.js`, `e2e/season.spec.js`, `e2e/board-null.spec.js`, `e2e/tablet.spec.js`, `e2e/heartbeat.spec.js` (about 1.3 min). The contract specs are not run, because no route or shape changes.
- (once) The unit regression for R-3: `OCR_STORY_KEY=4-4 OCR_UNIT_STACK=ocr-4-4-e2e OCR_UNIT_CLASSES="WebApps" bash ci/unit-test.sh > <scratch>/impl-4-4/unit.txt 2>&1; echo rc=$?`. Run it when no Playwright run is active.
- (once) Hermeticity on a fresh `ocr-4-4-f2` built from the final tree; remove `e2e` first if two stacks are up. Run `art`, `frame`, `motion` and `phases` forward, then in reverse, one call each, all green. Then remove `f2`.
- (once) With no `ocr-*` stack up, one call each: `bash ci/local-paths.sh`; `bash ci/gate.sh paths` (`PASS paths`); last, `bash ci/gate.sh shell` (`PASS shell`).
- (once) **Mutations (Rule 19).** Back up, mutate, observe red, restore with `cp`, then confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC1: an id dropped from `catalog.json` -> 12a red; the `Page.cls` json branch removed -> 12b and 12c red.
  - AC2: `art.js` leaves a catalog entry with no tree empty -> 12d red.
  - AC3: one `class` in a drawing renamed to an unstyled one -> 12c red (fill not a token).
  - AC4: `view.js` no longer adds the scene figure -> 12g red.
  - AC5: `main.js` imports `art.js` statically -> 12e red.
  - AC6: the `data-motion` guard removed from the `scene-in` rule -> 12f and `motion.spec.js` (a) red.
  - AC7: `innerHTML` added to a drawing -> `web.test.sh` red.
- mutation (run on the final tree, restored with `cp`, `git status --short` and `git diff --stat` unchanged each time):
  - AC1: `"id": "packing-line"` renamed in `catalog.json` -> 12a red (also 12c board and 12g).
  - AC1: the `Page.cls` json branch turned off (`If 0`) on a fresh stack -> 12b, 12c (five pictures) and 12g red, and `WebApps.TestServeAnswersAJsonFileAsJson` red.
  - AC2: `art.js` gives a catalog entry with no tree an empty slot instead of the `p` -> 12d and the placeholder-does-not-fade test red.
  - AC2 (unknown id): `ENTRIES.get(id) ?? { alt: id }` in `art.js` -> the unknown-id test red.
  - AC3: `rect('steel'` renamed to `rect('steelx'` in `late-truck-bay.js` -> 12c (`late-truck-bay`) red.
  - AC3 (wiring): `'damp-dock-door': packingLine` in `DRAWINGS` -> 12c (`damp-dock-door`) red.
  - AC3 (allowlist): the `FILTERS` check removed in `art.js` -> the allowlist test red.
  - AC4: `if (false) kids.push(artSlot(...))` in `view.js` -> 12c scenes, 12d, the unknown-id and allowlist tests and 12g red (13 of 17 red).
  - AC5: `import './art.js';` added to `main.js` -> the three 12e cases red.
  - AC6: the `data-motion` guard removed from the `scene-in` rule -> 12f reduced-motion test and `motion.spec.js` (a) red.
  - AC6 (quiet poll): `if (v.opaque) return;` removed from `sync()` -> `a quiet poll leaves the placeholder as it is` red (the svg-only fade test stays green, since an svg has no text to rewrite).
  - AC7: `const bad = (el) => el.innerHTML;` added to `damp-dock-door.js` -> `web.test.sh` red (the clean-tree rule and four scratch-tree rules).
  - QA, files: `tests/e2e/art.spec.js` (QA) gained three tests, 18 to 21 in all: `holds the five alt texts of the lead ruling byte for byte, each from this repository under MIT` (R-1; the other tests read the alt from the catalog itself), `a picture on a slot stays the same node, and is not drawn again, when the state changes around it` (AC6 and the opaque slot over a state change, not a quiet poll), and the case `one drawing throws when it loads` in the 12e table (AC5; the matrix says a drawing that throws). No new test file.
  - mutation: `nearly bare` changed to `nearly empty` in the `short-dated-shelf` alt of `catalog.json` -> `holds the five alt texts of the lead ruling byte for byte` red (QA)
  - mutation: `view.js` `patch()` empties every `figure[data-key="art"]` of `#game` once the board section is on the page -> `stays the same node, and is not drawn again, when the state changes around it` red (QA); the quiet-poll tests stay green on it, since their state has no board
  - mutation: `import './art.js';` added to `main.js` -> `one drawing throws when it loads` red (QA)
  - QA note: `matches()` made always false in `art.js` is not a usable mutation, because the observer then redraws on its own writes without end and every test times out; the persistence test is pinned with the `patch()` mutation above.
  - Review (cr), files: `web/js/art.js`, `web/art/kit.js`, `web/art/{packing-line,short-dated-shelf,damp-dock-door,season-result}.js`, `web/theme/frame.css`, `tests/ci/web.test.sh` and `tests/e2e/art.spec.js` (21 to 27 tests). Each mutation below was applied to a copy that the stack served (or to a copy of the script), observed red, and the tree was left byte-identical.
  - mutation: the keep-in-view `scrollIntoView` removed from `art.js` `scan()` -> both `the focused control` tests red (cr)
  - mutation: `'transform'` removed from `ATTRIBUTES` in `art.js` -> 12c red for the five slots whose drawing has a transform (cr)
  - mutation: `aria-label` set to the id in `art.js` -> all seven 12c tests red, through the id-only label check (cr)
  - mutation: the art slot moved above the failed-scene return in `view.js` -> `a failed scene shows no picture` red (cr)
  - mutation: `view.js` `patch()` empties every art slot of `#game` once the board is on the page -> `stays the same node` red, with the second state held (cr)
  - mutation: the placeholder `p` at `height: 100%` (the slot rule kept) -> `holds its whole alt text on a narrow screen` red (cr)
  - mutation: the URL allowance's line-content compare dropped -> `web.test.sh` red (`rule_svg_namespace_allowance`); the same change left the old check 23 of 23 green (cr)
  - mutation: `art_is_listed` back to a substring match -> `web.test.sh` red (`rule_art_listing`, the `packing-lines` variant) (cr)
  - mutation: the `catalog.json` non-ASCII check removed -> `web.test.sh` red (`rule_art_modules_are_scanned`) (cr)
  - mutation (AC8): `art.js` shows the placeholder for every catalog id -> `frame.spec.js` `between them the states show every kind of text` red, 27 passed and 1 failed (cr)

**Manual checks:**
- Each of the five pictures is rendered once to `<scratch>/impl-4-4/` and looked at. Each shows its Task 4 elements, with one warm focus on a third, the ground in the lower third and three planes. Nothing is committed from this check.
- `git diff --name-only` (with untracked files) holds only the Task 1-13 files and this spec. It holds no `docs/api.md`, `state-shape.json`, spine, `epics.md`, `_bmad/` or `irislib/` file.
- There is no non-ASCII byte in `web/` or the new spec (Rule 14).
- At the end, `ci/stack.sh names` lists no `ocr-4-4-*` project.

## Auto Run Result

Status: done
Blocking condition: none

**Summary.** The art catalog (`web/art/catalog.json`, five ids, alt/source/license), one drawing module per id on a shared kit (`web/art/kit.js`), the art module `web/js/art.js` (its own script tag; allowlisted tree-to-SVG, framed placeholder, one observer, no write on a quiet poll), opaque art slots in `view.js` (scene, board `packing-line`, result `season-result`), five `--color-art-*` tokens, the shared paint classes extended to the slot, the DW-172 `scene-in` fade, the `Page.Serve` `.json` branch (R-3), the `web.test.sh` scope/allowance/listing (R-5, R-6), `art.spec.js` and the `ASSETS.md` row.

**Files changed.**
- `src/OcuRush/Api/Page.cls`: `.json` answered as `application/json` (UTF-8).
- `src/OcuRush/Test/WebApps.cls`: `TestServeAnswersAJsonFileAsJson` (review patch).
- `web/art/catalog.json`, `web/art/kit.js`, `web/art/{late-truck-bay,short-dated-shelf,damp-dock-door,packing-line,season-result}.js`: catalog, kit, drawings.
- `web/js/art.js`, `web/js/view.js`, `web/index.html`: art module, opaque slots, script tag.
- `web/theme/tokens.css`, `web/theme/frame.css`, `web/theme/motion.css`: tokens, paint/slot rules, fade.
- `tests/ci/web.test.sh`, `tests/e2e/art.spec.js`, `ASSETS.md`: guards, tests, listing.
- `content/fixture-3day/playthrough.json`: regenerated play-through report (R-3 condition).

**Review.** 28 findings from four layers (the intent layer was descriptive and filed none): high 0, medium 2, low 26. Patches applied: 7 rows in 5 root causes (the `.json` unit test; the id-to-drawing wiring check, medium; the allowlist test, medium; the unknown-id readiness wait; one failing-drawing case in 12e) and one test added from the mutation run (the placeholder quiet-poll test). Deferred: none. Rejected: 21 rows, each with its reason in `## Review Triage Log`.

**Follow-up review recommended:** true. Two medium entries were patched, and the specific unverified risk is that those two added tests (the wiring comparison in 12c and the allowlist test) and the placeholder quiet-poll test were reviewed only by the parent and the mutation runs, not by a second review layer.

**Verification (final tree, stack built from it).**
- `tests/ci/web.test.sh`: 23 passed, 0 failed.
- `e2e/art.spec.js`: 18 passed (also 18 on a fresh `ocr-4-4-f2`, forward and in reverse with `frame`, `motion`, `phases`).
- Regression, one spec per call: `frame` 28, `motion` 5, `phases` 94, `seat` 3, `season` 1, `board-null` 1, `tablet` 1, `heartbeat` 1, all passed, no existing assertion changed.
- Unit: `WebApps` 16 of 16 (the only unit class that exercises `OcuRush.Api.Page`).
- Mutations (Rule 19): all recorded in `## Verification`, each red then restored byte-identical.
- Content gate (R-3 condition): `bash ci/content-gate.sh <fresh ocr-4-4-cg> fixture-3day` PASS once; `bash ci/gate.sh content` PASS. Maxima against targets (limits): advance to ready 2.123 s (target 2 s, limit 4 s), click to applied 0.329 s (target 0.5 s, limit 1 s), reset 0.322 s (target 1 s, limit 2 s). The first is 0.123 s over its target and inside its limit, on a loaded host (load average about 9.4); no rerun was needed.
- `bash ci/local-paths.sh` rc 0; `bash ci/gate.sh paths` PASS; `bash ci/gate.sh shell` PASS (33 passed).
- Manual: five pictures rendered to the scratchpad and looked at; no non-ASCII byte in `web/` or the changed source files; `ci/stack.sh names` lists no `ocr-4-4-*` project.

**Residual risks.** Composition is checked by eye, not by test (Contest Planner directive). A browser without JSON import attributes shows no pictures (the game plays). The upper-case `.JSON` half of the `Page.Serve` branch has no test (no such file exists under `web/`).
