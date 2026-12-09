---
title: 'Story 4.3: The holiday frame: tokens, palette, snow and motion'
type: 'feature'
created: '2026-12-08'
status: 'done'
baseline_revision: '16c913c97e87abafd3102a619cb625c6ca9b2779'
baseline_commit: '16c913c97e87abafd3102a619cb625c6ca9b2779'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/docs/art-direction.md'
  - '{project-root}/docs/art/tokens-input.css'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-4-context.md'
warnings: [oversized]
deferred: []
---

<intent-contract>

## Intent

**Problem:** The page that 4.1 and 4.2b built is unstyled browser default text. The owner's art direction (`docs/art-direction.md`, flat cut-paper) has arrived, and `web/theme/` is empty. Without a token file, colors and type would spread through the page (AD-11), and nothing stops motion for visitors who ask for reduced motion (UX-DR3).

**Approach:** Create `web/theme/tokens.css` from `docs/art/tokens-input.css`. Add one component stylesheet and one motion stylesheet that use tokens only. Draw a decorative winter frame (sky light box, warehouse, lit bay, string lights) as inline SVG in `index.html`. Add one motion module, `web/js/motion.js`, which turns all CSS motion on, runs the owner's snow, and does neither under `prefers-reduced-motion: reduce`. A shell test rejects literal colors outside the tokens file. Playwright tests pin the frame, contrast, focus and reduced motion.

## Boundaries & Constraints

**Always:**
- `web/theme/tokens.css` is the only file under `web/` with a literal color, font stack or CSS duration. Components use `var(--...)` for color, type, spacing, radius, shadow and timing; only `0`, `1px` hairlines and percentages appear literally. SVG geometry and the snow table in `motion.js` are drawing, not tokens (R-4 (f)). Type uses the system stacks `--font-sans` and `--font-mono`. No `@font-face` and no font file.
- Frame elements (`#frame`, `#snow`) are `aria-hidden="true"` and hold no text node. No pseudo-element `content` other than `""`. `#seat` (polite live region), `#status` (role status), `#game`, `#new-game`, `noscript` and every `data-key` node keep their markup, text and attributes. `[hidden] { display: none !important; }` holds, so a component rule never shows the hidden New game.
- All text sits on an opaque token background and meets WCAG AA (4.5:1, or 3:1 for large text). Dim text with a soft text token, never with `opacity`. Focus is always visible: a 3 px warm ring (`--ring-focus`) on `:focus`.
- Every `animation`, `transition` and `@keyframes` is in `web/theme/motion.css`, and every rule there is under `:root[data-motion="on"]`. Only `web/js/motion.js` calls `requestAnimationFrame` or sets `data-motion`. It sets `data-motion` only while `matchMedia('(prefers-reduced-motion: reduce)')` does not match, and it follows the media query's `change` event.
- Snow: the owner's four-depth soft snow, adapted from `docs/art/reference/reference-style-a.html`. It is drawn on one fixed `#snow` canvas, above the scenery and below every text panel. Its color and pace come from tokens read with `getComputedStyle`. Under reduced motion nothing is drawn, the canvas is cleared and no frame is requested. The module writes no DOM attribute per frame, only on setup, resize and preference change.
- Page files load only from `/ocurush/` (`/ocurush/theme/*.css`, `/ocurush/js/motion.js`). No CDN, remote font or remote image. Source in `web/js` stays ASCII-only (Rule 14).
- At 820 x 1180 (tablet) and at 1280 x 800 (desktop), the page never scrolls sideways.
- Each drawn element is original, written in this repository, and listed in `ASSETS.md` with its source and license.

**Never:**
- No change to `web/js/view.js` (`WORDS` included), `web/js/main.js`, `web/js/api.js`, any route, `docs/api.md`, `tests/contract/*` or anything under `src/OcuRush/`.
- No visual-regression or screenshot comparison, no third-party asset, font or dependency, and no web font.
- Do not build the season strip, scene pictures, the art catalog (4.4/4.5), people or signs.
- Never style from script (`web.test.sh`), and never put inline `style=` in `index.html`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Motion allowed | `reducedMotion: no-preference` | `html[data-motion="on"]`, the snow canvas changes between frames, string lights twinkle, cards lift in 150 ms | None |
| Reduced at load | `reducedMotion: reduce` | No `data-motion`, `document.getAnimations()` empty through hover, focus, choice and outcome, no `requestAnimationFrame` call, canvas fully transparent | None |
| Reduced mid-run | Preference turns to `reduce` after load | Within 1 s: no running animation, no new frame request, canvas cleared | None |
| No script | JavaScript off | Styled page, no motion, `noscript` line shown | None |
| Literal color | `#fff`, `rgb(...)` or `white` in any `web/` file but `tokens.css` | `tests/ci/web.test.sh` fails, naming the rule and the file | An id selector like `#seat`, `var(--color-red)`, `transparent` and `currentColor` pass |
| Narrow view | Tablet 820 x 1180 | Frame scales, no sideways scroll | None |

</intent-contract>

## Code Map

- `docs/art/tokens-input.css` -- the owner's starting tokens (colors, sky sheets, type, space, radii, shadows, `--ring-focus`, `--motion-choice` 150 ms, `--motion-scene` 250 ms, a reduced-motion block). `tokens.css` starts as a byte copy of it.
- `docs/art-direction.md` -- the rules: page ground navy, `--color-deep` panels with a hairline and `--radius-panel`, scene text white on `--color-wall`, a warm small-caps day line, paper choice cards with navy bold text and a round marker, a warm chosen card, a 3 px warm focus ring, tabular figures, the wordmark ("Ocu" snow, "Rush" gold, 800), and motion (snow, twinkle, 150/250 ms, no bounce). Its contrast table lists the checked pairs.
- `docs/art/reference/reference-style-a.html` -- the owner's snow: its script's `KINDS.soft` (four depths), `makeSprite`, `build`, `draw`, `frame` and `refresh`. Reuse is allowed. It also has the sky light box and lit-bay shapes, which may be reused. Drop the `dot` and `pixel` kinds and its still-flakes-on-reduce behavior.
- `web/index.html` l.1-20 -- the head and the one module script, then the header (`h1` l.11, `#new-game` l.12, `#seat` l.13), `#status` l.15, `#game` l.16 and `noscript` l.17.
- `web/js/view.js` -- read only. Its rendered DOM is what the CSS styles:
  - `section[data-key="overnight"|"scene:<id>"|"board"|"result"]`;
  - `h2[data-key="kind"]`, `p[data-key="day"|"weather"|"line:*"|"text:*"|"pending"|"not-in-time"|"chosen"|"outcome"|"product-status"|"failed"]`;
  - `fieldset > legend` and `button[data-option]` (`aria-disabled="true"` when pending or busy);
  - `div[data-key="actions"] > button[data-key="next-day"]`, `dl > div > dt + dd` (board);
  - `#seat > p[data-key="seat:line"|"seat:wait"]` and `button[data-key="give-up"|"leave-queue"|"join"]`.
  `patch()` l.201-216 removes any attribute it did not set, so no class or attribute can be added from outside.
