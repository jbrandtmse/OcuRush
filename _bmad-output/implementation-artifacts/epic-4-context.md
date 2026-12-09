# Epic 4 Context: The game in a browser, with the holiday theme

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

A visitor plays the season in a themed browser page served by the instance: they take the single seat or wait in a short queue, and every player starts from a clean day 1 (a game at day 0 that has not advanced). The page is a pure renderer of server state, so the engine finished in Epics 2 and 3 becomes playable by judges and demo visitors without any game rule moving into JavaScript. The cleanup, the page, the seat and queue, the holiday frame (tokens, palette, snow and motion) and the art catalog with the five key illustrations are done; what remains is Story 4.5: an illustration (or a listed, framed placeholder) for every scene kind and product the seasons use, while the game stays fully playable as text.

## Stories

- Story 4.0: Epic 3 Deferred Cleanup
- Story 4.0b: Product guards, the handoff facts and repo-relative paths
- Story 4.1: The page plays the season
- Story 4.2: One seat, a queue and a reset between players
- Story 4.2b: The page's seat, queue and heartbeat
- Story 4.3: The holiday frame: tokens, palette, snow and motion
- Story 4.4: The art catalog and the key illustrations
- Story 4.5: Illustrations for every scene kind and item

## Requirements & Constraints

- The page plays in a browser served by the instance, with a holiday theme and original vector art drawn in code.
- Single seat: one player at a time, a FIFO queue capped by config (default 20; past it `503` with a plain message), idle rules, and a world reset before the next player is admitted. License use stays at or below 4 of 8 units with 10 simulated visitors.
- Accessibility: motion honors `prefers-reduced-motion`; every illustration has a text equivalent and the game plays without pictures; the game plays by keyboard; tablet use is supported.
- Every scene must render with either its illustration or its alt text; a Playwright check fails any scene with neither. Placeholder text must also pass the frame's contrast check (an undrawn id in a contrast state, its kind listed among the checked text kinds).
- Licenses: every asset not written in the repository is listed in `ASSETS.md` with source and a license from `licences_allowed`; system fonts only; no third-party asset, font or package.
- Timing on a warm instance: advance to every scene ready at most 2 s; click to outcome shown at most 0.5 s; reset at most 1 s. Art adds no API request.
- Security: `/ocurush` and `/ocurush/api` are unauthenticated and run with the one role `OcuRushPlayer` (never widened to fix a failure). Every player route has a real-HTTP test as the unprivileged web user.
- Public text (alt text included): US English, plain words, one sentence saying what is shown and what is wrong, no claim about the player's game; it claims only what the product does.
- Committed files carry repo-relative paths only; a check fails on any local home-folder path.
- Nothing is taken from an existing game, film or brand: no character, art, name or look. No AI model anywhere.
- A non-test change under `src/OcuRush/` makes the committed play-through report stale: regenerate it on a fresh throwaway stack and pass the content gate in the same story.

## Technical Decisions

- **Page stack:** static HTML, CSS and ES2022 modules at `/ocurush/`; no framework, no build step, no dynamic `import()`. Files under `web/` (`index.html`, `js/`, `theme/`, `art/`). The instance serves `.json` page files as `application/json`, so the catalog loads as a JSON module; the page still calls only `/ocurush/api` for data.
- **State contract:** the page holds no game rule and never computes or rewords a figure. `GET /state` gives each scene an `art` id; `board` and `result` carry none, so the page maps them to fixed art ids as presentation. `docs/api.md` is the human definition, `tests/contract/state-shape.json` the machine one; art work changes neither.
- **Theme:** `web/theme/tokens.css` is the only place for colors, type, spacing and motion values; components and art paint through classes and tokens only, and the web scan covers `web/art/`. Missing art tones are added to the tokens as `--color-art-*`, from the owner's sample.
- **Motion:** all motion goes through the one motion module; a drawn picture fades in over `--motion-scene` (none under reduced motion, none on a placeholder).
- **Art pipeline (built in 4.4, extend it):** `web/art/catalog.json` is an array of `{id, alt, source, license}` and must list exactly the ids in `content/art-ids.json`. Each art id has one drawing module in `web/art/` that exports a picture tree built from the shared cut-paper parts in `web/art/kit.js` (pure functions, no DOM, no color). `web/js/art.js`, loaded as its own module so its failure cannot stop the game, registers each drawing and turns trees into SVG under a tag and attribute allowlist. A catalog id without a drawing shows its alt text in the framed placeholder; an unknown id shows nothing.
- **Drawing rules:** `<svg role="img" aria-label>` with the catalog alt; no text, sign or digit in a picture; no `href`, `style`, event handlers, `<script>`, `<foreignObject>`, `<image>` or `<use>`; built with `createElementNS` and `textContent`, never parsed markup.
- **Tests:** Playwright `@playwright/test` pinned at 1.65.2 in `tests/e2e`, on throwaway `ocr-<story-key>-<purpose>` stacks via the `ci/` scripts, never on the dev slot as gate evidence. Tests check structure, labels and token paint, not pixels: no screenshot or visual-regression comparison; composition is checked once by eye with images kept out of the repo.

## UX & Interaction Patterns

- **Style (flat cut-paper, owner-approved):** a warehouse on a winter night. Each object is a few solid shapes with no outlines, texture or gradients; depth comes from stacked sheets and one soft low-opacity shadow. The only other soft effects are the sky's stacked light box and blurred warm light pools.
- **Cold world, warm work:** navy, slate and snow carry the picture; one warm focus per scene marks where the story is, and the problem is visible without the text.
- **People and holiday:** workers small and simple, no named characters or mascots; snow, evergreens, string lights, wreaths, wrapped boxes and the products; no religious imagery or trademarked characters (a chocolate Santa is a plain molded figure).
- **Composition:** scenes in a 16:10 frame (`viewBox="0 0 480 300"`), ground line in the lower third, focus on a third, three planes with a few still snowflakes in front. Items are 96x96 in a round navy badge with a thin lighter ring, one centered object readable at 48 px.
- **Remaining drawing order:** items (candy cane, gingerbread cookie, butter sugar cookie, dark chocolate Santa, nuts, gift basket, pallet of boxes, delivery truck, damp-air warning); then one variation per remaining scene kind and outcome (same building, different hour, weather or focus). New pictures are meant to be cheap variations on the kit.
- **Reuse:** the owner's approved sample and drawing script under `docs/art/reference/` may be reused.

## Cross-Story Dependencies

- 4.0 through 4.4 are done: the page, seat and queue, handover reset, tokens, snow, motion module, catalog, kit, art module, placeholder, the five key pictures and `ASSETS.md` are in place for 4.5 to extend.
- 4.5 covers the art ids that `rush-week` (Epic 6) and the fixture use and the products in the data; undrawn ones may be cut by schedule as framed placeholders listed in the story. It also carries DW-174 (placeholder text in the contrast check).
- Epic 6's `rush-week` scenes consume the catalog's art ids; the "What is real here" panel is Epic 7's; Epic 8's unattended demo profile relies on this epic's seat and reset.