- `web/js/main.js` -- read only. It uses no `requestAnimationFrame`, and the focus moves through `focusTarget`.
- `src/OcuRush/Api/Page.cls` `FilePath`/`Serve` -- serves any `web/<path>` of `[A-Za-z0-9._/-]`. The type comes from `%CSP.StreamServer`'s `FileClassify` (`css` is `text/css`, read in `irislib`). No change is needed. The stack check confirms it.
- `tests/ci/web.test.sh` -- `scan()` l.27-60, `make_tree`, `breaks`, and the scratch-tree rule checks l.63-190. The `https?://` rule means inline SVG must carry no `xmlns`; the HTML parser needs none.
- `tests/e2e/phases.spec.js` --
  - l.41-56: the static-words test asserts `<h1>OcuRush</h1>` (l.50);
  - l.523-531: the request-order test filters only `GET /ocurush/` and `GET /ocurush/js/` (l.528);
  - l.420-436: a MutationObserver on `body` expects 0 mutations on a quiet poll;
  - l.474-497: the digit tests read `body.innerText`.
- `tests/e2e/support.js` -- the `test` guard (l.47, allows any GET under `/ocurush/`), `serveFixtures` l.84, `fixture` l.11 and `openOnScene` l.130. `tests/contract/stack.js` provides `clearSeat` l.39. `tests/e2e/tablet.spec.js` checks for no sideways scroll.
- `tests/playwright.config.js` -- the project `desktop` runs every `e2e/*.spec.js` but tablet, with workers 1.
- `ASSETS.md` -- its intro says it lists assets "OcuRush did not make itself". It has one table, the NWS samples.

## Tasks & Acceptance

**Execution:**
1. `web/theme/tokens.css` -- Create it as a byte copy of `docs/art/tokens-input.css`. Then add only what the frame needs:
   - `--motion-twinkle` (seconds per twinkle cycle);
   - `--motion-snow-pace` (unitless, 1 = the owner's speeds);
   - any size, spacing or radius the components use.
   Keep the reduced-motion block.
2. `web/theme/frame.css` -- Components on tokens only (no motion):
   - page ground and layering: `#frame` (scenery band in flow, top of page), then `#snow` (fixed, `inset: 0`, `pointer-events: none`), then the header and `#game`, which are panels with a higher z-index;
   - `[hidden]`;
   - the header panel and the wordmark spans;
   - `#seat` lines and buttons, and `#status` (a panel when non-empty, zero padding and border when `:empty`);
   - `#game` sections: `--color-deep` panels, and scene sections on `--color-wall` with a warm small-caps `h2`;
   - the day line in warm small caps;
   - option buttons as full-width paper cards with a round marker (`::before`, `content: ""`), `aria-disabled` dimmed with `--color-text-soft-on-paper`;
   - `chosen` as a warm card with navy text, `product-status` as soft text;
   - Next day and the other buttons;
   - board and result with `font-variant-numeric: tabular-nums`;
   - the `:focus` ring;
   - SVG fills by class (`fill: var(--color-...)`).
3. `web/theme/motion.css` -- Every motion, each rule under `:root[data-motion="on"]`:
   - option and button lift (transform and shadow, `--motion-choice`, `--motion-ease`);
   - a `chosen` settle (`--motion-choice`);
   - the string-light twinkle keyframes (`--motion-twinkle`, staggered, opacity only, no bounce).
4. `web/js/motion.js` -- The one motion module, an ES module with no exports needed. It:
   - reads the media query, sets or removes `data-motion="on"` on `document.documentElement`, and listens for `change`;
   - runs the snow on `#snow` only while motion is on: the owner's `soft` kind, four depths, sway and wind, area-scaled counts, DPR capped at 2, rebuilt on resize through `ResizeObserver`;
   - takes the flake color and pace from tokens through `getComputedStyle`, with no literal color in the file (for example, a token-colored disc softened by stacked alpha steps or `ctx.filter`);
   - on reduce, cancels the frame, clears the canvas and draws nothing.
   No `fetch`, no storage and no `.style`.
5. `web/index.html` -- In `<head>`, add `<link rel="stylesheet">` for `/ocurush/theme/tokens.css`, `frame.css` and `motion.css`, and `<script type="module" src="/ocurush/js/motion.js"></script>`. Make the `h1` `<h1><span>Ocu</span><span>Rush</span></h1>`. As the first children of `body`, add:
   - `<div id="frame" aria-hidden="true">`: one inline `<svg viewBox=... focusable="false" preserveAspectRatio=...>` with no `xmlns` and no text. Its groups carry `data-part="sky|ground|trees|warehouse|bay|lights"`. The sky is stacked token-colored sheets; there is one warm focus, the lit bay with a blurred pool; the string lights along the roof are `circle`s, each with class `bulb`.
   - `<canvas id="snow" aria-hidden="true"></canvas>`.
   Everything else stays byte-identical.
6. `tests/ci/web.test.sh` -- Extend `scan()` and the header comment (Rule 2: extend, do not copy). Add these rules, each with a scratch-tree break:
   - `literal-color`: in any file under `web/` except `theme/tokens.css` (CSS comments ignored), a hex `#` with 3, 4, 6 or 8 hex digits not followed by `[A-Za-z0-9_-]`, an `rgb|rgba|hsl|hsla|hwb|lab|lch|oklab|oklch|color(` call, or a CSS named color (the CSS Color 4 list). Named colors count as a word in a CSS declaration value outside `var(...)`, in an SVG `fill|stroke|stop-color|flood-color|color` attribute, or as a whole JS string literal. `transparent` and `currentColor` are allowed.
   - `font`: `@font-face`, a `font-family` value other than `var(--font-...)`/`inherit` outside `tokens.css`, or a `.woff`/`.woff2`/`.ttf`/`.otf` file.
   - `motion-outside-module`: `animation`, `transition` or `@keyframes` in a CSS file other than `theme/motion.css`; a rule in `motion.css` that is not under `:root[data-motion="on"]` (keyframes blocks excepted); `requestAnimationFrame`, `.animate(` or `data-motion` in a `.js` file other than `js/motion.js`.
   - `literal-duration`: a `<number>ms` or `<number>s` time in a CSS file other than `tokens.css`.
   Negative controls must pass: `#seat {`, `var(--color-red)`, `transparent` and `currentColor`.
7. `tests/e2e/frame.spec.js` -- New, on fixtures through `serveFixtures`:
   - (a) Tokens apply. Read each token's value from `getComputedStyle(document.documentElement)`, resolved through a probe element so that colors compare as `rgb()`. Then check that:
     - the `body` background is `--color-navy`;
     - `body` `font-family` is `--font-sans`;
     - a scene section is `--color-wall`;
     - an option is `--color-paper` with `--color-text-on-paper` text;
     - the board `dd` has `tabular-nums`.
   - (b) The frame. `#frame` and `#snow` are visible, `aria-hidden="true"` and have empty `textContent`. Each `data-part` is present, with at least 5 `.bulb`s. Their fills resolve to token colors.
   - (c) WCAG AA. For `state-scenes`, `state-pending`, `state-outcome`, `state-season-end`, `state-queue` (with a `seat-queued` join) and a network-failed read (`#status`), every visible element with a non-empty own text node is checked. Its color is set against the first ancestor background with alpha 1 (any alpha below 1 fails as uncheckable), and its ratio is at least 4.5, or 3 when large (24 px, or 18.66 px bold). Only counts and keys are printed.
   - (d) Focus. Tab to an option, Next day, New game and a seat button. Each focused one shows a computed `box-shadow` or `outline` of at least 3 px in `--color-warm`.
8. `tests/e2e/motion.spec.js` -- New, live on the stack (Rule 3), with `clearSeat()` before each test and `afterEach`. An init script wraps `window.requestAnimationFrame` to count calls.
   - (a) `reducedMotion: 'reduce'`, via `openOnScene`. At load, after hover and after focus of an option, after choosing it, and at its outcome, check that:
     - `document.getAnimations().length` is 0;
     - the animation-frame request count is 0;
     - `#snow` `getImageData` has every alpha at 0;
     - `html` has no `data-motion`.
   - (b) The control: `no-preference`, page at day 0. The animation-frame request count grows, two `toDataURL()` 300 ms apart differ, and a running animation exists.
   - (c) As (b), then `page.emulateMedia({ reducedMotion: 'reduce' })`. Within 1 s the conditions of (a) hold and the count stops growing over 1 s.
9. `tests/e2e/phases.spec.js` -- Make two edits only (R-2):
   - l.50: expect `<h1><span>Ocu</span><span>Rush</span></h1>`;
   - l.528: filter out every `GET` of a page file (path under `/ocurush/` and not under `/ocurush/api/`). The expected API list `['POST /ocurush/api/seat', 'GET /ocurush/api/state']` is unchanged.
10. `ASSETS.md` -- Make the intro say the file lists every asset with its source and license: the art drawn in this repository and the data it did not make (R-1). Add a section "Art drawn in this repository" with a table (File, What, Source, License):
   - `web/index.html` `#frame`: the winter frame (sky, ground, trees, warehouse, lit bay, string lights);
   - `web/js/motion.js`: the snow, adapted from the owner's snow in `docs/art/reference/reference-style-a.html`;
   - `web/theme/*.css`: the palette and component shapes.
   Each row reads "original, this repository" and "MIT (the repository's license)".

**Acceptance Criteria:**
- AC1: Given the frame is built, when `bash tests/ci/web.test.sh` runs, then it passes on `web/`, and its scratch trees show it fails on a literal color, a font face or font file, a motion rule outside `motion.css` or outside `:root[data-motion="on"]`, and a literal duration outside `tokens.css`. `tokens.css` holds every color, type, spacing and motion value.
- AC2: Given the page on a stack, when `frame.spec.js` runs, then the page shows the warehouse in December in the palette (the navy ground, wall and paper panels, the system font, tabular figures) with the frame, its lights and the snow canvas. All of these are hidden from assistive technology and hold no text.
- AC3: Given a visitor whose system asks for reduced motion, when the page runs a live game through a choice and its outcome, then the one motion module keeps the snow stopped and no animation runs (`motion.spec.js` (a)). A change to reduced motion mid-run stops both within 1 s ((c)). The control (b) shows the snow and the twinkle run when motion is allowed.
- AC4: Given every fixture state above, when the contrast and focus checks run, then all text meets WCAG AA and every focused control shows the 3 px warm ring.
- AC5 (integration, Rules 1-2): Given the styled page on a real stack, when `phases`, `seat`, `season`, `board-null`, `heartbeat` and `tablet` run, then all pass, with only the two `phases.spec.js` edits of Task 9. The page announces the same text, keeps the same focus moves, never scrolls sideways on the tablet, and requests nothing outside `/ocurush/`.
- AC6: Given the art direction had arrived when the story started, when the frame is planned and built, then it follows `docs/art-direction.md` and `tokens-input.css`, the snow reads `--color-snow`, and every departure or reading is listed under R-4 for the lead.

### Review Findings

Code review 2026-12-09 (Tier 1, full; four layers; 41 rows, 22 entries: high 1, med 5, low 16; 12 rows rejected).

- [x] [Review][Decision] No control on the page pauses the snow or the twinkle (WCAG 2.2.2, level A) - a labeled control is new public text (veto class), and AD-11's mechanism is `prefers-reduced-motion`. Resolved (unattended): escalated as DW-173 (decision-pending, owner burndown) for the decision sheet; does not block.
- [x] [Review][Patch] (high, AD-11) Literal type and motion values outside the tokens: the wordmark's `line-height: 1`, the twinkle's `ease-in-out` (now `--leading-tight`, `--motion-ease-twinkle`; pinned by the new `web.test.sh` rules `literal-type` and `literal-easing`) [web/theme/frame.css:88, web/theme/motion.css:22]
- [x] [Review][Patch] (med) `ASSETS.md`'s intro claims every asset, but `docs/art/` (the owner's reference sample, its drawing script, the starting tokens) has no row [ASSETS.md:3]
- [x] [Review][Patch] (med) The focus ring is never tested under reduced motion (where only `frame.css` draws it on buttons) nor on the control `main.js` focuses after a click; AC4's mutation line is stale [tests/e2e/frame.spec.js 'focus is always visible']
- [x] [Review][Patch] (med) `contrastReport` accepts `body`, which lies under the snow, as a text's background [tests/e2e/frame.spec.js contrastReport]
- [x] [Review][Patch] (med) The coverage and pseudo-element loops switch plans while the previous page still polls (unplanned reads, or reads sent to the stack) [tests/e2e/frame.spec.js]
- [x] [Review][Patch] (low) The forced-colors focus outline borrows the 2 px marker token [web/theme/frame.css:29]
- [x] [Review][Patch] (low) `web.test.sh`: the color-call, font, `@font-face` and motion greps are case-sensitive [tests/ci/web.test.sh scan_theme]
- [x] [Review][Patch] (low) `web.test.sh`: the font filter drops a whole line, so a second declaration on it passes [tests/ci/web.test.sh scan_theme]
- [x] [Review][Patch] (low) `web.test.sh`: a name next to a hyphen (`snow-drift`) is reported as a color [tests/ci/web.test.sh scan_theme]
- [x] [Review][Patch] (low) `web.test.sh`: `dataset.motion` and `webkitRequestAnimationFrame` pass `motion-outside-module` [tests/ci/web.test.sh scan_theme]
- [x] [Review][Patch] (low) `web.test.sh`: `new FontFace` and an SVG `font-family` attribute pass the `font` rule [tests/ci/web.test.sh scan_theme]
- [x] [Review][Patch] (low) `web.test.sh`: a named color in a `var()` fallback passes (a regex, not a parser, fixes it) [tests/ci/web.test.sh css_values]
- [x] [Review][Patch] (low) `web.test.sh`: a stray `}` in `motion.css` turns the guard check off for every later rule [tests/ci/web.test.sh css_unguarded_rules]
- [x] [Review][Patch] (low) `web.test.sh`: `lighting-color` is not scanned [tests/ci/web.test.sh scan_theme]
- [x] [Review][Patch] (low) `web.test.sh`: `art_is_listed` reads only `data-part` names of a-z [tests/ci/web.test.sh art_is_listed]
- [x] [Review][Patch] (low) `contrastReport` takes an unparsed background as transparent [tests/e2e/frame.spec.js contrastReport]
- [x] [Review][Patch] (low) A busy New game keeps its warm fill: `button#new-game` outranks the `aria-disabled` rule [web/theme/frame.css:136]
- [x] [Review][Patch] (low) The result's tabular figures have no test [tests/e2e/frame.spec.js 'the tokens apply']
- [x] [Review][Patch] (low) `build()`'s comment says a height-only change keeps the flakes "where they are"; wrapped flakes still shift [web/js/motion.js:75]
- [x] [Review][Patch] (low) The no-script test's "nothing moves" checks only the attribute [tests/e2e/frame.spec.js 'without script']
- [x] [Review][Patch] (low) The first tokens test names board figures it does not check, and reads `body` twice [tests/e2e/frame.spec.js 'the tokens apply']

Rejected:
- Install-test's one-string edit (low, by-design): it follows R-1's ruled two-span `h1` and keeps the same check; not a third R-2 edit. The install suite was not run (spawn prompt).
- Two art readings not under R-4 (low; fix edits the spec): the scene `h2` at 800, not small caps (the direction sets scene titles at 800), and the wordmark on the deep header panel, not the dawn glow (all text on an opaque token background). Listed here for the lead.
- The warm ring on the warm and gold buttons (low, by-design): AC4 and the direction name a warm 3 px ring; its pixels change from deep to warm (11.6:1), so focus stays visible.
- Wide desktops crop the band's top (low, wontfix-accepted, owner directive: no art polish beyond the ACs): reopen_if the owner reports the band cropped at 1920 px or wider.
- SMIL and `scroll-behavior` (low): prior rejection (Task 6 scope; none in the tree).
- `/*` inside a CSS string (low): pseudo-element content is only `""` and the theme has no `url()`; the fix needs quote tracking.
- Empty `--color-snow` (false): prior rejection; a renamed token turns `motion.spec.js`'s color check red.
- A pixel-ratio change without a resize (low, wontfix-accepted): blurry snow until the next resize; reopen_if the snow is blurry after the window moves to a display of another pixel ratio.
- Stroke and `flood-color` not checked by the frame test (low): the static scan already rejects literal colors in SVG attributes and CSS.
- The `phases.spec.js` page-file filter is wide (low): ruled (R-2, veto U-95).
- `--motion-snow-pace` has no test (low, wontfix-accepted): a residual risk; reopen_if a change of the token does not change the snow's speed.
- Literal values in tests (low, by-design): the no-script colors are the owner's navy and deep, and `0.15s` is the matrix's 150 ms; a token change fails them loudly. Kept in the same rows: `font: var(--font-sans)` passing (the browser drops it), the whole-file `tokens.css` exemption (needs a parser; reopen_if a component rule lands in `tokens.css`), the `motion.js` row's wording (both columns true), `art_is_listed`'s fixed list (4.4's catalog lists its art), `100vh` (a viewport percentage) and the height-only shift itself (reopen_if the snow jumps when a phone's address bar moves).

## Spec Change Log

- 2026-12-09 (lead, spec validation): R-1, R-2, R-4 kept (vetoes U-94..U-96), R-3 decided; DW-172 (picture fade-in) routed to 4.4. See `### Lead rulings`.

## Review Triage Log

### 2026-12-09 - Review pass
- verdicts: 28 findings - high 0, medium 7, low 18, false 3, maybe-false 0
- findings:
  - `[medium]` `[patch]` Blind 1: `ci/install-test.sh` still greps `<h1>OcuRush</h1>` on `GET /ocurush/` and would fail on the two-span `h1` - verified in the file; patched to the new markup (matches `web/index.html`; the install suite was not run, see Residual risks).
  - `[medium]` `[patch]` Blind 2: `literal-duration` misses a negative time (`-2s`, `-300ms`) - the regex excluded `-`; patched (`-?` and `-i`) with scratch-tree breaks for `-2s` and `300MS`; the real tree still passes. Root cause shared with Edge 1 and Edge 10.
  - `[low]` `[patch]` Blind 3: the `font:` shorthand with a literal family passes the `font` rule - patched (only `inherit` and `var(--font-*)` pass), with a break and a pass case. Shared with Edge 5 and Gap 5.
  - `[low]` `[reject]` Blind 4: a literal color in a `var()` fallback, and CSS system colors, are not found - none in the tree; the fix needs a parser.
  - `[low]` `[reject]` Blind 5: a hex-looking id (`#bad`, `#add`) is reported as a color - the spec fixes the rule as hex `#` not followed by a word character; the page's ids are not hex.
  - `[low]` `[reject]` Blind 6: `motion-outside-module` does not see `style.transition`, `scroll-behavior` or SMIL - Task 6 lists its scope; `.style` is covered by the existing no-style-from-script rule; the tree has none of these.
  - `[low]` `[reject]` Blind 7: the `phases.spec.js` page-file filter is wide - ruled (R-2, veto U-95): every page-file GET under `/ocurush/` and not `/ocurush/api/`.
  - `[low]` `[reject]` Blind 8: no phone-width check, `vh` not `dvh` - the spec names 820 x 1180 and 1280 x 800 only.
  - `[low]` `[reject]` Blind 9: `:focus` leaves a clicked button raised - Decided in-stage 6 chose `:focus` on purpose (the direction says always visible).
  - `[low]` `[reject]` Blind 10: no performance check of the filters, animations and canvas - no AC or NFR asks for one, and no failure was shown.
  - `[medium]` `[patch]` Edge 1: negative or upper-case durations pass `literal-duration` - same root cause as Blind 2; patched with it.
  - `[low]` `[reject]` Edge 2: `&#169;`, `#bed`, `url(#fade)` match the hex rule - same as Blind 5.
  - `[low]` `[reject]` Edge 3: SMIL elements are not scanned - none exist; same scope as Blind 6.
  - `[low]` `[reject]` Edge 4: a comma inside `:is()` in `motion.css` would be reported as unguarded - a false alarm no rule in the tree can trigger.
  - `[low]` `[patch]` Edge 5: the `font:` shorthand passes the `font` rule - same root cause as Blind 3; patched with it.
  - `[false]` `[reject]` Edge 6: the snow loop runs forever if `--color-snow` is empty at start - the stylesheets are render-blocking and apply before a module script runs; `motion.spec.js` (b) shows the token read.
  - `[low]` `[patch]` Edge 7: every resize rebuilds the flakes, so a mobile address bar makes the snow jump - patched: a change of height alone keeps the flakes (`build()` returns early when the width is unchanged).
  - `[false]` `[reject]` Edge 8: a `change` event with an unchanged state resets the snow - the event fires only when the match state changes.
  - `[false]` `[reject]` Edge 9: the scene `h2` is not small caps (Task 2) - `docs/art-direction.md` sets scene titles at weight 800 and small caps for labels; the `kind` h2 is the scene title.
  - `[medium]` `[patch]` Edge 10: Task 6's `literal-duration` does not find negative times - same root cause as Blind 2; patched with it.
  - `[medium]` `[patch]` Gap 1: no test pins the snow color to `--color-snow` (AC6) - `motion.spec.js` (b) now compares the RGB of the most opaque pixel with the resolved token. The pace token has no test of its own: low, the spec asks for none.
  - `[medium]` `[patch]` Gap 2: the card lift (matrix row 'cards lift in 150 ms') and the chosen settle are never observed - (b) asserts a non-`none` transform on hover and a 0.15 s transition, (a) asserts `none` under reduced motion, a new live test asserts the running `settle` animation.
  - `[low]` `[patch]` Gap 3: the `ResizeObserver` rebuild is untested - new test 'a change of the viewport width rebuilds the snow canvas'.
  - `[low]` `[patch]` Gap 4: AC5 and AC6 have no `mutation:` line - written under `## Verification`.
  - `[low]` `[patch]` Gap 5 (other): the `font:` shorthand scan hole - same root cause as Blind 3; patched with it.
  - `[low]` `[reject]` Gap 6 (other): SMIL is not scanned - same as Blind 6 and Edge 3.
  - `[medium]` `[patch]` Intent 1: the matrix row 'No script' has no test - `frame.spec.js` 'without script' loads the page with JavaScript off and checks the noscript panel, the navy ground, the frame and the absence of `data-motion`.
  - `[low]` `[reject]` Intent 2: the frame, contrast, focus and scroll checks run on fixtures only - Task 7 says fixtures; the live page is covered by `motion.spec.js` and the regression specs (AC5).

## Design Notes

### For the lead's ruling (veto window; planned in full, built as written unless vetoed)
- **R-1, public text.** The page gains no text: the frame is decorative, `aria-hidden` and has no text node, and `WORDS` is unchanged. Two committed texts change:
  - `ASSETS.md`'s intro sentence is reworded, and a new "Art drawn in this repository" section is added (Task 10). The owner's value is "every asset is listed with its source and license", and the old intro excluded our own art.
  - the wordmark's markup splits into two spans; its text stays "OcuRush".
- **R-2, a change to 4.1/4.2b tests.** `phases.spec.js` gets two edits:
  - l.50: the `h1` markup, needed so the wordmark can show "Rush" in gold;
  - l.528: the page-file filter, because the stylesheets are page files.
  The guarantees are unchanged: the static words are the same, and the API calls are still exactly `POST /seat` then `GET /state`. No other 4.1/4.2/4.2b test or guarantee changes. `web.test.sh` gains rules and keeps every existing one. Fallback if vetoed: a one-color snow `h1`, which departs from the direction, and a filter for `/ocurush/theme/` only.
- **R-3, dependencies.** There are none: no third-party asset, font, file or package. The snow is the owner's own code (art direction, "Notes for Epic 4").
- **R-4, departures from and readings of `docs/art-direction.md`:**
  - (a) The snow falls in front of the page ground and the scenery, and behind every text panel. This is the reading of "never over text panels at full strength".
  - (b) Under reduced motion there is no snow at all, as the direction states. The reference sample drew still flakes instead.
  - (c) The warm pool does not breathe; the direction says "may". Only the lights twinkle.
  - (d) The frame has no signs or text. This keeps the page's text, and its digit tests, unchanged.
  - (e) Not built here: the season strip, the scene picture fade-in (no pictures until 4.4) and "the others dim". The page renders no strip, and after a choice it shows a `chosen` line, not the cards; the line is styled as the warm chosen card. Building them would need new DOM and words, which are outside this story.
  - (f) The snow's per-depth table (counts, sizes, speeds, opacity, sway) stays in `motion.js` as the shape of the owner's effect. Tokens hold its color and a pace multiplier, the durations the spine names (AD-11 says "motion durations").

### Lead rulings (spec validation, 2026-12-09, unattended run; policy d15df50a7)
- **R-1 public text: kept as planned** (veto U-94). No visible or announced text added; ASSETS.md intro + "Art drawn in this repository" section; the two-span `h1`.
- **R-2 changes to `phases.spec.js` l.50 and l.528: kept** (veto U-95). Guarantees unchanged.
- **R-3 no dependency: kept** (decide).
- **R-4 art-direction readings (a)-(f): kept** (veto U-96). (e) the 250 ms picture fade-in is DW-172, routed to Story 4.4 (its AC bullet in `epics.md`); this story supplies `--motion-scene` and the `data-motion` switch it uses. The season strip and the card dimming are in no story's ACs; not built.

### Decided in-stage (each reversible inside this story)
1. **The epic context is reused.** No planning artifact is newer than `epic-4-context.md`. The 4.3 block is from `epics.md` l.996-1013. The art direction has arrived, so the stop-and-ask clause does not apply.
2. **The one motion module is `web/js/motion.js`, as the switch.** CSS motion exists only under `html[data-motion="on"]`, which only this module sets. A plain media-query CSS block would leave two places deciding. `data-motion` is a state flag, not a style value. It sits on `html`, outside the `body` that the MutationObserver test watches.
3. **It loads as its own `<script type="module">`, not through `main.js`**, so no page-behavior file changes.
4. **The frame is inline SVG in `index.html`.** An `.svg` file or a `createElementNS` call needs the SVG namespace URL, which `web.test.sh`'s `https?://` rule rejects, and an `<img>` cannot use CSS tokens. 4.4's art modules face the same rule; that is their decision.
5. **The frame is a band in flow at the top; the snow is fixed and full viewport; text sits only in opaque panels.** This keeps contrast computable and the tablet free of sideways scroll.
6. **The focus ring uses `:focus`, not `:focus-visible`.** The direction says "always visible", and `main.js` moves focus programmatically.
7. **The contrast check is a Playwright test** over the fixture states (Task 7 (c)). The direction's table gives the intended pairs; the test proves the built pairs.
8. **The static scan covers what a grep can decide**: colors (the AC), fonts, the place of motion, and literal durations. Literal spacing values are left to review: `0`, `1px` hairlines, percentages and unitless numbers may appear in components.
9. **`transparent` and `currentColor` are not palette colors** and are allowed outside tokens.
10. **`web/theme/.gitkeep` stays.** `repo.test.sh`'s seed-folder check only needs a tracked file.
11. **No planning probe ran.** These are (inference), checked by the implement stage on its stack:
    - `.css` is served as `text/css` (from `FileClassify`'s source);
    - headless Chromium runs `requestAnimationFrame` and CSS animations in the live specs;
    - `emulateMedia` fires the media query's `change` event.
12. **`ci/gate.sh shell` is the one call that may exceed 150 s** (about 150-230 s in 4.2/4.2b). It runs once, last, with `timeout: 600000`, and is never re-submitted.

### Governing ADs (Rule 6)
- **AD-11:** tokens are the only place for colors, type, spacing and durations; system fonts; one motion module honoring `prefers-reduced-motion`; original art listed in `ASSETS.md`. Complied with.
- **AD-9:** the page still calls only `/ocurush/api` and holds no game rule, and the new files are static page files. No route or shape change.
- **AD-12:** only `ocr-4-3-*` throwaway stacks; the slot is for read-only probing.
- **AD-17:** targets unchanged. Motion adds no request.
- **Conventions:** Public text (R-1), Output (no test prints a token or error text) and External requests (none added).

### Integration (Rules 1-2)
- **Consumes:** the DOM of 4.1/4.2b (`#seat` and its lines and buttons, `#status`, `#new-game`, `#game` and the `data-key` nodes of `view.js`, `aria-disabled`), the guard, `serveFixtures`, `openOnScene` (`support.js`) and `clearSeat` (`stack.js`).
- **Integration AC:** AC5, the styled page against 4.1/4.2b's browser specs on a real stack. AC3 also runs live.
- **Consumed-by:**
  - 4.4: tokens for the art; `--motion-scene` and `motion.css` under `data-motion` for the 250 ms picture fade-in; the framed placeholder on panel tokens;
  - 4.5: tokens for the art;
  - 7.2: the "What is real here" panel on panel tokens.

### Extend, don't copy (Rule 2)
- `web.test.sh` is extended (`scan()` and the `make_tree`/`breaks` pattern).
- The new specs reuse `serveFixtures`, `fixture`, `openOnScene` and `clearSeat`.
- The snow is adapted from the owner's reference script; the reason for the copy is the direction's explicit reuse grant, since the sample is not a module that can be imported.

### Ledger (Rule 17)
The inbox is empty (`LEDGER slice` for this key).

## Verification

Run from the repository root, and check `git rev-parse --show-toplevel` first.
- 🚫 No `git commit`, `git push`, `git reset` or `git rebase`, and nothing that mutates a remote or triggers CI.
- Never read or write `_bmad-output/unattended`, never run `_bmad/scripts/unattended-inbox.sh`, and never read or grep `deferred-work.md`.
- Never `rm` a computed path (Rule 22); restore with `git checkout -- <file>` or `cp`. Read each document once (Rule 13).
- Every command runs in the foreground with `timeout: 600000`, one spec, suite or batch per call, never two test-runner calls in one message, and finishes in under 150 s (the one exception is Decided in-stage 12). Never `Monitor`, `run_in_background` or `SendMessage`. Every `Agent` call passes `run_in_background: false`. Return exactly once.
- Pass all of this, and the working directory, to every subagent.
- **Host guard:** before each `ci/stack.sh up`, time `docker ps`. If it takes more than 10 s, or an `up` times out, start nothing more and report it, with no retry. A `401` or "OAuth token revoked" means stop and report.
- State-changing work runs only on `ocr-4-3-*` stacks this run starts and removes, at most two at once, on 127.0.0.1. The dev slot `c50-rush-a` (`server` `ocurush-slot-a`, `namespace` `SC`) is read-only probing only.
- 🔒 Never print a credential value, a seat token, an engine-log row's text, a capture's text, a failed assertion's text or a product error text. Print counts, booleans, codes and seconds.
- When a test or probe fails, send its output to a file under `/private/tmp/claude-501/s/052536197376/scratchpad/` in a folder named `impl-4-3/` (QA: `qa-4-3/`, review: `cr-4-3/`), and print only names, line numbers and codes.
  - Playwright's summary: `grep -E '^ +[0-9]+ (passed|failed|flaky|skipped)'`.
  - Failing titles: `grep -E '^ +[0-9]+\) '`.

**Shared surfaces:**
- the stack's one seat and queue: `motion.spec.js` clears and takes its own;
- `index.html`'s static markup, which `phases.spec.js` l.41-56 asserts;
- `phases.spec.js`'s page-file filter (l.528);
- `web.test.sh`'s clean-tree check: every later page file must pass the new rules.

Every test added or changed passes on a fresh environment, in either order.

**Commands:**
- (once) `time docker ps`, then `bash ci/stack.sh up 4-3 e2e`. Iterate on page files with `docker compose -f docker-compose.yml -p ocr-4-3-e2e cp web/<f> iris:/opt/ocurush/web/<f>`. Evidence comes from a stack built from the final tree.
- (loop) `bash tests/ci/web.test.sh > <scratch>/impl-4-3/web.txt 2>&1; echo rc=$?`.
- (loop) One spec per call, `OCR_E2E_STACK=ocr-4-3-e2e bash ci/e2e.sh browser <spec> > <scratch>/impl-4-3/<name>.txt 2>&1; echo rc=$?`, for each of:
  - `e2e/frame.spec.js`;
  - `e2e/motion.spec.js`;
  - `e2e/phases.spec.js`;
  - `e2e/seat.spec.js`;
  - `e2e/season.spec.js`;
  - `e2e/board-null.spec.js`;
  - `e2e/tablet.spec.js`;
  - `e2e/heartbeat.spec.js` (about 110 s).
  Run the regression specs (phases to heartbeat) once on the final tree. The contract specs are not run, because no file they read changes.
- (once) Hermeticity on a fresh `ocr-4-3-f2` built from the final tree; remove `e2e` first if two stacks are up. Run `frame`, `motion` and `phases` forward, then in reverse, one call each, all green. Then remove `f2`.
- (once) With no `ocr-*` stack up, one call each:
  - `bash ci/local-paths.sh`;
  - `bash ci/gate.sh paths` (`PASS paths`);
  - last, `bash ci/gate.sh shell` (`PASS shell`).
  There is no unit batch: no non-test `src/` change.
- (once) **Mutations (Rule 19).** Back up, mutate, observe red, restore with `cp`, then confirm that `git status --short` and `git diff --stat` are unchanged. Record each as `mutation: <change> -> <test red>`:
  - AC1: `color: #fff` added to `frame.css` -> `web.test.sh` `literal-color` red.
  - AC2: the `body` background set to `var(--color-deep)` -> `frame.spec.js` (a) red; the `lights` group removed -> (b) red.
  - AC3: `motion.js` ignores the media query (motion always on) -> `motion.spec.js` (a) red; the `change` listener removed -> (c) red.
  - AC4: option text set to `var(--color-red)` on paper -> (c) red; the `:focus` rule removed -> (d) red.

**Manual checks:**
- `git diff --name-only` (with untracked files) holds only the Task 1-10 files and this spec. It holds no `src/`, `web/js/{api,main,view}.js`, `docs/api.md`, spine, `epics.md`, `_bmad/` or `irislib/` file.
- No non-ASCII byte in `web/js` or the new specs (Rule 14).
- `ASSETS.md` lists each drawn element.
- At the end, `ci/stack.sh names` lists no `ocr-4-3-*` project.

**Evidence (implement stage, 2026-12-09, stack `ocr-4-3-e2e` built from the final tree; counts only):**
- `web.test.sh` 17 passed; `frame.spec.js` 19; `motion.spec.js` 3; `phases.spec.js` 94; `seat` 3; `season` 1; `board-null` 1; `tablet` 1; `heartbeat` 1; all green. No Playwright call reached 140 s (`phases` 2.1 min is the longest of the browser runs, run by `ci/e2e.sh`).
- Measured (inference) items: `tokens.css`, `frame.css` and `motion.css` are served `200` as `text/css; charset=utf-8`. Headless Chromium ran `requestAnimationFrame` (the count grew over 300 ms), changed the snow canvas between two `toDataURL()` calls (max alpha above 0) and ran 12 CSS animations (the bulbs). `emulateMedia` fires the media query's `change` event: `data-motion` was removed in 29 to 57 ms in 12 probe runs; the module therefore reads `media.matches` once at load and afterwards only from the event.
- mutation (AC1): `#seat { color: #fff; }` added to `frame.css` -> `web.test.sh` `literal-color` red.
- mutation (AC2): `body` background set to `var(--color-deep)` -> `frame.spec.js` "the tokens apply" red; the `lights` group removed from `index.html` -> `frame.spec.js` "the frame" red.
- mutation (AC3): `motion.js` forced to "never reduced" -> `motion.spec.js` reduced-at-load and mid-run tests red; the `change` listener removed -> the mid-run test red.
- mutation (AC4): option text set to `var(--color-red)` on paper -> `frame.spec.js` contrast tests red (4 states, and the tokens test); the `:focus` rule removed from `frame.css` -> "a focused control that is not a button" and the reduced-motion focus test red; with motion on, `motion.css` rings a focused button itself, so the two button tests stay green (re-run at code review).
- Each restore was checked with `cmp` (byte-identical); the final `git status --short` holds only the story's files.

**Evidence after the review patches (final tree; stack `ocr-4-3-e2e`, then `ocr-4-3-f2` for the fresh forward and reverse runs; counts only):**
- `web.test.sh` 17 passed. `frame.spec.js` 20, `motion.spec.js` 5, `phases.spec.js` 94, `seat` 3, `season` 1, `board-null` 1, `tablet` 1, `heartbeat` 1, all green on `e2e`. On a fresh `f2` built from the same tree: `frame` 20, `motion` 5 and `phases` 94 forward, then `phases` 94, `motion` 5 and `frame` 20 in reverse, all green. `ci/local-paths.sh` rc 0, `ci/gate.sh paths` PASS. No non-ASCII byte in `web/js` or the new specs. Both stacks were removed; `ci/stack.sh names` is empty.
- mutation (AC5): `index.html` `h1` set back to `<h1>OcuRush</h1>` -> `phases.spec.js` static-words test red (1 failed of 94); restored with `cp`, `cmp` clean.
- mutation (AC6): `motion.js` reads `--color-ink` instead of `--color-snow` -> `motion.spec.js` control test red.
- mutation (lift): `button:hover:not` rule broken in `motion.css` -> `motion.spec.js` control test red. mutation (settle): the `p[data-key="chosen"]` animation rule broken -> `motion.spec.js` settle test red.
- mutation (resize): `observer.observe(canvas)` removed -> `motion.spec.js` resize test red.
- mutation (no script): the `frame.css` link removed from `index.html` -> `frame.spec.js` "without script" red (and the 13 other style-dependent tests).
- Every restore was checked with `cmp` against a backup in the scratchpad.

**QA evidence (2026-12-09; fresh stack `ocr-4-3-q1` built from the working tree; counts only).** QA added tests to two existing files and created no new test file: `tests/e2e/frame.spec.js` (20 to 26 tests: 4 new tests and 2 more contrast states) and `tests/ci/web.test.sh` (17 to 19 checks: the ASSETS.md listing).
- Newly pinned: the kinds of text no state showed (a refused join's Join button, the overnight consequence list), and a coverage test that fails when the states stop showing any text role of `view.js`; the announced surfaces (`#seat` polite, `#status` role, the `h1` name "OcuRush", no other live region); no pseudo-element text; the layer order (scenery under snow under every panel, snow `pointer-events: none`, full viewport); the `ASSETS.md` listing of the drawn art.
- mutation: the `button[data-key="join"]` text set to `var(--color-warm)` (warm on warm) in `frame.css` -> `frame.spec.js` contrast of "a refused join with Join" red, with 9 more contrast tests (the New game button) (QA)
- mutation: `aria-live="polite"` added to `#frame` in `index.html` -> `frame.spec.js` "the heading reads OcuRush, the seat keeps its polite region, the status its role, and nothing else is live" red (QA)
- mutation: the option marker's `content: ""` set to `"x"` in `frame.css` -> `frame.spec.js` "no pseudo-element carries text" red (QA)
- mutation: `#snow` `z-index` raised from 1 to 3 in `frame.css` -> `frame.spec.js` "the snow lies above the scenery and below every text panel" red (QA)
- mutation: `view.js` renders the product-status line under another key -> `frame.spec.js` "the contrast states cover the text of the page" red (QA)
- mutation: the `web/js/motion.js` row removed from `ASSETS.md` -> `web.test.sh` "ASSETS.md lists the drawn art" red, 18 passed 1 failed (QA)
- mutation: the `:root[data-motion="on"]` guard removed from the `#frame .bulb` rule in `motion.css` (a twinkle left running under reduced motion) -> `motion.spec.js` reduced-at-load and mid-run tests red (QA)
- mutation: `apply()` in `motion.js` also calls `start()` when reduced (the snow runs under reduced motion) -> `motion.spec.js` reduced-at-load test red (QA)
- mutation: `stop()` in `motion.js` no longer clears the canvas -> `motion.spec.js` mid-run test red (QA)
- mutation: `#seat { color: #fff; }` appended to `frame.css` -> `web.test.sh` "web/ breaks none of the rules" red, `literal-color theme/frame.css` named 5 times (QA)
- mutation: `const flake = 'white';` appended to `motion.js` -> `web.test.sh` "web/ breaks none of the rules" red, `literal-color js/motion.js` named 5 times (QA)
- Every restore was `cp` from a scratchpad backup, checked with `cmp`; `git status --short` held only the two test files after each.
- Forward then reverse on one fresh stack (counts and seconds): `contract.spec.js` 26 (7.2 s, 8.7 s), `seat.spec.js` (contract) 4 (7.9 s, 4.9 s), `frame` 26 (4.8 s, 4.5 s), `motion` 5 (19.4 s, 19.0 s), `phases` 94 (2.1 min both), `seat` 3 (11.6 s, 11.3 s), `season` 1 (16.2 s, 17.3 s), `board-null` 1 (22.4 s, 7.8 s), `tablet` 1 (4.9 s, 4.8 s), `heartbeat` 1 (1.3 min both). All green; the stack held no seat and no place after the reverse run and after each of two further `motion` runs (5 passed in 19.9 s and 19.2 s).

**Code review evidence (2026-12-09; mutations on `ocr-4-3-m1`, final runs on a fresh `ocr-4-3-f1` built from the final tree; counts only).**
- Final, one spec per call: `frame.spec.js` 28, `motion` 5, `phases` 94, `seat` 3, `season` 1, `board-null` 1, `tablet` 1, `heartbeat` 1 (1.3 min), `contract.spec.js` 26, all green; the stack then held no seat and no place, and was removed. With no stack up: `web.test.sh` 20 passed, `ci/gate.sh paths` PASS, `ci/local-paths.sh` rc 0. No non-ASCII byte in `web/`, the specs, `web.test.sh` or `ASSETS.md`.
- mutation (AC4, script focus): the `:focus` rule of `frame.css` made `:focus-visible` -> `frame.spec.js` "the control the page focuses after a click, and each button reached by Tab, show the ring" red (before the review, all 26 tests stayed green).
- mutation (contrast over the snow): `#game > p` and `#game > section` dropped from the panel rule of `frame.css` -> 8 contrast tests red (before the review, all stayed green).
- mutation (result figures): the `section[data-key="result"]` rule removed from `frame.css` -> "the result figures use tabular numerals" red.
- mutation (no script): the `data-motion` guard removed from the bulb rule of `motion.css` -> "without script" red (`getAnimations()`).
- mutation (AD-11 type and easing): `line-height: 1` and `ease-in-out` written back into `frame.css` and `motion.css` -> `web.test.sh` "web/ breaks none of the rules" red, naming `literal-type theme/frame.css` and `literal-easing theme/motion.css`.
- mutation (scan holes): the scan functions of `web.test.sh` set back to QA's version, the new breaks kept -> the literal-color, font and motion-outside-module checks red (16 passed, 3 failed).
- Page-file mutations went into the stack only and were restored by copy (sha-256 checked); repository mutations were restored with `cp`, checked with `cmp` and an unchanged `git diff --stat`.

## Auto Run Result

Status: done
Blocking condition: none

Implement and review pass (2026-12-09 UTC).

**Implemented.** The holiday frame: `web/theme/tokens.css` (the owner's tokens plus the nine additions of Task 1), `frame.css` (components on tokens only, the `:focus` ring, SVG fills by class), `motion.css` (lift, chosen settle and twinkle, all under `:root[data-motion="on"]`), `web/js/motion.js` (the one motion module: the `data-motion` switch and the owner's four-depth soft snow on `#snow`), the inline decorative SVG `#frame` and the `#snow` canvas in `web/index.html` with the two-span `h1`, four new `web.test.sh` rules with scratch-tree breaks, `frame.spec.js`, `motion.spec.js`, the two ruled `phases.spec.js` edits and `ASSETS.md`.

**Files changed.**
- `web/theme/tokens.css`, `web/theme/frame.css`, `web/theme/motion.css`, `web/js/motion.js`, `web/index.html`: the page's theme.
- `tests/ci/web.test.sh`: rules `literal-color`, `font`, `motion-outside-module`, `literal-duration`.
- `tests/e2e/frame.spec.js` (20 tests), `tests/e2e/motion.spec.js` (5 tests): new.
- `tests/e2e/phases.spec.js`: the two edits of R-2.
- `ci/install-test.sh`: its page check follows the two-span `h1` (found at review; one string).
- `ASSETS.md`: intro and "Art drawn in this repository".

**Review.** 28 findings from four layers: patches applied 13 rows in 9 groups (medium, 5 groups: install-test `h1`, negative durations, snow color pin, lift and settle pin, no-script test; low, 4 groups: `font:` shorthand, resize jump, resize test, AC5/AC6 mutation lines), deferred 0, rejected 12 low and 3 false, each with its reason in the Review Triage Log. High: none.

**Follow-up review recommended: true.** First pass with five medium groups patched. The one named unverified risk: `ci/install-test.sh` (the full README install on a throwaway stack) was not run after its one-string change; the string was checked against `web/index.html` with the same grep.

**Verification.** See `## Verification`, "Evidence": all browser specs green on the final tree, forward and reverse on a fresh stack; `ci/local-paths.sh` rc 0, `ci/gate.sh paths` PASS and `ci/gate.sh shell` PASS (run last, once, with no `ocr-*` stack up).

**Residual risks.**
- The install suite check above.
- `--motion-snow-pace` has no test of its own (only the snow color is pinned).
- The static scan covers what a grep can decide; hex-looking ids, `var()` fallbacks, SMIL and `scroll-behavior` are not covered (rejected, low).
- The picture fade-in, season strip and card dimming are not built (R-4 (e); DW-172 is in Story 4.4).
- The implement subagent issued two test-runner calls in one message once (both passed, re-run alone); no commit or push by any subagent (HEAD unchanged until finalize).
